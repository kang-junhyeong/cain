// ===== [구조] campus_screen.dart =====
// 역할: 캠퍼스 건물 목록 화면(지도 보류 중 폴백). BuildingRepository에서 건물 전체를 읽어 ListView로 보여준다.
// 계층: View
// 누가 나를 쓰나: 현재 앱 안에서 이 화면을 여는 코드 없음 (어느 파일도 CampusScreen을 import/생성하지 않음)
// 내가 쓰는 것: BuildingRepository(context.read), LocaleProvider(context.watch), Building, AppStrings
// 관련 흐름: 없음
// 수업 개념: [수업:3장 레이아웃], [수업:4장 상태관리], [수업:6장 비동기HTTP], [수업:7장 Provider MVVM]
// TODO(지도 보류): 캠퍼스 지도 화면 — 구현 대기 중
//
// 재개 조건:
//   1. 지도 방식 결정 (Google Maps API 또는 WebView 네이버지도)
//   2. Google Maps 사용 시 pubspec.yaml에 google_maps_flutter 추가 및 API 키 설정
//   3. 한기대 주요 건물 위도·경도 데이터 수집 → buildings.json 업데이트
//   4. 층별 배치도 이미지 확보 → assets/maps/ 에 추가
//
// 구현 계획:
//   - 캠퍼스 전체 지도: BuildingMarker 클릭 → 건물 정보 바텀시트
//   - 층별 배치도: 이미지 + Stack 위 AbsolutePositioned 마커 (Room.x, Room.y 0~1 좌표)
//   - 도면 없는 건물: 공간 목록(ListView) 폴백
//   - 지도 없이 목록형 건물 표시는 아래 _CampusFallback 에 임시 구현

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../app_strings.dart';
import '../viewmodels/locale_provider.dart';
import '../models/building.dart';
import '../repositories/building_repository.dart';

/// [구조] 캠퍼스 건물 목록 화면 (현재 앱에서 열리지 않는 화면). 생성자 인자 없음
class CampusScreen extends StatefulWidget {
  const CampusScreen({super.key});

  @override
  State<CampusScreen> createState() => _CampusScreenState();
}

class _CampusScreenState extends State<CampusScreen> {
  // [상태관리] 화면 상태 변수: 건물 목록, 로딩/오류 플래그
  List<Building> _buildings = [];
  bool _isLoading = true;
  bool _hasError = false;

  // [비동기] [수업:4장 상태관리] initState에서 건물 목록 로드 시작
  @override
  void initState() {
    super.initState();
    _load();
  }

  /// [비동기] [수업:6장 비동기HTTP] [수업:4장 상태관리]
  /// try → await getAll → mounted 확인 → setState / catch → _hasError / finally → 로딩 해제
  Future<void> _load() async {
    try {
      // [상태관리] [수업:7장 Provider MVVM] MultiProvider에 등록된 BuildingRepository를 context.read로 가져온다
      final buildings = await context.read<BuildingRepository>().getAll();
      if (!mounted) return;
      setState(() => _buildings = buildings);
    } catch (_) {
      if (!mounted) return;
      setState(() => _hasError = true);
    } finally {
      // [비동기] 성공·실패와 상관없이 로딩 해제
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // [수업:3장 레이아웃] 위젯 트리 요약
  // Scaffold > AppBar(campusTitle) + body: 로딩 CircularProgressIndicator / 오류 Text / _CampusFallback
  // _CampusFallback: Column > 보류 안내 배너(Container > Row) + Expanded > ListView.builder(건물 카드 Row)
  @override
  Widget build(BuildContext context) {
    // [상태관리] context.watch로 언어 구독 → 언어 변경 시 재빌드
    final locale = context.watch<LocaleProvider>().locale;
    final strings = AppStrings(locale);

    return Scaffold(
      appBar: AppBar(title: Text(strings.campusTitle)),
      backgroundColor: AppTheme.background,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _hasError
              ? Center(child: Text(strings.error))
              : _CampusFallback(buildings: _buildings, locale: locale, strings: strings),
    );
  }
}

/// [수업:3장 레이아웃] 화면 전용 private 위젯. 생성자로 buildings·locale·strings를 받아 그리기만 한다
/// 지도 미구현 동안 표시되는 건물 목록 폴백
class _CampusFallback extends StatelessWidget {
  final List<Building> buildings;
  final String locale;
  final AppStrings strings;

  const _CampusFallback({required this.buildings, required this.locale, required this.strings});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // 보류 안내 배너
        Container(
          margin: const EdgeInsets.all(20),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.warning.withOpacity(0.08),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.warning.withOpacity(0.4)),
          ),
          child: Row(
            children: [
              const Icon(Icons.construction, color: AppTheme.warning, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  strings.mapComingSoon,
                  style: const TextStyle(fontSize: 13, color: AppTheme.textPrimary),
                ),
              ),
            ],
          ),
        ),

        // 건물 목록
        Expanded(
          child: buildings.isEmpty
              ? Center(child: Text(strings.noData))
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  itemCount: buildings.length,
                  itemBuilder: (ctx, i) {
                    final b = buildings[i];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.divider),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: AppTheme.primary.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.apartment, color: AppTheme.primary, size: 24),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(b.name.resolve(locale),
                                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                                if (!b.hasCoordinates)
                                  Text(strings.locationUnavailable,
                                      style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
