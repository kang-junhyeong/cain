// ===== [구조] call_view_model.dart =====
// 역할: 통역 통화 한 건의 상태를 관리한다. 차례(turn)에 따라 듣기 → 번역 → 메시지 전송 → 상대 폰 재생 → turn 변경을 반복한다.
// 계층: ViewModel
// 누가 나를 쓰나: call_screen.dart CallScreen(ChangeNotifierProvider create: CallViewModel(...)..start()), _CallBodyState(addListener, watch)
// 내가 쓰는 것: CallRepository(watchCall/watchMessages/sendMessage/setTurn/end), TranslationRepository(translate), VoiceRepository(speak/stop), FormRepository(watchForm/updateFromMessage), SpeechService(음성 인식), AppStrings, AiApiException
// 관련 흐름: [흐름:통역통화 3] [흐름:통역통화 4] [흐름:통역통화 5] [흐름:통역통화 6] [흐름:통역통화 7] [흐름:통역통화 8], [흐름:신청서작성 1]
// 수업 개념: [수업:5장 생성형AI] [수업:6장 비동기HTTP] [수업:7장 Provider MVVM] [수업:8장 실시간통신]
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

/// [상태관리] 화면은 이 값(vm.state)을 보고 듣는 중·번역 중·재생 중 문구를 바꾼다.
/// 통화 화면 상태 (기획서 장면 03~04 '상태와 화면')
enum CallState { connecting, listening, translating, waitingOther, playing, ended }

/// [구조] [상태관리] CallViewModel: CallScreen 수명 ViewModel. 학생 폰·담당자 폰이 각각 하나씩 가진다.
/// [흐름:통역통화 3]~[흐름:통역통화 8]의 상태 처리를 모두 맡는다 (화면 이동은 CallScreen이 함).
/// 장면 02~04: 두 폰이 calls.turn 하나를 기준으로 무전기처럼 차례를 주고받는다.
/// A: turn==A → listening → 5초 침묵 → translating → messages.add → waitingOther
/// B: 새 메시지 → playing(AI 음성) → 재생 완료 → setTurn(B) → listening
/// 7장 ChangeNotifier: private 상태 + getter, notifyListeners, _disposed
class CallViewModel extends ChangeNotifier {
  // [수업:7장 Provider MVVM] Repository 4개는 생성자로 받는다 (CallScreen이 context.read로 꺼내 넘김)
  final CallRepository _callRepo;
  final TranslationRepository _translation;
  final VoiceRepository _voice;
  final FormRepository _formRepo;
  // [화면이동] callId·role은 CallScreen 생성자로 전달받은 값
  final String callId;
  final String role; // 'student' | 'staff'
  final String _locale;

  // [수업:8장 실시간통신] 음성 인식(speech_to_text)은 SpeechService가 맡고 ViewModel은 결과 콜백만 받는다.
  // 9장 15쪽: 장치 호출은 Service에 맡긴다
  final _speech = SpeechService();

  // [수업:2장 Dart] 명명된 매개변수(required) + 초기화 목록으로 private 필드에 저장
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

  // [비동기] 침묵 판단 기준 시간 (Timer에 넘긴다)
  // [이전 개념 복습: 9장 27쪽 listen + onResult 콜백, 28쪽 최신 문장으로 교체]
  static const _silence = Duration(seconds: 5); // 말하다가 멈춘 경우
  static const _noSpeech = Duration(seconds: 10); // 처음부터 아무 말도 없는 경우

  // [상태관리] private 상태 변수 묶음: 통화 상태, 통화방, 메시지 목록, 인식 문장(현재·확정), 오류, 통화 시간(초), 음소거, 안내 음성 진행, 종료 처리 중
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
  // [비동기] dispose 뒤 콜백·notifyListeners를 막는 플래그
  bool _disposed = false;
  // [비동기] [수업:8장 실시간통신] Timer 2개: _timer는 침묵 타이머(_resetTimer), _clock은 Timer.periodic(_startClock)
  Timer? _timer; // 5초·10초 침묵 타이머
  Timer? _clock; // 통화 시간
  // [비동기] [수업:8장 실시간통신] StreamSubscription: 통화방 문서·메시지 목록 구독. dispose에서 cancel
  StreamSubscription<CallRoom>? _callSub;
  StreamSubscription<List<CallMessage>>? _msgSub;

