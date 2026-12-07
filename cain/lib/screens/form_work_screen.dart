// ===== [구조] form_work_screen.dart =====
// 역할: AI가 공지에서 신청서 양식을 찾는 진행 단계(장면 05)와, 부족한 정보(신청 사유)를 음성으로 묻고 확인받는 과정(장면 06)을 한 화면에 보여 준다.
// 계층: View
// 누가 나를 쓰나: CallSummaryScreen _CallSummaryScreenState._openFormWork()
// 내가 쓰는 것: ApplicationViewModel·ReviewState, CallRepository·ScholarshipRepository·FormRepository·TranslationRepository·VoiceRepository·SttRepository(read로 주입),
//              kStudentLang(영어 고정)·kAiForm·kScriptAuto·kFileMic, FormOverlayView(CAIN_FORM=api)·FormLivePanel(demo), FormReviewScreen, url_launcher
// 관련 흐름: [흐름:신청서작성 2] [흐름:신청서작성 3] [흐름:신청서작성 4] [흐름:신청서작성 5]
// 수업 개념: [수업:2장 Dart] [수업:3장 레이아웃] [수업:4장 상태관리] [수업:7장 Provider MVVM] [수업:8장 실시간통신]
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../app_strings.dart';
import '../app_theme.dart';
import '../repositories/call_repository.dart';
import '../repositories/form_repository.dart';
import '../repositories/scholarship_repository.dart';
import '../repositories/stt_repository.dart';
import '../repositories/translation_repository.dart';
import '../repositories/voice_repository.dart';
import '../viewmodels/application_view_model.dart';
import '../widgets/form_live_panel.dart';
import '../widgets/form_overlay_view.dart';
import 'form_review_screen.dart';

/// 장면 05: AI가 공지에서 신청서 양식을 찾는 과정 (데모, AI 작업 화면 공유처럼)
/// 장면 06: 같은 화면 아래에서 부족한 정보(신청 사유)를 묻고 확인한다
/// [구조] StatelessWidget. 생성자로 callId를 받아 ApplicationViewModel에 넘긴다
/// 결과: 검토 화면에서 'home'이 오면 pop(context, 'home')
class FormWorkScreen extends StatelessWidget {
  final String callId;

  const FormWorkScreen({super.key, required this.callId});

  @override
  Widget build(BuildContext context) {
    // [상태관리] [흐름:신청서작성 2] ChangeNotifierProvider(create: ApplicationViewModel..start(locale))
    // start: watchForm listen, watchCall.first + ScholarshipRepository.getAll로 장학금 찾기, FormRepository.findForm 단계 진행 listen
    return ChangeNotifierProvider(
      create: (context) => ApplicationViewModel(
        calls: context.read<CallRepository>(),
        scholarships: context.read<ScholarshipRepository>(),
        forms: context.read<FormRepository>(),
        translation: context.read<TranslationRepository>(),
        voice: context.read<VoiceRepository>(),
        callId: callId,
        // [시연 고정] CAIN_SCRIPT=auto: 신청 사유도 마이크 대신 대본 받아쓰기
        // [자체 테스트 전용] CAIN_MIC=file: 신청 사유도 Live 받아쓰기 + 가상 마이크 (촬영 빌드의 B모드는 폰 음성 인식)
        scriptStt: kScriptAuto || kFileMic ? context.read<SttRepository>() : null,
      )..start(kStudentLang),
      child: const _FormWorkBody(),
    );
  }
}

class _FormWorkBody extends StatefulWidget {
  const _FormWorkBody();

  @override
  State<_FormWorkBody> createState() => _FormWorkBodyState();
}

class _FormWorkBodyState extends State<_FormWorkBody> {
  // 양식 찾기 2단계에 보여 주는 공지 첨부파일 이름 (앱이 채우는 파일은 assets/forms/scholarship_form.pdf)
  static const _attachmentName = '교내장학금신청서.pdf';
  static const _maxExtraLength = 100;

  // 장면 06: 다른 빈 칸 키보드 입력 (4주차 Form + validator)
  // [입력검증] [수업:4장 상태관리] Form 키 + 칸 이름별 TextEditingController Map (필요할 때 _ctrl로 만든다)
  final _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> _extraCtrls = {};

