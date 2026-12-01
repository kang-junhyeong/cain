import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../app_strings.dart';
import '../app_theme.dart';
import '../repositories/call_repository.dart';
import '../repositories/form_repository.dart';
import '../repositories/scholarship_repository.dart';
import '../viewmodels/application_view_model.dart';
import '../viewmodels/locale_provider.dart';
import '../widgets/form_live_panel.dart';

/// 장면 05: AI가 공지에서 신청서 양식을 찾는 과정 (데모, AI 작업 화면 공유처럼)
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
        callId: callId,
      )..start(context.read<LocaleProvider>().locale),
      child: const _FormWorkBody(),
    );
  }
}

class _FormWorkBody extends StatelessWidget {
  const _FormWorkBody();

  // 원본 양식 형식이 정해지면(P9) 확장자를 붙인다
  static const _attachmentName = '장학금신청서_2026';

  Future<void> _openNotice(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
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
          // 진행 단계 3개
          Container(
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.divider),
            ),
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
          const SizedBox(height: 16),
          FormLivePanel(form: vm.form, strings: strings),
          const SizedBox(height: 16),
          if (scholarship != null)
            OutlinedButton.icon(
              onPressed: () => _openNotice(scholarship.noticeUrl),
              icon: const Icon(Icons.open_in_new),
              label: Text(strings.openNotice),
            ),
          if (vm.allStepsDone) ...[
            const SizedBox(height: 8),
            // P8에서 신청 사유 확인 화면을 연결한다. 이번 단계는 버튼만 두고 비활성
            FilledButton(onPressed: null, child: Text(strings.nextReviewInfo)),
          ],
        ],
      ),
    );
  }
}