  // 장면 05 신청서 실시간 패널 (학생 폰만)
  // [상태관리] [흐름:신청서작성 1] 신청서 상태 + 구독(StreamSubscription, dispose에서 cancel)
  ApplicationForm? _form;
  StreamSubscription<ApplicationForm>? _formSub;
  final Set<String> _formProcessed = {}; // 같은 메시지를 두 번 처리하지 않게

  // 상대 메시지 수신·재생 (B 방식)
  // [상태관리] _seeded: 입장 때 기존 메시지를 한 번 표시했는가 / _played: 이미 재생(또는 무시)한 메시지 id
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

  // [수업:2장 Dart] getter로만 공개 → 화면은 읽기만 한다.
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
  // [AI] 번역 방향과 음성 인식 언어를 role로 정한다.
  String get _myLang => role == 'student' ? 'en' : 'ko';
  String get _otherLang => role == 'student' ? 'ko' : 'en';
  String get _myLocaleId => role == 'student' ? 'en_US' : 'ko_KR';

  AppStrings get _strings => AppStrings(_locale);

  // ───────── 시작: 통화방·메시지 구독 (10장 32쪽 snapshots) ─────────

  /// [흐름:통역통화 3] [통신] [비동기] 통화방·메시지(학생은 신청서도) 실시간 구독 시작
  /// 이전 단계: _WaitingBody._accept() / _InquiryBodyState._startCall()의 Navigator.push(CallScreen) → ChangeNotifierProvider(create: ..start())
  /// 다음 단계: watchCall 콜백 _onRoom() [흐름:통역통화 4], watchMessages 콜백 _onMessages() [흐름:통역통화 7]
  /// [수업:8장 실시간통신] Firestore snapshots → Stream.listen → StreamSubscription 저장
  void start() {
    // [통신] [수업:8장 실시간통신] watchCall: calls/{callId} 문서 snapshots listen → 바뀔 때마다 _onRoom
    _callSub = _callRepo.watchCall(callId).listen(
      _onRoom,
      onError: (Object _) => _showError(_strings.callLoadFailed),
    );
    // [통신] [수업:8장 실시간통신] watchMessages: messages 컬렉션 snapshots listen → 바뀔 때마다 _onMessages
    _msgSub = _callRepo.watchMessages(callId).listen(
      _onMessages,
      onError: (Object _) => _showError(_strings.callLoadFailed),
    );
    // [흐름:신청서작성 1] [통신] 학생 폰만 신청서 문서를 구독 → FormLivePanel 갱신
    if (role == 'student') {
      _formSub = _formRepo.watchForm(callId).listen(
        (form) {
          // [비동기] dispose된 뒤 도착한 데이터는 무시
          if (_disposed) return;
          _form = form;
          // [상태관리] 신청서 패널 재빌드 알림
          notifyListeners();
        },
        onError: (Object _) {}, // 패널 실패는 통역 흐름을 막지 않는다
      );
    }
  }

