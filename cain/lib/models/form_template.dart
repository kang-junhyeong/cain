// ===== [구조] form_template.dart =====
// 역할: 좌표가 등록된 원본 양식(assets/forms/form_map.json) 모델: 페이지 크기(pt), 칸 좌표·라벨, 칸이 없는 '추가 정보' 키
// 계층: Model
// 누가 나를 쓰나: FormRepository·DemoFormRepository.loadTemplate() → FormOverlayView(원본 양식 위 실시간 오버레이)
// 내가 쓰는 것: 없음 (순수 Dart)
// 관련 흐름: [흐름:신청서작성 1] [흐름:요구사항분석 5]
// 수업 개념: [수업:2장 Dart]

/// 원본 양식의 칸 1개 (좌표 단위: pt, [왼쪽, 위, 너비, 높이])
class TemplateField {
  /// 신청서 칸 키 (kFormFieldKeys)
  final String key;
  /// 칸 위치 [왼쪽, 위, 너비, 높이] (pt)
  final List<double> rect;
  final String? labelKo; // 원본 양식의 한국어 라벨
  final String? labelEn; // 학생 화면에 띄울 영어 라벨
  final List<double>? labelRect; // 원본 라벨 위치 (영어 라벨을 바로 아래에 띄운다)
  // 영어 라벨 위치: 'below'(기본, 라벨 바로 아래) | 'above'(위) | 'left'(왼쪽). 원본 글자·옆 라벨과 겹치는 곳만 바꾼다
  final String labelAt;
  /// 여러 줄 칸인지
  final bool multiline;
  final Map<String, dynamic> spec; // FormFillService.valueOf()에 그대로 넘기는 원본 한 줄 (part·value 포함)

  const TemplateField({
    required this.key,
    required this.rect,
    required this.spec,
    this.labelKo,
    this.labelEn,
    this.labelRect,
    this.labelAt = 'below',
    this.multiline = false,
  });

  factory TemplateField.fromJson(Map<String, dynamic> json) {
    List<double>? nums(Object? v) => v is List ? v.map((n) => (n as num).toDouble()).toList() : null;
    return TemplateField(
      key: json['key'] as String,
      rect: nums(json['rect'])!,
      labelKo: json['labelKo'] as String?,
      labelEn: json['labelEn'] as String?,
      labelRect: nums(json['labelRect']),
      labelAt: json['labelAt'] as String? ?? 'below',
      multiline: json['multiline'] == true,
      spec: json,
    );
  }
}

/// 좌표가 등록된 양식 1개
class FormTemplate {
  /// 양식 id (JSON의 templateId)
  final String id;
  /// 페이지 너비 (pt)
  final double pageWidth;
  /// 페이지 높이 (pt)
  final double pageHeight;
  /// 좌표가 등록된 칸 목록
  final List<TemplateField> fields;
  final List<String> extraKeys; // 원본에 칸이 없는 정보 → 오버레이 옆 '추가 정보'(출력되지 않음)

  const FormTemplate({
    required this.id,
    required this.pageWidth,
    required this.pageHeight,
    required this.fields,
    required this.extraKeys,
  });

  // 2주차 factory fromJson
  factory FormTemplate.fromJson(Map<String, dynamic> json) {
    final page = (json['page'] as List? ?? const [595, 842]).map((n) => (n as num).toDouble()).toList();
    return FormTemplate(
      id: json['templateId'] as String? ?? '',
      pageWidth: page[0],
      pageHeight: page[1],
      fields: (json['fields'] as List).map((e) => TemplateField.fromJson(e as Map<String, dynamic>)).toList(),
      extraKeys: List<String>.from(json['extraKeys'] as List? ?? const []),
    );
  }
}
