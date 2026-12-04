// ===== [구조] walking_route_service.dart =====
// 역할: TMAP 보행자 경로 API를 http.post로 호출해 도보 경로(좌표 목록·거리·시간)를 돌려준다
// 계층: Service
// 누가 나를 쓰나: widgets/step_route_map.dart StepRouteMap (GuideStepScreen 안내 단계 지도, WalkingRouteService() 기본 구현)
// 내가 쓰는 것: http, dart:convert(jsonEncode/jsonDecode/utf8), String.fromEnvironment('TMAP_APP_KEY')
// 관련 흐름: [흐름:서비스안내 5]
// 수업 개념: [수업:6장 비동기HTTP] [수업:2장 Dart]
import 'dart:convert';

import 'package:http/http.dart' as http;

/// 위도·경도 한 점 (지도 SDK에 의존하지 않는 공통 좌표 타입)
/// [수업:2장 Dart] const 생성자를 가진 값 클래스
class GeoPoint {
  final double latitude;
  final double longitude;

  const GeoPoint(this.latitude, this.longitude);
}

/// 도보 경로 결과
/// [수업:2장 Dart] 경로 결과 묶음 (명명된 매개변수 생성자)
class WalkingRoute {
  /// 경로를 이루는 좌표 목록 (출발 → 도착 순서)
  final List<GeoPoint> points;

  /// 총 거리 (m)
  final int distanceMeters;

  /// 예상 소요 시간 (초)
  final int durationSeconds;

  const WalkingRoute({
    required this.points,
    required this.distanceMeters,
    required this.durationSeconds,
  });
}

/// 경로 조회 실패 사유
/// StepRouteMap은 사유와 상관없이 WalkingRouteException이면 failed 상태로 표시한다
enum WalkingRouteError { missingApiKey, network, noRoute }

class WalkingRouteException implements Exception {
  final WalkingRouteError reason;
  final String? detail;

  const WalkingRouteException(this.reason, [this.detail]);

  @override
  String toString() =>
      'WalkingRouteException($reason${detail != null ? ': $detail' : ''})';
}

/// 도보 경로 제공자.
///
/// 화면은 이 인터페이스만 사용한다. 경로 데이터 출처(TMAP, 추후 Google Routes API 등)를
/// 바꿀 때는 구현체만 교체하면 된다.
/// [구조] abstract 계약 + factory 생성자로 기본 구현을 고른다 (구현 교체 방식)
abstract class WalkingRouteService {
  Future<WalkingRoute> getRoute({required GeoPoint from, required GeoPoint to});

  /// 현재 사용하는 기본 구현체
  // [수업:2장 Dart] factory: WalkingRouteService()라고 쓰면 TmapWalkingRouteService를 돌려준다
  factory WalkingRouteService() => TmapWalkingRouteService();
}

/// TMAP 보행자 경로 API (SK open API) 구현체.
///
/// - 키: `--dart-define-from-file=env.json`의 `TMAP_APP_KEY`
/// - TODO(보안): 정식 배포 시에는 앱에서 직접 호출하지 말고 FastAPI 서버를 경유해 키를 서버에만 둔다.
/// [통신] 실제 HTTP 구현
class TmapWalkingRouteService implements WalkingRouteService {
  // 키 값은 코드에 쓰지 않고 실행할 때 주입받는다
  static const String _appKey = String.fromEnvironment('TMAP_APP_KEY');
  static const String _endpoint =
      'https://apis.openapi.sk.com/tmap/routes/pedestrian?version=1&format=json';
  static const Duration _timeout = Duration(seconds: 10);

  final http.Client _client;

  // [수업:2장 Dart] 선택 매개변수: 테스트에서 다른 http.Client를 넣을 수 있게, 없으면 기본 Client
  TmapWalkingRouteService({http.Client? client})
      : _client = client ?? http.Client();

