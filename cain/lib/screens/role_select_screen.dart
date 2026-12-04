// ===== [구조] role_select_screen.dart =====
// 역할: 첫 실행(프로필 없음) 때 학생/담당자 중 하나를 고르는 화면(장면 00).
// 계층: View
// 누가 나를 쓰나: main.dart _StartScreen.build() (ProfileViewModel.profile이 null일 때 표시)
// 내가 쓰는 것: LocaleProvider(watch), AppStrings, AppTheme, SignUpScreen, StaffSetupScreen
// 관련 흐름: [흐름:가입 1]
// 수업 개념: [수업:2장 Dart] [수업:3장 레이아웃] [수업:4장 상태관리] [수업:7장 Provider MVVM]
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_strings.dart';
import '../app_theme.dart';
import '../viewmodels/locale_provider.dart';
import 'sign_up_screen.dart';
import 'staff_setup_screen.dart';

/// 장면 00: 학생 / 담당자 선택
/// [구조] StatelessWidget: 자체 상태 없이 언어만 watch로 받는다.
/// [흐름:가입 1] 카드 탭 → Navigator.push<bool>(SignUpScreen / StaffSetupScreen)
/// 이전 단계: main.dart _StartScreen.build()(profile null) → 다음 단계: _SignUpScreenState._submit() / _StaffSetupScreenState._submit()
class RoleSelectScreen extends StatelessWidget {
  const RoleSelectScreen({super.key});

  /// [수업:3장 레이아웃] 위젯 트리: Scaffold > SafeArea > Padding > Column[제목 Text, _RoleCard(학생), _RoleCard(담당자)]
  @override
  Widget build(BuildContext context) {
    // [상태관리] context.watch<LocaleProvider>(): 언어가 바뀌면 이 화면을 다시 그린다
    final strings = AppStrings(context.watch<LocaleProvider>().locale);

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 60),
              Text(
                strings.roleSelectTitle,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                ),
              ),
              const SizedBox(height: 24),
              // 4주차: Navigator.push + 생성자 전달. 저장에 성공하면 그 화면이 pop(true)하고,
              // 아래의 시작 화면은 ProfileViewModel 상태가 바뀌어 이미 홈으로 다시 그려져 있다.
              _RoleCard(
                icon: Icons.school,
                title: strings.roleStudent,
                description: strings.roleStudentDesc,
                // [화면이동] [흐름:가입 1] 학생 → SignUpScreen (생성자 인자 없음). 저장 성공 시 pop(context, true)로 true가 돌아온다
                // 돌아온 값은 여기서 쓰지 않는다(await 안 함). 홈 전환은 _StartScreen이 ProfileViewModel 상태로 처리
                onTap: () => Navigator.push<bool>(
                  context,
                  MaterialPageRoute(builder: (_) => const SignUpScreen()),
                ),
              ),
              const SizedBox(height: 12),
              _RoleCard(
                icon: Icons.support_agent,
                title: strings.roleStaff,
                description: strings.roleStaffDesc,
                // [화면이동] [흐름:가입 1] 담당자 → StaffSetupScreen (생성자 인자 없음). 저장 성공 시 pop(context, true)
                onTap: () => Navigator.push<bool>(
                  context,
                  MaterialPageRoute(builder: (_) => const StaffSetupScreen()),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// [수업:2장 Dart] 역할 카드 한 장. icon·title·description·onTap(VoidCallback 콜백)을 생성자로 받는다
class _RoleCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String description;
  final VoidCallback onTap;

  const _RoleCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
  });

  /// [수업:3장 레이아웃] 위젯 트리: Card > InkWell(onTap) > Padding > Row[Icon, Expanded(Column[제목, 설명]), chevron Icon]
  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Icon(icon, size: 36, color: AppTheme.primary),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: const TextStyle(fontSize: 14, color: AppTheme.textSecondary),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: AppTheme.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}
