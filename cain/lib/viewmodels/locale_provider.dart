// ===== [구조] locale_provider.dart =====
// 역할: 앱 언어(ko/en/zh/bn) 상태를 들고, SharedPreferences에 저장·복원한다.
// 계층: ViewModel
// 누가 나를 쓰나: main.dart(MultiProvider 등록, _StartScreen watch), LanguageSelectScreen, home_screen.dart _SettingsTab/_LocaleSwitcher, 그 밖의 거의 모든 화면(context.watch<LocaleProvider>().locale)
// 내가 쓰는 것: shared_preferences, app_strings.dart(kSupportedLocales)
// 관련 흐름: [흐름:앱시작 3], [흐름:언어선택 3] [흐름:언어선택 4]
// 수업 개념: [수업:4장 상태관리] [수업:6장 비동기HTTP] [수업:7장 Provider MVVM]
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../app_strings.dart';

/// [구조] [상태관리] LocaleProvider: 앱 전체 수명 ViewModel (main의 MultiProvider에서 생성, 화면 수명이 아님)
/// [수업:7장 Provider MVVM] extends ChangeNotifier: private 상태 + getter + notifyListeners
class LocaleProvider extends ChangeNotifier {
  // SharedPreferences에 저장할 키 이름
  static const _prefKey = 'selected_locale';

  // [상태관리] private 상태 변수 묶음: 현재 언어, 로드 완료 여부, 저장 이력 여부, dispose 여부
  String _locale = 'ko';
  bool _isLoaded = false;
  bool _hasSelected = false;
  // [비동기] dispose 뒤에 notifyListeners를 부르지 않게 막는 플래그
  bool _disposed = false;

  // [수업:2장 Dart] getter로만 공개 → 화면은 값을 읽기만 하고 바꾸지 못한다.
  String get locale => _locale;
  bool get isLoaded => _isLoaded;

  /// 언어를 저장한 적이 있는가
  bool get hasSelected => _hasSelected;

  /// [흐름:앱시작 3] [비동기] 저장된 언어를 읽어 _locale·_hasSelected를 정하고 _isLoaded=true로 바꾼다.
  /// 이전 단계: main()의 ChangeNotifierProvider(create: LocaleProvider()..load()) [흐름:앱시작 2]
  /// 다음 단계: notifyListeners → _StartScreen.build() 재빌드 [흐름:앱시작 4]
  Future<void> load() async {
    try {
      // [비동기] SharedPreferences 인스턴스를 기다려 받는다.
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_prefKey);
      // 지원 언어 목록(kSupportedLocales)에 있는 코드일 때만 저장 이력으로 인정
      if (saved != null && kSupportedLocales.any((l) => l.code == saved)) {
        _locale = saved;
        _hasSelected = true;
      }
    } catch (_) {
      // [비동기] 읽기 실패: 기본값 ko + hasSelected false 유지
      // 저장소를 읽지 못하면 언어 선택 화면에서 다시 고르게 한다.
    } finally {
      // [비동기] finally: 성공·실패와 관계없이 로딩 끝 표시
      _isLoaded = true;
      // [상태관리] [비동기] _disposed가 아니면 notifyListeners → watch 중인 _StartScreen 재빌드
      if (!_disposed) notifyListeners();
    }
  }

  /// [흐름:언어선택 3] 언어를 바꾸고 화면에 먼저 알린 뒤 SharedPreferences에 저장한다.
  /// 이전 단계: _LanguageSelectScreenState._onConfirm() / home_screen.dart _LocaleSwitcher·_SettingsTab 탭 [흐름:언어선택 2]
  /// 다음 단계: watch<LocaleProvider>() 위젯 전부 재빌드 → AppStrings(locale) 문구 교체, _StartScreen 분기 [흐름:언어선택 4]
  Future<void> setLocale(String code) async {
    // 첫 실행에서 기본값(ko)을 고른 경우에도 저장되도록 _hasSelected를 함께 본다.
    if (_locale == code && _hasSelected) return;
    // [상태관리] 상태 변경: 언어 코드와 저장 이력
    _locale = code;
    _hasSelected = true;
    // [상태관리] [흐름:언어선택 4] notifyListeners → 저장을 기다리지 않고 화면부터 새 언어로 다시 그린다.
    notifyListeners();
    // [비동기] 다음 실행 때 load()가 읽을 수 있게 저장
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, code);
  }

  // [수업:4장 상태관리] dispose: _disposed=true로 바꿔 이후 notifyListeners 호출을 막는다.
  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