  /// [흐름:통역통화 4] [흐름:통역통화 8] [통신] 통화방 문서가 바뀔 때마다 호출되는 listen 콜백
  /// 이전 단계: start()의 watchCall listen (상대 폰의 accept·setTurn·end도 여기로 들어옴)
  /// 다음 단계: 'ended' → _endLocal() [흐름:통역통화 8] / 첫 'talking' → _startClock()·_playIntro() / 그 외 → _checkMyTurn() [흐름:통역통화 5]
  void _onRoom(CallRoom room) {
    // [비동기] dispose된 뒤 도착한 snapshot은 무시
    if (_disposed) return;
    _room = room;
    // [흐름:통역통화 8] 어느 쪽이든 end() → status 'ended' → 양쪽 폰이 여기서 종료 처리
    if (room.status == 'ended') {
      _endLocal();
      // [상태관리] 종료 알림 → _CallBodyState._onVmChanged()가 요약/대기 화면으로 이동
      notifyListeners();
      return;
    }
    // turn이 나로 바뀌는 순간 새 차례가 시작된다
    if (room.turn == role && _lastTurn != role) _myTurnUsed = false;
    _lastTurn = room.turn;

    // [흐름:통역통화 4] 담당자가 받아 'talking'이 된 첫 순간: 통화 시간 시작 + 안내 음성
    if (room.status == 'talking' && _state == CallState.connecting) {
      _startClock();
      _playIntro(); // 안내 음성이 끝난 뒤 차례 확인
      return;
    }
    // [흐름:통역통화 4] 그 외 변경(turn 변경 등): 내 차례인지 확인 → [흐름:통역통화 5]
    _checkMyTurn();
    // [상태관리] 통화방 변경 알림
    notifyListeners();
  }

  /// [흐름:통역통화 7] [통신] 메시지 목록이 바뀔 때마다 호출되는 listen 콜백
  /// 이전 단계: 상대 폰 _finishTurn()의 CallRepository.sendMessage [흐름:통역통화 6]
  /// 다음 단계: 상대 메시지를 _queue에 넣고 _drainQueue() 재생
  void _onMessages(List<CallMessage> list) {
    // [비동기] dispose된 뒤 도착한 snapshot은 무시
    if (_disposed) return;
    // [상태관리] 자막 목록 교체
    _messages = list;
    if (!_seeded) {
      // ★ 입장 시점의 기존 메시지는 재생하지 않음
      _played.addAll(list.map((m) => m.id));
      _formProcessed.addAll(list.map((m) => m.id));
      _seeded = true;
      // [상태관리] 기존 메시지 표시 알림
      notifyListeners();
      return;
    }
    // [흐름:통역통화 7] 상대가 보낸 새 메시지만 재생 대기열에 넣는다 (내 메시지는 재생하지 않음)
    for (final m in list) {
      if (m.speaker != role && !_played.contains(m.id)) {
        _played.add(m.id);
        _queue.add(m);
      }
    }
    // [상태관리] 새 자막 표시 알림
    notifyListeners();
    // [흐름:통역통화 7] 대기열 재생 시작 (이미 재생 중이면 _drainQueue가 무시)
    _drainQueue();
  }

  /// [흐름:통역통화 4] [흐름:통역통화 5] 듣기 시작 조건 확인
  /// 호출하는 곳: _onRoom(), _playIntro(), _drainQueue(), _finishTurn() 실패, _onNoSpeech(), toggleMute()
  /// 다음 단계: _startListening() [흐름:통역통화 5]
  /// 내 차례이고, 대기 중이고, 음소거가 아니고, 이번 차례에 아직 말하지 않았으면 듣기 시작
  void _checkMyTurn() {
    if (!_introDone || _muted || _myTurnUsed) return;
    if (_room?.turn != role) return;
    if (_state != CallState.waitingOther) return;
    _startListening();
  }

  // ───────── 연결 안내 음성 (P4) ─────────

