// ===== [구조] call_screen.dart =====
// 역할: 학생·담당자 두 폰이 차례대로 말하고(음성 인식) AI 번역을 듣는 통역 통화 화면(장면 02~04).
//       통합 화면: 대화(실시간 자막·최근 번역 말풍선)와 원본 양식 신청서(항상 펼침)를 양쪽 폰이 한 화면에서 동시에 본다.
// 계층: View
// 누가 나를 쓰나: ScholarshipInquiryScreen _InquiryBodyState._startCall()(role 'student'), StaffWaitingScreen _WaitingBody._accept()(role 'staff')
// 내가 쓰는 것: CallViewModel·CallState, CallRepository·TranslationRepository·VoiceRepository·FormRepository·SttRepository·NoticeRepository·ScriptRepository(read로 주입),
//              kStudentLang(영어 고정)·kAiForm·kLiveStt·kScriptOn·kScriptAuto, FormOverlayView·NoticeCheckingRow(CAIN_FORM=api)·FormLivePanel(demo), CallSummaryScreen, CallMessage, AnalysisResult
// 관련 흐름: [흐름:통역통화 3] [흐름:통역통화 8] [흐름:통화요약 1] [흐름:신청서작성 1]
// 수업 개념: [수업:2장 Dart] [수업:3장 레이아웃] [수업:4장 상태관리] [수업:7장 Provider MVVM] [수업:8장 실시간통신]
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_strings.dart';
import '../app_theme.dart';
import '../models/analysis_result.dart';
import '../models/call_message.dart';
import '../repositories/call_repository.dart';
import '../repositories/form_repository.dart';
import '../repositories/notice_repository.dart';
import '../repositories/script_repository.dart';
import '../repositories/stt_repository.dart';
import '../repositories/translation_repository.dart';
import '../repositories/voice_repository.dart';
import '../viewmodels/call_view_model.dart';
import '../widgets/form_live_panel.dart';
import '../widgets/form_overlay_view.dart';
import 'call_summary_screen.dart';

/// 장면 02~04 통화 화면: 연결 → 차례대로 듣기·번역·재생 → 종료
/// [구조] StatelessWidget. 생성자로 callId(통화방 id)와 role('student' | 'staff')을 받는다
/// 결과: 학생 쪽은 요약 화면에서 'home'이 오면 pop(context, 'home'), 담당자 쪽은 값 없이 pop
class CallScreen extends StatelessWidget {
  final String callId;
  final String role; // 'student' | 'staff'

  const CallScreen({super.key, required this.callId, required this.role});

  @override
  Widget build(BuildContext context) {
    // 7장: ChangeNotifierProvider(create:)로 ViewModel 수명을 화면에 맞춤
    // [상태관리] [흐름:통역통화 3] ChangeNotifierProvider(create: CallViewModel..start())
    // start → watchCall/watchMessages/watchForm(양쪽 폰), aiForm이면 watchAnalysis도 listen [수업:8장 실시간통신]. 화면이 닫히면 Provider가 dispose → 구독 해제
    // [시험:Q14][시험:Q43] CallScreen.build()의 ChangeNotifierProvider(create: (context) => CallViewModel(...)..start()): 화면이 닫히면 Provider가 dispose()
    return ChangeNotifierProvider(
      create: (context) => CallViewModel(
        callRepo: context.read<CallRepository>(),
        translation: context.read<TranslationRepository>(),
        voice: context.read<VoiceRepository>(),
        formRepo: context.read<FormRepository>(),
        callId: callId,
        role: role,
        locale: role == 'student' ? kStudentLang : 'ko', // [시연 고정] 오류 문구도 통화 화면 언어와 같게
        aiForm: kAiForm, // [흐름:요구사항분석 1] CAIN_FORM=api면 AI 분석 + 양쪽 카드
        // [흐름:통역통화 5] CAIN_STT=live면 Gemini Live 연속 받아쓰기(문장 단위 전송), device면 null → 기존 SpeechService
        // [시연 고정] CAIN_SCRIPT=auto는 항상 대본 받아쓰기(ScriptSttRepository)
        stt: kLiveStt || kScriptAuto ? context.read<SttRepository>() : null,
        scriptAuto: kScriptAuto,
        autoAdvance: kScriptAuto && kScriptInterval > 0
            ? const Duration(seconds: kScriptInterval)
            : null,
        notices: context.read<NoticeRepository>(), // [흐름:요구사항분석 2] 공지 이름이 들리면 '확인 중' 카드
        // [흐름:통역통화 8] [시연 고정] CAIN_SCRIPT: 학생 마지막 대사(endsCall) 재생 뒤 담당자 폰이 통화를 자동으로 끝낸다
        closesCall: kScriptOn ? (text) => scriptClosesCall(context.read<ScriptRepository>(), text) : null,
      )..start(),
      child: const _CallBody(),
    );
  }
}

