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
}
