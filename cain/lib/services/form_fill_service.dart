// ===== [구조] form_fill_service.dart =====
// 역할: assets의 원본 신청서 PDF(학교 교내 장학금 신청서) 칸 위치에 값을 써 넣은 bytes를 만들고, 앱 문서 폴더에 파일로 저장한다
// 계층: Service
// 누가 나를 쓰나: DemoFormRepository(buildFile → fillBytes·saveFile, loadTemplate → loadMap, loadPageImage → renderFirstPage)
//   — ApiFormRepository(CAIN_FORM=api 기본)는 DemoFormRepository를 물려받아 같은 함수를 쓴다 (main.dart에서 FormFillService() 생성)
//   FormOverlayView(widgets/form_overlay_view.dart)는 static valueOf만 쓴다 (화면 표시도 PDF와 같은 값 규칙)
// 내가 쓰는 것: rootBundle(assets/forms/form_map.json·원본 PDF·한글 폰트), syncfusion_flutter_pdf(PdfDocument, PdfTrueTypeFont, drawString),
//   pdfx(1쪽 PNG 렌더링), path_provider(getApplicationDocumentsDirectory), dart:io(File)
// 관련 흐름: [흐름:신청서작성 6] [흐름:요구사항분석 5]
// 수업 개념: [수업:6장 비동기HTTP] (Future/async/await, jsonDecode). PDF 편집 자체는 [강의 밖]
// [강의 밖] 원본 양식 파일에 값 채우기·파일 저장 서비스 (기획서 1-1 FormFillService, 장면 07)
// 이유: 수업에는 파일 편집이 없다. 학교 양식 PDF에는 입력 칸(AcroForm)이 없어서,
// 대응표(form_map.json)에 적은 칸 좌표에 한글 폰트로 글자를 직접 그린다. 원본 양식 모양은 그대로 둔다.
// 패키지: syncfusion_flutter_pdf (Syncfusion Community License 필요), path_provider
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
// [강의 밖] 원본 양식 페이지를 이미지로 (Syncfusion의 PdfDocument와 이름이 같아 pdfx. 접두어를 붙인다)
import 'package:pdfx/pdfx.dart' as pdfx;
import 'package:syncfusion_flutter_pdf/pdf.dart';

/// 채운 결과: PDF bytes와 최소 글자 크기로도 칸을 넘친 칸 키 목록
/// [수업:2장 Dart] 결과 묶음 클래스: final 필드 + const 생성자(명명된 매개변수)
class FilledPdf {
  final List<int> bytes;
  final List<String> overflowKeys;

  const FilledPdf({required this.bytes, required this.overflowKeys});
}

/// PDF bytes → 1쪽 PNG bytes. 기본은 pdfx(안드로이드 PdfRenderer), 테스트는 가짜를 넣는다
typedef PdfPageRenderer = Future<Uint8List> Function(Uint8List pdfBytes);

/// [구조] [강의 밖] PDF 채우기 전용 서비스. 칸 값(Map)은 DemoFormRepository가 Firestore에서 읽어 넘긴다
class FormFillService {
  // 칸 키 ↔ PDF 칸 좌표 대응표 (원본 파일·폰트 경로, 출력 파일명 규칙 포함)
  // [시험:Q34] 대응표 경로 'assets/forms/form_map.json'
  static const _mapAsset = 'assets/forms/form_map.json';

  // 1쪽 렌더러 (생성자로 바꿀 수 있다: 폰 없이 테스트하려고)
  final PdfPageRenderer _renderer;

  FormFillService({PdfPageRenderer? renderer}) : _renderer = renderer ?? _renderWithPdfx;

  /// [흐름:요구사항분석 5] 대응표(form_map.json) 전체 Map — FormRepository.loadTemplate()이 FormTemplate.fromJson으로 바꾼다
  Future<Map<String, dynamic>> loadMap() async {
    return jsonDecode(await rootBundle.loadString(_mapAsset)) as Map<String, dynamic>;
  }

  /// [흐름:요구사항분석 5] [비동기] 원본 양식 PDF bytes (rootBundle.load — fillBytes와 같은 방식)
  Future<Uint8List> loadSourceBytes() async {
    final map = await loadMap();
    return (await rootBundle.load(map['source'] as String)).buffer.asUint8List();
  }

