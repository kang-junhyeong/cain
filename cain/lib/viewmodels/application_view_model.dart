// ===== [구조] application_view_model.dart =====
// 역할: 통화 뒤 신청서 작업 화면의 상태를 관리한다. 신청서 실시간 구독, AI 작업 진행 단계, 신청 사유 음성 받기·AI 정리·저장을 맡는다.
// 계층: ViewModel
// 누가 나를 쓰나: form_work_screen.dart FormWorkScreen(ChangeNotifierProvider create: ApplicationViewModel(...)..start(locale)), _FormWorkBodyState(watch, vm.confirm 등)
// 내가 쓰는 것: CallRepository(watchCall), ScholarshipRepository(getAll), FormRepository(watchForm/findForm/saveStudentAnswers), TranslationRepository(polishReason), VoiceRepository(speak/stop), SpeechService, AppStrings, AiApiException
//   + SttRepository(startReason/stop — CAIN_SCRIPT=auto 대본 사유일 때만), ApplicationForm, Scholarship, ReasonDraft, SttEvent
// 관련 흐름: [흐름:신청서작성 2] [흐름:신청서작성 3] [흐름:신청서작성 4] [흐름:신청서작성 5]
// 수업 개념: [수업:5장 생성형AI] [수업:6장 비동기HTTP] [수업:7장 Provider MVVM] [수업:8장 실시간통신] [수업:9장 장치연결] [수업:10장 Firebase]
import 'dart:async';
import 'package:flutter/foundation.dart';
import '../app_strings.dart';
import '../models/application_form.dart';
import '../models/scholarship.dart';
import '../models/stt_event.dart';
import '../repositories/call_repository.dart';
import '../repositories/stt_repository.dart';
import '../repositories/form_repository.dart';
import '../repositories/scholarship_repository.dart';
import '../repositories/translation_repository.dart';
import '../repositories/voice_repository.dart';
import '../services/ai_text_service.dart';
import '../services/speech_service.dart';

/// [상태관리] 화면은 이 값(vm.reviewState)을 보고 질문 중·듣는 중·정리 중·미리보기·저장 중·완료 화면을 바꾼다.
/// 장면 06 정보 확인 단계 상태
/// [시험:Q31] ReviewState 7개: idle, asking, listening, polishing, preview, saving, drafted
enum ReviewState {
  idle,
  asking,
  listening,
  polishing,
  preview,
  saving,
  drafted
}

/// [구조] [상태관리] ApplicationViewModel: FormWorkScreen 수명 ViewModel
/// 장면 05~06: 신청서 AI 작업 진행 + 부족한 정보(신청 사유) 받기와 확인
/// 7장 ChangeNotifier: private 상태 + getter, notifyListeners, _disposed
class ApplicationViewModel extends ChangeNotifier {
  // [수업:7장 Provider MVVM] Repository 5개는 생성자로 받는다 (FormWorkScreen이 context.read로 꺼내 넘김)
  final CallRepository _calls;
  final ScholarshipRepository _scholarships;
  final FormRepository _forms;
  final TranslationRepository _translation;
  final VoiceRepository _voice;
  // [화면이동] FormWorkScreen 생성자로 전달받은 callId
  final String callId;

  // [수업:8장 실시간통신] 음성 인식(speech_to_text)은 SpeechService가 맡는다.
  // 9장 15쪽: 장치 호출은 Service에 맡긴다
  final _speech = SpeechService();

  // [시연 고정] [흐름:시연대본 5] CAIN_SCRIPT=auto: 마이크 대신 대본 사유를 자막처럼 받는다 (null이면 마이크)
  final SttRepository? _scriptStt;
  StreamSubscription<SttEvent>? _scriptSub;

  ApplicationViewModel({
    required CallRepository calls,
    required ScholarshipRepository scholarships,
    required FormRepository forms,
    required TranslationRepository translation,
    required VoiceRepository voice,
    required this.callId,
    SttRepository? scriptStt,
  })  : _scriptStt = scriptStt,
        _calls = calls,
        _scholarships = scholarships,
        _forms = forms,
        _translation = translation,
        _voice = voice;