  // [수업:2장 Dart] => 화살표 함수 + putIfAbsent: 없으면 새 컨트롤러를 만들어 Map에 넣고 돌려준다
  TextEditingController _ctrl(String key) => _extraCtrls.putIfAbsent(key, () => TextEditingController());

  /// [수업:4장 상태관리] dispose: 만든 컨트롤러 모두 정리
  @override
  void dispose() {
    for (final c in _extraCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  /// [비동기] 원본 공지 URL을 외부 브라우저로 연다 (url_launcher)
  Future<void> _openNotice(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  /// [흐름:신청서작성 5] [맞아요]: Form validate → vm.confirm(extraValues) → drafted면 _openReview()
  /// 이전 단계: [흐름:신청서작성 4] ApplicationViewModel._polish() 미리보기 → 다음 단계: [흐름:신청서작성 6] _FormReviewScreenState._load()
  /// [시험:Q33] [That's right] → _FormWorkBodyState._confirm(vm) → ApplicationViewModel.confirm(extraValues) → saveStudentAnswers → ReviewState.drafted
  Future<void> _confirm(ApplicationViewModel vm) async {
    // [입력검증] 추가 입력 칸이 없으면 Form이 화면에 없어 currentState가 null → true로 통과
    if (!(_formKey.currentState?.validate() ?? true)) return;
    // [비동기] [흐름:신청서작성 5] confirm: FormRepository.saveStudentAnswers(신청 사유 + 추가 칸) → reviewState drafted
    // [수업:2장 Dart] Map 리터럴 안의 컬렉션 for로 {칸 이름: 입력값} 생성
    // [시험:Q33] ApplicationViewModel.confirm(추가 칸 값 Map) 호출
    await vm.confirm({for (final key in vm.extraKeys) key: _ctrl(key).text});
    // [비동기] 저장 실패(preview로 되돌아감)면 이동하지 않는다
    // [시험:Q33] drafted가 되어야 검토 화면(_openReview)으로 간다
    if (!mounted || vm.reviewState != ReviewState.drafted) return; // await 뒤 mounted 확인
    await _openReview(vm.callId); // 장면 06 [맞아요] 다음 → 장면 07
  }

  /// 장면 07 검토 화면. 'home'이면 위로 전달
  /// [흐름:신청서작성 5] [화면이동] 생성자로 callId 전달 → FormReviewScreen. pop으로 String('home')을 돌려받는다
  Future<void> _openReview(String callId) async {
    // [화면이동] [비동기] await Navigator.push<String>(FormReviewScreen(callId))
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => FormReviewScreen(callId: callId)),
    );
    if (!mounted) return;
    // [화면이동] 'home'이면 위(CallSummaryScreen)로 전달
    if (result == 'home') Navigator.pop(context, 'home');
  }

  /// [흐름:신청서작성 3] [흐름:신청서작성 4] 신청 사유 칸의 임시 값: 듣는 중·정리 중이면 받아쓰기 문장, 정리본이 나오면 한국어 정리본
  /// [맞아요]로 저장(saveStudentAnswers)하기 전까지는 화면에만 보인다 (drafted 뒤에는 저장된 값)
  Map<String, String> _liveReason(ApplicationViewModel vm) {
    final state = vm.reviewState;
    if (state == ReviewState.idle || state == ReviewState.drafted) return const {};
    final draft = vm.draft;
    if (draft != null && state != ReviewState.listening) return {'reason': draft.korean};
    return vm.currentText.isEmpty ? const {} : {'reason': vm.currentText};
  }

  String _date(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
  }

  /// [수업:3장 레이아웃] 위젯 트리: Scaffold(AppBar) > ListView[진행 단계 Container(Column: ListTile x3), 오류 Text, [원본 공지] 버튼, 원본 양식 오버레이(통화 화면과 같은 위젯), [다음: 정보 확인] 버튼, _buildReview(장면 06)]
  /// 상태별 표시: stepsDone으로 단계 아이콘(✅ 완료 / ⏳ 진행 / ⚪ 대기), allStepsDone && ReviewState.idle → [다음] 버튼, idle이 아니면 _buildReview
  @override
  Widget build(BuildContext context) {
    const locale = kStudentLang; // [시연 고정] 앱 언어 대신 영어
    const strings = AppStrings(locale);
    // [상태관리] watch: 단계 진행·신청서·ReviewState가 바뀔 때마다 재빌드
    // [시험:Q43] context.watch<ApplicationViewModel>(): ViewModel이 바뀌면 이 화면 재빌드
    final vm = context.watch<ApplicationViewModel>();
    final scholarship = vm.scholarship;

    final titles = [strings.formStepOpenNotice, strings.formStepFindAttachment, strings.formStepDownload];
    final details = [
      scholarship == null
          ? ''
          : '${scholarship.name.resolve(locale)} · ${_date(scholarship.applyStart.toLocal())} ~ ${_date(scholarship.deadline.toLocal())}',
      _attachmentName,
      '',
    ];

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(title: Text(strings.formWorkTitle)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          // 장면 05: 진행 단계 3개
          Container(
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: _boxDecoration,
            child: Column(
              children: [
                // [흐름:신청서작성 2] findForm 스트림이 올린 stepsDone만큼 단계 완료 표시
                for (var i = 0; i < ApplicationViewModel.stepCount; i++)
                  ListTile(
                    dense: true,
                    leading: Text(
                      i < vm.stepsDone ? '✅' : (i == vm.stepsDone && scholarship != null ? '⏳' : '⚪'),
                      style: const TextStyle(fontSize: 18),
                    ),
                    title: Text(titles[i], style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: i < vm.stepsDone && details[i].isNotEmpty ? Text(details[i]) : null,
                  ),
              ],
            ),
          ),
          if (vm.errorMessage != null) ...[
            const SizedBox(height: 12),
            Text(vm.errorMessage!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          const SizedBox(height: 12),
          if (scholarship != null)
            OutlinedButton.icon(
              onPressed: () => _openNotice(scholarship.noticeUrl),
              icon: const Icon(Icons.open_in_new),
              label: Text(strings.openNotice),
            ),
          const SizedBox(height: 8),
          // [수업:8장 실시간통신] vm.form: watchForm 스트림 값. [원본 공지] 버튼 바로 아래에 양식을 바로 보여 준다
          // [흐름:요구사항분석 5] CAIN_FORM=api면 통화 화면과 같은 원본 양식 오버레이, demo면 기존 패널
          // [흐름:신청서작성 3] 신청 사유는 학생이 말하는 동안 받아쓰기 결과가 칸에 실시간으로 (점선 = 아직 저장 전)
          if (kAiForm)
            FormOverlayView(
              form: vm.form,
              strings: strings,
              showEnglishLabels: true,
              liveValues: _liveReason(vm),
            )
          else
            FormLivePanel(form: vm.form, strings: strings),
          if (vm.allStepsDone && vm.reviewState == ReviewState.idle) ...[
            const SizedBox(height: 8),
            // [흐름:신청서작성 3] [다음: 정보 확인] → ApplicationViewModel.startReview() → _ask()(질문 음성) → _startListening()
            FilledButton(onPressed: vm.startReview, child: Text(strings.nextReviewInfo)),
          ],

          // 장면 06: 부족한 정보 묻기 (같은 화면 아래 단계)
          if (vm.reviewState != ReviewState.idle) ...[
            const SizedBox(height: 16),
            _buildReview(vm, strings),
          ],

        ],
      ),
    );
  }

  /// [흐름:신청서작성 3] [흐름:신청서작성 4] 장면 06 영역. ReviewState별 표시:
  /// drafted → 완료 문구 + [다음: 검토](_openReview) / asking → 🔊 질문 중 / listening → 🎤 듣는 중 + 인식 문장
  /// polishing → ⏳ 정리 중 + 진행 바 / preview → 한국어 정리본·영어 역번역 + 추가 입력 Form + [다시 말하기]·[맞아요](정리 실패면 [다시 시도])
  /// saving → 진행 바, 버튼 비활성화
  Widget _buildReview(ApplicationViewModel vm, AppStrings strings) {
    final state = vm.reviewState;
    if (state == ReviewState.drafted) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: _boxDecoration,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('✅ ${strings.draftCompleted}', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            // [화면이동] drafted 상태에서 검토 화면으로 (검토 화면에서 뒤로 왔다가 다시 갈 때)
            FilledButton(onPressed: () => _openReview(vm.callId), child: Text(strings.nextFormReview)),
          ],
        ),
      );
    }