  /// [강의 밖] [흐름:요구사항분석 5] 원본 양식 PDF 1쪽을 PNG 이미지로 렌더링
  /// 1) rootBundle로 bytes를 읽고 2) 렌더러(pdfx openData)에 bytes를 넘긴다.
  /// pdfx openAsset은 쓰지 않는다: 안드로이드에서 에셋 경로를 직접 열다가 "File not found"(PdfRendererException)가 났다 (12/07 폰 실행)
  Future<Uint8List> renderFirstPage() async {
    return _renderer(await loadSourceBytes());
  }

  /// [강의 밖] pdfx: bytes로 문서를 열어(openData) 1쪽을 pt 크기의 2배 PNG로 그린다 (화질)
  static Future<Uint8List> _renderWithPdfx(Uint8List pdfBytes) async {
    final doc = await pdfx.PdfDocument.openData(pdfBytes);
    try {
      final page = await doc.getPage(1);
      try {
        final image = await page.render(
          width: page.width * 2,
          height: page.height * 2,
          format: pdfx.PdfPageImageFormat.png,
          backgroundColor: '#FFFFFF',
        );
        if (image == null) throw StateError('page render failed');
        return image.bytes;
      } finally {
        await page.close();
      }
    } finally {
      await doc.close();
    }
  }

  /// 대응표 한 줄의 값: 'value'가 있으면 고정 값, 없으면 values[key].
  /// 'part'가 있으면 '-'로 나눈 조각 (예: 010-0000-0000의 0번 = 010, 오늘 날짜 2026-12-5의 1번 = 12)
  static String valueOf(Map<String, dynamic> spec, Map<String, String> values) {
    final fixed = spec['value'] as String?;
    final text = fixed ?? values[spec['key']] ?? '';
    final part = spec['part'] as int?;
    if (part == null) return text.trim();
    final parts = text.split('-');
    return part < parts.length ? parts[part].trim() : '';
  }

