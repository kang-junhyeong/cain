// ===== [구조] profile_view_model.dart =====
// 역할: 익명 로그인 + 시연용 프로필(UserProfile) 로드 상태를 관리한다. [시연 고정] 가입·저장 없음
// 계층: ViewModel
// 누가 나를 쓰나: main.dart(MultiProvider 등록, _StartScreen watch), scholarship_inquiry_screen.dart _InquiryBodyState._startCall(read로 프로필 읽기)
// 내가 쓰는 것: ProfileRepository, UserProfile, AppStrings(오류 문구)
// 관련 흐름: [흐름:앱시작 4] [흐름:앱시작 5]
// 수업 개념: [수업:6장 비동기HTTP] [수업:7장 Provider MVVM] [수업:10장 Firebase]
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import '../app_strings.dart';
import '../models/user_profile.dart';
import '../repositories/profile_repository.dart';

/// [구조] [상태관리] 앱 전체 수명 ViewModel (main의 MultiProvider에서 생성)
/// 프로필 로드 상태. 7장 ChangeNotifier 방식 (private 상태 + getter + notifyListeners)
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

  /// 시연용 프로필 (학생 kDemoStudent / 담당자 kDemoStaff). 로드 전·실패면 null
  UserProfile? get profile => _profile;
  /// load() 실행 중인가
  bool get isLoading => _isLoading;

  /// load()가 한 번 끝났는가 (_StartScreen이 로딩 표시를 끄는 기준)
  bool get isLoaded => _isLoaded;

  /// 마지막 load()가 실패했는가. 저장 실패와 구분해서 시작 화면 분기에 쓴다.
  bool get loadFailed => _loadFailed;
  String? get errorMessage => _errorMessage;

  /// [흐름:앱시작 4] [비동기] 프로필 로드: ProfileRepository.load()(익명 로그인 → 역할별 시연용 프로필)
  /// 이전 단계: _StartScreen.build()의 첫 watch<ProfileViewModel> → create의 ..load() / _LoadErrorView 다시 시도
  /// 다음 단계: notifyListeners → _StartScreen.build() 분기 [흐름:앱시작 5]
  /// [시험:Q02][시험:Q03] main의 ChangeNotifierProvider(create: ProfileViewModel(...)..load(kAppLang)) → _StartScreen 분기 기준 상태
  Future<void> load(String locale) async {
    // [비동기] 중복 요청 차단: 이미 로딩 중이거나 dispose됐으면 무시
    if (_isLoading || _disposed) return;
    _isLoading = true;
    _loadFailed = false;
    _errorMessage = null;
    // [상태관리] 로딩 시작 알림 → _StartScreen이 로딩 표시
    notifyListeners();

    try {
      // [비동기] [통신] Repository 응답 대기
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
      // [시험:Q44] 프로필(익명 로그인) 실패 오류 문구 profileLoadFailed
      _loadFailed = true;
      _errorMessage = AppStrings(locale).profileLoadFailed;
    } finally {
      // [비동기] finally: 로딩 해제, 로드 완료 표시
      _isLoading = false;
      _isLoaded = true;
      // [상태관리] [흐름:앱시작 5] _disposed가 아니면 notifyListeners → _StartScreen 재빌드
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    // [수업:4장 상태관리] dispose: 이후 notifyListeners 차단
    _disposed = true;
    super.dispose();
  }
}