  /// [흐름:통역통화 4] [AI] [비동기] 연결 안내 음성을 내 언어로 재생한 뒤 첫 차례를 시작한다.
  /// 이전 단계: _onRoom()의 첫 'talking' → 다음 단계: _checkMyTurn() [흐름:통역통화 5], _drainQueue() [흐름:통역통화 7]
  Future<void> _playIntro() async {
    // [상태관리] 안내 음성 중 상태로 바꾼다.
    _state = CallState.playing; // 안내 음성 중에는 듣지 않음
    _introPlaying = true;
    // [상태관리] 안내 음성 표시 알림
    notifyListeners();
    try {
      // [AI] [비동기] VoiceRepository.speak: Api면 AI 음성(VoiceService), Demo면 글자 수만큼 대기. 재생이 끝날 때까지 기다린다.
      await _voice.speak(AppStrings(_myLang).callIntro, lang: _myLang);
    } catch (_) {
      // 안내 음성 실패는 통화를 막지 않는다
    }
    _introPlaying = false;
    _introDone = true;
    // [비동기] await 뒤에는 dispose·종료 여부를 다시 확인
    if (_disposed || _state == CallState.ended) return;
    // 첫 차례: turn 'student'로 만들어졌으므로 학생이 먼저 말하고, 담당자는 상대방 차례
    _state = CallState.waitingOther;
    // [상태관리] 대기 상태 알림
    notifyListeners();
    // [흐름:통역통화 5] 내 차례면 듣기 시작 / [흐름:통역통화 7] 기다리던 상대 메시지 재생
    _checkMyTurn();
    _drainQueue();
  }

  // ───────── 상대 메시지 재생 → turn 변경 ─────────

  /// [흐름:통역통화 7] [AI] [통신] [비동기] 재생 대기열의 상대 메시지를 하나씩 재생하고 turn을 내 쪽으로 바꾼다.
  /// 이전 단계: _onMessages() / _playIntro()
  /// 다음 단계: _speak() → CallRepository.setTurn(callId, role) → _checkMyTurn() [흐름:통역통화 5]
  Future<void> _drainQueue() async {
    // [비동기] 이미 재생 중이거나 안내 음성 전이면 중복 실행 차단
    if (_draining || !_introDone || _disposed) return;
    if (_state != CallState.waitingOther) return; // 내가 듣기·번역·재생 중이면 나중에
    // [비동기] 재생 중 표시 (finally에서 해제)
    _draining = true;
    try {
      while (_queue.isNotEmpty) {
        final m = _queue.removeAt(0);
        // [상태관리] 재생 중 상태로 바꾸고 알림
        _state = CallState.playing;
        notifyListeners();
        // [흐름:신청서작성 1] 학생 폰: 담당자 발화로 신청서 칸 채우기
        _updateForm(m.id, m.speaker, m.original, m.translated); // 담당자 발화는 학생 폰이 재생할 때
        // [AI] [비동기] 번역문을 내 언어 음성으로 재생, 끝날 때까지 대기
        await _speak(m.translated, _myLang);
        // [비동기] 재생 중 종료되면 멈춘다.
        if (_disposed || _state == CallState.ended) return;
        // ★ turn을 바꾸는 유일한 곳: 재생을 끝낸 폰이 turn을 자기로 (기획서 차례 규칙)
        try {
          // [통신] [비동기] calls 문서의 turn = 내 role → 양쪽 _onRoom()이 다시 실행됨
          await _callRepo.setTurn(callId, role);
        } catch (_) {
          // [비동기] turn 변경 실패 문구
          _error = _strings.turnChangeFailed;
        }
        if (_disposed || _state == CallState.ended) return;
      }
      // [상태관리] 대기열을 다 비우면 대기 상태
      _state = CallState.waitingOther;
    } finally {
      // [비동기] finally: 재생 중 표시 해제 (중간 return에도 실행)
      _draining = false;
    }
    if (_disposed) return;
    // [상태관리] 대기 상태 알림
    notifyListeners();
    _checkMyTurn(); // setTurn snapshot이 재생 중에 먼저 왔어도 여기서 듣기 시작
  }

  // ───────── 듣기·침묵 감지 (9장 26~28쪽 확장) ─────────

