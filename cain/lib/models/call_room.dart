// ===== [구조] call_room.dart =====
// 역할: 통화방(calls/{callId}) 모델: 학생·담당자, 부서, 장학금, 언어, 상태(status), 차례(turn)
// 계층: Model
// 누가 나를 쓰나: FirebaseCallRepository, CallRepository, CallViewModel, StaffWaitingViewModel, StaffWaitingScreen
// 내가 쓰는 것: cloud_firestore(Timestamp)
// 관련 흐름: [흐름:통역통화 1] [흐름:통역통화 3] [흐름:통역통화 4] [흐름:통역통화 8]
// 수업 개념: [수업:2장 Dart] [수업:8장 실시간통신] [수업:10장 Firebase]
import 'package:cloud_firestore/cloud_firestore.dart';

/// 통화방 calls/{callId} (기획서 1-5)
/// [수업:2장 Dart] final 필드 + const 생성자. staffUid는 담당자가 받기 전 null
class CallRoom {
  final String id;
  final String studentUid;
  final String? staffUid; // 담당자가 받은 뒤에 생김
  final String staffDepartmentId;
  final String scholarshipId;
  final String studentLang; // 학생이 통화 요청 시 선택한 앱 언어
  final String staffLang; // 'ko'
  // [시험:Q10] 담당자가 받으면 CallRepository.accept 트랜잭션이 'talking'으로 바꾼다
  final String status; // 'calling' | 'talking' | 'ended'
  // [시험:Q21][시험:Q46] 차례: 듣는 폰이 마지막 문장 재생 후 재생 확인 트랜잭션(live: ackSegment / device: acknowledgeTurn)에서만 바뀐다
  final String turn; // 'student' | 'staff' ★ 차례의 유일한 기준
  final DateTime? createdAt; // serverTimestamp는 내 폰 첫 snapshot에서 null
  final bool studentReady;
  final bool staffReady;
  final bool fromCache;
  final String? pendingMessageId;
  // [흐름:통역통화 6] 문장 단위 전송(CAIN_STT=live)일 때만 쓰는 값. device 모드에서는 항상 기본값
  final String? activeTurnId; // 지금 말하는 차례 id (문장들이 같은 값을 가진다)
  final bool speakerDone; // 말하는 쪽이 차례를 끝냄 ([말 끝내기] 또는 3초 침묵)
  // [시험:Q21] 말하는 폰의 finishTurn이 기록하는 값
  final String? turnLastMessageId; // 이번 차례의 마지막 문장 id (이 문장 재생이 끝나야 turn이 넘어간다)
  final int lastPlayedSeq; // 듣는 쪽이 재생을 마친 마지막 sequence
  /// 두 폰 모두 안내 음성·마이크 준비를 마쳤는지
  bool get bothReady => studentReady && staffReady;

  const CallRoom({
    required this.id,
    required this.studentUid,
    this.staffUid,
    required this.staffDepartmentId,
    required this.scholarshipId,
    required this.studentLang,
    required this.staffLang,
    required this.status,
    required this.turn,
    this.createdAt,
    this.studentReady = false,
    this.staffReady = false,
    this.fromCache = false,
    this.pendingMessageId,
    this.activeTurnId,
    this.speakerDone = false,
    this.turnLastMessageId,
    this.lastPlayedSeq = 0,
  });

  // [이전 개념 복습: 2주차 factory fromJson, 9장 13쪽 null 검사]
  // [통신] [수업:2장 Dart] [흐름:통역통화 1] [흐름:통역통화 3] Firestore 문서(id + Map) → CallRoom
  // 이전 단계: CloudCallService.incomingSnapshots/callSnapshots → FirebaseCallRepository.watchIncoming()/watchCall() → 다음 단계: StaffWaitingViewModel._requests / CallViewModel._onRoom() [흐름:통역통화 4]
  // null 처리: createdAt은 내 폰 첫 snapshot에서 null(Timestamp?), staffUid는 받기 전 없음, 언어·turn은 없으면 기본값('en'/'ko'/'student')
  factory CallRoom.fromDoc(String id, Map<String, dynamic> json,
      {bool fromCache = false}) {
    final ts = json['createdAt'] as Timestamp?;
    return CallRoom(
      id: id,
      studentUid: json['studentUid'] as String,
      staffUid: json['staffUid'] as String?,
      staffDepartmentId: json['staffDepartmentId'] as String,
      scholarshipId: json['scholarshipId'] as String,
      studentLang: json['studentLang'] as String? ?? 'en',
      staffLang: json['staffLang'] as String? ?? 'ko',
      status: json['status'] as String,
      turn: json['turn'] as String? ?? 'student',
      createdAt: ts?.toDate(),
      studentReady: json['studentReady'] == true,
      staffReady: json['staffReady'] == true,
      fromCache: fromCache,
      pendingMessageId: json['pendingMessageId'] as String?,
      activeTurnId: json['activeTurnId'] as String?,
      speakerDone: json['speakerDone'] == true,
      turnLastMessageId: json['turnLastMessageId'] as String?,
      lastPlayedSeq: (json['lastPlayedSeq'] as num?)?.toInt() ?? 0,
    );
  }
}
