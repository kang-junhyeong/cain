// ===== [구조] form_live_panel.dart =====
// 역할: 신청서 칸 이름·값·출처 아이콘을 보여 주고, 새로 채워진 칸을 2초간 강조하는 공용 패널(장면 05).
// 계층: 공용 위젯
// 누가 나를 쓰나: CallScreen _CallBodyState.build()(양쪽 폰, 항상 펼침), FormWorkScreen _FormWorkBodyState.build() — 둘 다 CAIN_FORM=demo일 때만 (api면 FormOverlayView)
// 내가 쓰는 것: ApplicationForm·FormFieldValue·kFormFieldKeys, AppStrings, AppTheme, dart:async Timer
// 관련 흐름: [흐름:신청서작성 1]
// 수업 개념: [수업:2장 Dart] [수업:3장 레이아웃] [수업:4장 상태관리]
import 'dart:async';
import 'package:flutter/material.dart';
import '../app_strings.dart';
import '../app_theme.dart';
import '../models/application_form.dart';

/// 통화 화면(양쪽 폰)과 AI 작업 화면이 함께 쓰는 신청서 패널 (기획서 장면 05, CAIN_FORM=demo)
/// 값은 각 화면의 ViewModel(watchForm)이 넘겨준다. 칸 이름 · 값 · 출처 아이콘
/// [구조] [흐름:신청서작성 1] watchForm 스트림 → 화면 ViewModel의 form → 이 위젯의 form 인자로 들어와 칸이 채워진다
/// [수업:2장 Dart] 명명된 매개변수: form·strings는 required, expanded 기본값 true, onHeaderTap은 선택(null이면 접기 기능 없음)
class FormLivePanel extends StatefulWidget {
  /// 화면 ViewModel이 넘겨준 신청서 (null이면 칸을 모두 빈 칸으로 표시)
  final ApplicationForm? form;
  final AppStrings strings;
  /// true면 칸 목록까지 펼쳐 보여 준다 (기본 true)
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
  // [상태관리] 강조 중인 칸 이름 Set, 2초 뒤 해제할 Timer 목록
  final Set<String> _highlighted = {};
  final List<Timer> _timers = [];

  /// [수업:4장 상태관리] State 생명주기 didUpdateWidget: 부모가 새 form으로 다시 그릴 때 이전 값과 비교
  /// [흐름:신청서작성 1] 새로 채워지거나 바뀐 칸을 _highlighted에 넣고 2초 Timer로 해제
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
        // [비동기] Timer 2초 뒤 mounted 확인 후 setState로 강조 해제
        _timers.add(Timer(const Duration(seconds: 2), () {
          if (!mounted) return;
          setState(() => _highlighted.remove(key));
        }));
      }
    }
  }

  /// [수업:4장 상태관리] [비동기] dispose: 남은 Timer 모두 cancel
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

  /// 출처 아이콘: profile(👤 프로필) / call(💬 통화 + 채운 시각 mm:ss) / rule(💬 규칙 + mm:ss) / student(✍️ 학생 입력)
  String _sourceText(FormFieldValue field) {
    final strings = widget.strings;
    switch (field.source) {
      case 'profile':
        return '👤 ${strings.formSourceProfile}';
      case 'call':
        return '💬 ${strings.formSourceCall} ${_mmss(field.filledAt ?? 0)}';
      case 'rule': // AI 분석 실패 → 키워드 규칙으로 채운 칸
        return '💬 ${strings.formSourceRule} ${_mmss(field.filledAt ?? 0)}';
      case 'student':
        return '✍️ ${strings.formSourceStudent}';
      default:
        return '';
    }
  }

  /// [수업:3장 레이아웃] 위젯 트리: Container > Column[InkWell 헤더(Row: 제목, 펼침 아이콘), expanded면 칸마다 _row]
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

  /// 칸 한 줄: Row[칸 이름(SizedBox 88), Expanded(값 또는 ⚪ 빈 칸), 출처]. 강조 중이면 배경색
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
