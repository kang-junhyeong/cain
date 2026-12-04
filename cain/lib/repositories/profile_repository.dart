// ===== [구조] profile_repository.dart =====
// 역할: 가입 정보(users/{uid}) 저장·불러오기와 익명 로그인 보장. abstract 없이 구체 클래스 하나. main.dart에서 조건 없이 항상 ProfileRepository(service: cloudCallService).
// 계층: Repository
// 누가 나를 쓰나: ProfileViewModel(main.dart의 ChangeNotifierProvider에서 생성), main.dart(Provider<ProfileRepository>.value 등록)
// 내가 쓰는 것: CloudCallService(Firebase Auth·Firestore), UserProfile
// 관련 흐름: [흐름:앱시작 5] [흐름:가입 4]
// 수업 개념: [수업:7장 Provider MVVM] [수업:6장 비동기HTTP]

import '../models/user_profile.dart';
import '../services/cloud_call_service.dart';

/// 가입 정보 저장·불러오기. Firestore 문서(Map)를 UserProfile로 바꾼다.
/// [구조] [통신] Firestore 접근은 CloudCallService에 맡기고, 여기서는 Map ↔ UserProfile 변환만 한다.
class ProfileRepository {
  final CloudCallService _service;

  ProfileRepository({required CloudCallService service}) : _service = service;

  /// 로그인되어 있으면 그 uid를, 아니면 익명 로그인 후 uid를 돌려준다.
  /// 10장 37쪽: 앱을 지우기 전까지 같은 uid가 유지된다.
  /// [흐름:앱시작 5] [비동기] load()/save() 앞에서 먼저 호출된다.
  Future<String> ensureSignedIn() async {
    final uid = _service.currentUid;
    if (uid != null) return uid;
    // [비동기] Firebase 익명 로그인 → 새 uid
    return await _service.signInAnonymously();
  }

  /// 가입 문서가 없으면 null
  /// [흐름:앱시작 5] [통신] ensureSignedIn → CloudCallService.getUserDoc → UserProfile.fromJson
  /// 이전 단계: ProfileViewModel.load() → 다음 단계: ProfileViewModel이 _profile 저장 후 notifyListeners
  Future<UserProfile?> load() async {
    final uid = await ensureSignedIn();
    // [비동기] [통신] users/{uid} 문서를 Map으로 한 번 읽는다 (없으면 null)
    final data = await _service.getUserDoc(uid);
    if (data == null) return null;
    // [통신] Firestore Map → UserProfile 모델 (fromJson)
    return UserProfile.fromJson(data);
  }

  /// [흐름:가입 4] [통신] 가입 정보 저장.
  /// 이전 단계: ProfileViewModel.save() → 다음 단계: ProfileViewModel이 _profile 갱신·notifyListeners [흐름:가입 5]
  Future<void> save(UserProfile profile) async {
    final uid = await ensureSignedIn();
    // [통신] UserProfile → Map(toJson) → users/{uid} set
    await _service.setUserDoc(uid, profile.toJson());
  }
}