  /// 1. 원본 bytes(rootBundle) → 2. 대응표의 칸 좌표마다 값 그리기(넘치면 글자 크기 줄이기) → 3. 저장
  /// 수정할 때도 항상 assets의 원본 양식에서 다시 채운다 (이전 결과 파일을 고치지 않음)
  /// [비동기] [흐름:신청서작성 6] 이전 단계: _FormReviewScreenState._load() → DemoFormRepository.buildFile()(getForm → values) → fillBytes() → 다음 단계: saveFile()
  // [시험:Q34][시험:Q11] PDF 만들기: form_map.json 좌표마다 PdfTrueTypeFont로 drawString (원본 PDF에 입력 칸이 없어서). 반환은 FilledPdf(bytes, overflowKeys)
  Future<FilledPdf> fillBytes(Map<String, String> values) async {
    // [통신] [비동기] 대응표 JSON을 읽어 jsonDecode → Map
    final map = jsonDecode(await rootBundle.loadString(_mapAsset)) as Map<String, dynamic>;
    // [비동기] 원본 PDF와 한글 폰트를 bytes로 읽는다
    final source = (await rootBundle.load(map['source'] as String)).buffer.asUint8List();
    final fontData = (await rootBundle.load(map['font'] as String)).buffer.asUint8List();
    final fieldList = map['fields'] as List<dynamic>;
    // 대응표에 없는 값: 오늘 날짜 (신청서 아래 '년 월 일' 칸, part 0·1·2)
    final now = DateTime.now();
    final all = {...values, 'today': '${now.year}-${now.month}-${now.day}'};

    // [강의 밖] 원본 bytes로 PDF 문서 객체를 연다 (finally에서 dispose)
    final document = PdfDocument(inputBytes: source);
    final fonts = <double, PdfTrueTypeFont>{}; // 글자 크기별로 한 번만 만든다 (폰트 파일이 큼)
    // [시험:Q34] 한글 폰트 bytes로 PdfTrueTypeFont를 만든다 (글자 크기별 1개)
    PdfTrueTypeFont fontOf(double size) => fonts.putIfAbsent(size, () => PdfTrueTypeFont(fontData, size));
    final overflow = <String>[];

    // [비동기] try/finally: 중간에 실패해도 PDF 객체를 반드시 dispose
    try {
      final page = document.pages[0];
      // [강의 밖] 대응표의 칸을 하나씩 돌며 칸 좌표(rect: 왼쪽, 위, 너비, 높이, 단위 pt)에 글자를 그린다
      for (final item in fieldList) {
        final spec = item as Map<String, dynamic>;
        final value = valueOf(spec, all);
        if (value.isEmpty) continue; // 비어 있는 칸은 그리지 않는다 (지도교수 추천·서명 칸은 대응표에 없음)
        final r = (spec['rect'] as List<dynamic>).map((n) => (n as num).toDouble()).toList();
        final bounds = Rect.fromLTWH(r[0], r[1], r[2], r[3]);
        final multiline = spec['multiline'] == true;

        // 칸을 넘치면 글자 크기를 줄인다 (최소 minFontSize, 기본 8pt). 원본 칸 크기는 바꾸지 않음
        var size = (spec['fontSize'] as num? ?? 10).toDouble();
        final minSize = (spec['minFontSize'] as num? ?? 8).toDouble();
        // [강의 밖] 글자 크기를 1pt씩 줄여 칸에 맞춘다. 최소 크기로도 넘치면 overflow(overflowKeys)에 기록
        while (true) {
          final font = fontOf(size);
          final fits = multiline
              ? font.measureString(value, layoutArea: Size(bounds.width, 0)).height <= bounds.height
              : font.measureString(value).width <= bounds.width;
          if (fits) break;
          if (size - 1 < minSize) {
            overflow.add(spec['key'] as String);
            break;
          }
          size -= 1;
        }
        // [강의 밖] 한 줄 칸은 가운데, 신청 사유처럼 여러 줄 칸은 왼쪽 위부터 줄바꿈해서 그린다
        // [시험:Q34] 1쪽 graphics.drawString(값, PdfTrueTypeFont, bounds: 대응표 rect)
        page.graphics.drawString(
          value,
          fontOf(size),
          brush: PdfSolidBrush(PdfColor(0, 0, 0)),
          bounds: bounds,
          format: PdfStringFormat(
            alignment: multiline ? PdfTextAlignment.left : PdfTextAlignment.center,
            lineAlignment: multiline ? PdfVerticalAlignment.top : PdfVerticalAlignment.middle,
            wordWrap: PdfWordWrapType.word,
          ),
        );
      }
      // [비동기] 채운 PDF를 bytes로 만들어 FilledPdf로 돌려준다
      final bytes = await document.save();
      return FilledPdf(bytes: bytes, overflowKeys: overflow);
    } finally {
      document.dispose();
    }
  }

  /// 4. 앱 문서 폴더에 교내장학금신청서_{이름}.pdf로 저장 → 5. 경로 반환 (같은 이름이면 새로 덮어씀)
  /// [비동기] [흐름:신청서작성 6] 이전 단계: fillBytes() → saveFile() → 다음 단계: DemoFormRepository.buildFile()이 updateForm({'status': 'ready'}) 후 경로 반환 → _FormReviewScreenState._load() setState 미리보기
  // [시험:Q34] saveFile: getApplicationDocumentsDirectory() 폴더에 File.writeAsBytes로 저장 → 경로 반환
  Future<String> saveFile(List<int> bytes, String applicantName) async {
    // [통신] [비동기] 대응표에서 출력 파일명 규칙(outputPrefix·outputExtension)을 읽는다
    final map = jsonDecode(await rootBundle.loadString(_mapAsset)) as Map<String, dynamic>;
    // 파일 이름에 쓸 수 없는 문자·공백을 '_'로 바꾼다
    final safeName = applicantName.trim().replaceAll(RegExp(r'[\\/:*?"<>|\s]+'), '_');
    final fileName = '${map['outputPrefix']}_${safeName.isEmpty ? 'applicant' : safeName}.${map['outputExtension']}';
    // [강의 밖] [비동기] path_provider: 앱 전용 문서 폴더 경로
    final dir = await getApplicationDocumentsDirectory();
    final file = File('${dir.path}/$fileName');
    // [비동기] dart:io File에 bytes를 쓴다 (flush: true로 디스크 기록까지 기다림)
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }
}
