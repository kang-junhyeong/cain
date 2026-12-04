// ===== [구조] guide_step_screen.dart =====
// 역할: S08 단계별 안내 화면. GuideViewModel이 현재 단계 index를 들고, 이전/다음/완료로 단계를 넘긴다.
//       단계에 따라 구글맵 경로(StepRouteMap)나 건물 배치도(FloorPlanGuide)를 보여주고, AI 도우미(S09)·완료(S11)로 이동한다.
// 계층: View
// 누가 나를 쓰나: pre_visit_screen.dart(_PreVisitScreenState._goToSteps)가 Navigator.push<String>(GuideStepScreen(serviceId, stepIndex: 0))로 연다
// 내가 쓰는 것: GuideViewModel(ChangeNotifierProvider), ServiceRepository·BuildingRepository(context.read), LocaleProvider(context.watch),
//              StepNavButtons, StepRouteMap, FloorPlanGuide, AssistantScreen, CompletionScreen
// 관련 흐름: [흐름:서비스안내 5], [흐름:서비스안내 6], [흐름:AI도우미 1], [흐름:AI도우미 7]
// 수업 개념: [수업:3장 레이아웃], [수업:4장 상태관리], [수업:7장 Provider MVVM]
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../app_strings.dart';
import '../viewmodels/guide_view_model.dart';
import '../viewmodels/locale_provider.dart';
import '../models/service.dart';
import '../repositories/building_repository.dart';
import '../repositories/service_repository.dart';
import '../widgets/floor_plan_guide.dart';
import '../widgets/step_nav_button.dart';
import '../widgets/step_route_map.dart';
import 'assistant_screen.dart';
import 'completion_screen.dart';

// 단계별 시각 자료 연결 (모델 필드 추가 없이 단계 ID로 연결한다)

/// 건물까지 구글맵·도보 경로를 보여줄 단계 (서비스의 buildingId 좌표 사용)
const Set<String> _mapStepIds = {'step_enroll_01'};

/// 건물 안 배치도 길찾기를 보여줄 단계
const Map<String, _FloorPlanRoute> _floorPlanSteps = {
  'step_enroll_02': _FloorPlanRoute(
    // assets/map/진짜.png(학생회관 층별 안내)의 2F 부분을 잘라낸 이미지
    imagePath: 'assets/map/student_union_2f_guide.png',
    aspectRatio: 1400 / 760,
    floor: 2,
    // 배치도 이미지 기준 0~1 비율 좌표. 첫 점 = 현위치(2층 엘리베이터 앞 복도), 마지막 점 = 무인발급기
    // 시연용 임의 위치: 2층 가로 복도 오른쪽 끝. TODO(위치 확인): 실제 위치 확인 후 마지막 점 조정
    route: [
      Offset(0.44, 0.415),
      Offset(0.935, 0.415),
    ],
  ),
};

class _FloorPlanRoute {
  final String imagePath;
  final double aspectRatio;
  final int floor;
  final List<Offset> route;

  const _FloorPlanRoute({
    required this.imagePath,
    required this.aspectRatio,
    required this.floor,
    required this.route,
  });
}

/// [구조] [흐름:서비스안내 5] 단계 안내 화면의 입구.
/// [화면이동] 생성자 인자: serviceId, stepIndex (PreVisitScreen에서 전달)
/// 자신은 StatelessWidget이고, 상태는 아래에서 만드는 GuideViewModel이 가진다.
class GuideStepScreen extends StatelessWidget {
  final String serviceId;
  final int stepIndex;

  const GuideStepScreen({super.key, required this.serviceId, required this.stepIndex});

  @override
  Widget build(BuildContext context) {
    // [상태관리] [수업:7장 Provider MVVM] [흐름:서비스안내 5]
    // ChangeNotifierProvider(create)로 GuideViewModel을 만든다 → 이 화면 수명과 같고, 화면이 닫히면 dispose된다.
    // Repository는 main의 MultiProvider에서 context.read로 받아 생성자로 넘기고, 만들자마자 ..load()로 서비스·건물을 불러온다.
    return ChangeNotifierProvider(
      create: (context) => GuideViewModel(
        repository: context.read<ServiceRepository>(),
        buildingRepository: context.read<BuildingRepository>(),
        serviceId: serviceId,
        stepIndex: stepIndex,
      )..load(),
      child: const _GuideStepView(),
    );
  }
}

/// [구조] 실제 화면 본문. Navigator 결과를 받은 뒤 mounted를 확인해야 해서 StatefulWidget
class _GuideStepView extends StatefulWidget {
  const _GuideStepView();

