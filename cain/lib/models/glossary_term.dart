// ===== [구조] glossary_term.dart =====
// 역할: 용어 사전 1항목(한국어·영어 쌍). 받아쓰기 customVocabulary와 AI 분석 입력에 쓴다
// 계층: Model
// 누가 나를 쓰나: GlossaryRepository(assets/data/glossary.json), ApiFormRepository(분석 입력), LiveSttRepository(customVocabulary)
// 관련 흐름: [흐름:요구사항분석 2] [흐름:통역통화 5]
// 수업 개념: [수업:2장 Dart]

/// 용어 사전 1항목: 장학금명·서류명·부서명·학교 고유명사
class GlossaryTerm {
  final String ko;
  final String en;

  const GlossaryTerm({required this.ko, required this.en});

  // 2주차 factory fromJson
  factory GlossaryTerm.fromJson(Map<String, dynamic> json) {
    return GlossaryTerm(ko: json['ko'] as String? ?? '', en: json['en'] as String? ?? '');
  }
}
