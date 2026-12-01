import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_strings.dart';
import '../app_theme.dart';
import '../models/call_summary.dart';
import '../repositories/call_repository.dart';
import '../repositories/translation_repository.dart';
import '../services/ai_text_service.dart' show AiApiException;
import '../viewmodels/locale_provider.dart';
import 'form_work_screen.dart';

/// 장면 04 끝: 통화 종료 후 대화 요약 5항목
/// 결과: [홈으로] → pop(context, 'home') (기존 S11 방식과 같음)
class CallSummaryScreen extends StatefulWidget {
  final String callId;

  const CallSummaryScreen({super.key, required this.callId});

  @override
  State<CallSummaryScreen> createState() => _CallSummaryScreenState();
}

class _CallSummaryScreenState extends State<CallSummaryScreen> {
  CallSummary? _summary;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _load();
  }

  // CLAUDE.md 비동기 로드 규칙: try { … if (!mounted) return; setState } catch { 오류 문구 } finally { 로딩 해제 }
  Future<void> _load() async {
    final callRepo = context.read<CallRepository>();
    final translation = context.read<TranslationRepository>();
    final locale = context.read<LocaleProvider>().locale;
    try {
      final messages = await callRepo.getMessages(widget.callId);
      final summary = await translation.summarize(messages, lang: locale);
      if (!mounted) return;
      setState(() => _summary = summary);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = _aiError(AppStrings(locale), e));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// AI 오류 문구: 401 키 오류 / 429 사용량 초과 / 시간 초과 / 그 밖은 요약 실패 (6장 상태 코드)
  String _aiError(AppStrings strings, Object e) {
    if (e is TimeoutException) return strings.aiTimeout;
    if (e is AiApiException) {
      if (e.statusCode == 401) return strings.aiKeyInvalid;
      if (e.statusCode == 429) return strings.aiRateLimited;
    }
    return strings.summaryFailed;
  }

  /// 장면 05~07 신청서 작업. 'home'이면 위로 전달 (기존 S11 방식)
  Future<void> _openFormWork() async {
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => FormWorkScreen(callId: widget.callId)),
    );
    if (!mounted) return;
    if (result == 'home') Navigator.pop(context, 'home');
  }

  // initState에서는 setState를 부를 수 없으므로 로딩 상태 초기화는 [다시 시도]에서만 한다
  void _retry() {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings(context.watch<LocaleProvider>().locale);
    final summary = _summary;

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(title: Text(strings.callSummaryTitle)),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : _errorMessage != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(_errorMessage!,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(color: Theme.of(context).colorScheme.error)),
                                const SizedBox(height: 12),
                                OutlinedButton(onPressed: _retry, child: Text(strings.retry)),
                              ],
                            ),
                          ),
                        )
                      : ListView(
                          padding: const EdgeInsets.all(20),
                          children: [
                            if (summary != null)
                              Container(
                                padding: const EdgeInsets.all(16),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: AppTheme.divider),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _SummaryRow(label: strings.summaryEligibility, value: summary.eligibility),
                                    _SummaryRow(label: strings.summaryDocuments, value: summary.documents),
                                    _SummaryRow(label: strings.summaryFormLocation, value: summary.formLocation),
                                    _SummaryRow(label: strings.summarySubmitMethod, value: summary.submitMethod),
                                    _SummaryRow(label: strings.summaryDeadline, value: summary.deadline),
                                  ],
                                ),
                              ),
                          ],
                        ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 장면 05: AI 신청서 작업 화면 (4주차 Navigator.push + 생성자 전달)
                  FilledButton(
                    onPressed: _openFormWork,
                    child: Text(strings.writeApplication),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context, 'home'),
                    child: Text(strings.goHome),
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

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;

  const _SummaryRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
          const SizedBox(height: 4),
          Text(value.isEmpty ? '-' : value, style: const TextStyle(fontSize: 15, color: AppTheme.textPrimary)),
        ],
      ),
    );
  }
}
