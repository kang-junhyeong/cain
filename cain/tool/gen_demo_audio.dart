// [강의 밖] [시연 고정] 시연 대본(assets/demo/script.json)의 번역문·고정 안내문을 Gemini TTS로 미리 만들어
// assets/demo/audio/*.wav로 저장한다. 앱과 같은 모델·목소리(gemini_models.dart, 'Kore')를 쓴다.
// 실행 (cain 폴더에서, 한 번만):  dart run tool/gen_demo_audio.dart
//   --force : 이미 있는 파일도 다시 만든다 (기본은 없는 파일만 → 다시 실행해도 비용이 거의 없다)
// 키는 env.json의 GEMINI_API_KEY를 읽고, 화면에 출력하지 않는다.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:cain/services/gemini_models.dart';
import 'package:http/http.dart' as http;

Future<void> main(List<String> args) async {
  final force = args.contains('--force');
  final key = (jsonDecode(File('env.json').readAsStringSync()) as Map)['GEMINI_API_KEY'] as String? ?? '';
  if (key.isEmpty) {
    stderr.writeln('env.json에 GEMINI_API_KEY가 없습니다.');
    exit(1);
  }
  final script = jsonDecode(File('assets/demo/script.json').readAsStringSync()) as Map<String, dynamic>;
  final jobs = <(String, String)>[
    for (final l in script['lines'] as List) (l['translated'] as String, l['audio'] as String),
    for (final v in script['voices'] as List) (v['text'] as String, v['audio'] as String),
  ];
  var calls = 0, chars = 0, seconds = 0.0;
  for (final (text, path) in jobs) {
    final file = File(path);
    if (file.existsSync() && !force) {
      stdout.writeln('건너뜀 (이미 있음): $path');
      continue;
    }
    file.parent.createSync(recursive: true);
    Uint8List? wav;
    for (var attempt = 1; attempt <= 3 && wav == null; attempt++) {
      final res = await http
          .post(
            Uri.parse('https://generativelanguage.googleapis.com/v1beta/models/$geminiTtsModel:generateContent'),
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
            }),
          )
          .timeout(const Duration(seconds: 60));
      calls++;
      if (res.statusCode != 200) {
        stdout.writeln('  실패 $path (HTTP ${res.statusCode}) 시도 $attempt/3');
        await Future<void>.delayed(Duration(seconds: 3 * attempt));
        continue;
      }
      final parts = (((jsonDecode(res.body) as Map)['candidates'] as List).first as Map)['content']['parts'] as List;
      final inline = parts.map((p) => (p as Map)['inlineData']).firstWhere((d) => d != null) as Map;
      final mime = inline['mimeType'] as String;
      final pcm = base64Decode(inline['data'] as String);
      final rate = int.tryParse(RegExp(r'rate=(\d+)').firstMatch(mime)?.group(1) ?? '') ?? 24000;
      wav = mime.contains('wav') ? pcm : _pcmToWav(pcm, rate);
      seconds += pcm.length / (rate * 2);
    }
    if (wav == null) {
      stderr.writeln('만들지 못함: $path');
      exit(2);
    }
    file.writeAsBytesSync(wav);
    chars += text.length;
    stdout.writeln('만듦: $path (${(wav.length / 1024).round()} KB)');
  }
  stdout.writeln('\nTTS 호출 $calls회, 글자 $chars자, 음성 약 ${seconds.toStringAsFixed(1)}초');
}

Uint8List _pcmToWav(Uint8List pcm, int sampleRate) {
  final h = ByteData(44);
  void s(int o, String v) {
    for (var i = 0; i < 4; i++) {
      h.setUint8(o + i, v.codeUnitAt(i));
    }
  }

  s(0, 'RIFF');
  h.setUint32(4, 36 + pcm.length, Endian.little);
  s(8, 'WAVE');
  s(12, 'fmt ');
  h.setUint32(16, 16, Endian.little);
  h.setUint16(20, 1, Endian.little);
  h.setUint16(22, 1, Endian.little);
  h.setUint32(24, sampleRate, Endian.little);
  h.setUint32(28, sampleRate * 2, Endian.little);
  h.setUint16(32, 2, Endian.little);
  h.setUint16(34, 16, Endian.little);
  s(36, 'data');
  h.setUint32(40, pcm.length, Endian.little);
  return Uint8List.fromList([...h.buffer.asUint8List(), ...pcm]);
}
