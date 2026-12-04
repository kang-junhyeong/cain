// ===== [구조] local_service_repository.dart =====
// 역할: assets/data/services.json을 읽어 ServiceModel 목록으로 바꾸는 로컬 구현. 선택 조건: main.dart에서 조건 없이 항상 사용(final ServiceRepository serviceRepository = LocalServiceRepository()).
// 계층: Repository
// 누가 나를 쓰나: main.dart(Provider<ServiceRepository>.value 등록), HomeViewModel, GuideViewModel, ServiceListScreen, ServiceDetailScreen, PreVisitScreen, CompletionScreen, DemoChatRepository
// 내가 쓰는 것: rootBundle(assets), jsonDecode, ServiceModel.fromJson, ServiceRepository
// 관련 흐름: [흐름:앱시작 1] [흐름:서비스안내 1] [흐름:서비스안내 2] [흐름:서비스안내 3] [흐름:서비스안내 5] [흐름:서비스검색 2]
// 수업 개념: [수업:7장 Provider MVVM] [수업:6장 비동기HTTP] [수업:2장 Dart]

import 'dart:convert';
import 'package:flutter/services.dart';
import '../models/service.dart';
import 'service_repository.dart';

/// [구조] [수업:7장 Provider MVVM] ServiceRepository의 local_ 구현. 한 번 읽은 목록은 _cache에 보관한다.
class LocalServiceRepository implements ServiceRepository {
  // 캐시: null이면 아직 안 읽음 (nullable List) [수업:2장 Dart]
  List<ServiceModel>? _cache;

  /// [흐름:서비스안내 1] [흐름:서비스안내 2] [비동기] 전체 목록. 캐시가 있으면 바로 돌려준다.
  @override
  Future<List<ServiceModel>> getAll() async {
    if (_cache != null) return _cache!;
    // [비동기] assets/data/services.json 파일을 문자열로 읽는다 (await)
    final raw = await rootBundle.loadString('assets/data/services.json');
    // [통신] [수업:6장 비동기HTTP] JSON 파싱: 문자열 → List<dynamic>
    final list = jsonDecode(raw) as List<dynamic>;
    // [통신] 각 Map → 모델.fromJson (factory 생성자) → 캐시에 저장
    _cache = list
        .map((e) => ServiceModel.fromJson(e as Map<String, dynamic>))
        .toList();
    return _cache!;
  }

  /// [흐름:서비스안내 2] categoryId가 같은 서비스만 (ServiceListScreen)
  @override
  Future<List<ServiceModel>> getByCategory(String categoryId) async {
    final all = await getAll();
    return all.where((s) => s.categoryId == categoryId).toList();
  }

  /// [흐름:서비스안내 3] [흐름:서비스안내 5] id로 1개. firstWhere가 못 찾으면 예외 → catch에서 null [비동기]
  @override
  Future<ServiceModel?> getById(String id) async {
    final all = await getAll();
    try {
      return all.firstWhere((s) => s.id == id);
    } catch (_) {
      return null;
    }
  }

  /// [흐름:서비스검색 2] 제목·요약에 검색어가 들어간 서비스. 빈 검색어면 빈 목록.
  /// 이전 단계: HomeViewModel.search() → 다음 단계: HomeViewModel이 _searchResults 저장 후 notifyListeners [흐름:서비스검색 3]
  @override
  Future<List<ServiceModel>> search(String query, String locale) async {
    if (query.trim().isEmpty) return [];
    final all = await getAll();
    final q = query.toLowerCase();
    return all.where((s) {
      return s.title.resolve(locale).toLowerCase().contains(q) ||
          s.summary.resolve(locale).toLowerCase().contains(q);
    }).toList();
  }
}
