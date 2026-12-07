// ===== [구조] script_voice_repository.dart =====
// 역할: [시연 고정] 대본 번역문·고정 안내문이면 미리 만든 음성 파일을 재생하고, 아니면 실제 TTS(Gemini)로 읽는다
// 계층: Repository (VoiceRepository 구현, 실제 구현을 감싼다)
// 누가 나를 쓰나: main.dart (CAIN_SCRIPT=true|auto) → CallViewModel·ApplicationViewModel
// 내가 쓰는 것: VoiceService.playAsset (audioplayers AssetSource)
// 관련 흐름: [흐름:시나리오 3] [흐름:통역통화 7]
// 수업 개념: [수업:7장 Provider MVVM] 같은 계약의 구현 교체
import 'package:flutter/foundation.dart';
import '../services/voice_service.dart';
import 'script_repository.dart';
import 'voice_repository.dart';

class ScriptVoiceRepository implements VoiceRepository {
  final ScriptRepository _script;
  final VoiceService _service;
  final VoiceRepository _real;

  ScriptVoiceRepository(this._script, this._service, this._real);

  /// [흐름:시나리오 3] 대본 문장 → 파일 재생 (네트워크 없이도 같은 음성). 파일 재생이 실패하면 실제 TTS로
  @override
  Future<void> speak(String text, {required String lang}) async {
    final script = await _script.load();
    final key = text.trim();
    String? asset;
    for (final line in script.lines) {
      if (line.targetLang == lang && line.translated == key) asset = line.audio;
    }
    for (final voice in script.voices) {
      if (voice.lang == lang && voice.text == key) asset = voice.audio;
    }
    if (asset != null && asset.isNotEmpty) {
      try {
        await _service.playAsset(asset);
        return;
      } catch (e) {
        debugPrint('[Script] 음성 파일 재생 실패 → TTS: $asset $e');
      }
    }
    await _real.speak(text, lang: lang);
  }

  @override
  Future<void> stop() => _service.stop();
}
