// ===== [구조] pre_visit_screen.dart =====
// 역할: S07 방문 전 준비 화면. 서비스 준비물 체크리스트·운영시간·절차를 보여주고 단계 안내(GuideStepScreen)로 넘어간다.
// 계층: View
// 누가 나를 쓰나: service_detail_screen.dart(ServiceDetailScreen)가 Navigator.push<String>(PreVisitScreen(serviceId))로 연다
// 내가 쓰는 것: ServiceRepository(context.read), LocaleProvider(context.watch), AppStrings, ServiceModel, GuideStepScreen, openServiceLocation(building_location_screen.dart)
// 관련 흐름: [흐름:서비스안내 4], [흐름:서비스안내 6]
// 수업 개념: [수업:3장 레이아웃], [수업:4장 상태관리], [수업:6장 비동기HTTP], [수업:7장 Provider MVVM]
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../app_strings.dart';
import '../viewmodels/locale_provider.dart';
import '../models/service.dart';
import '../repositories/service_repository.dart';
import 'building_location_screen.dart';
import 'guide_step_screen.dart';

/// [구조] 방문 전 준비 화면(S07). serviceId만 생성자로 받아 직접 로드한다.
/// [화면이동] 생성자 인자: serviceId (ServiceDetailScreen에서 전달)
/// [수업:4장 상태관리] 체크 상태를 들고 있어야 하므로 StatefulWidget
class PreVisitScreen extends StatefulWidget {
  final String serviceId;

  const PreVisitScreen({super.key, required this.serviceId});

  @override
  State<PreVisitScreen> createState() => _PreVisitScreenState();
}

class _PreVisitScreenState extends State<PreVisitScreen> {
  // [상태관리] 화면 상태 변수: 로드한 서비스, 로딩/오류 플래그, 체크리스트 체크 여부(index → bool)
  ServiceModel? _service;
  bool _isLoading = true;
  bool _hasError = false;
  final Map<int, bool> _checks = {};

  // [비동기] [수업:4장 상태관리] initState에서 서비스 로드를 시작한다 (await 없이 호출)
  @override
  void initState() {
    super.initState();
    _load();
  }

