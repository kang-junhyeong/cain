// ===== [구조] building_location_screen.dart =====
// 역할: 서비스가 있는 건물 위치를 지도(StepRouteMap)로 보여주는 화면과, 그 화면을 여는 공용 함수 openServiceLocation.
// 계층: View
// 누가 나를 쓰나: service_detail_screen.dart(ServiceDetailScreen), pre_visit_screen.dart(PreVisitScreen)의 위치 확인 버튼 → openServiceLocation()
// 내가 쓰는 것: BuildingRepository(context.read), LocaleProvider(context.read/watch), Building, ServiceModel, StepRouteMap, AppStrings
// 관련 흐름: [흐름:서비스안내 3]
// 수업 개념: [수업:3장 레이아웃], [수업:4장 상태관리], [수업:6장 비동기HTTP], [수업:7장 Provider MVVM]
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../app_strings.dart';
import '../models/building.dart';
import '../models/service.dart';
import '../repositories/building_repository.dart';
import '../viewmodels/locale_provider.dart';
import '../widgets/step_route_map.dart';

/// [화면이동] [비동기] [흐름:서비스안내 3]
/// 화면 클래스 밖의 최상위 함수라서 State.mounted 대신 context.mounted를 확인한다.
/// 매개변수: 호출한 화면의 context, 위치를 볼 service
/// 서비스의 건물 위치를 지도로 연다.
/// 건물 정보나 좌표가 없으면 안내 문구만 띄운다.
Future<void> openServiceLocation(BuildContext context, ServiceModel service) async {
  // [상태관리] 함수 안이라 watch가 아니라 context.read로 현재 언어만 읽는다
  final locale = context.read<LocaleProvider>().locale;
  final strings = AppStrings(locale);
  final buildingId = service.buildingId;

  Building? building;
  if (buildingId != null) {
    // [비동기] [통신] try/catch: BuildingRepository.getById로 건물 정보 로드, 실패해도 앱은 멈추지 않고 로그만 남긴다
    try {
      building = await context.read<BuildingRepository>().getById(buildingId);
    } catch (e) {
      debugPrint('[openServiceLocation] 건물 정보 로드 실패: $e');
    }
  }
  // [비동기] await 뒤 화면이 닫혔으면 중단 (context.mounted 확인)
  if (!context.mounted) return;

  // 건물이나 좌표가 없으면 화면 이동 없이 SnackBar 안내만
  if (building == null || !building.hasCoordinates) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(strings.locationUnavailable)),
    );
    return;
  }

  // [화면이동] BuildingLocationScreen을 push. 생성자로 building(건물)과 locationText(서비스 상세 위치 문구)를 넘긴다. 돌려받는 값은 없음
  await Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => BuildingLocationScreen(
        building: building!,
        locationText: service.location.resolve(locale),
      ),
    ),
  );
}

/// [구조] 건물 위치 지도 화면. 상태가 없어 StatelessWidget, 지도·위치 상태는 StepRouteMap 안에서 관리한다.
/// [화면이동] 생성자 인자: building, locationText (openServiceLocation에서 전달)
class BuildingLocationScreen extends StatelessWidget {
  final Building building;

  /// 서비스에 적힌 상세 위치 (예: 학생회관 2층 무인발급기)
  final String? locationText;

  const BuildingLocationScreen({super.key, required this.building, this.locationText});

  // [수업:3장 레이아웃] 위젯 트리 요약
  // Scaffold > AppBar(checkLocation) + SingleChildScrollView > Column
  //   ├ 건물 이름 Text
  //   ├ (locationText 있으면) Row(Icon + Expanded Text)
  //   └ StepRouteMap(구글맵 + 도보 경로)
  @override
  Widget build(BuildContext context) {
    // [상태관리] context.watch로 언어 구독 → 언어 변경 시 재빌드
    final locale = context.watch<LocaleProvider>().locale;
    final strings = AppStrings(locale);

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(title: Text(strings.checkLocation)),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              building.name.resolve(locale),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppTheme.textPrimary),
            ),
            if (locationText != null && locationText!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(Icons.location_on, size: 16, color: AppTheme.primary),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      locationText!,
                      style: const TextStyle(fontSize: 14, color: AppTheme.textSecondary),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            StepRouteMap(building: building, locale: locale),
          ],
        ),
      ),
    );
  }
}
