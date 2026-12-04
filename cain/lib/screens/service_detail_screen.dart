// ===== [구조] service_detail_screen.dart =====
// 역할: 서비스 상세 화면. 위치·운영시간·준비 서류·대상을 보여 주고 '위치 확인' / '절차 시작' 버튼을 둔다.
// 계층: View
// 누가 나를 쓰나: screens/home_screen.dart _HomeTab._openDetail(), _SearchTab._openDetail(), screens/service_list_screen.dart _ServiceListScreenState._openDetail()
// 내가 쓰는 것: repositories/service_repository.dart ServiceRepository(context.read), screens/pre_visit_screen.dart PreVisitScreen, screens/building_location_screen.dart openServiceLocation(), viewmodels/locale_provider.dart LocaleProvider
// 관련 흐름: [흐름:서비스안내 3], [흐름:서비스안내 6], [흐름:서비스검색 3]
// 수업 개념: [수업:4장 상태관리] (initState, setState, push<T>/pop<T>), [수업:6장 비동기HTTP] (async/await), [수업:3장 레이아웃] (Column, Row, Expanded)
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../app_strings.dart';
import '../viewmodels/locale_provider.dart';
import '../models/service.dart';
import '../repositories/service_repository.dart';
import 'building_location_screen.dart';
import 'pre_visit_screen.dart';

/// [구조] 서비스 상세 화면.
/// [화면이동] 생성자로 serviceId(필수)를 받는다.
/// [화면이동] PreVisitScreen에서 'home'을 돌려받으면 Navigator.pop(context, 'home')으로 위로 전달한다.
class ServiceDetailScreen extends StatefulWidget {
  final String serviceId;

  const ServiceDetailScreen({super.key, required this.serviceId});

  @override
  State<ServiceDetailScreen> createState() => _ServiceDetailScreenState();
}

class _ServiceDetailScreenState extends State<ServiceDetailScreen> {
  // [상태관리] setState로 바꾸는 화면 상태: 서비스, 로딩 여부, 오류 여부
  ServiceModel? _service;
  bool _isLoading = true;
  bool _hasError = false;

  // [수업:4장 상태관리] initState에서 상세 정보 로드를 시작한다.
  @override
  void initState() {
    super.initState();
    _load();
  }

  /// [흐름:서비스안내 3] setState 로드: ServiceRepository.getById(serviceId).
  /// 이전 단계: _ServiceListScreenState._openDetail() 또는 HomeScreen 탭의 _openDetail() → 다음 단계: _goToPreVisit()
  /// [비동기] [수업:4장 상태관리] try(await → mounted 확인 → setState) / catch(_hasError) / finally(로딩 해제)
  Future<void> _load() async {
    try {
      // [상태관리] context.read로 Repository를 가져와 [비동기] getById()를 await
      final service = await context.read<ServiceRepository>().getById(widget.serviceId);
      // [비동기] await 뒤 화면이 닫혔으면 setState하지 않는다.
      if (!mounted) return;
      // [상태관리] 받은 서비스로 다시 그린다(null이면 noData 표시).
      setState(() => _service = service);
    } catch (_) {
      if (!mounted) return;
      // [비동기] 실패 시 오류 상태 → strings.error 표시
      setState(() => _hasError = true);
    } finally {
      // [비동기] 성공·실패 모두 로딩 해제
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // [수업:3장 레이아웃] 위젯 트리 요약:
  // 로딩/오류/데이터 없음이면 각각 단순 Scaffold를 먼저 반환.
  // 정상: Scaffold > Column
  //   ├ Expanded > SingleChildScrollView > Column
  //   │   ├ 배너 Container(아이콘)
  //   │   └ Padding > Column(Row(제목 + 검수 배지), 요약 Text, 이용 안내 카드 Container > Column(_InfoRow × 4))
  //   └ 하단 Container > Row(Expanded(OutlinedButton 위치 확인), Expanded(ElevatedButton 절차 시작))
  @override
  Widget build(BuildContext context) {
    // [상태관리] context.watch: 언어가 바뀌면 resolve(locale) 문구를 다시 그린다.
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

    return Scaffold(
      appBar: AppBar(title: Text(s.title.resolve(locale))),
      backgroundColor: AppTheme.background,
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 배너
                  Container(
                    width: double.infinity,
                    height: 120,
                    color: AppTheme.primary.withOpacity(0.1),
                    child: Center(
                      child: Icon(_iconFromName(s.iconName), size: 48, color: AppTheme.primary),
                    ),
                  ),

                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 제목 + 검수 배지
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                s.title.resolve(locale),
                                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
                              ),
                            ),
                            if (s.isVerified)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: AppTheme.success.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: AppTheme.success.withOpacity(0.3)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.verified, size: 14, color: AppTheme.success),
                                    const SizedBox(width: 4),
                                    Text(strings.verifiedBadge,
                                        style: const TextStyle(fontSize: 12, color: AppTheme.success, fontWeight: FontWeight.w500)),
                                  ],
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(s.summary.resolve(locale),
                            style: const TextStyle(fontSize: 14, color: AppTheme.textSecondary, height: 1.5)),