  // AI 작업 진행 단계 수(findForm이 보내는 단계) + 침묵 판단 기준 시간(Timer에 넘김)
  static const stepCount = 3;
  static const _silence = Duration(seconds: 5); // 말하다가 멈춘 경우
  static const _noSpeech = Duration(seconds: 10); // 처음부터 아무 말도 없는 경우
  // 학생은 영어로 말한다 (통화와 같은 언어)
  static const _studentLang = 'en';
  static const _studentLocaleId = 'en_US';

  // [상태관리] private 상태 변수 묶음(장면 05): 앱 언어, 신청서, 장학금, 끝난 단계 수, 오류 문구
  String _locale = 'en';
  ApplicationForm? _form;
  Scholarship? _scholarship;
  int _stepsDone = 0;
  String? _errorMessage;
  // [비동기] dispose 뒤 콜백·notifyListeners를 막는 플래그
  bool _disposed = false;
  // [비동기] [수업:8장 실시간통신] StreamSubscription 2개: 신청서 문서(watchForm), AI 작업 단계(findForm). dispose에서 cancel
  StreamSubscription<ApplicationForm>? _formSub;
  StreamSubscription<FormStep>? _stepSub;

  // 장면 06
  // [상태관리] private 상태 변수 묶음(장면 06): 확인 단계 상태, 키보드 입력 칸, 인식 문장(현재·확정), 사유 초안, 오류 문구
  ReviewState _reviewState = ReviewState.idle;
  List<String> _extraKeys = []; // 키보드로 받을 다른 빈 칸
  String _currentText = '';
  String _confirmedText = '';
  ReasonDraft? _draft;
  String? _reviewError;
  // [비동기] [수업:8장 실시간통신] 침묵 Timer (_resetTimer에서 다시 건다)
  Timer? _timer;
  Timer? _listenRestart;
  bool _startingSpeech = false;

  // [수업:2장 Dart] getter로만 공개, allStepsDone은 => 계산 getter
  ApplicationForm? get form => _form;
  Scholarship? get scholarship => _scholarship;
  int get stepsDone => _stepsDone;
  bool get allStepsDone => _stepsDone >= stepCount;
  String? get errorMessage => _errorMessage;
  ReviewState get reviewState => _reviewState;
  List<String> get extraKeys => List.unmodifiable(_extraKeys);
  String get currentText => _currentText;
  ReasonDraft? get draft => _draft;
  String? get reviewError => _reviewError;

  AppStrings get _strings => AppStrings(_locale);

  /// [흐름:신청서작성 2] [통신] [비동기] 신청서 실시간 구독 + 장학금 찾기 + AI 작업 진행 단계 구독
  /// 이전 단계: _CallSummaryScreenState._openFormWork() → Navigator.push(FormWorkScreen(callId)) → ChangeNotifierProvider(create: ..start(locale)) [흐름:통화요약 5]
  /// 다음 단계: 단계가 모두 끝나면 화면 [다음: 정보 확인] → startReview() [흐름:신청서작성 3]
  Future<void> start(String locale) async {
    _locale = locale;
    // 10장 32쪽: snapshots로 신청서 칸을 계속 받는다
    // [통신] [수업:8장 실시간통신] FormRepository.watchForm: 신청서 문서 snapshots listen
    _formSub = _forms.watchForm(callId).listen(
      (form) {
        // [비동기] dispose된 뒤 도착한 데이터는 무시
        if (_disposed) return;
        _form = form;
        // [상태관리] 신청서 칸 재빌드 알림
        notifyListeners();
      },
      onError: (Object _) => _showError(_strings.formLoadFailed),
    );

    try {
      // 통화방의 scholarshipId → 데모 장학금(공지 링크)
      // [통신] [비동기] watchCall(callId).first: 통화방 문서를 한 번만 받아 scholarshipId를 얻는다.
      // [강의 밖] Stream.first: 스트림의 첫 값 하나만 Future로 받는다. 이유: 10장은 한 번 읽기를 get(), 계속 받기를 snapshots().listen으로만 다룬다. Repository 계약에 한 번 읽기 함수가 없어 기존 watch 스트림의 첫 값을 쓴다.
      final room = await _calls.watchCall(callId).first;
      // [비동기] 데모 장학금 목록을 기다려 받는다.
      final all = await _scholarships.getAll();
      // [비동기] await 뒤 dispose 확인
      if (_disposed) return;
      Scholarship? found;
      // 통화방의 scholarshipId와 같은 장학금 찾기
      for (final s in all) {
        if (s.id == room.scholarshipId) found = s;
      }
      if (found == null) {
        _showError(_strings.formLoadFailed);
        return;
      }
      _scholarship = found;
      // [상태관리] 장학금 정보 표시 알림
      notifyListeners();

      // AI 작업 진행 단계 (Demo: 한 단계씩)
      // [비동기] [수업:8장 실시간통신] FormRepository.findForm: async* Stream이 단계마다 FormStep을 보낸다 → listen
      _stepSub = _forms.findForm(found.noticeUrl).listen(
        (step) {
          // [비동기] dispose된 뒤 도착한 단계는 무시
          if (_disposed) return;
          // 끝난 단계 수 갱신
          if (step.done) _stepsDone = step.index + 1;
          // [상태관리] 진행 단계 표시 알림
          notifyListeners();
        },
        onError: (Object _) => _showError(_strings.formLoadFailed),
      );
    } catch (_) {
      // [비동기] 실패: 신청서 로드 실패 문구
      _showError(_strings.formLoadFailed);
    }
  }

