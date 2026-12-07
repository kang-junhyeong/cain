// ===== [구조] voice_service.dart =====
// 역할: 글자를 Gemini TTS(generateContent)로 보내 base64 PCM을 받아 WAV로 바꾸고 audioplayers로 재생한다. 재생이 끝나면 Future가 완료된다
// 계층: Service
// 누가 나를 쓰나: ApiVoiceRepository (main.dart가 CAIN_DEMO·CAIN_SCRIPT=auto가 아닐 때 VoiceService() 생성. CAIN_SCRIPT=true면 ScriptVoiceRepository의 fallback), tool/make_script_audio.dart
// 내가 쓰는 것: http, dart:convert(jsonEncode, base64Decode), audioplayers(AudioPlayer, BytesSource), dart:async(Completer),
//   ai_text_service.dart(apiKey, checkGeminiKey, geminiError → AiApiException), gemini_models.dart(geminiTtsModel), gemini_response.dart(requestGemini, geminiAudio)
// 관련 흐름: [흐름:통역통화 4] [흐름:통역통화 7] [흐름:신청서작성 3]
// 수업 개념: [수업:5장 생성형AI] [수업:6장 비동기HTTP] [수업:8장 실시간통신] [수업:11장 AI활용]
// [강의 밖] AI 음성 재생 서비스.
// 이유: 수업은 STT(speech_to_text)만 다룬다. 요구사항이 AI 음성(ARS 수준)이라
// 5장 askAi와 같은 http.post 모양으로 Gemini 음성(PCM)을 받아 WAV로 감싼 뒤 audioplayers로 재생한다.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:http/http.dart' as http;
import 'ai_text_service.dart';
import 'gemini_models.dart';
import 'gemini_response.dart';

// [AI] TTS 목소리 이름 (상수). 모델 이름은 gemini_models.dart의 geminiTtsModel
const _ttsVoice = 'Kore';

/// [구조] [AI] [강의 밖] AI 음성을 받아 재생. 화면·ViewModel은 VoiceRepository를 통해서만 쓴다
// [시험:Q40][시험:Q41] 번역 음성 재생 서비스 (http 패키지 사용처 2: 음성)
class VoiceService {
  // [강의 밖] 상태 변수: 재생기 1개, 지금 재생 중인 음성의 완료 신호(_done)
  final _player = AudioPlayer();
  Completer<void>? _done;
  // [강의 밖] 세대 번호: stop()이 부를 때마다 1 올린다.
  // 이유: 음성 데이터를 받는(http) 동안 stop()이 오면 아직 _done이 없어 멈출 대상이 없다.
  // speak()는 시작할 때 번호를 기억해 두고, 응답 뒤 번호가 바뀌었으면 재생하지 않고 끝낸다.
  int _generation = 0;

