import 'dart:async';
import 'package:flutter/foundation.dart';
import '../app_strings.dart';
import '../repositories/translation_repository.dart';
import '../repositories/voice_repository.dart';
import '../services/speech_service.dart';

/// 듣기 → 번역 → 재생 상태 (P5 CallState의 일부: connecting·waitingOther·ended는 P5에서 추가)
enum InterpretState { idle, listening, translating, playing, done }

/// 기획서 장면 03~04 '듣기·침묵 감지'를 한 폰에서 시험하는 ViewModel.
/// P5에서 CallViewModel로 옮길 예정이라 기획서 코드와 같은 이름·구조를 쓴다.
/// 7장 ChangeNotifier: private 상태 + getter, notifyListeners, _disposed
class InterpretTestViewModel extends ChangeNotifier {
  final TranslationRepository _translation;
  final VoiceRepository _voice;
  final String _locale;

  // 9장 15쪽: 장치 호출은 Service에 맡긴다
  final _speech = SpeechService();

  InterpretTestViewModel({
    required TranslationRepository translation,
    required VoiceRepository voice,
    required String locale,
  })  : _translation = translation,
        _voice = voice,
        _locale = locale;

  // [이전 개념 복습: 9장 27쪽 listen + onResult 콜백, 28쪽 최신 문장으로 교체]
  static const _silence = Duration(seconds: 5); // 말하다가 멈춘 경우
  static const _noSpeech = Duration(seconds: 10); // 처음부터 아무 말도 없는 경우

  InterpretState _state = InterpretState.idle;
  bool _isStudent = true;
  String _currentText = '';
  String _confirmedText = '';
  String _translated = '';
  String? _error;
  bool _disposed = false;
  Timer? _timer;

  InterpretState get state => _state;
  bool get isStudent => _isStudent;
  String get currentText => _currentText;
  String get translated => _translated;
  String? get error => _error;

  // 학생: 영어로 말함 → 한국어 / 담당자: 한국어로 말함 → 영어
  String get _myLocaleId => _isStudent ? 'en_US' : 'ko_KR';
  String get _myLang => _isStudent ? 'en' : 'ko';
  String get _otherLang => _isStudent ? 'ko' : 'en';

  AppStrings get _strings => AppStrings(_locale);

  // ───────── 화면에서 쓰는 메서드 ─────────

  /// 🎤 버튼: 듣기 시작
  bool get isBusy =>
      _state == InterpretState.listening || _state == InterpretState.translating || _state == InterpretState.playing;

  Future<void> start() async {
    if (isBusy || _disposed) return;
    _error = null;
    _translated = '';
    // 9장 26쪽: 준비가 안 되면(권한 거부 등) 듣지 않음
    if (!await _speech.prepare()) {
      if (_disposed) return;
      _error = _strings.speechUnavailable;
      notifyListeners();
      return;
    }
    if (_disposed) return;
    await _startListening();
  }

  /// 듣기·번역·재생 중단
  Future<void> cancel() async {
    _timer?.cancel();
    _state = InterpretState.idle; // 상태를 먼저 바꾸고 stop → _onStatus가 다시 듣지 않음
    notifyListeners();
    await _speech.stop();
    await _voice.stop(); // 재생 중이면 소리를 멈추고 speak()를 바로 끝냄
  }

  /// 학생 en_US→ko / 담당자 ko_KR→en 전환
  void toggleLanguage() {
    if (isBusy) return;
    _isStudent = !_isStudent;
    _state = InterpretState.idle;
    _currentText = '';
    _confirmedText = '';
    _translated = '';
    _error = null;
    notifyListeners();
  }

  // ───────── 듣기·침묵 감지 (9장 26~28쪽 확장) ─────────

  Future<void> _startListening() async {
    if (_disposed) return;
    _state = InterpretState.listening;
    _confirmedText = '';
    _currentText = '';
    notifyListeners();
    _resetTimer(_noSpeech, _onNoSpeech); // 시작할 때도 타이머
    await _speech.start(onText: _onText, onStatus: _onStatus, localeId: _myLocaleId);
  }

