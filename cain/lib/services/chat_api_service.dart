// ===== [구조] chat_api_service.dart =====
// 역할: FastAPI 서버의 /api/v1/chat에 질문을 보내고 답 JSON(Map)을 돌려주는 HTTP 서비스 (AI 도우미)
// 계층: Service
// 누가 나를 쓰나: ApiChatRepository (main.dart에서 CAIN_API_BASE가 있을 때 ChatApiService(baseUrl: ...) 생성), AssistantViewModel(ChatApiException 상태 코드 분기)
// 내가 쓰는 것: http, dart:convert(jsonEncode/jsonDecode), dart:async(TimeoutException)
// 관련 흐름: [흐름:AI도우미 5]
// 수업 개념: [수업:6장 비동기HTTP] [수업:5장 생성형AI] [수업:2장 Dart]
import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;

/// 서버가 200이 아닌 상태 코드를 돌려줬을 때 던지는 예외
/// [통신] [수업:6장 비동기HTTP] statusCode를 담아 던진다 → AssistantViewModel.send()가 409(aiVersionMismatch)·429(aiRateLimited)·기타 문구를 고른다
class ChatApiException implements Exception {
  final int statusCode;

  const ChatApiException(this.statusCode);

  @override
  String toString() => 'ChatApiException($statusCode)';
}

/// [구조] [AI] 서버 주소(baseUrl)만 알고 HTTP 요청·상태 코드 확인·jsonDecode만 한다 (ChatAnswer 변환은 ApiChatRepository)
class ChatApiService {
  // 앱 콘텐츠 버전: body에 함께 보낸다. 서버가 409를 돌려주면 AssistantViewModel이 버전 불일치 문구를 보인다
  static const _contentVersion = '2026.11.03.1';
  // [비동기] 응답 대기 상한 30초
  static const _timeout = Duration(seconds: 30);

  // [수업:2장 Dart] 생성자 명명된 매개변수(required this.baseUrl)로 받는 서버 주소 (CAIN_API_BASE)
  final String baseUrl;

  const ChatApiService({required this.baseUrl});

  /// [AI] [통신] [비동기] [흐름:AI도우미 5] 질문을 서버로 보내고 답 JSON을 Map으로 돌려준다.
  /// 이전 단계: AssistantViewModel.send() → ApiChatRepository.ask() → postChat() → 다음 단계: ApiChatRepository.ask()의 ChatAnswer.fromJson(map) → [흐름:AI도우미 6] AssistantViewModel.send()
  /// 매개변수: question·locale 필수, serviceId·stepId는 안내 단계에서 열었을 때만 (명명된 매개변수, null 가능)
  Future<Map<String, dynamic>> postChat({
    required String question,
    required String locale,
    String? serviceId,
    String? stepId,
  }) async {
    // [통신] [비동기] [수업:6장 비동기HTTP] await http.post로 서버 응답을 기다린다
    final response = await http
        .post(
          Uri.parse('$baseUrl/api/v1/chat'),
          // [통신] body가 JSON이라고 알리는 헤더
          headers: {'Content-Type': 'application/json'},
          // [통신] [AI] body: 질문·언어·콘텐츠 버전·현재 화면 문맥(context)을 jsonEncode로 JSON 문자열로
          body: jsonEncode({
            'question': question,
            'locale': locale,
            'contentVersion': _contentVersion,
            'context': {
              'serviceId': serviceId,
              'stepId': stepId,
            },
          }),
        )
        // [비동기] 30초 안에 응답이 없으면 TimeoutException → AssistantViewModel이 aiTimeout 문구
        .timeout(_timeout,
            onTimeout: () => throw TimeoutException('chat request', _timeout));

    // [통신] [수업:6장 비동기HTTP] 상태 코드 확인: 200이 아니면 ChatApiException
    if (response.statusCode != 200) {
      throw ChatApiException(response.statusCode);
    }
    // [통신] [수업:6장 비동기HTTP] jsonDecode: JSON 문자열 → Map<String, dynamic> (status·answer·references)
    return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  }
}
