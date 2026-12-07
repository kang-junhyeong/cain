// ===== [구조] scholarship.dart =====
// 역할: 데모 장학금 1건(이름·공지 URL·담당 부서·신청 기간) 모델
// 계층: Model
// 누가 나를 쓰나: DemoScholarshipRepository, ScholarshipRepository, ScholarshipInquiryViewModel, ApplicationViewModel, FormReviewScreen
// 내가 쓰는 것: localized_text.dart(LocalizedText)
// 관련 흐름: [흐름:장학금문의 3] [흐름:신청서작성 2]
// 수업 개념: [수업:2장 Dart]
import 'localized_text.dart';

/// 데모 장학금 1건 (assets/data/scholarships.json)
/// [수업:2장 Dart] final 필드 + const 생성자. 날짜는 DateTime
class Scholarship {
  /// 장학금 id
  final String id;
  /// 장학금 이름 (한국어·영어)
  final LocalizedText name;
  /// 공지 링크 (findByUrl로 찾는 기준)
  final String noticeUrl;
  final String contactId; // contacts.json의 id (담당 부서)
  /// 신청 시작일
  final DateTime applyStart;
  /// 신청 마감일
  final DateTime deadline;

  const Scholarship({
    required this.id,
    required this.name,
    required this.noticeUrl,
    required this.contactId,
    required this.applyStart,
    required this.deadline,
  });

  // 2주차 factory fromJson
  // [통신] [수업:2장 Dart] [흐름:장학금문의 3] [흐름:신청서작성 2] DemoScholarshipRepository가 scholarships.json 목록을 변환 → findByUrl()(ScholarshipInquiryViewModel.lookup) / getAll()(ApplicationViewModel.start)
  // 날짜 문자열은 DateTime.parse로 변환. 데모 데이터라 키가 항상 있어 as String (null 처리 없음)
  factory Scholarship.fromJson(Map<String, dynamic> json) {
    return Scholarship(
      id: json['id'] as String,
      name: LocalizedText.fromJson(json['name'] as Map<String, dynamic>),
      noticeUrl: json['noticeUrl'] as String,
      contactId: json['contactId'] as String,
      applyStart: DateTime.parse(json['applyStart'] as String),
      deadline: DateTime.parse(json['deadline'] as String),
    );
  }
}
