import 'dart:async';
import 'package:flutter/material.dart';
import '../app_strings.dart';
import '../app_theme.dart';
import '../models/application_form.dart';

/// 통화 화면(학생)과 AI 작업 화면이 함께 쓰는 신청서 패널 (기획서 장면 05)
/// 값은 각 화면의 ViewModel(watchForm)이 넘겨준다. 칸 이름 · 값 · 출처 아이콘
class FormLivePanel extends StatefulWidget {
  final ApplicationForm? form;
  final AppStrings strings;
  final bool expanded;
  final VoidCallback? onHeaderTap; // 있으면 헤더를 눌러 접기·펼치기

  const FormLivePanel({
    super.key,
    required this.form,
    required this.strings,
    this.expanded = true,
    this.onHeaderTap,
  });

  @override
  State<FormLivePanel> createState() => _FormLivePanelState();
}

class _FormLivePanelState extends State<FormLivePanel> {
  // 새로 채워진 칸은 2초간 강조
  final Set<String> _highlighted = {};
  final List<Timer> _timers = [];

  @override
  void didUpdateWidget(covariant FormLivePanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = oldWidget.form;
    final after = widget.form;
    if (before == null || after == null) return; // 처음 받은 값은 강조하지 않음
    for (final key in kFormFieldKeys) {
      final newValue = after.fields[key]?.value ?? '';
      final oldValue = before.fields[key]?.value ?? '';
      if (newValue.isNotEmpty && newValue != oldValue) {
        _highlighted.add(key);
        _timers.add(Timer(const Duration(seconds: 2), () {
          if (!mounted) return;
          setState(() => _highlighted.remove(key));
        }));
      }
    }
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    super.dispose();
  }

  String _mmss(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _sourceText(FormFieldValue field) {
    final strings = widget.strings;
    switch (field.source) {
      case 'profile':
        return '👤 ${strings.formSourceProfile}';
      case 'call':
        return '💬 ${strings.formSourceCall} ${_mmss(field.filledAt ?? 0)}';
      case 'student':
        return '✍️ ${strings.formSourceStudent}';
      default:
        return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    final form = widget.form;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.divider),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: widget.onHeaderTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(strings.formPanelTitle,
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: AppTheme.textPrimary)),
                  ),
                  if (widget.onHeaderTap != null)
                    Icon(widget.expanded ? Icons.expand_more : Icons.expand_less, color: AppTheme.textSecondary),
                ],
              ),
            ),
          ),
          if (widget.expanded)
            for (final key in kFormFieldKeys) _row(key, form?.fields[key], strings),
          if (widget.expanded) const SizedBox(height: 6),
        ],
      ),
    );
  }

  Widget _row(String key, FormFieldValue? field, AppStrings strings) {
    final empty = field == null || field.isEmpty;
    // [강의 밖] AnimatedContainer: 새로 채워진 칸의 배경색을 부드럽게 바꿨다가 되돌림
    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      color: _highlighted.contains(key) ? AppTheme.warning.withValues(alpha: 0.25) : Colors.transparent,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 88,
            child: Text(strings.formFieldLabel(key), style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary)),
          ),
          Expanded(
            child: Text(
              empty ? '⚪ ${strings.formEmpty}' : field.value,
              style: TextStyle(fontSize: 13, color: empty ? AppTheme.textSecondary : AppTheme.textPrimary),
            ),
          ),
          if (!empty)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Text(_sourceText(field), style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
            ),
        ],
      ),
    );
  }
}
