// ===== [구조] application_form.dart =====
// 역할: 신청서(calls/{id}/form/current) 데이터 모델. 칸 1개(FormFieldValue), 신청서 전체(ApplicationForm), AI 작업 단계(FormStep), 신청 사유 정리본(ReasonDraft)
// 계층: Model
// 누가 나를 쓰나: FormRepository·DemoFormRepository·ApiFormRepository, TranslationRepository(Api·Demo·Script), ConversationAnalysisRepository(Api·Demo·Script),
//               ApplicationViewModel, CallViewModel, FormLivePanel, FormOverlayView, FormReviewScreen, FormEditScreen
// 내가 쓰는 것: 없음 (순수 Dart)
// 관련 흐름: [흐름:장학금문의 4] [흐름:신청서작성 1] [흐름:신청서작성 2] [흐름:신청서작성 4] [흐름:신청서작성 5] [흐름:신청서작성 6]
// 수업 개념: [수업:2장 Dart]
/// 신청서 칸 순서 (calls/{id}/form/current의 fields 키)
/// [수업:2장 Dart] const List: 칸 키 순서를 한 곳에서 정한다
/// [시험:Q25] 신청서 칸 키 11개: 프로필 6칸(name~email) / 통화 4칸(eligibility~submitMethod) / 학생 입력(reason)
const kFormFieldKeys = [
  'name', 'studentId', 'department', 'grade', 'phone', 'email', // 👤 프로필
  'eligibility', 'documents', 'deadline', 'submitMethod', // 💬 통화
  'reason', // ✍️ 학생 입력 (P8)
];

/// [흐름:장학금문의 4] 로그인 정보(프로필)로 통화 시작 때 채우는 인적사항 6칸 (source 'profile').
/// 대화·키워드 규칙·대본·AI 어느 것도 이 칸을 덮어쓰지 않는다
/// [시험:Q25][시험:Q26] 프로필에서 채우는 인적사항 6칸 키
const kProfileFieldKeys = ['name', 'studentId', 'department', 'grade', 'phone', 'email'];

/// [흐름:요구사항분석 5] 대화로 채우는 칸 (신청 자격·제출 서류·마감·제출 방법). 신청 사유는 학생이 따로 말한다
/// 프로필 칸은 AI에 보내지도, AI가 채우지도 않는다
/// [시험:Q25][시험:Q28] 통화(대화 분석)로 채우는 4칸 키
const kCallFieldKeys = ['eligibility', 'documents', 'deadline', 'submitMethod'];

/// [흐름:요구사항분석 0] 미리 보기 값의 근거 id 앞부분 (preview_ + 말하는 중인 차례 id)
const kPreviewPrefix = 'preview_';

/// 미리 보기 값의 확신도: 0.7 미만이라 '확인 중'(점선)으로 보이고, 확정 값(대본 0.95·AI·규칙 0.75)이 오면 덮인다
/// [시험:Q30] 말하는 도중 미리 보기 값은 이 확신도(0.5)로 저장돼 '확인 중' 칸이 된다
const kPreviewConfidence = 0.5;

/// 신청서 칸 1개. source가 "임의 작성 금지"의 근거다 (기획서 장면 05~06)
/// [수업:2장 Dart] final 필드 + const 생성자 (명명된 매개변수, messageId·filledAt은 선택이라 nullable)
class FormFieldValue {
  final String label; // 원본 양식의 한국어 칸 이름 (P9에서 양식 채울 때 사용)
  /// 칸에 들어갈 값 (빈 칸은 '')
  final String value;
  // [시험:Q26][시험:Q29] 값 출처: 'profile'(인적사항 6칸) / 'call'(대화 분석) / 'rule'(AI 실패 → 키워드 규칙) / 'student'
  final String source; // 'profile' | 'call' | 'rule'(AI 실패 → 키워드 규칙) | 'student' (빈 칸은 '')
  final String? messageId; // 통화에서 채운 경우 근거 발화
  final int? filledAt; // 통화에서 채운 경우 통화 시작 후 경과 초 (💬 통화 mm:ss)
  // [흐름:요구사항분석 5] AI 분석(CAIN_FORM=api)으로 채운 칸만 쓴다. Demo 칸은 null·false라 문서에 들어가지 않는다
  final double? confidence; // AI 확신도 0~1 (0.7 미만이면 '확인 중')
  final bool stale; // 서류가 바뀌어 이전 서류에서 온 값 (지우지 않고 보관)

