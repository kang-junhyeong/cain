// ===== [구조] completion_screen.dart =====
// 역할: 절차 안내 완료 화면(S11). 서비스 이름과 후속 확인사항을 보여 주고 'home' / 'again' 결과를 pop으로 돌려준다.
// 계층: View
// 누가 나를 쓰나: screens/guide_step_screen.dart GuideStepScreen의 _complete() (await Navigator.push<String>)
// 내가 쓰는 것: repositories/service_repository.dart ServiceRepository(context.read), viewmodels/locale_provider.dart LocaleProvider, models/service.dart ServiceModel
// 관련 흐름: [흐름:서비스안내 6]
// 수업 개념: [수업:4장 상태관리] (initState, setState, pop<T> 결과 반환), [수업:6장 비동기HTTP] (async/await), [수업:3장 레이아웃]
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../app_strings.dart';
import '../viewmodels/locale_provider.dart';
import '../models/service.dart';
import '../repositories/service_repository.dart';

/// [구조] S11 완료 화면.
/// [화면이동] 생성자로 serviceId를 받는다(_GuideStepViewState._complete()가 vm.serviceId를 넘김).
/// [화면이동] 결과: Navigator.pop(context, 'home') 또는 Navigator.pop(context, 'again')을 String으로 돌려준다.
class CompletionScreen extends StatefulWidget {
  final String serviceId;

  const CompletionScreen({super.key, required this.serviceId});

  @override
  State<CompletionScreen> createState() => _CompletionScreenState();
}

class _CompletionScreenState extends State<CompletionScreen> {
  // [상태관리] setState로 바꾸는 화면 상태: 로드한 서비스, 로딩 여부, 오류 여부
  ServiceModel? _service;
  bool _isLoading = true;
  bool _hasError = false;

  // [수업:4장 상태관리] initState에서 서비스 정보 로드를 시작한다.
  @override
  void initState() {
    super.initState();
    _load();
  }

  /// [비동기] [수업:4장 상태관리] 서비스 1건 로드.
  /// try에서 await → mounted 확인 → setState, catch에서 _hasError, finally에서 로딩 해제.
  Future<void> _load() async {
    try {
      // [상태관리] Repository는 main의 MultiProvider에서 context.read로 가져온다.
      // [비동기] ServiceRepository.getById()를 await
      final service = await context.read<ServiceRepository>().getById(widget.serviceId);
      // [비동기] await 뒤 화면이 닫혔으면 setState하지 않는다.
      if (!mounted) return;
      // [상태관리] 받은 서비스로 다시 그린다.
      setState(() => _service = service);
    } catch (_) {
      if (!mounted) return;
      // [비동기] 실패 시 오류 상태로 바꿔 strings.error 문구를 표시한다.
      setState(() => _hasError = true);
    } finally {
      // [비동기] 성공·실패 모두 로딩 해제 (mounted일 때만)
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // [수업:3장 레이아웃] 위젯 트리 요약:
  // 로딩 중: Scaffold > Center > CircularProgressIndicator
  // 완료: Scaffold > Padding > Column
  //   ├ Expanded > Column(완료 아이콘 Container, 제목 Text, 안내 Text, 완료 단계 카드 Container(Row + Divider + _FollowUpItem))
  //   └ ElevatedButton.icon(홈으로 'home') / OutlinedButton.icon(다시 보기 'again')
  @override
  Widget build(BuildContext context) {
    // [상태관리] context.watch: 언어가 바뀌면 이 화면도 다시 그린다.
    final locale = context.watch<LocaleProvider>().locale;
    final strings = AppStrings(locale);
    final s = _service;

    if (_isLoading) {
      return Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(title: Text(strings.complete)),
      backgroundColor: AppTheme.background,
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // 완료 아이콘
                  Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      color: AppTheme.success.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.check_circle, size: 72, color: AppTheme.success),
                  ),

                  const SizedBox(height: 28),

                  Text(
                    strings.completionTitle,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.textPrimary,
                    ),
                  ),

                  const SizedBox(height: 12),

                  Text(
                    s != null
                        ? strings.completionMessage(s.title.resolve(locale))
                        : (_hasError ? strings.error : strings.completionTitle),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppTheme.textSecondary,
                      height: 1.6,
                    ),
                  ),

                  const SizedBox(height: 32),

                  // 완료 단계 카드
                  if (s != null)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.divider),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.check_box, color: AppTheme.primary, size: 18),
                              const SizedBox(width: 8),
                              Text(
                                strings.complete,
                                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppTheme.primary),
                              ),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppTheme.accent.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  '${s.steps.length} / ${s.steps.length}',
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppTheme.accent),
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 16),
                          const Divider(height: 1, color: AppTheme.divider),
                          const SizedBox(height: 14),

                          // 후속 확인사항
                          Text(
                            strings.followUpTitle,
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppTheme.textSecondary),
                          ),
                          const SizedBox(height: 8),
                          // 후속 확인사항 2개를 고정 문구(AppStrings)로 표시 (서비스별 분기 없음)
                          _FollowUpItem(text: strings.followUpCheckDoc),
                          const SizedBox(height: 4),
                          _FollowUpItem(text: strings.followUpSavePrint),
                        ],
                      ),
                    ),
                ],
              ),
            ),

            // 하단 버튼
            const SizedBox(height: 16),
            ElevatedButton.icon(
              // [흐름:서비스안내 6] [화면이동] pop<String> 결과 'home' 반환
              // → _GuideStepViewState._complete()가 받아 다시 pop 'home'으로 위로 전달(PreVisit·ServiceDetail·ServiceList도 전달).
              onPressed: () => Navigator.pop(context, 'home'),
              icon: const Icon(Icons.home, size: 18),
              label: Text(strings.goHome),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              // [흐름:서비스안내 6] [화면이동] pop<String> 결과 'again' 반환
              // → _GuideStepViewState._complete()가 GuideViewModel.restart()로 첫 단계부터 다시 보여 준다.
              onPressed: () => Navigator.pop(context, 'again'),
              icon: const Icon(Icons.refresh, size: 18),
              label: Text(strings.viewAgain),
            ),
          ],
        ),
      ),
    );
  }
}

// _FollowUpItem은 이미 번역된 문자열을 text로 받는다.
// 하드코딩된 한글을 직접 넘기지 말고 반드시 AppStrings를 통해 전달할 것.
class _FollowUpItem extends StatelessWidget {
  final String text;
  const _FollowUpItem({required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('• ', style: TextStyle(color: AppTheme.textSecondary, fontSize: 13)),
        Expanded(
          child: Text(text, style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary, height: 1.5)),
        ),
      ],
    );
  }
}
