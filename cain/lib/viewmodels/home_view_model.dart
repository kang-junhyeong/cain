// ===== [구조] home_view_model.dart =====
// 역할: 홈 화면의 주요 서비스(4개) 로드와 서비스 검색 결과 상태를 관리한다.
// 계층: ViewModel
// 누가 나를 쓰나: home_screen.dart HomeScreen(ChangeNotifierProvider create), _HomeTab/_SearchTab(watch/read)
// 내가 쓰는 것: ServiceRepository(LocalServiceRepository), ServiceModel
// 관련 흐름: [흐름:서비스안내 1], [흐름:서비스검색 2] [흐름:서비스검색 3]
// 수업 개념: [수업:6장 비동기HTTP] [수업:7장 Provider MVVM]
import 'package:flutter/foundation.dart';
import '../models/service.dart';
import '../repositories/service_repository.dart';

/// [구조] [상태관리] HomeViewModel: HomeScreen 수명 ViewModel (ChangeNotifierProvider(create: ..loadFeatured()))
/// [수업:7장 Provider MVVM] private 상태 + getter + notifyListeners
class HomeViewModel extends ChangeNotifier {
  // [수업:7장 Provider MVVM] abstract ServiceRepository를 생성자로 받는다 (context.read<ServiceRepository>())
  final ServiceRepository _repository;

  HomeViewModel({required ServiceRepository repository}) : _repository = repository;

  // [상태관리] private 상태 변수 묶음: 주요 서비스, 검색 결과, 검색어, 로딩, 오류, dispose 여부
  List<ServiceModel> _featured = [];
  List<ServiceModel> _searchResults = [];
  String _searchQuery = '';
  bool _isLoading = false;
  String? _error;
  // [비동기] dispose 뒤 notifyListeners를 막는 플래그
  bool _disposed = false;

  // [수업:2장 Dart] getter로만 공개, isSearching은 => 계산 getter
  List<ServiceModel> get featured => _featured;
  List<ServiceModel> get searchResults => _searchResults;
  String get searchQuery => _searchQuery;
  bool get isLoading => _isLoading;
  String? get error => _error;
  bool get isSearching => _searchQuery.isNotEmpty;

  /// [흐름:서비스안내 1] [비동기] 주요 서비스 로드: getAll() 결과에서 앞 4개만 _featured에 둔다.
  /// 이전 단계: HomeScreen의 ChangeNotifierProvider create → 다음 단계: _HomeTab이 watch로 ServiceCard 목록 표시
  Future<void> loadFeatured() async {
    // [비동기] 중복 요청 차단
    if (_isLoading || _disposed) return;
    _isLoading = true;
    _error = null;
    // [상태관리] 로딩 시작 알림
    notifyListeners();
    try {
      // [비동기] Repository에서 전체 서비스 목록을 기다려 받는다.
      final all = await _repository.getAll();
      // 홈에서는 첫 4개를 '주요 서비스'로 표시
      _featured = all.take(4).toList();
    } catch (e) {
      // [비동기] 실패: 오류 문구 저장
      _error = e.toString();
    } finally {
      // [비동기] finally: 로딩 해제
      _isLoading = false;
      // [상태관리] _disposed가 아니면 notifyListeners
      if (!_disposed) notifyListeners();
    }
  }

  /// [흐름:서비스검색 2] [비동기] 검색어로 ServiceRepository.search(LocalServiceRepository) → _searchResults
  /// 이전 단계: _HomeTab/_SearchTab TextField onChanged → read<HomeViewModel>().search [흐름:서비스검색 1]
  /// 다음 단계: notifyListeners → watch 재빌드로 결과 목록 표시 [흐름:서비스검색 3]
  Future<void> search(String query, String locale) async {
    _searchQuery = query;
    // 빈 검색어: 결과 비우고 바로 알림
    if (query.trim().isEmpty) {
      _searchResults = [];
      // [상태관리] 검색 결과 비움 알림
      notifyListeners();
      return;
    }
    try {
      // [비동기] 검색 결과를 기다려 받는다. 실패하면 빈 목록
      _searchResults = await _repository.search(query, locale);
    } catch (_) {
      _searchResults = [];
    }
    // [상태관리] [흐름:서비스검색 3] _disposed가 아니면 notifyListeners → 결과 목록 재빌드
    if (!_disposed) notifyListeners();
  }

  /// [흐름:서비스검색 2] 검색어 지우기(X 버튼) → 검색 상태 초기화
  void clearSearch() {
    _searchQuery = '';
    _searchResults = [];
    // [상태관리] 초기화 알림 → 주요 서비스 화면으로 돌아감
    notifyListeners();
  }

  @override
  void dispose() {
    // [수업:4장 상태관리] dispose: 이후 notifyListeners 차단
    _disposed = true;
    super.dispose();
  }
}
