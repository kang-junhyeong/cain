// ===== [구조] firebase_call_repository.dart =====
// 역할: Firestore로 통화방·발화를 다루는 구현. 선택 조건: 키와 상관없이 항상(main.dart: FirebaseCallRepository(service: cloudCallService), Demo 구현 없음).
// 계층: Repository
// 누가 나를 쓰나: main.dart(Provider<CallRepository>.value 등록) → ScholarshipInquiryViewModel, StaffWaitingViewModel, CallViewModel, ApplicationViewModel, CallSummaryScreen, FormReviewScreen
// 내가 쓰는 것: CloudCallService(services/cloud_call_service.dart), CallRoom.fromDoc, CallMessage.fromDoc, CallRepository
// 관련 흐름: [흐름:장학금문의 4] [흐름:통역통화 1] [흐름:통역통화 2] [흐름:통역통화 3] [흐름:통역통화 6] [흐름:통역통화 7] [흐름:통역통화 8] [흐름:통화요약 2]
// 수업 개념: [수업:7장 Provider MVVM] [수업:8장 실시간통신] [수업:6장 비동기HTTP] [수업:10장 Firebase]

import '../models/call_message.dart';
import '../models/call_room.dart';
import '../services/cloud_call_service.dart';
import 'call_repository.dart';

/// Firestore로 통화방을 다루는 구현. Firestore 문서(Map)를 CallRoom·CallMessage로 바꾼다.
/// [구조] [통신] [수업:7장 Provider MVVM] CallRepository의 firebase_ 구현.
/// Firestore 호출은 CloudCallService, 여기서는 Map ↔ 모델(CallRoom·CallMessage) 변환만 한다.
class FirebaseCallRepository implements CallRepository {
  final CloudCallService _service;

  FirebaseCallRepository({required CloudCallService service})
      : _service = service;

  @override
  String? get currentUid => _service.currentUid;

  /// [흐름:장학금문의 4] [통신] calls에 새 문서를 add하고 문서 id(callId)를 돌려준다. 로그인 전이면 StateError.
  @override
  Future<String> createCall({
    required String staffDepartmentId,
    required String scholarshipId,
    required String studentLang,
  }) async {
    final uid = _service.currentUid;
    if (uid == null) throw StateError('not signed in');
    // [통신] [비동기] Map을 직접 만들어 저장 (status 'calling', turn 'student')
    return await _service.addCall({
      'studentUid': uid,
      'staffDepartmentId': staffDepartmentId,
      'scholarshipId': scholarshipId,
      'studentLang': studentLang,
      'staffLang': 'ko',
      'status': 'calling',
      'turn': 'student',
      'studentReady': false,
      'staffReady': false,
      'lastSequence': 0,
      'pendingMessageId': null,
    });
  }

  /// [흐름:통역통화 3] [통신] [수업:8장 실시간통신] [수업:10장 Firebase] 문서 snapshots() Stream → where(존재) → map(CallRoom.fromDoc)
  @override
  Stream<CallRoom> watchCall(String callId) {
    // 문서가 없으면(삭제 등) 건너뛴다
    // [강의 밖] Stream.where: 스트림에서 조건에 맞는 값만 통과시킨다. 이유: 10장은 Firestore 쿼리의 where(필드 조건)만 다루고,
    // 스트림 자체를 거르는 Stream.where는 다루지 않는다. 문서가 없는 snapshot(data() == null)을 map 전에 걸러야 한다.
    return _service
        .callSnapshots(callId)
        .where((snap) => snap.exists)
        // [통신] 스냅샷 Map → CallRoom 모델 (fromDoc)
        .map((snap) => CallRoom.fromDoc(snap.id, snap.data()!,
            fromCache: snap.metadata.isFromCache));
  }

  /// [흐름:통역통화 1] [통신] [수업:8장 실시간통신] [수업:10장 Firebase] 부서로 들어온 요청 쿼리 snapshots() → List<CallRoom>
  // [시험:Q10] CloudCallService.incomingSnapshots(where staffDepartmentId·status 'calling' + snapshots) → List<CallRoom>
  @override
  Stream<List<CallRoom>> watchIncoming(String departmentId) {
    return _service
        .incomingSnapshots(departmentId)
        // [통신] 쿼리 결과 문서마다 CallRoom.fromDoc → 목록
        .map((query) {
      // [시연 고정] 앱을 끄는 바람에 'calling'으로 남은 예전 요청은 숨기고, 최근 10분 요청만 최신 순으로
      // createdAt이 null이면 방금 만든 요청(서버 시각이 아직 안 옴)이라 보여 준다
      final cutoff = DateTime.now().subtract(const Duration(minutes: 10));
      final rooms = query.docs
          .map((d) => CallRoom.fromDoc(d.id, d.data()))
          .where((r) => r.createdAt == null || r.createdAt!.isAfter(cutoff))
          .toList();
      rooms.sort((a, b) => (b.createdAt ?? DateTime.now())
          .compareTo(a.createdAt ?? DateTime.now()));
      return rooms;
    });
  }