class _CallBody extends StatefulWidget {
  const _CallBody();

  @override
  State<_CallBody> createState() => _CallBodyState();
}

class _CallBodyState extends State<_CallBody> {
  // [상태관리] _vm: initState에서 read로 한 번 잡아 둔 ViewModel (addListener/removeListener용)
  // _handledEnd: 종료 이동을 한 번만 하기 위한 플래그 / _scroll: 대화 영역을 최신 말풍선·자막으로 내리는 스크롤
  late final CallViewModel _vm;
  bool _handledEnd = false;
  final _scroll = ScrollController();
  String _lastTranscript = '';

  /// [흐름:통역통화 3] [상태관리] [수업:4장 상태관리] initState: addListener(_onVmChanged) 등록
  @override
  void initState() {
    super.initState();
    // [강의 밖] 7장 ChangeNotifier.addListener: 종료 순간에 한 번만 화면 이동을 하기 위해
    // (ViewModel은 Navigator를 쓸 수 없으므로 화면이 상태 변화를 듣고 이동한다)
    _vm = context.read<CallViewModel>();
    // [상태관리] notifyListeners가 올 때마다 _onVmChanged 호출 (build 재빌드와 별개로 "종료 이벤트"를 받는 용도)
    // [시험:Q23] _CallBodyState.initState()에서 addListener(_onVmChanged)
    _vm.addListener(_onVmChanged);
  }

  /// [수업:4장 상태관리] dispose: removeListener로 리스너 해제 (ViewModel 자체는 Provider가 dispose)
  @override
  void dispose() {
    _vm.removeListener(_onVmChanged);
    _scroll.dispose();
    super.dispose();
  }