  /// [비동기] Stream onError·로드 실패 시 오류 문구를 표시한다.
  void _showError(String message) {
    if (_disposed) return;
    _errorMessage = message;
    // [상태관리] 오류 문구 표시 알림
    notifyListeners();
  }

  // ───────── 장면 06: 부족한 정보 묻기 ─────────

  /// [흐름:신청서작성 3] FormWorkScreen [다음: 정보 확인] 버튼(onPressed: vm.startReview)에서 호출
  /// 이전 단계: start()의 AI 작업 진행 완료 [흐름:신청서작성 2] → 다음 단계: _ask()
  /// [다음: 정보 확인]: 빈 칸 계산 → 이미 초안이면 완료 상태, 아니면 신청 사유를 묻는다
  Future<void> startReview() async {
    // [비동기] 이미 진행 중이거나 dispose됐으면 무시
    if (_reviewState != ReviewState.idle || _disposed) return;
    final form = _form;
    // 이미 학생 답을 저장한 신청서(status가 'filling'이 아님)면 바로 완료 상태
    if (form != null && form.status != 'filling') {
      _reviewState = ReviewState.drafted;
      // [상태관리] 완료 상태 알림
      notifyListeners();
      return;
    }
    // 이번 MVP는 reason만 음성으로 받고, 다른 빈 칸은 키보드 입력란
    _extraKeys = [
      for (final key in kFormFieldKeys)
        if (key != 'reason' && (form?.fields[key]?.isEmpty ?? true)) key,
    ];
    // [흐름:신청서작성 3] 신청 사유 질문 음성으로 진행
    await _ask();
  }

  /// [흐름:신청서작성 3] [AI] [비동기]
  /// 이전 단계: startReview() / _onNoSpeech() → 다음 단계: _startListening()
  /// 질문 음성 → 재생이 끝난 뒤 듣기 (재생 중에는 마이크를 켜지 않음)
  Future<void> _ask() async {
    // [상태관리] 질문 중으로 바꾸고 알림
    _reviewState = ReviewState.asking;
    _reviewError = null;
    // [상태관리] 질문 중 표시 알림
    notifyListeners();
    try {
      // [AI] [비동기] VoiceRepository.speak: 영어 질문(reasonQuestion) 재생이 끝날 때까지 기다린다.
      await _voice.speak(const AppStrings(_studentLang).reasonQuestion,
          lang: _studentLang);
    } catch (_) {
      // 질문 음성 실패는 화면 질문 문구로 대신한다
    }
    // [비동기] 재생 중 dispose·상태 변경이 있었으면 멈춘다.
    if (_disposed || _reviewState != ReviewState.asking) return;
    // [흐름:신청서작성 3] 재생이 끝난 뒤 듣기 시작
    await _startListening();
  }

