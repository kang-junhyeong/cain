import 'dart:async';
import 'dart:math';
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

enum CallState {
  connecting,
  ready,
  listening,
  translating,
  waitingOther,
  playing,
  ended
}

class CallViewModel extends ChangeNotifier {
  final CallRepository _callRepo;
  final TranslationRepository _translation;
  final VoiceRepository _voice;
  final FormRepository _formRepo;
  final String callId;
  final String role; // 'student' | 'staff'
  final String _locale;

  final SpeechService _speech;
  final bool pushToTalk;

  CallViewModel({
    required CallRepository callRepo,
    required TranslationRepository translation,
    required VoiceRepository voice,
    required FormRepository formRepo,
    required this.callId,
    required this.role,
    required String locale,
    SpeechService? speech,
    this.pushToTalk = false,
  })  : _callRepo = callRepo,
        _translation = translation,
        _voice = voice,
        _formRepo = formRepo,
        _locale = locale,
        _speech = speech ?? SpeechService();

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
  Timer? _listenRestart;
  StreamSubscription<CallRoom>? _callSub;
  StreamSubscription<List<CallMessage>>? _msgSub;

  ApplicationForm? _form;
  StreamSubscription<ApplicationForm>? _formSub;
  final Set<String> _formProcessed = {}; // 같은 메시지를 두 번 처리하지 않게

  bool _messagesReady = false;
  bool _introAudioDone = false;
  bool _retrying = false;
  bool _startingListen = false;
  Future<void> Function()? _retryAction;
  String? _pendingId;
  String? _pendingTranslation;
  final _messageRandom = Random.secure();
  final Set<String> _queued = {};
  final Set<String> _audioCompleted = {};
  final Set<String> _played = {};

  bool _myTurnUsed = false;
  String? _lastTurn;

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
  String get myLanguage => _myLang;
  String get introText => AppStrings(_myLang).callIntro;
  bool get online => _room != null && !_room!.fromCache;
  bool get bothReady => _room?.bothReady == true;
  bool get canRetry => _retryAction != null && !_retrying && !_isEnding;
  bool get myTurn => _room?.turn == role;
  String textFor(CallMessage message) => message.textFor(role);

  Future<void> retry() async {
    if (!canRetry || _disposed || _state == CallState.ended) return;
    final action = _retryAction!;
    _retryAction = null;
    _retrying = true;
    _error = null;
    notifyListeners();
    try {
      await action();
    } finally {
      _retrying = false;
      if (!_disposed) notifyListeners();
    }
  }

  void _fail(Object error, String fallback, Future<void> Function() retry) {
    if (_disposed || _state == CallState.ended) return;
    _error = _aiError(error, fallback);
    _retryAction = retry;
    _state = CallState.waitingOther;
    notifyListeners();
  }

  Future<void> startSpeaking() async {
    if (_state != CallState.ready || !online || !bothReady || _muted) return;
    _state = CallState.waitingOther;
    await _startListening();
  }

  Future<void> finishSpeaking() async {
    if (_state == CallState.listening && _currentText.trim().isNotEmpty) {
      await _finishTurn();
    }
  }

  String get _studentLang => _room?.studentLang ?? 'en';
  String get _myLang => role == 'student' ? _studentLang : 'ko';
  String get _otherLang => role == 'student' ? 'ko' : _studentLang;
  String get _myLocaleId =>
      const {
        'en': 'en_US',
        'ko': 'ko_KR',
        'zh': 'zh_CN',
        'bn': 'bn_BD',
      }[_myLang] ??
      'en_US';
  String get languagePair => _strings.languagePairFor(_studentLang);

  AppStrings get _strings => AppStrings(_locale);

