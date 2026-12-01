import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Firebase 호출을 한 클래스에 모은다. (10장 28쪽: CloudPhotoService와 같은 역할)
/// 화면·ViewModel은 이 클래스를 직접 쓰지 않고 Repository를 거친다.
class CloudCallService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  // 10장 29쪽: 로그인된 사용자의 uid (없으면 null)
  String? get currentUid => _auth.currentUser?.uid;

  // 10장 29쪽: 익명 로그인
  Future<String> signInAnonymously() async {
    final credential = await _auth.signInAnonymously();
    return credential.user!.uid;
  }

  // 10장 32쪽: Future로 문서 한 번 받기. 문서가 없으면 null
  Future<Map<String, dynamic>?> getUserDoc(String uid) async {
    final snapshot = await _db.collection('users').doc(uid).get();
    if (!snapshot.exists) return null;
    return snapshot.data();
  }

  // 10장 30쪽: doc(id).set()으로 사용자 1명 = 문서 1개 저장
  Future<void> setUserDoc(String uid, Map<String, dynamic> data) async {
    await _db.collection('users').doc(uid).set(data);
  }

  // ───────── 통화방 calls (기획서 1-5) ─────────

  // 10장 30쪽: add()로 새 문서, 자동 id를 돌려준다
  Future<String> addCall(Map<String, dynamic> data) async {
    final ref = await _db.collection('calls').add({
      ...data,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  // 10장 30쪽: update()로 일부 필드만 바꾼다
  Future<void> updateCall(String callId, Map<String, dynamic> data) async {
    await _db.collection('calls').doc(callId).update(data);
  }

  // 10장 32쪽: snapshots()로 문서 하나를 계속 받는다
  Stream<DocumentSnapshot<Map<String, dynamic>>> callSnapshots(String callId) {
    return _db.collection('calls').doc(callId).snapshots();
  }

  // 10장 32쪽: where + snapshots로 실시간 목록 (같다 조건 2개라 복합 색인 불필요)
  Stream<QuerySnapshot<Map<String, dynamic>>> incomingSnapshots(String departmentId) {
    return _db
        .collection('calls')
        .where('staffDepartmentId', isEqualTo: departmentId)
        .where('status', isEqualTo: 'calling')
        .snapshots();
  }

  // 10장 30쪽: 하위 컬렉션 messages에 add()
  Future<void> addMessage(String callId, Map<String, dynamic> data) async {
    await _db.collection('calls').doc(callId).collection('messages').add({
      ...data,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // 10장 32쪽: Future로 한 번 받기 (요약용 대화 전체)
  Future<QuerySnapshot<Map<String, dynamic>>> getMessages(String callId) {
    return _db.collection('calls').doc(callId).collection('messages').orderBy('createdAt').get();
  }

  // 10장 27·32쪽: orderBy 필드 1개는 자동 색인으로 충분
  Stream<QuerySnapshot<Map<String, dynamic>>> messageSnapshots(String callId) {
    return _db.collection('calls').doc(callId).collection('messages').orderBy('createdAt').snapshots();
  }
}