  /// [흐름:통역통화 2] [통신] CloudCallService.acceptCall 트랜잭션: 아직 'calling'이면 status 'talking', staffUid 저장 (아니면 StateError)
  // [시험:Q10] 담당자 [받기]의 저장 단계 (StaffWaitingViewModel.accept()가 호출)
  @override
  Future<void> accept(String callId, String staffUid) async {
    // [강의 밖] .timeout: 20초 안에 끝나지 않으면 TimeoutException (이 파일의 다른 .timeout도 같다)
    await _service
        .acceptCall(callId, staffUid)
        .timeout(const Duration(seconds: 20));
  }

  /// [흐름:통역통화 3] [통신] CloudCallService.readyCall 트랜잭션: {role}Ready true (20초 시간 제한)
  @override
  Future<void> markReady(String callId, String role) =>
      _service.readyCall(callId, role).timeout(const Duration(seconds: 20));

  /// [흐름:통역통화 7] [통신] (폰 음성 인식 경로) CloudCallService.acknowledgeTurn 트랜잭션: delivery 'played' + turn = 내 역할
  @override
  Future<void> acknowledge(String callId, String messageId, String role) =>
      _service
          .acknowledgeTurn(callId, messageId, role)
          .timeout(const Duration(seconds: 20));

  /// [흐름:통역통화 8] [통신] update: status 'ended' → 양쪽 폰의 watchCall이 종료를 받는다
  @override
  Future<void> end(String callId) async {
    await _service.updateCall(
        callId, {'status': 'ended'}).timeout(const Duration(seconds: 20));
  }

  /// [흐름:통역통화 6] [통신] (폰 음성 인식 경로) CloudCallService.sendTurn 트랜잭션: messages/{messageId}에 set + lastSequence·pendingMessageId → messageId 반환
  @override
  Future<String> sendMessage(
    String callId, {
    required String speaker,
    required String original,
    required String translated,
    required String messageId,
    required String sourceLang,
    required String targetLang,
  }) async {
    return await _service.sendTurn(callId, messageId, {
      'speaker': speaker,
      'original': original,
      'translated': translated,
      'sourceLang': sourceLang,
      'targetLang': targetLang,
    }).timeout(const Duration(seconds: 20));
  }

  /// [흐름:통역통화 6] [통신] [강의 밖] 문장 하나를 트랜잭션으로 저장 (CloudCallService.sendSegment)
  // [시험:Q19][시험:Q20] 문장 전송 마지막 단계. 같은 messageId면 CloudCallService.sendSegment 트랜잭션이 한 번만 저장
  @override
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
  }) async {
    await _service.sendSegment(callId, messageId, {
      'speaker': speaker,
      'original': original,
      'translated': translated,
      'sourceLang': sourceLang,
      'targetLang': targetLang,
      'turnId': turnId,
      'segmentIndex': segmentIndex,
      'isLastOfTurn': false,
    }).timeout(const Duration(seconds: 20));
  }

  /// [흐름:통역통화 6] [통신] [강의 밖] 차례 끝 표시: CloudCallService.finishTurn 트랜잭션 (isLastOfTurn, speakerDone, turnLastMessageId)
  // [시험:Q21] 말하는 폰 _endLiveTurn()이 부른다. turn은 바꾸지 않고 마지막 메시지 id만 기록한다
  @override
  Future<void> finishTurn(String callId,
          {required String turnId, required String lastMessageId, required String role}) =>
      _service
          .finishTurn(callId, turnId, lastMessageId, role)
          .timeout(const Duration(seconds: 20));

  /// [흐름:통역통화 7] [통신] [강의 밖] 문장 재생 확인: CloudCallService.ackSegment 트랜잭션 (마지막 문장이면 turn 넘김)
  // [시험:Q21][시험:Q46] 듣는 폰이 재생을 마친 뒤 부른다 → 이 트랜잭션에서만 turn이 바뀐다 (live 경로)
  @override
  Future<void> ackSegment(String callId, String messageId, String role) =>
      _service.ackSegment(callId, messageId, role).timeout(const Duration(seconds: 20));

  /// [흐름:통화요약 2] [통신] [비동기] messages를 Future로 한 번 읽어 CallMessage.fromDoc 목록으로
  @override
  Future<List<CallMessage>> getMessages(String callId) async {
    final query = await _service.getMessages(callId);
    return query.docs.map((d) => CallMessage.fromDoc(d.id, d.data())).toList();
  }

  /// [흐름:통역통화 3] [흐름:통역통화 7] [통신] [수업:8장 실시간통신] [수업:10장 Firebase] messages snapshots() → List<CallMessage>
  // [시험:Q45] 상대 폰이 이 구독으로 새 발화를 받는다 (폰끼리 직접 통신하지 않음)
  @override
  Stream<List<CallMessage>> watchMessages(String callId) {
    return _service
        .messageSnapshots(callId)
        // [통신] 문서마다 CallMessage.fromDoc → 목록
        .map((query) => query.docs
            .map((d) => CallMessage.fromDoc(d.id, d.data()))
            .toList());
  }
}
