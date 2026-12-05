// ===== [구조] service_repository.dart =====
// 역할: 행정 서비스 목록(services.json) 조회 계약(abstract). 구현은 LocalServiceRepository 하나.
// 계층: Repository
// 누가 나를 쓰나: HomeViewModel, main.dart
// 내가 쓰는 것: ServiceModel(models/service.dart)
// 관련 흐름: [흐름:서비스검색 2]
// 수업 개념: [수업:7장 Provider MVVM] [수업:6장 비동기HTTP]

import '../models/service.dart';

/// [구조] [수업:7장 Provider MVVM] abstract Repository 계약.
/// main.dart는 조건 없이 항상 LocalServiceRepository를 넣는다 (Provider<ServiceRepository>.value).
abstract class ServiceRepository {
  /// 전체 목록 (HomeViewModel.loadFeatured)
  Future<List<ServiceModel>> getAll();
  /// [흐름:서비스검색 2] 제목·요약 검색 (HomeViewModel.search)
  Future<List<ServiceModel>> search(String query, String locale);
}
