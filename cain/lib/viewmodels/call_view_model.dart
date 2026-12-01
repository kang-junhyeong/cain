import 'dart:async';
import 'package:flutter/foundation.dart';
import '../app_strings.dart';
import '../models/application_form.dart';
import '../models/call_message.dart';
import '../models/call_room.dart';
import '../repositories/call_repository.dart';
import '../repositories/form_repository.dart';
import '../repositories/translation_repository.dart';
import '../repositories/voice_repository.dart';
import '../services/ai_text_service.dart';
import '../services/speech_service.dart';

/// 통화 화면 상태 (기획서 장면 03~04 '상태와 화면')
enum CallState { connecting, listening, translating, waitingOther, playing, ended }

/// 장면 02~04: 두 폰이 calls.turn 하나를 기준으로 무전기처럼 차례를 주고받는다.
/// A: turn==A → listening → 5초 침묵 → translating → messages.add → waitingOther
/// B: 새 메시지 → playing(AI 음성) → 재생 완료 → setTurn(B) → listening
/// 7장 ChangeNotifier: private 상태 + getter, notifyListeners, _disposed
class CallViewModel extends ChangeNotifier {
  final CallRepository _callRepo;
  final TranslationRepository _translation;
  final VoiceRepository _voice;
  final FormRepository _formRepo;
  final String callId;
  final String role; // 'student' | 'staff'
  final String _locale;

  // 9장 15쪽: 장치 호출은 Service에 맡긴다
  final _speech = SpeechService();

  CallViewModel({
    required CallRepository callRepo,
    required TranslationRepository translation,
    required VoiceRepository voice,
    required FormRepository formRepo,
    required this.callId,
    required this.role,
    required String locale,
  })  : _callRepo = callRepo,
        _translation = translation,
        _voice = voice,
        _formRepo = formRepo,
        _locale = locale;

  // [이전 개념 복습: 9장 27쪽 listen + onResult 콜백, 28쪽 최신 문장으로 교체]
  static const _silence = Duration(seconds: 5); // 말하다가 멈춘 경우
  static const _noSpeech = Duration(seconds: 10); // 처음부터 아무 말도 없는 경우

  CallState _state = CallState.connecting;
  CallRoom? _room;
  List<CallMessage> _messages = [];
  String _currentText = '';
  String _confirmedText = '';
  String? _error;
  int _seconds = 0;
  bool _muted = false;
  bool _introPlaying = false;
  bool _introDone = false;
  bool _isEnding = false;
  bool _disposed = false;
  Timer? _timer; // 5초·10초 침묵 타이머
  Timer? _clock; // 통화 시간
  StreamSubscription<CallRoom>? _callSub;
  StreamSubscription<List<CallMessage>>? _msgSub;

  // 장면 05 신청서 실시간 패널 (학생 폰만)
  ApplicationForm? _form;
  StreamSubscription<ApplicationForm>? _formSub;
  final Set<String> _formProcessed = {}; // 같은 메시지를 두 번 처리하지 않게

  // 상대 메시지 수신·재생 (B 방식)
  bool _seeded = false;
  final Set<String> _played = {};

  // [강의 밖] a) 이번 차례에 이미 말했는가.
  // 이유: 내 메시지를 보낸 뒤에도 상대가 재생을 마칠 때까지 turn은 '나'로 남는다.
  // 그 사이 음소거 해제·문서 변경이 와도 같은 차례에 다시 듣지 않게 한다.
  bool _myTurnUsed = false;
  String? _lastTurn;

  // [강의 밖] b) 재생 대기열. snapshot 콜백마다 바로 재생하면 음성이 겹칠 수 있어 하나씩 재생한다.
  final List<CallMessage> _queue = [];
  bool _draining = false;

  CallState get state => _state;
  CallRoom? get room => _room;
  List<CallMessage> get messages => List.unmodifiable(_messages);
  String get currentText => _currentText;
  String? get error => _error;
  int get seconds => _seconds;
  bool get muted => _muted;
  bool get introPlaying => _introPlaying;
  bool get isEnding => _isEnding;
  ApplicationForm? get form => _form;