  // [흐름:신청서작성 3] [비동기] [수업:8장 실시간통신] _startListening(): 음성 인식 시작
  // 이전 단계: _ask() / retell() → 다음 단계: _onText()·_onStatus() 콜백, 10초 무응답 Timer → _onNoSpeech()
  // [이전 개념 복습: CallViewModel과 같은 듣기 규칙]
  // 9장 27~28쪽 listen + 최신 문장 교체, 5초 침묵이면 끝, 10초 무응답이면 다시 묻기,
  // 안드로이드 자동 종료 시 다시 듣기, 상태를 먼저 바꾼 뒤 stop()
  Future<void> _startListening() async {
    if (_disposed || _startingSpeech) return;
    _startingSpeech = true;
    _listenRestart?.cancel();
    final scriptStt = _scriptStt;
    if (scriptStt != null) {
      _startingSpeech = false;
      _listenScript(scriptStt);
      return;
    }
    try {
      // [비동기] 음성 인식 준비(권한·엔진)를 기다린다. 실패하면 preview 상태로 두고 오류 문구
      if (!await _speech.prepare()) {
        if (_disposed) return;
        _reviewError = _strings.speechUnavailable;
        _reviewState = ReviewState.preview; // [다시 말하기]로 재시도
        // [상태관리] 오류 표시 알림
        notifyListeners();
        return;
      }
      if (_disposed) return;
      // [상태관리] 듣는 중으로 바꾸고 문장·초안 초기화
      _reviewState = ReviewState.listening;
      _confirmedText = '';
      _currentText = '';
      _draft = null;
      // [상태관리] 듣는 중 표시 알림
      notifyListeners();
      // [비동기] 10초 무응답 Timer 시작 → 만료되면 _onNoSpeech
      _resetTimer(_noSpeech, _onNoSpeech);
      // [수업:8장 실시간통신] 인식 시작: 결과는 _onText, 상태 변화는 _onStatus 콜백으로 들어온다.
      await _speech.start(
          onText: _onText,
          onStatus: _onStatus,
          localeId: _studentLocaleId,
          onError: _onSpeechError);
    } finally {
      _startingSpeech = false;
    }
  }

  /// [시연 고정] [흐름:시연대본 5] CAIN_SCRIPT=auto: 대본 사유 자막(interim) → 확정(segment) → 1초 뒤 정리(_finishListening)
  void _listenScript(SttRepository stt) {
    _reviewState = ReviewState.listening;
    _confirmedText = '';
    _currentText = '';
    _draft = null;
    notifyListeners();
    _scriptSub?.cancel();
    // 통화 대사(start)가 아니라 신청 사유(startReason): 통화 중 몇 번 말했는지와 상관없이 사유 대사
    _scriptSub = stt.startReason(lang: _studentLang).listen((e) {
      if (_disposed || _reviewState != ReviewState.listening) return;
      if (e.type == SttEventType.interim || e.type == SttEventType.segment) {
        _currentText = e.text;
        notifyListeners();
      }
      if (e.type == SttEventType.segment) {
        _resetTimer(const Duration(seconds: 1), _finishListening);
      }
    });
  }

  /// [흐름:신청서작성 3] [수업:8장 실시간통신] 음성 인식 결과 콜백
  /// 다음 단계: 5초 동안 새 단어가 없으면 Timer → _finishListening()
  void _onText(String words, bool isFinal) {
    if (_disposed || _reviewState != ReviewState.listening) return;
    if (words.trim().isEmpty) return; // [강의 밖] 빈 결과 무시 (CallViewModel과 같은 이유)
    // [상태관리] 확정 문장 + 최신 인식 문장으로 교체
    _currentText = '$_confirmedText $words'.trim();
    _reviewError = null;
    // [상태관리] 인식 문장 표시 알림
    notifyListeners();
    // [비동기] 침묵 Timer를 5초로 다시 건다.
    _resetTimer(_silence, _finishListening);
  }

  /// [흐름:신청서작성 3] [수업:8장 실시간통신] 음성 인식 상태 콜백. 'done'이면 문장을 확정하고 다시 듣기
  void _onStatus(String status) {
    if (_disposed) return;
    if (status == 'done' && _reviewState == ReviewState.listening) {
      // [강의 밖] 통화와 동일하게 엔진 종료가 정리된 뒤 한 번만 재시작한다.
      _listenRestart?.cancel();
      _listenRestart = Timer(const Duration(milliseconds: 500), () async {
        if (_disposed ||
            _reviewState != ReviewState.listening ||
            _speech.speech.isListening) {
          return;
        }
        _confirmedText = _currentText;
        await _speech.start(
            onText: _onText,
            onStatus: _onStatus,
            localeId: _studentLocaleId,
            onError: _onSpeechError);
      });
    }
  }

