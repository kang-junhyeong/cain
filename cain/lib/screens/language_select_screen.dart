// ===== [구조] language_select_screen.dart =====
// 역할: 첫 실행(언어 저장 이력 없음) 때 보이는 언어 선택 화면. 고른 언어를 LocaleProvider에 저장한다.
// 계층: View
// 누가 나를 쓰나: main.dart _StartScreen.build() (localeProvider.hasSelected가 false일 때 return)
// 내가 쓰는 것: viewmodels/locale_provider.dart LocaleProvider, app_strings.dart kSupportedLocales, app_theme.dart AppTheme
// 관련 흐름: [흐름:앱시작 4], [흐름:언어선택 1], [흐름:언어선택 2]
// 수업 개념: [수업:4장 상태관리] (StatefulWidget, initState, setState), [수업:7장 Provider MVVM] (context.read), [수업:3장 레이아웃]
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../app_strings.dart';
import '../viewmodels/locale_provider.dart';

/// [구조] 언어 선택 화면. 화면 이동 없이 LocaleProvider 상태만 바꾼다.
/// [흐름:앱시작 4] _StartScreen이 hasSelected == false일 때 이 화면을 home 자리에 그린다.
/// [화면이동] Navigator.push로 열리지 않는다(생성자 인자 없음, pop 결과 없음).
class LanguageSelectScreen extends StatefulWidget {
  const LanguageSelectScreen({super.key});

  @override
  State<LanguageSelectScreen> createState() => _LanguageSelectScreenState();
}

class _LanguageSelectScreenState extends State<LanguageSelectScreen> {
  // [상태관리] 화면 안에서만 쓰는 상태: 지금 고른 언어 코드 (확인 전까지 저장하지 않음)
  String? _selected;

  // [수업:4장 상태관리] initState: 현재 LocaleProvider 언어를 초기 선택값으로 둔다.
  // [상태관리] initState에서는 watch가 아니라 context.read로 한 번만 읽는다.
  @override
  void initState() {
    super.initState();
    _selected = context.read<LocaleProvider>().locale;
  }

  // [수업:3장 레이아웃] 위젯 트리 요약:
  // Scaffold > SafeArea > Padding > Column
  //   ├ Row(로고 Container + 'Cain' Text)
  //   ├ 안내 Text 2개
  //   ├ Expanded > ListView(kSupportedLocales → GestureDetector > AnimatedContainer > Row)
  //   └ ElevatedButton(확인 / Confirm)
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 60),
              // 로고 영역
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppTheme.primary,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.school, color: Colors.white, size: 26),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    'Cain',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 32),
              const Text(
                '사용 언어를 선택하세요\nSelect your language',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                '설정에서 언제든지 변경할 수 있습니다.\nYou can change this anytime in Settings.',
                style: TextStyle(
                  fontSize: 14,
                  color: AppTheme.textSecondary,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 32),
              // 언어 선택 목록
              Expanded(
                child: ListView(
                  children: kSupportedLocales.map((locale) {
                    final isSelected = _selected == locale.code;
                    return GestureDetector(
                      // [흐름:언어선택 1] 언어 탭 → [상태관리] setState로 _selected만 바꿔 선택 표시를 다시 그린다.
                      onTap: () => setState(() => _selected = locale.code),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
                        decoration: BoxDecoration(
                          color: isSelected ? AppTheme.primary.withOpacity(0.08) : Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isSelected ? AppTheme.primary : AppTheme.divider,
                            width: isSelected ? 2 : 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Text(locale.flag, style: const TextStyle(fontSize: 28)),
                            const SizedBox(width: 16),
                            Text(
                              locale.label,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                color: isSelected ? AppTheme.primary : AppTheme.textPrimary,
                              ),
                            ),
                            const Spacer(),
                            if (isSelected)
                              const Icon(Icons.check_circle, color: AppTheme.primary, size: 24),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                // 선택값이 없으면 null을 넘겨 버튼을 비활성화한다.
                onPressed: _selected == null ? null : _onConfirm,
                child: const Text('확인 / Confirm'),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  // 화면을 이동하지 않는다. LocaleProvider가 바뀌면 home이 다시 그려진다.
  /// [흐름:언어선택 2] 확인 버튼 → LocaleProvider.setLocale(_selected) 호출.
  /// 이전 단계: 언어 탭 setState(_selected) → 다음 단계: LocaleProvider.setLocale() ([흐름:언어선택 3])
  /// [화면이동] Navigator를 쓰지 않는다. notifyListeners → _StartScreen이 watch로 재빌드되어 다음 화면으로 분기([흐름:언어선택 4]).
  Future<void> _onConfirm() async {
    if (_selected == null) return;
    // [상태관리] 이벤트 처리 안에서는 context.read로 Provider를 가져온다.
    // [비동기] setLocale은 SharedPreferences 저장까지 기다리는 Future다.
    await context.read<LocaleProvider>().setLocale(_selected!);
  }
}
