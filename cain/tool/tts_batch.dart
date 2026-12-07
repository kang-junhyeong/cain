// ===== [구조] tts_batch.dart =====
// 역할: [강의 밖] [시연 고정] 음성 파일 만들기 도구 공용 (앱에는 들어가지 않는다)
//       무료 TTS 한도(모델마다 하루 10회)를 아끼려고 같은 언어 문장 여러 개를 한 번에 읽힌 뒤,
//       텍스트 모델이 알려 준 줄 시작 시각 근처의 가장 긴 무음 구간에서 잘라 문장별 조각으로 나눈다.
//       잘린 조각은 Gemini 텍스트 모델(geminiTextModel)에 받아쓰기를 시켜 원문과 낱말 겹침 0.9 이상인지 확인한다 (틀리면 저장하지 않는다).
//       키는 호출하는 쪽이 env.json에서 읽어 넘기고, 여기서는 출력하지 않는다.
// 계층: 개발 도구 공용 라이브러리
// 누가 나를 쓰나: tool/make_script_audio.dart, tool/make_selftest_voice.dart (dart run으로 실행)
// 내가 쓰는 것: 호출하는 쪽이 넘긴 TTS model, geminiTextModel (lib/services/gemini_models.dart), http, dart:typed_data(ByteData)
// 관련 흐름: [흐름:시연대본 3] (만든 음성을 ScriptVoiceRepository가 재생)
// 수업 개념: [강의 밖] (PCM·WAV 바이트 처리, 레코드 반환 타입)
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cain/services/gemini_models.dart';
import 'package:http/http.dart' as http;

// Gemini REST 주소 (앱 AiTextService·VoiceService와 같음)
const _base = 'https://generativelanguage.googleapis.com/v1beta';

/// TTS 묶음 읽기 + 조각 자르기 + 받아쓰기 확인. 요청 수·글자 수·음성 길이를 세어 비용 추정에 쓴다
class TtsBatch {
  final String key;
  final String model;
  int requests = 0; // TTS HTTP 요청 수 (재시도 포함)
  int checkRequests = 0; // 받아쓰기 확인 요청 수
  int inputChars = 0;
  double audioSeconds = 0;

  TtsBatch(this.key, this.model);

  /// texts를 한 번에 읽혀 (PCM16 mono, 샘플레이트) 문장별 조각으로 돌려준다. 실패하면 null
  /// 반환: (조각들, 샘플레이트, 조각별 받아쓰기 일치 여부)
  Future<(List<Uint8List>, int, List<bool>)?> speakAll(List<String> texts, {required String voice, List<String>? labels}) async {
    // 지시문을 넣으면 TTS가 지시문까지 소리 내어 읽어 버린다 (2026-12-07 확인) → 줄만 빈 줄로 나눠 보낸다
    final prompt = texts.join('\n\n');
    final got = await _tts(prompt, voice);
    if (got == null) return null;
    final (pcm, rate) = got;
    inputChars += prompt.length;
    audioSeconds += pcm.length / 2 / rate;
    return splitAndCheck(pcm, rate, texts, labels ?? texts);
  }

  /// 여러 줄을 이어 읽은 음성 → 줄마다 자르기 → 조각마다 따로 받아쓰기로 확인
  /// 자르는 곳: 텍스트 모델이 알려 준 각 줄의 시작 시각 근처에서 가장 조용한 곳 (TTS가 줄 사이를 길게 쉬지 않아도 맞게 자른다)
  Future<(List<Uint8List>, int, List<bool>)?> splitAndCheck(
      Uint8List pcm, int rate, List<String> texts, List<String> labels) async {
    List<Uint8List>? parts;
    if (texts.length == 1) {
      parts = [trimSilence(pcm, rate)];
    } else {
      final starts = await _lineStarts(pcm, rate, texts);
      // 첫 줄이 1초 넘어 시작하면(지시문을 읽어 버린 경우 등) 그 앞은 버린다. 0초 근처면 자르지 않는다 (첫 낱말이 잘리지 않게)
      parts = starts == null
          ? null
          : starts.first > 1.0
              ? splitAtTimes(pcm, rate, starts).sublist(1)
              : splitAtTimes(pcm, rate, starts.sublist(1));
    }
    if (parts == null) {
      stdout.writeln('  [자르기 실패] 줄 시작 시각을 알 수 없다');
      return null;
    }
    final ok = await check(parts, rate, texts, labels);
    return (parts, rate, ok);
  }