  /// 음성을 받아 재생하고, 재생이 끝나거나 stop()되면 완료된다.
  /// 음성을 받는 중에 stop()되면 재생하지 않고 바로 완료된다(세대 번호 비교).
  /// [AI] [비동기] [흐름:통역통화 4] [흐름:통역통화 7] [흐름:신청서작성 3]
  /// - 통역통화 4: CallViewModel._playIntro() → ApiVoiceRepository.speak() → speak()(안내 음성) → 다음: waitingOther → _checkMyTurn()
  /// - 통역통화 7: CallViewModel._drainQueue() → ApiVoiceRepository.speak()(번역문) → speak() → 다음: CallRepository.acknowledge()(재생 확인 + 차례 넘김)
  /// - 신청서작성 3: ApplicationViewModel._ask()(신청 사유 질문) → speak() → 다음: _startListening()
  //   (CAIN_STT=live 기본 경로에서는 재생 뒤 CallRepository.acknowledge() 대신 ackSegment()가 재생 확인 + 차례 넘김)
  // [시험:Q40][시험:Q41] speak(): requestGemini(http.post, geminiTtsModel) → geminiAudio → base64Decode → _pcmToWav → audioplayers 재생
  Future<void> speak(String text, {required String lang}) async {
    // 번역은 TranslationRepository에서 먼저 완료한다. 여기서는 번역문을 읽기만 한다.
    // [강의 밖] 시작할 때의 세대 번호를 기억한다 (응답 뒤 stop() 여부 확인용)
    final generation = _generation;
    checkGeminiKey(); // [강의 밖] 키가 비면 호출하지 않고 noKey 오류
    // 5장 askAi 모양: http.post + String.fromEnvironment 키, 응답은 JSON 안의 base64 음성
    // [통신] [비동기] [수업:6장 비동기HTTP] await http.post: TTS 응답을 기다린다
    final response = await requestGemini(() => http
        .post(
          Uri.parse(
              'https://generativelanguage.googleapis.com/v1beta/models/$geminiTtsModel:generateContent'),
          // [통신] x-goog-api-key 키 인증 + JSON body 헤더 (키는 ai_text_service.dart의 apiKey 재사용)
          headers: {
            'x-goog-api-key': apiKey,
            'Content-Type': 'application/json',
          },
          // [통신] [AI] body: 모델·목소리·읽을 글자(input)를 jsonEncode
          body: jsonEncode({
            'contents': [
              {
                'parts': [
                  // 읽을 문장만 보낸다. 앞에 "Read the following…" 같은 지시문을 붙이면
                  // TTS 모델이 지시문까지 소리 내어 읽는다. 언어는 문장(이미 번역된 lang 언어)을 보고 정해진다.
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
        // [강의 밖] [비동기] .timeout: 20초 안에 응답이 없으면 TimeoutException
        .timeout(const Duration(seconds: 20)));
    // [통신] [수업:6장 비동기HTTP] 상태 코드 확인: 200이 아니면 geminiError()로 AiApiException (ViewModel._aiError()가 문구로 바꿈)
    if (response.statusCode != 200) throw geminiError(response); // 6장
    // [강의 밖] 음성을 받는 동안 stop()이 불렸으면(세대 번호가 바뀜) 재생하지 않고 끝낸다.
    // 예: 통화 종료·화면 나가기 뒤에 늦게 온 음성이 재생되거나 다음 차례와 겹치는 것을 막는다.
    if (generation != _generation) return;

    // [강의 밖] Gemini 음성은 base64로 온다. 모델에 따라 WAV이거나 PCM(16bit, mono)이며, PCM은 WAV 머리말을 붙여야 재생된다.
    final inline = geminiAudio(response);
    final audio = base64Decode(inline['data']);
    final String mimeType = inline['mimeType'] ?? '';
    // [강의 밖] 이미 WAV(audio/wav)면 그대로, PCM(audio/L16 등)이면 WAV 머리말을 붙인다
    if (!mimeType.contains('wav') &&
        !mimeType.startsWith('audio/L16') &&
        !mimeType.startsWith('audio/pcm')) {
      throw const FormatException('Unsupported audio format');
    }
    // [시험:Q40] PCM이면 _pcmToWav로 44바이트 WAV 머리말을 붙인다 (이미 WAV면 그대로)
    final wav = mimeType.contains('wav')
        ? audio
        : _pcmToWav(audio, _sampleRate(mimeType));

    // [강의 밖] 재생 완료 감지: onPlayerComplete는 stop()에서는 오지 않으므로
    // Completer 하나를 '완료 이벤트' 또는 'stop()' 중 먼저 오는 쪽이 완료시킨다.
    // 짧은 음성이 기다리기 전에 끝나는 경우를 막기 위해 play보다 먼저 구독한다.
    final done = Completer<void>();
    _done = done;
    // [수업:8장 실시간통신] Stream listen: 재생 완료 이벤트를 받으면 Completer 완료
    final sub = _player.onPlayerComplete.listen((_) {
      if (!done.isCompleted) done.complete();
    });
    try {
      // [강의 밖] [비동기] WAV로 만든 bytes를 재생하고, done.future로 재생이 끝날 때까지 기다린다
      // [시험:Q40] audioplayers: AudioPlayer.play(BytesSource(wav)) → onPlayerComplete로 끝을 안다
      await _player
          .play(BytesSource(wav, mimeType: 'audio/wav'))
          .timeout(const Duration(seconds: 20));
      // [강의 밖] 완료 이벤트가 누락되어도 통화가 무한 대기하지 않는다.
      await done.future.timeout(const Duration(minutes: 2));
    } finally {
      // [비동기] finally: 구독 해제(StreamSubscription.cancel)와 완료 신호 정리
      await sub.cancel();
      if (identical(_done, done)) {
        _done = null;
        await _player.stop();
      }
    }
  }

  /// [비동기] 재생을 멈추고 기다리던 speak()도 바로 끝나게 한다 (CallViewModel·ApplicationViewModel이 VoiceRepository.stop()으로 부름)
  /// 음성을 받는 중인 speak()는 세대 번호가 바뀐 것을 보고 재생하지 않는다.
  Future<void> stop() async {
    // [강의 밖] 세대 번호를 먼저 올린다 (await 전에 바꿔야 응답이 그 사이에 와도 막힌다)
    _generation++;
    final done = _done;
    if (done != null && !done.isCompleted) done.complete();
    await _player.stop();
  }

  /// [비동기] 재생기 자원 정리 (참고: 현재 lib 안에서 이 dispose()를 부르는 코드는 없음. grep으로 확인)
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
// [시험:Q40] PCM → WAV 변환 함수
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
