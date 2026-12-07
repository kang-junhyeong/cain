// ===== [구조] live_stt_check.dart =====
// 역할: [강의 밖] Gemini Live 받아쓰기 모델 연결 점검 스크립트 (앱 밖에서 실행, 앱 코드는 바꾸지 않음)
//       하는 일:
//       1) models 목록에서 받아쓰기 모델이 보이는지, bidiGenerateContent를 지원하는지 확인
//       2) TTS 모델로 시험 문장 음성(PCM 24kHz)을 만들고 16kHz로 바꾼다 (마이크 대신 쓸 시험 음성)
//       3) Live WebSocket에 연결 → setup → 100ms 단위로 오디오 전송 → 1.5초 무음 → audioStreamEnd
//       4) interimInputTranscription(자막) / inputTranscription(확정 문장) 수신을 출력
//       키는 env.json(또는 --define=GEMINI_API_KEY)에서 읽고 절대 출력하지 않는다. 오류 문구 속 키도 가린다.
// 계층: 개발 도구 (앱에 들어가지 않는다)
// 누가 나를 쓰나: 개발자 — cain 폴더에서
//   dart run tool/live_stt_check.dart            ← 전체 setup (languageCodes + customVocabulary + mode)
//   dart run tool/live_stt_check.dart --minimal  ← 받아쓰기 옵션 없이 연결만 (필드 오류인지 가려낼 때)
//   dart run tool/live_stt_check.dart --ko       ← 담당자 폰과 같은 ko-KR + 한국어 용어로 점검
// 내가 쓰는 것: geminiLiveSttModel·geminiTtsModel (lib/services/gemini_models.dart), http, dart:io WebSocket
//              (앱에서 같은 일을 하는 곳: LiveSttService — lib/services/live_stt_service.dart)
// 관련 흐름: [흐름:통역통화 5] (실시간 받아쓰기 연결 점검)
// 수업 개념: [강의 밖] (WebSocket·Completer·PCM 리샘플링)
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cain/services/gemini_models.dart';
import 'package:http/http.dart' as http;

/// 점검 대상 모델: 앱과 같은 상수 (gemini_models.dart의 geminiLiveSttModel. 공식 문서와 다르면 그 파일만 고친다)
const liveModel = geminiLiveSttModel;
const _base = 'https://generativelanguage.googleapis.com/v1beta';
const _wsUrl = 'wss://generativelanguage.googleapis.com/ws/'
    'google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent';
// 시험 음성 문장·받아쓰기 언어·용어 (--ko면 main에서 한국어로 바꾼다)
var _sentence =
    'Hello, I would like to apply for the campus scholarship. What documents do I need?';
var _lang = 'en-US'; // --ko: 담당자 폰과 같은 ko-KR로 점검
var _vocab = ['KOREATECH', '교내장학금', 'scholarship'];

// 키, 그리고 출력·오류 문구 속 키를 [REDACTED]로 가리는 함수
String apiKey = '';
String _redact(Object? s) =>
    apiKey.isEmpty ? '$s' : '$s'.replaceAll(apiKey, '[REDACTED]');

/// [1] 모델 목록 확인 → [2] TTS로 시험 음성 → [3~4] Live 연결·받아쓰기. 받아쓰기가 실패하면 exitCode 1
Future<void> main(List<String> args) async {
  final minimal = args.contains('--minimal');
  if (args.contains('--ko')) {
    _sentence = '신청서와 재학증명서, 성적증명서가 필요합니다. 마감은 12월 11일 오후 5시입니다.';
    _lang = 'ko-KR';
    _vocab = ['재학증명서', '성적증명서', '교내장학금'];
  }
  if (!await _loadKey()) return;

  // 1) 모델 목록
  final listed = await _checkModelListed();

  // 2) 시험 음성 만들기
  stdout.writeln('\n[2] 시험 음성 생성 ($geminiTtsModel): "$_sentence"');
  final pcm16k = await _makeTestSpeech();
  if (pcm16k == null) {
    exitCode = 1;
    return;
  }
  stdout.writeln(
      '  16kHz PCM ${pcm16k.length}바이트 (${(pcm16k.length / 32000).toStringAsFixed(1)}초)');

  // 3~4) Live 연결
  stdout.writeln('\n[3] Live 연결: models/$liveModel (${minimal ? '최소 setup' : '전체 setup'})');
  final ok = await _runLive(pcm16k, minimal: minimal);

  stdout.writeln('\n결과: 모델 목록 ${listed ? '있음' : '없음/확인 불가'}, '
      'Live 받아쓰기 ${ok ? '성공' : '실패'}');
  if (!ok) exitCode = 1;
}

