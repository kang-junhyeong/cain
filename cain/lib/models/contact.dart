// ===== [구조] contact.dart =====
// 역할: 담당 부서 연락처 1개(부서·업무·전화·건물·공식 URL) 모델 (assets/data/contacts.json)
// 계층: Model
// 누가 나를 쓰나: ContactRepository, ScholarshipInquiryViewModel, StaffWaitingViewModel
// 내가 쓰는 것: localized_text.dart(LocalizedText)
// 관련 흐름: [흐름:장학금문의 3] [흐름:통역통화 1]
// 수업 개념: [수업:2장 Dart]
import 'localized_text.dart';

/// [수업:2장 Dart] final 필드 + const 생성자. buildingId·officialUrl은 없는 부서가 있어 nullable
class Contact {
  /// 연락처 id (scholarships.json의 contactId, 담당자 프로필 departmentId와 같다)
  final String id;
  /// 부서 이름
  final LocalizedText department;
  /// 담당 업무
  final LocalizedText duty;
  /// 전화번호 (없으면 '')
  final String phone;
  final String? buildingId;
  final String? officialUrl;

  const Contact({
    required this.id,
    required this.department,
    required this.duty,
    required this.phone,
    this.buildingId,
    this.officialUrl,
  });

  // [통신] [수업:2장 Dart] [흐름:장학금문의 3] ContactRepository가 contacts.json 목록을 변환 → ScholarshipInquiryViewModel.lookup()·StaffWaitingViewModel.start()의 getById
  // null 처리: phone이 없으면 '', 다국어 필드는 하위 Map을 LocalizedText.fromJson에 넘긴다
  factory Contact.fromJson(Map<String, dynamic> json) {
    return Contact(
      id: json['id'] as String,
      department: LocalizedText.fromJson(json['department'] as Map<String, dynamic>),
      duty: LocalizedText.fromJson(json['duty'] as Map<String, dynamic>),
      phone: json['phone'] as String? ?? '',
      buildingId: json['buildingId'] as String?,
      officialUrl: json['officialUrl'] as String?,
    );
  }
}
