// ===== [구조] notice.dart =====
// 역할: 장학 공지 1건(제목·요약·필요 서류·마감·원문 링크·양식 템플릿) 모델
// 계층: Model
// 누가 나를 쓰나: NoticeRepository(Demo·Firestore), ApiFormRepository(공지 후보), ConversationAnalysisRepository(Api·Demo·Script), AnalysisResult(찾은 서류),
//               DemoScript(대본 카드), CallViewModel, 통화 화면 '찾은 서류' 카드
// 내가 쓰는 것: cloud_firestore(Timestamp)
// 데이터 출처: Demo는 assets/data/notices_demo.json, Firestore는 notices/{id}(공지 수집기가 씀)
// 관련 흐름: [흐름:요구사항분석 2] [흐름:공지수집 3]
// 수업 개념: [수업:2장 Dart] [수업:10장 Firebase]
import 'package:cloud_firestore/cloud_firestore.dart';

/// 장학 공지 1건
/// [수업:2장 Dart] final 필드 + const 생성자. 마감·신청 시작은 없을 수 있어 nullable
class Notice {
  final String id;
  final String title; // 한국어 제목 (담당자 화면)
  final String titleEn; // 영어 제목 (학생 화면). 없으면 title
  /// 공지 요약
  final String summary;
  final List<String> documents; // 필요 서류
  /// 신청 시작일 (없을 수 있다)
  final DateTime? applyStart;
  /// 마감일 (없을 수 있다)
  final DateTime? deadline;
  final String url; // 원문 링크
  final String contactId; // contacts.json의 담당 부서 id
  final String? templateId; // 좌표가 등록된 양식이면 id, 없으면 '원문 보기'만

  const Notice({
    required this.id,
    required this.title,
    required this.titleEn,
    required this.summary,
    required this.documents,
    required this.url,
    required this.contactId,
    this.applyStart,
    this.deadline,
    this.templateId,
  });

  /// 화면 언어에 맞는 제목: 한국어거나 영어 제목이 없으면 title, 아니면 titleEn
  String titleFor(String lang) => lang == 'ko' || titleEn.isEmpty ? title : titleEn;

  // 2주차 factory fromJson
  // [통신] [수업:2장 Dart] JSON 문자열 날짜(Demo·분석 문서)와 Firestore Timestamp(수집기) 둘 다 받는다
  factory Notice.fromJson(Map<String, dynamic> json) {
    final title = json['title'] as String? ?? '';
    return Notice(
      id: json['id'] as String? ?? '',
      title: title,
      titleEn: json['titleEn'] as String? ?? title,
      summary: json['summary'] as String? ?? '',
      documents: List<String>.from(json['documents'] as List? ?? const []),
      applyStart: _date(json['applyStart']),
      deadline: _date(json['deadline']),
      url: json['url'] as String? ?? '',
      contactId: json['contactId'] as String? ?? 'contact_student_support',
      templateId: json['templateId'] as String?,
    );
  }

  // 10장 30쪽: Firestore(analysis/current)에 함께 저장할 Map. 날짜는 ISO 문자열
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'titleEn': titleEn,
      'summary': summary,
      'documents': documents,
      if (applyStart != null) 'applyStart': applyStart!.toIso8601String(),
      if (deadline != null) 'deadline': deadline!.toIso8601String(),
      'url': url,
      'contactId': contactId,
      if (templateId != null) 'templateId': templateId,
    };
  }

  // Firestore Timestamp와 ISO 문자열 날짜를 모두 DateTime으로 바꾼다 (그 밖에는 null)
  static DateTime? _date(Object? value) {
    if (value is Timestamp) return value.toDate();
    if (value is String && value.isNotEmpty) return DateTime.tryParse(value);
    return null;
  }
}