  /// [흐름:통역통화 5] [비동기] [수업:8장 실시간통신] 음성 인식(SpeechService) 시작
  /// 이전 단계: _checkMyTurn()
  /// 다음 단계: 인식 콜백 _onText()·_onStatus(), 10초 무응답 Timer → _onNoSpeech()
  /// prepare()를 기다린 뒤 음소거·대기 상태·내 차례를 다시 확인한다 (기다리는 사이 바뀔 수 있어서)
  Future<void> _startListening() async {
    if (_disposed) return;
    // 9장 26쪽: 준비가 안 되면(권한 거부 등) 듣지 않음
    // [비동기] 음성 인식 준비(권한·엔진)를 기다린다.
    if (!await _speech.prepare()) {
      _showError(_strings.speechUnavailable);
      return;
    }
    // [비동기] 준비를 기다리는 사이 종료됐으면 멈춘다.
    if (_disposed || _state == CallState.ended) return;
    // [비동기] 준비를 기다리는 사이 음소거됐거나, 상대 메시지 재생·다른 듣기가 먼저 시작됐거나(대기 상태가 아님),
    // 차례가 상대로 넘어갔으면 듣지 않는다. 조건이 다시 맞으면 _checkMyTurn()이 다시 부른다.
    if (_muted || _state != CallState.waitingOther || _room?.turn != role) return;
    // [상태관리] 듣는 중으로 바꾸고 문장 초기화
    _state = CallState.listening;
    _confirmedText = '';
    _currentText = '';
    // [상태관리] 듣는 중 표시 알림
    notifyListeners();
    // [비동기] 10초 무응답 Timer 시작 → 만료되면 _onNoSpeech
    _resetTimer(_noSpeech, _onNoSpeech); // 시작할 때도 타이머
    // [수업:8장 실시간통신] 인식 시작: 결과는 _onText, 상태 변화는 _onStatus 콜백으로 계속 들어온다.
    await _speech.start(onText: _onText, onStatus: _onStatus, localeId: _myLocaleId);
  }

  /// [흐름:통역통화 5] [수업:8장 실시간통신] 음성 인식 결과 콜백 (부분 결과가 계속 들어온다)
  /// 이전 단계: _startListening()의 _speech.start(onText: _onText)
  /// 다음 단계: 5초 동안 새 단어가 없으면 Timer → _finishTurn() [흐름:통역통화 6]
  void _onText(String words, bool isFinal) {
    if (_disposed || _state != CallState.listening) return; // 늦게 도착한 결과 무시 (9장 38쪽)
    // [강의 밖] 빈 결과는 무시. 이유: 다시 듣기 직후 빈 문장이 오면 10초 무응답 타이머가 5초 타이머로 바뀌어 빈 문장을 번역함
    if (words.isEmpty) return;
    // [상태관리] 확정 문장 + 최신 인식 문장으로 교체
    _currentText = '$_confirmedText $words'.trim();
    _error = null;
    // [상태관리] 인식 문장 표시 알림
    notifyListeners();
    // [비동기] 침묵 Timer를 5초로 다시 건다.
    _resetTimer(_silence, _finishTurn); // 새 단어가 오면 5초 다시 시작
  }

  /// [흐름:통역통화 5] [수업:8장 실시간통신] 음성 인식 상태 콜백. 'done'이면 지금까지 문장을 확정하고 다시 듣기
  void _onStatus(String status) {
    if (_disposed) return;
    // 안드로이드는 2~3초 침묵에도 스스로 듣기를 끝냄 → 우리 기준(5초) 전이면 다시 듣기
    if (status == 'done' && _state == CallState.listening) {
      _confirmedText = _currentText;
      // [수업:8장 실시간통신] 다시 듣기 (같은 콜백 연결)
      _speech.start(onText: _onText, onStatus: _onStatus, localeId: _myLocaleId);
    }
  }

