// ===== [구조] call_summary.dart =====
// 역할: 통화 요약 5항목(신청 대상·준비 서류·신청서 위치·제출 방법·마감) 모델
// 계층: Model
// 누가 나를 쓰나: ApiTranslationRepository·DemoTranslationRepository·TranslationRepository.summarize(), CallSummaryScreen
// 내가 쓰는 것: 없음 (순수 Dart)
// 관련 흐름: [흐름:통화요약 3] [흐름:통화요약 4]
// 수업 개념: [수업:2장 Dart] [수업:5장 생성형AI]
/// 통화 요약 5항목 (기획서 장면 04 끝)
/// [수업:2장 Dart] final 필드 + const 생성자 (DemoTranslationRepository는 const CallSummary(...)로 직접 만든다)
class CallSummary {
  final String eligibility; // 신청 대상
  final String documents; // 준비 서류
  final String formLocation; // 신청서 위치
  final String submitMethod; // 제출 방법
  final String deadline; // 마감

  const CallSummary({
    required this.eligibility,
    required this.documents,
    required this.formLocation,
    required this.submitMethod,
    required this.deadline,
  });

  // 2주차 factory fromJson: 키가 없으면 빈 문자열
  // [통신] [AI] [수업:2장 Dart] [흐름:통화요약 3] 이전 단계: ApiTranslationRepository.summarize() → AiTextService.ask() → _decodeObject() → fromJson → 다음 단계: [흐름:통화요약 4] _CallSummaryScreenState._load() setState(_summary)
  // null 처리: AI가 대화에 없는 항목의 키를 빼먹어도 `as String? ?? ''`로 빈 칸
  factory CallSummary.fromJson(Map<String, dynamic> json) {
    return CallSummary(
      eligibility: json['eligibility'] as String? ?? '',
      documents: json['documents'] as String? ?? '',
      formLocation: json['formLocation'] as String? ?? '',
      submitMethod: json['submitMethod'] as String? ?? '',
      deadline: json['deadline'] as String? ?? '',
    );
  }
}
