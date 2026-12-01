// [강의 밖] AI 음성 재생 서비스.
// 이유: 수업은 STT(speech_to_text)만 다룬다. 요구사항이 AI 음성(ARS 수준)이라
// 5장 askAi와 같은 http.post 모양으로 음성(mp3 bytes)을 받아 audioplayers로 재생한다.
import 'dart:async';
import 'dart:convert';
import 'package:audioplayers/audioplayers.dart';
import 'package:http/http.dart' as http;
import 'ai_text_service.dart';

// TODO(키 확인): 모델·목소리 이름은 키 받은 뒤 확인
const _ttsModel = 'gpt-4o-mini-tts';
const _ttsVoice = 'alloy';

class VoiceService {
  final _player = AudioPlayer();
  Completer<void>? _done;

  /// 음성을 받아 재생하고, 재생이 끝나거나 stop()되면 완료된다.
  Future<void> speak(String text) async {
    // 5장 askAi 모양: http.post + String.fromEnvironment 키, 응답은 JSON이 아니라 bytes
    final response = await http
        .post(
          Uri.parse('https://api.openai.com/v1/audio/speech'),
          headers: {
            'Authorization': 'Bearer $apiKey',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'model': _ttsModel,
            'voice': _ttsVoice,
            'input': text,
          }),
        )
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) throw AiApiException(response.statusCode); // 6장

    // [강의 밖] 재생 완료 감지: onPlayerComplete는 stop()에서는 오지 않으므로
    // Completer 하나를 '완료 이벤트' 또는 'stop()' 중 먼저 오는 쪽이 완료시킨다.
    // 짧은 음성이 기다리기 전에 끝나는 경우를 막기 위해 play보다 먼저 구독한다.
    final done = Completer<void>();
    _done = done;
    final sub = _player.onPlayerComplete.listen((_) {
      if (!done.isCompleted) done.complete();
    });
    try {
      await _player.play(BytesSource(response.bodyBytes, mimeType: 'audio/mpeg'));
      await done.future;
    } finally {
      await sub.cancel();
      if (identical(_done, done)) _done = null;
    }
  }

  Future<void> stop() async {
    await _player.stop();
    final done = _done;
    if (done != null && !done.isCompleted) done.complete();
  }

  Future<void> dispose() async {
    await stop();
    await _player.dispose();
  }
}
