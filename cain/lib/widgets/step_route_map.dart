// ===== [구조] step_route_map.dart =====
// 역할: 구글맵(google_maps_flutter)에 목적지 건물 마커를 찍고, 버튼을 누르면 geolocator로 현재 위치를 1회 받아
//       WalkingRouteService(TMAP 보행자 경로 HTTP)로 도보 경로 선과 소요 시간을 보여주는 공용 지도 위젯.
// 계층: 공용 위젯
// 누가 나를 쓰나: guide_step_screen.dart(_GuideStepViewState._buildStepVisual, _mapStepIds 단계), building_location_screen.dart(BuildingLocationScreen.build)
// 내가 쓰는 것: google_maps_flutter(GoogleMap, Marker, Polyline, GoogleMapController), geolocator(Geolocator 권한·현재 위치·거리),
//              services/walking_route_service.dart(WalkingRouteService, GeoPoint, WalkingRoute, WalkingRouteException), Building, AppStrings, AppTheme
// 관련 흐름: [흐름:서비스안내 3], [흐름:서비스안내 5]
// 수업 개념: [수업:2장 Dart], [수업:3장 레이아웃], [수업:4장 상태관리], [수업:6장 비동기HTTP]
// 참고: 위치 스트림(getPositionStream)은 쓰지 않는다. getCurrentPosition으로 현재 위치를 한 번만 받는다.
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../app_theme.dart';
import '../app_strings.dart';
import '../models/building.dart';
import '../services/walking_route_service.dart';

/// 단계 안내 화면에 들어가는 지도.
///
/// - 처음에는 목적지 건물 마커만 표시
/// - 우측 하단 버튼 → 위치 권한 요청 → 허용 시 현재 위치 표시 + 도보 경로(선)·소요 시간 표시
/// [구조] 지도 상태(위치·경로·진행 상태)를 스스로 가져야 해서 StatefulWidget
/// 생성자 인자: building(목적지, 좌표 필수), locale, routeService(생략하면 기본 TMAP 구현)
class StepRouteMap extends StatefulWidget {
  final Building building;
  final String locale;
  final WalkingRouteService? routeService;

  const StepRouteMap({
    super.key,
    required this.building,
    required this.locale,
    this.routeService,
  });

  @override
  State<StepRouteMap> createState() => _StepRouteMapState();
}

// [상태관리] [수업:2장 Dart] 경로 표시 진행 상태: idle(대기) → locating(위치 조회) → loading(경로 요청) → ready / failed
enum _RouteState { idle, locating, loading, ready, failed }

class _StepRouteMapState extends State<StepRouteMap> {
  static const double _initialZoom = 16.5;

  /// 경로 끝점과 건물 사이가 이보다 멀면 점선으로 이어 준다 (m)
  static const double _lastLegThresholdMeters = 10;

  // [통신] 경로 제공자. 생성자로 받은 것이 없으면 WalkingRouteService() factory → TmapWalkingRouteService
  late final WalkingRouteService _routeService =
      widget.routeService ?? WalkingRouteService();
  GoogleMapController? _controller;

  // [상태관리] 화면 상태 변수: 내 위치 표시 여부, 내 좌표, 받은 도보 경로, 진행 상태
  bool _locationEnabled = false;
  LatLng? _myPosition;
  WalkingRoute? _route;
  _RouteState _state = _RouteState.idle;

  // [수업:2장 Dart] getter + => : 건물 좌표를 LatLng로
  LatLng get _destination =>
      LatLng(widget.building.latitude!, widget.building.longitude!);

  AppStrings get _strings => AppStrings(widget.locale);

  // [수업:4장 상태관리] dispose: 지도 컨트롤러 정리
  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  // ───────────────────────── 위치 권한 · 현재 위치 ─────────────────────────

  /// [비동기] [흐름:서비스안내 5] 내 위치 버튼 처리
  /// 위치 서비스 켜짐 확인 → 권한 확인·요청 → setState(locating) → getCurrentPosition(15초 제한) → _loadRoute()
  /// 이미 조회 중이면 중복 요청을 막는다
  Future<void> _onMyLocationPressed() async {
    if (_state == _RouteState.locating || _state == _RouteState.loading) return;

    // [비동기] 기기 위치 서비스가 꺼져 있으면 설정 열기 SnackBar
    if (!await Geolocator.isLocationServiceEnabled()) {
      _showSnack(_strings.locationServiceOff,
          action: Geolocator.openLocationSettings);
      return;
    }

    // [비동기] 위치 권한 확인 → 거부 상태면 요청, 영구 거부면 앱 설정 열기 안내
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.deniedForever) {
      _showSnack(_strings.locationPermissionForever,
          action: Geolocator.openAppSettings);
      return;
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.unableToDetermine) {
      _showSnack(_strings.locationPermissionDenied);
      return;
    }