  /// 텍스트 모델에 음성과 줄 목록을 주고 각 줄이 시작하는 시각(초)을 받는다
  Future<List<double>?> _lineStarts(Uint8List pcm, int rate, List<String> texts) async {
    final answer = await _askAudio(
        'This audio reads the following ${texts.length} lines in order:\n'
        '${[for (var i = 0; i < texts.length; i++) '${i + 1}. ${texts[i]}'].join('\n')}\n'
        'Answer only a JSON array of ${texts.length} numbers: the time in seconds where each line starts being spoken.',
        pcm,
        rate,
        json: true);
    if (answer == null) return null;
    final raw = jsonDecode(answer) as List;
    final list = [for (final e in raw) double.tryParse(e.toString().replaceAll(RegExp(r"[^0-9.]"), "")) ?? -1];
    if (list.length != texts.length || list.any((e) => e < 0)) return null;
    for (var i = 1; i < list.length; i++) {
      if (list[i] <= list[i - 1]) return null;
    }
    stdout.writeln('  줄 시작 시각(초): ${list.map((e) => e.toStringAsFixed(2)).join(', ')}');
    return list;
  }

  /// 텍스트 모델에 음성 1개 + 질문. 200이 아니면 5·10·15초 기다리며 3번까지
  Future<String?> _askAudio(String question, Uint8List pcm, int rate, {bool json = false}) async {
    for (var attempt = 0; attempt < 3; attempt++) {
      checkRequests++;
      final res = await http
          .post(Uri.parse('$_base/models/$geminiTextModel:generateContent'),
              headers: {'x-goog-api-key': key, 'Content-Type': 'application/json'},
              body: jsonEncode({
                'contents': [
                  {
                    'parts': [
                      {'text': question},
                      {
                        'inlineData': {'mimeType': 'audio/wav', 'data': base64Encode(pcmToWav(pcm, rate))}
                      },
                    ]
                  }
                ],
                if (json) 'generationConfig': {'responseMimeType': 'application/json'},
              }))
          .timeout(const Duration(seconds: 120));
      if (res.statusCode == 200) {
        return jsonDecode(utf8.decode(res.bodyBytes))['candidates'][0]['content']['parts'][0]['text'] as String;
      }
      stdout.writeln('  [텍스트 모델] statusCode=${res.statusCode} (재시도 ${attempt + 1}/3)');
      await Future<void>.delayed(Duration(seconds: 5 * (attempt + 1)));
    }
    return null;
  }

  /// TTS 호출 → (PCM16, 샘플레이트). 2번까지 시도(429는 30초씩 기다림), 하루 한도 초과면 바로 null
  Future<(Uint8List, int)?> _tts(String text, String voice) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      requests++;
      final res = await http
          .post(Uri.parse('$_base/models/$model:generateContent'),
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
                      'prebuiltVoiceConfig': {'voiceName': voice}
                    }
                  },
                },
              }))
          .timeout(const Duration(seconds: 120));
      if (res.statusCode == 200) {
        final inline = jsonDecode(utf8.decode(res.bodyBytes))['candidates'][0]['content']['parts'][0]['inlineData'];
        final mime = inline['mimeType'] as String? ?? '';
        var audio = base64Decode(inline['data'] as String);
        var rate = int.tryParse(RegExp(r'rate=(\d+)').firstMatch(mime)?.group(1) ?? '') ?? 24000;
        if (mime.contains('wav')) {
          rate = ByteData.sublistView(audio).getUint32(24, Endian.little);
          audio = Uint8List.sublistView(audio, 44);
        }
        return (audio, rate);
      }
      final body = utf8.decode(res.bodyBytes);
      stdout.writeln('  statusCode=${res.statusCode} (재시도 ${attempt + 1}/3)'
          '${body.contains('per day') ? ' — 하루 한도 초과' : ''}');
      if (body.contains('per day')) return null; // 하루 한도는 기다려도 풀리지 않는다
      await Future<void>.delayed(Duration(seconds: res.statusCode == 429 ? 30 * (attempt + 1) : 2 * (attempt + 1)));
    }
    return null;
  }

  /// 조각마다 '따로' 받아쓰기 → 원문과 낱말 겹침 0.9 이상인지 (여러 조각을 한 번에 주면 순서로 짐작해 맞춰 버려서 따로 묻는다)
  /// 다른 줄이 섞여 있으면 낱말이 늘어나 겹침이 떨어진다. labels: 표에 찍을 이름. 반환: 조각별 일치 여부
  Future<List<bool>> check(List<Uint8List> parts, int rate, List<String> texts, List<String> labels) async {
    final ok = <bool>[];
    stdout.writeln('  | 대사 | 파일 | 받아쓰기 결과 | 겹침 | 일치 |');
    for (var i = 0; i < parts.length; i++) {
      final h = (await _askAudio(
                  'Transcribe everything spoken in this audio verbatim, in every language. Do not omit anything. '
                  'Answer only the transcript.',
                  parts[i],
                  rate))
              ?.trim() ??
          '';
      final score = overlap(h, texts[i]);
      final sec = parts[i].length / 2 / rate;
      ok.add(score >= 0.9);
      stdout.writeln('  | ${texts[i]} | ${labels[i]} (${sec.toStringAsFixed(1)}초) | ${h.replaceAll('\n', ' ')} | '
          '${score.toStringAsFixed(2)} | ${score >= 0.9 ? 'O' : 'X'} |');
    }
    return ok;
  }
}

