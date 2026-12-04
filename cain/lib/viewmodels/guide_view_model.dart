// ===== [구조] guide_view_model.dart =====
// 역할: 단계 안내 화면(GuideStepScreen)의 서비스·건물 로드와 현재 단계 index(next/prev/restart)를 관리한다.
// 계층: ViewModel
// 누가 나를 쓰나: guide_step_screen.dart GuideStepScreen(ChangeNotifierProvider create: GuideViewModel(...)..load())
// 내가 쓰는 것: ServiceRepository, BuildingRepository, ServiceModel, Building
// 관련 흐름: [흐름:서비스안내 5] [흐름:서비스안내 6], [흐름:AI도우미 7]
// 수업 개념: [수업:2장 Dart] [수업:6장 비동기HTTP] [수업:7장 Provider MVVM]
import 'package:flutter/foundation.dart';
import '../models/building.dart';
import '../models/service.dart';
import '../repositories/building_repository.dart';
import '../repositories/service_repository.dart';

/// [구조] [상태관리] GuideViewModel: GuideStepScreen 수명 ViewModel
/// [수업:7장 Provider MVVM] private 상태 + getter + notifyListeners
class GuideViewModel extends ChangeNotifier {
  // [수업:7장 Provider MVVM] Repository는 생성자로 받는다 (화면이 context.read로 꺼내 넘김)
  final ServiceRepository _repository;
  final BuildingRepository? _buildingRepository;
  final String serviceId;

  // [수업:2장 Dart] 명명된 매개변수(required, 기본값 stepIndex = 0) + 초기화 목록(:)
  GuideViewModel({
    required ServiceRepository repository,
    BuildingRepository? buildingRepository,
    required this.serviceId,
    int stepIndex = 0,
  })  : _repository = repository,
        _buildingRepository = buildingRepository,
        _currentIndex = stepIndex;

  // [상태관리] private 상태 변수 묶음: 서비스, 건물, 로딩, 오류, 현재 단계 index, dispose 여부
  ServiceModel? _service;
  Building? _building;
  bool _isLoading = false;
  bool _hasError = false;
  int _currentIndex;
  // [비동기] dispose 뒤 notifyListeners를 막는 플래그
  bool _disposed = false;

  ServiceModel? get service => _service;

  /// 서비스가 안내하는 건물 (좌표가 있으면 단계 화면 지도에 사용)
  Building? get building => _building;
  bool get isLoading => _isLoading;
  bool get hasError => _hasError;
  int get currentIndex => _currentIndex;

  /// [흐름:서비스안내 5] [비동기] serviceId로 서비스(GuideStep 포함)를 읽고, 이어서 건물 정보를 읽는다.
  /// 이전 단계: PreVisitScreen → Navigator.push(GuideStepScreen(serviceId, stepIndex: 0)) [흐름:서비스안내 4]
  /// 다음 단계: notifyListeners → GuideStepScreen이 watch로 단계 카드·StepRouteMap·FloorPlanGuide 표시
  Future<void> load() async {
    // [비동기] 중복 요청 차단
    if (_isLoading || _disposed) return;
    _isLoading = true;
    _hasError = false;
    // [상태관리] 로딩 시작 알림
    notifyListeners();
    try {
      // [비동기] 서비스와 건물 정보를 차례로 기다린다.
      _service = await _repository.getById(serviceId);
      await _loadBuilding(_service?.buildingId);
    } catch (_) {
      // [비동기] 실패: 오류 상태
      _hasError = true;
    } finally {
      // [비동기] finally: 로딩 해제
      _isLoading = false;
      // [상태관리] _disposed가 아니면 notifyListeners
      if (!_disposed) notifyListeners();
    }
  }

  // 건물 정보는 지도 표시용 부가 정보라서, 불러오지 못해도 단계 안내는 계속 보여준다.
  Future<void> _loadBuilding(String? buildingId) async {
    final repository = _buildingRepository;
    if (repository == null || buildingId == null) return;
    try {
      // [비동기] 건물 좌표 읽기 (실패해도 debugPrint만)
      _building = await repository.getById(buildingId);
    } catch (e) {
      debugPrint('[GuideViewModel] 건물 정보 로드 실패: $e');
    }
  }

  /// [흐름:서비스안내 5] 다음 단계로 이동 (화면 이동 없이 index만 바꿔 재빌드)
  void next() {
    _currentIndex++;
    // [상태관리] index 변경 알림 → 단계 화면 재빌드
    notifyListeners();
  }

  /// [흐름:서비스안내 5] 이전 단계로 이동
  void prev() {
    _currentIndex--;
    // [상태관리] index 변경 알림
    notifyListeners();
  }

  /// [흐름:서비스안내 6] CompletionScreen이 pop 'again'을 돌려주면 GuideStepScreen이 호출 → 0단계부터 다시
  void restart() {
    _currentIndex = 0;
    // [상태관리] 0단계로 되돌린 것을 알림
    notifyListeners();
  }

  /// [흐름:AI도우미 7] AssistantScreen이 pop<String>(serviceId)로 돌려준 추천 서비스의 제목을 찾는다.
  /// 이전 단계: _MessageBubble 추천 서비스 탭 → Navigator.pop → _GuideStepViewState._openAssistant
  /// 다음 단계: GuideStepScreen이 SnackBar로 제목 표시
  /// 추천 서비스 안내에 쓸 제목을 찾는다. 찾지 못하면 null.
  Future<String?> serviceTitle(String id, String locale) async {
    try {
      // [비동기] 서비스 하나를 기다려 읽고 현재 언어 제목을 돌려준다.
      final found = await _repository.getById(id);
      return found?.title.resolve(locale);
    } catch (_) {
      return null;
    }
  }

  // [수업:4장 상태관리] dispose: 이후 notifyListeners 차단
  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