  @override
  State<_GuideStepView> createState() => _GuideStepViewState();
}

class _GuideStepViewState extends State<_GuideStepView> {
  @override
  Widget build(BuildContext context) {
    // [상태관리] context.watch: 언어(LocaleProvider)와 GuideViewModel이 notifyListeners하면 다시 빌드
    // (next/prev/restart로 currentIndex가 바뀌면 화면이 새 단계로 바뀐다)
    final locale = context.watch<LocaleProvider>().locale;
    final strings = AppStrings(locale);
    final vm = context.watch<GuideViewModel>();
    final service = vm.service;

    // [비동기] GuideViewModel.load() 진행 중이면 로딩, 실패면 오류 문구, 단계가 없으면 noData
    if (vm.isLoading) {
      return Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator()));
    }
    if (vm.hasError) {
      return Scaffold(appBar: AppBar(), body: Center(child: Text(strings.error)));
    }
    if (service == null || service.steps.isEmpty) {
      return Scaffold(appBar: AppBar(), body: Center(child: Text(strings.noData)));
    }

    final steps = service.steps;
    final currentIndex = vm.currentIndex;
    final step = steps[currentIndex];
    final total = steps.length;
    final isLast = currentIndex == total - 1;

    // [수업:3장 레이아웃] 위젯 트리 요약
    // Scaffold
    //  ├ AppBar(서비스 제목 + bottom: LinearProgressIndicator 단계 진행률)
    //  └ Column
    //     ├ Expanded > SingleChildScrollView > Column
    //     │   ├ 단계 진행 Text, 단계 제목 Text
    //     │   ├ _buildStepVisual (StepRouteMap / FloorPlanGuide / Image / 아이콘)
    //     │   ├ 본문 Container, 주의사항 Container(Row)
    //     │   └ AI 질문 버튼(GestureDetector > Container > Row)
    //     └ StepNavButtons(이전 / 다음·완료)
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: Text(service.title.resolve(locale)),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(4),
          child: LinearProgressIndicator(
            value: (currentIndex + 1) / total,
            backgroundColor: AppTheme.divider,
            valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.primary),
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 단계 진행 표시
                  Text(
                    strings.stepProgress(currentIndex + 1, total),
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppTheme.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    step.title.resolve(locale),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                      height: 1.3,
                    ),
                  ),

                  const SizedBox(height: 20),

                  // 단계 시각 자료 (지도 / 배치도 / 이미지 / 아이콘 placeholder)
                  _buildStepVisual(step, vm, locale, currentIndex),

                  const SizedBox(height: 20),

                  // 본문 설명
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppTheme.divider),
                    ),
                    child: Text(
                      step.body.resolve(locale),
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppTheme.textPrimary,
                        height: 1.6,
                      ),
                    ),
                  ),

                  // 주의사항
                  if (step.caution != null) ...[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppTheme.warning.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.warning.withOpacity(0.3)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.warning_amber, color: AppTheme.warning, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  strings.caution,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.warning,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  step.caution!.resolve(locale),
                                  style: const TextStyle(fontSize: 13, color: AppTheme.textPrimary, height: 1.5),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 20),

                  // AI 질문 버튼
                  GestureDetector(
                    onTap: () => _openAssistant(step),
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.divider),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: AppTheme.accent.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(Icons.smart_toy, color: AppTheme.accent, size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(strings.askAI,
                                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppTheme.textPrimary)),
                                Text(strings.trackProgress,
                                    style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right, color: AppTheme.textSecondary),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 이전 / 다음 버튼
          StepNavButtons(
            hasPrev: currentIndex > 0,
            hasNext: true,
            isLast: isLast,
            // [상태관리] [흐름:서비스안내 5] 이전/다음은 vm.prev/vm.next(notifyListeners) → watch로 재빌드, 마지막 단계면 _complete
            onPrev: currentIndex > 0 ? vm.prev : null,
            onNext: isLast ? _complete : vm.next,
            prevLabel: strings.prevStep,
            nextLabel: strings.nextStep,
            completeLabel: strings.complete,
          ),
        ],
      ),
    );
  }

  /// [화면이동] [흐름:서비스안내 6] [수업:4장 상태관리]
  /// 마지막 단계에서 CompletionScreen(serviceId)을 push하고 pop<String> 결과를 기다린다.
  /// 'again' → vm.restart()로 0단계부터 다시 / 'home' → Navigator.pop(context, 'home')으로 PreVisitScreen에 전달
  /// 이전 단계: 단계 next() 반복 → 다음 단계: PreVisitScreen._goToSteps가 'home'을 받아 위로 전달
  // 완료 화면(S11)의 결과: 'again'이면 처음 단계로, 'home'이면 위로 전달한다.
  Future<void> _complete() async {
    // [상태관리] 이벤트 함수 안에서는 watch가 아니라 context.read로 ViewModel을 가져온다
    final vm = context.read<GuideViewModel>();
    // [화면이동] [비동기] 생성자로 serviceId 전달, CompletionScreen이 pop(context, 'home' / 'again')으로 돌려준다
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => CompletionScreen(serviceId: vm.serviceId)),
    );
    // [비동기] await 뒤 mounted 확인
    if (!mounted) return;
    if (result == 'again') {
      // [상태관리] currentIndex = 0 → notifyListeners → 첫 단계로 재빌드 (화면 이동 없음)
      vm.restart();
    } else if (result == 'home') {
      // [화면이동] 'home'을 이전 화면(PreVisitScreen)으로 전달
      Navigator.pop(context, 'home');
    }
  }

  /// [화면이동] [흐름:AI도우미 1] [흐름:AI도우미 7] [수업:4장 상태관리]
  /// AssistantScreen(serviceId, stepId)을 push<String>으로 열고, 추천 서비스 탭 시 pop<String>(id)로 돌아온 id를 받는다.
  /// 받은 id로 vm.serviceTitle()을 찾아 SnackBar로 알린다. 화면을 다시 만들지 않으므로 단계 index는 유지된다.
  /// 이전 단계: _MessageBubble 추천 서비스 탭 → Navigator.pop<String>(context, id)
  // AI 화면(S09)에서 고른 추천 서비스를 돌려받는다. 단계 index는 그대로 유지된다.
  Future<void> _openAssistant(GuideStep step) async {
    final vm = context.read<GuideViewModel>();
    // [화면이동] [비동기] 생성자로 serviceId·stepId 전달 → 결과 String(서비스 id) 또는 null(뒤로가기)
    final id = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => AssistantScreen(serviceId: vm.serviceId, stepId: step.id),
      ),
    );
    // [비동기] await 뒤 mounted 확인, 선택 없이 돌아오면(null) 끝
    if (!mounted || id == null) return;
    final locale = context.read<LocaleProvider>().locale;
    // [비동기] ServiceRepository에서 추천 서비스 제목 조회 (실패 시 null → id 그대로 표시)
    final title = await vm.serviceTitle(id, locale);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppStrings(locale).aiRecommendedService(title ?? id))),
    );
  }

  /// [흐름:서비스안내 5] 단계 id에 맞는 시각 자료를 고른다.
  /// _mapStepIds + 건물 좌표 있음 → StepRouteMap(구글맵·도보 경로) / _floorPlanSteps → FloorPlanGuide(배치도 애니메이션)
  /// 그 외 step.imagePath 이미지, 없으면 아이콘 placeholder
  /// ValueKey(step.id): 단계가 바뀌면 위젯을 새로 만들어 지도·애니메이션 State를 초기화한다
  Widget _buildStepVisual(GuideStep step, GuideViewModel vm, String locale, int index) {
    final building = vm.building;
    if (_mapStepIds.contains(step.id) && building != null && building.hasCoordinates) {
      return StepRouteMap(key: ValueKey(step.id), building: building, locale: locale);
    }

    final floorPlan = _floorPlanSteps[step.id];
    if (floorPlan != null) {
      return FloorPlanGuide(
        key: ValueKey(step.id),
        imagePath: floorPlan.imagePath,
        aspectRatio: floorPlan.aspectRatio,
        floorLabel: '${building?.name.resolve(locale) ?? ''} ${AppStrings(locale).floorLabel(floorPlan.floor)}'.trim(),
        route: floorPlan.route,
        locale: locale,
      );
    }

    if (step.imagePath != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: AspectRatio(
          aspectRatio: 16 / 10,
          child: Image.asset(step.imagePath!, fit: BoxFit.cover),
        ),
      );
    }

    return Container(
      width: double.infinity,
      height: 180,
      decoration: BoxDecoration(
        color: AppTheme.primary.withOpacity(0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Center(
        child: Icon(
          _stepIcon(index),
          size: 64,
          color: AppTheme.primary.withOpacity(0.4),
        ),
      ),
    );
  }

  IconData _stepIcon(int index) {
    const icons = [
      Icons.directions_walk,
      Icons.map_outlined,
      Icons.touch_app,
      Icons.download_done,
    ];
    return icons[index % icons.length];
  }
}