                        const SizedBox(height: 20),
                        // 이용 안내 카드
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppTheme.divider),
                          ),
                          child: Column(
                            children: [
                              _InfoRow(icon: Icons.location_on, label: strings.locationLabel, value: s.location.resolve(locale)),
                              _divider(),
                              _InfoRow(icon: Icons.access_time, label: strings.hoursLabel, value: s.hours.resolve(locale)),
                              _divider(),
                              _InfoRow(icon: Icons.badge, label: strings.requirementsLabel, value: s.requirements.resolve(locale)),
                              _divider(),
                              _InfoRow(icon: Icons.people, label: strings.targetUsersLabel, value: s.targetUsers.resolve(locale)),
                            ],
                          ),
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
                    // [흐름:서비스안내 3] [화면이동] 위치 버튼 → building_location_screen.dart의 openServiceLocation(context, s)
                    // (건물·좌표가 있으면 그 함수 안에서 BuildingLocationScreen으로 이동, 없으면 안내 문구만 표시)
                    onPressed: () => openServiceLocation(context, s),
                    icon: const Icon(Icons.location_on, size: 18),
                    label: Text(strings.checkLocation),
                    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton.icon(
                    // 단계가 없으면 null을 넘겨 버튼 비활성화
                    onPressed: s.steps.isEmpty ? null : () => _goToPreVisit(s),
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

  /// [흐름:서비스안내 3] '절차 시작' → 방문 전 준비 화면(S04)으로 이동하고 결과를 기다린다.
  /// 이전 단계: _load() → 다음 단계: PreVisitScreen ([흐름:서비스안내 4])
  /// [흐름:서비스안내 6] PreVisitScreen이 'home'을 돌려주면 위로 'home' 전달.
  Future<void> _goToPreVisit(ServiceModel s) async {
    // [화면이동] [수업:4장 상태관리] await Navigator.push<String>: 생성자로 serviceId(s.id)를 넘기고 pop 결과를 받는다.
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => PreVisitScreen(serviceId: s.id)),
    );
    // [비동기] await 뒤 mounted 확인 후 context 사용
    if (!mounted) return;
    // [화면이동] 'home'이면 pop(context, 'home')으로 이전 화면(ServiceListScreen / HomeScreen 탭)에 전달
    if (result == 'home') Navigator.pop(context, 'home');
  }

  Widget _divider() => const Divider(height: 1, color: AppTheme.divider, indent: 16, endIndent: 16);

  // [수업:2장 Dart] JSON의 iconName 문자열을 Material 아이콘으로 바꾼다(switch).
  IconData _iconFromName(String name) {
    switch (name) {
      case 'school': return Icons.school;
      case 'grade': return Icons.grade;
      case 'workspace_premium': return Icons.workspace_premium;
      case 'restaurant': return Icons.restaurant;
      case 'laptop': return Icons.laptop;
      default: return Icons.description;
    }
  }
}

// [수업:3장 레이아웃] 아이콘 + 라벨(고정 폭 SizedBox) + 값(Expanded)을 한 줄 Row로 보여 주는 화면 전용 위젯
class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _InfoRow({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppTheme.primary),
          const SizedBox(width: 12),
          SizedBox(
            width: 70,
            child: Text(label, style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(value, style: const TextStyle(fontSize: 13, color: AppTheme.textPrimary, fontWeight: FontWeight.w500)),
          ),
        ],
      ),
    );
  }
}
