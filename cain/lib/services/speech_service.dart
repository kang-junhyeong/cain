// ===== [구조] speech_service.dart =====
// 역할: speech_to_text 패키지로 마이크 음성을 글자로 바꾸는 장치 호출 서비스 (prepare/start/stop)
// 계층: Service
// 누가 나를 쓰나: CallViewModel(통화 중 내 차례 듣기, CAIN_STT=device 경로), ApplicationViewModel(신청 사유 듣기) — 각 ViewModel이 SpeechService()를 직접 만든다
//   DeviceSttRepository(main.dart가 DeviceSttRepository(SpeechService())를 FallbackSttRepository의 fallback으로 넘김: Live 첫 연결 실패 때 폰 음성 인식)
// 내가 쓰는 것: speech_to_text(SpeechToText, SpeechRecognitionResult, SpeechListenOptions)
// 관련 흐름: [흐름:통역통화 5] [흐름:통역통화 6] [흐름:신청서작성 3]
// 수업 개념: [수업:8장 실시간통신] [수업:6장 비동기HTTP] [수업:2장 Dart] [수업:9장 장치연결]
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// 음성 → 글자 (9장 24~28쪽)
/// 9장 15쪽: Service는 장치 호출만 한다. 타이머와 상태는 ViewModel이 가진다.
/// [구조] 장치 호출만. 침묵 타이머·차례·상태는 ViewModel이 가진다
// [시험:Q39] Live 연결 실패 시 FallbackSttRepository → DeviceSttRepository가 쓰는 폰 음성 인식(speech_to_text)
class SpeechService {
  // 9장 26쪽: SpeechToText 객체와 준비 여부
  // [수업:9장 장치연결] 상태 변수: 인식기 객체 1개와 initialize 성공 여부
  final SpeechToText speech;
  /// recognizer: 테스트에서 가짜 인식기를 넣을 때만 쓴다 (없으면 SpeechToText())
  SpeechService({SpeechToText? recognizer})
      : speech = recognizer ?? SpeechToText();
  /// initialize 성공 여부 (true면 prepare()가 다시 초기화하지 않는다)
  bool speechReady = false;
  bool _starting = false;
  int _generation = 0;
  Future<bool>? _preparing;

  // 9장 26쪽: prepareSpeech — 한 번만 initialize (마이크 권한 요청 포함)
  // [비동기] [흐름:통역통화 5] [흐름:신청서작성 3] 이전 단계: CallViewModel._startListening() / ApplicationViewModel._startListening() → 다음 단계: start(). false면 ViewModel이 마이크 오류 처리
  Future<bool> prepare() async {
    if (speechReady) return true;
    // [비동기] await initialize(): 권한 요청·초기화가 끝날 때까지 기다린다
    // [강의 밖] 권한 창이 열린 동안 중복 초기화를 합친다.
    try {
      _preparing ??= speech.initialize();
      speechReady = await _preparing!;
      return speechReady;
    } catch (_) {
      return false;
    } finally {
      _preparing = null;
    }
  }

  // 9장 27쪽: listen + onResult 콜백
  // [수업:9장 장치연결] [흐름:통역통화 5] [흐름:신청서작성 3] 듣기 시작
  // 이전 단계: prepare() → 다음 단계: 인식될 때마다 onText → CallViewModel._onText() / ApplicationViewModel._onText(), 상태 변화는 onStatus → _onStatus()
  // 매개변수: onText·onStatus 콜백([수업:2장 Dart] 함수 타입 매개변수), localeId(인식 언어)
  Future<void> start({
    required void Function(String words, bool isFinal) onText,
    required void Function(String status) onStatus,
    required String localeId,
    void Function()? onError,
  }) async {
    // [강의 밖] 시작 요청 중복과 stop 이후 늦게 실행되는 요청을 막는다.
    if (_starting || speech.isListening) return;
    _starting = true;
    final generation = ++_generation;
    try {
      final ready = await prepare();
      if (generation != _generation) return;
      if (!ready) {
        onError?.call();
        return;
      }
      // [강의 밖] statusListener를 listen마다 바꿔 끼움.
      // 이유: initialize는 한 번만 하므로, 화면(ViewModel)이 바뀌어도 최신 콜백으로 'listening'/'done'/'notListening'을 받기 위해.
      speech.statusListener = (status) {
        if (generation == _generation) onStatus(status);
      };
      // [강의 밖] 무음은 기존 타이머로 처리하고 실제 장치 오류는 화면에 전달한다.
      speech.errorListener = (error) {
        if (generation != _generation) return;
        if (error.errorMsg == 'error_no_match' ||
            error.errorMsg == 'error_speech_timeout') {
          return;
        }
        onError?.call();
      };
      // [수업:9장 장치연결] [비동기] listen: 말하는 동안 onResult 콜백이 계속 불린다 (partialResults: true로 중간 결과도 받음)
      await speech.listen(
        // 9장 28쪽: 최신 문장(recognizedWords)으로 교체
        onResult: (SpeechRecognitionResult result) {
          if (generation == _generation) {
            onText(result.recognizedWords, result.finalResult);
          }
        },
        listenOptions: SpeechListenOptions(
          localeId: localeId,
          partialResults: true,
          cancelOnError: true,
        ),
      );
      // [강의 밖] listen을 기다리는 동안 stop이 호출되면 늦게 켜진 마이크도 닫는다.
      if (generation != _generation) await speech.cancel();
    } catch (_) {
      if (generation == _generation) onError?.call();
    } finally {
      _starting = false;
    }
  }

  /// [비동기] [흐름:통역통화 6] [흐름:신청서작성 3] 듣기 중지. CallViewModel._finishTurn() / ApplicationViewModel._finishListening() 등에서 부른다 → 다음 단계: TranslationRepository.translate() / _polish()
  Future<void> stop() async {
    _generation++;
    await speech.stop();
  }
}
