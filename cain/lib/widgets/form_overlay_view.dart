// ===== [구조] form_overlay_view.dart =====
// 역할: 원본 양식 PDF 1쪽 이미지 위에 신청서 값을 실시간으로 겹쳐 보여 주는 공용 위젯("홀로그램")
//       통화 화면(학생·담당자 폰 모두, 항상 펼침)과 신청서 작성 화면이 같은 위젯을 쓴다. CAIN_FORM=api일 때 쓰인다(demo는 FormLivePanel).
// 계층: View (공용 위젯)
// 누가 나를 쓰나: FormOverlayView ← call_screen.dart _FormAreaState.build()(양쪽 폰), form_work_screen.dart _FormWorkBodyState.build()
//               NoticeCheckingRow ← call_screen.dart _FormAreaState.build() / overlayRect ← 이 파일 build()와 test/form_overlay_test.dart
// 내가 쓰는 것: FormRepository(loadTemplate·loadPageImage, read로 가져옴), FormTemplate·TemplateField, ApplicationForm·kFormFieldKeys, FormFillService.valueOf(출력과 같은 값 규칙)
// 관련 흐름: [흐름:요구사항분석 5] [흐름:신청서작성 1]
// 수업 개념: [수업:3장 레이아웃] [수업:4장 상태관리] [수업:7장 Provider MVVM] [수업:8장 실시간통신](Timer.periodic)
//
// 표시 규칙
// - 좌표: form_map의 pt 값 × (화면 너비 / 페이지 너비)  → overlayRect()
// - 학생 화면: 원본 한국어 라벨 옆(기본 바로 아래, form_map의 labelAt에 따라 위·왼쪽)에 영어 라벨을 반투명으로 (예: 성명 → Name). [안내 숨기기]로 끈다
// - 담당자 화면: 영어 라벨 없이 값만 (한국어만)
// - 값이 새로 들어오면 타이핑되듯 한 글자씩(typingInterval, 기본 35ms/글자) + 다 쓴 뒤 2초 강조
// - 채워지는 칸이 화면 밖이면 그 칸까지 자동 스크롤 (Scrollable.ensureVisible)
// - '확인 중'(확신도 0.7 미만, 말하는 도중의 미리 보기 값) 값은 점선 테두리
// - liveValues: 화면이 직접 넘기는 임시 값(예: 신청 사유를 말하는 동안의 받아쓰기). 점선으로 보이고 저장되지 않는다
// - 원본에 칸이 없는 정보(학년·이메일·서류·마감 등)는 아래 '추가 정보'에 보여 준다. PDF로 출력되지 않는다
// - 로그인 프로필에서 온 인적사항 칸(source 'profile')은 옅은 초록 바탕 + '프로필에서 가져옴' 표시
// - 원본 양식을 못 열면 오류 문장 대신 칸 목록 카드 + 한 줄 안내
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
  /// 화면의 ViewModel이 넘겨준 신청서(form/current 구독 값). null이면 아직 못 받음
  final ApplicationForm? form;
  /// 화면 언어 문구 (학생 영어 / 담당자 한국어)
  final AppStrings strings;
  final bool showEnglishLabels; // 학생 화면만 true
  final Map<String, String> liveValues; // 저장 전 임시 값 (점선). 예: {'reason': 받아쓰기 중간 결과}
  final Duration typingInterval; // 한 글자가 나타나는 간격 (Duration.zero면 바로 전체)
  // [흐름:요구사항분석 5] 통화 중 서류를 찾아 양식이 처음 나타날 때 true: 이미 있는 값(인적사항 6칸 → 그 사이 대화로 나온 칸)을
  // 칸 순서대로 한 칸씩 타이핑한다. false(기본)면 처음 받은 값은 바로 보여 준다 (신청서 작성 화면은 이미 공개된 상태로 시작)
  // [시험:Q27] 통화 화면 _FormArea가 서류 공개 순간에 true(_typeIn)로 넘긴다
  final bool typeInitialValues;

  const FormOverlayView({
    super.key,
    required this.form,
    required this.strings,
    required this.showEnglishLabels,
    this.liveValues = const {},
    this.typingInterval = const Duration(milliseconds: 35),
    this.typeInitialValues = false,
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

  // [상태관리] 타이핑: 칸 키 → 지금까지 보여 준 글자 수 (키가 없으면 전체를 보여 준다)
  final Map<String, int> _shown = {};
  Timer? _typer;
  // [상태관리] 강조 중인 칸과 강조를 끄는 타이머 (칸마다 하나)
  final Set<String> _highlighted = {};
  final Map<String, Timer> _highlightTimers = {};
  // 자동 스크롤 대상: 칸 키마다 화면 위치를 찾을 GlobalKey
  final Map<String, GlobalKey> _boxKeys = {};

  GlobalKey _boxKey(String key) => _boxKeys.putIfAbsent(key, () => GlobalKey());

  // 처음 값 타이핑 중: 여러 칸을 동시에 치지 않고 칸 순서대로 하나씩 (다 치면 false → 이후 새 값은 원래대로)
  bool _sequential = false;

  @override
  void initState() {
    super.initState();
    // [시험:Q28] typeInitialValues면 이미 있는 값을 칸 순서대로 0글자부터 타이핑할 준비(_shown[key] = 0)
    if (widget.typeInitialValues && widget.typingInterval > Duration.zero) {
      var total = 0;
      for (final key in kFormFieldKeys) {
        final value = _valueIn(widget, key);
        if (value.isEmpty) continue;
        _shown[key] = 0; // 아직 한 글자도 안 보임
        total += value.length;
        _highlight(key, total); // 앞 칸을 다 친 뒤 이 칸을 다 칠 때까지 + 2초 강조
      }
      _sequential = _shown.isNotEmpty;
    }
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
      if (mounted && _shown.isNotEmpty) _startTyping(); // 처음 값 타이핑은 양식이 그려진 뒤 시작
    }
  }

  /// 칸의 지금 값: 임시 값(liveValues)이 있으면 그것, 없으면 신청서 값
  static String _valueIn(FormOverlayView w, String key) {
    final live = w.liveValues[key];
    if (live != null && live.isNotEmpty) return live;
    return w.form?.fields[key]?.value ?? '';
  }

  /// [수업:4장 상태관리] didUpdateWidget: 새로 채워지거나 바뀐 칸 → 타이핑 시작 + 강조 + 자동 스크롤
  /// 앞부분이 같으면(받아쓰기 중간 결과가 늘어나는 경우) 이미 보여 준 글자 뒤부터 이어서 친다
  /// [시험:Q28] watchForm으로 새 form이 오면 바뀐 칸을 찾아 타이핑(_startTyping) + 강조(_highlight) + 자동 스크롤(_scrollTo)
  @override
  void didUpdateWidget(covariant FormOverlayView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.form == null && oldWidget.liveValues.isEmpty) return; // 처음 받은 값(프로필)은 바로 보여 준다
    String? firstChanged;
    for (final key in kFormFieldKeys) {
      final before = _valueIn(oldWidget, key);
      final after = _valueIn(widget, key);
      if (after == before) continue;
      if (after.isEmpty) {
        _shown.remove(key);
        continue;
      }
      final visible = before.substring(0, (_shown[key] ?? before.length).clamp(0, before.length));
      if (widget.typingInterval > Duration.zero) {
        _shown[key] = after.startsWith(visible) ? visible.length : 0;
      }
      _highlight(key, after.length - (_shown[key] ?? after.length));
      firstChanged ??= key;
    }
    if (_shown.isNotEmpty) _startTyping();
    final target = firstChanged;
    if (target != null) {
      // 그린 뒤에 위치를 알 수 있으므로 다음 프레임에 스크롤
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollTo(target));
    }
  }

  /// 강조: 남은 글자를 다 친 뒤 2초까지 (같은 칸이 다시 바뀌면 타이머를 새로 건다)
  void _highlight(String key, int remainingChars) {
    _highlighted.add(key);
    _highlightTimers[key]?.cancel();
    _highlightTimers[key] = Timer(widget.typingInterval * remainingChars + const Duration(seconds: 2), () {
      if (!mounted) return;
      setState(() => _highlighted.remove(key));
    });
  }

  /// [수업:8장 실시간통신] Timer.periodic: 칠 글자가 남은 칸마다 한 글자씩 늘린다. 다 치면 멈춘다
  /// [시험:Q28] FormOverlayView 타이핑: typingInterval(기본 35ms)마다 _shown[key]를 한 글자씩 늘린다
  void _startTyping() {
    if (_typer != null) return;
    _typer = Timer.periodic(widget.typingInterval, (t) {
      if (!mounted) return;
      setState(() {
        // 처음 값 타이핑(_sequential)이면 칸 순서상 맨 앞 칸 하나만, 아니면 남은 칸 모두 한 글자씩
        final keys = _sequential
            ? [kFormFieldKeys.firstWhere(_shown.containsKey)]
            : _shown.keys.toList();
        for (final key in keys) {
          final full = _valueIn(widget, key).length;
          final next = _shown[key]! + 1;
          if (next >= full) {
            _shown.remove(key);
          } else {
            _shown[key] = next;
          }
        }
      });
      if (_shown.isEmpty) {
        _sequential = false;
        t.cancel();
        _typer = null;
      }
    });
  }

  /// [강의 밖] Scrollable.ensureVisible: 감싸고 있는 스크롤 화면을 그 칸이 보이는 위치까지 움직인다
  void _scrollTo(String key) {
    final ctx = _boxKeys[key]?.currentContext;
    if (!mounted || ctx == null) return;
    Scrollable.ensureVisible(ctx,
        duration: const Duration(milliseconds: 300),
        alignment: 0.3,
        alignmentPolicy: ScrollPositionAlignmentPolicy.explicit);
  }

  @override
  void dispose() {
    _typer?.cancel();
    for (final t in _highlightTimers.values) {
      t.cancel();
    }
    super.dispose();
  }

  /// 화면에 보여 줄 값: 타이핑 중이면 앞부분만
  String _display(String key) {
    final full = _valueIn(widget, key);
    final shown = _shown[key];
    return shown == null ? full : full.substring(0, shown.clamp(0, full.length));
  }

  bool _isLive(String key) => (widget.liveValues[key] ?? '').isNotEmpty;

  Map<String, String> get _values {
    final now = DateTime.now();
    return {
      for (final key in kFormFieldKeys) key: _display(key),
      'today': '${now.year}-${now.month}-${now.day}',
    };
  }

  /// [수업:3장 레이아웃] Column[헤더(제목 + 안내 숨기기), 범례, LayoutBuilder > Stack[원본 이미지, Positioned 칸·라벨], 추가 정보]
  @override
  Widget build(BuildContext context) {
    final strings = widget.strings;
    if (_loading) return const Padding(padding: EdgeInsets.all(16), child: LinearProgressIndicator());
    if (_failed || _template == null || _image == null) return _fieldListCard(strings);
    final template = _template!;
    final values = _values;
    final keyed = <String>{}; // 같은 칸이 두 곳(성명·신청자)에 있으면 첫 칸에만 스크롤 키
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
                  for (final f in template.fields) _valueBox(f, values, at(f.rect), keyed.add(f.key)),
                  if (widget.showEnglishLabels && !_hideGuide)
                    for (final f in template.fields)
                      if (f.labelRect != null && f.labelEn != null) _englishLabel(f, at(f.labelRect!)),
                ],
              ),
            );
          }),
          _extraInfo(template, strings),
        ],
      ),
    );
  }

  /// [흐름:요구사항분석 5] 원본 양식을 못 열었을 때: 한 줄 안내 + 칸 목록(라벨 + 값). 타이핑·강조·'확인 중' 표시는 같다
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
              key: _boxKey(key),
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
                      _display(key).isEmpty ? '-' : _display(key),
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (_checking(key))
                    Text(strings.formChecking, style: const TextStyle(fontSize: 10, color: AppTheme.warning))
                  else if (widget.form?.fields[key]?.source == 'profile')
                    Text('👤 ${strings.formFromProfile}',
                        style: const TextStyle(fontSize: 10, color: AppTheme.success)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// '확인 중': 확신도 0.7 미만(말하는 도중 미리 보기 포함) 또는 화면 임시 값
  bool _checking(String key) => _isLive(key) || widget.form?.fields[key]?.checking == true;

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

  /// 칸 하나: 값(출력 규칙과 같은 FormFillService.valueOf, 타이핑 중이면 앞부분) + 강조 + '확인 중' 점선
  /// scrollTarget이 true인 칸(그 키의 첫 칸)에 자동 스크롤용 GlobalKey를 단다
  Widget _valueBox(TemplateField f, Map<String, String> values, Rect r, bool scrollTarget) {
    final text = FormFillService.valueOf(f.spec, values);
    final field = widget.form?.fields[f.key];
    final checking = _checking(f.key) && text.isNotEmpty;
    final stale = field?.stale == true && !_isLive(f.key);
    final highlighted = _highlighted.contains(f.key);
    final fromProfile = field?.source == 'profile' && text.isNotEmpty && !_isLive(f.key);
    final fontSize = (r.height * (f.multiline ? 0.18 : 0.5)).clamp(6.0, 14.0);
    return Positioned.fromRect(
      rect: r,
      child: AnimatedContainer(
        key: scrollTarget ? _boxKey(f.key) : null,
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

  /// 학생 화면: 원본 한국어 라벨 옆에 영어 라벨 (반투명, 출력되지 않음)
  /// 기본은 바로 아래. 아래에 원본 글자·옆 라벨이 있어 겹치는 칸은 form_map.json labelAt으로 위('above')·왼쪽('left')
  /// [강의 밖] FractionalTranslation: 라벨 크기를 몰라도 자기 높이(위)·너비(왼쪽)만큼 옮긴다
  Widget _englishLabel(TemplateField f, Rect label) {
    final box = Container(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      color: AppTheme.primary.withValues(alpha: 0.12),
      child: Text(f.labelEn!,
          style: TextStyle(fontSize: (label.height * 0.75).clamp(6.0, 11.0), color: AppTheme.primary.withValues(alpha: 0.8))),
    );
    return switch (f.labelAt) {
      'above' => Positioned(
          left: label.left - 6,
          top: label.top,
          child: IgnorePointer(child: FractionalTranslation(translation: const Offset(0, -1), child: box))),
      'left' => Positioned(
          left: label.left - 2,
          top: label.top,
          child: IgnorePointer(child: FractionalTranslation(translation: const Offset(-1, 0), child: box))),
      _ => Positioned(left: label.left - 6, top: label.bottom, child: IgnorePointer(child: box)),
    };
  }

  /// 원본에 칸이 없는 정보: 화면에만 보여 주고 PDF로 출력하지 않는다 (이 사실을 함께 적는다)
  Widget _extraInfo(FormTemplate template, AppStrings strings) {
    final rows = <Widget>[];
    for (final key in template.extraKeys) {
      final field = widget.form?.fields[key];
      final text = _display(key);
      if (text.isEmpty) continue;
      final tag = field?.stale == true
          ? ' · ${strings.formStale}'
          : _checking(key)
              ? ' · ${strings.formChecking}'
              : field?.source == 'profile'
                  ? ' · 👤 ${strings.formFromProfile}'
                  : '';
      final checking = _checking(key);
      rows.add(AnimatedContainer(
        key: _boxKey(key),
        duration: const Duration(milliseconds: 400),
        color: _highlighted.contains(key) ? AppTheme.warning.withValues(alpha: 0.25) : Colors.transparent,
        padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
        child: CustomPaint(
          painter: checking ? _DashedRectPainter(AppTheme.warning) : null,
          child: Text('${strings.formFieldLabel(key)}: $text$tag',
              style: TextStyle(fontSize: 12, color: field?.stale == true ? AppTheme.textSecondary : AppTheme.textPrimary)),
        ),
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
      if (length == 0) return;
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

/// [흐름:요구사항분석 2] 양식 공개 전 '확인 중' 한 줄: 대화에서 들린 공지 이름을 점선 상자로 (통화 화면 신청서 영역)
/// 칸의 '확인 중'(점선)과 같은 모양. 공개되면 찾은 서류 카드·원본 양식으로 바뀐다
class NoticeCheckingRow extends StatelessWidget {
  final String title;
  final AppStrings strings;
  const NoticeCheckingRow({super.key, required this.title, required this.strings});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedRectPainter(AppTheme.warning),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
            const SizedBox(width: 10),
            Expanded(
              child: Text('🔎 ${strings.formChecking} · $title',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14, color: AppTheme.warning, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      ),
    );
  }
}