  /// [흐름:통역통화 6] [AI] [통신] [비동기] 5초 침묵 → 번역 → 메시지 전송 → 상대 차례 대기(waitingOther)
  /// 이전 단계: _onText()가 건 5초 Timer 만료
  /// 다음 단계: 상대 폰 _onMessages() → _drainQueue() [흐름:통역통화 7]
  Future<void> _finishTurn() async {
    // [비동기] 듣는 중이 아니면 무시 (중복 실행 차단)
    if (_state != CallState.listening) return;
    _state = CallState.translating; // ★ 상태를 먼저 바꾸고
    // [상태관리] 번역 중 표시 알림
    notifyListeners();
    // [비동기] 음성 인식 정지를 기다린다.
    await _speech.stop(); //            그다음 stop → _onStatus가 다시 듣지 않음
    final original = _currentText;
    try {
      // [AI] [비동기] TranslationRepository.translate: Api면 AiTextService(생성형 AI), Demo면 대체 번역
      final translated = await _translation.translate(original, from: _myLang, to: _otherLang);
      if (_disposed || _state != CallState.translating) return; // 번역 중 종료
      // 10장 30쪽: messages에 add → 상대 폰이 snapshots로 받아 재생
      // [통신] [비동기] CallRepository.sendMessage → messages add, 새 문서 id 반환
      final messageId =
          await _callRepo.sendMessage(callId, speaker: role, original: original, translated: translated);
      if (_disposed || _state != CallState.translating) return;
      // [흐름:신청서작성 1] 학생 폰: 내 발화로 신청서 칸 채우기
      _updateForm(messageId, role, original, translated); // await 없이: 패널 실패가 차례를 막지 않게
      // [흐름:통역통화 6] 이번 차례 사용 완료 → waitingOther (turn은 상대가 재생을 마친 뒤 바뀜)
      _myTurnUsed = true;
      _currentText = '';
      _state = CallState.waitingOther;
    } catch (e) {
      // [AI] [비동기] 실패: 번역 중 종료가 아니면 AI 오류 문구(_aiError)로 바꾼다.
      if (_disposed || _state != CallState.translating) return;
      _error = _aiError(e, _strings.translateFailed);
      _state = CallState.waitingOther;
      _checkMyTurn(); // 실패하면 내 차례 유지(_myTurnUsed false), 다시 말하기 (음소거면 대기)
    } finally {
      // [상태관리] [비동기] finally: _disposed가 아니면 notifyListeners
      if (!_disposed) notifyListeners();
    }
  }

