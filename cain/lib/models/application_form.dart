// ===== [구조] application_form.dart =====
// 역할: 신청서(calls/{id}/form/current) 데이터 모델. 칸 1개(FormFieldValue), 신청서 전체(ApplicationForm), AI 작업 단계(FormStep), 신청 사유 정리본(ReasonDraft)
// 계층: Model
// 누가 나를 쓰나: DemoFormRepository, FormRepository, ApiTranslationRepository·DemoTranslationRepository·TranslationRepository, ApplicationViewModel, CallViewModel, FormLivePanel, FormReviewScreen, FormEditScreen
// 내가 쓰는 것: 없음 (순수 Dart)
// 관련 흐름: [흐름:장학금문의 4] [흐름:신청서작성 1] [흐름:신청서작성 2] [흐름:신청서작성 4] [흐름:신청서작성 5] [흐름:신청서작성 6]
// 수업 개념: [수업:2장 Dart]
/// 신청서 칸 순서 (calls/{id}/form/current의 fields 키)
/// [수업:2장 Dart] const List: 칸 키 순서를 한 곳에서 정한다
const kFormFieldKeys = [
  'name', 'studentId', 'department', 'grade', 'phone', 'email', // 👤 가입 정보
  'eligibility', 'documents', 'deadline', 'submitMethod', // 💬 통화
  'reason', // ✍️ 학생 입력 (P8)
];

/// 신청서 칸 1개. source가 "임의 작성 금지"의 근거다 (기획서 장면 05~06)
/// [수업:2장 Dart] final 필드 + const 생성자 (명명된 매개변수, messageId·filledAt은 선택이라 nullable)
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

  // [수업:2장 Dart] getter + =>
  bool get isEmpty => value.isEmpty;

  // 2주차 factory fromJson
  // [통신] [수업:2장 Dart] Firestore Map → 객체
  // null 처리: 아직 안 채운 칸은 키가 없을 수 있어 `as String? ?? ''`로 빈 문자열, filledAt은 num?로 받아 ?.toInt() (숫자가 int·double 어느 쪽으로 와도 됨)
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
  // [통신] [수업:2장 Dart] [흐름:장학금문의 4] [흐름:신청서작성 1] [흐름:신청서작성 5]
  // DemoFormRepository.initFromProfile()·updateFromMessage()·saveStudentAnswers()가 toJson() → CloudCallService.setForm/updateForm
  // null인 선택 필드는 컬렉션 if로 빼서 문서에 넣지 않는다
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
/// [수업:2장 Dart] 칸 키 → FormFieldValue Map + 상태
class ApplicationForm {
  final Map<String, FormFieldValue> fields;
  final String status; // 'filling' | 'drafted' | 'ready'

  const ApplicationForm({required this.fields, required this.status});

  /// [통신] [수업:2장 Dart] [흐름:신청서작성 1] [흐름:신청서작성 2] [흐름:신청서작성 6]
  /// 이전 단계: CloudCallService.formSnapshots/getForm → DemoFormRepository.watchForm()/updateFromMessage()/buildFile() → 다음 단계: FormLivePanel·ApplicationViewModel 표시 / FormFillService.fillBytes()
  /// null 처리: fields가 없으면 빈 Map(?? {}), status가 없으면 'filling'
  factory ApplicationForm.fromJson(Map<String, dynamic> json) {
    final raw = json['fields'] as Map<String, dynamic>? ?? {};
    return ApplicationForm(
      // [수업:2장 Dart] Map.map: 칸마다 하위 Map을 FormFieldValue.fromJson으로 바꾼다
      fields: raw.map((key, value) => MapEntry(key, FormFieldValue.fromJson(value as Map<String, dynamic>))),
      status: json['status'] as String? ?? 'filling',
    );
  }
}

/// 장면 05 AI 작업 진행 단계 (0: 공지 열기, 1: 첨부파일 찾기, 2: 양식 다운로드·항목 확인)
/// [수업:2장 Dart] [흐름:신청서작성 2] DemoFormRepository.findForm()의 async* Stream이 흘려보내는 값
class FormStep {
  final int index;
  final bool done;

  const FormStep({required this.index, required this.done});
}

/// 장면 06: 신청 사유 정리본 (한국어 정리 + 영어 역번역)
/// [AI] AI가 정리한 신청 사유를 담는다 (Demo는 DemoTranslationRepository가 const로 직접 만든다)
class ReasonDraft {
  final String korean; // 신청서에 들어갈 문장
  final String backTranslation; // 학생이 뜻을 확인하는 영어 역번역

  const ReasonDraft({required this.korean, required this.backTranslation});

  // 2주차 factory fromJson
  // [통신] [AI] [수업:2장 Dart] [흐름:신청서작성 4] 이전 단계: ApiTranslationRepository.polishReason() → AiTextService.ask() → _decodeObject() → fromJson → 다음 단계: ApplicationViewModel._polish()가 _draft로 미리보기
  // null 처리: AI가 키를 빠뜨려도 앱이 멈추지 않게 `as String? ?? ''`
  factory ReasonDraft.fromJson(Map<String, dynamic> json) {
    return ReasonDraft(
      korean: json['korean'] as String? ?? '',
      backTranslation: json['backTranslation'] as String? ?? '',
    );
  }
}
