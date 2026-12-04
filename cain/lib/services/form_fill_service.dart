// ===== [구조] form_fill_service.dart =====
// 역할: assets의 원본 신청서 PDF(AcroForm) 칸에 값을 채워 평탄화한 bytes를 만들고, 앱 문서 폴더에 파일로 저장한다
// 계층: Service
// 누가 나를 쓰나: DemoFormRepository.buildFile() (main.dart에서 FormFillService() 생성)
// 내가 쓰는 것: rootBundle(assets/forms/form_map.json·원본 PDF·한글 폰트), syncfusion_flutter_pdf(PdfDocument), path_provider, dart:io(File)
// 관련 흐름: [흐름:신청서작성 6]
// 수업 개념: [수업:6장 비동기HTTP] (Future/async/await, jsonDecode). PDF 편집 자체는 [강의 밖]
// [강의 밖] 원본 양식 파일에 값 채우기·파일 저장 서비스 (기획서 1-1 FormFillService, 장면 07)
// 이유: 수업에는 파일 편집이 없다. 원본 신청서 PDF(AcroForm)의 칸을 이름으로 찾아 값을 넣고,
// 한글 폰트를 지정한 뒤 평탄화(flatten)해서 PC·폰 어느 뷰어에서도 원본 모양 그대로 보이게 한다.
// 패키지: syncfusion_flutter_pdf (Syncfusion Community License 필요), path_provider
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

/// 채운 결과: PDF bytes와 최소 글자 크기로도 칸을 넘친 칸 키 목록
/// [수업:2장 Dart] 결과 묶음 클래스: final 필드 + const 생성자(명명된 매개변수)
class FilledPdf {
  final List<int> bytes;
  final List<String> overflowKeys;

  const FilledPdf({required this.bytes, required this.overflowKeys});
}

/// [구조] [강의 밖] PDF 채우기 전용 서비스. 칸 값(Map)은 DemoFormRepository가 Firestore에서 읽어 넘긴다
class FormFillService {
  // 칸 키 ↔ PDF 필드 이름 대응표 (원본 파일·폰트 경로, 출력 파일명 규칙 포함)
  static const _mapAsset = 'assets/forms/form_map.json';

  /// 1. 원본 bytes(rootBundle) → 2. 대응표대로 값 채우기 → 3. 한글 폰트 → 평탄화
  /// 수정할 때도 항상 assets의 원본 양식에서 다시 채운다 (이전 결과 파일을 고치지 않음)
  /// [비동기] [흐름:신청서작성 6] 이전 단계: _FormReviewScreenState._load() → DemoFormRepository.buildFile()(getForm → values) → fillBytes() → 다음 단계: saveFile()
  Future<FilledPdf> fillBytes(Map<String, String> values) async {
    // [통신] [비동기] 대응표 JSON을 읽어 jsonDecode → Map
    final map = jsonDecode(await rootBundle.loadString(_mapAsset)) as Map<String, dynamic>;
    // [비동기] 원본 PDF와 한글 폰트를 bytes로 읽는다
    final source = (await rootBundle.load(map['source'] as String)).buffer.asUint8List();
    final fontData = (await rootBundle.load(map['font'] as String)).buffer.asUint8List();
    final fieldMap = map['fields'] as Map<String, dynamic>;

    // [강의 밖] 원본 bytes로 PDF 문서 객체를 연다 (finally에서 dispose)
    final document = PdfDocument(inputBytes: source);
    final fonts = <double, PdfTrueTypeFont>{}; // 글자 크기별로 한 번만 만든다 (폰트 파일이 큼)
    PdfTrueTypeFont fontOf(double size) => fonts.putIfAbsent(size, () => PdfTrueTypeFont(fontData, size));
    final overflow = <String>[];

    // [비동기] try/finally: 중간에 실패해도 PDF 객체를 반드시 dispose
    try {
      // [강의 밖] AcroForm 필드를 하나씩 돌며 글자 칸(PdfTextBoxField)만 채운다
      final fields = document.form.fields;
      for (var i = 0; i < fields.count; i++) {
        final field = fields[i];
        if (field is! PdfTextBoxField) continue;
        // 대응표에서 이 PDF 필드에 들어갈 칸 키를 찾는다
        String? key;
        Map<String, dynamic>? spec;
        fieldMap.forEach((k, v) {
          final s = v as Map<String, dynamic>;
          if (s['field'] == field.name) {
            key = k;
            spec = s;
          }
        });
        if (key == null || spec == null) continue; // signature 등: 비워 둠
        final value = values[key!] ?? '';
        if (value.isEmpty) continue;

        // 칸을 넘치면 글자 크기를 줄인다 (최소 minFontSize, 기본 8pt). 원본 칸 크기는 바꾸지 않음
        var size = (spec!['fontSize'] as num? ?? 10).toDouble();
        final minSize = (spec!['minFontSize'] as num? ?? 8).toDouble();
        final width = field.bounds.width - 4;
        final height = field.bounds.height - 4;
        // [강의 밖] 글자 크기를 1pt씩 줄여 칸에 맞춘다. 최소 크기로도 넘치면 overflow(overflowKeys)에 기록
        while (true) {
          final font = fontOf(size);
          final fits = field.multiline
              ? font.measureString(value, layoutArea: Size(width, 0)).height <= height
              : font.measureString(value).width <= width;
          if (fits) break;
          if (size - 1 < minSize) {
            overflow.add(key!);
            break;
          }
          size -= 1;
        }
        // [강의 밖] 맞춘 크기의 한글 폰트를 지정하고 칸에 값을 넣는다
        field.font = fontOf(size);
        field.text = value;
      }
      // 평탄화: 입력 필드를 보통 글자로 굳혀 뷰어의 폰트 대체와 상관없이 한글이 그대로 보이게 한다
      document.form.flattenAllFields();
      // [비동기] 채운 PDF를 bytes로 만들어 FilledPdf로 돌려준다
      final bytes = await document.save();
      return FilledPdf(bytes: bytes, overflowKeys: overflow);
    } finally {
      document.dispose();
    }
  }

  /// 4. 앱 문서 폴더에 장학금신청서_2026_{이름}.pdf로 저장 → 5. 경로 반환 (같은 이름이면 새로 덮어씀)
  /// [비동기] [흐름:신청서작성 6] 이전 단계: fillBytes() → saveFile() → 다음 단계: DemoFormRepository.buildFile()이 updateForm({'status': 'ready'}) 후 경로 반환 → _FormReviewScreenState._load() setState 미리보기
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
