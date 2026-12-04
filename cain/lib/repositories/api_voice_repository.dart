// ===== [구조] api_voice_repository.dart =====
// 역할: VoiceService로 AI 음성을 재생하는 실제 구현. 선택 조건: main.dart에서 GEMINI_API_KEY가 비어 있지 않을 때 ApiVoiceRepository(VoiceService())로 만든다.
// 계층: Repository
// 누가 나를 쓰나: main.dart(Provider<VoiceRepository>.value 등록) → CallViewModel, ApplicationViewModel
// 내가 쓰는 것: VoiceService(services/voice_service.dart), VoiceRepository
// 관련 흐름: [흐름:앱시작 1] [흐름:통역통화 4] [흐름:통역통화 7] [흐름:신청서작성 3]
// 수업 개념: [수업:7장 Provider MVVM] [수업:5장 생성형AI]

import '../services/voice_service.dart';
import 'voice_repository.dart';

/// VoiceService로 AI 음성을 재생하는 실제 구현 (GEMINI_API_KEY가 있을 때) [강의 밖]
/// [구조] [AI] [수업:7장 Provider MVVM] VoiceRepository의 Api 구현. 실제 음성 요청·재생은 VoiceService가 한다.
class ApiVoiceRepository implements VoiceRepository {
  final VoiceService _service;

  ApiVoiceRepository(this._service);

  // lang은 계약을 맞추기 위해 받는다. AI 음성은 입력 문장의 언어로 읽으므로 전달하지 않는다.
  /// [흐름:통역통화 4] [흐름:통역통화 7] [흐름:신청서작성 3] [AI] [비동기] VoiceService.speak()의 Future를 그대로 돌려준다 (=> 한 줄 함수)
  @override
  Future<void> speak(String text, {required String lang}) => _service.speak(text);

  /// 재생 중단을 VoiceService.stop()에 넘긴다
  @override
  Future<void> stop() => _service.stop();
}