    // [상태관리] 내 위치 표시 켜고 진행 상태를 locating으로 → 버튼에 로딩 표시
    setState(() {
      _locationEnabled = true;
      _state = _RouteState.locating;
    });

    final Position position;
    // [비동기] try/catch: 현재 위치 1회 조회, 실패하면 mounted 확인 후 failed 상태
    try {
      position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 15),
        ),
      );
    } catch (e) {
      debugPrint('[StepRouteMap] 현재 위치 조회 실패: $e');
      if (!mounted) return;
      setState(() => _state = _RouteState.failed);
      return;
    }
    // [비동기] await 뒤 mounted 확인
    if (!mounted) return;

    _myPosition = LatLng(position.latitude, position.longitude);
    await _loadRoute();
  }

  // ───────────────────────── 도보 경로 ─────────────────────────

  /// [통신] [비동기] [수업:6장 비동기HTTP]
  /// WalkingRouteService.getRoute(내 위치 → 건물)로 도보 경로를 HTTP 요청한다 (TMAP POST, JSON 응답 파싱은 서비스 안에서).
  /// 성공: setState(ready) + 카메라를 경로에 맞춤 / WalkingRouteException: setState(failed) + 내 위치·건물에 맞춤
  Future<void> _loadRoute() async {
    final from = _myPosition;
    if (from == null) return;

    // [상태관리] loading 상태로 바꾸고 이전 경로 지우기
    setState(() {
      _state = _RouteState.loading;
      _route = null;
    });

    try {
      // [통신] [비동기] 경로 요청 (GeoPoint로 좌표 변환해서 전달)
      final route = await _routeService.getRoute(
        from: GeoPoint(from.latitude, from.longitude),
        to: GeoPoint(_destination.latitude, _destination.longitude),
      );
      // [비동기] await 뒤 mounted 확인 → [상태관리] setState로 경로 저장, ready
      if (!mounted) return;
      setState(() {
        _route = route;
        _state = _RouteState.ready;
      });
      _fitCamera([
        for (final p in route.points) LatLng(p.latitude, p.longitude),
        _destination
      ]);
    // [비동기] 키 없음·네트워크·경로 없음 실패는 WalkingRouteException으로 받는다
    } on WalkingRouteException catch (e) {
      debugPrint('[StepRouteMap] 도보 경로 조회 실패: $e');
      if (!mounted) return;
      setState(() => _state = _RouteState.failed);
      // 경로가 없어도 내 위치와 건물이 한 화면에 보이도록 맞춘다
      _fitCamera([from, _destination]);
    }
  }

  /// 점 목록을 모두 감싸는 영역(LatLngBounds)을 계산해 지도 카메라를 이동한다 (GoogleMapController.animateCamera)
  void _fitCamera(List<LatLng> points) {
    final controller = _controller;
    if (controller == null || points.isEmpty) return;

    var south = points.first.latitude, north = south;
    var west = points.first.longitude, east = west;
    for (final p in points) {
      if (p.latitude < south) south = p.latitude;
      if (p.latitude > north) north = p.latitude;
      if (p.longitude < west) west = p.longitude;
      if (p.longitude > east) east = p.longitude;
    }
    controller.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
            southwest: LatLng(south, west), northeast: LatLng(north, east)),
        48,
      ),
    );
  }

  // ───────────────────────── 지도 요소 ─────────────────────────

  /// 목적지 건물 마커 1개
  Set<Marker> get _markers => {
        Marker(
          markerId: MarkerId('building_${widget.building.id}'),
          position: _destination,
          infoWindow:
              InfoWindow(title: widget.building.name.resolve(widget.locale)),
        ),
      };

  /// 도보 경로 선(Polyline). 경로 끝과 건물 사이가 10m보다 멀면 점선을 추가한다 (Geolocator.distanceBetween)
  Set<Polyline> get _polylines {
    final route = _route;
    if (route == null) return {};

    final path = [
      for (final p in route.points) LatLng(p.latitude, p.longitude)
    ];
    final lines = <Polyline>{
      Polyline(
        polylineId: const PolylineId('walking_route'),
        points: path,
        color: AppTheme.primary,
        width: 5,
        jointType: JointType.round,
        startCap: Cap.roundCap,
        endCap: Cap.roundCap,
      ),
    };

    // 경로가 건물 앞 도로에서 끝나는 경우, 건물까지 남은 구간을 점선으로 표시
    final end = path.last;
    final gap = Geolocator.distanceBetween(
      end.latitude,
      end.longitude,
      _destination.latitude,
      _destination.longitude,
    );
    if (gap > _lastLegThresholdMeters) {
      lines.add(Polyline(
        polylineId: const PolylineId('walking_route_last_leg'),
        points: [end, _destination],
        color: AppTheme.primary,
        width: 4,
        patterns: [PatternItem.dot, PatternItem.gap(10)],
      ));
    }
    return lines;
  }

  // ───────────────────────── UI ─────────────────────────

  // [수업:3장 레이아웃] 위젯 트리 요약
  // Column
  //  ├ ClipRRect > SizedBox(260) > Stack
  //  │   ├ GoogleMap(markers, polylines, myLocationEnabled)
  //  │   └ Positioned > FloatingActionButton.small(내 위치, 진행 중이면 CircularProgressIndicator)
  //  └ _buildStatus (Row: 상태 아이콘 + 안내/소요 시간 Text)
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            height: 260,
            child: Stack(
              children: [
                GoogleMap(
                  initialCameraPosition:
                      CameraPosition(target: _destination, zoom: _initialZoom),
                  // 지도가 만들어지면 컨트롤러를 저장 (카메라 이동에 사용)
                  onMapCreated: (c) => _controller = c,
                  markers: _markers,
                  polylines: _polylines,
                  myLocationEnabled: _locationEnabled,
                  myLocationButtonEnabled: false, // 기본 버튼 대신 아래 커스텀 버튼 사용
                  zoomControlsEnabled: false,
                  mapToolbarEnabled: false,
                  // 스크롤 화면 안에서도 지도를 끌어서 움직일 수 있도록
                  gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
                    Factory<OneSequenceGestureRecognizer>(
                        () => EagerGestureRecognizer()),
                  },
                ),
                Positioned(
                  right: 12,
                  bottom: 12,
                  child: FloatingActionButton.small(
                    heroTag: 'step_route_map_my_location',
                    tooltip: _strings.myLocation,
                    backgroundColor: Colors.white,
                    foregroundColor: AppTheme.primary,
                    onPressed: _onMyLocationPressed,
                    child: _state == _RouteState.locating ||
                            _state == _RouteState.loading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.my_location),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        _buildStatus(),
      ],
    );
  }

  /// _state에 따라 지도 아래 안내 문구를 고른다 (ready면 walkingSummary로 분·거리 표시)
  Widget _buildStatus() {
    final IconData icon;
    final String text;
    Color color = AppTheme.textSecondary;

    switch (_state) {
      case _RouteState.idle:
        icon = Icons.touch_app;
        text = _strings.mapTapMyLocation;
      case _RouteState.locating:
      case _RouteState.loading:
        icon = Icons.directions_walk;
        text = _strings.mapFindingRoute;
      case _RouteState.ready:
        final route = _route!;
        icon = Icons.directions_walk;
        text = _strings.walkingSummary(
            (route.durationSeconds / 60).ceil(), route.distanceMeters);
        color = AppTheme.primary;
      case _RouteState.failed:
        icon = Icons.info_outline;
        text = _strings.routeUnavailable;
        color = AppTheme.warning;
    }

    return Row(
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 13,
              color: color,
              fontWeight: _state == _RouteState.ready
                  ? FontWeight.w700
                  : FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  /// [비동기] mounted 확인 후 SnackBar. action이 있으면 '설정 열기' 버튼을 붙인다 (콜백 전달)
  void _showSnack(String message, {Future<bool> Function()? action}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        action: action == null
            ? null
            : SnackBarAction(
                label: _strings.openSettings, onPressed: () => action()),
      ),
    );
  }
}
