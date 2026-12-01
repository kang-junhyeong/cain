import 'localized_text.dart';

/// 데모 장학금 1건 (assets/data/scholarships.json)
class Scholarship {
  final String id;
  final LocalizedText name;
  final String noticeUrl;
  final String contactId; // contacts.json의 id (담당 부서)
  final DateTime applyStart;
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
