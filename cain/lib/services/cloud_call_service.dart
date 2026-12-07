// ===== [구조] cloud_call_service.dart =====
// 역할: Firebase Auth(익명 로그인)와 Firestore(calls/{id}, calls/{id}/messages, calls/{id}/form/current, calls/{id}/analysis/current) 읽기·쓰기를 한 클래스에 모은 서비스
//       (users 컬렉션은 쓰지 않는다: 프로필은 ProfileRepository의 시연용 고정 값)
// 계층: Service
// 누가 나를 쓰나: ProfileRepository(currentUid·signInAnonymously), FirebaseCallRepository(통화방·메시지·차례),
//   DemoFormRepository(form/current)·ApiFormRepository(form/current + analysis/current) (main.dart에서 CloudCallService() 1개를 만들어 함께 넘김)
// 내가 쓰는 것: firebase_auth(FirebaseAuth), cloud_firestore(FirebaseFirestore, runTransaction, FieldValue.serverTimestamp)
// 관련 흐름: [흐름:앱시작 4] [흐름:장학금문의 4] [흐름:통역통화 1] [흐름:통역통화 2] [흐름:통역통화 3] [흐름:통역통화 6] [흐름:통역통화 7] [흐름:통역통화 8] [흐름:통화요약 2] [흐름:신청서작성 1] [흐름:신청서작성 2] [흐름:신청서작성 5] [흐름:신청서작성 6]
// 수업 개념: [수업:8장 실시간통신] [수업:6장 비동기HTTP] [수업:2장 Dart] [수업:10장 Firebase]
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Firebase 호출을 한 클래스에 모은다. (10장 28쪽: CloudPhotoService와 같은 역할)
/// 화면·ViewModel은 이 클래스를 직접 쓰지 않고 Repository를 거친다.
/// [구조] [통신] Repository만 이 클래스를 쓰고, Map ↔ 모델 변환은 Repository가 한다
// [시험:Q42][시험:Q45] cloud_firestore로 두 폰의 공유 상태(calls/{id}, messages, form/current, analysis/current)를 저장·실시간 수신
class CloudCallService {
  // [통신] Firebase 객체는 앱 전체에 하나(instance)를 가져다 쓴다
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // 10장 29쪽: 로그인된 사용자의 uid (없으면 null)
  // [수업:2장 Dart] getter + ?. : 로그인 전이면 currentUser가 null이라 uid도 null
  String? get currentUid => _auth.currentUser?.uid;

  // 10장 29쪽: 익명 로그인
  // [통신] [비동기] [흐름:앱시작 4] 이전 단계: ProfileRepository.ensureSignedIn()(uid가 null일 때) → 다음 단계: ProfileRepository.load()가 시연용 프로필 반환
  Future<String> signInAnonymously() async {
    // [비동기] await: 로그인이 끝날 때까지 기다린 뒤 uid를 꺼낸다 (user!: 로그인 성공 직후라 null이 아님)
    // [시험:Q02] ProfileViewModel.load → ProfileRepository가 부르는 익명 로그인
    final credential = await _auth.signInAnonymously();
    return credential.user!.uid;
  }

  // ───────── 통화방 calls (기획서 1-5) ─────────

