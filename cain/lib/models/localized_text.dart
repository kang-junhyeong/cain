// ===== [구조] localized_text.dart =====
// 역할: 문구 하나의 한국어·영어 값과 언어별 폴백 규칙 (JSON의 다국어 필드 {ko, en, ...})
// 계층: Model
// 누가 나를 쓰나: Contact, Scholarship, ServiceModel 모델과 이 값을 resolve(locale)로 표시하는 화면들
// 내가 쓰는 것: 없음 (순수 Dart)
// 관련 흐름: 화면 언어(kAppLang·kStudentLang)로 resolve
// 수업 개념: [수업:2장 Dart]

/// [수업:2장 Dart] ko·en 두 언어. JSON에 다른 언어 키가 있어도 읽지 않는다.
class LocalizedText {
  /// 한국어 값
  final String ko;
  /// 영어 값
  final String en;

  const LocalizedText({
    required this.ko,
    required this.en,
  });

  // [통신] [수업:2장 Dart] JSON {ko, en} → 객체
  // null 처리: ko·en이 없으면 ''
  factory LocalizedText.fromJson(Map<String, dynamic> json) {
    return LocalizedText(
      ko: json['ko'] as String? ?? '',
      en: json['en'] as String? ?? '',
    );
  }

  /// 선택한 언어로 텍스트를 반환한다. 한국어면 ko, 그 밖에는 en.
  /// 그 언어 값이 비어 있으면 다른 언어로 폴백한다.
  String resolve(String locale) {
    if (locale == 'ko') return ko.isNotEmpty ? ko : en;
    return en.isNotEmpty ? en : ko;
  }
}