/// --define 또는 env.json에서 키를 읽는다. 없으면 false
Future<bool> _loadKey() async {
  const definedKey = String.fromEnvironment('GEMINI_API_KEY');
  if (definedKey.isNotEmpty) {
    apiKey = definedKey;
    stdout.writeln('설정 출처: --define');
  } else {
    final file = File.fromUri(Platform.script.resolve('../env.json'));
    stdout.writeln('설정 출처: ${file.path}');
    if (!file.existsSync()) {
      stderr.writeln('env.json 파일 없음');
      exitCode = 1;
      return false;
    }
    final config = jsonDecode(await file.readAsString());
    apiKey = config['GEMINI_API_KEY'] as String? ?? '';
  }
  if (apiKey.isEmpty) {
    stdout.writeln('키 없음: env.json의 GEMINI_API_KEY를 채우세요.');
    exitCode = 1;
    return false;
  }
  stdout.writeln('키 로드 완료 (값 비공개)');
  return true;
}

/// models 목록에 liveModel이 있는지 (bidiGenerateContent 지원 모델도 전부 출력)
Future<bool> _checkModelListed() async {
  stdout.writeln('\n[1] 모델 목록에서 $liveModel 찾기');
  final res = await http.get(Uri.parse('$_base/models?pageSize=1000'),
      headers: {'x-goog-api-key': apiKey}).timeout(const Duration(seconds: 30));
  stdout.writeln('  statusCode=${res.statusCode}');
  if (res.statusCode != 200) {
    stdout.writeln('  ${_redact(utf8.decode(res.bodyBytes))}');
    return false;
  }
  var found = false;
  for (final m in jsonDecode(utf8.decode(res.bodyBytes))['models'] as List) {
    final name = (m['name'] as String).replaceFirst('models/', '');
    final methods = List<String>.from(m['supportedGenerationMethods'] ?? []);
    // 참고용: Live(bidi) 지원 모델 전부 출력
    if (methods.contains('bidiGenerateContent')) {
      stdout.writeln('  [bidi] $name ${name == liveModel ? '← 대상' : ''}');
    }
    if (name == liveModel) {
      found = true;
      stdout.writeln('  대상 모델 지원 메서드: $methods');
    }
  }
  if (!found) stdout.writeln('  목록에 없음 (이름이 다르거나 이 키/프로젝트에서 쓸 수 없음)');
  return found;
}

