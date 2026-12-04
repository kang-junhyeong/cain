// ===== [구조] profile_view_model.dart =====
// 역할: 로그인한 사용자의 가입 정보(UserProfile) 로드·저장 상태를 관리한다.
// 계층: ViewModel
// 누가 나를 쓰나: main.dart(MultiProvider 등록, _StartScreen watch), SignUpScreen, StaffSetupScreen, RoleSelectScreen, ScholarshipInquiryScreen(가입 정보 읽기)
// 내가 쓰는 것: ProfileRepository, UserProfile, AppStrings(오류 문구)
// 관련 흐름: [흐름:앱시작 5] [흐름:앱시작 6], [흐름:가입 3] [흐름:가입 5]
// 수업 개념: [수업:6장 비동기HTTP] [수업:7장 Provider MVVM]
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import '../app_strings.dart';
import '../models/user_profile.dart';
import '../repositories/profile_repository.dart';

/// [구조] [상태관리] 앱 전체 수명 ViewModel (main의 MultiProvider에서 생성)
/// 가입 정보 상태. 7장 ChangeNotifier 방식 (private 상태 + getter + notifyListeners)
class ProfileViewModel extends ChangeNotifier {
  // [수업:7장 Provider MVVM] Repository는 생성자로 받는다 (main에서 context.read<ProfileRepository>())
  final ProfileRepository _repository;

  ProfileViewModel({required ProfileRepository repository}) : _repository = repository;

  // [상태관리] private 상태 변수 묶음: 프로필, 로딩 중, 로드 완료, 로드 실패, 오류 문구, dispose 여부
  UserProfile? _profile;
  bool _isLoading = false;
  bool _isLoaded = false;
  bool _loadFailed = false;
  String? _errorMessage;
  // [비동기] dispose 뒤 notifyListeners를 막는 플래그
  bool _disposed = false;

  UserProfile? get profile => _profile;
  bool get isLoading => _isLoading;

  /// load()가 한 번 끝났는가 (LocaleProvider.isLoaded와 같은 역할)
  bool get isLoaded => _isLoaded;

  /// 마지막 load()가 실패했는가. 저장 실패와 구분해서 시작 화면 분기에 쓴다.
  bool get loadFailed => _loadFailed;
  String? get errorMessage => _errorMessage;

  /// [흐름:앱시작 5] [비동기] 가입 정보 로드: ProfileRepository.load()(익명 로그인 → users/{uid} 읽기 → UserProfile.fromJson)
  /// 이전 단계: _StartScreen.build()의 첫 watch<ProfileViewModel> → create의 ..load() / _LoadErrorView 다시 시도
  /// 다음 단계: notifyListeners → _StartScreen.build() 분기 [흐름:앱시작 6]
  Future<void> load(String locale) async {
    // [비동기] 중복 요청 차단: 이미 로딩 중이거나 dispose됐으면 무시
    if (_isLoading || _disposed) return;
    _isLoading = true;
    _loadFailed = false;
    _errorMessage = null;
    // [상태관리] 로딩 시작 알림 → _StartScreen이 로딩 표시
    notifyListeners();

    try {
      // [비동기] [통신] Repository 응답 대기 (없으면 null = 미가입)
      _profile = await _repository.load();
    } catch (error) {
      // 개발 중 원인을 확인하되 키, 사용자 정보, 서버 응답 내용은 기록하지 않는다.
      if (kDebugMode) {
        if (error is FirebaseException) {
          debugPrint('Profile load failed: ${error.plugin}/${error.code}');
          // unknown에 감춰진 서버 오류 식별자만 추출한다. 원문 응답은 출력하지 않는다.
          final reasons = RegExp(r'\b[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)+\b')
              .allMatches(error.message ?? '')
              .map((match) => match.group(0)!)
              .toSet();
          if (reasons.isNotEmpty) {
            debugPrint('Profile auth reason: ${reasons.join(', ')}');
          }
        } else {
          debugPrint('Profile load failed: ${error.runtimeType}');
        }
      }
      // [비동기] 실패: loadFailed=true + 현재 언어 오류 문구 → _StartScreen이 _LoadErrorView 표시
      _loadFailed = true;
      _errorMessage = AppStrings(locale).profileLoadFailed;
    } finally {
      // [비동기] finally: 로딩 해제, 로드 완료 표시
      _isLoading = false;
      _isLoaded = true;
      // [상태관리] [흐름:앱시작 6] _disposed가 아니면 notifyListeners → _StartScreen 재빌드
      if (!_disposed) notifyListeners();
    }
  }

  /// [흐름:가입 3] [흐름:가입 5] [비동기] _SignUpScreenState._submit() / _StaffSetupScreenState._submit()에서 호출
  /// 이전 단계: 화면 _formKey validate → UserProfile 생성 [흐름:가입 2]
  /// 다음 단계: ProfileRepository.save() [흐름:가입 4] → 성공 시 _profile 갱신·notifyListeners [흐름:가입 5]
  /// 저장에 성공하면 true. 화면은 true일 때 pop한다.
  Future<bool> save(UserProfile profile, String locale) async {
    // [비동기] 중복 저장 차단
    if (_isLoading || _disposed) return false;
    _isLoading = true;
    _errorMessage = null;
    // [상태관리] [흐름:가입 3] 저장 시작 알림 → 화면 버튼 비활성·로딩 표시
    notifyListeners();

    var saved = false;
    try {
      // [비동기] [통신] [흐름:가입 4] users/{uid}에 profile.toJson() 저장을 기다린다.
      await _repository.save(profile);
      // [흐름:가입 5] 성공: 메모리 상태도 새 프로필로 → _StartScreen이 HomeScreen / StaffWaitingScreen으로 분기
      _profile = profile;
      saved = true;
    } catch (_) {
      // [비동기] 실패: 저장 오류 문구 (loadFailed와 구분)
      _errorMessage = AppStrings(locale).profileSaveFailed;
    } finally {
      _isLoading = false;
      // [상태관리] [흐름:가입 5] notifyListeners → _StartScreen·가입 화면 재빌드
      if (!_disposed) notifyListeners();
    }
    // 화면은 true를 받으면 Navigator.pop(context, true)
    return saved;
  }

  @override
  void dispose() {
    // [수업:4장 상태관리] dispose: 이후 notifyListeners 차단
    _disposed = true;
    super.dispose();
  }
}
