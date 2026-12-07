// ===== [구조] script_voice_repository.dart =====
// 역할: [시연 고정] 대본 모드 음성. 읽을 문장이 대본 문장(번역문·연결 안내·사유 질문)이면 미리 만든 음성 파일을 재생하고,
//       파일이 없거나 재생이 실패하면 실제 구현(fallback: true면 ApiVoiceRepository, auto면 DemoVoiceRepository),
//       그것도 실패하면 소리 없이 글자 수만큼만 기다린다 → 어떤 경우에도 speak()가 끝나서 차례가 넘어간다(통화가 멈추지 않음)
// 계층: Repository
// 누가 나를 쓰나: main.dart(Provider<VoiceRepository>.value) → CallViewModel(안내·번역문 재생), ApplicationViewModel(사유 질문)
// 내가 쓰는 것: ScriptRepository(load, scriptUnits), AssetAudioService(exists·play·stop), VoiceRepository(fallback)
// 관련 흐름: [흐름:시연대본 3] [흐름:통역통화 4] [흐름:통역통화 7] [흐름:신청서작성 3]
// 수업 개념: [수업:7장 Provider MVVM] [수업:6장 비동기HTTP] (try/catch 대체 경로)
import 'dart:async';
import '../services/asset_audio_service.dart';
import 'script_repository.dart';
import 'voice_repository.dart';

/// [구조] VoiceRepository의 대본 구현 [시연 고정]
// [시험:Q40][시험:Q47] 대본 모드 음성: 대본 문장이면 AssetAudioService.play(미리 만든 assets/demo/audio 파일), 아니면 _fallback(ApiVoiceRepository)
class ScriptVoiceRepository implements VoiceRepository {
  final ScriptRepository _script;
  final AssetAudioService _files;
  final VoiceRepository _fallback;

  ScriptVoiceRepository(
      {required ScriptRepository script, required AssetAudioService files, required VoiceRepository fallback})
      : _script = script,
        _files = files,
        _fallback = fallback;

  // 마지막으로 어떤 경로로 재생했는지 (테스트·로그용): 'file' | 'fallback' | 'silent'
  String lastRoute = '';
  Timer? _silentTimer;
  Completer<void>? _silent;

  /// 문장 → 음성 파일 경로 (대본 문장이 아니면 null). 앞뒤 공백만 정리해 정확히 같은 문장일 때만 (겹침 점수가 아니라 완전 일치)
  Future<String?> audioFor(String text) async {
    final script = await _script.load();
    final key = text.trim();
    for (final p in script.prompts) {
      if (p.text.trim() == key) return p.audio;
    }
    for (final unit in scriptUnits(script)) {
      if (unit.translated.trim() == key) return unit.audio;
    }
    return null;
  }

  /// [흐름:시연대본 3] 파일 → 실제 음성 → 소리 없이 기다림 (순서대로 시도)
  @override
  Future<void> speak(String text, {required String lang}) async {
    final path = await audioFor(text);
    if (path != null && await _files.exists(path)) {
      try {
        lastRoute = 'file';
        // [시험:Q40] 미리 만든 음성 파일 재생 (재생이 끝날 때까지 await)
        await _files.play(path);
        return;
      } catch (_) {
        // 재생 실패 → 실제 음성으로
      }
    }
    try {
      lastRoute = 'fallback';
      await _fallback.speak(text, lang: lang);
    } catch (_) {
      lastRoute = 'silent';
      await _waitSilently(text);
    }
  }

  /// 소리 없이 글자 수 × 70ms (1.5~5초) 기다린다. stop()하면 바로 끝
  Future<void> _waitSilently(String text) {
    final ms = (text.length * 70).clamp(1500, 5000);
    final done = Completer<void>();
    _silent = done;
    _silentTimer = Timer(Duration(milliseconds: ms), () {
      if (!done.isCompleted) done.complete();
    });
    return done.future;
  }

  /// 재생 중단: 소리 없는 대기·파일 재생·실제 음성을 모두 멈춘다
  @override
  Future<void> stop() async {
    _silentTimer?.cancel();
    final silent = _silent;
    if (silent != null && !silent.isCompleted) silent.complete();
    await _files.stop();
    await _fallback.stop();
  }
}