  /// [흐름:통역통화 8] [상태관리] 상태가 CallState.ended가 되는 순간 한 번만 화면 이동
  /// 학생 → _openSummary() / 담당자 → _returnToWaiting()
  /// 이전 단계: CallViewModel.end() → _onRoom → _endLocal() → 다음 단계: [흐름:통화요약 1] _openSummary()
  /// [시험:Q23] state == CallState.ended이면 학생은 _openSummary(), 담당자는 _returnToWaiting() (화면 이동은 View가 맡는다)
  void _onVmChanged() {
    final transcript = '${_vm.messages.length}:${_vm.currentText}';
    if (_lastTranscript != transcript) {
      _lastTranscript = transcript;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients) {
          _scroll.animateTo(_scroll.position.maxScrollExtent,
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut);
        }
      });
    }
    if (_handledEnd || _vm.state != CallState.ended) return;
    _handledEnd = true;
    // [시험:Q23] 역할별 이동: 'student' → _openSummary() / 'staff' → _returnToWaiting()
    if (_vm.role == 'student') {
      _openSummary();
    } else {
      _returnToWaiting();
    }
  }

  /// 학생: 요약 화면. 'home'이면 위로 전달
  /// [흐름:통화요약 1] [화면이동] 생성자로 callId 전달, pop으로 String('home')을 돌려받는다
  /// 이전 단계: [흐름:통역통화 8] _onVmChanged() → 다음 단계: [흐름:통화요약 2] _CallSummaryScreenState._load()
  Future<void> _openSummary() async {
    // [화면이동] [비동기] await Navigator.push<String>(CallSummaryScreen(callId))
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => CallSummaryScreen(callId: _vm.callId)),
    );
    if (!mounted) return;
    // [화면이동] 'home'이면 통화 화면도 pop(context, 'home') → ScholarshipInquiryScreen으로 전달
    if (result == 'home') Navigator.pop(context, 'home');
  }

  /// 담당자: "통화가 종료되었어요" 표시 후 2초 뒤 대기 화면으로
  /// [흐름:통역통화 8] [비동기] [화면이동] Future.delayed 2초 → mounted 확인 → 값 없이 pop → StaffWaitingScreen
  Future<void> _returnToWaiting() async {
    await Future.delayed(const Duration(seconds: 2));
    if (!mounted) return;
    Navigator.pop(context);
  }

  String _duration(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  /// CallState별 상태 문구: connecting(연결 중) / listening(🎤 듣는 중) / translating(⏳ 번역 중)
  /// waitingOther(상대 차례) / playing(번역 재생) / ended(종료). introPlaying이면 안내 음성 문구가 우선
  String _stateLabel(AppStrings strings, CallViewModel vm) {
    if (vm.state == CallState.ended) return strings.callEnded;
    if (!vm.online) return strings.reconnectingCall;
    if (vm.introPlaying) return '🔊 ${strings.introPlaying}';
    if (vm.room?.status == 'talking' && !vm.bothReady) {
      return strings.waitingReady;
    }
    // [시험:Q15] CallState 값: connecting, ready, listening, translating, waitingOther, playing, ended
    switch (vm.state) {
      case CallState.ready:
        return strings.yourTurn;
      case CallState.connecting:
        return strings.callConnecting;
      case CallState.listening:
        return '🎤 ${strings.talkSpeaking}';
      case CallState.translating:
        return '⏳ ${strings.translatingNow}';
      case CallState.waitingOther:
        final speaker = vm.room?.turn == 'student'
            ? strings.roleStudent
            : strings.roleStaff;
        return '${strings.waitingOtherTurn} · $speaker';
      case CallState.playing:
        return '🔊 ${strings.playingTranslation}';
      case CallState.ended:
        return strings.callEnded;
    }
  }

  /// [수업:3장 레이아웃] 통합 통화 화면 (학생·담당자 공용). 위젯 트리: Scaffold(AppBar: 언어쌍 + 통화 시간) > SafeArea > Column[
  ///   1. _StatusBar: 통화 상태 문구 + '말하는 중/듣는 중' + 오류·알림 한 줄
  ///   2. Expanded(flex 38) 대화 영역: 찾은 서류 카드(한 줄, 탭하면 펼침) + 최근 상대 번역 말풍선 1~2개 + 내 실시간 자막(▌)
  ///   3. Expanded(flex 55) 신청서 영역: 원본 양식 오버레이(항상 펼침, 양쪽 폰. 학생은 영어 라벨)
  ///   4. 하단: 음소거 · [말하기 시작]/[말 끝내기] · 종료 (종료 후: 요약 보기 / 나가기) ]
  /// 버튼을 눌러야 양식이 보이는 구조는 없다: 대화와 신청서 작성이 한 화면에 동시에 보인다
  @override
  Widget build(BuildContext context) {
    final strings = AppStrings(context.watch<CallViewModel>().myLanguage);
    // [상태관리] watch: 상태·메시지·자막·통화 시간(Timer.periodic 1초)·신청서가 바뀔 때마다 재빌드
    // [시험:Q43] context.watch<CallViewModel>(): notifyListeners마다 통화 화면 재빌드
    final vm = context.watch<CallViewModel>();
    final ended = vm.state == CallState.ended;

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: Text(vm.languagePair),
        actions: [
          if (vm.state != CallState.connecting)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                  child: Text(_duration(vm.seconds),
                      style: const TextStyle(fontSize: 16))),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // 1. 상단 바: 통화 상태, 통화 시간(AppBar), 말하는 중/듣는 중
            _StatusBar(vm: vm, strings: strings, label: _stateLabel(strings, vm)),

            // 2. 대화 영역 (약 38%)
            Expanded(
              flex: 38,
              child: _ConversationArea(vm: vm, strings: strings, scroll: _scroll),
            ),
            const Divider(height: 1),

            // 3. 신청서 영역 (약 55%): 원본 양식 오버레이를 항상 펼쳐 둔다 (양쪽 폰)
            // [흐름:신청서작성 1] [수업:8장 실시간통신] vm.form: form/current 구독 값 → 칸이 채워질 때 타이핑 + 강조 + 자동 스크롤
            // [흐름:요구사항분석 5] 서류를 찾기 전(revealed false)에는 '서류를 찾는 중…' 한 줄만, 찾으면 카드 → 양식 순서로 나타난다
            Expanded(
              flex: 55,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                child: vm.aiForm
                    // [시험:Q27] vm.formRevealed(form/current의 revealed)를 _FormArea에 넘긴다
                    ? _FormArea(vm: vm, strings: strings, loaded: vm.form != null, revealed: vm.formRevealed)
                    // CAIN_FORM=demo: 키워드 규칙 패널 (항상 펼침)
                    : FormLivePanel(form: vm.form, strings: strings),
              ),
            ),

            // 4. 하단 버튼
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
              child: ended
                  ? SizedBox(
                      width: double.infinity,
                      // 학생은 요약 화면에서 뒤로 돌아온 경우 다시 요약을 볼 수 있게
                      child: vm.role == 'student'
                          // [화면이동] 학생: [요약 보기] → _openSummary()
                          ? FilledButton(
                              onPressed: _openSummary,
                              child: Text(strings.viewSummary))
                          // [화면이동] 담당자: [나가기] → 값 없이 pop
                          : FilledButton(
                              onPressed: () => Navigator.pop(context),
                              child: Text(strings.leaveCall)),
                    )
                  : Row(
                      children: [
                        // [상태관리] 음소거 토글 → CallViewModel.toggleMute()
                        IconButton.filledTonal(
                          tooltip: strings.mute,
                          onPressed: vm.toggleMute,
                          icon: Icon(vm.muted ? Icons.mic_off : Icons.mic),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                            // CAIN_STT=live: 듣는 중에는 언제든 [말 끝내기] (말한 문장은 이미 하나씩 전송 중)
                            // [시험:Q16] 말하기 버튼 onPressed: ready(+online·음소거 아님)면 vm.startSpeaking, listening(+liveStt이거나 자막 있음)이면 vm.finishSpeaking, 그 밖은 null
                            onPressed:
                                vm.state == CallState.ready && vm.online && !vm.muted
                                    ? vm.startSpeaking
                                    : vm.state == CallState.listening &&
                                            (vm.liveStt || vm.currentText.isNotEmpty)
                                        ? vm.finishSpeaking
                                        : null,
                            icon: Icon(vm.state == CallState.listening
                                ? (vm.liveStt ? Icons.stop_circle : Icons.send)
                                : Icons.mic),
                            label: Text(vm.state == CallState.listening
                                ? (vm.liveStt ? strings.endTurn : strings.sendSpeech)
                                : vm.scriptAuto
                                    ? strings.nextScriptLine // [시연 고정] CAIN_SCRIPT=auto
                                    : strings.startSpeaking),
                          ),
                        ),
                        const SizedBox(width: 8),
                        // [흐름:통역통화 8] [종료] → CallViewModel.end() → CallRepository.end(status 'ended'). 종료 처리 중에는 비활성화
                        IconButton.filled(
                          tooltip: strings.endCall,
                          style: IconButton.styleFrom(backgroundColor: Colors.red),
                          onPressed: vm.isEnding ? null : vm.end,
                          icon: const Icon(Icons.call_end),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 3. 신청서 영역 (CAIN_FORM=api): 서류를 찾기 전에는 '대화를 듣고 필요한 서류를 찾는 중…'(작은 진행 표시)만.
/// revealed가 false → true로 바뀌면 찾은 서류 카드가 먼저 나타나고(대화 영역), 잠시 뒤 원본 양식이 부드럽게 나타나며
/// 인적사항 6칸 → 그 사이 대화로 나온 칸 순서로 한 칸씩 타이핑된다 (FormOverlayView.typeInitialValues)
/// 화면을 열 때 이미 공개된 상태면 기다리지 않고 바로 보여 준다
/// [시험:Q27] _FormArea: revealed가 true가 되면 FormOverlayView를 그린다 (그 전에는 '확인 중' 또는 '서류 찾는 중')
class _FormArea extends StatefulWidget {
  final CallViewModel vm;
  final AppStrings strings;
  final bool loaded; // 신청서(form/current)를 한 번이라도 받았는지
  final bool revealed;

  const _FormArea({required this.vm, required this.strings, required this.loaded, required this.revealed});

  @override
  State<_FormArea> createState() => _FormAreaState();
}

class _FormAreaState extends State<_FormArea> {
  static const _afterCard = Duration(milliseconds: 600); // 카드가 나타난 뒤 양식이 나타나기까지
  late bool _show = widget.revealed; // [상태관리] 양식을 그리는지
  bool _typeIn = false; // 이번에 공개되어 처음 값부터 타이핑할지
  Timer? _timer;

  /// [수업:4장 상태관리] didUpdateWidget: revealed가 false → true로 바뀐 순간 한 번만 Timer로 양식을 보여 준다
  /// 처음 받은 신청서가 이미 공개 상태면(다시 연 통화·이전 문서) 기다리거나 타이핑하지 않고 바로 보여 준다
  /// [시험:Q27] revealed false → true 순간: 600ms 뒤 _show·_typeIn을 true로 (setState)
  @override
  void didUpdateWidget(covariant _FormArea oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_show || !widget.revealed || oldWidget.revealed) return;
    if (!oldWidget.loaded) {
      _show = true; // 바로 아래 build에서 그린다
      return;
    }
    _timer?.cancel();
    _timer = Timer(_afterCard, () {
      if (!mounted) return;
      setState(() {
        _show = true;
        _typeIn = true;
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    // [강의 밖] AnimatedSwitcher + FadeTransition·SizeTransition: '찾는 중' 한 줄 → 양식으로 부드럽게 바뀐다
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 600),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SizeTransition(sizeFactor: animation, alignment: Alignment.topCenter, child: child),
      ),
      child: _show
          // [시험:Q27][시험:Q28] _show면 FormOverlayView(form: vm.form, typeInitialValues: _typeIn)를 그린다
          ? FormOverlayView(
              key: const ValueKey('formOverlay'),
              form: widget.vm.form,
              strings: strings,
              showEnglishLabels: widget.vm.role == 'student', // 학생: 한국어 라벨 아래 영어 / 담당자: 한국어만
              typeInitialValues: _typeIn,
            )
          : widget.vm.checkingNotice != null
              // [흐름:요구사항분석 2] 장학금 이름이 들리면 '확인 중' 점선 상자 (공개 전, 내 화면)
              ? Padding(
                  key: const ValueKey('checkingNotice'),
                  padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 4),
                  child: NoticeCheckingRow(title: widget.vm.checkingNotice!, strings: strings),
                )
              : Padding(
              key: const ValueKey('findingDocuments'),
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(
                      width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(strings.findingDocuments,
                        style: const TextStyle(fontSize: 14, color: AppTheme.textSecondary)),
                  ),
                ],
              ),
            ),
    );
  }
}

