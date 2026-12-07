// ===== [구조] call_screen.dart =====
// 역할: 학생·담당자 두 폰이 차례대로 말하고(음성 인식) AI 번역을 듣는 통역 통화 화면(장면 02~04). 학생에게는 신청서 실시간 패널도 보인다.
// 계층: View
// 누가 나를 쓰나: ScholarshipInquiryScreen _InquiryBodyState._startCall()(role 'student'), StaffWaitingScreen _WaitingBody._accept()(role 'staff')
// 내가 쓰는 것: CallViewModel·CallState, CallRepository·TranslationRepository·VoiceRepository·FormRepository(read로 주입), kStudentLang(영어 고정), FormLivePanel, CallSummaryScreen, CallMessage
// 관련 흐름: [흐름:통역통화 3] [흐름:통역통화 8] [흐름:통화요약 1] [흐름:신청서작성 1]
// 수업 개념: [수업:2장 Dart] [수업:3장 레이아웃] [수업:4장 상태관리] [수업:7장 Provider MVVM] [수업:8장 실시간통신]
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_strings.dart';
import '../app_theme.dart';
import '../models/analysis_result.dart';
import '../models/call_message.dart';
import '../repositories/call_repository.dart';
import '../repositories/form_repository.dart';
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
    // start → watchCall/watchMessages(학생은 watchForm도) listen [수업:8장 실시간통신]. 화면이 닫히면 Provider가 dispose → 구독 해제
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
        stt: kUseSttRepository ? context.read<SttRepository>() : null,
        // [시연 고정] CAIN_SCRIPT=auto + CAIN_SCRIPT_AUTO_SEC>0이면 내 차례가 오고 그 초 뒤 다음 대사를 자동으로
        autoSpeakAfter: kScriptAuto && kScriptAutoSec > 0 ? const Duration(seconds: kScriptAutoSec) : null,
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
  // _handledEnd: 종료 이동을 한 번만 하기 위한 플래그 / _panelOpen: setState로 바꾸는 패널 펼침 상태
  late final CallViewModel _vm;
  bool _handledEnd = false;
  bool _panelOpen = false;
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
    switch (vm.state) {
      case CallState.ready:
        return strings.yourTurn;
      case CallState.connecting:
        return strings.callConnecting;
      case CallState.listening:
        return '🎤 ${strings.listeningNow}';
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

  /// [수업:3장 레이아웃] 위젯 트리: Scaffold(AppBar: 언어쌍 + 통화 시간) > SafeArea > Column[
  ///   상태 Container(상태 문구, 진행 바, 음소거·오류), Expanded(ListView: CallMessageBubble들 + 인식 중 문장),
  ///   FormLivePanel(학생만), 하단 버튼(Row: 음소거·종료 / 종료 후: 요약 보기·나가기)]
  /// CallState별: connecting·translating → 진행 바 / listening → 인식 중 문장 / connecting 외 → 통화 시간 / ended → 하단이 요약·나가기 버튼
  @override
  Widget build(BuildContext context) {
    final strings = AppStrings(context.watch<CallViewModel>().myLanguage);
    // [상태관리] watch: 상태·메시지·통화 시간(Timer.periodic 1초)·신청서가 바뀔 때마다 재빌드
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
            // 상태 표시
            Container(
              width: double.infinity,
              color: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
              child: Column(
                children: [
                  Text(_stateLabel(strings, vm),
                      style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.primary)),
                  if (vm.state == CallState.connecting ||
                      vm.state == CallState.translating) ...[
                    const SizedBox(height: 10),
                    const LinearProgressIndicator(),
                  ],
                  if (vm.muted && !ended) ...[
                    const SizedBox(height: 6),
                    Text(strings.mutedNow,
                        style: const TextStyle(color: AppTheme.warning)),
                  ],
                  if (vm.error != null) ...[
                    const SizedBox(height: 6),
                    Text(vm.error!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error)),
                  ],
                  if (vm.canRetry)
                    TextButton(onPressed: vm.retry, child: Text(strings.retry)),
                  if (const bool.fromEnvironment('CAIN_DEMO'))
                    Text(strings.demoCallWarning,
                        style: const TextStyle(color: AppTheme.warning)),
                ],
              ),
            ),

            // [시연 고정] 대체 경로 안내 한 줄: 받아쓰기 전환(Live → 폰 음성 인식) / 분석 대체(공지·AI 실패)
            for (final notice in [vm.sttNotice, vm.analysisIssue])
              if (notice != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline, size: 16, color: Colors.orange.shade800),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(notice,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: Colors.orange.shade800)),
                      ),
                    ],
                  ),
                ),
            // [흐름:요구사항분석 5] 양쪽 폰: AI가 대화에서 찾은 서류 카드 (CAIN_FORM=api일 때만)
            // [강의 밖] AnimatedSwitcher: 찾은 공지(noticeId)가 바뀌면 카드를 애니메이션으로 교체
            if (vm.aiForm && vm.analysis?.notice != null)
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 400),
                child: _FoundNoticeCard(
                  key: ValueKey(vm.analysis!.noticeId),
                  analysis: vm.analysis!,
                  strings: strings,
                  lang: vm.myLanguage,
                ),
              ),

            // 메시지 목록: 화자 구분, 원문 + 번역 자막 (시나리오 03 앱 화면)
            Expanded(
              child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.all(16),
                children: [
                  if (vm.room?.status == 'talking')
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Text(vm.introText,
                          style:
                              const TextStyle(color: AppTheme.textSecondary)),
                    ),
                  // [수업:8장 실시간통신] vm.messages: watchMessages(snapshots)로 받은 발화 목록. 내 발화는 오른쪽 정렬
                  for (final m in vm.messages)
                    CallMessageBubble(
                        message: m,
                        isMine: m.speaker == vm.role,
                        strings: strings),
                  // 인식 중인 문장
                  if (vm.currentText.isNotEmpty)
                    Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          border: Border.all(color: AppTheme.primary),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                            '${strings.recognizedText}: ${vm.currentText}',
                            style:
                                const TextStyle(color: AppTheme.textSecondary)),
                      ),
                    ),
                ],
              ),
            ),

            // 장면 05: 신청서 실시간 패널 (학생만)
            // [흐름:신청서작성 1] vm.form: watchForm 스트림 값 → FormLivePanel이 통화 중 채워지는 칸을 실시간 표시
            if (!ended)
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    // CAIN_STT=live: 듣는 중에는 언제든 [말 끝내기] (말한 문장은 이미 하나씩 전송 중)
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
                        : (kScriptAuto ? strings.nextLine : strings.startSpeaking)),
                  ),
                ),
              ),

            // [흐름:요구사항분석 5] CAIN_FORM=api: 양쪽 폰이 원본 양식 오버레이를 실시간으로 본다 (학생만 영어 라벨)
            if (vm.aiForm && !ended)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                      maxHeight: MediaQuery.of(context).size.height *
                          (_panelOpen ? 0.45 : 0.06)),
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        // [상태관리] 탭 → setState로 접기·펼치기 (FormLivePanel 헤더와 같은 동작)
                        InkWell(
                          onTap: () => setState(() => _panelOpen = !_panelOpen),
                          child: Row(children: [
                            Expanded(
                                child: Text(strings.formPanelTitle,
                                    style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700))),
                            Icon(_panelOpen
                                ? Icons.expand_more
                                : Icons.expand_less),
                          ]),
                        ),
                        if (_panelOpen)
                          FormOverlayView(
                            form: vm.form,
                            strings: strings,
                            showEnglishLabels: vm.role == 'student',
                          ),
                      ],
                    ),
                  ),
                ),
              ),

            if (vm.role == 'student' && !vm.aiForm)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                      maxHeight: MediaQuery.of(context).size.height * 0.35),
                  child: SingleChildScrollView(
                    child: FormLivePanel(
                      form: vm.form,
                      strings: strings,
                      expanded: _panelOpen,
                      // [상태관리] 패널 헤더 탭 → setState로 접기·펼치기
                      onHeaderTap: () =>
                          setState(() => _panelOpen = !_panelOpen),
                    ),
                  ),
                ),
              ),

            // 음소거·종료
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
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
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        Column(
                          children: [
                            IconButton.filledTonal(
                              iconSize: 32,
                              // [상태관리] 음소거 토글 → CallViewModel.toggleMute()
                              onPressed: vm.toggleMute,
                              icon: Icon(vm.muted ? Icons.mic_off : Icons.mic),
                            ),
                            Text(strings.mute),
                          ],
                        ),
                        Column(
                          children: [
                            IconButton.filled(
                              iconSize: 32,
                              style: IconButton.styleFrom(
                                  backgroundColor: Colors.red),
                              // [흐름:통역통화 8] [종료] → CallViewModel.end() → CallRepository.end(status 'ended'). 종료 처리 중에는 비활성화
                              onPressed: vm.isEnding ? null : vm.end,
                              icon: const Icon(Icons.call_end),
                            ),
                            Text(strings.endCall),
                          ],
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

/// [흐름:요구사항분석 5] '찾은 서류' 카드: 공지 제목(학생 영어 / 담당자 한국어), 마감, 필요 서류, 확신도
/// 서류가 바뀌면(intentChanged) "다른 서류를 찾았어요" 안내. 자동 작성 양식이 없는 공지는 원문 확인 안내
class _FoundNoticeCard extends StatelessWidget {
  final AnalysisResult analysis;
  final AppStrings strings;
  final String lang;

  const _FoundNoticeCard(
      {super.key, required this.analysis, required this.strings, required this.lang});

  @override
  Widget build(BuildContext context) {
    final notice = analysis.notice!;
    final deadline = notice.deadline?.toLocal();
    final percent = (analysis.confidence * 100).round();
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: analysis.intentChanged ? AppTheme.warning : AppTheme.primary),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text('🔎 ${analysis.intentChanged ? strings.foundDifferentNotice : strings.foundNotice}',
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textSecondary)),
              const Spacer(),
              Text(strings.noticeConfidence(percent),
                  style: TextStyle(
                      fontSize: 12,
                      color: analysis.confidence >= AnalysisResult.confirmThreshold
                          ? AppTheme.primary
                          : AppTheme.warning)),
            ],
          ),
          const SizedBox(height: 4),
          Text(notice.titleFor(lang),
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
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
          if (lang == 'ko' && analysis.followUpQuestion != null)
            Text('${strings.followUpLabel}: ${analysis.followUpQuestion}',
                style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
        ],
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
