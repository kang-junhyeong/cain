// ===== [구조] api_voice_repository.dart =====
// 역할: VoiceService로 AI 음성을 재생하는 실제 구현. 선택 조건: main.dart에서 CAIN_DEMO가 아니고 CAIN_SCRIPT=auto가 아닐 때(기본) ApiVoiceRepository(VoiceService())로 만든다(realVoice).
//       CAIN_SCRIPT=true(시연 B모드)면 ScriptVoiceRepository가 이 구현을 fallback으로 감싸, 대본 음성 파일이 없거나 재생이 실패할 때만 여기로 온다.
// 계층: Repository
// 누가 나를 쓰나: main.dart(realVoice → 그대로 또는 ScriptVoiceRepository(fallback)로 감싸 Provider<VoiceRepository>.value 등록) → CallViewModel, ApplicationViewModel
// 내가 쓰는 것: VoiceService(services/voice_service.dart), VoiceRepository
// 관련 흐름: [흐름:앱시작 1] [흐름:통역통화 4] [흐름:통역통화 7] [흐름:신청서작성 3]
// 수업 개념: [수업:7장 Provider MVVM] [수업:5장 생성형AI]

import '../services/voice_service.dart';
import 'voice_repository.dart';

/// VoiceService로 AI 음성을 재생하는 실제 구현 (기본 모드, CAIN_DEMO가 아닐 때) [강의 밖]
/// [구조] [AI] [수업:7장 Provider MVVM] VoiceRepository의 Api 구현. 실제 음성 요청·재생은 VoiceService가 한다.
// [시험:Q40][시험:Q47] VoiceRepository의 Api 구현: VoiceService.speak(Gemini TTS → WAV → audioplayers 재생)에 그대로 넘긴다
class ApiVoiceRepository implements VoiceRepository {
  final VoiceService _service;

  ApiVoiceRepository(this._service);

  // 수신자의 통화 언어를 TTS까지 전달한다.
  /// [흐름:통역통화 4] [흐름:통역통화 7] [흐름:신청서작성 3] [AI] [비동기] VoiceService.speak()의 Future를 그대로 돌려준다 (=> 한 줄 함수)
  @override
  Future<void> speak(String text, {required String lang}) =>
      _service.speak(text, lang: lang);

  /// 재생 중단을 VoiceService.stop()에 넘긴다
  @override
  Future<void> stop() => _service.stop();
}
