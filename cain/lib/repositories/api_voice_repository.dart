import '../services/voice_service.dart';
import 'voice_repository.dart';

/// VoiceService로 AI 음성을 재생하는 실제 구현 (OPENAI_API_KEY가 있을 때) [강의 밖]
class ApiVoiceRepository implements VoiceRepository {
  final VoiceService _service;

  ApiVoiceRepository(this._service);

  // lang은 계약을 맞추기 위해 받는다. AI 음성은 입력 문장의 언어로 읽으므로 전달하지 않는다.
  @override
  Future<void> speak(String text, {required String lang}) => _service.speak(text);

  @override
  Future<void> stop() => _service.stop();
}
