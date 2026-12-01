import 'dart:async';
import 'package:flutter/foundation.dart';
import '../app_strings.dart';
import '../models/application_form.dart';
import '../models/scholarship.dart';
import '../repositories/call_repository.dart';
import '../repositories/form_repository.dart';
import '../repositories/scholarship_repository.dart';
import '../repositories/translation_repository.dart';
import '../repositories/voice_repository.dart';
import '../services/ai_text_service.dart';
import '../services/speech_service.dart';

/// 장면 06 정보 확인 단계 상태
enum ReviewState { idle, asking, listening, polishing, preview, saving, drafted }

/// 장면 05~06: 신청서 AI 작업 진행 + 부족한 정보(신청 사유) 받기와 확인
/// 7장 ChangeNotifier: private 상태 + getter, notifyListeners, _disposed
class ApplicationViewModel extends ChangeNotifier {
  final CallRepository _calls;
  final ScholarshipRepository _scholarships;
  final FormRepository _forms;
  final TranslationRepository _translation;
  final VoiceRepository _voice;
  final String callId;

  // 9장 15쪽: 장치 호출은 Service에 맡긴다
  final _speech = SpeechService();

  ApplicationViewModel({
    required CallRepository calls,
    required ScholarshipRepository scholarships,
    required FormRepository forms,
    required TranslationRepository translation,
    required VoiceRepository voice,
    required this.callId,
  })  : _calls = calls,
        _scholarships = scholarships,
        _forms = forms,
        _translation = translation,
        _voice = voice;

  static const stepCount = 3;
  static const _silence = Duration(seconds: 5); // 말하다가 멈춘 경우
  static const _noSpeech = Duration(seconds: 10); // 처음부터 아무 말도 없는 경우
  // 학생은 영어로 말한다 (통화와 같은 언어)
  static const _studentLang = 'en';
  static const _studentLocaleId = 'en_US';

  String _locale = 'en';
  ApplicationForm? _form;
  Scholarship? _scholarship;
  int _stepsDone = 0;
  String? _errorMessage;
  bool _disposed = false;
  StreamSubscription<ApplicationForm>? _formSub;
  StreamSubscription<FormStep>? _stepSub;

  // 장면 06
  ReviewState _reviewState = ReviewState.idle;
  List<String> _extraKeys = []; // 키보드로 받을 다른 빈 칸
  String _currentText = '';
  String _confirmedText = '';
  ReasonDraft? _draft;
  String? _reviewError;
  Timer? _timer;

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

  Future<void> start(String locale) async {
    _locale = locale;
    // 10장 32쪽: snapshots로 신청서 칸을 계속 받는다
    _formSub = _forms.watchForm(callId).listen(
      (form) {
        if (_disposed) return;
        _form = form;
        notifyListeners();
      },
      onError: (Object _) => _showError(_strings.formLoadFailed),
    );

    try {
      // 통화방의 scholarshipId → 데모 장학금(공지 링크)
      final room = await _calls.watchCall(callId).first;
      final all = await _scholarships.getAll();
      if (_disposed) return;
      Scholarship? found;
      for (final s in all) {
        if (s.id == room.scholarshipId) found = s;
      }
      if (found == null) {
        _showError(_strings.formLoadFailed);
        return;
      }
      _scholarship = found;
      notifyListeners();

      // AI 작업 진행 단계 (Demo: 한 단계씩)
      _stepSub = _forms.findForm(found.noticeUrl).listen(
        (step) {
          if (_disposed) return;
          if (step.done) _stepsDone = step.index + 1;
          notifyListeners();
        },
        onError: (Object _) => _showError(_strings.formLoadFailed),
      );
    } catch (_) {
      _showError(_strings.formLoadFailed);
    }
  }

  void _showError(String message) {
    if (_disposed) return;
    _errorMessage = message;
    notifyListeners();
  }

  // ───────── 장면 06: 부족한 정보 묻기 ─────────

  /// [다음: 정보 확인]: 빈 칸 계산 → 이미 초안이면 완료 상태, 아니면 신청 사유를 묻는다
  Future<void> startReview() async {
    if (_reviewState != ReviewState.idle || _disposed) return;
    final form = _form;
    if (form != null && form.status != 'filling') {
      _reviewState = ReviewState.drafted;
      notifyListeners();
      return;
    }
    // 이번 MVP는 reason만 음성으로 받고, 다른 빈 칸은 키보드 입력란
    _extraKeys = [
      for (final key in kFormFieldKeys)
        if (key != 'reason' && (form?.fields[key]?.isEmpty ?? true)) key,
    ];
    await _ask();
  }