  // 학생: 영어로 말함 → 한국어 / 담당자: 한국어로 말함 → 영어
  String get _myLang => role == 'student' ? 'en' : 'ko';
  String get _otherLang => role == 'student' ? 'ko' : 'en';
  String get _myLocaleId => role == 'student' ? 'en_US' : 'ko_KR';

  AppStrings get _strings => AppStrings(_locale);

  // ───────── 시작: 통화방·메시지 구독 (10장 32쪽 snapshots) ─────────

  void start() {
    _callSub = _callRepo.watchCall(callId).listen(
      _onRoom,
      onError: (Object _) => _showError(_strings.callLoadFailed),
    );
    _msgSub = _callRepo.watchMessages(callId).listen(
      _onMessages,
      onError: (Object _) => _showError(_strings.callLoadFailed),
    );
    if (role == 'student') {
      _formSub = _formRepo.watchForm(callId).listen(
        (form) {
          if (_disposed) return;
          _form = form;
          notifyListeners();
        },
        onError: (Object _) {}, // 패널 실패는 통역 흐름을 막지 않는다
      );
    }
  }

  void _onRoom(CallRoom room) {
    if (_disposed) return;
    _room = room;
    if (room.status == 'ended') {
      _endLocal();
      notifyListeners();
      return;
    }
    // turn이 나로 바뀌는 순간 새 차례가 시작된다
    if (room.turn == role && _lastTurn != role) _myTurnUsed = false;
    _lastTurn = room.turn;

    if (room.status == 'talking' && _state == CallState.connecting) {
      _startClock();
      _playIntro(); // 안내 음성이 끝난 뒤 차례 확인
      return;
    }
    _checkMyTurn();
    notifyListeners();
  }

  void _onMessages(List<CallMessage> list) {
    if (_disposed) return;
    _messages = list;
    if (!_seeded) {
      // ★ 입장 시점의 기존 메시지는 재생하지 않음
      _played.addAll(list.map((m) => m.id));
      _formProcessed.addAll(list.map((m) => m.id));
      _seeded = true;
      notifyListeners();
      return;
    }
    for (final m in list) {
      if (m.speaker != role && !_played.contains(m.id)) {
        _played.add(m.id);
        _queue.add(m);
      }
    }
    notifyListeners();
    _drainQueue();
  }

  /// 내 차례이고, 대기 중이고, 음소거가 아니고, 이번 차례에 아직 말하지 않았으면 듣기 시작
  void _checkMyTurn() {
    if (!_introDone || _muted || _myTurnUsed) return;
    if (_room?.turn != role) return;
    if (_state != CallState.waitingOther) return;
    _startListening();
  }

  // ───────── 연결 안내 음성 (P4) ─────────

  Future<void> _playIntro() async {
    _state = CallState.playing; // 안내 음성 중에는 듣지 않음
    _introPlaying = true;
    notifyListeners();
    try {
      await _voice.speak(AppStrings(_myLang).callIntro, lang: _myLang);
    } catch (_) {
      // 안내 음성 실패는 통화를 막지 않는다
    }
    _introPlaying = false;
    _introDone = true;
    if (_disposed || _state == CallState.ended) return;
    // 첫 차례: turn 'student'로 만들어졌으므로 학생이 먼저 말하고, 담당자는 상대방 차례
    _state = CallState.waitingOther;
    notifyListeners();
    _checkMyTurn();
    _drainQueue();
  }

  // ───────── 상대 메시지 재생 → turn 변경 ─────────

