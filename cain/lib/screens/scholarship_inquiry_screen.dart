import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../app_strings.dart';
import '../app_theme.dart';
import '../repositories/call_repository.dart';
import '../repositories/contact_repository.dart';
import '../repositories/form_repository.dart';
import '../repositories/scholarship_repository.dart';
import '../viewmodels/locale_provider.dart';
import '../viewmodels/profile_view_model.dart';
import '../viewmodels/scholarship_inquiry_view_model.dart';
import 'call_screen.dart';

/// 장면 01: 학생이 장학금 문의(통역 통화)를 요청한다.
class ScholarshipInquiryScreen extends StatelessWidget {
  const ScholarshipInquiryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // 7장: ChangeNotifierProvider(create:)로 ViewModel 수명을 화면에 맞춤
    return ChangeNotifierProvider(
      create: (context) => ScholarshipInquiryViewModel(
        scholarships: context.read<ScholarshipRepository>(),
        contacts: context.read<ContactRepository>(),
        calls: context.read<CallRepository>(),
        forms: context.read<FormRepository>(),
      ),
      child: const _InquiryBody(),
    );
  }
}

class _InquiryBody extends StatefulWidget {
  const _InquiryBody();

  @override
  State<_InquiryBody> createState() => _InquiryBodyState();
}

class _InquiryBodyState extends State<_InquiryBody> {
  static const _maxLength = 300;
  final _formKey = GlobalKey<FormState>();
  final _urlCtrl = TextEditingController();
  final _requestCtrl = TextEditingController();

  @override
  void dispose() {
    _urlCtrl.dispose();
    _requestCtrl.dispose();
    super.dispose();
  }

  Future<void> _lookup() async {
    // 4주차 Form + validator
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final locale = context.read<LocaleProvider>().locale;
    await context.read<ScholarshipInquiryViewModel>().lookup(_urlCtrl.text, locale);
  }

  Future<void> _startCall() async {
    final locale = context.read<LocaleProvider>().locale;
    final profile = context.read<ProfileViewModel>().profile;
    final callId = await context.read<ScholarshipInquiryViewModel>().startCall(locale, profile);
    if (!mounted || callId == null) return; // await 뒤 mounted 확인
    // 4주차: Navigator.push(MaterialPageRoute) + 생성자 전달, pop 결과 'home'은 위로 전달
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => CallScreen(callId: callId, role: 'student')),
    );
    if (!mounted) return;
    if (result == 'home') Navigator.pop(context, 'home');
  }

  Future<void> _openUrl(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final locale = context.watch<LocaleProvider>().locale;
    final strings = AppStrings(locale);
    final vm = context.watch<ScholarshipInquiryViewModel>();
    final busy = vm.isLoading || vm.isStarting;

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(title: Text(strings.inquiryTitle)),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Form(
            key: _formKey,
            child: Column(
              children: [
                TextFormField(
                  controller: _urlCtrl,
                  keyboardType: TextInputType.url,
                  decoration: InputDecoration(labelText: strings.noticeUrlLabel, hintText: strings.noticeUrlHint),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _requestCtrl,
                  maxLines: 3,
                  decoration: InputDecoration(labelText: strings.requestLabel, hintText: strings.requestHint),
                  validator: (value) {
                    if ((value ?? '').trim().length > _maxLength) return strings.requestTooLong(_maxLength);
                    return null;
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: busy ? null : _lookup,
            icon: const Icon(Icons.search),
            label: Text(strings.findDepartment),
          ),
          if (busy) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(),
          ],
          if (vm.errorMessage != null) ...[
            const SizedBox(height: 12),
            Text(vm.errorMessage!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          if (vm.scholarship != null && vm.contact != null) ...[
            const SizedBox(height: 20),
            _ResultCard(
              strings: strings,
              scholarshipName: vm.scholarship!.name.resolve(locale),
              deadline: vm.scholarship!.deadline.toLocal(),
              department: vm.contact!.department.resolve(locale),
              phone: vm.contact!.phone,
              officialUrl: vm.contact!.officialUrl,
              request: _requestCtrl.text.trim(),
              onOpenUrl: _openUrl,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: busy ? null : _startCall,
              icon: const Icon(Icons.call),
              label: Text(strings.startInterpretCall),
            ),
          ],
        ],
      ),
    );
  }
}

/// 결과 카드: 장학금 이름 · 담당 부서 · 연락처 출처 · 통역 언어
class _ResultCard extends StatelessWidget {
  final AppStrings strings;
  final String scholarshipName;
  final DateTime deadline;
  final String department;
  final String phone;
  final String? officialUrl;
  final String request;
  final Future<void> Function(String url) onOpenUrl;

  const _ResultCard({
    required this.strings,
    required this.scholarshipName,
    required this.deadline,
    required this.department,
    required this.phone,
    required this.officialUrl,
    required this.request,
    required this.onOpenUrl,
  });

  @override
  Widget build(BuildContext context) {
    String two(int n) => n.toString().padLeft(2, '0');
    final deadlineText =
        '${deadline.year}-${two(deadline.month)}-${two(deadline.day)} ${two(deadline.hour)}:${two(deadline.minute)}';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _row(strings.scholarshipLabel, scholarshipName),
          _row(strings.deadlineLabel, deadlineText),
          // 데모 연락처: 번호는 숫자만 저장하고 '(시연용)'은 화면 문구로만 붙인다
          _row(strings.departmentLabel, '$department\n$phone (${strings.demoLabel})'),
          if (officialUrl != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(strings.contactSourceLabel, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
                  GestureDetector(
                    onTap: () => onOpenUrl(officialUrl!),
                    child: Text(
                      officialUrl!,
                      style: const TextStyle(color: AppTheme.primary, decoration: TextDecoration.underline),
                    ),
                  ),
                ],
              ),
            ),
          _row(strings.interpretLanguage, strings.languagePair),
          if (request.isNotEmpty) _row(strings.requestLabel, request),
        ],
      ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(fontSize: 15, color: AppTheme.textPrimary)),
        ],
      ),
    );
  }
}
