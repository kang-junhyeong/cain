// ===== [구조] call_message.dart =====
// 역할: 통화 발화 1개(calls/{callId}/messages/{auto}) 모델: 말한 사람, 원문, 번역문, 시각
// 계층: Model
// 누가 나를 쓰나: CallRepository·FirebaseCallRepository, CallViewModel, PlaybackQueue, CallScreen, TranslationRepository(Api·Demo·Script),
//               ConversationAnalysisRepository(Api·Demo·Script), FormRepository·DemoFormRepository·ApiFormRepository
// 내가 쓰는 것: cloud_firestore(Timestamp)
// 관련 흐름: [흐름:통역통화 3] [흐름:통역통화 7] [흐름:통화요약 2] [흐름:통화요약 3]
// 수업 개념: [수업:2장 Dart] [수업:8장 실시간통신] [수업:10장 Firebase]
import 'package:cloud_firestore/cloud_firestore.dart';

/// 발화 1개 calls/{callId}/messages/{auto} (기획서 1-5)
/// [수업:2장 Dart] final 필드 + const 생성자. createdAt은 서버 시각이 아직 없을 수 있어 DateTime?
/// [시험:Q18][시험:Q45] CallViewModel._messages(List<CallMessage>)의 원소 = 대화 말풍선 1개
class CallMessage {
  /// Firestore 문서 id (messageId)
  final String id;
  final String speaker; // 'student' | 'staff'
  /// 말한 사람 언어의 원문
  final String original;
  /// 상대 언어 번역문 (상대 폰이 음성으로 재생)
  final String translated;
  final DateTime? createdAt;
  final String sourceLang;
  final String targetLang;
  final int sequence;
  final String delivery; // sent | played
  // [흐름:통역통화 6] 문장 단위 전송(CAIN_STT=live)일 때만: 같은 차례의 문장 묶음 id, 차례 안 순서, 마지막 문장 여부
  final String? turnId;
  final int segmentIndex;
  final bool isLastOfTurn;

  /// 내 역할이면 원문, 상대가 말한 것이면 번역문을 돌려준다
  String textFor(String role) => speaker == role ? original : translated;

  const CallMessage({
    required this.id,
    required this.speaker,
    required this.original,
    required this.translated,
    this.createdAt,
    this.sourceLang = '',
    this.targetLang = '',
    this.sequence = 0,
    this.delivery = 'sent',
    this.turnId,
    this.segmentIndex = 0,
    this.isLastOfTurn = false,
  });

  // [이전 개념 복습: 2주차 factory fromJson, 9장 13쪽 null 검사]
  // [통신] [수업:2장 Dart] [흐름:통역통화 3] [흐름:통역통화 7] [흐름:통화요약 2] Firestore 문서(id + Map) → CallMessage
  // 이전 단계: CloudCallService.messageSnapshots/getMessages → FirebaseCallRepository.watchMessages()/getMessages() → 다음 단계: CallViewModel._onMessages() / TranslationRepository.summarize()
  // null 처리: add() 직후 내 폰 첫 snapshot에는 serverTimestamp가 아직 안 채워져 createdAt이 null → Timestamp?로 받고 ts?.toDate()
  factory CallMessage.fromDoc(String id, Map<String, dynamic> json) {
    final ts = json['createdAt'] as Timestamp?; // ★ 내 폰 첫 snapshot에서는 null
    return CallMessage(
      id: id,
      // speaker·original·translated는 sendMessage()가 항상 넣으므로 as String (null 처리 없음)
      speaker: json['speaker'] as String,
      original: json['original'] as String,
      translated: json['translated'] as String,
      createdAt: ts?.toDate(),
      sourceLang: json['sourceLang'] as String? ?? '',
      targetLang: json['targetLang'] as String? ?? '',
      sequence: json['sequence'] as int? ?? 0,
      delivery: json['delivery'] as String? ?? 'sent',
      turnId: json['turnId'] as String?,
      segmentIndex: (json['segmentIndex'] as num?)?.toInt() ?? 0,
      isLastOfTurn: json['isLastOfTurn'] == true,
    );
  }
}