  void _onText(String words, bool isFinal) {
    if (_disposed || _state != InterpretState.listening) return; // 늦게 도착한 결과 무시 (9장 38쪽)
    // [강의 밖] 빈 결과는 무시. 이유: 다시 듣기 직후 빈 문장이 오면 10초 무응답 타이머가 5초 타이머로 바뀌어 빈 문장을 번역함
    if (words.isEmpty) return;
    _currentText = '$_confirmedText $words'.trim();
    _error = null;
    notifyListeners();
    _resetTimer(_silence, _finishTurn); // 새 단어가 오면 5초 다시 시작
  }

  void _onStatus(String status) {
    if (_disposed) return;
    // 안드로이드는 2~3초 침묵에도 스스로 듣기를 끝냄 → 우리 기준(5초) 전이면 다시 듣기
    if (status == 'done' && _state == InterpretState.listening) {
      _confirmedText = _currentText;
      _speech.start(onText: _onText, onStatus: _onStatus, localeId: _myLocaleId);
    }
  }

  Future<void> _finishTurn() async {
    if (_state != InterpretState.listening) return;
    _state = InterpretState.translating; // 상태를 먼저 바꾸고
    notifyListeners();
    await _speech.stop(); //               그다음 stop → _onStatus가 다시 듣지 않음
    try {
      final translated = await _translation.translate(_currentText, from: _myLang, to: _otherLang);
      // [강의 밖] 번역 중 cancel이 있었으면 결과를 버림
      if (_disposed || _state != InterpretState.translating) return;
      _translated = translated;
      // 번역문을 상대 언어 음성으로 재생하고 끝날 때까지 기다림 (P5: 이 시점에 turn 변경)
      _state = InterpretState.playing;
      notifyListeners();
      await _speak(translated, _otherLang);
      if (_disposed || _state != InterpretState.playing) return; // 재생 중 cancel·화면 나가기
      _state = InterpretState.done; // P5: sendMessage 후 waitingOther
    } catch (_) {
      if (_disposed || _state != InterpretState.translating) return;
      _error = _strings.translateFailed;
      await _startListening(); // 실패하면 내 차례 유지, 다시 말하기
    } finally {
      if (!_disposed) notifyListeners();
    }
  }

  /// 재생 실패는 오류 문구만 보여주고 자막(번역문)은 유지한다.
  Future<void> _speak(String text, String lang) async {
    try {
      await _voice.speak(text, lang: lang);
    } catch (_) {
      if (!_disposed) _error = _strings.voiceFailed;
    }
  }

  Future<void> _onNoSpeech() async {
    if (_state != InterpretState.listening || _currentText.isNotEmpty) return;
    _state = InterpretState.playing; // 안내 음성 재생 중에는 듣지 않음 (_onStatus가 다시 듣지 않음)
    _error = _strings.pleaseSayAgain; // 시나리오 04: 화면에는 앱 언어로 표시
    notifyListeners();
    await _speech.stop();
    if (_disposed || _state != InterpretState.playing) return;
    // [강의 밖] 음성은 말하는 사람의 언어로 재생 (학생 en / 담당자 ko).
    // 이유: 앱 언어가 bn이어도 학생은 영어로 말하고 듣고 있음
    try {
      await _voice.speak(AppStrings(_myLang).pleaseSayAgain, lang: _myLang);
    } catch (_) {
      // 안내 음성 실패는 무시하고 화면 문구만 둔다
    }
    if (_disposed || _state != InterpretState.playing) return; // 재생 중 cancel·화면 나가기
    await _startListening(); // 재생이 끝난 뒤 다시 듣기
  }

  void _resetTimer(Duration duration, void Function() onTimeout) {
    _timer?.cancel();
    _timer = Timer(duration, onTimeout);
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _speech.stop();
    _voice.stop(); // 화면을 나가면 소리도 멈춤
    super.dispose();
  }
}
