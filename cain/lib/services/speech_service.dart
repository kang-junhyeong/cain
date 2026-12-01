import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// 음성 → 글자 (9장 24~28쪽)
/// 9장 15쪽: Service는 장치 호출만 한다. 타이머와 상태는 ViewModel이 가진다.
class SpeechService {
  // 9장 26쪽: SpeechToText 객체와 준비 여부
  final speech = SpeechToText();
  bool speechReady = false;

  // 9장 26쪽: prepareSpeech — 한 번만 initialize (마이크 권한 요청 포함)
  Future<bool> prepare() async {
    if (speechReady) return true;
    speechReady = await speech.initialize();
    return speechReady;
  }

  // 9장 27쪽: listen + onResult 콜백
  Future<void> start({
    required void Function(String words, bool isFinal) onText,
    required void Function(String status) onStatus,
    required String localeId,
  }) async {
    if (!await prepare()) return;
    // [강의 밖] statusListener를 listen마다 바꿔 끼움.
    // 이유: initialize는 한 번만 하므로, 화면(ViewModel)이 바뀌어도 최신 콜백으로 'listening'/'done'/'notListening'을 받기 위해.
    speech.statusListener = onStatus;
    await speech.listen(
      // 9장 28쪽: 최신 문장(recognizedWords)으로 교체
      onResult: (SpeechRecognitionResult result) =>
          onText(result.recognizedWords, result.finalResult),
      listenOptions: SpeechListenOptions(
        localeId: localeId,
        partialResults: true,
        cancelOnError: true,
      ),
    );
  }

  Future<void> stop() async {
    await speech.stop();
  }
}
