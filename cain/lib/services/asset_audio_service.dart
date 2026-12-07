// ===== [구조] asset_audio_service.dart =====
// 역할: [시연 고정] 앱에 들어 있는 음성 파일(assets/demo/audio/*.wav)을 재생하고, 재생이 끝나면 Future가 완료된다.
//       네트워크 없이 재생된다. 파일이 없으면 예외(ScriptVoiceRepository가 실제 TTS로 넘긴다)
// 계층: Service (파일 재생만)
// 누가 나를 쓰나: ScriptVoiceRepository
// 내가 쓰는 것: audioplayers(AudioPlayer, AssetSource) [강의 밖], rootBundle(파일 존재 확인)
// 관련 흐름: [흐름:시연대본 3] [흐름:통역통화 4] [흐름:통역통화 7]
// 수업 개념: [수업:8장 실시간통신] (onPlayerComplete Stream listen) [강의 밖]
import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

/// [구조] [강의 밖] VoiceService와 같은 완료 감지 방식(Completer + onPlayerComplete)으로 파일을 재생한다
class AssetAudioService {
  final _player = AudioPlayer();
  Completer<void>? _done;
  int _generation = 0; // stop() 뒤에 늦게 시작되는 재생을 막는다 (VoiceService와 같은 이유)

  /// 파일이 앱에 들어 있는지 (assets/ 아래 경로, 예: demo/audio/intro_en.wav)
  Future<bool> exists(String path) async {
    try {
      await rootBundle.load('assets/$path');
      return true;
    } catch (_) {
      return false;
    }
  }

  /// [비동기] 재생 → 끝나거나 stop()되면 완료
  Future<void> play(String path) async {
    final generation = _generation;
    final done = Completer<void>();
    _done = done;
    final sub = _player.onPlayerComplete.listen((_) {
      if (!done.isCompleted) done.complete();
    });
    try {
      if (generation != _generation) return;
      // AssetSource는 'assets/'를 앞에 붙여 찾는다
      await _player.play(AssetSource(path)).timeout(const Duration(seconds: 10));
      await done.future.timeout(const Duration(minutes: 2));
    } finally {
      await sub.cancel();
      if (identical(_done, done)) {
        _done = null;
        await _player.stop();
      }
    }
  }

  Future<void> stop() async {
    _generation++;
    final done = _done;
    if (done != null && !done.isCompleted) done.complete();
    await _player.stop();
  }
}
