import 'translation_repository.dart';

/// 키 없이 시험하는 Demo 구현: 시나리오 대사의 번역을 키워드로 돌려준다.
class DemoTranslationRepository implements TranslationRepository {
  const DemoTranslationRepository();

  // 키워드는 위에서 아래 순서로 확인한다. 겹치는 경우 더 구체적인 키워드를 먼저 둔다.
  // - en→ko: 영문 질문에 "submit", 제출 질문에 "documents", 서류 질문에 "apply"가
  //   들어갈 수 있어 english → deadline/submit → document/form → apply 순서.
  // - ko→en: 자격 답변에 "서류 심사", 마감 답변에 "서류 제출"이 들어갈 수 있어
  //   영문 → 마감/12월/이메일 → 재학 구분/신청 대상 → 서류/신청서 순서.
  // - 인사(thank / 감사)는 맨 끝.
  static const _studentEnToKo = <_DemoLine>[
    _DemoLine(['english'], '재학증명서는 영문으로 제출해도 되나요?'),
    _DemoLine(['deadline', 'submit'], '마감은 언제이고, 어디로 제출하나요?'),
    // 단어 단위 비교라 복수형도 키워드로 둔다 ("What documents …")
    _DemoLine(['document', 'documents', 'form', 'forms'], '어떤 서류가 필요하고, 신청서는 어디에서 받을 수 있나요?'),
    _DemoLine(['apply'], '저는 학부 2학년 외국인 유학생입니다. 이 장학금에 신청할 수 있나요?'),
    _DemoLine(['thank', 'thanks'], '감사합니다.'),
  ];

  static const _staffKoToEn = <_DemoLine>[
    _DemoLine(['영문'], 'An English certificate of enrollment is also accepted.'),
    _DemoLine(['마감', '12월', '이메일'], 'Please submit by 5 p.m. on December 11 to the email address in the notice.'),
    _DemoLine(['재학 구분', '신청 대상'], 'Your enrollment status is eligible, but final selection is decided after document review.'),
    _DemoLine(['서류', '신청서'], 'You need the application form, a certificate of enrollment, and a transcript. The form is attached to the notice.'),
    _DemoLine(['감사'], 'Thank you.'),
  ];

  @override
  Future<String> translate(String text, {required String from, required String to}) async {
    await Future.delayed(const Duration(seconds: 1));
    final table = from == 'en' ? _studentEnToKo : _staffKoToEn;
    for (final line in table) {
      if (line.keywords.any((k) => _matches(text, k, from))) return line.translated;
    }
    return '[DEMO] $text';
  }

  // [강의 밖] 영어는 RegExp 단어 경계(\b)로 비교, 대소문자 무시.
  // 이유: 포함 여부로 비교하면 "information"이 "form"에 걸려 감사 인사가 서류 질문으로 번역됨.
  // 한국어는 조사가 붙으므로("서류를", "마감은") 지금처럼 포함 여부로 비교.
  bool _matches(String text, String keyword, String from) {
    if (from == 'en') {
      return RegExp('\\b${RegExp.escape(keyword)}\\b', caseSensitive: false).hasMatch(text);
    }
    return text.contains(keyword);
  }
}

/// 키워드 묶음 1개와 돌려줄 번역
class _DemoLine {
  final List<String> keywords;
  final String translated;

  const _DemoLine(this.keywords, this.translated);
}
