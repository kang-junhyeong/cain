// ===== [구조] api_chat_repository.dart =====
// 역할: 서버(ChatApiService)로 질문을 보내는 실제 구현. 선택 조건: main.dart에서 CAIN_API_BASE가 비어 있지 않을 때 ApiChatRepository(service: ChatApiService(baseUrl: apiBase))로 만든다.
// 계층: Repository
// 누가 나를 쓰나: main.dart(Provider<ChatRepository>.value 등록) → AssistantViewModel이 ChatRepository 타입으로 사용
// 내가 쓰는 것: ChatApiService(services/chat_api_service.dart), ChatAnswer, ChatRepository
// 관련 흐름: [흐름:앱시작 1] [흐름:AI도우미 5]
// 수업 개념: [수업:7장 Provider MVVM] [수업:6장 비동기HTTP] [수업:5장 생성형AI]

import '../models/chat_answer.dart';
import '../services/chat_api_service.dart';
import 'chat_repository.dart';

/// [구조] [수업:7장 Provider MVVM] ChatRepository의 Api 구현 (implements로 계약을 지킨다).
/// 계층 분리: HTTP는 ChatApiService, Map→모델 변환은 여기, 상태·오류 문구는 AssistantViewModel.
class ApiChatRepository implements ChatRepository {
  // 생성자로 주입받는 HTTP 서비스 (main.dart에서 baseUrl을 넣어 만든다)
  final ChatApiService _service;

  ApiChatRepository({required ChatApiService service}) : _service = service;

  /// [흐름:AI도우미 5] [AI] [수업:5장 생성형AI] 서버 AI에 질문을 보내고 답을 ChatAnswer로 바꾼다.
  /// 이전 단계: AssistantViewModel.send() → ChatApiService.postChat() → 다음 단계: AssistantViewModel.send()
  /// 오류(TimeoutException·ChatApiException)는 여기서 잡지 않고 ViewModel로 그대로 올린다.
  @override
  Future<ChatAnswer> ask({
    required String question,
    required String locale,
    String? serviceId,
    String? stepId,
  }) async {
    // [비동기] [통신] [수업:6장 비동기HTTP] http.post 결과를 jsonDecode한 Map으로 받는다 (ChatApiService.postChat)
    final map = await _service.postChat(
      question: question,
      locale: locale,
      serviceId: serviceId,
      stepId: stepId,
    );
    // [통신] Map → ChatAnswer 모델 변환 (factory fromJson)
    return ChatAnswer.fromJson(map);
  }
}