  /// [흐름:신청서작성 1] [통신] [비동기]
  /// 이전 단계: _finishTurn()(내 발화) / _drainQueue()(상대 발화)
  /// 다음 단계: FormRepository.updateFromMessage(DemoFormRepository → CloudCallService.updateForm) → watchForm 스트림 → _formSub listen → FormLivePanel
  /// 장면 05: 발화에서 신청서 칸 채우기. 학생 폰에서만, 같은 메시지는 한 번만
  Future<void> _updateForm(String messageId, String speaker, String original, String translated) async {
    if (role != 'student' || _formProcessed.contains(messageId)) return;
    // 처리한 메시지 id 기록
    _formProcessed.add(messageId);
    try {
      // [통신] [비동기] 신청서 칸 갱신을 기다린다 (실패는 무시)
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

  /// [흐름:통역통화 7] [AI] [비동기] VoiceRepository.speak로 번역문을 재생한다.
  /// 재생 실패는 오류 문구만 보여주고 자막(번역문)은 유지한다.
  Future<void> _speak(String text, String lang) async {
    try {
      // [AI] [비동기] 재생이 끝날 때까지 기다린다.
      await _voice.speak(text, lang: lang);
    } catch (e) {
      // [AI] 재생 실패 문구
      if (!_disposed) _error = _aiError(e, _strings.voiceFailed);
    }
  }

  /// [AI] [통신] [수업:5장 생성형AI] [수업:6장 비동기HTTP]
  /// AI 호출 오류 문구 (기존 AssistantViewModel과 같은 분기, 6장 상태 코드):
  /// 401 키 오류 / 429 사용량 초과 / 시간 초과 / 그 밖은 원래 문구
  String _aiError(Object e, String fallback) {
    if (e is TimeoutException) return _strings.aiTimeout;
    if (e is AiApiException) {
      // [강의 밖] 오류 종류(kind)별 문구: 키 없음 / 키 값 오류 / 사용 제한 키 / 사용량 초과 / 모델 이름
      if (e.kind == 'noKey') return _strings.aiNoKey;
      if (e.kind == 'invalidKey') return _strings.aiKeyInvalid;
      if (e.kind == 'blocked') return _strings.aiKeyBlocked;
      if (e.kind == 'quota') return _strings.aiBusy;
      if (e.kind == 'model') return _strings.aiModelNotFound;
    }
    return fallback;
  }

  /// [흐름:통역통화 5] [AI] [비동기] 10초 무응답 → '다시 말해 주세요' 안내 → 다시 듣기
  /// 이전 단계: _startListening()의 _resetTimer(_noSpeech, _onNoSpeech) 만료
  /// 다음 단계: _checkMyTurn() → _startListening()
  Future<void> _onNoSpeech() async {
    // [비동기] 이미 말을 시작했거나 듣는 중이 아니면 무시
    if (_state != CallState.listening || _currentText.isNotEmpty) return;
    _state = CallState.playing; // 안내 음성 재생 중에는 듣지 않음 (_onStatus가 다시 듣지 않음)
    _error = _strings.pleaseSayAgain; // 시나리오 04: 화면에는 앱 언어로 표시
    // [상태관리] 안내 문구 표시 알림
    notifyListeners();
    // [비동기] 음성 인식 정지를 기다린다.
    await _speech.stop();
    if (_disposed || _state != CallState.playing) return;
    // [강의 밖] 음성은 말하는 사람의 언어로 재생 (학생 en / 담당자 ko)
    try {
      // [AI] [비동기] 안내 음성 재생을 기다린다.
      await _voice.speak(AppStrings(_myLang).pleaseSayAgain, lang: _myLang);
    } catch (_) {
      // 안내 음성 실패는 무시하고 화면 문구만 둔다
    }
    if (_disposed || _state != CallState.playing) return; // 재생 중 종료·음소거
    _state = CallState.waitingOther;
    // [상태관리] 대기 상태 알림
    notifyListeners();
    _checkMyTurn(); // 재생이 끝난 뒤 다시 듣기 (음소거면 대기)
  }

  /// [비동기] [수업:8장 실시간통신] 침묵 Timer 하나를 다시 건다.
  /// 호출하는 곳: _startListening()(10초 → _onNoSpeech), _onText()(5초 → _finishTurn)
  void _resetTimer(Duration duration, void Function() onTimeout) {
    // [비동기] 이전 Timer 취소
    _timer?.cancel();
    // [비동기] duration 뒤 onTimeout을 한 번 실행하는 Timer
    _timer = Timer(duration, onTimeout);
  }

  // ───────── 화면에서 쓰는 메서드 ─────────

  /// [상태관리] CallScreen 음소거 버튼(onPressed: vm.toggleMute)에서 호출
  /// 음소거: 내 차례여도 듣지 않는다. 해제 시 내 차례면 듣기 시작
  void toggleMute() {
    if (_state == CallState.ended) return;
    _muted = !_muted;
    if (_muted && _state == CallState.listening) {
      // [비동기] 침묵 Timer 취소
      _timer?.cancel();
      _state = CallState.waitingOther; // 상태를 먼저 바꾸고 stop → _onStatus가 다시 듣지 않음
      _currentText = '';
      // [수업:8장 실시간통신] 음성 인식 정지
      _speech.stop();
    }
    // [상태관리] 음소거 상태 알림
    notifyListeners();
    // [흐름:통역통화 5] 음소거 해제 시 내 차례면 다시 듣기
    if (!_muted) _checkMyTurn();
  }

  /// [흐름:통역통화 8] [통신] [비동기] CallScreen [종료] 버튼(onPressed: vm.end)에서 호출
  /// 이전 단계: 사용자 [종료] 탭
  /// 다음 단계: CallRepository.end(status 'ended') → 양쪽 _onRoom() → _endLocal() → _CallBodyState._onVmChanged()
  /// [종료]: status 'ended' → 양쪽 폰이 watchCall로 종료를 받는다
  Future<void> end() async {
    // [비동기] 중복 종료 요청 차단
    if (_isEnding || _state == CallState.ended || _disposed) return;
    _isEnding = true;
    _error = null;
    // [상태관리] 종료 처리 중 알림 (버튼 비활성)
    notifyListeners();
    try {
      // [통신] [비동기] calls 문서 status = 'ended' 저장을 기다린다.
      await _callRepo.end(callId);
    } catch (_) {
      // [비동기] 실패: 종료 실패 문구
      _error = _strings.callEndFailed;
    } finally {
      // [비동기] finally: 종료 처리 중 해제
      _isEnding = false;
      // [상태관리] _disposed가 아니면 notifyListeners
      if (!_disposed) notifyListeners();
    }
  }

  // ───────── 내부 정리 ─────────

  // [흐름:통역통화 4] [비동기] [수업:8장 실시간통신] _onRoom()의 첫 'talking'에서 호출
  // [수업:8장 실시간통신] 통화 시간: Timer.periodic 1초, dispose에서 cancel (8장 "Polling: 타이머를 보관하고 중단하기": _clock에 보관 → cancel)
  void _startClock() {
    // [비동기] 이미 돌고 있는 시계가 있으면 먼저 취소
    _clock?.cancel();
    // [수업:8장 실시간통신] Timer.periodic: 1초마다 _seconds++ → 통화 시간 표시 (8장 "Polling의 도구: Duration과 Timer.periodic")
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      // [비동기] dispose 뒤에는 증가하지 않음
      if (_disposed) return;
      _seconds++;
      // [상태관리] 통화 시간 표시 알림 (1초마다)
      notifyListeners();
    });
  }

