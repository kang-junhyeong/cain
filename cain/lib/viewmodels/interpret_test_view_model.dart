import 'dart:async';
import 'package:flutter/foundation.dart';
import '../app_strings.dart';
import '../repositories/translation_repository.dart';
import '../services/speech_service.dart';

/// 듣기 → 번역 상태 (P5 CallState의 일부: connecting·waitingOther·playing·ended는 P3·P5에서 추가)
enum InterpretState { idle, listening, translating, done }

/// 기획서 장면 03~04 '듣기·침묵 감지'를 한 폰에서 시험하는 ViewModel.
/// P5에서 CallViewModel로 옮길 예정이라 기획서 코드와 같은 이름·구조를 쓴다.
/// 7장 ChangeNotifier: private 상태 + getter, notifyListeners, _disposed
class InterpretTestViewModel extends ChangeNotifier {
  final TranslationRepository _translation;
  final String _locale;

  // 9장 15쪽: 장치 호출은 Service에 맡긴다
  final _speech = SpeechService();

  InterpretTestViewModel({
    required TranslationRepository translation,
    required String locale,
  })  : _translation = translation,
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
  Future<void> start() async {
    if (_state == InterpretState.listening || _state == InterpretState.translating || _disposed) return;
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

  /// 듣기·번역 중단
  Future<void> cancel() async {
    _timer?.cancel();
    _state = InterpretState.idle; // 상태를 먼저 바꾸고 stop → _onStatus가 다시 듣지 않음
    notifyListeners();
    await _speech.stop();
  }

  /// 학생 en_US→ko / 담당자 ko_KR→en 전환
  void toggleLanguage() {
    if (_state == InterpretState.listening || _state == InterpretState.translating) return;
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
      // [강의 밖] 번역 중 cancel·언어 전환이 있었으면 결과를 버림
      if (_disposed || _state != InterpretState.translating) return;
      _translated = translated;
      _state = InterpretState.done; // P5: sendMessage 후 waitingOther
    } catch (_) {
      if (_disposed || _state != InterpretState.translating) return;
      _error = _strings.translateFailed;
      await _startListening(); // 실패하면 내 차례 유지, 다시 말하기
    } finally {
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> _onNoSpeech() async {
    if (_state != InterpretState.listening || _currentText.isNotEmpty) return;
    // 기획서는 playing 상태 + 안내 음성(P3). P2에는 음성이 없어 idle로 바꾼 뒤 stop
    // → listening이 아니므로 _onStatus가 다시 듣지 않음
    _state = InterpretState.idle;
    await _speech.stop();
    if (_disposed) return;
    _error = _strings.pleaseSayAgain; // 시나리오 04: 문구 표시 후 다시 듣기
    await _startListening();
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
    super.dispose();
  }
}
