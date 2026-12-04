// ===== [구조] chat_answer.dart =====
// 역할: AI 도우미 답(status·answer·references) 모델
// 계층: Model
// 누가 나를 쓰나: ApiChatRepository, ChatRepository, DemoChatRepository, DemoChatScripts, AssistantViewModel(결과 사용)
// 내가 쓰는 것: 없음 (순수 Dart)
// 관련 흐름: [흐름:AI도우미 5] [흐름:AI도우미 6]
// 수업 개념: [수업:2장 Dart] [수업:6장 비동기HTTP]
/// [수업:2장 Dart] final 필드 + const 생성자. references는 기본값 const []
class ChatAnswer {
  final String status;
  final String answer;
  final List<Map<String, dynamic>> references;

  const ChatAnswer({
    required this.status,
    required this.answer,
    this.references = const [],
  });

  // [통신] [AI] [수업:2장 Dart] [흐름:AI도우미 5] 이전 단계: ChatApiService.postChat()의 jsonDecode Map → ApiChatRepository.ask()에서 fromJson → 다음 단계: [흐름:AI도우미 6] AssistantViewModel.send()가 답 ChatMessage 추가
  // null 처리: 서버가 키를 빼도 `?? ''` / `?? []`로 기본값. references는 List<dynamic>을 cast로 Map 목록으로
  factory ChatAnswer.fromJson(Map<String, dynamic> json) {
    return ChatAnswer(
      status: json['status'] as String? ?? '',
      answer: json['answer'] as String? ?? '',
      references: (json['references'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>(),
    );
  }
}
