import 'dart:convert';
import 'package:http/http.dart' as http;

// 5장 askAi: 키는 실행 시 --dart-define-from-file=env.json 으로 주입
const apiKey = String.fromEnvironment('OPENAI_API_KEY');

/// 6장: 서버가 200이 아닌 상태 코드를 돌려줬을 때 던지는 예외 (P3 음성에서도 재사용)
class AiApiException implements Exception {
  final int statusCode;

  const AiApiException(this.statusCode);

  @override
  String toString() => 'AiApiException($statusCode)';
}

/// 번역·요약·정리용 AI 텍스트 호출 (5장 askAi와 같은 모양)
class AiTextService {
  // 5장 askAi: http.post → jsonDecode → output[0].content[0].text
  // [강의 밖] maxOutputTokens 선택 인자: 요약 5항목은 300토큰이면 잘릴 수 있어 요약만 늘린다
  Future<String> ask(String prompt, {int maxOutputTokens = 300}) async {
    final response = await http
        .post(
          Uri.parse('https://api.openai.com/v1/responses'),
          headers: {
            'Authorization': 'Bearer $apiKey',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'model': 'gpt-6-luna', // 5장과 동일 (키 받은 뒤 확인)
            'reasoning': {'effort': 'none'}, // 5장과 동일: output[0]이 답변이 되게
            'input': prompt,
            'max_output_tokens': maxOutputTokens,
          }),
        )
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) throw AiApiException(response.statusCode); // 6장
    final data = jsonDecode(response.body);
    return data['output'][0]['content'][0]['text'];
  }
}
