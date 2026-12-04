// ===== [구조] chat_repository.dart =====
// 역할: AI 도우미 질문→답 계약(abstract). 화면·ViewModel은 이 타입만 알고, 실제 구현은 main.dart가 고른다.
// 계층: Repository
// 누가 나를 쓰나: AssistantViewModel, AssistantScreen(context.read<ChatRepository>()), main.dart(Provider<ChatRepository>.value 등록)
// 내가 쓰는 것: ChatAnswer(models/chat_answer.dart)
// 관련 흐름: [흐름:AI도우미 5]
// 수업 개념: [수업:7장 Provider MVVM] [수업:6장 비동기HTTP]

import '../models/chat_answer.dart';

/// [구조] [수업:7장 Provider MVVM] abstract Repository 계약.
/// 구현 교체: main.dart에서 CAIN_API_BASE가 비면 DemoChatRepository, 아니면 ApiChatRepository.
/// 화면·ViewModel은 구현을 모르므로 서버 없이도 같은 코드로 시연할 수 있다.
abstract class ChatRepository {
  /// [흐름:AI도우미 5] [AI] [비동기] 질문 1개를 보내고 ChatAnswer를 Future로 받는다.
  /// 이전 단계: AssistantViewModel.send() → 다음 단계: AssistantViewModel.send()가 답/오류 처리
  /// 명명된 매개변수: required question·locale, 선택 serviceId·stepId [수업:2장 Dart]
  Future<ChatAnswer> ask({
    required String question,
    required String locale,
    String? serviceId,
    String? stepId,
  });
}
