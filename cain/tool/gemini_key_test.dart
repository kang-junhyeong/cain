// ===== [구조] gemini_key_test.dart =====
// 역할: [강의 밖] Gemini 키·모델 단독 점검 스크립트 (앱 밖에서 실행)
//       앱(ai_text_service.dart, voice_service.dart)과 같은 URL·헤더·body로
//       텍스트 모델과 TTS 모델을 실제로 각각 호출한다. 키는 출력하지 않는다.
// 계층: 개발 도구 (앱에 들어가지 않는다. 이름은 _test지만 test/ 폴더 밖이라 flutter test 대상이 아니다)
// 누가 나를 쓰나: 개발자 — cain 폴더에서 dart run tool/gemini_key_test.dart
// 내가 쓰는 것: geminiTextModel·geminiTtsModel (lib/services/gemini_models.dart), geminiText·geminiAudio (lib/services/gemini_response.dart),
//              http(get·post), env.json의 GEMINI_API_KEY (또는 --define)
// 관련 흐름: 없음 (앱 실행 전 키·모델 점검. 앱에서 같은 호출은 AiTextService.ask·VoiceService.speak)
// 수업 개념: [강의 밖] (dart:io 스크립트). 요청 모양은 [수업:6장 비동기HTTP] [수업:11장 AI활용]과 같다
import 'dart:convert';
import 'dart:io';
import 'package:cain/services/gemini_models.dart';
import 'package:cain/services/gemini_response.dart';
import 'package:http/http.dart' as http;

// 키: main에서 --define 또는 env.json으로 채운다 (출력하지 않는다)
String apiKey = '';
const _base = 'https://generativelanguage.googleapis.com/v1beta';
// 요청 헤더: 전역 final은 처음 쓸 때 만들어지므로, main에서 apiKey를 채운 뒤 쓰면 키가 들어간다
final _headers = {'x-goog-api-key': apiKey, 'Content-Type': 'application/json'};

/// 키 읽기 → 모델 목록 → [1] 텍스트 호출 → [2] TTS 세 문장 호출 → 결과 출력 (하나라도 실패면 exitCode 1)
Future<void> main() async {
  // [강의 밖] 터미널의 오래된 환경변수를 피하고 스크립트 기준 env.json을 읽는다.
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
      return;
    }
    final config = jsonDecode(await file.readAsString());
    apiKey = config['GEMINI_API_KEY'] as String? ?? '';
  }
  if (apiKey.isEmpty) {
    stdout.writeln('키 없음: --define=GEMINI_API_KEY=<키> 를 붙여 실행하세요.');
    exit(1);
  }
  stdout.writeln('키 로드 완료 (값 비공개)');
  await _listCandidates();

  // 1) 텍스트 모델: ai_text_service.dart와 같은 body
  stdout.writeln('\n[1] 텍스트 $geminiTextModel');
  final text = await _call(geminiTextModel, {
    'contents': [
      {
        'parts': [
          {'text': 'hello'},
        ],
      },
    ],
    'generationConfig': {
      'maxOutputTokens': 50,
      'thinkingConfig': {'thinkingLevel': 'minimal'},
    },
  });
  if (text != null) {
    stdout.writeln(
        '  답: ${geminiText(http.Response.bytes(utf8.encode(jsonEncode(text)), 200))}');
  }

  // 2) TTS 모델: voice_service.dart와 같은 body (responseModalities AUDIO + speechConfig)
  //    짧은 말("네")까지 음성이 나오는지 세 문장으로 확인한다
  var tts = <String, dynamic>{};
  for (final sentence in [
    '안녕하세요',
    '네',
    'The scholarship deadline is next Friday.'
  ]) {
    stdout.writeln('\n[2] TTS $geminiTtsModel "$sentence"');
    final res = await _call(geminiTtsModel, {
      'contents': [
        {
          'parts': [
            {'text': sentence},
          ],
        },
      ],
      'generationConfig': {
        'responseModalities': ['AUDIO'],
        'speechConfig': {
          'voiceConfig': {
            'prebuiltVoiceConfig': {'voiceName': 'Kore'},
          },
        },
      },
    });
    // voice_service.dart와 같은 함수 geminiAudio: parts에서 inlineData(mimeType audio/…)를 찾는다
    // inline이 null = HTTP 호출 실패(res == null). 응답에 음성 조각이 없으면 geminiAudio가 FormatException을 던진다
    final inline = res == null
        ? null
        : geminiAudio(http.Response.bytes(utf8.encode(jsonEncode(res)), 200));
    if (inline == null) {
      stdout.writeln('  음성 없음');
      tts = {};
      break;
    }
    final bytes = base64Decode(inline['data']);
    final wav = String.fromCharCodes(bytes.take(4)) == 'RIFF';
    stdout.writeln(
        '  mimeType=${inline['mimeType']}, ${bytes.length}바이트, WAV 머리말 ${wav ? '있음' : '없음'}');
    tts = res!;
  }

  if (text == null || tts.isEmpty) exitCode = 1;
  stdout.writeln(
      '\n결과: 텍스트 ${text != null ? '성공' : '실패'}, TTS ${tts.isNotEmpty ? '성공' : '실패'}');
}

/// generateContent 호출. 성공하면 응답 Map, 실패하면 오류를 출력하고 null
Future<Map<String, dynamic>?> _call(
    String model, Map<String, dynamic> body) async {
  final res = await http
      .post(Uri.parse('$_base/models/$model:generateContent'),
          headers: _headers, body: jsonEncode(body))
      .timeout(const Duration(seconds: 30));
  stdout.writeln('  statusCode=${res.statusCode}');
  if (res.statusCode == 200) return jsonDecode(utf8.decode(res.bodyBytes));
  try {
    final error = jsonDecode(utf8.decode(res.bodyBytes))['error'];
    stdout.writeln('  error.status=${error['status']}');
    stdout.writeln(
        '  error.message=${error['message']}'.replaceAll(apiKey, '[REDACTED]'));
  } catch (_) {
    stdout.writeln('  오류 응답을 JSON으로 읽을 수 없음');
  }
  return null;
}

/// 실패 시 참고: generateContent를 지원하는 flash 계열과 tts 모델 목록
Future<void> _listCandidates() async {
  final res = await http
      .get(Uri.parse('$_base/models?pageSize=1000'), headers: _headers)
      .timeout(const Duration(seconds: 30));
  stdout.writeln('[모델 조회] statusCode=${res.statusCode}');
  if (res.statusCode != 200) return;
  stdout.writeln('\n[참고] generateContent 지원 모델 (flash / tts)');
  for (final m in jsonDecode(utf8.decode(res.bodyBytes))['models'] as List) {
    final name = (m['name'] as String).replaceFirst('models/', '');
    final methods = List<String>.from(m['supportedGenerationMethods'] ?? []);
    if (methods.contains('generateContent') &&
        (name.contains('tts') || name.contains('flash'))) {
      stdout.writeln('  $name');
    }
  }
}