/// 낱말 겹침 (Dice). 한국어는 공백을 지운 음절 2개 묶음 (lib/repositories/script_repository.dart scriptTokens와 같은 규칙)
double overlap(String a, String b) {
  Set<String> tokens(String text) {
    final clean = text.toLowerCase().replaceAll(RegExp(r"[^\p{L}\p{N}\s']", unicode: true), ' ');
    if (RegExp(r'[가-힣]').hasMatch(clean)) {
      final s = clean.replaceAll(RegExp(r'\s+'), '');
      return {for (var i = 0; i < s.length - 1; i++) s.substring(i, i + 2)};
    }
    return clean.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toSet();
  }

  final x = tokens(a), y = tokens(b);
  if (x.isEmpty || y.isEmpty) return 0;
  return 2 * x.intersection(y).length / (x.length + y.length);
}

/// 20ms 창마다 소리 크기(최대 절댓값). 무음 판단용
List<int> _levels(Uint8List pcm, int rate) {
  if (pcm.length < 2) return const [];
  final data = ByteData.sublistView(pcm);
  final win = rate ~/ 50;
  final n = pcm.length ~/ 2;
  return [
    for (var s = 0; s < n; s += win)
      [for (var i = s; i < min(s + win, n); i++) data.getInt16(i * 2, Endian.little).abs()].reduce(max)
  ];
}

const _quiet = 500; // 이보다 작으면 무음 창

/// 주어진 시각(초)들 근처(±1초)에서 가장 긴 무음 구간의 가운데를 잘라 조각으로 (같으면 시각에 가까운 쪽).
/// 무음 구간이 없으면 가장 조용한 20ms 창. 각 조각은 앞뒤 무음을 0.15초만 남긴다
List<Uint8List> splitAtTimes(Uint8List pcm, int rate, List<double> times) {
  final lv = _levels(pcm, rate);
  final win = rate ~/ 50;
  final cuts = <int>[];
  for (final t in times) {
    final c = (t * 50).round().clamp(0, lv.length - 1);
    final lo = max(0, c - 50), hi = min(lv.length - 1, c + 50);
    var best = c, bestLen = 0;
    var w = lo;
    while (w <= hi) {
      if (lv[w] >= _quiet) {
        w++;
        continue;
      }
      var e = w;
      while (e + 1 < lv.length && lv[e + 1] < _quiet) {
        e++;
      }
      var s = w;
      while (s - 1 >= 0 && lv[s - 1] < _quiet) {
        s--;
      }
      final len = e - s + 1, mid = (s + e) ~/ 2;
      if (len > bestLen || (len == bestLen && (mid - c).abs() < (best - c).abs())) {
        best = mid;
        bestLen = len;
      }
      w = e + 1;
    }
    if (bestLen == 0) {
      for (var k = lo; k <= hi; k++) {
        if (lv[k] < lv[best]) best = k;
      }
    }
    cuts.add(best);
  }
  final bounds = [0, ...cuts.map((c) => c * win * 2), pcm.length];
  return [
    for (var k = 0; k + 1 < bounds.length; k++)
      trimSilence(Uint8List.sublistView(pcm, bounds[k], min(bounds[k + 1], pcm.length)), rate)
  ];
}

