// ===== [구조] call_view_model.dart =====
// 역할: 한 폰의 AI 통역 통화 상태 기계(state machine). 학생 폰과 담당자 폰이 같은 클래스를 role만 바꿔 쓴다.
//       통화방·발화 Stream 구독 → 안내 음성 → 내 차례 판단 → 음성 인식 → AI 번역 → 발화 저장
//       → (상대 발화) AI 음성 재생 → 재생 확인(acknowledge)으로 차례 넘김 → 종료까지 모두 여기서 관리한다.
// 계층: ViewModel (extends ChangeNotifier. 위젯·Navigator를 쓰지 않는다)
// 누가 나를 쓰나: screens/call_screen.dart CallScreen
//   - ChangeNotifierProvider(create: (context) => CallViewModel(...)..start())로 만든다 → 화면이 닫히면 dispose()
//   - _CallBodyState가 context.watch<CallViewModel>()로 그리고, addListener(_onVmChanged)로 ended를 감지해 화면 이동
// 내가 쓰는 것: CallRepository(watchCall, watchMessages, markReady, sendMessage, acknowledge, sendSegment, ackSegment, finishTurn, end),
//   TranslationRepository(translate), VoiceRepository(speak, stop),
//   FormRepository(watchForm, watchAnalysis, updateFromMessage, analyzeConversation, previewFromSpeech),
//   SttRepository(prepare, start, stop — CAIN_STT=live), NoticeRepository(latest), SpeechService(prepare, start, stop),
//   PlaybackQueue(playback_queue.dart), SegmentGuard(segment_guard.dart),
//   CallRoom, CallMessage, ApplicationForm, AnalysisResult, Notice, SttEvent, AppStrings, AiApiException
// 관련 흐름: [흐름:통역통화 3] [흐름:통역통화 4] [흐름:통역통화 5] [흐름:통역통화 6] [흐름:통역통화 7] [흐름:통역통화 8] [흐름:신청서작성 1]
// 수업 개념: [수업:4장 상태관리] [수업:5장 생성형AI] [수업:6장 비동기HTTP] [수업:7장 Provider MVVM] [수업:8장 실시간통신] [수업:9장 장치연결] [수업:10장 Firebase]
//   실제 강의 쪽: 7장 22·29쪽(private 상태·_disposed), 8장 5~6쪽(Timer.periodic), 8장 12~14쪽(listen·cancel),
//   9장 26~30·32쪽(음성 인식 initialize·listen·onStatus·늦은 콜백 보호), 10장 32쪽(snapshots 실시간 구독)
//
// ★ 시험 포인트 요약
//  1. CallState 7개: connecting(통화방 대기) / ready(내 차례, [말하기 시작] 가능) / listening(음성 인식 중)
//     / translating(번역·저장 중) / waitingOther(상대 차례·대기) / playing(안내·상대 번역문 재생) / ended(종료)
//  2. 상태 흐름: connecting → playing(안내) → waitingOther → ready → listening → translating → waitingOther
//     → (상대가 말하면) playing → waitingOther/ready … → ended
//  3. 차례 규칙: Firestore calls/{callId}.turn이 기준. turn을 바꾸는 곳은 _drainQueue()의 재생 확인 하나뿐 (device: acknowledge, live: 마지막 문장의 ackSegment — _handOff는 그 재시도)
//     (상대 음성 재생을 마친 폰이 트랜잭션으로 turn을 자기로 바꾼다). pendingMessageId가 남아 있으면 아무도 말 못 한다.
//  4. 말하기: startSpeaking() → _startListening() → _onText()(새 단어마다 5초 타이머 재시작)
//     → [전송] finishSpeaking() 또는 5초 침묵 → _finishTurn() → _sendCurrent()(translate → sendMessage)
//     CAIN_STT=live(시연): _onLiveEvent(segment) → SegmentGuard.accept → _enqueueSegment → _pumpSegments(translate → sendSegment)
//     → [말 끝내기] finishSpeaking() 또는 3초 침묵 → _endLiveTurn() → finishTurn
//  5. 처음부터 10초 동안 말이 없으면 _onNoSpeech() → 듣기 중단 + [다시 시도]
//  6. 실패 처리: _fail(error, 문구, 다시 할 함수) → _error + _retryAction 저장 → 화면 [다시 시도] → retry()
//  7. 수명: dispose()에서 _disposed = true, Timer·StreamSubscription cancel, 음성 중지, 끝나지 않은 통화는 _endSilently()
//  8. 언어: 학생 _myLang = 'en'(음성 인식 en_US) → 한국어로 번역 / 담당자 'ko'(ko_KR) → 영어로 번역
import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import '../app_strings.dart';
import '../models/analysis_result.dart';
import '../models/application_form.dart';
import '../models/call_message.dart';
import '../models/call_room.dart';
import '../models/notice.dart';
import '../models/stt_event.dart';
import '../repositories/call_repository.dart';
import '../repositories/form_repository.dart';
import '../repositories/notice_repository.dart';
import '../repositories/stt_repository.dart';
import '../repositories/translation_repository.dart';
import '../repositories/voice_repository.dart';
import '../services/ai_text_service.dart';
import '../services/speech_service.dart';
import 'playback_queue.dart';
import 'segment_guard.dart';

/// [상태관리] 통화 화면이 보는 상태 하나. 화면(call_screen.dart)은 이 값만 보고 문구(_stateLabel)와 버튼을 고른다.
/// [수업:2장 Dart] enum: 정해진 값 중 하나만 가질 수 있는 타입
/// [시험:Q15] CallState 7개: connecting, ready, listening, translating, waitingOther, playing, ended
enum CallState {
  connecting, // 통화방 연결 대기 (처음 값)
  ready, // 내 차례: [말하기 시작] 버튼 활성화 (_checkMyTurn()만 이 상태로 바꾼다)
  listening, // 음성 인식 중: 자막(_currentText)이 실시간으로 바뀐다
  translating, // AI 번역 + Firestore 저장 중
  waitingOther, // 상대 차례이거나, 다음 동작을 기다리는 중
  playing, // 안내 음성 또는 상대 번역문을 AI 음성으로 재생 중
  ended // 통화 종료 → 화면이 요약(학생) / 대기 화면(담당자)으로 이동
}

/// [구조] [상태관리] [수업:7장 Provider MVVM] CallScreen 수명 ViewModel (학생·담당자 공용, role로 구분)
class CallViewModel extends ChangeNotifier {
  // [수업:7장 Provider MVVM] Repository는 생성자로 받는다 (CallScreen이 context.read<T>()로 꺼내 넘김)
  //   → 타입이 abstract라 Api/Demo 구현이 바뀌어도 이 클래스 코드는 그대로다 (구현 교체)
  final CallRepository _callRepo;
  final TranslationRepository _translation;
  final VoiceRepository _voice;
  final FormRepository _formRepo;
  final String callId; // Firestore calls/{callId} 문서 id (생성자로 전달받음)
  final String role; // 'student' | 'staff' — 내 역할. turn과 비교해 내 차례인지 판단
  final String _locale; // 오류 문구 언어 (학생 'en', 담당자 'ko')

  // [통신] 음성 인식 Service (9장 15쪽: 장치 호출은 Service). 테스트에서는 가짜를 넣을 수 있게 선택 인자
  final SpeechService _speech;

  // [흐름:통역통화 5] CAIN_STT=live면 Gemini Live 연속 받아쓰기(문장 단위 전송). null이면 기존 SpeechService(device) 경로
  final SttRepository? _stt;

  // [흐름:요구사항분석 1] CAIN_FORM=api(kAiForm)면 true: 키워드 규칙 대신 AI 대화 분석, 양쪽 폰이 신청서·분석을 구독
  final bool _aiForm;

  // [시연 고정] [흐름:시연대본 5] CAIN_SCRIPT=auto: 버튼 문구가 [다음 대사]. autoAdvance가 있으면 내 차례가 온 뒤 그 시간이 지나면 저절로 진행
  final bool scriptAuto;
  final Duration? autoAdvance;
  Timer? _autoTimer;

