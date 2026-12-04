// ===== [구조] cloud_call_service.dart =====
// 역할: Firebase Auth(익명 로그인)와 Firestore(users, calls, messages, form) 읽기·쓰기를 한 클래스에 모은 서비스
// 계층: Service
// 누가 나를 쓰나: ProfileRepository, FirebaseCallRepository, DemoFormRepository (main.dart에서 CloudCallService() 1개를 만들어 함께 넘김)
// 내가 쓰는 것: firebase_auth(FirebaseAuth), cloud_firestore(FirebaseFirestore, FieldValue.serverTimestamp)
// 관련 흐름: [흐름:앱시작 5] [흐름:가입 4] [흐름:장학금문의 4] [흐름:통역통화 1] [흐름:통역통화 2] [흐름:통역통화 3] [흐름:통역통화 6] [흐름:통역통화 7] [흐름:통역통화 8] [흐름:통화요약 2] [흐름:신청서작성 1] [흐름:신청서작성 2] [흐름:신청서작성 5] [흐름:신청서작성 6]
// 수업 개념: [수업:8장 실시간통신] [수업:6장 비동기HTTP] [수업:2장 Dart]
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Firebase 호출을 한 클래스에 모은다. (10장 28쪽: CloudPhotoService와 같은 역할)
/// 화면·ViewModel은 이 클래스를 직접 쓰지 않고 Repository를 거친다.
/// [구조] [통신] Repository만 이 클래스를 쓰고, Map ↔ 모델 변환은 Repository가 한다
class CloudCallService {
  // [통신] Firebase 객체는 앱 전체에 하나(instance)를 가져다 쓴다
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // 10장 29쪽: 로그인된 사용자의 uid (없으면 null)
  // [수업:2장 Dart] getter + ?. : 로그인 전이면 currentUser가 null이라 uid도 null
  String? get currentUid => _auth.currentUser?.uid;

  // 10장 29쪽: 익명 로그인
  // [통신] [비동기] [흐름:앱시작 5] 이전 단계: ProfileRepository.ensureSignedIn()(uid가 null일 때) → 다음 단계: getUserDoc(uid)
  Future<String> signInAnonymously() async {
    // [비동기] await: 로그인이 끝날 때까지 기다린 뒤 uid를 꺼낸다 (user!: 로그인 성공 직후라 null이 아님)
    final credential = await _auth.signInAnonymously();
    return credential.user!.uid;
  }

  // 10장 32쪽: Future로 문서 한 번 받기. 문서가 없으면 null
  // [통신] [비동기] [흐름:앱시작 5] 이전 단계: ProfileRepository.load() → ensureSignedIn() → 다음 단계: UserProfile.fromJson(data) (null이면 가입 전 → RoleSelectScreen)
  Future<Map<String, dynamic>?> getUserDoc(String uid) async {
    // [통신] users/{uid} 문서를 get()으로 한 번 읽는다
    final snapshot = await _db.collection('users').doc(uid).get();
    if (!snapshot.exists) return null;
    return snapshot.data();
  }

  // 10장 30쪽: doc(id).set()으로 사용자 1명 = 문서 1개 저장
  // [통신] [비동기] [흐름:가입 4] 이전 단계: ProfileViewModel.save() → ProfileRepository.save()(profile.toJson()) → 다음 단계: [흐름:가입 5] ProfileViewModel이 _profile 갱신·notifyListeners
  Future<void> setUserDoc(String uid, Map<String, dynamic> data) async {
    // [통신] set(): 문서 전체를 덮어쓴다
    await _db.collection('users').doc(uid).set(data);
  }

  // ───────── 통화방 calls (기획서 1-5) ─────────