/// 1. 상단 바: 상태 문구 + '말하는 중/듣는 중' 표시 + (진행 바, 음소거, 오류·[다시 시도], 알림 한 줄)
class _StatusBar extends StatelessWidget {
  final CallViewModel vm;
  final AppStrings strings;
  final String label;

  const _StatusBar({required this.vm, required this.strings, required this.label});

  @override
  Widget build(BuildContext context) {
    final ended = vm.state == CallState.ended;
    final speaking = vm.state == CallState.listening;
    return Container(
      width: double.infinity,
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w700, color: AppTheme.primary)),
              ),
              if (!ended && vm.state != CallState.connecting)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: (speaking ? Colors.red : AppTheme.primary).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                      speaking ? '🎤 ${strings.talkSpeaking}' : '🔊 ${strings.talkHearing}',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: speaking ? Colors.red : AppTheme.primary)),
                ),
            ],
          ),
          if (vm.state == CallState.connecting || vm.state == CallState.translating) ...[
            const SizedBox(height: 6),
            const LinearProgressIndicator(),
          ],
          if (vm.muted && !ended)
            Text(strings.mutedNow, style: const TextStyle(color: AppTheme.warning)),
          // [시험:Q44] 통화 화면 오류 문구(vm.error, CallViewModel._aiError·_fail이 만든 문구)와 [다시 시도](vm.canRetry → vm.retry)
          if (vm.error != null)
            Text(vm.error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
          if (vm.canRetry) TextButton(onPressed: vm.retry, child: Text(strings.retry)),
          // [상태관리] 통역을 막지 않는 알림 한 줄: 받아쓰기 전환 · AI 분석 실패(규칙 대체) · 패널 저장 실패
          if (vm.notice != null && !ended)
            Text(vm.notice!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, color: AppTheme.warning)),
          if (const bool.fromEnvironment('CAIN_DEMO'))
            Text(strings.demoCallWarning, style: const TextStyle(color: AppTheme.warning)),
        ],
      ),
    );
  }
}