  CallViewModel({
    required CallRepository callRepo,
    required TranslationRepository translation,
    required VoiceRepository voice,
    required FormRepository formRepo,
    required this.callId,
    required this.role,
    required String locale,
    SpeechService? speech,
    SttRepository? stt,
    bool aiForm = false,
    this.scriptAuto = false,
    this.autoAdvance,
    NoticeRepository? notices,
    Future<bool> Function(String translated)? closesCall,
  })  : _callRepo = callRepo,
        _notices = notices,
        _closesCall = closesCall,
        _stt = stt,
        _aiForm = aiForm,
        _translation = translation,
        _voice = voice,
        _formRepo = formRepo,
        _locale = locale,
        _speech = speech ?? SpeechService();

  // [비동기] 시간 상수 (시험 단답형): 5초 침묵 → 자동 전송 / 10초 무응답 → 듣기 중단 (3초 _turnSilence는 아래 문장 단위 전송 부분)
  // [시험:Q22] _silence 5초(폰 음성 인식 침묵 → 자동 전송), _noSpeech 10초(처음부터 말 없음). _turnSilence 3초는 아래
  static const _silence = Duration(seconds: 5); // 말하다가 멈춘 경우
  static const _noSpeech = Duration(seconds: 10); // 처음부터 아무 말도 없는 경우

  // ===== [상태관리] private 상태 변수 (7장 22쪽: 밖에서는 getter로만 읽는다) =====
  CallState _state = CallState.connecting; // 현재 상태 (처음은 connecting)
  CallRoom? _room; // 최신 통화방 문서 (status, turn, pendingMessageId, studentReady·staffReady 등)
  // [시험:Q18] 대화 말풍선 목록 _messages (List<CallMessage>, getter messages). _onMessages가 sequence 순으로 갱신
  List<CallMessage> _messages = []; // 말풍선 목록 (sequence 순 정렬)
  // [시험:Q17] 지금 말하는 중인 자막 _currentText (getter currentText). _onText·_onLiveEvent(interim)가 바꾼다
  String _currentText = ''; // 지금 인식 중인 문장 (자막)
  String _confirmedText = ''; // 안드로이드가 듣기를 끊었다가 다시 시작할 때 앞부분을 보관
  String? _error; // 화면에 보여 줄 오류 문구
  int _seconds = 0; // 통화 시간(초). 신청서 칸의 filledAt에도 쓴다
  bool _muted = false; // 음소거 중이면 내 차례가 와도 ready가 되지 않는다
  bool _introPlaying = false; // 안내 음성 재생 중
  bool _introDone = false; // 안내 + 마이크 준비 + markReady까지 끝남
  bool _isEnding = false; // end() 처리 중 (중복 종료 방지)
  // [비동기] dispose 뒤 notifyListeners·상태 변경을 막는 플래그 (7장 29쪽)
  bool _disposed = false;
  // [비동기] [수업:8장 실시간통신] 타이머 (8장 5~6쪽: Timer, Timer.periodic, cancel)
  // [시험:Q48] dispose에서 cancel하는 Timer: _timer, _clock, _listenRestart (+ 위 _autoTimer)
  // _timer: 5초·10초 침묵(device) 그리고 3초 _turnSilence(CAIN_STT=live)가 같이 쓰는 타이머 (아래 꼬리 주석 보충)
  Timer? _timer; // 5초·10초 침묵 타이머
  Timer? _clock; // 통화 시간
  Timer? _listenRestart; // 안드로이드가 듣기를 먼저 끝냈을 때 0.5초 뒤 다시 듣기
  // [비동기] [수업:8장 실시간통신] Stream 구독 (8장 12~14쪽). dispose에서 cancel한다
  // [시험:Q24][시험:Q48] StreamSubscription: _callSub, _msgSub, _formSub, _analysisSub (받아쓰기 _sttSub는 _stopLive에서)
  StreamSubscription<CallRoom>? _callSub; // 통화방 문서
  StreamSubscription<List<CallMessage>>? _msgSub; // 발화 목록

  // [흐름:신청서작성 1] 양쪽 폰: 통화 중 실시간으로 채워지는 신청서 (FormOverlayView가 그린다)
  ApplicationForm? _form;
  StreamSubscription<ApplicationForm>? _formSub;
  final Set<String> _formProcessed = {}; // 같은 메시지를 두 번 처리하지 않게

  // [흐름:요구사항분석 1] AI 대화 분석 (CAIN_FORM=api일 때만). 확정 문장이 올 때마다 디바운스 없이 바로 분석한다
  AnalysisResult? _analysis; // analysis/current 최신 값 ('찾은 서류' 카드)
  StreamSubscription<AnalysisResult>? _analysisSub;
  bool _analysisRunning = false; // 분석 중에 새 발화가 오면 끝난 뒤 한 번 더
  bool _analysisAgain = false;

  // [흐름:요구사항분석 0] 말하는 도중 미리 보기 (양쪽 폰): 중간 결과 → FormRepository.previewFromSpeech → '확인 중' 칸
  String? _speechTurnId; // CAIN_STT=device: 이번에 말하는 발화 id (전송 때 같은 id를 쓴다). live는 _liveTurnId
  bool _previewing = false; // 미리 보기 저장 중 (겹치지 않게 하나씩)
  String? _previewText; // 저장을 기다리는 가장 최근 중간 결과 (그 사이 온 것은 마지막 것만)
  String? _previewTurn;

  // [상태관리] 통역을 막지 않는 상태 알림 (화면 상태 칸에 한 줄). _error와 달리 [다시 시도]가 없다
  String? _sttNotice; // 받아쓰기: 폰 음성 인식으로 전환 / 재연결 중
  String? _analysisError; // 분석 저장 실패
  String? _formNotice; // 신청서·분석 구독 또는 칸 갱신 실패

  bool _messagesReady = false; // 발화 목록을 한 번이라도 받았는지 (받기 전에는 차례 판단 안 함)
  bool _introAudioDone = false; // 안내 음성 자체는 끝남 ([다시 시도] 때 안내를 다시 틀지 않게)
  bool _retrying = false; // retry() 실행 중
  bool _startingListen = false; // 마이크 준비 중 (중복 시작 방지)
  // [강의 밖] 실패한 단계 함수를 저장했다가 [다시 시도]가 같은 함수를 다시 부른다
  Future<void> Function()? _retryAction;
  String? _pendingId; // 보내는 중인 발화 id (재시도해도 같은 id → 중복 저장 방지)
  String? _pendingTranslation; // 번역은 성공했는데 저장이 실패한 경우, 재시도 때 다시 번역하지 않게 보관
  final _messageRandom = Random.secure(); // 발화 id의 난수 부분

  bool _myTurnUsed = false; // 이번 내 차례에 이미 말했는지 (한 차례에 한 번만 말하기)
  String? _lastTurn; // 직전 turn 값 (turn이 나에게 새로 왔을 때 _myTurnUsed를 풀기 위해)

  // [흐름:통역통화 7] 상대 발화 재생 대기열: 음성이 겹치지 않게 하나씩, sequence 순서로 재생한다 (playback_queue.dart)
  // [시험:Q20][시험:Q45] 받는 쪽 중복 재생 방지: PlaybackQueue(sync·isPlayed·complete)
  final PlaybackQueue _queue = PlaybackQueue();

  // [흐름:통역통화 6] 문장 단위 전송 (CAIN_STT=live)
  // 말하는 동안 마이크·받아쓰기는 계속 켜져 있고, 확정 문장마다 [번역 → sendSegment]를 뒤에서 순서대로 처리한다
  // [시험:Q22] _turnSilence 3초: 실시간 받아쓰기에서 새 말이 없으면 차례 끝(_endLiveTurn)
  static const _turnSilence = Duration(seconds: 3); // 3초 넘게 새 말이 없으면 차례 끝
  StreamSubscription<SttEvent>? _sttSub;
  Completer<void>? _sttDone; // 받아쓰기 Stream이 끝나면(마지막 문장까지 받은 뒤) 완료
  String? _liveTurnId; // 이번 차례 id (문장들이 같은 값)
  int _segIndex = 0; // 이번 차례의 다음 문장 번호
  final List<_Segment> _segQueue = []; // 번역·전송을 기다리는 문장 (순서대로)
  bool _pumping = false; // _pumpSegments() 실행 중
  Completer<void>? _pumpIdle; // _pumpSegments()가 끝나면 완료 (차례 끝에서 기다림)
  String? _lastSentId; // 이번 차례에 마지막으로 보낸 문장 id
  bool _endingTurn = false; // _endLiveTurn() 실행 중
  bool _turnEndPending = false; // 차례를 끝내려는데 전송 실패한 문장이 남음 → [다시 시도] 뒤 끝낸다
  bool _handingOff = false; // 차례 넘김 재확인 중
  bool _draining = false; // _drainQueue() 실행 중
  // [흐름:통역통화 6] 확정 문장 거름망: 상대 폰 재생 소리(에코)·같은 문장 반복을 버린다 (segment_guard.dart)
  // [시험:Q20] 보내는 쪽 중복 전송 방지: SegmentGuard(accept·isEcho)
  final SegmentGuard _guard = SegmentGuard();