  // 10장 30쪽: add()로 새 문서, 자동 id를 돌려준다
  // [통신] [비동기] [흐름:장학금문의 4] 이전 단계: ScholarshipInquiryViewModel.startCall() → FirebaseCallRepository.createCall()(status 'calling', turn 'student') → 다음 단계: callId 반환 → DemoFormRepository.initFromProfile() → [흐름:장학금문의 5] CallScreen
  // [시험:Q09][시험:Q42] 통화 요청 = calls 컬렉션에 새 문서 add (callId = 자동 id)
  Future<String> addCall(Map<String, dynamic> data) async {
    // [통신] add(): 자동 id 문서 생성. ...data로 Map을 펼치고 서버 시각(createdAt)을 붙인다 (내 폰 첫 snapshot에서는 아직 null일 수 있음)
    final ref = await _db.collection('calls').add({
      ...data,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  // 10장 30쪽: update()로 일부 필드만 바꾼다
  // [통신] [비동기] [흐름:통역통화 8] FirebaseCallRepository가 부른다
  // - 통역통화 8: CallViewModel.end() → FirebaseCallRepository.end()(status 'ended') → 다음: 양쪽 callSnapshots → _onRoom() → _endLocal()
  Future<void> updateCall(String callId, Map<String, dynamic> data) async {
    // [통신] update(): 넘긴 필드만 바꾼다
    await _db.collection('calls').doc(callId).update(data);
  }

  // 10장 32쪽: snapshots()로 문서 하나를 계속 받는다
  // [통신] [수업:8장 실시간통신] [수업:10장 Firebase] [흐름:통역통화 3] 이전 단계: CallViewModel.start() → FirebaseCallRepository.watchCall() → 다음 단계: CallRoom.fromDoc → CallViewModel._onRoom() [흐름:통역통화 4]
  // [시험:Q24][시험:Q42] watchCall이 구독하는 calls/{id} 문서 snapshots
  Stream<DocumentSnapshot<Map<String, dynamic>>> callSnapshots(String callId) {
    // [통신] [수업:8장 실시간통신] [수업:10장 Firebase] snapshots(): 문서가 바뀔 때마다 새 값을 흘려보내는 Stream
    return _db
        .collection('calls')
        .doc(callId)
        .snapshots(includeMetadataChanges: true);
  }

  /// [흐름:통역통화 2] [통신] [강의 밖] 담당자 [받기]: 트랜잭션으로 아직 'calling'인지 확인하고 status 'talking' + staffUid 저장
  /// (두 담당자가 동시에 눌러도 한 명만 성공. 이미 받은 요청이면 StateError)
  // [시험:Q10] FirebaseCallRepository.accept → acceptCall: runTransaction, status 'calling' → 'talking'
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

  /// [통신] [강의 밖] 안내 음성을 마친 폰이 {role}Ready: true를 저장 (양쪽이 준비돼야 sendTurn·sendSegment 가능). FirebaseCallRepository.markReady가 부른다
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
  /// [흐름:통역통화 6] [강의 밖] (CAIN_STT=device 경로) 차례 단위 메시지 1개 저장. FirebaseCallRepository.sendMessage가 부른다. 같은 messageId면 한 번만 저장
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
  /// [흐름:통역통화 7] [강의 밖] (CAIN_STT=device 경로) 재생 확인 + turn을 듣던 쪽 역할로 넘김. FirebaseCallRepository.acknowledge가 부른다
  // [시험:Q21][시험:Q46] device 경로에서 turn을 바꾸는 곳 (live 기본 경로는 아래 ackSegment)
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

  // ───────── 문장 단위 전송 (CAIN_STT=live) ─────────

  /// [흐름:통역통화 6] [강의 밖] 문장 하나 저장. 같은 차례(activeTurnId)의 문장은 상대가 재생 중이어도 이어서 보낼 수 있다.
  /// 새 차례는 이전 차례가 모두 재생·확인(pendingMessageId null)된 뒤에만 시작한다. 같은 id 재전송은 무시(멱등)
  // [시험:Q19][시험:Q20][시험:Q45] 문장 저장 트랜잭션: calls/{id}/messages/{messageId}가 이미 있으면 return → 같은 messageId는 한 번만 저장
  Future<void> sendSegment(
      String callId, String messageId, Map<String, dynamic> message) async {
    final roomRef = _db.collection('calls').doc(callId);
    final msgRef = roomRef.collection('messages').doc(messageId);
    await _db.runTransaction((tx) async {
      final room = (await tx.get(roomRef)).data();
      final existing = await tx.get(msgRef);
      final speaker = message['speaker'];
      final turnId = message['turnId'];
      if (room == null || room['${speaker}Uid'] != currentUid) {
        throw StateError('Invalid participant');
      }
      // [시험:Q20] 같은 messageId 재전송이면 아무것도 쓰지 않고 끝낸다 (중복 저장 방지)
      if (existing.exists) return;
      final active = room['activeTurnId'];
      final sameTurn = active == turnId && room['speakerDone'] != true;
      final newTurn = active == null && room['pendingMessageId'] == null;
      if (room['status'] != 'talking' ||
          room['turn'] != speaker ||
          room['studentReady'] != true ||
          room['staffReady'] != true ||
          !(sameTurn || newTurn)) {
        throw StateError('Turn is not available');
      }
      final sequence = (room['lastSequence'] as int? ?? 0) + 1;
      tx.set(msgRef, {
        ...message,
        'sequence': sequence,
        'delivery': 'sent',
        'createdAt': FieldValue.serverTimestamp()
      });
      tx.update(roomRef, {
        'lastSequence': sequence,
        'pendingMessageId': messageId,
        'activeTurnId': turnId,
        'speakerDone': false,
      });
    });
  }

  /// [흐름:통역통화 6] [강의 밖] 차례 끝 표시: 마지막 문장 isLastOfTurn + 방 speakerDone·turnLastMessageId
  // [시험:Q21] 말하는 폰: CallViewModel._endLiveTurn → CallRepository.finishTurn → 여기 (turn은 아직 바꾸지 않는다)
  Future<void> finishTurn(
      String callId, String turnId, String lastMessageId, String role) async {
    final roomRef = _db.collection('calls').doc(callId);
    final msgRef = roomRef.collection('messages').doc(lastMessageId);
    await _db.runTransaction((tx) async {
      final room = (await tx.get(roomRef)).data();
      if (room == null || room['${role}Uid'] != currentUid) {
        throw StateError('Invalid participant');
      }
      if (room['activeTurnId'] != turnId) return; // 이미 넘어간 차례
      tx.update(msgRef, {'isLastOfTurn': true});
      tx.update(roomRef, {'speakerDone': true, 'turnLastMessageId': lastMessageId});
    });
  }

  /// [흐름:통역통화 7] [강의 밖] 문장 재생 확인. 마지막 문장이고 speakerDone이면 같은 트랜잭션에서 turn을 넘긴다
  // [시험:Q21][시험:Q46] 듣는 폰이 마지막 문장 재생을 마치고 부르는 트랜잭션: 여기서 turn을 자기 역할로 바꾼다
  Future<void> ackSegment(String callId, String messageId, String role) async {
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
      final roomUpdate = <String, dynamic>{};
      if (message['delivery'] != 'played') {
        tx.update(msgRef,
            {'delivery': 'played', 'playedAt': FieldValue.serverTimestamp()});
        final seq = message['sequence'] as int? ?? 0;
        if (seq > (room['lastPlayedSeq'] as int? ?? 0)) roomUpdate['lastPlayedSeq'] = seq;
      }
      if (room['status'] == 'talking' &&
          room['speakerDone'] == true &&
          room['turnLastMessageId'] == messageId &&
          room['turn'] != role) {
        // [시험:Q21][시험:Q46] 조건: talking + speakerDone + 이 문장이 turnLastMessageId → turn: role (차례 넘김)
        roomUpdate.addAll({
          'turn': role,
          'pendingMessageId': null,
          'activeTurnId': null,
          'speakerDone': false,
          'turnLastMessageId': null,
        });
      }
      if (roomUpdate.isNotEmpty) tx.update(roomRef, roomUpdate);
    });
  }

  // 10장 32쪽: where + snapshots로 실시간 목록 (같다 조건 2개라 복합 색인 불필요)
  // [통신] [수업:8장 실시간통신] [수업:10장 Firebase] [흐름:통역통화 1] 이전 단계: StaffWaitingViewModel.start() → FirebaseCallRepository.watchIncoming() → 다음 단계: CallRoom.fromDoc 목록 → _requests → notifyListeners
  // [시험:Q10] watchIncoming이 쓰는 쿼리: calls where(staffDepartmentId == 부서, status == 'calling') + snapshots()
  Stream<QuerySnapshot<Map<String, dynamic>>> incomingSnapshots(
      String departmentId) {
    return _db
        .collection('calls')
        // [통신] where 조건: 내 부서 + 아직 받지 않은('calling') 통화만
        .where('staffDepartmentId', isEqualTo: departmentId)
        .where('status', isEqualTo: 'calling')
        .snapshots();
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
  // [시험:Q42] 신청서 문서 경로 calls/{callId}/form/current
  DocumentReference<Map<String, dynamic>> _formDoc(String callId) =>
      _db.collection('calls').doc(callId).collection('form').doc('current');

  // 10장 30쪽: set()
  // [통신] [비동기] [흐름:장학금문의 4] 이전 단계: ScholarshipInquiryViewModel.startCall() → DemoFormRepository.initFromProfile()(프로필로 칸 채움, status 'filling') → 다음 단계: [흐름:장학금문의 5] CallScreen
  // [시험:Q26] initFromProfile이 인적사항 6칸(source 'profile')을 담아 form/current를 처음 만든다
  Future<void> setForm(String callId, Map<String, dynamic> data) async {
    await _formDoc(callId).set(data);
  }

  // 10장 30쪽: update() — 'fields.xxx' 점 표기로 칸 하나만 바꾼다
  // [통신] [비동기] [흐름:신청서작성 1] [흐름:신청서작성 5] [흐름:신청서작성 6] DemoFormRepository가 부른다
  // - 신청서작성 1: CallViewModel._updateForm() → updateFromMessage()(키워드로 칸 채움) → 다음: formSnapshots → FormLivePanel 갱신
  // - 신청서작성 5: ApplicationViewModel.confirm() → saveStudentAnswers() → 다음: _openReview() → FormReviewScreen
  // - 신청서작성 6: buildFile()이 PDF 저장 뒤 {'status': 'ready'}
  // [시험:Q11][시험:Q28] 칸 갱신 저장: 대화 분석 병합 결과(ApiFormRepository)·saveStudentAnswers·PDF 저장 뒤 status 'ready'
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
  // [통신] [수업:8장 실시간통신] [수업:10장 Firebase] [흐름:신청서작성 1] [흐름:신청서작성 2] DemoFormRepository.watchForm() → ApplicationForm.fromJson → 통화 중 CallViewModel(학생)·FormLivePanel / ApplicationViewModel.start()의 listen
  // [시험:Q24][시험:Q28][시험:Q45] watchForm이 구독하는 form/current snapshots → 양쪽 폰 같은 칸이 동시에 채워진다
  Stream<DocumentSnapshot<Map<String, dynamic>>> formSnapshots(String callId) {
    return _formDoc(callId).snapshots();
  }

  // ───────── 요구사항 분석 calls/{id}/analysis/current (CAIN_FORM=api) ─────────

  /// [수업:2장 Dart] => 한 줄 함수: 분석 결과 문서 경로 calls/{callId}/analysis/current
  // [시험:Q42] 분석 문서 경로 calls/{callId}/analysis/current
  DocumentReference<Map<String, dynamic>> _analysisDoc(String callId) =>
      _db.collection('calls').doc(callId).collection('analysis').doc('current');

  // 10장 30쪽: set() — 분석 결과 전체를 덮어쓴다 (updatedAt은 서버 시각)
  // [통신] [비동기] [흐름:요구사항분석 4] ApiFormRepository.analyzeConversation()이 부른다
  Future<void> setAnalysis(String callId, Map<String, dynamic> data) async {
    await _analysisDoc(callId).set({...data, 'updatedAt': FieldValue.serverTimestamp()});
  }

  // 10장 32쪽: get() 한 번 (직전 판단 noticeId 확인용). 없으면 null
  Future<Map<String, dynamic>?> getAnalysis(String callId) async {
    final snapshot = await _analysisDoc(callId).get();
    return snapshot.exists ? snapshot.data() : null;
  }

  // 10장 32쪽: snapshots() — 양쪽 폰의 '찾은 서류' 카드가 실시간으로 받는다
  // [통신] [수업:8장 실시간통신] [흐름:요구사항분석 5]
  // [시험:Q24] watchAnalysis가 구독하는 analysis/current snapshots
  Stream<DocumentSnapshot<Map<String, dynamic>>> analysisSnapshots(String callId) {
    return _analysisDoc(callId).snapshots();
  }

  // 10장 27·32쪽: orderBy 필드 1개는 자동 색인으로 충분
  // [통신] [수업:8장 실시간통신] [수업:10장 Firebase] [흐름:통역통화 3] [흐름:통역통화 7] 이전 단계: CallViewModel.start() → FirebaseCallRepository.watchMessages() → 다음 단계: CallMessage.fromDoc 목록 → CallViewModel._onMessages() → _drainQueue()
  // [시험:Q24][시험:Q42][시험:Q45] watchMessages가 구독하는 calls/{id}/messages snapshots → 상대 폰이 새 문장을 즉시 받아 PlaybackQueue로 재생
  Stream<QuerySnapshot<Map<String, dynamic>>> messageSnapshots(String callId) {
    return _db
        .collection('calls')
        .doc(callId)
        .collection('messages')
        .orderBy('createdAt')
        .snapshots();
  }
}
