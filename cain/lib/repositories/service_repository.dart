// ===== [구조] service_repository.dart =====
// 역할: 행정 서비스 목록(services.json) 조회 계약(abstract). 구현은 LocalServiceRepository 하나.
// 계층: Repository
// 누가 나를 쓰나: HomeViewModel, GuideViewModel, ServiceListScreen, ServiceDetailScreen, PreVisitScreen, CompletionScreen, DemoChatRepository, main.dart
// 내가 쓰는 것: ServiceModel(models/service.dart)
// 관련 흐름: [흐름:서비스안내 1] [흐름:서비스안내 2] [흐름:서비스안내 3] [흐름:서비스안내 5] [흐름:서비스검색 2] [흐름:AI도우미 5]
// 수업 개념: [수업:7장 Provider MVVM] [수업:6장 비동기HTTP]

import '../models/service.dart';

/// [구조] [수업:7장 Provider MVVM] abstract Repository 계약.
/// main.dart는 조건 없이 항상 LocalServiceRepository를 넣는다 (Provider<ServiceRepository>.value).
abstract class ServiceRepository {
  /// [흐름:서비스안내 1] [흐름:서비스안내 2] 전체 목록 (HomeViewModel.loadFeatured, ServiceListScreen)
  Future<List<ServiceModel>> getAll();
  /// [흐름:서비스안내 3] [흐름:서비스안내 5] id로 1개, 없으면 null (ServiceDetailScreen·PreVisitScreen·GuideViewModel)
  Future<ServiceModel?> getById(String id);
  /// [흐름:서비스안내 2] 카테고리별 목록 (ServiceListScreen)
  Future<List<ServiceModel>> getByCategory(String categoryId);
  /// [흐름:서비스검색 2] 제목·요약 검색 (HomeViewModel.search)
  Future<List<ServiceModel>> search(String query, String locale);
}
