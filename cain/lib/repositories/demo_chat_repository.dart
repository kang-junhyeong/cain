// ===== [구조] demo_chat_repository.dart =====
// 역할: 서버·키 없이 시연용으로 정해진 답을 돌려주는 Demo 구현. 선택 조건: main.dart에서 CAIN_API_BASE가 비어 있을 때 DemoChatRepository(serviceRepository: serviceRepository)로 만든다.
// 계층: Repository
// 누가 나를 쓰나: main.dart(Provider<ChatRepository>.value 등록) → AssistantViewModel이 ChatRepository 타입으로 사용
// 내가 쓰는 것: DemoChatScripts, ServiceRepository(LocalServiceRepository), AppStrings(demoAnswer·demoNoMatch), ChatAnswer, ServiceModel
// 관련 흐름: [흐름:앱시작 1] [흐름:AI도우미 5]
// 수업 개념: [수업:7장 Provider MVVM] [수업:6장 비동기HTTP] [수업:5장 생성형AI]

import '../app_strings.dart';
import '../models/chat_answer.dart';
import '../models/service.dart';
import 'chat_repository.dart';
import 'demo_chat_scripts.dart';
import 'service_repository.dart';

/// 서버 없이 시연할 때 쓰는 구현.
/// 질문에 "error"나 "오류"가 들어가면 예외를 던져 오류 화면도 볼 수 있다.
/// [구조] [AI] [수업:7장 Provider MVVM] ChatRepository의 Demo 구현. AI 호출 없이 정해진 답을 만든다.
/// [수업:5장 생성형AI] 로딩·에러 화면을 서버 없이 확인하도록 지연과 예외를 흉내 낸다.
class DemoChatRepository implements ChatRepository {
  final ServiceRepository _serviceRepository;

  DemoChatRepository({required ServiceRepository serviceRepository})
      : _serviceRepository = serviceRepository;

  /// [흐름:AI도우미 5] [비동기] 0.8초 대기 → "error/오류"면 예외 → DemoChatScripts.match → _findService → AppStrings 문구로 답.
  /// 이전 단계: AssistantViewModel.send() → 다음 단계: AssistantViewModel.send()가 답/오류 표시
  @override
  Future<ChatAnswer> ask({
    required String question,
    required String locale,
    String? serviceId,
    String? stepId,
  }) async {
    // [비동기] 서버 응답을 기다리는 것처럼 0.8초 지연 → 화면의 전송 중 표시(LinearProgressIndicator) 확인용
    await Future.delayed(const Duration(milliseconds: 800));

    final lower = question.toLowerCase();
    if (lower.contains('error') || lower.contains('오류')) {
      // [비동기] 일부러 예외 → AssistantViewModel의 기타 오류 문구 분기를 시연
      throw Exception('demo error');
    }

    // 시연 영상용 고정 대화가 있으면 그 답을 쓴다.
    final scripted = DemoChatScripts.match(question);
    if (scripted != null) return scripted;

    final strings = AppStrings(locale);
    // 고정 대화가 없으면 질문에 나온 서비스 / 지금 보고 있는 서비스로 답을 만든다
    final service = await _findService(lower, locale, serviceId);
    if (service == null) {
      // 맞는 서비스가 없을 때: status 'insufficient_evidence' + 안내 문구
      return ChatAnswer(status: 'insufficient_evidence', answer: strings.demoNoMatch);
    }

    final title = service.title.resolve(locale);
    return ChatAnswer(
      status: 'answered',
      answer: strings.demoAnswer(
        title,
        service.location.resolve(locale),
        service.hours.resolve(locale),
      ),
      // 추천 서비스 참조 1개 (serviceId 포함) → AssistantScreen의 말풍선 버튼으로 표시
      references: [
        {
          'id': 'demo_${service.id}',
          'kind': 'official',
          'label': title,
          'serviceId': service.id,
        },
      ],
    );
  }

  /// 질문에 서비스 이름이 있으면 그 서비스를, 없으면 지금 보고 있는 서비스를 고른다.
  /// [흐름:AI도우미 5] [비동기] ServiceRepository.getAll()로 제목을 비교 → 없으면 getById(serviceId).
  Future<ServiceModel?> _findService(String question, String locale, String? serviceId) async {
    final compact = question.replaceAll(' ', '');
    for (final service in await _serviceRepository.getAll()) {
      final title = service.title.resolve(locale).toLowerCase().replaceAll(' ', '');
      if (compact.contains(title)) return service;
    }
    return serviceId == null ? null : _serviceRepository.getById(serviceId);
  }
}
