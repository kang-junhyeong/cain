// ===== [구조] service.dart =====
// 역할: 학교 서비스 1개(ServiceModel)와 그 안내 단계(GuideStep) 모델 (assets/data/services.json, 단계는 서비스 안에 들어 있음)
// 계층: Model
// 누가 나를 쓰나: LocalServiceRepository, ServiceRepository, DemoChatRepository, HomeViewModel, GuideViewModel, 서비스 목록·상세·준비·안내·완료·위치 화면, ServiceCard
// 내가 쓰는 것: localized_text.dart(LocalizedText)
// 관련 흐름: [흐름:서비스안내 1] [흐름:서비스안내 2] [흐름:서비스안내 5] [흐름:서비스검색 2]
// 수업 개념: [수업:2장 Dart]
import 'localized_text.dart';

/// [수업:2장 Dart] final 필드 + const 생성자. 문구 필드는 모두 LocalizedText, steps는 GuideStep 목록
class ServiceModel {
  final String id;
  final String categoryId;
  final LocalizedText title;
  final LocalizedText summary;
  final LocalizedText location;
  final LocalizedText hours;
  final LocalizedText requirements;
  final LocalizedText targetUsers;
  final String? buildingId;
  final List<String> contactIds;
  final String iconName;
  final String verificationStatus;
  final List<GuideStep> steps;

  /// 방문 전 준비물 체크리스트. 비어 있으면 화면에서 [requirements]를 한 항목으로 쓴다.
  final List<LocalizedText> checklist;

  const ServiceModel({
    required this.id,
    required this.categoryId,
    required this.title,
    required this.summary,
    required this.location,
    required this.hours,
    required this.requirements,
    required this.targetUsers,
    this.buildingId,
    required this.contactIds,
    required this.iconName,
    required this.verificationStatus,
    required this.steps,
    this.checklist = const [],
  });

  // [통신] [수업:2장 Dart] [흐름:서비스안내 1] [흐름:서비스검색 2] LocalServiceRepository가 services.json 목록을 변환 → HomeViewModel.loadFeatured()/search(), 목록·상세 화면
  factory ServiceModel.fromJson(Map<String, dynamic> json) {
    // [수업:2장 Dart] steps가 없으면 빈 목록(?? []), GuideStep.fromJson으로 바꾼 뒤 ..sort(캐스케이드)로 order 순 정렬
    final stepList = (json['steps'] as List<dynamic>? ?? [])
        .map((s) => GuideStep.fromJson(s as Map<String, dynamic>))
        .toList()
      ..sort((a, b) => a.order.compareTo(b.order));

    return ServiceModel(
      id: json['id'] as String,
      categoryId: json['categoryId'] as String,
      title: LocalizedText.fromJson(json['title'] as Map<String, dynamic>),
      summary: LocalizedText.fromJson(json['summary'] as Map<String, dynamic>),
      location: LocalizedText.fromJson(json['location'] as Map<String, dynamic>),
      hours: LocalizedText.fromJson(json['hours'] as Map<String, dynamic>),
      requirements: LocalizedText.fromJson(json['requirements'] as Map<String, dynamic>),
      targetUsers: LocalizedText.fromJson(json['targetUsers'] as Map<String, dynamic>),
      buildingId: json['buildingId'] as String?,
      // null 처리: 선택 키는 ?? 기본값([], 'info', 'pending')
      contactIds: (json['contactIds'] as List<dynamic>? ?? []).cast<String>(),
      iconName: json['iconName'] as String? ?? 'info',
      verificationStatus: json['verificationStatus'] as String? ?? 'pending',
      steps: stepList,
      checklist: (json['checklist'] as List<dynamic>? ?? [])
          .map((e) => LocalizedText.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  // [수업:2장 Dart] getter: 검수 승인('approved') 여부
  bool get isVerified => verificationStatus == 'approved';
}

/// [수업:2장 Dart] 안내 단계 1개. caution·imagePath는 없는 단계가 있어 nullable
class GuideStep {
  final String id;
  final String serviceId;
  final int order;
  final LocalizedText title;
  final LocalizedText body;
  final LocalizedText? caution;
  final String? imagePath;

  const GuideStep({
    required this.id,
    required this.serviceId,
    required this.order,
    required this.title,
    required this.body,
    this.caution,
    this.imagePath,
  });

  // [통신] [수업:2장 Dart] [흐름:서비스안내 5] ServiceModel.fromJson 안에서 불린다 → GuideViewModel이 next()/prev()로 넘기는 단계 데이터
  // null 처리: caution 키가 있을 때만 LocalizedText로 바꾸고 없으면 null (삼항 연산자)
  factory GuideStep.fromJson(Map<String, dynamic> json) {
    return GuideStep(
      id: json['id'] as String,
      serviceId: json['serviceId'] as String,
      order: json['order'] as int,
      title: LocalizedText.fromJson(json['title'] as Map<String, dynamic>),
      body: LocalizedText.fromJson(json['body'] as Map<String, dynamic>),
      caution: json['caution'] != null
          ? LocalizedText.fromJson(json['caution'] as Map<String, dynamic>)
          : null,
      imagePath: json['imagePath'] as String?,
    );
  }
}