  // [강의 밖] 권한/엔진 오류는 다시 말하기가 가능한 상태로 돌린다.
  void _onSpeechError() {
    if (_disposed || _reviewState != ReviewState.listening) return;
    _listenRestart?.cancel();
    _timer?.cancel();
    _reviewState = ReviewState.preview;
    _reviewError = _strings.speechUnavailable;
    _speech.stop();
    notifyListeners();
  }

  /// [흐름:신청서작성 3] [비동기] 5초 침묵 Timer 만료 → 듣기를 끝낸다.
  /// 이전 단계: _onText()가 건 Timer → 다음 단계: _polish() [흐름:신청서작성 4]
  Future<void> _finishListening() async {
    if (_reviewState != ReviewState.listening) return;
    _reviewState = ReviewState.polishing; // 상태를 먼저 바꾸고
    // [상태관리] 정리 중 표시 알림
    notifyListeners();
    // [비동기] 음성 인식 정지를 기다린다.
    await _speech.stop(); //               그다음 stop
    await _scriptStt?.stop();
    if (_disposed) return;
    // [흐름:신청서작성 4] AI로 문장 정리
    await _polish();
  }

  /// [흐름:신청서작성 3] [비동기] 10초 무응답 Timer 만료 → 질문을 다시 재생한다.
  /// 이전 단계: _startListening()의 _resetTimer(_noSpeech, _onNoSpeech) → 다음 단계: _ask()
  Future<void> _onNoSpeech() async {
    if (_reviewState != ReviewState.listening || _currentText.isNotEmpty) {
      return;
    }
    _reviewState = ReviewState.asking; // 듣기를 끝내고 질문을 다시 재생
    // [상태관리] 질문 중 표시 알림
    notifyListeners();
    // [비동기] 음성 인식 정지를 기다린다.
    await _speech.stop();
    if (_disposed || _reviewState != ReviewState.asking) return;
    // [흐름:신청서작성 3] 질문 다시
    await _ask();
  }

  /// [비동기] [수업:8장 실시간통신] 침묵 Timer 하나를 다시 건다.
  /// 호출하는 곳: _startListening()(10초 → _onNoSpeech), _onText()(5초 → _finishListening)
  void _resetTimer(Duration duration, void Function() onTimeout) {
    // [비동기] 이전 Timer 취소
    _timer?.cancel();
    // [비동기] duration 뒤 onTimeout을 한 번 실행하는 Timer
    _timer = Timer(duration, onTimeout);
  }

  /// [흐름:신청서작성 4] [AI] [비동기]
  /// 이전 단계: _finishListening() / retryPolish()
  /// 다음 단계: preview → 화면 [맞아요] _FormWorkBodyState._confirm() → confirm() [흐름:신청서작성 5] / [다시 시도] retryPolish() / [다시 말하기] retell()
  /// polishReason → 미리보기. 실패하면 인식 문장을 유지하고 오류 문구
  /// [시험:Q32] _polish → TranslationRepository.polishReason(_currentText, from: _studentLang) → ReasonDraft → ReviewState.preview
  Future<void> _polish() async {
    _reviewState = ReviewState.polishing;
    _reviewError = null;
    // [상태관리] 정리 중 표시 알림
    notifyListeners();
    try {
      // [AI] [비동기] TranslationRepository.polishReason: Api면 AI가 JSON {korean, backTranslation} → ReasonDraft, Demo면 대체 결과
      // [시험:Q32] 신청 사유 정리 호출 (한국어 정리 korean + 영어 역번역 backTranslation)
      final draft =
          await _translation.polishReason(_currentText, from: _studentLang);
      if (_disposed) return;
      // [상태관리] 정리된 사유 초안 저장
      _draft = draft;
    } catch (e) {
      // [AI] 실패: AI 오류 문구(_aiError), 인식 문장은 유지
      _reviewError = _aiError(e, _strings.reasonPolishFailed);
    } finally {
      // [비동기] finally: dispose가 아니면 preview로 바꾸고 알림
      if (!_disposed) {
        _reviewState = ReviewState.preview;
        // [상태관리] 미리보기 표시 알림
        notifyListeners();
      }
    }
  }

