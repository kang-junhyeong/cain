// ===== [구조] chat_message.dart =====
// 역할: AI 도우미 대화 말풍선 1개(질문 또는 답) 모델. JSON 변환 없이 메모리에서만 쓴다
// 계층: Model
// 누가 나를 쓰나: AssistantViewModel(_messages), AssistantScreen(_MessageBubble)
// 내가 쓰는 것: 없음 (순수 Dart)
// 관련 흐름: [흐름:AI도우미 4] [흐름:AI도우미 6]
// 수업 개념: [수업:2장 Dart]
/// [수업:2장 Dart] [흐름:AI도우미 4] [흐름:AI도우미 6] AssistantViewModel.send()가 질문(isUser: true)과 답(isUser: false, status·references)을 만든다 → AssistantScreen 말풍선
class ChatMessage {
  final String text;
  final bool isUser;
  final String? status;
  final List<Map<String, dynamic>> references;

  // [수업:2장 Dart] 명명된 매개변수: text·isUser는 required, status는 선택(null 가능), references는 기본값
  const ChatMessage({
    required this.text,
    required this.isUser,
    this.status,
    this.references = const [],
  });
}