  // [통신] [비동기] [흐름:서비스안내 5] 이전 단계: GuideStepScreen → StepRouteMap(건물 좌표 있음) → getRoute() → 다음 단계: StepRouteMap이 await 뒤 setState로 _route 저장·경로 표시
  @override
  Future<WalkingRoute> getRoute(
      {required GeoPoint from, required GeoPoint to}) async {
    // 키가 없으면 요청하지 않고 missingApiKey 예외
    if (_appKey.isEmpty || _appKey.startsWith('여기에')) {
      throw const WalkingRouteException(WalkingRouteError.missingApiKey);
    }

    // [비동기] try/catch: 네트워크 오류·타임아웃은 network 사유 예외로 바꿔 던진다
    final http.Response response;
    try {
      // [통신] [수업:6장 비동기HTTP] await post: 헤더에 appKey, body는 출발·도착 좌표를 jsonEncode
      response = await _client
          .post(
            Uri.parse(_endpoint),
            headers: {
              'appKey': _appKey,
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              // TMAP은 X = 경도, Y = 위도
              'startX': from.longitude.toString(),
              'startY': from.latitude.toString(),
              'endX': to.longitude.toString(),
              'endY': to.latitude.toString(),
              'reqCoordType': 'WGS84GEO',
              'resCoordType': 'WGS84GEO',
              // 출발지·도착지 이름은 필수이며 UTF-8 URL 인코딩 값이어야 한다
              'startName': Uri.encodeComponent('출발'),
              'endName': Uri.encodeComponent('도착'),
            }),
          )
          // [비동기] 10초 timeout
          .timeout(_timeout);
    } catch (e) {
      throw WalkingRouteException(WalkingRouteError.network, e.toString());
    }

    // [통신] [수업:6장 비동기HTTP] 상태 코드 확인: 200이 아니면 noRoute 예외
    if (response.statusCode != 200) {
      throw WalkingRouteException(
        WalkingRouteError.noRoute,
        'HTTP ${response.statusCode}: ${response.body}',
      );
    }

    // [통신] 한글이 깨지지 않게 bodyBytes를 utf8.decode 한 뒤 파싱
    return _parse(utf8.decode(response.bodyBytes));
  }

  /// TMAP 응답(GeoJSON FeatureCollection)을 [WalkingRoute]로 변환한다.
  /// - 첫 번째 Point feature의 properties에 totalDistance(m), totalTime(초)가 있다.
  /// - LineString feature들의 좌표를 이어 붙이면 전체 경로가 된다. 좌표는 [경도, 위도] 순서.
  static WalkingRoute _parse(String body) {
    // [통신] [수업:6장 비동기HTTP] jsonDecode → Map. features가 없으면 빈 목록(?? [])
    final json = jsonDecode(body) as Map<String, dynamic>;
    final features =
        (json['features'] as List<dynamic>? ?? []).cast<Map<String, dynamic>>();

    int? distance;
    int? duration;
    final points = <GeoPoint>[];

    for (final feature in features) {
      final geometry = feature['geometry'] as Map<String, dynamic>?;
      final properties = feature['properties'] as Map<String, dynamic>? ?? {};

      distance ??= (properties['totalDistance'] as num?)?.toInt();
      duration ??= (properties['totalTime'] as num?)?.toInt();

      if (geometry?['type'] == 'LineString') {
        for (final coord in (geometry!['coordinates'] as List<dynamic>)) {
          final c = coord as List<dynamic>;
          final point =
              GeoPoint((c[1] as num).toDouble(), (c[0] as num).toDouble());
          // 구간 경계에서 같은 좌표가 반복되면 건너뛴다
          if (points.isEmpty ||
              points.last.latitude != point.latitude ||
              points.last.longitude != point.longitude) {
            points.add(point);
          }
        }
      }
    }

    if (points.length < 2 || distance == null || duration == null) {
      throw const WalkingRouteException(
          WalkingRouteError.noRoute, 'empty route');
    }

    return WalkingRoute(
        points: points, distanceMeters: distance, durationSeconds: duration);
  }
}