  // [흐름:요구사항분석 2] 말하는 도중 공지 이름(장학금 이름)이 들리면 '확인 중' 카드 (양식 공개 전, 내 화면만)
  final NoticeRepository? _notices;
  List<Notice>? _noticeList; // 처음 한 번만 읽는다
  String? _checkingNotice;
  // [흐름:통역통화 8] [시연 고정] 받은 번역문이 마지막 대사(endsCall)인지 (CAIN_SCRIPT일 때만). 맞으면 담당자 폰이 재생 뒤 통화를 끝낸다
  final Future<bool> Function(String translated)? _closesCall;

  // [자체 테스트 전용] [DIAG] 집계 (CAIN_MIC=file일 때만 로그): 처음 본 발화 문서 id, 직전 신청서 요약
  final Set<String> _diagDocs = {};
  String _diagFormLast = '';
  void _diagForm(ApplicationForm form) {
    if (!kFileMic) return;
    final calls = [for (final k in kCallFieldKeys) '$k=${form.fields[k]?.value ?? ''}${form.fields[k]?.provisional == true ? '(확인중)' : ''}'];
    final profile = kProfileFieldKeys.where((k) => form.fields[k]?.source == 'profile').length;
    final line = 'revealed=${form.revealed} profile=$profile/6 ${calls.join(' | ')}';
    if (line == _diagFormLast) return;
    _diagFormLast = line;
    diagLog('$role form $line');
  }

  // ===== [상태관리] getter: 화면은 이것만 읽는다 (private 상태는 바꿀 수 없음) =====
  CallState get state => _state;
  CallRoom? get room => _room;
  List<CallMessage> get messages => List.unmodifiable(_messages); // 밖에서 목록을 고치지 못하게
  String get currentText => _currentText;
  String? get error => _error;
  int get seconds => _seconds;
  bool get muted => _muted;
  bool get introPlaying => _introPlaying;
  bool get isEnding => _isEnding;
  ApplicationForm? get form => _form;
  AnalysisResult? get analysis => _analysis;
  // [흐름:요구사항분석 5] 찾은 서류 카드·원본 양식을 보여 줄지: form/current의 revealed (양쪽 폰이 같은 값을 구독)
  // 신청서를 아직 못 받았으면 숨긴다. CAIN_FORM=demo(키워드 규칙 패널)는 처음부터 보여 준다
  // [시험:Q27] formRevealed: watchForm으로 받은 form/current.revealed → 화면 _FormArea가 FormOverlayView를 그릴지 결정
  bool get formRevealed => !_aiForm || (_form?.revealed ?? false);
  // 양식 공개 전, 내가 말하는 중 들린 공지 이름 ('확인 중' 점선 카드). 공개되면 null
  String? get checkingNotice => formRevealed ? null : _checkingNotice;
  /// CAIN_STT=live(Gemini Live 연속 받아쓰기, 문장 단위 전송)인가
  bool get liveStt => _stt != null;
  /// CAIN_FORM=api(AI 대화 분석으로 신청서 채우기)인가
  bool get aiForm => _aiForm;
  /// 내가 말하는 언어 (학생 studentLang 기본 'en', 담당자 'ko'). 화면 문구 언어로도 쓴다
  String get myLanguage => _myLang;
  // [AI] [흐름:통역통화 4] 안내 음성 문장 (app_strings.dart callIntro, 내 언어로)
  String get introText => AppStrings(_myLang).callIntro;
  // [통신] fromCache: 서버가 아니라 폰 캐시에서 온 snapshot이면 오프라인으로 본다
  bool get online => _room != null && !_room!.fromCache;
  // 두 폰 모두 안내를 마치고 markReady 했는지 (studentReady && staffReady)
  bool get bothReady => _room?.bothReady == true;
  /// [다시 시도] 버튼을 보일지: 다시 할 함수(_retryAction)가 있고, 재시도·종료 중이 아닐 때
  bool get canRetry => _retryAction != null && !_retrying && !_isEnding;

