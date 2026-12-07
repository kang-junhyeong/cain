// ===== [구조] call_repository.dart =====
// 역할: 통화방(calls/{id})과 발화(messages) 계약(abstract). main.dart는 Demo 없이 항상 FirebaseCallRepository(service: cloudCallService)를 넣는다.
// 계층: Repository
// 누가 나를 쓰나: ScholarshipInquiryViewModel(createCall), StaffWaitingViewModel(currentUid·watchIncoming·accept), CallViewModel(watchCall·watchMessages·markReady·sendMessage·acknowledge·sendSegment·finishTurn·ackSegment·end), CallSummaryScreen(getMessages), ApplicationViewModel·FormReviewScreen(watchCall.first), main.dart
// 내가 쓰는 것: CallRoom, CallMessage
// 관련 흐름: [흐름:장학금문의 4] [흐름:통역통화 1] [흐름:통역통화 2] [흐름:통역통화 3] [흐름:통역통화 6] [흐름:통역통화 7] [흐름:통역통화 8] [흐름:통화요약 2]
// 수업 개념: [수업:7장 Provider MVVM] [수업:8장 실시간통신] [수업:6장 비동기HTTP] [수업:10장 Firebase]

import '../models/call_message.dart';
import '../models/call_room.dart';

/// 통화방 계약. 기획서 1-2: Demo 없이 FirebaseCallRepository만 쓴다.
/// [구조] [수업:7장 Provider MVVM] abstract Repository 계약.
/// Stream을 돌려주는 메서드는 Firestore 실시간 구독이다 [수업:8장 실시간통신] [수업:10장 Firebase].
abstract class CallRepository {
  /// 로그인한 내 uid (P1에서 익명 로그인 완료)
  String? get currentUid;

  /// 학생이 통화를 요청한다. status 'calling', turn 'student'로 만들고 callId를 돌려준다.
  /// [흐름:장학금문의 4] ScholarshipInquiryViewModel.startCall()이 호출한다.
  // [시험:Q09] startCall: createCall → FormRepository.initFromProfile → CallScreen(role: 'student')
  Future<String> createCall({
    required String staffDepartmentId,
    required String scholarshipId,
    required String studentLang,
  });

  /// [흐름:통역통화 3] [비동기] 통화방 1개 실시간 구독 (CallViewModel.start()에서 listen, 신청서 화면들은 .first로 한 번)
  // [시험:Q24] CallViewModel.start()가 listen하는 구독 (watchCall)
  Stream<CallRoom> watchCall(String callId);

  /// 담당자 부서로 들어온 'calling' 요청 목록
  /// [흐름:통역통화 1] StaffWaitingViewModel.start()가 listen한다 [수업:8장 실시간통신] [수업:10장 Firebase]
  // [시험:Q10] 담당자 요청 받기 1단계: watchIncoming(departmentId) = Firestore where(부서·'calling') + snapshots()
  Stream<List<CallRoom>> watchIncoming(String departmentId);

  /// 담당자가 받는다: status 'talking', staffUid 저장
  /// [흐름:통역통화 2] StaffWaitingViewModel.accept()가 호출한다.
  /// 구현은 CloudCallService.acceptCall 트랜잭션: 아직 'calling'인 요청만 받는다 (이미 받은 요청이면 StateError)
  // [시험:Q10] [받기] → _WaitingBody._accept() → StaffWaitingViewModel.accept() → accept(트랜잭션, status 'talking')
  Future<void> accept(String callId, String staffUid);

  /// [흐름:통역통화 3] 내 폰 준비 완료: {role}Ready true (두 폰 다 true여야 발화를 보낼 수 있다)
  Future<void> markReady(String callId, String role);

  /// [흐름:통역통화 7] (폰 음성 인식 경로) 발화 재생 확인: delivery 'played' + turn을 내 역할로 넘긴다 (트랜잭션)
  Future<void> acknowledge(String callId, String messageId, String role);

  /// [흐름:통역통화 8] status 'ended' (CallViewModel.end())
  // [시험:Q23] status 'ended' → 양쪽 watchCall → CallState.ended → 화면 _onVmChanged가 이동
  Future<void> end(String callId);

  /// 발화를 보내고 messageId를 돌려준다 (신청서 칸의 근거로 저장)
  /// [흐름:통역통화 6] (폰 음성 인식 경로) CallViewModel._sendCurrent()가 번역 뒤 호출한다. (CAIN_STT=live는 sendSegment)
  Future<String> sendMessage(
    String callId, {
    required String speaker,
    required String original,
    required String translated,
    required String messageId,
    required String sourceLang,
    required String targetLang,
  });

  // ───────── 문장 단위 전송 (CAIN_STT=live) ─────────

  /// [흐름:통역통화 6] 문장 하나 전송 (트랜잭션: 메시지 + lastSequence + activeTurnId + pendingMessageId).
  /// 같은 messageId 재전송은 무시(멱등). 말하는 쪽이 segmentIndex 순서대로 하나씩 기다리며 부른다
  // [시험:Q19][시험:Q20][시험:Q45] _pumpSegments → translate → sendSegment (calls/{id}/messages 저장, 같은 messageId는 한 번만)
  Future<void> sendSegment(
    String callId, {
    required String messageId,
    required String turnId,
    required int segmentIndex,
    required String speaker,
    required String original,
    required String translated,
    required String sourceLang,
    required String targetLang,
  });

  /// [흐름:통역통화 6] 차례 끝: 마지막 문장에 isLastOfTurn, 방에 speakerDone + turnLastMessageId
  // [시험:Q21] 말하는 폰: CallViewModel._endLiveTurn() → finishTurn(마지막 메시지 id 기록). turn은 여기서 바뀌지 않는다
  Future<void> finishTurn(String callId,
      {required String turnId, required String lastMessageId, required String role});

  /// [흐름:통역통화 7] 문장 재생 확인: delivery 'played' + lastPlayedSeq.
  /// ★ 이번 차례의 마지막 문장(turnLastMessageId)이고 speakerDone이면 같은 트랜잭션에서 turn을 넘긴다 (turn을 바꾸는 유일한 곳)
  /// ('유일한 곳'은 CAIN_STT=live 기준. 폰 음성 인식 경로에서는 acknowledge()가 turn을 넘긴다)
  // [시험:Q21][시험:Q46] 듣는 폰: 마지막 문장 재생 뒤 ackSegment 트랜잭션에서 turn을 자기 역할로 바꾼다
  Future<void> ackSegment(String callId, String messageId, String role);

  /// [흐름:통역통화 3] [흐름:통역통화 7] 발화 목록 실시간 구독 → 상대 폰 CallViewModel._onMessages()
  // [시험:Q24][시험:Q45] 상대 폰이 watchMessages(snapshots)로 받아 PlaybackQueue에 넣고 재생한다
  Stream<List<CallMessage>> watchMessages(String callId);

  /// 대화 전체를 한 번 읽는다 (통화 요약용)
  /// [흐름:통화요약 2] _CallSummaryScreenState._load()가 호출한다.
  Future<List<CallMessage>> getMessages(String callId);
}
