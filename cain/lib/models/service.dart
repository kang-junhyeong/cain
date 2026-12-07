// ===== [구조] service.dart =====
// 역할: 학교 서비스 1개(ServiceModel) 모델 (assets/data/services.json). 홈 화면 서비스 카드 표시에만 쓴다.
//       [시연 고정] 안내 단계·준비물 등 카드에 안 쓰는 JSON 키는 읽지 않는다.
// 계층: Model
// 누가 나를 쓰나: LocalServiceRepository, ServiceRepository, HomeViewModel, ServiceCard
// 내가 쓰는 것: localized_text.dart(LocalizedText)
// 관련 흐름: [흐름:서비스검색 2]
// 수업 개념: [수업:2장 Dart]
import 'localized_text.dart';

/// [수업:2장 Dart] final 필드 + const 생성자. 문구 필드는 모두 LocalizedText
class ServiceModel {
  /// 서비스 id
  final String id;
  /// 카드 제목
  final LocalizedText title;
  /// 카드 요약
  final LocalizedText summary;
  /// 위치
  final LocalizedText location;
  /// 카드 아이콘 이름 (없으면 'info')
  final String iconName;
  /// 검수 상태 ('approved'면 검수 완료 배지)
  final String verificationStatus;

  const ServiceModel({
    required this.id,
    required this.title,
    required this.summary,
    required this.location,
    required this.iconName,
    required this.verificationStatus,
  });

  // [통신] [수업:2장 Dart] [흐름:서비스검색 2] LocalServiceRepository가 services.json 목록을 변환 → HomeViewModel.loadFeatured()/search()
  factory ServiceModel.fromJson(Map<String, dynamic> json) {
    return ServiceModel(
      id: json['id'] as String,
      title: LocalizedText.fromJson(json['title'] as Map<String, dynamic>),
      summary: LocalizedText.fromJson(json['summary'] as Map<String, dynamic>),
      location: LocalizedText.fromJson(json['location'] as Map<String, dynamic>),
      // null 처리: 선택 키는 ?? 기본값('info', 'pending')
      iconName: json['iconName'] as String? ?? 'info',
      verificationStatus: json['verificationStatus'] as String? ?? 'pending',
    );
  }

  // [수업:2장 Dart] getter: 검수 승인('approved') 여부
  bool get isVerified => verificationStatus == 'approved';
}
