// [강의 밖] Gemini 키·모델 단독 점검 스크립트 (앱 밖에서 실행)
// 실행 (cain 폴더에서): dart run --define=GEMINI_API_KEY=<키> tool/gemini_key_test.dart
// 앱(ai_text_service.dart, voice_service.dart)과 같은 URL·헤더·body로
// 텍스트 모델과 TTS 모델을 실제로 각각 호출해 결과를 출력한다. 키는 앞 6자리와 길이만 출력한다.
import 'dart:convert';
import 'dart:io';
import 'package:cain/services/gemini_models.dart';
import 'package:http/http.dart' as http;

const apiKey = String.fromEnvironment('GEMINI_API_KEY');
const _base = 'https://generativelanguage.googleapis.com/v1beta';
final _headers = {'x-goog-api-key': apiKey, 'Content-Type': 'application/json'};

Future<void> main() async {
  if (apiKey.isEmpty) {
    stdout.writeln('키 없음: --define=GEMINI_API_KEY=<키> 를 붙여 실행하세요.');
    exit(1);
  }
  final head = apiKey.length < 6 ? apiKey : apiKey.substring(0, 6);
  stdout.writeln('키 앞 6자리=$head..., 길이=${apiKey.length}');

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
    stdout.writeln('  답: ${text['candidates'][0]['content']['parts'][0]['text']}');
  }

  // 2) TTS 모델: voice_service.dart와 같은 body (responseModalities AUDIO + speechConfig)
  //    짧은 말("네")까지 음성이 나오는지 세 문장으로 확인한다
  var tts = <String, dynamic>{};
  for (final sentence in ['안녕하세요', '네', 'The scholarship deadline is next Friday.']) {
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
    // voice_service.dart와 같은 경로: candidates[0].content.parts[0].inlineData (없으면 음성 없음)
    final inline = res?['candidates']?[0]?['content']?['parts']?[0]?['inlineData'];
    if (inline == null) {
      stdout.writeln('  음성 없음');
      tts = {};
      break;
    }
    final bytes = base64Decode(inline['data']);
    final wav = String.fromCharCodes(bytes.take(4)) == 'RIFF';
    stdout.writeln('  mimeType=${inline['mimeType']}, ${bytes.length}바이트, WAV 머리말 ${wav ? '있음' : '없음'}');
    tts = res!;
  }

  if (text == null || tts.isEmpty) await _listCandidates();
  stdout.writeln('\n결과: 텍스트 ${text != null ? '성공' : '실패'}, TTS ${tts.isNotEmpty ? '성공' : '실패'}');
}

/// generateContent 호출. 성공하면 응답 Map, 실패하면 오류를 출력하고 null
Future<Map<String, dynamic>?> _call(String model, Map<String, dynamic> body) async {
  final res = await http
      .post(Uri.parse('$_base/models/$model:generateContent'), headers: _headers, body: jsonEncode(body))
      .timeout(const Duration(seconds: 30));
  stdout.writeln('  statusCode=${res.statusCode}');
  if (res.statusCode == 200) return jsonDecode(utf8.decode(res.bodyBytes));
  try {
    final error = jsonDecode(utf8.decode(res.bodyBytes))['error'];
    stdout.writeln('  error.status=${error['status']}');
    stdout.writeln('  error.message=${error['message']}');
  } catch (_) {
    stdout.writeln('  body=${res.body}');
  }
  return null;
}

/// 실패 시 참고: generateContent를 지원하는 flash 계열과 tts 모델 목록
Future<void> _listCandidates() async {
  final res = await http.get(Uri.parse('$_base/models?pageSize=1000'), headers: _headers);
  if (res.statusCode != 200) return;
  stdout.writeln('\n[참고] generateContent 지원 모델 (flash / tts)');
  for (final m in jsonDecode(utf8.decode(res.bodyBytes))['models'] as List) {
    final name = (m['name'] as String).replaceFirst('models/', '');
    final methods = List<String>.from(m['supportedGenerationMethods'] ?? []);
    if (methods.contains('generateContent') && (name.contains('tts') || name.contains('flash'))) {
      stdout.writeln('  $name');
    }
  }
}