/// 2. 대화 영역: 찾은 서류 카드(한 줄) → 최근 말풍선(상대 번역 1~2개 + 그 뒤 내 발화) → 내 실시간 자막(▌)
/// [흐름:통역통화 5] 자막은 받아쓰기 중간 결과(interim)를 문장 끝을 기다리지 않고 바로 보여 준다 (실제로 말한 내용만)
class _ConversationArea extends StatelessWidget {
  final CallViewModel vm;
  final AppStrings strings;
  final ScrollController scroll;

  const _ConversationArea({required this.vm, required this.strings, required this.scroll});

  /// 최근 상대 발화 2개 + 그 뒤에 보낸 내 발화 (sequence 순)
  List<CallMessage> _recent() {
    final all = vm.messages;
    final others = all.where((m) => m.speaker != vm.role).toList();
    final shownOthers = others.length > 2 ? others.sublist(others.length - 2) : others;
    final lastOtherSeq = others.isEmpty ? -1 : others.last.sequence;
    final mine = all.where((m) => m.speaker == vm.role && m.sequence > lastOtherSeq).toList();
    return [...shownOthers, ...mine]..sort((a, b) => a.sequence.compareTo(b.sequence));
  }

  @override
  Widget build(BuildContext context) {
    final listening = vm.state == CallState.listening;
    final recent = _recent();
    return ListView(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      children: [
        // [흐름:요구사항분석 5] 양쪽 폰: 찾은 서류 카드 (한 줄로 접힘, 누르면 펼침). 서류를 찾은 뒤(revealed)에만 부드럽게 나타난다
        // [강의 밖] AnimatedSwitcher: 자식이 바뀌면 페이드로 바꿔 그린다
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 500),
          child: vm.aiForm && vm.formRevealed && vm.analysis?.notice != null
              ? _FoundNoticeCard(
                  key: ValueKey(vm.analysis!.noticeId),
                  analysis: vm.analysis!,
                  strings: strings,
                  lang: vm.myLanguage,
                )
              : const SizedBox.shrink(),
        ),
        if (vm.room?.status == 'talking' && vm.messages.isEmpty && !listening)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(vm.introText,
                style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
          ),
        // [수업:8장 실시간통신] vm.messages: watchMessages(snapshots)로 받은 발화 목록. 내 발화는 오른쪽 정렬
        // [시험:Q18] vm.messages(CallViewModel._messages)에서 고른 최근 말풍선
        for (final m in recent)
          CallMessageBubble(message: m, isMine: m.speaker == vm.role, strings: strings),
        // 내가 말하는 중인 문장: 중간 결과가 늘어나고 끝에 커서(▌)
        if (listening || vm.currentText.isNotEmpty)
          Align(
            alignment: Alignment.centerRight,
            child: Container(
              key: const ValueKey('liveCaption'),
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: AppTheme.primary, width: 1.5),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                // [시험:Q17] vm.currentText(CallViewModel._currentText): 지금 말하는 중인 자막
                vm.currentText.isEmpty ? '${strings.liveCaptionHint} ▌' : '${vm.currentText} ▌',
                style: const TextStyle(fontSize: 17, color: AppTheme.textPrimary),
              ),
            ),
          ),
      ],
    );
  }
}