/// TTS로 영어 문장 음성을 만들어 24kHz → 16kHz PCM16 mono로 바꾼다
Future<Uint8List?> _makeTestSpeech() async {
  final res = await http
      .post(Uri.parse('$_base/models/$geminiTtsModel:generateContent'),
          headers: {'x-goog-api-key': apiKey, 'Content-Type': 'application/json'},
          body: jsonEncode({
            'contents': [
              {
                'parts': [
                  {'text': _sentence}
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
  stdout.writeln('  statusCode=${res.statusCode}');
  if (res.statusCode != 200) {
    stdout.writeln('  ${_redact(utf8.decode(res.bodyBytes))}');
    return null;
  }
  try {
    final inline = jsonDecode(utf8.decode(res.bodyBytes))['candidates'][0]
        ['content']['parts'][0]['inlineData'];
    final mime = inline['mimeType'] as String? ?? '';
    final rate =
        int.tryParse(RegExp(r'rate=(\d+)').firstMatch(mime)?.group(1) ?? '') ??
            24000;
    return _resample(base64Decode(inline['data'] as String), rate, 16000);
  } catch (e) {
    stdout.writeln('  음성 응답 해석 실패: $e');
    return null;
  }
}

/// PCM16 little-endian mono 선형 보간 리샘플링
Uint8List _resample(Uint8List pcm, int from, int to) {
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

/// Live WebSocket 연결 → setup → 오디오 전송 → 결과 대기. 자막이나 확정 문장이 하나라도 오면 true
Future<bool> _runLive(Uint8List pcm, {required bool minimal}) async {
  WebSocket ws;
  try {
    ws = await WebSocket.connect('$_wsUrl?key=$apiKey')
        .timeout(const Duration(seconds: 15));
  } catch (e) {
    stdout.writeln('  연결 실패: ${_redact(e)}');
    return false;
  }
  stdout.writeln('  WebSocket 연결됨');

  final setupDone = Completer<void>();
  final closed = Completer<void>();
  final finals = <String>[];
  var interimCount = 0;

  ws.listen((data) {
    // Live API는 JSON을 텍스트 또는 바이너리 프레임으로 보낸다
    final text = data is String ? data : utf8.decode(data as List<int>);
    Map<String, dynamic> msg;
    try {
      msg = jsonDecode(text) as Map<String, dynamic>;
    } catch (_) {
      stdout.writeln('  (JSON 아닌 메시지) ${_redact(text)}');
      return;
    }
    if (msg.containsKey('setupComplete')) {
      stdout.writeln('  setupComplete 수신');
      if (!setupDone.isCompleted) setupDone.complete();
    }
    final sc = msg['serverContent'] as Map<String, dynamic>?;
    if (sc != null) {
      final interim = sc['interimInputTranscription']?['text'];
      if (interim != null) {
        interimCount++;
        stdout.writeln('  [자막] $interim');
      }
      final fin = sc['inputTranscription']?['text'];
      if (fin != null) {
        finals.add('$fin');
        stdout.writeln('  [확정] $fin');
      }
      final other = sc.keys
          .where((k) => k != 'interimInputTranscription' && k != 'inputTranscription')
          .toList();
      if (other.isNotEmpty) stdout.writeln('  serverContent 기타 키: $other');
    }
    for (final k in msg.keys) {
      if (k != 'setupComplete' && k != 'serverContent') {
        stdout.writeln('  기타 메시지 $k: ${_redact(jsonEncode(msg[k]))}');
      }
    }
  }, onDone: () {
    stdout.writeln(
        '  연결 닫힘: code=${ws.closeCode}, reason=${_redact(ws.closeReason)}');
    if (!setupDone.isCompleted) setupDone.completeError('closed before setup');
    if (!closed.isCompleted) closed.complete();
  }, onError: (e) {
    stdout.writeln('  수신 오류: ${_redact(e)}');
  });

  // setup (지시서 §4 Phase 1-2 값): 앱 LiveSttService와 같은 필드 (model, responseModalities TEXT, inputAudioTranscription)
  final setup = <String, dynamic>{
    'model': 'models/$liveModel',
    'generationConfig': {
      'responseModalities': ['TEXT'],
    },
    'inputAudioTranscription': minimal
        ? <String, dynamic>{}
        : {
            'languageCodes': [_lang],
            'customVocabulary': _vocab,
            'mode': 'SMART',
          },
  };
  ws.add(jsonEncode({'setup': setup}));

  try {
    await setupDone.future.timeout(const Duration(seconds: 15));
  } catch (e) {
    stdout.writeln('  setup 실패: ${_redact(e)}');
    await ws.close();
    return false;
  }

  // 100ms(=3200바이트) 단위로 실시간 속도에 맞춰 보낸다
  const chunk = 3200;
  final sw = Stopwatch()..start();
  for (var i = 0; i < pcm.length; i += chunk) {
    if (closed.isCompleted) break;
    final part = pcm.sublist(i, i + chunk > pcm.length ? pcm.length : i + chunk);
    ws.add(jsonEncode({
      'realtimeInput': {
        'audio': {'data': base64Encode(part), 'mimeType': 'audio/pcm;rate=16000'}
      }
    }));
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  // 1.5초 무음을 보내 쉼(확정 이벤트)을 유도한 뒤 스트림 종료
  final silence = Uint8List(chunk);
  for (var i = 0; i < 15 && !closed.isCompleted; i++) {
    ws.add(jsonEncode({
      'realtimeInput': {
        'audio': {'data': base64Encode(silence), 'mimeType': 'audio/pcm;rate=16000'}
      }
    }));
    await Future<void>.delayed(const Duration(milliseconds: 100));
  }
  if (!closed.isCompleted) {
    ws.add(jsonEncode({
      'realtimeInput': {'audioStreamEnd': true}
    }));
  }
  stdout.writeln('  오디오 전송 끝 (${sw.elapsedMilliseconds}ms). 결과 대기 5초…');
  await Future.any([closed.future, Future<void>.delayed(const Duration(seconds: 5))]);
  if (!closed.isCompleted) await ws.close();

  stdout.writeln('  자막 $interimCount회, 확정 ${finals.length}회');
  return finals.isNotEmpty || interimCount > 0;
}