  // 10장 30쪽: add()로 새 문서, 자동 id를 돌려준다
  // [통신] [비동기] [흐름:장학금문의 4] 이전 단계: ScholarshipInquiryViewModel.startCall() → FirebaseCallRepository.createCall()(status 'calling', turn 'student') → 다음 단계: callId 반환 → DemoFormRepository.initFromProfile() → [흐름:장학금문의 5] CallScreen
  Future<String> addCall(Map<String, dynamic> data) async {
    // [통신] add(): 자동 id 문서 생성. ...data로 Map을 펼치고 서버 시각(createdAt)을 붙인다 (내 폰 첫 snapshot에서는 아직 null일 수 있음)
    final ref = await _db.collection('calls').add({
      ...data,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  // 10장 30쪽: update()로 일부 필드만 바꾼다
  // [통신] [비동기] [흐름:통역통화 2] [흐름:통역통화 7] [흐름:통역통화 8] FirebaseCallRepository가 부른다
  // - 통역통화 2: StaffWaitingViewModel.accept() → FirebaseCallRepository.accept()(status 'talking', staffUid) → 다음: CallScreen(role: 'staff')
  // - 통역통화 7: CallViewModel._drainQueue() → FirebaseCallRepository.setTurn()({'turn': role}) → 다음: _checkMyTurn()
  // - 통역통화 8: CallViewModel.end() → FirebaseCallRepository.end()(status 'ended') → 다음: 양쪽 callSnapshots → _onRoom() → _endLocal()
  Future<void> updateCall(String callId, Map<String, dynamic> data) async {
    // [통신] update(): 넘긴 필드만 바꾼다
    await _db.collection('calls').doc(callId).update(data);
  }

  // 10장 32쪽: snapshots()로 문서 하나를 계속 받는다
  // [통신] [수업:8장 실시간통신] [흐름:통역통화 3] 이전 단계: CallViewModel.start() → FirebaseCallRepository.watchCall() → 다음 단계: CallRoom.fromDoc → CallViewModel._onRoom() [흐름:통역통화 4]
  Stream<DocumentSnapshot<Map<String, dynamic>>> callSnapshots(String callId) {
    // [통신] [수업:8장 실시간통신] snapshots(): 문서가 바뀔 때마다 새 값을 흘려보내는 Stream
    return _db
        .collection('calls')
        .doc(callId)
        .snapshots(includeMetadataChanges: true);
  }

  Future<void> acceptCall(String callId, String staffUid) async {
    final ref = _db.collection('calls').doc(callId);
    await _db.runTransaction((tx) async {
      final data = (await tx.get(ref)).data();
      if (data == null ||
          data['status'] != 'calling' ||
          staffUid != currentUid) {
        throw StateError('Call is no longer available');
      }
      tx.update(ref, {'status': 'talking', 'staffUid': staffUid});
    });
  }

  Future<void> readyCall(String callId, String role) async {
    final ref = _db.collection('calls').doc(callId);
    await _db.runTransaction((tx) async {
      final data = (await tx.get(ref)).data();
      if (data == null ||
          data['status'] != 'talking' ||
          data['${role}Uid'] != currentUid) {
        throw StateError('Inactive participant');
      }
      tx.update(ref, {'${role}Ready': true});
    });
  }

  /// A stable client ID makes retrying an uncertain write idempotent.
  /// Sequence, message and pending turn are committed together.
  Future<String> sendTurn(
      String callId, String messageId, Map<String, dynamic> message) async {
    final roomRef = _db.collection('calls').doc(callId);
    final msgRef = roomRef.collection('messages').doc(messageId);
    await _db.runTransaction((tx) async {
      final room = (await tx.get(roomRef)).data();
      final existing = await tx.get(msgRef);
      final speaker = message['speaker'];
      if (room == null || room['${speaker}Uid'] != currentUid) {
        throw StateError('Invalid participant');
      }
      if (existing.exists) return;
      if (room['status'] != 'talking' ||
          room['turn'] != speaker ||
          room['pendingMessageId'] != null ||
          room['studentReady'] != true ||
          room['staffReady'] != true) {
        throw StateError('Turn is not available');
      }
      final sequence = (room['lastSequence'] as int? ?? 0) + 1;
      tx.set(msgRef, {
        ...message,
        'sequence': sequence,
        'delivery': 'sent',
        'createdAt': FieldValue.serverTimestamp()
      });
      tx.update(
          roomRef, {'lastSequence': sequence, 'pendingMessageId': messageId});
    });
    return messageId;
  }

  /// Playback acknowledgment and ownership transfer are atomic.
  Future<void> acknowledgeTurn(
      String callId, String messageId, String role) async {
    final roomRef = _db.collection('calls').doc(callId);
    final msgRef = roomRef.collection('messages').doc(messageId);
    await _db.runTransaction((tx) async {
      final room = (await tx.get(roomRef)).data();
      final message = (await tx.get(msgRef)).data();
      if (room == null ||
          message == null ||
          room['${role}Uid'] != currentUid ||
          message['speaker'] == role) {
        throw StateError('Invalid recipient');
      }
      if (message['delivery'] == 'played') return;
      if (room['status'] != 'talking' ||
          room['pendingMessageId'] != messageId) {
        throw StateError('Inactive message');
      }
      tx.update(msgRef,
          {'delivery': 'played', 'playedAt': FieldValue.serverTimestamp()});
      tx.update(roomRef, {'turn': role, 'pendingMessageId': null});
    });
  }

  // 10장 32쪽: where + snapshots로 실시간 목록 (같다 조건 2개라 복합 색인 불필요)
  // [통신] [수업:8장 실시간통신] [흐름:통역통화 1] 이전 단계: StaffWaitingViewModel.start() → FirebaseCallRepository.watchIncoming() → 다음 단계: CallRoom.fromDoc 목록 → _requests → notifyListeners
  Stream<QuerySnapshot<Map<String, dynamic>>> incomingSnapshots(
      String departmentId) {
    return _db
        .collection('calls')
        // [통신] where 조건: 내 부서 + 아직 받지 않은('calling') 통화만
        .where('staffDepartmentId', isEqualTo: departmentId)
        .where('status', isEqualTo: 'calling')
        .snapshots();
  }

  // 10장 30쪽: 하위 컬렉션 messages에 add(), 자동 id를 돌려준다
  // [통신] [비동기] [흐름:통역통화 6] 이전 단계: CallViewModel._finishTurn() → TranslationRepository.translate() → FirebaseCallRepository.sendMessage() → 다음 단계: 상대 폰 messageSnapshots → _onMessages() [흐름:통역통화 7]
  Future<String> addMessage(String callId, Map<String, dynamic> data) async {
    // [통신] 하위 컬렉션 calls/{callId}/messages에 발화 1개 저장 + 서버 시각 createdAt
    final ref =
        await _db.collection('calls').doc(callId).collection('messages').add({
      ...data,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  // 10장 32쪽: Future로 한 번 받기 (요약용 대화 전체)
  // [통신] [비동기] [흐름:통화요약 2] 이전 단계: _CallSummaryScreenState._load() → FirebaseCallRepository.getMessages() → 다음 단계: CallMessage.fromDoc 목록 → TranslationRepository.summarize() [흐름:통화요약 3]
  Future<QuerySnapshot<Map<String, dynamic>>> getMessages(String callId) {
    // [통신] orderBy('createdAt'): 말한 순서대로 정렬해 get()으로 한 번 읽는다
    return _db
        .collection('calls')
        .doc(callId)
        .collection('messages')
        .orderBy('createdAt')
        .get();
  }

  // ───────── 신청서 calls/{id}/form/current (기획서 1-5) ─────────

  // [수업:2장 Dart] => 한 줄 함수: 신청서 문서 경로 calls/{callId}/form/current 를 한 곳에서 만든다
  DocumentReference<Map<String, dynamic>> _formDoc(String callId) =>
      _db.collection('calls').doc(callId).collection('form').doc('current');

  // 10장 30쪽: set()
  // [통신] [비동기] [흐름:장학금문의 4] 이전 단계: ScholarshipInquiryViewModel.startCall() → DemoFormRepository.initFromProfile()(가입 정보로 칸 채움, status 'filling') → 다음 단계: [흐름:장학금문의 5] CallScreen
  Future<void> setForm(String callId, Map<String, dynamic> data) async {
    await _formDoc(callId).set(data);
  }

  // 10장 30쪽: update() — 'fields.xxx' 점 표기로 칸 하나만 바꾼다
  // [통신] [비동기] [흐름:신청서작성 1] [흐름:신청서작성 5] [흐름:신청서작성 6] DemoFormRepository가 부른다
  // - 신청서작성 1: CallViewModel._updateForm() → updateFromMessage()(키워드로 칸 채움) → 다음: formSnapshots → FormLivePanel 갱신
  // - 신청서작성 5: ApplicationViewModel.confirm() → saveStudentAnswers() → 다음: _openReview() → FormReviewScreen
  // - 신청서작성 6: buildFile()이 PDF 저장 뒤 {'status': 'ready'}
  Future<void> updateForm(String callId, Map<String, dynamic> data) async {
    await _formDoc(callId).update(data);
  }

  // 10장 32쪽: Future로 한 번 받기. 문서가 없으면 null
  // [통신] [비동기] [흐름:신청서작성 6] DemoFormRepository.updateFromMessage()(이미 채운 칸 확인)·buildFile()(칸 값 → FormFillService.fillBytes)이 읽는다
  Future<Map<String, dynamic>?> getForm(String callId) async {
    // [통신] get()으로 한 번 읽기. 문서가 없으면 null을 돌려 Repository가 처리
    final snapshot = await _formDoc(callId).get();
    if (!snapshot.exists) return null;
    return snapshot.data();
  }

  // 10장 32쪽: snapshots()로 계속 받기
  // [통신] [수업:8장 실시간통신] [흐름:신청서작성 1] [흐름:신청서작성 2] DemoFormRepository.watchForm() → ApplicationForm.fromJson → 통화 중 CallViewModel(학생)·FormLivePanel / ApplicationViewModel.start()의 listen
  Stream<DocumentSnapshot<Map<String, dynamic>>> formSnapshots(String callId) {
    return _formDoc(callId).snapshots();
  }

  // 10장 27·32쪽: orderBy 필드 1개는 자동 색인으로 충분
  // [통신] [수업:8장 실시간통신] [흐름:통역통화 3] [흐름:통역통화 7] 이전 단계: CallViewModel.start() → FirebaseCallRepository.watchMessages() → 다음 단계: CallMessage.fromDoc 목록 → CallViewModel._onMessages() → _drainQueue()
  Stream<QuerySnapshot<Map<String, dynamic>>> messageSnapshots(String callId) {
    return _db
        .collection('calls')
        .doc(callId)
        .collection('messages')
        .orderBy('createdAt')
        .snapshots();
  }
}