  /// [AI] [통신] [수업:5장 생성형AI] [수업:6장 비동기HTTP]
  /// AI 호출 오류 문구 (CallViewModel과 같은 분기, 6장 상태 코드):
  /// 키 없음(noKey) / 400·401 키 오류(invalidKey) / 403 차단(blocked) / 429 사용량 초과(quota) / 404 모델(model) / 시간 초과 / 그 밖은 원래 문구
  /// [시험:Q44] 신청 사유 정리 실패 때 _reviewError로 화면에 보이는 오류 문구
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

  /// [흐름:신청서작성 4] FormWorkScreen [다시 시도] 버튼(onPressed: vm.retryPolish)에서 호출
  /// 정리 실패 후 [다시 시도]: 같은 문장을 다시 정리 (문장이 없으면 다시 듣기)
  Future<void> retryPolish() async {
    if (_reviewState != ReviewState.preview || _disposed) return;
    if (_currentText.isEmpty) {
      await retell();
      return;
    }
    await _polish();
  }

  /// [흐름:신청서작성 4] FormWorkScreen [다시 말하기] 버튼(onPressed: vm.retell)에서 호출 → _startListening()
  /// [다시 말하기]: 질문 없이 바로 다시 듣기
  Future<void> retell() async {
    if (_reviewState != ReviewState.preview || _disposed) return;
    _draft = null;
    _reviewError = null;
    await _startListening();
  }

  /// [흐름:신청서작성 5] [통신] [비동기]
  /// 이전 단계: _FormWorkBodyState._confirm()의 _formKey validate → vm.confirm(extraValues)
  /// 다음 단계: FormRepository.saveStudentAnswers → drafted → 화면 _openReview() → FormReviewScreen [흐름:신청서작성 6]
  /// [맞아요]: fields.reason(source student) + 다른 빈 칸 → status drafted
  /// [시험:Q33] [That's right] → confirm(extraValues) → FormRepository.saveStudentAnswers → ReviewState.drafted
  Future<void> confirm(Map<String, String> extraValues) async {
    final draft = _draft;
    // [비동기] 초안이 없거나 미리보기 상태가 아니면 무시 (중복 저장 차단)
    if (draft == null || _reviewState != ReviewState.preview || _disposed) {
      return;
    }
    // [상태관리] 저장 중으로 바꾸고 알림
    _reviewState = ReviewState.saving;
    _reviewError = null;
    // [상태관리] 저장 중 표시 알림
    notifyListeners();
    try {
      // [통신] [비동기] 사유(korean) + 비어 있지 않은 키보드 입력값 저장을 기다린다.
      // [시험:Q33] FormRepository.saveStudentAnswers(callId, {reason + 추가 칸})
      await _forms.saveStudentAnswers(callId, {
        'reason': draft.korean,
        for (final entry in extraValues.entries)
          if (entry.value.trim().isNotEmpty) entry.key: entry.value.trim(),
      });
      // [비동기] await 뒤 dispose 확인
      if (_disposed) return;
      // [흐름:신청서작성 5] 저장 완료 → drafted (화면이 FormReviewScreen으로 이동)
      // [시험:Q33] 저장 성공 → ReviewState.drafted
      _reviewState = ReviewState.drafted;
    } catch (_) {
      // [비동기] 실패: 저장 실패 문구, 미리보기로 되돌림
      if (_disposed) return;
      _reviewError = _strings.answersSaveFailed;
      _reviewState = ReviewState.preview; // 미리보기·입력 유지
    } finally {
      // [상태관리] [비동기] finally: _disposed가 아니면 notifyListeners
      if (!_disposed) notifyListeners();
    }
  }

  // [수업:4장 상태관리] dispose: 화면을 나가면 ChangeNotifierProvider가 호출 → 자원 해제
  @override
  void dispose() {
    _listenRestart?.cancel();
    // [비동기] 이후 콜백·notifyListeners 차단
    _disposed = true;
    // [비동기] [수업:8장 실시간통신] Timer cancel, StreamSubscription 3개(_formSub, _stepSub, _scriptSub) cancel
    _timer?.cancel();
    _formSub?.cancel();
    _stepSub?.cancel();
    _scriptSub?.cancel();
    // 음성 인식·음성 재생 정지
    _speech.stop();
    _voice.stop();
    super.dispose();
  }
}