  const FormFieldValue({
    required this.label,
    required this.value,
    required this.source,
    this.messageId,
    this.filledAt,
    this.confidence,
    this.stale = false,
  });

  // [수업:2장 Dart] getter + =>
  bool get isEmpty => value.isEmpty;
  // 학생이 직접 입력·수정한 칸 → AI가 덮어쓰지 않는다 (병합 규칙 1)
  bool get editedByUser => source == 'student';
  // 통화에서 채운 칸: AI 분석('call')과 AI 실패 때의 키워드 규칙('rule')을 같은 것으로 본다 (덮어쓰기 규칙)
  bool get fromCall => source == 'call' || source == 'rule';
  // AI 확신도가 기준 미만이면 '확인 중' (점선 표시)
  // [시험:Q30] '확인 중' 칸 판단: confidence가 0.7 미만
  bool get checking => confidence != null && confidence! < 0.7;
  // [흐름:요구사항분석 0] 말하는 도중 미리 보기 값: 근거가 아직 '말하는 중인 차례'(preview_차례id)다. 확정 문장 분석이 확정하거나 지운다
  bool get provisional => messageId?.startsWith(kPreviewPrefix) == true;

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
      confidence: (json['confidence'] as num?)?.toDouble(),
      stale: json['stale'] as bool? ?? false,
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
      if (confidence != null) 'confidence': confidence,
      if (stale) 'stale': true,
    };
  }
}

/// 신청서 calls/{id}/form/current (기획서 1-5)
/// [수업:2장 Dart] 칸 키 → FormFieldValue Map + 상태
class ApplicationForm {
  /// 칸 키(kFormFieldKeys) → 칸 값
  final Map<String, FormFieldValue> fields;
  final String status; // 'filling' | 'drafted' | 'ready'
  final String? noticeId; // [흐름:요구사항분석 5] AI가 찾은 공지 id (CAIN_FORM=api일 때만 저장)

  // [흐름:요구사항분석 5] 찾은 서류 카드·원본 양식을 보여 줄지 (양쪽 폰 동시). 통화 시작 때 false, 서류를 찾으면 true (다시 false가 되지 않는다)
  // 문서에 값이 없으면(이전 통화 문서) 처음부터 보여 준다
  // [시험:Q27] 서류(양식) 공개 여부: 분석 결과 revealsForm이면 ApiFormRepository가 true로 저장 → watchForm → CallViewModel.formRevealed
  final bool revealed;

  const ApplicationForm({required this.fields, required this.status, this.noticeId, this.revealed = true});

  /// [통신] [수업:2장 Dart] [흐름:신청서작성 1] [흐름:신청서작성 2] [흐름:신청서작성 6]
  /// 이전 단계: CloudCallService.formSnapshots/getForm → DemoFormRepository.watchForm()/updateFromMessage()/buildFile() → 다음 단계: FormLivePanel·ApplicationViewModel 표시 / FormFillService.fillBytes()
  /// null 처리: fields가 없으면 빈 Map(?? {}), status가 없으면 'filling'
  factory ApplicationForm.fromJson(Map<String, dynamic> json) {
    final raw = json['fields'] as Map<String, dynamic>? ?? {};
    return ApplicationForm(
      // [수업:2장 Dart] Map.map: 칸마다 하위 Map을 FormFieldValue.fromJson으로 바꾼다
      fields: raw.map((key, value) => MapEntry(key, FormFieldValue.fromJson(value as Map<String, dynamic>))),
      status: json['status'] as String? ?? 'filling',
      noticeId: json['noticeId'] as String?,
      revealed: json['revealed'] as bool? ?? true,
    );
  }
}

/// 장면 05 AI 작업 진행 단계 (0: 공지 열기, 1: 첨부파일 찾기, 2: 양식 다운로드·항목 확인)
/// [수업:2장 Dart] [흐름:신청서작성 2] DemoFormRepository.findForm()의 async* Stream이 흘려보내는 값
class FormStep {
  /// 단계 번호 (0~2)
  final int index;
  /// 그 단계가 끝났는지
  final bool done;

  const FormStep({required this.index, required this.done});
}

/// 장면 06: 신청 사유 정리본 (한국어 정리 + 영어 역번역)
/// [AI] AI가 정리한 신청 사유를 담는다 (Demo는 DemoTranslationRepository가 const로 직접 만든다)
/// [시험:Q32] TranslationRepository.polishReason()의 결과 (한국어 정리 korean + 영어 역번역 backTranslation)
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