  Future<void> _drainQueue() async {
    if (_draining || !_introDone || _disposed) return;
    if (_state != CallState.waitingOther) return; // 내가 듣기·번역·재생 중이면 나중에
    _draining = true;
    try {
      while (_queue.isNotEmpty) {
        final m = _queue.removeAt(0);
        _state = CallState.playing;
        notifyListeners();
        _updateForm(m.id, m.speaker, m.original, m.translated); // 담당자 발화는 학생 폰이 재생할 때
        await _speak(m.translated, _myLang);
        if (_disposed || _state == CallState.ended) return;
        // ★ turn을 바꾸는 유일한 곳: 재생을 끝낸 폰이 turn을 자기로 (기획서 차례 규칙)
        try {
          await _callRepo.setTurn(callId, role);
        } catch (_) {
          _error = _strings.turnChangeFailed;
        }
        if (_disposed || _state == CallState.ended) return;
      }
      _state = CallState.waitingOther;
    } finally {
      _draining = false;
    }
    if (_disposed) return;
    notifyListeners();
    _checkMyTurn(); // setTurn snapshot이 재생 중에 먼저 왔어도 여기서 듣기 시작
  }

  // ───────── 듣기·침묵 감지 (9장 26~28쪽 확장) ─────────

  Future<void> _startListening() async {
    if (_disposed) return;
    // 9장 26쪽: 준비가 안 되면(권한 거부 등) 듣지 않음
    if (!await _speech.prepare()) {
      _showError(_strings.speechUnavailable);
      return;
    }
    if (_disposed || _state == CallState.ended) return;
    _state = CallState.listening;
    _confirmedText = '';
    _currentText = '';
    notifyListeners();
    _resetTimer(_noSpeech, _onNoSpeech); // 시작할 때도 타이머
    await _speech.start(onText: _onText, onStatus: _onStatus, localeId: _myLocaleId);
  }

  void _onText(String words, bool isFinal) {
    if (_disposed || _state != CallState.listening) return; // 늦게 도착한 결과 무시 (9장 38쪽)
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
    if (status == 'done' && _state == CallState.listening) {
      _confirmedText = _currentText;
      _speech.start(onText: _onText, onStatus: _onStatus, localeId: _myLocaleId);
    }
  }

  Future<void> _finishTurn() async {
    if (_state != CallState.listening) return;
    _state = CallState.translating; // ★ 상태를 먼저 바꾸고
    notifyListeners();
    await _speech.stop(); //            그다음 stop → _onStatus가 다시 듣지 않음
    final original = _currentText;
    try {
      final translated = await _translation.translate(original, from: _myLang, to: _otherLang);
      if (_disposed || _state != CallState.translating) return; // 번역 중 종료
      // 10장 30쪽: messages에 add → 상대 폰이 snapshots로 받아 재생
      final messageId =
          await _callRepo.sendMessage(callId, speaker: role, original: original, translated: translated);
      if (_disposed || _state != CallState.translating) return;
      _updateForm(messageId, role, original, translated); // await 없이: 패널 실패가 차례를 막지 않게
      _myTurnUsed = true;
      _currentText = '';
      _state = CallState.waitingOther;
    } catch (e) {
      if (_disposed || _state != CallState.translating) return;
      _error = _aiError(e, _strings.translateFailed);
      _state = CallState.waitingOther;
      _checkMyTurn(); // 실패하면 내 차례 유지(_myTurnUsed false), 다시 말하기 (음소거면 대기)
    } finally {
      if (!_disposed) notifyListeners();
    }
  }

  /// 장면 05: 발화에서 신청서 칸 채우기. 학생 폰에서만, 같은 메시지는 한 번만
  Future<void> _updateForm(String messageId, String speaker, String original, String translated) async {
    if (role != 'student' || _formProcessed.contains(messageId)) return;
    _formProcessed.add(messageId);
    try {
      await _formRepo.updateFromMessage(
        callId,
        messageId: messageId,
        speaker: speaker,
        original: original,
        translated: translated,
        elapsed: _seconds,
      );
    } catch (_) {
      // 패널 실패는 통역 흐름을 막지 않는다
    }
  }

  /// 재생 실패는 오류 문구만 보여주고 자막(번역문)은 유지한다.
  Future<void> _speak(String text, String lang) async {
    try {
      await _voice.speak(text, lang: lang);
    } catch (e) {
      if (!_disposed) _error = _aiError(e, _strings.voiceFailed);
    }
  }