  /// [상태관리] 화면 한 줄 알림: 받아쓰기 전환 · AI 분석 실패(키워드 규칙 대체, 양쪽 폰) · 분석/패널 저장 실패. 없으면 null
  String? get notice {
    final parts = [
      if (_sttNotice != null) _sttNotice!,
      if (_analysis?.source == 'rule') _strings.analysisRuleFallback(_analysis!.fallbackReason),
      if (_analysisError != null) _analysisError!,
      if (_formNotice != null) _formNotice!,
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  void _setFormNotice(String message) {
    if (_disposed) return;
    _formNotice = message;
    notifyListeners();
  }
  // 말풍선 문구: 내 말은 원문, 상대 말은 번역문 (보는 사람 언어 한 줄만)
  String textFor(CallMessage message) => message.textFor(role);

  /// [비동기] [강의 밖] 화면의 [다시 시도] 버튼 → 실패한 단계(_retryAction)를 그대로 다시 실행한다.
  /// 예: 번역 실패면 _sendCurrent, 재생 확인 실패면 _drainQueue, 안내 실패면 _playIntro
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
      // [비동기] finally: 성공·실패 모두 retrying 해제
      _retrying = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// [비동기] 실패 공통 처리: 오류 문구(_aiError로 AI 오류 종류 구분) + 다시 할 함수 저장 + waitingOther
  /// [시험:Q44] _fail: _error(화면 vm.error) + _retryAction([다시 시도]) 저장
  void _fail(Object error, String fallback, Future<void> Function() retry) {
    if (_disposed || _state == CallState.ended) return;
    _error = _aiError(error, fallback);
    _retryAction = retry;
    _state = CallState.waitingOther;
    notifyListeners();
  }

  /// [흐름:통역통화 5] [말하기 시작] 버튼 (CallState.ready일 때만 화면에 보인다)
  /// 이전 단계: _checkMyTurn()이 ready로 바꿈 → 다음 단계: _startListening()
  /// [시험:Q16] 말하기 버튼 onPressed: CallState.ready이면 vm.startSpeaking
  Future<void> startSpeaking() async {
    if (_state != CallState.ready || !online || !bothReady || _muted) return;
    _state = CallState.waitingOther; // _startListening()은 waitingOther에서만 듣기를 시작한다
    await _startListening();
  }

  /// [흐름:통역통화 6] [전송] 버튼: 5초를 기다리지 않고 바로 보낸다 (인식된 글자가 있을 때만)
  /// CAIN_STT=live: [말 끝내기] 버튼 → _endLiveTurn() (남은 문장 전송 후 차례 끝)
  /// [시험:Q16][시험:Q21] 말하기 버튼 onPressed: CallState.listening이면 vm.finishSpeaking (live면 _endLiveTurn)
  Future<void> finishSpeaking() async {
    if (_stt != null) {
      if (_state == CallState.listening) await _endLiveTurn();
      return;
    }
    if (_state == CallState.listening && _currentText.trim().isNotEmpty) {
      await _finishTurn();
    }
  }

  // [시연 고정] 언어: 통화방의 studentLang(기본 'en')과 역할로 정한다
  String get _studentLang => _room?.studentLang ?? 'en';
  String get _myLang => role == 'student' ? _studentLang : 'ko'; // 내가 말하는 언어
  String get _otherLang => role == 'student' ? 'ko' : _studentLang; // 번역할 언어
  // 음성 인식 언어: 학생 영어(en_US), 담당자 한국어(ko_KR)
  String get _myLocaleId => _myLang == 'ko' ? 'ko_KR' : 'en_US';
  /// 화면 위 언어 표시 문구 (예: 영어 ↔ 한국어)
  String get languagePair => _strings.languagePairFor(_studentLang);

  AppStrings get _strings => AppStrings(_locale);

  /// [흐름:통역통화 3] [비동기] [통신] [수업:8장 실시간통신] 통화 시작: Stream 4개를 listen한다 (watchAnalysis는 CAIN_FORM=api일 때만).
  /// 이전 단계: CallScreen의 ChangeNotifierProvider(create: ..start())
  /// 다음 단계: 통화방이 바뀔 때마다 _onRoom(), 발화가 바뀔 때마다 _onMessages()
  /// 10장 32쪽: snapshots() → listen으로 바뀔 때마다 계속 받는다
  /// [시험:Q14][시험:Q24] start: watchCall·watchMessages·watchForm·watchAnalysis를 listen → StreamSubscription 보관
  void start() {
    // 다시 start될 때(재시도) 이전 구독을 먼저 끊는다
    _callSub?.cancel();
    _msgSub?.cancel();
    _formSub?.cancel();
    _analysisSub?.cancel();
    // [통신] calls/{callId} 문서 → _onRoom
    _callSub = _callRepo.watchCall(callId).listen(
          _onRoom,
          onError: (Object error) => _streamFailed(error),
        );
    // [통신] calls/{callId}/messages → _onMessages
    // [시험:Q45] watchMessages(snapshots) 구독: 상대가 sendSegment로 저장한 발화를 즉시 받는다 → _onMessages → PlaybackQueue
    _msgSub = _callRepo.watchMessages(callId).listen(
          _onMessages,
          onError: (Object error) => _streamFailed(error),
        );
    // [흐름:신청서작성 1] 양쪽 폰(학생·담당자) 모두 calls/{callId}/form/current 구독 → _form → 통합 화면의 신청서 영역
    // 한 폰이 채운 칸(말하는 도중의 미리 보기 포함)이 상대 폰에도 같은 방식으로 나타난다
    // [시험:Q27][시험:Q28][시험:Q45] watchForm: form/current를 양쪽 폰이 구독 → _form (revealed·칸 값)
    _formSub = _formRepo.watchForm(callId).listen(
      (form) {
        if (_disposed) return;
        _form = form;
        _diagForm(form);
        _formNotice = null;
        notifyListeners();
      },
      // 패널 실패는 통역 흐름을 막지 않는다. 대신 화면에 한 줄 표시 (notice)
      onError: (Object _) => _setFormNotice(_strings.formSyncFailed),
    );
    // [흐름:요구사항분석 5] [통신] 양쪽 폰: calls/{callId}/analysis/current 구독 → _analysis → '찾은 서류' 카드
    if (_aiForm) {
      _analysisSub = _formRepo.watchAnalysis(callId).listen(
        (result) {
          if (_disposed) return;
          _analysis = result;
          notifyListeners();
        },
        // 카드 실패는 통역 흐름을 막지 않는다. 대신 화면에 한 줄 표시 (notice)
        onError: (Object _) => _setFormNotice(_strings.formSyncFailed),
      );
    }
  }

  /// [비동기] Stream 오류(네트워크 등): 듣기를 멈추고 [다시 시도] 때 start()를 다시 부르게 한다
  void _streamFailed(Object error) {
    _timer?.cancel();
    _listenRestart?.cancel();
    _speech.stop();
    _fail(error, _strings.callLoadFailed, () async {
      start();
    });
  }

  /// [흐름:통역통화 4] [흐름:통역통화 8] [상태관리] 통화방 문서가 바뀔 때마다 실행 (watchCall의 listen 콜백)
  /// - status 'ended' → _endLocal() → ended (화면이 _onVmChanged에서 요약/대기 화면으로 이동)
  /// - status 'talking'이 처음 오면 → 통화 시계 시작 + 안내 음성(_playIntro)
  /// - 그 밖에는 재생 대기열 처리(_drainQueue) + 내 차례 판단(_checkMyTurn)
  void _onRoom(CallRoom room) {
    if (_disposed) return;
    _room = room;
    // [흐름:통역통화 8] 어느 폰이 [종료]를 눌러도 status 'ended'가 양쪽 폰에 snapshots로 온다
    if (room.status == 'ended') {
      _endLocal();
      notifyListeners();
      return;
    }
    // 듣는 중에 오프라인(캐시 snapshot)이 되면 듣기를 멈추고, 말한 내용이 있으면 [다시 시도]로 보낼 수 있게 한다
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
    // turn이 나에게 새로 넘어온 순간 → 이번 차례에 다시 말할 수 있게 _myTurnUsed 해제
    if (room.turn == role && _lastTurn != role) _myTurnUsed = false;
    _lastTurn = room.turn;
    // [흐름:통역통화 7] (CAIN_STT=live) 마지막 문장을 이미 재생했는데 그 뒤에 speakerDone이 온 경우 → 재생 확인을 다시 보내 차례를 넘긴다
    final lastId = room.turnLastMessageId;
    // [시험:Q20][시험:Q21] PlaybackQueue.isPlayed로 이미 재생한 마지막 문장인지 확인 → _handOff(ackSegment 재시도)
    if (_stt != null &&
        room.speakerDone &&
        room.turn != role &&
        lastId != null &&
        _queue.isPlayed(lastId) &&
        !_handingOff) {
      _handOff(lastId);
    }
    // [흐름:통역통화 4] 담당자가 받아서 status가 'talking'이 되면 안내 음성부터 (한 번만)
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

  /// [흐름:통역통화 7] [상태관리] 발화 목록이 바뀔 때마다 실행 (watchMessages의 listen 콜백)
  /// - sequence 순으로 정렬해 말풍선 목록(_messages) 갱신
  /// - delivery == 'played'(이미 재생 확인됨)는 다시 재생하지 않는다 → 앱을 다시 열어도 지난 음성이 안 나옴
  /// - 상대가 보낸 새 메시지만 재생 대기열(_queue)에 넣고 _drainQueue()로 재생
  /// [시험:Q18][시험:Q45] _onMessages: _messages 갱신 → _queue.sync(PlaybackQueue) → _drainQueue(재생)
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
    // 상대(speaker != role)가 보냈고, 아직 재생 안 했고, 대기열에 처음 넣는 메시지만 (sequence 순서로)
    final diagBefore = _queue.ids.toSet();
    // [시험:Q20][시험:Q45] PlaybackQueue.sync: played는 기록, 상대의 새 발화만 sequence 순서로 대기열에
    _queue.sync(_messages, role);
    if (kFileMic) {
      for (final m in _messages) {
        if (_diagDocs.add(m.id)) diagLog("$role msgdoc id=${m.id} speaker=${m.speaker} original=\"${m.original}\"");
      }
      for (final id in _queue.ids) {
        if (!diagBefore.contains(id)) diagLog("$role queueAdd id=$id");
      }
    }
    // [흐름:신청서작성 1] 학생 폰: 확정 문장이 도착하면 재생을 기다리지 않고 바로 칸 확정(분석). 같은 발화는 한 번만
    if (role == 'student') {
      for (final m in _messages) {
        // [시험:Q28] 학생 폰 _updateForm → (CAIN_FORM=api) _runAnalysis
        _updateForm(m.id, m.speaker, m.original, m.translated);
      }
    }
    notifyListeners();
    _drainQueue();
    _checkMyTurn();
  }

  /// [흐름:통역통화 5] [상태관리] 내 차례 판단 — 아래 조건이 모두 맞을 때만 ready로 바꾼다 (ready로 바꾸는 유일한 곳)
  /// 1) 안내 완료, 두 폰 준비, 온라인, 발화 목록 수신, 음소거 아님, 이번 차례에 아직 안 말함, 종료·재시도 대기 아님
  /// 2) 보내는 중인 발화 없음(_pendingId), 재생할 상대 발화 없음(_queue), 재생 중 아님(_draining)
  /// 3) Firestore: status 'talking' + turn == 내 역할 + pendingMessageId == null(상대가 재생 확인까지 마침)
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
    // 내 차례: 버튼 활성화만 한다. 마이크는 [말하기 시작](startSpeaking)을 눌러야 켜진다
    diagLog("$role ready turn=${_room?.turn}");
    _state = CallState.ready;
    notifyListeners();
    // [시연 고정] CAIN_SCRIPT=auto + 간격: 버튼을 누르지 않아도 정해진 시간 뒤 다음 대사 (그 사이 버튼을 누르면 바로)
    final delay = autoAdvance;
    if (delay != null) {
      _autoTimer?.cancel();
      _autoTimer = Timer(delay, () {
        if (!_disposed && _state == CallState.ready) startSpeaking();
      });
    }
  }

  /// [흐름:통역통화 4] [AI] [비동기] 안내 음성 → 마이크 준비 → markReady(내 폰 준비 완료 저장)
  /// 이전 단계: _onRoom()에서 status 'talking'을 처음 받음
  /// 다음 단계: 두 폰 모두 markReady → bothReady → _checkMyTurn() → (turn 'student'이므로) 학생 폰이 ready
  /// 각 단계마다 실패 문구(failureLabel)를 바꿔 두어, 어디서 실패했는지 화면에 정확히 보여 준다
  Future<void> _playIntro() async {
    if (_disposed || _isEnding || _introPlaying) return;
    _state = CallState.playing;
    _introPlaying = true;
    notifyListeners();
    var failureLabel = _strings.voiceFailed;
    try {
      // [AI] VoiceRepository.speak: 재생이 끝나야 완료되는 Future (Api 구현이면 Gemini TTS)
      if (!_introAudioDone) {
        await _voice.speak(introText, lang: _myLang);
        // [비동기] await 뒤에는 화면이 닫혔거나 통화가 끝났을 수 있다 → 확인 후 중단
        if (_disposed || _state == CallState.ended || _isEnding) return;
        _introAudioDone = true;
      }
      failureLabel = _strings.speechUnavailable;
      // 9장 26쪽: initialize(권한 요청 포함)는 한 번만 — SpeechService.prepare()
      if (!await _prepareMic()) throw StateError('Microphone unavailable');
      if (_disposed || _state == CallState.ended || _isEnding) return;
      failureLabel = _strings.callLoadFailed;
      // [통신] studentReady / staffReady = true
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

  /// [흐름:통역통화 7] [AI] [비동기] [통신] 상대 발화를 하나씩 재생하고 재생 확인(acknowledge)한다
  /// 이전 단계: (상대 폰) sendMessage(live: sendSegment) → (내 폰) watchMessages → _onMessages()가 _queue에 넣음
  /// 순서: playing → 듣기 중지 → 신청서 칸 갱신(_updateForm) → speak(번역문) → 재생이 끝나면 acknowledge()(live: ackSegment)
  /// ★ 재생 확인이 turn을 바꾸는 유일한 곳: device는 acknowledge(delivery 'played' + turn을 내 역할로 + pendingMessageId null),
  ///   live는 ackSegment(문장마다 played, 차례의 마지막 문장일 때만 turn을 내 역할로)
  /// 다음 단계: 대기열이 비면 waitingOther → _checkMyTurn() → ready (이번엔 내가 말할 차례)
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
        await _speech.stop(); // 재생 소리가 내 마이크로 들어가지 않게
        if (_disposed || _state == CallState.ended || _isEnding) return;
        // [흐름:신청서작성 1] 받은 발화로 신청서 칸 채우기 (학생 폰만. CAIN_FORM=demo는 키워드 규칙, CAIN_FORM=api는 _runAnalysis 대화 분석)
        _updateForm(m.id, m.speaker, m.original, m.translated);
        // [AI] 번역문을 내 언어 음성으로 재생. 재생이 끝날 때까지 기다린다 (acknowledge만 재시도할 땐 건너뜀)
        if (!_queue.isAudioDone(m.id)) {
          diagLog("$role play id=${m.id} text=\"${m.translated}\"");
          await _voice.speak(m.translated, lang: _myLang);
          if (_disposed || _state == CallState.ended || _isEnding) return;
          diagLog("$role playDone id=${m.id}");
          _queue.markAudioDone(m.id);
        }
        failureLabel = _strings.turnChangeFailed;
        // [통신] [강의 밖] runTransaction: delivery 'played' + turn = 내 역할 + pendingMessageId = null
        // (CAIN_STT=live: ackSegment — 문장마다 played, 차례의 마지막 문장일 때만 turn을 넘긴다)
        // [시험:Q21][시험:Q46] 듣는 폰: 재생을 마친 뒤 ackSegment(live)/acknowledge(device) 트랜잭션 → turn이 내 역할로
        if (_stt != null) {
          diagLog("$role ack id=${m.id}");
          await _callRepo.ackSegment(callId, m.id, role);
        } else {
          await _callRepo.acknowledge(callId, m.id, role);
        }
        if (_disposed || _state == CallState.ended || _isEnding) return;
        // [시험:Q20] PlaybackQueue.complete: 재생 확인까지 끝난 메시지를 played로 기록하고 대기열에서 뺀다
        _queue.complete(m.id);
        // [흐름:통역통화 8] [시연 고정] 담당자 폰: 학생 마지막 대사(endsCall)의 번역 음성을 다 들려준 뒤 통화를 자동으로 끝낸다
        if (role == 'staff' && _closesCall != null && await _closesCall!(m.translated)) {
          if (_disposed || _state == CallState.ended) return;
          diagLog("$role autoEnd id=${m.id}");
          await end();
          return;
        }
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

  /// [흐름:통역통화 5] [비동기] 음성 인식 시작 (9장 26~28쪽)
  /// 마이크 준비(prepare) → 조건 재확인(await 사이에 상태가 바뀌었을 수 있음) → listening → 10초 무응답 타이머 → speech.start
  /// 다음 단계: 단어가 들어올 때마다 _onText(), 안드로이드 상태 알림은 _onStatus()
  Future<void> _startListening() async {
    _listenRestart?.cancel();
    if (_disposed || _startingListen || !online || !bothReady) return;
    _startingListen = true;
    final prepared = await _prepareMic();
    _startingListen = false;
    if (!prepared) {
      _fail(StateError('Microphone unavailable'), _strings.speechUnavailable,
          _startListening);
      return;
    }
    if (_disposed || _state == CallState.ended) return;
    // await 동안 음소거·오프라인·차례 변경이 있었으면 시작하지 않는다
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
    // [흐름:통역통화 5] CAIN_STT=live: 연속 받아쓰기. 확정 문장마다 _onLiveEvent → _enqueueSegment (마이크는 차례 끝까지 켜짐)
    if (_stt != null) {
      _liveTurnId = '${role}_${DateTime.now().microsecondsSinceEpoch}';
      _segIndex = 0;
      _lastSentId = null;
      _segQueue.clear();
      _turnEndPending = false;
      _guard.start(_myLang);
      await _sttSub?.cancel();
      final done = _sttDone = Completer<void>();
      _sttSub = _stt!.start(lang: _myLang).listen(_onLiveEvent, onDone: () {
        if (!done.isCompleted) done.complete();
      });
      return;
    }
    // 이번 발화 id: 말하는 동안 미리 보기 근거(preview_id)와 전송 id가 같게 미리 만든다
    _speechTurnId =
        '${role}_${DateTime.now().microsecondsSinceEpoch}_${_messageRandom.nextInt(1 << 32)}';
    // [통신] 9장 27·28쪽: listen(onResult) + partialResults → 말하는 중간 결과도 _onText로
    await _speech.start(
        onText: _onText,
        onStatus: _onStatus,
        localeId: _myLocaleId,
        onError: _onSpeechError);
  }

  /// [흐름:통역통화 5] [상태관리] 음성 인식 결과 콜백 (9장 28쪽: recognizedWords로 최신 문장 교체)
  /// 새 단어가 올 때마다 자막(_currentText) 갱신 → notifyListeners → 화면 자막 바뀜 → 5초 침묵 타이머 다시 시작
  void _onText(String words, bool isFinal) {
    if (_disposed || _state != CallState.listening) {
      return; // 늦게 도착한 결과 무시 (9장 32쪽: 늦은 콜백 보호. 강의는 sessionId, 여기는 상태로 확인)
    }
    if (words.trim().isEmpty) return;
    final next = '$_confirmedText $words'.trim();
    if (next == _currentText) return;
    _currentText = next;
    _error = null;
    notifyListeners();
    // [시험:Q30] (CAIN_STT=device) 중간 결과 → _preview → _runPreview → previewFromSpeech
    _preview(next); // [흐름:요구사항분석 0] 중간 결과로 칸 미리 보기
    _resetTimer(_silence, _finishTurn); // 새 단어가 오면 5초 다시 시작
  }

  /// [비동기] [강의 밖] 음성 인식 상태 콜백 (9장 30쪽: onStatus listening / notListening / done)
  /// 안드로이드는 2~3초만 조용해도 스스로 듣기를 끝낸다('done'). 우리 기준(5초) 전이면
  /// 지금까지 문장을 _confirmedText에 보관하고 0.5초 뒤 다시 듣기 시작해 문장을 이어 붙인다.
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

  /// [비동기] 음성 인식 오류(또는 10초 무응답): 듣기 중단 → [다시 시도] 때 _startListening()
  void _onSpeechError() {
    if (_disposed || _state != CallState.listening) return;
    _listenRestart?.cancel();
    _timer?.cancel();
    _state = CallState.waitingOther;
    _speech.stop();
    if (_stt != null) {
      _sttSub?.cancel();
      _sttSub = null;
      _stt!.stop();
      _liveTurnId = null;
    }
    _fail(StateError('Recognition failed'), _strings.speechUnavailable,
        _startListening);
  }

  /// [흐름:통역통화 6] [비동기] 말하기 끝: [전송] 버튼 또는 5초 침묵 타이머가 부른다
  /// ★ 상태를 translating으로 먼저 바꾼 뒤 stop()한다. 반대 순서면 stop이 보내는 'done' 알림을 받은
  ///   _onStatus()가 아직 listening인 줄 알고 다시 듣기를 시작해 버린다.
  /// 다음 단계: _sendCurrent() (번역 → 저장)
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

  /// [흐름:통역통화 6] [AI] [비동기] [통신] 인식한 문장을 AI로 번역하고 Firestore에 발화로 저장한다
  /// 1) _pendingId: 재시도해도 같은 id로 저장되게 한 번만 만든다 (예: student_1733..._12345)
  /// 2) TranslationRepository.translate(원문, from: 내 언어, to: 상대 언어) — Api 구현이면 Gemini, 결과 언어 검사 포함
  /// 3) CallRepository.sendMessage — [강의 밖] 트랜잭션: 메시지 저장 + pendingMessageId + lastSequence
  /// 4) 성공: 이번 차례 사용(_myTurnUsed) → waitingOther (상대가 재생·확인해야 turn이 넘어간다)
  /// 실패: _fail(..., _sendCurrent) → [다시 시도]. 번역은 됐는데 저장만 실패했으면 _pendingTranslation을 재사용
  /// 다음 단계: (상대 폰) watchMessages → _onMessages() → _drainQueue() [흐름:통역통화 7]
  Future<void> _sendCurrent() async {
    if (_disposed || _state == CallState.ended || _isEnding) return;
    _state = CallState.translating;
    // 말하는 동안 미리 보기에 쓴 id(_speechTurnId)를 그대로 발화 id로 쓴다 → 미리 보기 값과 확정 발화가 이어진다
    _pendingId ??= _speechTurnId ??
        '${role}_${DateTime.now().microsecondsSinceEpoch}_${_messageRandom.nextInt(1 << 32)}';
    notifyListeners();
    final original = _currentText;
    try {
      // [AI] 문장 하나만 번역한다 (이전 대화는 보내지 않음)
      _pendingTranslation ??=
          await _translation.translate(original, from: _myLang, to: _otherLang);
      if (_pendingTranslation!.trim().isEmpty) {
        _pendingTranslation = null;
        throw const FormatException('Translation returned no text');
      }
      if (_disposed || _state == CallState.ended || _isEnding) return;
      // [통신] calls/{callId}/messages/{_pendingId}에 저장 (번역은 보내는 폰, 음성은 받는 폰이 만든다)
      final id = await _callRepo.sendMessage(callId,
          messageId: _pendingId!,
          speaker: role,
          original: original,
          translated: _pendingTranslation!,
          sourceLang: _myLang,
          targetLang: _otherLang);
      if (_disposed || _state == CallState.ended || _isEnding) return;
      // [흐름:신청서작성 1] 내가 한 말로도 칸을 갱신 (인적사항은 로그인 프로필 값이라 대화로 바꾸지 않는다)
      _updateForm(id, role, original, _pendingTranslation!);
      _pendingId = null;
      _speechTurnId = null;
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

  // ───────── 문장 단위 전송 (CAIN_STT=live) ─────────

  /// 마이크 준비: live는 record 권한, device는 speech_to_text initialize (9장 26쪽)
  Future<bool> _prepareMic() => _stt != null ? _stt!.prepare() : _speech.prepare();

  /// [흐름:통역통화 5] [상태관리] 받아쓰기 이벤트: interim → 자막 / segment → 전송 대기열 / error → 차례 끝
  /// 새 말이 올 때마다 3초 침묵 타이머를 다시 건다 (3초 넘게 조용하면 _endLiveTurn)
  /// [시험:Q19][시험:Q30] _onLiveEvent: segment → SegmentGuard.accept → _enqueueSegment / interim → _preview
  void _onLiveEvent(SttEvent e) {
    if (_disposed || _liveTurnId == null) return;
    switch (e.type) {
      case SttEventType.interim:
        if (_state != CallState.listening || e.text.isEmpty) return;
        // 상대 폰 재생 소리(에코)의 자막은 보이지도, 3초 침묵 타이머를 다시 걸지도 않는다 (segment_guard.dart)
        // [시험:Q20] SegmentGuard.isEcho: 에코 자막 무시
        if (_guard.isEcho(e.text)) return;
        // [흐름:통역통화 5] 중간 결과는 문장 끝을 기다리지 않고 바로 자막으로 (실제 받아쓰기 그대로, 대본으로 바꾸지 않는다)
        diagLog("$role interim text=\"${e.text}\"");
        _currentText = e.text;
        _error = null;
        if (_sttNotice == _strings.sttReconnecting) _sttNotice = null; // 다시 연결됨
        notifyListeners();
        // [시험:Q30] interim(중간 결과) → _preview → _runPreview → FormRepository.previewFromSpeech ('확인 중' 칸)
        _preview(e.text); // [흐름:요구사항분석 0] 중간 결과로 칸 미리 보기
        _checkNoticeName(e.text);
        if (!_endingTurn) _resetTimer(_turnSilence, _endLiveTurn);
      case SttEventType.segment:
        // [흐름:통역통화 6] 번역·전송은 확정 문장에서만, 한 문장은 한 번만: 에코·같은 문장 반복은 버리고, 누적 문장은 새 부분만
        // [시험:Q19][시험:Q20] 확정 문장(SttEventType.segment) → SegmentGuard.accept (null이면 버림)
        final text = _guard.accept(e.text);
        if (text == null) {
          diagLog("$role drop text=\"${e.text}\"");
          debugPrint('[통역] 확정 문장 무시(에코·중복): ${e.text}');
          return;
        }
        _currentText = '';
        _preview(text); // 중간 결과 없이 바로 확정 문장이 온 경우에도 분석 전에 미리 보기
        _checkNoticeName(text);
        diagLog("$role segment idx=$_segIndex text=\"$text\"");
        // [시험:Q19] 통과한 문장 → _enqueueSegment → _pumpSegments
        _enqueueSegment(text);
        if (!_endingTurn && _state == CallState.listening) {
          _resetTimer(_turnSilence, _endLiveTurn);
        }
        notifyListeners();
      case SttEventType.error:
        if (_state != CallState.listening) return;
        _error = _strings.speechUnavailable;
        _endLiveTurn();
      case SttEventType.notice:
        // [시연 고정] [흐름:시연대본 5] CAIN_SCRIPT=auto: 이 폰의 대사를 다 썼다 → 통화 종료 (체크리스트 16번 [종료]와 같은 동작)
        if (e.text == 'scriptEnd') {
          end();
          return;
        }
        // [흐름:통역통화 5] Live 실패 → 폰 음성 인식 자동 전환 / 재연결 중: 화면 한 줄 (차례는 그대로 이어진다)
        _sttNotice = e.text == 'switched' ? _strings.sttSwitchedToDevice : _strings.sttReconnecting;
        notifyListeners();
    }
  }

  /// [흐름:통역통화 6] 확정 문장을 전송 대기열(_segQueue)에 번호(_segIndex)와 함께 넣고 _pumpSegments()를 깨운다
  /// [시험:Q19] SegmentGuard.accept 다음 단계
  void _enqueueSegment(String text) {
    if (text.trim().isEmpty) return;
    _segQueue.add(_Segment(_segIndex++, text.trim()));
    _pumpSegments();
  }

  /// [흐름:통역통화 6] [AI] [비동기] [통신] 문장 대기열을 순서대로 [번역 → sendSegment]. 마이크·상태(listening)는 건드리지 않는다
  /// 실패하면 그 문장에서 멈추고 [다시 시도](_retrySegments) — 같은 messageId라 다시 보내도 중복 저장되지 않는다
  /// [시험:Q19] _pumpSegments: TranslationRepository.translate → CallRepository.sendSegment (문장 순서대로)
  Future<void> _pumpSegments() async {
    if (_pumping || _disposed) return;
    _pumping = true;
    _pumpIdle = Completer<void>();
    try {
      while (_segQueue.isNotEmpty && !_disposed && !_isEnding && _state != CallState.ended) {
        final seg = _segQueue.first;
        final turnId = _liveTurnId;
        if (turnId == null) break;
        if (seg.translated == null) diagLog("$role translate idx=${seg.index}");
        // [시험:Q19] TranslationRepository.translate (재시도 때는 보관한 번역 재사용)
        seg.translated ??= await _translation.translate(seg.text, from: _myLang, to: _otherLang);
        if (seg.translated!.trim().isEmpty) {
          seg.translated = null;
          throw const FormatException('Translation returned no text');
        }
        _guard.addEcho(seg.translated!); // 상대 폰이 이 번역문을 소리 내어 읽는다 → 내 마이크로 다시 들어와도 버린다
        if (_disposed || _state == CallState.ended || _isEnding) return;
        final id = '${turnId}_${seg.index}';
        // [시험:Q19][시험:Q45] CallRepository.sendSegment: calls/{callId}/messages/{turnId_index}에 저장 → 상대 폰 watchMessages
        await _callRepo.sendSegment(callId,
            messageId: id,
            turnId: turnId,
            segmentIndex: seg.index,
            speaker: role,
            original: seg.text,
            translated: seg.translated!,
            sourceLang: _myLang,
            targetLang: _otherLang);
        diagLog("$role sent id=$id");
        _segQueue.removeAt(0);
        _lastSentId = id;
        // [흐름:신청서작성 1] 내가 한 말로도 칸 갱신 (CAIN_FORM=api면 분석 예약)
        _updateForm(id, role, seg.text, seg.translated!);
      }
    } catch (error) {
      if (!_disposed && _state != CallState.ended) {
        _error = _aiError(error, _strings.translateFailed);
        _retryAction = _retrySegments;
      }
    } finally {
      _pumping = false;
      _pumpIdle?.complete();
      _pumpIdle = null;
      if (!_disposed) notifyListeners();
    }
  }

  /// [다시 시도]: 멈춘 문장부터 다시 보내고, 차례를 끝내던 중이었으면 이어서 끝낸다
  Future<void> _retrySegments() async {
    await _pumpSegments();
    if (_segQueue.isEmpty && _turnEndPending) {
      _turnEndPending = false;
      await _endLiveTurn();
    }
  }

  /// [흐름:통역통화 6] [비동기] 차례 끝 ([말 끝내기] 또는 3초 침묵)
  /// 받아쓰기 stop(audioStreamEnd, 남은 자막은 마지막 문장) → 대기열 전송 완료까지 기다림 → finishTurn(마지막 문장 표시)
  /// turn은 여기서 바꾸지 않는다: 상대가 마지막 문장 재생을 마치고 ackSegment할 때 넘어간다
  /// [시험:Q21] 말하는 폰: _endLiveTurn → CallRepository.finishTurn(마지막 메시지 id 기록)
  Future<void> _endLiveTurn() async {
    if (_stt == null || _liveTurnId == null || _endingTurn || _disposed) return;
    _endingTurn = true;
    _timer?.cancel();
    _state = CallState.translating;
    notifyListeners();
    try {
      await _stt!.stop(); // 남은 확정 문장이 _onLiveEvent로 들어온 뒤 Stream이 닫힌다
      // 구독을 끊지 않고 Stream이 스스로 끝나기를 기다린다 (끊으면 마지막 문장이 사라질 수 있다). 최대 2초
      await _sttDone?.future.timeout(const Duration(seconds: 2), onTimeout: () {});
      _sttSub = null;
      _sttDone = null;
      if (_pumping) await _pumpIdle?.future; // 보내는 중인 문장이 끝날 때까지
      await _pumpSegments();
      if (_disposed || _state == CallState.ended || _isEnding) return;
      if (_segQueue.isNotEmpty) {
        // 전송 실패한 문장이 남음: 오류 문구와 [다시 시도]는 _pumpSegments가 이미 걸어 두었다
        _turnEndPending = true;
        _state = CallState.waitingOther;
        return;
      }
      if (_lastSentId != null) {
        // [시험:Q21] finishTurn: 이번 차례의 마지막 문장 id(lastMessageId) 기록. turn은 상대의 ackSegment가 바꾼다
        await _callRepo.finishTurn(callId,
            turnId: _liveTurnId!, lastMessageId: _lastSentId!, role: role);
        _myTurnUsed = true;
      }
      _liveTurnId = null;
      _lastSentId = null;
      _currentText = '';
      _state = CallState.waitingOther;
    } catch (error) {
      _endingTurn = false;
      _fail(error, _strings.turnChangeFailed, _endLiveTurn);
      return;
    } finally {
      _endingTurn = false;
      if (!_disposed) notifyListeners();
    }
    _checkMyTurn();
  }

  /// [흐름:통역통화 7] (CAIN_STT=live) 이미 재생한 마지막 문장에 대해 재생 확인을 다시 보내 차례를 넘긴다
  Future<void> _handOff(String messageId) async {
    _handingOff = true;
    try {
      await _callRepo.ackSegment(callId, messageId, role);
    } catch (error) {
      _fail(error, _strings.turnChangeFailed, () => _handOff(messageId));
    } finally {
      _handingOff = false;
    }
  }

  /// [흐름:신청서작성 1] [통신] 발화 1개로 신청서 칸 채우기 (학생 폰만, 같은 메시지는 한 번만)
  /// CAIN_FORM=api(_aiForm): _runAnalysis() → FormRepository.analyzeConversation (대화 전체 분석)
  /// 그 밖(CAIN_FORM=demo): FormRepository.updateFromMessage → DemoFormRepository: 말한 사람의 발화에서 키워드를 찾아
  /// 정해진 값을 'fields.xxx'로 update (source 'call', messageId, filledAt = 통화 경과 초). ★ 이 경로는 AI가 아니다
  /// [시험:Q28] _updateForm → _runAnalysis (학생 폰)
  Future<void> _updateForm(String messageId, String speaker, String original,
      String translated) async {
    if (role != 'student' || _formProcessed.contains(messageId)) return;
    // [흐름:요구사항분석 1] CAIN_FORM=api: 키워드 규칙 대신 대화 전체 분석을 바로 한다 (디바운스 없음).
    // 분석 입력은 발화 목록(_messages)이므로, 이 발화가 목록에 들어온 뒤(_onMessages)에 처리한다
    if (_aiForm) {
      if (!_messages.any((m) => m.id == messageId)) return;
      _formProcessed.add(messageId);
      // [시험:Q28] 분석 실행 (결과는 form/current에 병합 → 양쪽 watchForm)
      _runAnalysis();
      return;
    }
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
      _setFormNotice(_strings.formSyncFailed); // 패널 갱신 실패는 통역을 막지 않고, 한 줄로 알린다
    }
  }

  /// [흐름:요구사항분석 2] [비동기] 양식 공개 전, 내 말에 공지 이름이 들리면 '확인 중' 카드를 띄운다 (공지 목록은 처음 한 번만 읽음)
  /// 공개 자체는 분석(대본 B모드: 1번 대사 확정 / A모드: 이름이 맞는 공지)이 form/current.revealed로 정한다
  Future<void> _checkNoticeName(String text) async {
    if (_notices == null || !_aiForm || formRevealed || _checkingNotice != null) return;
    try {
      _noticeList ??= await _notices!.latest();
    } catch (_) {
      _noticeList = const []; // 공지를 못 읽으면 '확인 중' 카드만 없다 (공개는 그대로)
    }
    final found = noticeNamedIn(text, _noticeList!);
    if (found == null || _disposed || formRevealed) return;
    _checkingNotice = found.titleFor(_myLang);
    diagLog("$role checking notice=$_checkingNotice");
    notifyListeners();
  }

  /// [흐름:요구사항분석 0] [비동기] 말하는 도중 미리 보기 요청: 중간 결과가 올 때마다 부른다 (양쪽 폰)
  /// 저장 중이면 가장 최근 문장만 기억했다가 끝난 뒤 한 번 더 (중간 결과는 초당 여러 번 온다)
  /// [시험:Q30] _preview: 가장 최근 중간 결과만 남기고 _runPreview 실행
  void _preview(String text) {
    final turnId = _stt != null ? _liveTurnId : _speechTurnId;
    if (_disposed || turnId == null || text.trim().isEmpty) return;
    _previewText = text;
    _previewTurn = turnId;
    if (_previewing) return;
    _runPreview();
  }

  /// [흐름:요구사항분석 0] [비동기] FormRepository.previewFromSpeech: 대본(B) 50% 매칭 / Api(A) 키워드 규칙 → '확인 중' 칸
  /// 실패해도 통역을 막지 않는다 (확정 문장 분석이 다시 채운다)
  /// [시험:Q30] _runPreview → FormRepository.previewFromSpeech
  Future<void> _runPreview() async {
    _previewing = true;
    try {
      while (_previewText != null && !_disposed) {
        final text = _previewText!;
        final turnId = _previewTurn!;
        _previewText = null;
        // [시험:Q30] previewFromSpeech: '확인 중'(provisional) 칸 저장
        await _formRepo.previewFromSpeech(callId,
            speaker: role, text: text, turnId: turnId, elapsed: _seconds);
      }
    } catch (error) {
      debugPrint('[미리 보기] 실패: $error');
      _previewText = null;
    } finally {
      _previewing = false;
    }
  }

  /// [흐름:요구사항분석 1] [AI] [비동기] FormRepository.analyzeConversation(대화 전체, 통화 경과 초)
  /// 분석은 뒤에서 돈다: 실패해도 통역·녹음을 막지 않는다. 분석 중 새 발화가 오면 끝난 뒤 한 번 더
  /// AI 실패는 Repository가 키워드 규칙으로 대신 채우고(source 'rule') 이유를 analysis/current에 저장한다 → notice 한 줄
  /// 여기 catch에 오는 것은 저장(Firestore)까지 실패한 경우 → 화면에 한 줄 표시
  /// [시험:Q28] _runAnalysis → FormRepository.analyzeConversation(messages, elapsed)
  Future<void> _runAnalysis() async {
    if (_disposed) return;
    if (_analysisRunning) {
      _analysisAgain = true;
      return;
    }
    _analysisRunning = true;
    try {
      // [시험:Q28] 대화 전체(_messages)를 분석 → ConversationAnalysisRepository.analyze → form/current 병합
      await _formRepo.analyzeConversation(callId,
          messages: List.of(_messages), elapsed: _seconds);
      _analysisError = null;
    } catch (error) {
      debugPrint('[분석] 실패: $error');
      _analysisError = _strings.analysisFailed;
    } finally {
      if (!_disposed) notifyListeners();
      _analysisRunning = false;
      if (_analysisAgain && !_disposed) {
        _analysisAgain = false;
        _runAnalysis();
      }
    }
  }

  /// [AI] [수업:5장 생성형AI] AI 오류 종류별 문구 (AppStrings, 한국어·영어)
  /// TimeoutException(20초) → aiTimeout / AiApiException.kind: noKey · invalidKey(400·401) · blocked(403)
  /// · quota(429) → aiBusy · model(404) / 그 밖에는 단계별 기본 문구(fallback)
  /// [시험:Q44] _aiError: AI 오류 종류(kind)별 오류 문구 → _fail이 _error로 화면에 표시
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

  // 10초 동안 아무 말이 없으면 듣기를 멈추고 [다시 시도]로 다시 듣게 한다
  void _onNoSpeech() {
    if (_state != CallState.listening || _currentText.isNotEmpty) return;
    _onSpeechError();
  }

  /// [비동기] [수업:8장 실시간통신] 타이머 하나를 다시 건다 (이전 타이머 cancel → 새 Timer)
  /// 5초 침묵(_silence → _finishTurn), 10초 무응답(_noSpeech → _onNoSpeech), 3초 차례 끝(_turnSilence → _endLiveTurn)이 같은 _timer를 쓴다
  void _resetTimer(Duration duration, void Function() onTimeout) {
    _timer?.cancel();
    _timer = Timer(duration, onTimeout);
  }

  /// [상태관리] 음소거 버튼: 듣는 중이면 듣기를 멈춘다. 풀면 다시 차례 판단
  void toggleMute() {
    if (_state == CallState.ended) return;
    _muted = !_muted;
    // CAIN_STT=live: 말하는 중 음소거 → 지금까지 말한 문장을 보내고 차례를 끝낸다
    if (_muted && _stt != null && _state == CallState.listening) {
      notifyListeners();
      _endLiveTurn();
      return;
    }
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

  /// [흐름:통역통화 8] [비동기] [통신] [종료] 버튼: Firestore status를 'ended'로 저장
  /// 다음 단계: 양쪽 폰의 watchCall → _onRoom() → _endLocal() → ended → 화면 _onVmChanged()에서 이동
  ///   (학생: CallSummaryScreen push / 담당자: 2초 뒤 대기 화면으로 pop)
  /// 실패하면 [다시 시도] 때 end()를 다시 부른다
  Future<void> end() async {
    if (_isEnding || _state == CallState.ended || _disposed) return;
    _isEnding = true;
    _timer?.cancel();
    _listenRestart?.cancel();
    _speech.stop();
    _stopLive();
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

  /// [비동기] [수업:8장 실시간통신] 통화 시간: 8장 5쪽 Timer.periodic으로 1초마다 _seconds++ → 화면 시계 갱신
  void _startClock() {
    _clock?.cancel();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_disposed) return;
      _seconds++;
      notifyListeners();
    });
  }

  /// [흐름:통역통화 8] 이 폰의 통화를 끝낸다: ended + 타이머·대기열·음성 정리 (Firestore는 이미 'ended')
  void _endLocal() {
    _listenRestart?.cancel();
    // [시험:Q23] 여기서 ended가 되면 화면 _onVmChanged가 학생 _openSummary / 담당자 _returnToWaiting
    _state = CallState.ended; // 상태를 먼저 바꾸고 stop
    _timer?.cancel();
    _autoTimer?.cancel();
    _clock?.cancel();
    _queue.clear();
    _currentText = '';
    _speech.stop();
    _stopLive();
    _voice.stop();
  }

  /// 받아쓰기 강제 정지 (종료·화면 닫힘). 보내지 못한 문장은 버린다
  void _stopLive() {
    if (_stt == null) return;
    _sttSub?.cancel();
    _sttSub = null;
    _segQueue.clear();
    _liveTurnId = null;
    _stt!.stop();
  }

  void _showError(String message) {
    if (_disposed) return;
    _error = message;
    notifyListeners();
  }

  /// 화면이 닫혔는데 통화가 안 끝났으면 조용히 'ended' 저장 (상대 폰이 무한 대기하지 않게)
  Future<void> _endSilently() async {
    try {
      await _callRepo.end(callId);
    } catch (_) {}
  }

  /// [비동기] [상태관리] [수업:7장 Provider MVVM] 화면이 닫히면 Provider가 부른다 (7장 29쪽·8장 14쪽)
  /// _disposed = true → 이후 도착하는 콜백은 모두 무시 / Timer·StreamSubscription cancel / 음성 중지
  /// [시험:Q14][시험:Q48] Timer(_listenRestart, _timer, _autoTimer, _clock) · StreamSubscription(_callSub, _msgSub, _formSub, _analysisSub)
  /// cancel, _stopLive(_sttSub cancel·받아쓰기 정지), _speech.stop·_voice.stop, 끝나지 않은 통화는 _endSilently()
  @override
  void dispose() {
    _listenRestart?.cancel();
    final wasEnded = _state == CallState.ended;
    _disposed = true;
    _timer?.cancel();
    _autoTimer?.cancel();
    _clock?.cancel();
    _callSub?.cancel();
    _msgSub?.cancel();
    _formSub?.cancel();
    _analysisSub?.cancel();
    _speech.stop();
    _stopLive();
    _voice.stop();
    if (!wasEnded) _endSilently(); // await 없이 호출
    super.dispose();
  }
}

/// [흐름:통역통화 6] 전송을 기다리는 문장 1개 (번역 결과는 재시도 때 다시 번역하지 않게 보관)
class _Segment {
  final int index;
  final String text;
  String? translated;

  _Segment(this.index, this.text);
}
