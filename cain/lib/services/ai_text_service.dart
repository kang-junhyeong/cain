import 'dart:convert';
import 'package:http/http.dart' as http;

// 5장 askAi: 키는 실행 시 --dart-define-from-file=env.json 으로 주입
const apiKey = String.fromEnvironment('GEMINI_API_KEY');

// TODO(키 확인): 모델 이름은 Google AI Studio에서 쓸 수 있는 모델로 확인
const _textModel = 'gemini-2.5-flash';

/// 6장: 서버가 200이 아닌 상태 코드를 돌려줬을 때 던지는 예외 (P3 음성에서도 재사용)
class AiApiException implements Exception {
  final int statusCode;

  const AiApiException(this.statusCode);

  @override
  String toString() => 'AiApiException($statusCode)';
}

/// Gemini 오류 응답을 화면이 쓰는 상태 코드로 맞춘다.
/// Gemini는 잘못된 키를 401이 아니라 400(API_KEY_INVALID)이나 403으로 돌려주므로
/// 화면 쪽 기존 처리(401 키 오류 / 429 사용량 초과)를 그대로 쓰도록 401로 바꾼다.
AiApiException geminiError(http.Response response) {
  final code = response.statusCode;
  if (code == 403 || (code == 400 && response.body.contains('API_KEY_INVALID'))) {
    return const AiApiException(401);
  }
  return AiApiException(code);
}

/// 번역·요약·정리용 AI 텍스트 호출 (5장 askAi와 같은 모양, Gemini API)
class AiTextService {
  // 5장 askAi 모양: http.post → jsonDecode → candidates[0].content.parts[0].text
  // [강의 밖] maxOutputTokens 선택 인자: 요약 5항목은 300토큰이면 잘릴 수 있어 요약만 늘린다
  Future<String> ask(String prompt, {int maxOutputTokens = 300}) async {
    final response = await http
        .post(
          Uri.parse('https://generativelanguage.googleapis.com/v1beta/models/$_textModel:generateContent'),
          headers: {
            'x-goog-api-key': apiKey,
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'contents': [
              {
                'parts': [
                  {'text': prompt},
                ],
              },
            ],
            'generationConfig': {
              'maxOutputTokens': maxOutputTokens,
              // 생각(thinking) 토큰이 출력 한도를 먹지 않게 끈다 (5장 effort none과 같은 목적)
              'thinkingConfig': {'thinkingBudget': 0},
            },
          }),
        )
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) throw geminiError(response); // 6장
    final data = jsonDecode(utf8.decode(response.bodyBytes));
    return data['candidates'][0]['content']['parts'][0]['text'];
  }
}
