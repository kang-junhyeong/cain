import '../models/user_profile.dart';
import '../services/cloud_call_service.dart';

/// 가입 정보 저장·불러오기. Firestore 문서(Map)를 UserProfile로 바꾼다.
class ProfileRepository {
  final CloudCallService _service;

  ProfileRepository({required CloudCallService service}) : _service = service;

  /// 로그인되어 있으면 그 uid를, 아니면 익명 로그인 후 uid를 돌려준다.
  /// 10장 37쪽: 앱을 지우기 전까지 같은 uid가 유지된다.
  Future<String> ensureSignedIn() async {
    final uid = _service.currentUid;
    if (uid != null) return uid;
    return await _service.signInAnonymously();
  }

  /// 가입 문서가 없으면 null
  Future<UserProfile?> load() async {
    final uid = await ensureSignedIn();
    final data = await _service.getUserDoc(uid);
    if (data == null) return null;
    return UserProfile.fromJson(data);
  }

  Future<void> save(UserProfile profile) async {
    final uid = await ensureSignedIn();
    await _service.setUserDoc(uid, profile.toJson());
  }
}