  void start() {
    _callSub?.cancel();
    _msgSub?.cancel();
    _formSub?.cancel();
    _callSub = _callRepo.watchCall(callId).listen(
          _onRoom,
          onError: (Object error) => _streamFailed(error),
        );
    _msgSub = _callRepo.watchMessages(callId).listen(
          _onMessages,
          onError: (Object error) => _streamFailed(error),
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

  void _streamFailed(Object error) {
    _timer?.cancel();
    _listenRestart?.cancel();
    _speech.stop();
    _fail(error, _strings.callLoadFailed, () async {
      start();
    });
  }

  void _onRoom(CallRoom room) {
    if (_disposed) return;
    _room = room;
    if (room.status == 'ended') {
      _endLocal();
      notifyListeners();
      return;
    }
    if (room.fromCache && _state == CallState.listening) {
      _timer?.cancel();
      _listenRestart?.cancel();
      _state = CallState.waitingOther;
      _speech.stop();
      if (_currentText.isNotEmpty) {
        _retryAction = _sendCurrent;
        _error = _strings.callLoadFailed;
      }
    }
    if (room.turn == role && _lastTurn != role) _myTurnUsed = false;
    _lastTurn = room.turn;
    if (room.status == 'talking' &&
        online &&
        !_introDone &&
        !_introPlaying &&
        _retryAction == null &&
        !_isEnding) {
      if (_clock == null) _startClock();
      _playIntro();
      return;
    }
    _drainQueue();
    _checkMyTurn();
    notifyListeners();
  }

  void _onMessages(List<CallMessage> list) {
    if (_disposed) return;
    _messages = List.of(list)
      ..sort((a, b) {
        final sequence = a.sequence.compareTo(b.sequence);
        if (sequence != 0) return sequence;
        final time = (a.createdAt ?? DateTime(1970))
            .compareTo(b.createdAt ?? DateTime(1970));
        return time != 0 ? time : a.id.compareTo(b.id);
      });
    _messagesReady = true;
    for (final m in _messages) {
      if (m.delivery == 'played') _played.add(m.id);
      if (m.speaker != role && !_played.contains(m.id) && _queued.add(m.id)) {
        _queue.add(m);
      }
    }
    notifyListeners();
    _drainQueue();
    _checkMyTurn();
  }

  void _checkMyTurn() {
    if (!_introDone ||
        !bothReady ||
        !online ||
        !_messagesReady ||
        _muted ||
        _myTurnUsed ||
        _isEnding ||
        _retryAction != null ||
        _pendingId != null ||
        _queue.isNotEmpty ||
        _draining) {
      return;
    }
    if (_room?.status != 'talking' ||
        _room?.turn != role ||
        _room?.pendingMessageId != null) {
      return;
    }
    if (_state != CallState.waitingOther) return;
    if (pushToTalk) {
      _state = CallState.ready;
      notifyListeners();
    } else {
      _startListening();
    }
  }

  Future<void> _playIntro() async {
    if (_disposed || _isEnding || _introPlaying) return;
    _state = CallState.playing;
    _introPlaying = true;
    notifyListeners();
    var failureLabel = _strings.voiceFailed;
    try {
      if (!_introAudioDone) {
        await _voice.speak(introText, lang: _myLang);
        if (_disposed || _state == CallState.ended || _isEnding) return;
        _introAudioDone = true;
      }
      failureLabel = _strings.speechUnavailable;
      if (!await _speech.prepare()) throw StateError('Microphone unavailable');
      if (_disposed || _state == CallState.ended || _isEnding) return;
      failureLabel = _strings.callLoadFailed;
      await _callRepo.markReady(callId, role);
      if (_disposed || _state == CallState.ended || _isEnding) return;
      _introDone = true;
      _state = CallState.waitingOther;
    } catch (error) {
      _fail(error, failureLabel, _playIntro);
    } finally {
      _introPlaying = false;
      if (!_disposed) notifyListeners();
    }
    _drainQueue();
    _checkMyTurn();
  }

  Future<void> _drainQueue() async {
    if (_draining ||
        !_introDone ||
        !bothReady ||
        !online ||
        _disposed ||
        _isEnding ||
        _retryAction != null ||
        _queue.isEmpty) {
      return;
    }
    if (_state != CallState.waitingOther && _state != CallState.ready) return;
    _draining = true;
    var failureLabel = _strings.voiceFailed;
    try {
      while (_queue.isNotEmpty) {
        final m = _queue.first;
        _timer?.cancel();
        _listenRestart?.cancel();
        _state = CallState.playing;
        notifyListeners();
        await _speech.stop();
        if (_disposed || _state == CallState.ended || _isEnding) return;
        _updateForm(m.id, m.speaker, m.original, m.translated);
        if (!_audioCompleted.contains(m.id)) {
          await _voice.speak(m.translated, lang: _myLang);
          if (_disposed || _state == CallState.ended || _isEnding) return;
          _audioCompleted.add(m.id);
        }
        failureLabel = _strings.turnChangeFailed;
        await _callRepo.acknowledge(callId, m.id, role);
        if (_disposed || _state == CallState.ended || _isEnding) return;
        _played.add(m.id);
        _queued.remove(m.id);
        _queue.removeAt(0);
      }
      _state = CallState.waitingOther;
    } catch (error) {
      _fail(error, failureLabel, _drainQueue);
    } finally {
      _draining = false;
      if (!_disposed) notifyListeners();
    }
    _checkMyTurn();
  }

  Future<void> _startListening() async {
    _listenRestart?.cancel();
    if (_disposed || _startingListen || !online || !bothReady) return;
    _startingListen = true;
    final prepared = await _speech.prepare();
    _startingListen = false;
    if (!prepared) {
      _fail(StateError('Microphone unavailable'), _strings.speechUnavailable,
          _startListening);
      return;
    }
    if (_disposed || _state == CallState.ended) return;
    if (_muted ||
        !online ||
        !bothReady ||
        _isEnding ||
        _room?.pendingMessageId != null ||
        _state != CallState.waitingOther ||
        _room?.turn != role) {
      return;
    }
    _state = CallState.listening;
    _confirmedText = '';
    _currentText = '';
    notifyListeners();
    _resetTimer(_noSpeech, _onNoSpeech); // 시작할 때도 타이머
    await _speech.start(
        onText: _onText,
        onStatus: _onStatus,
        localeId: _myLocaleId,
        onError: _onSpeechError);
  }

  void _onText(String words, bool isFinal) {
    if (_disposed || _state != CallState.listening) {
      return; // 늦게 도착한 결과 무시 (9장 38쪽)
    }
    if (words.trim().isEmpty) return;
    final next = '$_confirmedText $words'.trim();
    if (next == _currentText) return;
    _currentText = next;
    _error = null;
    notifyListeners();
    _resetTimer(_silence, _finishTurn); // 새 단어가 오면 5초 다시 시작
  }

  void _onStatus(String status) {
    if (_disposed) return;
    if (status == 'done' && _state == CallState.listening) {
      _listenRestart?.cancel();
      _listenRestart = Timer(const Duration(milliseconds: 500), () async {
        if (_disposed ||
            _muted ||
            _state != CallState.listening ||
            _room?.turn != role ||
            _speech.speech.isListening) {
          return;
        }
        try {
          _confirmedText = _currentText;
          await _speech.start(
              onText: _onText,
              onStatus: _onStatus,
              localeId: _myLocaleId,
              onError: _onSpeechError);
        } catch (_) {
          if (!_disposed && _state == CallState.listening) {
            _showError(_strings.speechUnavailable);
          }
        }
      });
    }
  }

  void _onSpeechError() {
    if (_disposed || _state != CallState.listening) return;
    _listenRestart?.cancel();
    _timer?.cancel();
    _state = CallState.waitingOther;
    _speech.stop();
    _fail(StateError('Recognition failed'), _strings.speechUnavailable,
        _startListening);
  }

  Future<void> _finishTurn() async {
    if (_state != CallState.listening || _currentText.trim().isEmpty) return;
    _timer?.cancel();
    _listenRestart?.cancel();
    _state = CallState.translating;
    notifyListeners();
    await _speech.stop();
    if (_disposed || _state == CallState.ended || _isEnding) return;
    await _sendCurrent();
  }

  Future<void> _sendCurrent() async {
    if (_disposed || _state == CallState.ended || _isEnding) return;
    _state = CallState.translating;
    _pendingId ??=
        '${role}_${DateTime.now().microsecondsSinceEpoch}_${_messageRandom.nextInt(1 << 32)}';
    notifyListeners();
    final original = _currentText;
    try {
      _pendingTranslation ??=
          await _translation.translate(original, from: _myLang, to: _otherLang);
      if (_pendingTranslation!.trim().isEmpty) {
        _pendingTranslation = null;
        throw const FormatException('Translation returned no text');
      }
      if (_disposed || _state == CallState.ended || _isEnding) return;
      final id = await _callRepo.sendMessage(callId,
          messageId: _pendingId!,
          speaker: role,
          original: original,
          translated: _pendingTranslation!,
          sourceLang: _myLang,
          targetLang: _otherLang);
      if (_disposed || _state == CallState.ended || _isEnding) return;
      _updateForm(id, role, original, _pendingTranslation!);
      _pendingId = null;
      _pendingTranslation = null;
      _myTurnUsed = true;
      _currentText = '';
      _state = CallState.waitingOther;
    } catch (error) {
      _fail(error, _strings.translateFailed, _sendCurrent);
    } finally {
      if (!_disposed) notifyListeners();
    }
    _drainQueue();
  }

  Future<void> _updateForm(String messageId, String speaker, String original,
      String translated) async {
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
    } catch (_) {}
  }

  String _aiError(Object e, String fallback) {
    if (e is TimeoutException) return _strings.aiTimeout;
    if (e is AiApiException) {
      if (e.kind == 'noKey') return _strings.aiNoKey;
      if (e.kind == 'invalidKey') return _strings.aiKeyInvalid;
      if (e.kind == 'blocked') return _strings.aiKeyBlocked;
      if (e.kind == 'quota') return _strings.aiBusy;
      if (e.kind == 'model') return _strings.aiModelNotFound;
    }
    return fallback;
  }

  Future<void> _onNoSpeech() async {
    if (_state != CallState.listening || _currentText.isNotEmpty) return;
    if (pushToTalk) {
      _onSpeechError();
      return;
    }
    _state = CallState.playing; // 안내 음성 재생 중에는 듣지 않음 (_onStatus가 다시 듣지 않음)
    _error = _strings.pleaseSayAgain; // 시나리오 04: 화면에는 앱 언어로 표시
    notifyListeners();
    await _speech.stop();
    if (_disposed || _state != CallState.playing) return;
    try {
      await _voice.speak(AppStrings(_myLang).pleaseSayAgain, lang: _myLang);
    } catch (_) {}
    if (_disposed || _state != CallState.playing) return; // 재생 중 종료·음소거
    _state = CallState.waitingOther;
    notifyListeners();
    _checkMyTurn(); // 재생이 끝난 뒤 다시 듣기 (음소거면 대기)
  }

  void _resetTimer(Duration duration, void Function() onTimeout) {
    _timer?.cancel();
    _timer = Timer(duration, onTimeout);
  }

  void toggleMute() {
    if (_state == CallState.ended) return;
    _muted = !_muted;
    if (_muted &&
        (_state == CallState.listening || _state == CallState.ready)) {
      _timer?.cancel();
      _state = CallState.waitingOther; // 상태를 먼저 바꾸고 stop → _onStatus가 다시 듣지 않음
      _currentText = '';
      _speech.stop();
    }
    notifyListeners();
    if (!_muted) _checkMyTurn();
  }

  Future<void> end() async {
    if (_isEnding || _state == CallState.ended || _disposed) return;
    _isEnding = true;
    _timer?.cancel();
    _listenRestart?.cancel();
    _speech.stop();
    _voice.stop();
    _state = CallState.waitingOther;
    _error = null;
    notifyListeners();
    try {
      await _callRepo.end(callId);
    } catch (_) {
      _error = _strings.callEndFailed;
      _retryAction = end;
    } finally {
      _isEnding = false;
      if (!_disposed) notifyListeners();
    }
  }

  void _startClock() {
    _clock?.cancel();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_disposed) return;
      _seconds++;
      notifyListeners();
    });
  }

  void _endLocal() {
    _listenRestart?.cancel();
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

  Future<void> _endSilently() async {
    try {
      await _callRepo.end(callId);
    } catch (_) {}
  }

  @override
  void dispose() {
    _listenRestart?.cancel();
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