  /// [흐름:통역통화 8] 종료 상태로 바꾸고 타이머·대기열·음성 인식·음성 재생을 모두 멈춘다.
  /// 이전 단계: _onRoom()의 status 'ended'
  /// 다음 단계: _onRoom()의 notifyListeners → _CallBodyState._onVmChanged() (학생 _openSummary() / 담당자 _returnToWaiting())
  void _endLocal() {
    _state = CallState.ended; // 상태를 먼저 바꾸고 stop
    // [비동기] 침묵 Timer·통화 시간 Timer 취소
    _timer?.cancel();
    _clock?.cancel();
    _queue.clear();
    _currentText = '';
    // 음성 인식·음성 재생 정지
    _speech.stop();
    _voice.stop();
  }

  /// [비동기] Stream onError 등에서 오류 문구를 표시한다.
  void _showError(String message) {
    if (_disposed) return;
    _error = message;
    // [상태관리] 오류 문구 표시 알림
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

  // [수업:4장 상태관리] dispose: 화면을 나가면 ChangeNotifierProvider가 호출 → 모든 자원 해제
  @override
  void dispose() {
    final wasEnded = _state == CallState.ended;
    // [비동기] 이후 콜백·notifyListeners 차단
    _disposed = true;
    // [비동기] [수업:8장 실시간통신] Timer 2개 cancel
    _timer?.cancel();
    _clock?.cancel();
    // [비동기] [수업:8장 실시간통신] StreamSubscription 3개 cancel → Firestore 실시간 구독 해제
    _callSub?.cancel();
    _msgSub?.cancel();
    _formSub?.cancel();
    // 음성 인식·음성 재생 정지
    _speech.stop();
    _voice.stop();
    if (!wasEnded) _endSilently(); // await 없이 호출
    super.dispose();
  }
}