/// [흐름:요구사항분석 5] '찾은 서류' 카드: 한 줄(🔎 제목 · 확신도)로 접혀 있고, 누르면 마감·필요 서류·확인할 것까지 펼친다
/// 서류가 바뀌면(intentChanged) "다른 서류를 찾았어요" 안내. 자동 작성 양식이 없는 공지는 원문 확인 안내
class _FoundNoticeCard extends StatefulWidget {
  final AnalysisResult analysis;
  final AppStrings strings;
  final String lang;

  const _FoundNoticeCard(
      {super.key, required this.analysis, required this.strings, required this.lang});

  @override
  State<_FoundNoticeCard> createState() => _FoundNoticeCardState();
}

class _FoundNoticeCardState extends State<_FoundNoticeCard> {
  bool _open = false; // [상태관리] 탭 → setState로 펼치기·접기

  @override
  Widget build(BuildContext context) {
    final analysis = widget.analysis;
    final strings = widget.strings;
    final notice = analysis.notice!;
    final deadline = notice.deadline?.toLocal();
    final percent = (analysis.confidence * 100).round();
    return InkWell(
      onTap: () => setState(() => _open = !_open),
      child: Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
              color: analysis.intentChanged ? AppTheme.warning : AppTheme.primary),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '🔎 ${analysis.intentChanged ? strings.foundDifferentNotice : strings.foundNotice} · ${notice.titleFor(widget.lang)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ),
                Text(strings.noticeConfidence(percent),
                    style: TextStyle(
                        fontSize: 12,
                        color: analysis.confidence >= AnalysisResult.confirmThreshold
                            ? AppTheme.primary
                            : AppTheme.warning)),
                Icon(_open ? Icons.expand_less : Icons.expand_more, size: 18),
              ],
            ),
            if (_open) ...[
              if (deadline != null)
                Text(
                    '${strings.noticeDeadline}: ${deadline.month}/${deadline.day} ${deadline.hour.toString().padLeft(2, '0')}:${deadline.minute.toString().padLeft(2, '0')}',
                    style: const TextStyle(fontSize: 13)),
              if (notice.documents.isNotEmpty)
                Text('${strings.noticeDocuments}: ${notice.documents.join(', ')}',
                    style: const TextStyle(fontSize: 13)),
              if (notice.templateId == null)
                Text(strings.noticeNoTemplate,
                    style: const TextStyle(fontSize: 12, color: AppTheme.warning)),
              if (widget.lang == 'ko' && analysis.followUpQuestion != null)
                Text('${strings.followUpLabel}: ${analysis.followUpQuestion}',
                    style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
            ],
          ],
        ),
      ),
    );
  }
}

