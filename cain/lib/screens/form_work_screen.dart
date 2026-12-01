import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../app_strings.dart';
import '../app_theme.dart';
import '../repositories/call_repository.dart';
import '../repositories/form_repository.dart';
import '../repositories/scholarship_repository.dart';
import '../repositories/translation_repository.dart';
import '../repositories/voice_repository.dart';
import '../viewmodels/application_view_model.dart';
import '../viewmodels/locale_provider.dart';
import '../widgets/form_live_panel.dart';
import 'form_review_screen.dart';

/// 장면 05: AI가 공지에서 신청서 양식을 찾는 과정 (데모, AI 작업 화면 공유처럼)
/// 장면 06: 같은 화면 아래에서 부족한 정보(신청 사유)를 묻고 확인한다
class FormWorkScreen extends StatelessWidget {
  final String callId;

  const FormWorkScreen({super.key, required this.callId});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (context) => ApplicationViewModel(
        calls: context.read<CallRepository>(),
        scholarships: context.read<ScholarshipRepository>(),
        forms: context.read<FormRepository>(),
        translation: context.read<TranslationRepository>(),
        voice: context.read<VoiceRepository>(),
        callId: callId,
      )..start(context.read<LocaleProvider>().locale),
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
  // 원본 양식 형식이 정해지면(P9) 확장자를 붙인다
  static const _attachmentName = '장학금신청서_2026';
  static const _maxExtraLength = 100;

  // 장면 06: 다른 빈 칸 키보드 입력 (4주차 Form + validator)
  final _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> _extraCtrls = {};

  TextEditingController _ctrl(String key) => _extraCtrls.putIfAbsent(key, () => TextEditingController());

  @override
  void dispose() {
    for (final c in _extraCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _openNotice(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _confirm(ApplicationViewModel vm) async {
    if (!(_formKey.currentState?.validate() ?? true)) return;
    await vm.confirm({for (final key in vm.extraKeys) key: _ctrl(key).text});
    if (!mounted || vm.reviewState != ReviewState.drafted) return; // await 뒤 mounted 확인
    await _openReview(vm.callId); // 장면 06 [맞아요] 다음 → 장면 07
  }

  /// 장면 07 검토 화면. 'home'이면 위로 전달 (기존 S11 방식)
  Future<void> _openReview(String callId) async {
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => FormReviewScreen(callId: callId)),
    );
    if (!mounted) return;
    if (result == 'home') Navigator.pop(context, 'home');
  }

  String _date(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}:${two(d.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final locale = context.watch<LocaleProvider>().locale;
    final strings = AppStrings(locale);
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
          if (vm.allStepsDone && vm.reviewState == ReviewState.idle) ...[
            const SizedBox(height: 8),
            FilledButton(onPressed: vm.startReview, child: Text(strings.nextReviewInfo)),
          ],

          // 장면 06: 부족한 정보 묻기 (같은 화면 아래 단계)
          if (vm.reviewState != ReviewState.idle) ...[
            const SizedBox(height: 16),
            _buildReview(vm, strings),
          ],

          const SizedBox(height: 16),
          FormLivePanel(form: vm.form, strings: strings),
        ],
      ),
    );
  }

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
            FilledButton(onPressed: () => _openReview(vm.callId), child: Text(strings.nextFormReview)),
          ],
        ),
      );
    }

    final String stateLabel;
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
                    onPressed: busy ? null : vm.retell,
                    child: Text(strings.speakAgain),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: draft != null
                      ? FilledButton(
                          onPressed: busy ? null : () => _confirm(vm),
                          child: Text(strings.confirmCorrect),
                        )
                      : FilledButton(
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
