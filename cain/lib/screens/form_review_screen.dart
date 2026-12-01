import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import 'package:url_launcher/url_launcher.dart';
import '../app_strings.dart';
import '../app_theme.dart';
import '../models/application_form.dart';
import '../models/scholarship.dart';
import '../repositories/call_repository.dart';
import '../repositories/form_repository.dart';
import '../repositories/scholarship_repository.dart';
import '../viewmodels/locale_provider.dart';
import 'call_summary_screen.dart';
import 'form_edit_screen.dart';

/// 장면 07: 원본 양식에 채운 결과 미리보기 · 수정 · 공유 · 제출 전 체크리스트
class FormReviewScreen extends StatefulWidget {
  final String callId;

  const FormReviewScreen({super.key, required this.callId});

  @override
  State<FormReviewScreen> createState() => _FormReviewScreenState();
}

class _FormReviewScreenState extends State<FormReviewScreen> {
  String? _path;
  Map<String, String> _values = {};
  Scholarship? _scholarship;
  bool _isLoading = true;
  String? _errorMessage;
  int _version = 0; // 같은 경로에 다시 만들었을 때 미리보기를 새로 그리기 위한 값
  final Set<int> _checked = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  // CLAUDE.md 비동기 로드 규칙: try { … if (!mounted) return; setState } catch { 오류 문구 } finally { 로딩 해제 }
  Future<void> _load() async {
    final forms = context.read<FormRepository>();
    final calls = context.read<CallRepository>();
    final scholarships = context.read<ScholarshipRepository>();
    final locale = context.read<LocaleProvider>().locale;
    try {
      final path = await forms.buildFile(widget.callId); // 원본 양식에서 새로 채움 → status ready
      final form = await forms.watchForm(widget.callId).first;
      final room = await calls.watchCall(widget.callId).first;
      final all = await scholarships.getAll();
      if (!mounted) return;
      setState(() {
        _path = path;
        _values = {for (final key in kFormFieldKeys) key: form.fields[key]?.value ?? ''};
        for (final s in all) {
          if (s.id == room.scholarshipId) _scholarship = s;
        }
        _version++;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _errorMessage = AppStrings(locale).fileBuildFailed);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _retry() {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    _load();
  }

  /// [내용 수정]: 4주차 데이터 왕복 — 현재 값 전달 → pop(수정값) → update 후 파일 다시 생성
  Future<void> _edit() async {
    final forms = context.read<FormRepository>();
    final locale = context.read<LocaleProvider>().locale;
    final changed = await Navigator.push<Map<String, String>>(
      context,
      MaterialPageRoute(builder: (_) => FormEditScreen(values: _values)),
    );
    if (!mounted || changed == null || changed.isEmpty) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      await forms.saveStudentAnswers(widget.callId, changed);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = AppStrings(locale).answersSaveFailed;
        _isLoading = false;
      });
      return;
    }
    await _load();
  }

  /// [다운로드(공유·열기)] [강의 밖] share_plus 공유 시트 (이메일 첨부·파일 앱 저장·다른 앱으로 열기)
  Future<void> _share() async {
    final path = _path;
    if (path == null) return;
    final strings = AppStrings(context.read<LocaleProvider>().locale);
    try {
      await SharePlus.instance.share(ShareParams(files: [XFile(path)], subject: path.split('/').last));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(strings.shareFailed)));
    }
  }

  Future<void> _openNotice() async {
    final url = _scholarship?.noticeUrl;
    if (url == null) return;
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  /// [통화 요약]: 'home'이면 위로 전달 (기존 S11 방식)
  Future<void> _openSummary() async {
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => CallSummaryScreen(callId: widget.callId)),
    );
    if (!mounted) return;
    if (result == 'home') Navigator.pop(context, 'home');
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings(context.watch<LocaleProvider>().locale);
    final path = _path;
    final checklist = [
      strings.checklistDocuments,
      strings.checklistSignature,
      strings.checklistDeadline,
      strings.checklistEmail,
    ];

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(title: Text(strings.reviewTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 상태 배지
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppTheme.success.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(strings.statusReadyBadge,
                  style: const TextStyle(color: AppTheme.success, fontWeight: FontWeight.w700)),
            ),
          ),
          const SizedBox(height: 12),

          // 미리보기
          Container(
            height: 460,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.divider),
            ),
            clipBehavior: Clip.antiAlias,
            child: _isLoading
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 12),
                        Text(strings.buildingFile),
                      ],
                    ),
                  )
                : path == null
                    ? Center(child: OutlinedButton(onPressed: _retry, child: Text(strings.retry)))
                    // [강의 밖] syncfusion_flutter_pdfviewer (Syncfusion Community License 필요)
                    : SfPdfViewer.file(File(path), key: ValueKey(_version)),
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 8),
            Text(_errorMessage!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
          const SizedBox(height: 12),

          // [내용 수정] / [다운로드(공유·열기)] / [원본 공지] / [통화 요약]
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _isLoading || path == null ? null : _edit,
                  icon: const Icon(Icons.edit),
                  label: Text(strings.editContent),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: _isLoading || path == null ? null : _share,
                  icon: const Icon(Icons.download),
                  label: Text(strings.downloadShare),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _scholarship == null ? null : _openNotice,
                  icon: const Icon(Icons.open_in_new),
                  label: Text(strings.openNotice),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _openSummary,
                  icon: const Icon(Icons.summarize),
                  label: Text(strings.viewCallSummary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 제출 전 체크리스트 (화면 표시용)
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.divider),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Text(strings.checklistTitle, style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
                for (var i = 0; i < checklist.length; i++)
                  CheckboxListTile(
                    dense: true,
                    value: _checked.contains(i),
                    onChanged: (v) => setState(() => v == true ? _checked.add(i) : _checked.remove(i)),
                    title: Text(checklist[i]),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
