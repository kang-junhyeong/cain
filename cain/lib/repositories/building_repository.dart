// ===== [구조] building_repository.dart =====
// 역할: assets/data/buildings.json(건물 위치) 읽기. 교체 구현이 없어 abstract 없이 구체 클래스 하나. main.dart에서 조건 없이 항상 BuildingRepository()를 등록한다.
// 계층: Repository
// 누가 나를 쓰나: main.dart(Provider<BuildingRepository>.value 등록), GuideViewModel, BuildingLocationScreen, CampusScreen(현재 앱 안에서 이 화면을 여는 코드 없음)
// 내가 쓰는 것: rootBundle(assets), jsonDecode, Building.fromJson
// 관련 흐름: [흐름:서비스안내 5]
// 수업 개념: [수업:6장 비동기HTTP] [수업:7장 Provider MVVM]

import 'dart:convert';
import 'package:flutter/services.dart';
import '../models/building.dart';

/// [구조] [수업:7장 Provider MVVM] abstract 없이 바로 쓰는 Repository. MultiProvider로 공유하고 화면·ViewModel은 context.read로 받는다.
class BuildingRepository {
  List<Building>? _cache;

  /// [비동기] 전체 건물 목록. _cache로 한 번만 읽는다.
  Future<List<Building>> getAll() async {
    if (_cache != null) return _cache!;
    // [비동기] assets/data/buildings.json 파일을 문자열로 읽는다 (await)
    final raw = await rootBundle.loadString('assets/data/buildings.json');
    // [통신] [수업:6장 비동기HTTP] JSON 파싱: 문자열 → List<dynamic>
    final list = jsonDecode(raw) as List<dynamic>;
    // [통신] 각 Map → 모델.fromJson (factory 생성자) → 캐시에 저장
    _cache = list
        .map((e) => Building.fromJson(e as Map<String, dynamic>))
        .toList();
    return _cache!;
  }

  /// [흐름:서비스안내 5] id로 건물 1개, 없으면 null (GuideViewModel, BuildingLocationScreen)
  Future<Building?> getById(String id) async {
    final all = await getAll();
    try {
      return all.firstWhere((b) => b.id == id);
    } catch (_) {
      return null;
    }
  }
}
