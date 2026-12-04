// ===== [구조] building.dart =====
// 역할: 건물 1개(이름·좌표·사진) 모델. assets/data/buildings.json에서 읽는다
// 계층: Model
// 누가 나를 쓰나: BuildingRepository, GuideViewModel, StepRouteMap, BuildingLocationScreen, CampusScreen
// 내가 쓰는 것: localized_text.dart(LocalizedText)
// 관련 흐름: [흐름:서비스안내 5] (GuideViewModel._loadBuilding → StepRouteMap)
// 수업 개념: [수업:2장 Dart]
import 'localized_text.dart';

/// [수업:2장 Dart] final 필드 + const 생성자. 좌표·사진은 없는 건물이 있어 nullable(double?, String?)
class Building {
  final String id;
  final LocalizedText name;
  final double? latitude;
  final double? longitude;
  final String? imagePath;

  const Building({
    required this.id,
    required this.name,
    this.latitude,
    this.longitude,
    this.imagePath,
  });

  // [통신] [수업:2장 Dart] JSON Map → Building (BuildingRepository가 buildings.json 목록을 변환)
  // null 처리: 좌표는 num?로 받아 ?.toDouble() (JSON 숫자가 int이거나 키가 없어도 됨)
  factory Building.fromJson(Map<String, dynamic> json) {
    return Building(
      id: json['id'] as String,
      name: LocalizedText.fromJson(json['name'] as Map<String, dynamic>),
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      imagePath: json['imagePath'] as String?,
    );
  }

  // [수업:2장 Dart] getter: 위도·경도가 둘 다 있을 때만 true (지도 표시 여부 판단)
  bool get hasCoordinates => latitude != null && longitude != null;
}