/// 발화 1개: 화자, 원문, 번역 자막
/// [수업:2장 Dart] message, isMine(내 발화 여부), strings를 생성자로 받는다
class CallMessageBubble extends StatelessWidget {
  final CallMessage message;
  final bool isMine;
  final AppStrings strings;

  const CallMessageBubble(
      {super.key,
      required this.message,
      required this.isMine,
      required this.strings});

  /// [수업:3장 레이아웃] 위젯 트리: Align(내 발화는 오른쪽) > Container > Column[화자, 원문, 번역문]
  @override
  Widget build(BuildContext context) {
    final speaker =
        message.speaker == 'student' ? strings.roleStudent : strings.roleStaff;
    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints:
            BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.8),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color:
              isMine ? AppTheme.primary.withValues(alpha: 0.08) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppTheme.divider),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(speaker,
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textSecondary)),
            const SizedBox(height: 4),
            Text(isMine ? message.original : message.translated,
                style:
                    const TextStyle(fontSize: 17, color: AppTheme.textPrimary)),
            const SizedBox(height: 6),
            Text(
                '#${message.sequence} · ${isMine ? (message.delivery == 'played' ? strings.playedByPeer : strings.sentToPeer) : (message.createdAt == null ? '' : TimeOfDay.fromDateTime(message.createdAt!.toLocal()).format(context))}',
                style: const TextStyle(
                    fontSize: 11, color: AppTheme.textSecondary)),
          ],
        ),
      ),
    );
  }
}
