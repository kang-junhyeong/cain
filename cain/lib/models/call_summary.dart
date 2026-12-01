/// 통화 요약 5항목 (기획서 장면 04 끝)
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
