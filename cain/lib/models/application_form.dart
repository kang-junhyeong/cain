/// 신청서 칸 순서 (calls/{id}/form/current의 fields 키)
const kFormFieldKeys = [
  'name', 'studentId', 'department', 'grade', 'phone', 'email', // 👤 가입 정보
  'eligibility', 'documents', 'deadline', 'submitMethod', // 💬 통화
  'reason', // ✍️ 학생 입력 (P8)
];

/// 신청서 칸 1개. source가 "임의 작성 금지"의 근거다 (기획서 장면 05~06)
class FormFieldValue {
  final String label; // 원본 양식의 한국어 칸 이름 (P9에서 양식 채울 때 사용)
  final String value;
  final String source; // 'profile' | 'call' | 'student' (빈 칸은 '')
  final String? messageId; // 통화에서 채운 경우 근거 발화
  final int? filledAt; // 통화에서 채운 경우 통화 시작 후 경과 초 (💬 통화 mm:ss)

  const FormFieldValue({
    required this.label,
    required this.value,
    required this.source,
    this.messageId,
    this.filledAt,
  });

  bool get isEmpty => value.isEmpty;

  // 2주차 factory fromJson
  factory FormFieldValue.fromJson(Map<String, dynamic> json) {
    return FormFieldValue(
      label: json['label'] as String? ?? '',
      value: json['value'] as String? ?? '',
      source: json['source'] as String? ?? '',
      messageId: json['messageId'] as String?,
      filledAt: (json['filledAt'] as num?)?.toInt(),
    );
  }

  // 10장 30쪽: Firestore에 저장할 Map
  Map<String, dynamic> toJson() {
    return {
      'label': label,
      'value': value,
      'source': source,
      if (messageId != null) 'messageId': messageId,
      if (filledAt != null) 'filledAt': filledAt,
    };
  }
}

/// 신청서 calls/{id}/form/current (기획서 1-5)
class ApplicationForm {
  final Map<String, FormFieldValue> fields;
  final String status; // 'filling' | 'drafted' | 'ready'

  const ApplicationForm({required this.fields, required this.status});

  factory ApplicationForm.fromJson(Map<String, dynamic> json) {
    final raw = json['fields'] as Map<String, dynamic>? ?? {};
    return ApplicationForm(
      fields: raw.map((key, value) => MapEntry(key, FormFieldValue.fromJson(value as Map<String, dynamic>))),
      status: json['status'] as String? ?? 'filling',
    );
  }
}

/// 장면 05 AI 작업 진행 단계 (0: 공지 열기, 1: 첨부파일 찾기, 2: 양식 다운로드·항목 확인)
class FormStep {
  final int index;
  final bool done;

  const FormStep({required this.index, required this.done});
}

/// 장면 06: 신청 사유 정리본 (한국어 정리 + 영어 역번역)
class ReasonDraft {
  final String korean; // 신청서에 들어갈 문장
  final String backTranslation; // 학생이 뜻을 확인하는 영어 역번역

  const ReasonDraft({required this.korean, required this.backTranslation});

  // 2주차 factory fromJson
  factory ReasonDraft.fromJson(Map<String, dynamic> json) {
    return ReasonDraft(
      korean: json['korean'] as String? ?? '',
      backTranslation: json['backTranslation'] as String? ?? '',
    );
  }
}
