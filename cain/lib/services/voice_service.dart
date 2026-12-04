// [강의 밖] AI 음성 재생 서비스.
// 이유: 수업은 STT(speech_to_text)만 다룬다. 요구사항이 AI 음성(ARS 수준)이라
// 5장 askAi와 같은 http.post 모양으로 Gemini 음성(PCM)을 받아 WAV로 감싼 뒤 audioplayers로 재생한다.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:http/http.dart' as http;
import 'ai_text_service.dart';

// TODO(키 확인): 모델·목소리 이름은 Google AI Studio에서 확인
const _ttsModel = 'gemini-2.5-flash-preview-tts';
const _ttsVoice = 'Kore';

class VoiceService {
  final _player = AudioPlayer();
  Completer<void>? _done;

  /// 음성을 받아 재생하고, 재생이 끝나거나 stop()되면 완료된다.
  Future<void> speak(String text) async {
    // 5장 askAi 모양: http.post + String.fromEnvironment 키
    final response = await http
        .post(
          Uri.parse('https://generativelanguage.googleapis.com/v1beta/models/$_ttsModel:generateContent'),
          headers: {
            'x-goog-api-key': apiKey,
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'contents': [
              {
                'parts': [
                  {'text': text},
                ],
              },
            ],
            'generationConfig': {
              'responseModalities': ['AUDIO'],
              'speechConfig': {
                'voiceConfig': {
                  'prebuiltVoiceConfig': {'voiceName': _ttsVoice},
                },
              },
            },
          }),
        )
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) throw geminiError(response); // 6장

    // [강의 밖] Gemini 음성은 base64로 된 PCM(16bit, mono)이라 WAV 머리말을 붙여야 재생된다.
    final data = jsonDecode(utf8.decode(response.bodyBytes));
    final inline = data['candidates'][0]['content']['parts'][0]['inlineData'];
    final pcm = base64Decode(inline['data']);
    final wav = _pcmToWav(pcm, _sampleRate(inline['mimeType'] ?? ''));

    // [강의 밖] 재생 완료 감지: onPlayerComplete는 stop()에서는 오지 않으므로
    // Completer 하나를 '완료 이벤트' 또는 'stop()' 중 먼저 오는 쪽이 완료시킨다.
    // 짧은 음성이 기다리기 전에 끝나는 경우를 막기 위해 play보다 먼저 구독한다.
    final done = Completer<void>();
    _done = done;
    final sub = _player.onPlayerComplete.listen((_) {
      if (!done.isCompleted) done.complete();
    });
    try {
      await _player.play(BytesSource(wav, mimeType: 'audio/wav'));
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

/// mimeType 예: 'audio/L16;codec=pcm;rate=24000'. 없으면 Gemini 기본값 24000Hz.
int _sampleRate(String mimeType) {
  final match = RegExp(r'rate=(\d+)').firstMatch(mimeType);
  return match == null ? 24000 : int.parse(match.group(1)!);
}

/// [강의 밖] 16bit mono PCM 앞에 44바이트 WAV 머리말을 붙인다.
Uint8List _pcmToWav(Uint8List pcm, int sampleRate) {
  const channels = 1;
  const bitsPerSample = 16;
  final byteRate = sampleRate * channels * bitsPerSample ~/ 8;
  final header = ByteData(44);
  void ascii(int offset, String s) {
    for (var i = 0; i < s.length; i++) {
      header.setUint8(offset + i, s.codeUnitAt(i));
    }
  }

  ascii(0, 'RIFF');
  header.setUint32(4, 36 + pcm.length, Endian.little);
  ascii(8, 'WAVE');
  ascii(12, 'fmt ');
  header.setUint32(16, 16, Endian.little); // fmt 길이
  header.setUint16(20, 1, Endian.little); // PCM
  header.setUint16(22, channels, Endian.little);
  header.setUint32(24, sampleRate, Endian.little);
  header.setUint32(28, byteRate, Endian.little);
  header.setUint16(32, channels * bitsPerSample ~/ 8, Endian.little);
  header.setUint16(34, bitsPerSample, Endian.little);
  ascii(36, 'data');
  header.setUint32(40, pcm.length, Endian.little);
  return Uint8List.fromList([...header.buffer.asUint8List(), ...pcm]);
}