  /// 질문 음성 → 재생이 끝난 뒤 듣기 (재생 중에는 마이크를 켜지 않음)
  Future<void> _ask() async {
    _reviewState = ReviewState.asking;
    _reviewError = null;
    notifyListeners();
    try {
      await _voice.speak(const AppStrings(_studentLang).reasonQuestion, lang: _studentLang);
    } catch (_) {
      // 질문 음성 실패는 화면 질문 문구로 대신한다
    }
    if (_disposed || _reviewState != ReviewState.asking) return;
    await _startListening();
  }

  // [이전 개념 복습: CallViewModel과 같은 듣기 규칙]
  // 9장 27~28쪽 listen + 최신 문장 교체, 5초 침묵이면 끝, 10초 무응답이면 다시 묻기,
  // 안드로이드 자동 종료 시 다시 듣기, 상태를 먼저 바꾼 뒤 stop()
  Future<void> _startListening() async {
    if (_disposed) return;
    if (!await _speech.prepare()) {
      if (_disposed) return;
      _reviewError = _strings.speechUnavailable;
      _reviewState = ReviewState.preview; // [다시 말하기]로 재시도
      notifyListeners();
      return;
    }
    if (_disposed) return;
    _reviewState = ReviewState.listening;
    _confirmedText = '';
    _currentText = '';
    _draft = null;
    notifyListeners();
    _resetTimer(_noSpeech, _onNoSpeech);
    await _speech.start(onText: _onText, onStatus: _onStatus, localeId: _studentLocaleId);
  }

  void _onText(String words, bool isFinal) {
    if (_disposed || _reviewState != ReviewState.listening) return;
    if (words.isEmpty) return; // [강의 밖] 빈 결과 무시 (CallViewModel과 같은 이유)
    _currentText = '$_confirmedText $words'.trim();
    _reviewError = null;
    notifyListeners();
    _resetTimer(_silence, _finishListening);
  }

  void _onStatus(String status) {
    if (_disposed) return;
    if (status == 'done' && _reviewState == ReviewState.listening) {
      _confirmedText = _currentText;
      _speech.start(onText: _onText, onStatus: _onStatus, localeId: _studentLocaleId);
    }
  }

  Future<void> _finishListening() async {
    if (_reviewState != ReviewState.listening) return;
    _reviewState = ReviewState.polishing; // 상태를 먼저 바꾸고
    notifyListeners();
    await _speech.stop(); //               그다음 stop
    if (_disposed) return;
    await _polish();
  }

  Future<void> _onNoSpeech() async {
    if (_reviewState != ReviewState.listening || _currentText.isNotEmpty) return;
    _reviewState = ReviewState.asking; // 듣기를 끝내고 질문을 다시 재생
    notifyListeners();
    await _speech.stop();
    if (_disposed || _reviewState != ReviewState.asking) return;
    await _ask();
  }

  void _resetTimer(Duration duration, void Function() onTimeout) {
    _timer?.cancel();
    _timer = Timer(duration, onTimeout);
  }

  /// polishReason → 미리보기. 실패하면 인식 문장을 유지하고 오류 문구
  Future<void> _polish() async {
    _reviewState = ReviewState.polishing;
    _reviewError = null;
    notifyListeners();
    try {
      final draft = await _translation.polishReason(_currentText, from: _studentLang);
      if (_disposed) return;
      _draft = draft;
    } catch (e) {
      _reviewError = _aiError(e, _strings.reasonPolishFailed);
    } finally {
      if (!_disposed) {
        _reviewState = ReviewState.preview;
        notifyListeners();
      }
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

  /// 정리 실패 후 [다시 시도]: 같은 문장을 다시 정리 (문장이 없으면 다시 듣기)
  Future<void> retryPolish() async {
    if (_reviewState != ReviewState.preview || _disposed) return;
    if (_currentText.isEmpty) {
      await retell();
      return;
    }
    await _polish();
  }

  /// [다시 말하기]: 질문 없이 바로 다시 듣기
  Future<void> retell() async {
    if (_reviewState != ReviewState.preview || _disposed) return;
    _draft = null;
    _reviewError = null;
    await _startListening();
  }

  /// [맞아요]: fields.reason(source student) + 다른 빈 칸 → status drafted
  Future<void> confirm(Map<String, String> extraValues) async {
    final draft = _draft;
    if (draft == null || _reviewState != ReviewState.preview || _disposed) return;
    _reviewState = ReviewState.saving;
    _reviewError = null;
    notifyListeners();
    try {
      await _forms.saveStudentAnswers(callId, {
        'reason': draft.korean,
        for (final entry in extraValues.entries)
          if (entry.value.trim().isNotEmpty) entry.key: entry.value.trim(),
      });
      if (_disposed) return;
      _reviewState = ReviewState.drafted;
    } catch (_) {
      if (_disposed) return;
      _reviewError = _strings.answersSaveFailed;
      _reviewState = ReviewState.preview; // 미리보기·입력 유지
    } finally {
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _formSub?.cancel();
    _stepSub?.cancel();
    _speech.stop();
    _voice.stop();
    super.dispose();
  }
}
