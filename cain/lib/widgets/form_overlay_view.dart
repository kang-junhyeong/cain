// ===== [구조] form_overlay_view.dart =====
// 역할: 원본 양식 PDF 1쪽 이미지 위에 신청서 값을 실시간으로 겹쳐 보여 주는 공용 위젯("홀로그램")
//       통화 화면(학생·담당자)과 신청서 작성 화면이 같은 위젯을 쓴다. CAIN_FORM=api일 때만 쓰인다(demo는 FormLivePanel).
// 계층: View (공용 위젯)
// 누가 나를 쓰나: CallScreen(양쪽 폰), FormWorkScreen
// 내가 쓰는 것: FormRepository(loadTemplate·loadPageImage, read로 가져옴), FormTemplate, ApplicationForm, FormFillService.valueOf(출력과 같은 값 규칙)
// 관련 흐름: [흐름:요구사항분석 5] [흐름:신청서작성 1]
// 수업 개념: [수업:3장 레이아웃] [수업:4장 상태관리] [수업:7장 Provider MVVM]
//
// 표시 규칙
// - 좌표: form_map의 pt 값 × (화면 너비 / 페이지 너비)  → overlayRect()
// - 학생 화면: 원본 한국어 라벨 바로 아래에 영어 라벨을 반투명으로 (예: 성명 → Name). [안내 숨기기]로 끈다
// - 담당자 화면: 영어 라벨 없이 값만
// - 값이 새로 들어오면 2초간 강조, '확인 중'(확신도 0.7 미만) 값은 점선 테두리
// - 원본에 칸이 없는 정보(학년·이메일·서류·마감 등)는 아래 '추가 정보'에 보여 준다. PDF로 출력되지 않는다
import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_strings.dart';
import '../app_theme.dart';
import '../models/application_form.dart';
import '../models/form_template.dart';
import '../repositories/form_repository.dart';
import '../services/form_fill_service.dart';

/// [흐름:요구사항분석 5] pt 좌표 [왼쪽, 위, 너비, 높이] → 화면 좌표 (테스트 대상 순수 함수)
Rect overlayRect(List<double> pt, {required double pageWidth, required double viewWidth}) {
  final scale = viewWidth / pageWidth;
  return Rect.fromLTWH(pt[0] * scale, pt[1] * scale, pt[2] * scale, pt[3] * scale);
}

/// [구조] 원본 양식 오버레이. form은 화면의 ViewModel(watchForm)이 넘겨준다
class FormOverlayView extends StatefulWidget {
  final ApplicationForm? form;
  final AppStrings strings;
  final bool showEnglishLabels; // 학생 화면만 true

  const FormOverlayView({
    super.key,
    required this.form,
    required this.strings,
    required this.showEnglishLabels,
  });

  @override
  State<FormOverlayView> createState() => _FormOverlayViewState();
}