/// 가장 긴 무음 구간 (parts-1)개의 가운데에서 잘라 parts개 조각으로 (문장 사이 쉼이 분명한 한 줄 음성을 문장별로 나눌 때)
List<Uint8List>? splitAtGaps(Uint8List pcm, int rate, int parts) {
  final lv = _levels(pcm, rate);
  final first = lv.indexWhere((v) => v >= _quiet);
  final last = lv.lastIndexWhere((v) => v >= _quiet);
  if (first < 0) return null;
  final gaps = <(int, int)>[]; // (시작 창, 길이)
  var i = first;
  while (i <= last) {
    if (lv[i] < _quiet) {
      final s = i;
      while (i <= last && lv[i] < _quiet) {
        i++;
      }
      gaps.add((s, i - s));
    } else {
      i++;
    }
  }
  if (gaps.length < parts - 1) return null;
  gaps.sort((a, b) => b.$2.compareTo(a.$2));
  final cuts = [for (final g in gaps.take(parts - 1)) g.$1 + g.$2 ~/ 2]..sort();
  return splitAtTimes(pcm, rate, [for (final c in cuts) c / 50]);
}

/// 앞뒤 무음을 잘라 내되 0.15초씩은 남긴다 (전부 무음이면 그대로)
Uint8List trimSilence(Uint8List pcm, int rate) {
  final lv = _levels(pcm, rate);
  final first = lv.indexWhere((v) => v >= _quiet);
  final last = lv.lastIndexWhere((v) => v >= _quiet);
  if (first < 0) return pcm;
  final win = rate ~/ 50;
  final pad = rate * 15 ~/ 100; // 0.15초
  final start = max(0, first * win - pad);
  final end = min(pcm.length ~/ 2, (last + 1) * win + pad);
  return Uint8List.fromList(pcm.sublist(start * 2, end * 2));
}

/// PCM16 mono 선형 보간 리샘플링 (예: TTS 24kHz → 가상 마이크 16kHz)
Uint8List resample(Uint8List pcm, int from, int to) {
  if (from == to) return pcm;
  final src = ByteData.sublistView(pcm);
  final n = pcm.length ~/ 2;
  final outN = (n * to / from).floor();
  final out = ByteData(outN * 2);
  for (var i = 0; i < outN; i++) {
    final pos = i * from / to;
    final j = pos.floor();
    final frac = pos - j;
    final a = src.getInt16(j * 2, Endian.little);
    final b = j + 1 < n ? src.getInt16((j + 1) * 2, Endian.little) : a;
    out.setInt16(i * 2, (a + (b - a) * frac).round(), Endian.little);
  }
  return out.buffer.asUint8List();
}

/// PCM16 mono 앞에 44바이트 WAV 머리말(RIFF·fmt·data)을 붙인다
Uint8List pcmToWav(Uint8List pcm, int sampleRate) {
  final h = ByteData(44);
  void ascii(int o, String s) {
    for (var i = 0; i < s.length; i++) {
      h.setUint8(o + i, s.codeUnitAt(i));
    }
  }

  ascii(0, 'RIFF');
  h.setUint32(4, 36 + pcm.length, Endian.little);
  ascii(8, 'WAVE');
  ascii(12, 'fmt ');
  h.setUint32(16, 16, Endian.little);
  h.setUint16(20, 1, Endian.little);
  h.setUint16(22, 1, Endian.little);
  h.setUint32(24, sampleRate, Endian.little);
  h.setUint32(28, sampleRate * 2, Endian.little);
  h.setUint16(32, 2, Endian.little);
  h.setUint16(34, 16, Endian.little);
  ascii(36, 'data');
  h.setUint32(40, pcm.length, Endian.little);
  return Uint8List.fromList([...h.buffer.asUint8List(), ...pcm]);
}

/// WAV 바이트 → (PCM, 샘플레이트)
(Uint8List, int) wavToPcm(Uint8List wav) =>
    (Uint8List.sublistView(wav, 44), ByteData.sublistView(wav).getUint32(24, Endian.little));

/// 비용 추정: 음성 1초 = 25토큰 × 출력 $9.00/100만 + 입력 글자 수/4 토큰 × $0.50/100만 (lite는 이보다 싸다: 상한으로 본다)
double estimateUsd(double audioSeconds, int inputChars) => audioSeconds * 25 / 1e6 * 9.0 + inputChars / 4 / 1e6 * 0.5;
