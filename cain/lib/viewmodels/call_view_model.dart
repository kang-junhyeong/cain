import 'dart:async';
import 'package:flutter/foundation.dart';
import '../app_strings.dart';
import '../models/call_room.dart';
import '../repositories/call_repository.dart';
import '../repositories/voice_repository.dart';

/// 통화 화면 상태. P5에서 listening·translating·waitingOther·playing을 추가한다.
enum CallState { connecting, talking, ended }

/// 장면 02~04 통화 상태. P4는 연결·통화 시간·안내 음성·종료까지 (통역 차례는 P5)
class CallViewModel extends ChangeNotifier {
  final CallRepository _callRepo;
  final VoiceRepository _voice;
  final String callId;
  final String role; // 'student' | 'staff'
  final String _locale;

  CallViewModel({
    required CallRepository callRepo,
    required VoiceRepository voice,
    required this.callId,
    required this.role,
    required String locale,
  })  : _callRepo = callRepo,
        _voice = voice,
        _locale = locale;

  CallState _state = CallState.connecting;
  CallRoom? _room;
  int _seconds = 0;
  bool _muted = false;
  bool _introPlaying = false;
  bool _introDone = false;
  bool _isEnding = false;
  String? _errorMessage;
  bool _disposed = false;
  Timer? _clock;
  StreamSubscription<CallRoom>? _callSub;

  CallState get state => _state;
  CallRoom? get room => _room;
  int get seconds => _seconds;
  bool get muted => _muted;
  bool get introPlaying => _introPlaying;
  bool get isEnding => _isEnding;
  String? get errorMessage => _errorMessage;

  // 학생 폰은 영어, 담당자 폰은 한국어로 듣는다
  String get _myLang => role == 'student' ? 'en' : 'ko';

  /// 10장 32쪽: watchCall(snapshots)로 status 변화를 받는다
  void start() {
    _callSub = _callRepo.watchCall(callId).listen(
      _onRoom,
      onError: (Object _) {
        if (_disposed) return;
        _errorMessage = AppStrings(_locale).callLoadFailed;
        notifyListeners();
      },
    );
  }

  void _onRoom(CallRoom room) {
    if (_disposed) return;
    _room = room;
    if (room.status == 'ended') {
      _state = CallState.ended;
      _clock?.cancel();
      _voice.stop();
    } else if (room.status == 'talking' && _state == CallState.connecting) {
      _state = CallState.talking;
      _startClock();
      _playIntro();
    }
    notifyListeners();
  }

  // 통화 시간: Timer.periodic 1초, dispose에서 cancel
  void _startClock() {
    _clock?.cancel();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_disposed) return;
      _seconds++;
      notifyListeners();
    });
  }

  /// 연결 안내 음성 1회 (P3 callIntro). 고정 문장이라 번역 없이 바로 재생
  Future<void> _playIntro() async {
    if (_introDone) return;
    _introDone = true;
    _introPlaying = true;
    notifyListeners();
    try {
      await _voice.speak(AppStrings(_myLang).callIntro, lang: _myLang);
    } catch (_) {
      // 안내 음성 실패는 통화를 막지 않는다
    } finally {
      _introPlaying = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// 음소거: P5에서 내 차례여도 듣기를 시작하지 않는 데 쓴다
  void toggleMute() {
    _muted = !_muted;
    notifyListeners();
  }

  /// [종료]: status 'ended' → 양쪽 폰이 watchCall로 종료를 받는다
  Future<void> end() async {
    if (_isEnding || _state == CallState.ended || _disposed) return;
    _isEnding = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _callRepo.end(callId);
    } catch (_) {
      _errorMessage = AppStrings(_locale).callEndFailed;
    } finally {
      _isEnding = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _callSub?.cancel();
    _clock?.cancel();
    _voice.stop();
    // [강의 밖] 끝나지 않은 통화에서 화면을 나가면(뒤로가기) 통화를 끝낸다.
    // 이유: 'calling' 요청이 담당자 목록에 계속 남거나 상대가 혼자 통화 중으로 남는 것을 막기 위해.
    if (_state != CallState.ended) {
      _callRepo.end(callId).catchError((Object _) {});
    }
    super.dispose();
  }
}