    final String stateLabel;
    // [시험:Q31] ReviewState 값: idle, asking, listening, polishing, preview, saving, drafted
    switch (state) {
      case ReviewState.asking:
        stateLabel = '🔊 ${strings.askingNow}';
      case ReviewState.listening:
        stateLabel = '🎤 ${strings.listeningNow}';
      case ReviewState.polishing:
        stateLabel = '⏳ ${strings.polishingNow}';
      case ReviewState.saving:
        stateLabel = '⏳';
      default:
        stateLabel = '';
    }
    final draft = vm.draft;
    final busy = state == ReviewState.saving;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _boxDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 질문 (음성은 영어로 재생, 화면은 앱 언어)
          Text(strings.reasonQuestion, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          if (stateLabel.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(stateLabel, style: const TextStyle(color: AppTheme.primary, fontWeight: FontWeight.w600)),
          ],
          if (state == ReviewState.polishing || busy) ...[
            const SizedBox(height: 8),
            const LinearProgressIndicator(),
          ],
          // 인식 문장 (정리 실패 시에도 유지)
          if (vm.currentText.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(strings.recognizedText, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
            Text(vm.currentText),
          ],
          // 한국어 정리본 + 영어 역번역
          // [AI] [흐름:신청서작성 4] draft: _polish()가 TranslationRepository.polishReason으로 만든 ReasonDraft(korean, backTranslation)
          // [시험:Q32] draft = _polish() → TranslationRepository.polishReason 결과 ReasonDraft(korean 정리본 + backTranslation 영어 역번역)
          if (draft != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.primary.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(strings.koreanDraftLabel, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                  const SizedBox(height: 2),
                  Text(draft.korean, style: const TextStyle(fontSize: 15)),
                  const SizedBox(height: 10),
                  Text(strings.backTranslationLabel, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                  const SizedBox(height: 2),
                  Text(draft.backTranslation, style: const TextStyle(fontSize: 15, color: AppTheme.primary)),
                ],
              ),
            ),
          ],
          // 다른 빈 칸 키보드 입력 (비워 둘 수 있음)
          if (vm.extraKeys.isNotEmpty && (state == ReviewState.preview || busy)) ...[
            const SizedBox(height: 12),
            Text(strings.extraInfoTitle, style: const TextStyle(fontWeight: FontWeight.w600)),
            Form(
              key: _formKey,
              child: Column(
                children: [
                  for (final key in vm.extraKeys)
                    TextFormField(
                      controller: _ctrl(key),
                      decoration: InputDecoration(labelText: strings.formFieldLabel(key)),
                      // [입력검증] 추가 칸은 비워도 되고 100자 초과만 막는다
                      // [시험:Q36] validator ②: 추가 칸 trim 길이가 100자(_maxExtraLength) 초과면 extraInfoTooLong 문구. 빈 값은 허용
                      validator: (value) =>
                          (value ?? '').trim().length > _maxExtraLength ? strings.extraInfoTooLong(_maxExtraLength) : null,
                    ),
                ],
              ),
            ),
          ],
          if (vm.reviewError != null) ...[
            const SizedBox(height: 12),
            Text(vm.reviewError!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          if (state == ReviewState.preview || busy) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    // [흐름:신청서작성 4] [다시 말하기] → ApplicationViewModel.retell() (다시 듣기)
                    onPressed: busy ? null : vm.retell,
                    child: Text(strings.speakAgain),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: draft != null
                      ? FilledButton(
                          // [흐름:신청서작성 5] [맞아요] → _confirm()
                          // [시험:Q33] [That's right](confirmCorrect) 버튼 onPressed: 저장 중이면 null, 아니면 _confirm(vm)
                          onPressed: busy ? null : () => _confirm(vm),
                          child: Text(strings.confirmCorrect),
                        )
                      : FilledButton(
                          // [AI] [흐름:신청서작성 4] 정리 실패 시 [다시 시도] → ApplicationViewModel.retryPolish()
                          onPressed: busy ? null : vm.retryPolish,
                          child: Text(strings.retry),
                        ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  static final _boxDecoration = BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(12),
    border: Border.all(color: AppTheme.divider),
  );
}