  /// AI 호출 오류 문구 (기존 AssistantViewModel과 같은 분기, 6장 상태 코드):
  /// 401 키 오류 / 429 사용량 초과 / 시간 초과 / 그 밖은 원래 문구
  String _aiError(Object e, String fallback) {
    if (e is TimeoutException) return _strings.aiTimeout;
    if (e is AiApiException) {
      if (e.statusCode == 401) return _strings.aiKeyInvalid;
      if (e.statusCode == 429) return _strings.aiRateLimited;
    }
    return fallback;
  }

  Future<void> _onNoSpeech() async {
    if (_state != CallState.listening || _currentText.isNotEmpty) return;
    _state = CallState.playing; // 안내 음성 재생 중에는 듣지 않음 (_onStatus가 다시 듣지 않음)
    _error = _strings.pleaseSayAgain; // 시나리오 04: 화면에는 앱 언어로 표시
    notifyListeners();
    await _speech.stop();
    if (_disposed || _state != CallState.playing) return;
    // [강의 밖] 음성은 말하는 사람의 언어로 재생 (학생 en / 담당자 ko)
    try {
      await _voice.speak(AppStrings(_myLang).pleaseSayAgain, lang: _myLang);
    } catch (_) {
      // 안내 음성 실패는 무시하고 화면 문구만 둔다
    }
    if (_disposed || _state != CallState.playing) return; // 재생 중 종료·음소거
    _state = CallState.waitingOther;
    notifyListeners();
    _checkMyTurn(); // 재생이 끝난 뒤 다시 듣기 (음소거면 대기)
  }

  void _resetTimer(Duration duration, void Function() onTimeout) {
    _timer?.cancel();
    _timer = Timer(duration, onTimeout);
  }

  // ───────── 화면에서 쓰는 메서드 ─────────

  /// 음소거: 내 차례여도 듣지 않는다. 해제 시 내 차례면 듣기 시작
  void toggleMute() {
    if (_state == CallState.ended) return;
    _muted = !_muted;
    if (_muted && _state == CallState.listening) {
      _timer?.cancel();
      _state = CallState.waitingOther; // 상태를 먼저 바꾸고 stop → _onStatus가 다시 듣지 않음
      _currentText = '';
      _speech.stop();
    }
    notifyListeners();
    if (!_muted) _checkMyTurn();
  }

  /// [종료]: status 'ended' → 양쪽 폰이 watchCall로 종료를 받는다
  Future<void> end() async {
    if (_isEnding || _state == CallState.ended || _disposed) return;
    _isEnding = true;
    _error = null;
    notifyListeners();
    try {
      await _callRepo.end(callId);
    } catch (_) {
      _error = _strings.callEndFailed;
    } finally {
      _isEnding = false;
      if (!_disposed) notifyListeners();
    }
  }

  // ───────── 내부 정리 ─────────

  // 통화 시간: Timer.periodic 1초, dispose에서 cancel
  void _startClock() {
    _clock?.cancel();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_disposed) return;
      _seconds++;
      notifyListeners();
    });
  }

  void _endLocal() {
    _state = CallState.ended; // 상태를 먼저 바꾸고 stop
    _timer?.cancel();
    _clock?.cancel();
    _queue.clear();
    _currentText = '';
    _speech.stop();
    _voice.stop();
  }

  void _showError(String message) {
    if (_disposed) return;
    _error = message;
    notifyListeners();
  }

  // [강의 밖] 화면을 나가면 통화를 끝낸다. dispose는 await할 수 없어 따로 함수로 분리
  Future<void> _endSilently() async {
    try {
      await _callRepo.end(callId);
    } catch (_) {
      // 화면이 이미 닫혀 보여줄 곳이 없다
    }
  }

  @override
  void dispose() {
    final wasEnded = _state == CallState.ended;
    _disposed = true;
    _timer?.cancel();
    _clock?.cancel();
    _callSub?.cancel();
    _msgSub?.cancel();
    _formSub?.cancel();
    _speech.stop();
    _voice.stop();
    if (!wasEnded) _endSilently(); // await 없이 호출
    super.dispose();
  }
}