  /// [비동기] [통신] [수업:6장 비동기HTTP] [수업:4장 상태관리]
  /// ServiceRepository.getById로 서비스 1건을 읽는다.
  /// try → await 뒤 mounted 확인 → setState / catch → _hasError / finally → 로딩 해제
  Future<void> _load() async {
    try {
      // [상태관리] [수업:7장 Provider MVVM] main의 MultiProvider에 등록된 ServiceRepository를 context.read로 가져온다
      final service = await context.read<ServiceRepository>().getById(widget.serviceId);
      // [비동기] await 뒤 화면이 닫혔으면 setState하지 않는다
      if (!mounted) return;
      setState(() => _service = service);
    } catch (_) {
      if (!mounted) return;
      setState(() => _hasError = true);
    } finally {
      // [비동기] 성공·실패와 상관없이 로딩 해제
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // [수업:3장 레이아웃] 위젯 트리 요약
  // Scaffold
  //  ├ AppBar(preVisitTitle)
  //  └ Column
  //     ├ Expanded > SingleChildScrollView > Column
  //     │   ├ 서비스 카드(Container > Row > Icon + Column(제목, 위치))
  //     │   ├ 운영시간(Container > Row)
  //     │   ├ 체크리스트(Material > Column > CheckboxListTile 반복)
  //     │   ├ 절차 목록(Container > Column > Row(번호 원 + 제목))
  //     │   └ 방문 전 안내(Container > Row)
  //     └ 하단 버튼 Row(위치 확인 OutlinedButton, 절차 시작 ElevatedButton)
  // 로딩/오류/데이터 없음이면 각각 CircularProgressIndicator / error / noData 화면
  @override
  Widget build(BuildContext context) {
    // [상태관리] context.watch로 언어를 구독 → 언어가 바뀌면 이 화면도 다시 빌드
    final locale = context.watch<LocaleProvider>().locale;
    final strings = AppStrings(locale);

    if (_isLoading) {
      return Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator()));
    }
    if (_hasError) {
      return Scaffold(appBar: AppBar(), body: Center(child: Text(strings.error)));
    }
    if (_service == null) {
      return Scaffold(appBar: AppBar(), body: Center(child: Text(strings.noData)));
    }

    final s = _service!;
    final checklistItems = s.checklist.isNotEmpty ? s.checklist : [s.requirements];

    return Scaffold(
      appBar: AppBar(title: Text(strings.preVisitTitle)),
      backgroundColor: AppTheme.background,
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 선택 서비스 표시
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.divider),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.description, color: AppTheme.primary, size: 22),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s.title.resolve(locale),
                                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                              ),
                              Text(
                                s.location.resolve(locale),
                                style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // 운영시간
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.divider),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.access_time, color: AppTheme.primary, size: 20),
                        const SizedBox(width: 10),
                        Text(
                          s.hours.resolve(locale),
                          style: const TextStyle(fontSize: 13, color: AppTheme.textPrimary),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // 체크리스트 제목
                  Text(
                    strings.checklist,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                  ),
                  const SizedBox(height: 12),

                  // 준비물 체크리스트 (ListTile 터치 효과가 보이도록 Material로 배경을 칠한다)
                  Material(
                    color: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(color: AppTheme.divider),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: checklistItems.asMap().entries.map((entry) {
                        final i = entry.key;
                        final item = entry.value;
                        final checked = _checks[i] ?? false;
                        return Column(
                          children: [
                            CheckboxListTile(
                              value: checked,
                              // [상태관리] [흐름:서비스안내 4] 체크 토글 → setState로 _checks 갱신 후 재빌드
                              onChanged: (v) => setState(() => _checks[i] = v ?? false),
                              title: Text(
                                item.resolve(locale),
                                style: TextStyle(
                                  fontSize: 14,
                                  color: checked ? AppTheme.textSecondary : AppTheme.textPrimary,
                                  decoration: checked ? TextDecoration.lineThrough : null,
                                ),
                              ),
                              activeColor: AppTheme.primary,
                              controlAffinity: ListTileControlAffinity.leading,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                            ),
                            if (i < checklistItems.length - 1)
                              const Divider(height: 1, color: AppTheme.divider, indent: 16, endIndent: 16),
                          ],
                        );
                      }).toList(),
                    ),
                  ),

                  // 절차 (단계 이름 목록)
                  if (s.steps.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    Text(
                      strings.procedure,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.divider),
                      ),
                      child: Column(
                        children: s.steps.asMap().entries.map((entry) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Row(
                              children: [
                                Container(
                                  width: 26,
                                  height: 26,
                                  alignment: Alignment.center,
                                  decoration: const BoxDecoration(color: AppTheme.primary, shape: BoxShape.circle),
                                  child: Text(
                                    '${entry.key + 1}',
                                    style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    entry.value.title.resolve(locale),
                                    style: const TextStyle(fontSize: 14, color: AppTheme.textPrimary),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],

                  const SizedBox(height: 20),

                  // 방문 전 안내사항
                  Text(
                    strings.preVisitNotes,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppTheme.warning.withOpacity(0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.warning.withOpacity(0.3)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.info_outline, color: AppTheme.warning, size: 18),
                            const SizedBox(width: 8),
                            Text(
                              s.requirements.resolve(locale),
                              style: const TextStyle(fontSize: 13, color: AppTheme.textPrimary, fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 하단 버튼
          Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            color: Colors.white,
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    // [화면이동] 위치 확인 → openServiceLocation(building_location_screen.dart)이 BuildingLocationScreen을 push
                    onPressed: () => openServiceLocation(context, s),
                    icon: const Icon(Icons.location_on, size: 18),
                    label: Text(strings.checkLocation),
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    // [화면이동] 절차 시작 → _goToSteps로 GuideStepScreen 열기
                    onPressed: () => _goToSteps(s),
                    icon: const Icon(Icons.play_arrow, size: 18),
                    label: Text(strings.startProcedure),
                    style: ElevatedButton.styleFrom(minimumSize: const Size(0, 52)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// [화면이동] [흐름:서비스안내 4] [흐름:서비스안내 6] [수업:4장 상태관리]
  /// GuideStepScreen(serviceId, stepIndex: 0)을 push하고 pop<String> 결과를 기다린다.
  /// 결과가 'home'이면 자신도 pop(context, 'home')으로 위(ServiceDetailScreen)로 전달한다.
  /// 이전 단계: ServiceDetailScreen에서 PreVisitScreen 열기 → 다음 단계: GuideStepScreen (GuideViewModel..load)
  Future<void> _goToSteps(ServiceModel s) async {
    // [화면이동] [비동기] 생성자로 serviceId·stepIndex 전달, 돌아올 때 String('home' 또는 null)을 받는다
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => GuideStepScreen(serviceId: s.id, stepIndex: 0)),
    );
    // [비동기] await 뒤 mounted 확인
    if (!mounted) return;
    // [화면이동] [흐름:서비스안내 6] 'home'을 위 화면으로 그대로 전달
    if (result == 'home') Navigator.pop(context, 'home');
  }
}
