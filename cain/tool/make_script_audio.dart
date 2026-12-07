// [강의 밖] [시연 고정] 시연 대본 음성 미리 만들기 (앱 밖에서 한 번만 실행)
// 실행 (cain 폴더에서):  dart run tool/make_script_audio.dart          ← 없는 파일만 만든다
//                        dart run tool/make_script_audio.dart --dry    ← 호출 없이 만들 목록만 출력
// 하는 일: assets/demo/script.json의 안내 음성(prompts) + 대사 번역문(lines.translated) + 2문장 대사의 문장별 번역문을
//          Gemini TTS(geminiTtsModel, 목소리 Kore — 앱 VoiceService와 같음)로 읽어 assets/demo/audio/*.wav로 저장한다.
//          문장별 파일 규칙은 lib/repositories/script_repository.dart의 scriptUnits·sentenceAudio와 같다 (script_mode_test가 대조)
// 키는 env.json에서 읽고 출력하지 않는다.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cain/services/gemini_models.dart';
import 'package:http/http.dart' as http;

const _base = 'https://generativelanguage.googleapis.com/v1beta';

Future<void> main(List<String> args) async {
  final dry = args.contains('--dry');
  final root = (path: Platform.script.resolve('../').toFilePath()); // cain/ 폴더 (끝에 구분자 포함)
  final scriptFile = File('${root.path}assets/demo/script.json');
  final script = jsonDecode(await scriptFile.readAsString()) as Map<String, dynamic>;

  // (경로, 읽을 문장) 목록
  final jobs = <(String, String)>[];
  for (final p in script['prompts'] as List) {
    jobs.add((p['audio'] as String, p['text'] as String));
  }
  for (final l in script['lines'] as List) {
    final audio = l['audio'] as String;
    final translated = l['translated'] as String;
    jobs.add((audio, translated));
    final src = _split(l['original'] as String);
    final dst = _split(translated);
    if (src.length > 1 && src.length == dst.length) {
      for (var i = 0; i < dst.length; i++) {
        jobs.add((audio.replaceFirst(RegExp(r'\.wav$'), '_s$i.wav'), dst[i]));
      }
    }
  }

  final key = await _loadKey(root.path);
  if (key == null) {
    exitCode = 1;
    return;
  }
  var calls = 0, skipped = 0, failed = 0, inputChars = 0;
  var audioSeconds = 0.0;
  for (final (path, text) in jobs) {
    final file = File('${root.path}assets/$path');
    if (file.existsSync()) {
      skipped++;
      audioSeconds += _wavSeconds(file.readAsBytesSync());
      continue;
    }
    if (dry) {
      stdout.writeln('[만들 예정] $path ← "$text"');
      continue;
    }
    if (calls > 0) await Future<void>.delayed(const Duration(seconds: 7)); // 분당 호출 한도(429) 피하기
    calls++;
    inputChars += text.length;
    final wav = await _tts(key, text);
    if (wav == null) {
      failed++;
      stdout.writeln('[실패] $path');
      continue;
    }
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(wav);
    final sec = _wavSeconds(wav);
    audioSeconds += sec;
    stdout.writeln('[저장] $path (${sec.toStringAsFixed(1)}초)');
  }
  // 비용 추정: 음성 1초 = 25토큰, 출력 $9.00/100만 토큰(2026-12 기준, 2027-01부터 $18.00 예정), 입력 글자는 대략 글자 수/4 토큰 × $0.50/100만
  final outTokens = audioSeconds * 25;
  final usd = outTokens / 1e6 * 9.0 + inputChars / 4 / 1e6 * 0.5;
  stdout.writeln('\n결과: 전체 ${jobs.length}개, 이번 호출 $calls회, 이미 있음 $skipped개, 실패 $failed개');
  stdout.writeln('음성 합계 ${audioSeconds.toStringAsFixed(1)}초 ≈ 출력 ${outTokens.round()}토큰, '
      '전체를 새로 만든다고 칠 때 비용 약 \$${usd.toStringAsFixed(4)} (추정)');
  if (failed > 0) exitCode = 1;
}

List<String> _split(String text) =>
    text.trim().split(RegExp(r'(?<=[.?!])\s+')).where((s) => s.trim().isNotEmpty).toList();

Future<String?> _loadKey(String root) async {
  final file = File('${root}env.json');
  if (!file.existsSync()) {
    stderr.writeln('env.json 없음');
    return null;
  }
  final key = (jsonDecode(await file.readAsString()) as Map)['GEMINI_API_KEY'] as String? ?? '';
  if (key.isEmpty) {
    stderr.writeln('GEMINI_API_KEY 없음');
    return null;
  }
  return key;
}

/// Gemini TTS → WAV 바이트 (PCM이면 WAV 머리말을 붙인다). 실패하면 null
Future<Uint8List?> _tts(String key, String text) async {
  for (var attempt = 0; attempt < 3; attempt++) {
    final res = await http
        .post(Uri.parse('$_base/models/$geminiTtsModel:generateContent'),
            headers: {'x-goog-api-key': key, 'Content-Type': 'application/json'},
            body: jsonEncode({
              'contents': [
                {
                  'parts': [
                    {'text': text}
                  ]
                }
              ],
              'generationConfig': {
                'responseModalities': ['AUDIO'],
                'speechConfig': {
                  'voiceConfig': {
                    'prebuiltVoiceConfig': {'voiceName': 'Kore'}
                  }
                },
              },
            }))
        .timeout(const Duration(seconds: 60));
    if (res.statusCode == 200) {
      final inline = jsonDecode(utf8.decode(res.bodyBytes))['candidates'][0]['content']['parts'][0]['inlineData'];
      final mime = inline['mimeType'] as String? ?? '';
      final audio = base64Decode(inline['data'] as String);
      if (mime.contains('wav')) return audio;
      final rate = int.tryParse(RegExp(r'rate=(\d+)').firstMatch(mime)?.group(1) ?? '') ?? 24000;
      return _pcmToWav(audio, rate);
    }
    stdout.writeln('  statusCode=${res.statusCode} (재시도 ${attempt + 1}/3)');
    // 429(분당 호출 한도)는 1분 창이 지나도록 길게 기다린다
    await Future<void>.delayed(Duration(seconds: res.statusCode == 429 ? 30 * (attempt + 1) : 2 * (attempt + 1)));
  }
  return null;
}

double _wavSeconds(List<int> wav) {
  if (wav.length < 44) return 0;
  final b = ByteData.sublistView(Uint8List.fromList(wav.sublist(0, 44)));
  final byteRate = b.getUint32(28, Endian.little);
  return byteRate == 0 ? 0 : (wav.length - 44) / byteRate;
}

Uint8List _pcmToWav(Uint8List pcm, int sampleRate) {
  final header = ByteData(44);
  void ascii(int o, String s) {
    for (var i = 0; i < s.length; i++) {
      header.setUint8(o + i, s.codeUnitAt(i));
    }
  }

  ascii(0, 'RIFF');
  header.setUint32(4, 36 + pcm.length, Endian.little);
  ascii(8, 'WAVE');
  ascii(12, 'fmt ');
  header.setUint32(16, 16, Endian.little);
  header.setUint16(20, 1, Endian.little);
  header.setUint16(22, 1, Endian.little);
  header.setUint32(24, sampleRate, Endian.little);
  header.setUint32(28, sampleRate * 2, Endian.little);
  header.setUint16(32, 2, Endian.little);
  header.setUint16(34, 16, Endian.little);
  ascii(36, 'data');
  header.setUint32(40, pcm.length, Endian.little);
  return Uint8List.fromList([...header.buffer.asUint8List(), ...pcm]);
}