class _FormOverlayViewState extends State<FormOverlayView> {
  FormTemplate? _template;
  Uint8List? _image;
  bool _loading = true;
  bool _failed = false; // 원본 양식(이미지·대응표)을 못 열었음 → 칸 목록 카드
  bool _hideGuide = false; // [안내 숨기기]
  final Set<String> _highlighted = {};
  final List<Timer> _timers = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// [비동기] 수업 방식: try { await … if (!mounted) return; setState } catch { 오류 } finally { 로딩 해제 }
  Future<void> _load() async {
    final forms = context.read<FormRepository>();
    try {
      final template = await forms.loadTemplate();
      final image = await forms.loadPageImage();
      if (!mounted) return;
      setState(() {
        _template = template;
        _image = image;
      });
    } catch (e) {
      // 오류 내용(스택트레이스 포함)은 로그에만 남기고, 화면은 칸 목록 카드 + 한 줄 안내로 대신한다
      debugPrint('[양식] 원본 이미지 열기 실패: $e');
      if (!mounted) return;
      setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// [수업:4장 상태관리] didUpdateWidget: 새로 채워지거나 바뀐 칸을 2초 강조 (FormLivePanel과 같은 방식)
  @override
  void didUpdateWidget(covariant FormOverlayView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final before = oldWidget.form;
    final after = widget.form;
    if (before == null || after == null) return;
    for (final key in kFormFieldKeys) {
      final newValue = after.fields[key]?.value ?? '';
      if (newValue.isNotEmpty && newValue != (before.fields[key]?.value ?? '')) {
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

  Map<String, String> get _values {
    final now = DateTime.now();
    return {
      for (final key in kFormFieldKeys) key: widget.form?.fields[key]?.value ?? '',
      'today': '${now.year}-${now.month}-${now.day}',
    };
  }

  /// [수업:3장 레이아웃] Column[헤더(제목 + 안내 숨기기), LayoutBuilder > Stack[원본 이미지, Positioned 칸·라벨], 추가 정보]
  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    if (_loading) return const Padding(padding: EdgeInsets.all(16), child: LinearProgressIndicator());
    if (_failed || _template == null || _image == null) return _fieldListCard(strings);
    final template = _template!;
    final values = _values;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.divider),
      ),
      padding: const EdgeInsets.all(8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(strings.formPanelTitle,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              ),
              if (widget.showEnglishLabels)
                TextButton(
                  onPressed: () => setState(() => _hideGuide = !_hideGuide),
                  child: Text(_hideGuide ? strings.overlayShowGuide : strings.overlayHideGuide),
                ),
            ],
          ),
          // [흐름:장학금문의 4] 범례: 초록 바탕 칸 = 로그인 프로필에서 가져온 인적사항
          _profileLegend(strings),
          // [수업:3장 레이아웃] LayoutBuilder: 실제 너비로 배율을 계산한다
          LayoutBuilder(builder: (context, constraints) {
            final width = constraints.maxWidth;
            final height = width * template.pageHeight / template.pageWidth;
            Rect at(List<double> pt) =>
                overlayRect(pt, pageWidth: template.pageWidth, viewWidth: width);
            return SizedBox(
              width: width,
              height: height,
              child: Stack(
                children: [
                  Positioned.fill(child: Image.memory(_image!, fit: BoxFit.fill)),
                  for (final f in template.fields) _valueBox(f, values, at(f.rect), width),
                  if (widget.showEnglishLabels && !_hideGuide)
                    for (final f in template.fields)
                      if (f.labelRect != null && f.labelEn != null) _englishLabel(f, at(f.labelRect!), width),
                ],
              ),
            );
          }),
          _extraInfo(template, strings),
        ],
      ),
    );
  }

  /// [흐름:요구사항분석 5] 원본 양식을 못 열었을 때: 한 줄 안내 + 칸 목록(라벨 + 값). 강조·'확인 중' 표시는 같다
  Widget _fieldListCard(AppStrings strings) {
    return Container(
      key: const ValueKey('formFieldListCard'),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.divider),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(strings.formPanelTitle, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(strings.overlayImageFailed, style: const TextStyle(fontSize: 12, color: AppTheme.warning)),
          const SizedBox(height: 8),
          for (final key in kFormFieldKeys)
            AnimatedContainer(
              duration: const Duration(milliseconds: 400),
              color: _highlighted.contains(key) ? AppTheme.warning.withValues(alpha: 0.25) : Colors.transparent,
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 96,
                    child: Text(strings.formFieldLabel(key),
                        style: const TextStyle(fontSize: 13, color: AppTheme.textSecondary)),
                  ),
                  Expanded(
                    child: Text(
                      (widget.form?.fields[key]?.value ?? '').isEmpty ? '-' : widget.form!.fields[key]!.value,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (widget.form?.fields[key]?.source == 'profile')
                    Text('👤 ${strings.formFromProfile}',
                        style: const TextStyle(fontSize: 10, color: AppTheme.success)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// [흐름:장학금문의 4] '프로필에서 가져옴' 작은 표시 (프로필 칸이 하나라도 있을 때만)
  Widget _profileLegend(AppStrings strings) {
    final any = widget.form?.fields.values.any((f) => f.source == 'profile' && f.value.isNotEmpty) == true;
    if (!any) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(children: [
        Container(width: 10, height: 10, color: AppTheme.success.withValues(alpha: 0.25)),
        const SizedBox(width: 4),
        Text('👤 ${strings.formFromProfile}', style: const TextStyle(fontSize: 11, color: AppTheme.success)),
      ]),
    );
  }

  /// 칸 하나: 값(출력 규칙과 같은 FormFillService.valueOf) + 강조 + '확인 중' 점선
  Widget _valueBox(TemplateField f, Map<String, String> values, Rect r, double width) {
    final text = FormFillService.valueOf(f.spec, values);
    final field = widget.form?.fields[f.key];
    final checking = field?.checking == true;
    final stale = field?.stale == true;
    final highlighted = _highlighted.contains(f.key);
    final fromProfile = field?.source == 'profile' && text.isNotEmpty;
    final fontSize = (r.height * (f.multiline ? 0.18 : 0.5)).clamp(6.0, 14.0);
    return Positioned.fromRect(
      rect: r,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 400),
        decoration: BoxDecoration(
          color: highlighted
              ? AppTheme.warning.withValues(alpha: 0.3)
              : fromProfile
                  ? AppTheme.success.withValues(alpha: 0.10) // 로그인 프로필 값
                  : Colors.transparent,
        ),
        child: CustomPaint(
          // [강의 밖] CustomPainter: Flutter 테두리에는 점선이 없어 직접 그린다 ('확인 중' 값)
          painter: checking ? _DashedRectPainter(AppTheme.warning) : null,
          child: Align(
            alignment: f.multiline ? Alignment.topLeft : Alignment.center,
            child: Text(
              text,
              maxLines: f.multiline ? 6 : 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: fontSize,
                color: stale ? AppTheme.textSecondary : const Color(0xFF0B3D91),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 학생 화면: 원본 한국어 라벨 바로 아래에 영어 라벨 (반투명, 출력되지 않음)
  Widget _englishLabel(TemplateField f, Rect label, double width) {
    return Positioned(
      left: label.left - 6,
      top: label.bottom,
      child: IgnorePointer(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 2),
          color: AppTheme.primary.withValues(alpha: 0.12),
          child: Text(f.labelEn!,
              style: TextStyle(fontSize: (label.height * 0.75).clamp(6.0, 11.0), color: AppTheme.primary.withValues(alpha: 0.8))),
        ),
      ),
    );
  }

  /// 원본에 칸이 없는 정보: 화면에만 보여 주고 PDF로 출력하지 않는다 (이 사실을 함께 적는다)
  Widget _extraInfo(FormTemplate template, AppStrings strings) {
    final rows = <Widget>[];
    for (final key in template.extraKeys) {
      final field = widget.form?.fields[key];
      if (field == null || field.isEmpty) continue;
      final tag = field.stale
          ? ' · ${strings.formStale}'
          : field.checking
              ? ' · ${strings.formChecking}'
              : field.source == 'profile'
                  ? ' · 👤 ${strings.formFromProfile}'
                  : '';
      rows.add(AnimatedContainer(
        duration: const Duration(milliseconds: 400),
        color: _highlighted.contains(key) ? AppTheme.warning.withValues(alpha: 0.25) : Colors.transparent,
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Text('${strings.formFieldLabel(key)}: ${field.value}$tag',
            style: TextStyle(fontSize: 12, color: field.stale ? AppTheme.textSecondary : AppTheme.textPrimary)),
      ));
    }
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(strings.overlayExtraTitle,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppTheme.textSecondary)),
          Text(strings.overlayExtraNote, style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary)),
          ...rows,
        ],
      ),
    );
  }
}

/// [강의 밖] 점선 사각형 ('확인 중' 표시)
class _DashedRectPainter extends CustomPainter {
  final Color color;
  _DashedRectPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    const dash = 4.0, gap = 3.0;
    void line(Offset a, Offset b) {
      final length = (b - a).distance;
      final dir = (b - a) / length;
      for (var d = 0.0; d < length; d += dash + gap) {
        canvas.drawLine(a + dir * d, a + dir * (d + dash).clamp(0, length), paint);
      }
    }

    line(Offset.zero, Offset(size.width, 0));
    line(Offset(size.width, 0), Offset(size.width, size.height));
    line(Offset(size.width, size.height), Offset(0, size.height));
    line(Offset(0, size.height), Offset.zero);
  }

  @override
  bool shouldRepaint(covariant _DashedRectPainter oldDelegate) => oldDelegate.color != color;
}
