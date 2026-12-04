// ===== [구조] localized_text.dart =====
// 역할: 문구 하나의 다국어 값(ko·en·zh·bn)과 언어별 폴백 규칙
// 계층: Model
// 누가 나를 쓰나: Building, Contact, Scholarship, ServiceModel·GuideStep 모델과 이 값을 resolve(locale)로 표시하는 화면들
// 내가 쓰는 것: 없음 (순수 Dart)
// 관련 흐름: [흐름:언어선택 4] (선택한 locale로 resolve)
// 수업 개념: [수업:2장 Dart]
/// [수업:2장 Dart] ko·en은 필수, zh·bn은 번역이 없을 수 있어 String?
class LocalizedText {
  final String ko;
  final String en;
  final String? zh;
  final String? bn;

  const LocalizedText({
    required this.ko,
    required this.en,
    this.zh,
    this.bn,
  });

  // [통신] [수업:2장 Dart] JSON {ko, en, zh, bn} → 객체
  // null 처리: ko·en이 없으면 '', zh·bn은 null 그대로 두고 resolve()에서 폴백
  factory LocalizedText.fromJson(Map<String, dynamic> json) {
    return LocalizedText(
      ko: json['ko'] as String? ?? '',
      en: json['en'] as String? ?? '',
      zh: json['zh'] as String?,
      bn: json['bn'] as String?,
    );
  }

  /// 선택한 언어로 텍스트를 반환한다.
  /// 해당 언어 번역이 없으면 영어(en), 그다음 한국어(ko)로 폴백한다.
  /// [수업:2장 Dart] switch로 언어별 분기
  String resolve(String locale) {
    switch (locale) {
      case 'ko':
        return ko.isNotEmpty ? ko : en;
      case 'en':
        return en.isNotEmpty ? en : ko;
      case 'zh':
        if (zh != null && zh!.isNotEmpty) return zh!;
        return en.isNotEmpty ? en : ko;
      case 'bn':
        if (bn != null && bn!.isNotEmpty) return bn!;
        return en.isNotEmpty ? en : ko;
      default:
        return en.isNotEmpty ? en : ko;
    }
  }

  /// 번역이 없어 폴백 언어를 사용하고 있는지 여부
  bool isFallback(String locale) {
    switch (locale) {
      case 'zh':
        return zh == null || zh!.isEmpty;
      case 'bn':
        return bn == null || bn!.isEmpty;
      default:
        return false;
    }
  }
}
