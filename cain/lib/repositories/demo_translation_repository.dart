// ===== [구조] demo_translation_repository.dart =====
// 역할: 키 없이 시연용으로 정해진 답(시나리오 대사 번역·고정 요약·고정 신청 사유)을 돌려주는 Demo 구현. AI를 부르지 않는다. 선택 조건: main.dart에서 GEMINI_API_KEY가 비어 있을 때 const DemoTranslationRepository()로 만든다.
// 계층: Repository
// 누가 나를 쓰나: main.dart(Provider<TranslationRepository>.value 등록) → CallViewModel, CallSummaryScreen, ApplicationViewModel
// 내가 쓰는 것: CallMessage, CallSummary, ReasonDraft, TranslationRepository
// 관련 흐름: [흐름:앱시작 1] [흐름:통역통화 6] [흐름:통화요약 3] [흐름:신청서작성 4]
// 수업 개념: [수업:7장 Provider MVVM] [수업:5장 생성형AI] [수업:2장 Dart]

import '../models/application_form.dart';
import '../models/call_message.dart';
import '../models/call_summary.dart';
import 'translation_repository.dart';

/// 키 없이 시험하는 Demo 구현: 시나리오 대사의 번역을 키워드로 돌려준다.
/// [구조] [AI] [수업:7장 Provider MVVM] TranslationRepository의 Demo 구현.
/// Api 구현과 같은 계약이라 ViewModel·화면 코드를 바꾸지 않고 키 없이 시연된다.
class DemoTranslationRepository implements TranslationRepository {
  // const 생성자: 상태가 없어 main.dart에서 const로 만든다 [수업:2장 Dart]
  const DemoTranslationRepository();

  // 키워드는 위에서 아래 순서로 확인한다. 겹치는 경우 더 구체적인 키워드를 먼저 둔다.
  // - en→ko: 영문 질문에 "submit", 제출 질문에 "documents", 서류 질문에 "apply"가
  //   들어갈 수 있어 english → deadline/submit → document/form → apply 순서.
  // - ko→en: 자격 답변에 "서류 심사", 마감 답변에 "서류 제출"이 들어갈 수 있어
  //   영문 → 마감/12월/이메일 → 재학 구분/신청 대상 → 서류/신청서 순서.
  // - 인사(thank / 감사)는 맨 끝.
  // 학생(영어) 발화 → 한국어 번역 표 (키워드 묶음 → 정해진 번역)
  static const _studentEnToKo = <_DemoLine>[
    _DemoLine(['english'], '재학증명서는 영문으로 제출해도 되나요?'),
    _DemoLine(['deadline', 'submit'], '마감은 언제이고, 어디로 제출하나요?'),
    // 단어 단위 비교라 복수형도 키워드로 둔다 ("What documents …")
    _DemoLine(['document', 'documents', 'form', 'forms'], '어떤 서류가 필요하고, 신청서는 어디에서 받을 수 있나요?'),
    _DemoLine(['apply'], '저는 학부 2학년 외국인 유학생입니다. 이 장학금에 신청할 수 있나요?'),
    _DemoLine(['thank', 'thanks'], '감사합니다.'),
  ];

  // 담당자(한국어) 발화 → 영어 번역 표
  static const _staffKoToEn = <_DemoLine>[
    _DemoLine(['영문'], 'An English certificate of enrollment is also accepted.'),
    _DemoLine(['마감', '12월', '이메일'], 'Please submit by 5 p.m. on December 11 to the email address in the notice.'),
    _DemoLine(['재학 구분', '신청 대상'], 'Your enrollment status is eligible, but final selection is decided after document review.'),
    _DemoLine(['서류', '신청서'], 'You need the application form, a certificate of enrollment, and a transcript. The form is attached to the notice.'),
    _DemoLine(['감사'], 'Thank you.'),
  ];

  /// [흐름:통역통화 6] [AI] [비동기] 1초 지연 후, 표에서 키워드가 맞는 첫 줄의 번역을 돌려준다. 없으면 '[DEMO] 원문'.
  /// 이전 단계: CallViewModel._finishTurn() → 다음 단계: CallRepository.sendMessage()
  @override
  Future<String> translate(String text, {required String from, required String to}) async {
    // [비동기] AI 응답을 기다리는 것처럼 1초 지연 → '번역 중' 상태 확인용
    await Future.delayed(const Duration(seconds: 1));
    final table = from == 'en' ? _studentEnToKo : _staffKoToEn;
    for (final line in table) {
      if (line.keywords.any((k) => _matches(text, k, from))) return line.translated;
    }
    return '[DEMO] $text';
  }

  /// Demo 요약: 시나리오 담당자 답변 그대로 (ko는 지시서 문장, en·zh·bn은 같은 뜻)
  /// [흐름:통화요약 3] [AI] messages는 쓰지 않고 lang에 맞는 _demoSummaries를 돌려준다 (없으면 en).
  @override
  Future<CallSummary> summarize(List<CallMessage> messages, {required String lang}) async {
    await Future.delayed(const Duration(seconds: 1));
    return _demoSummaries[lang] ?? _demoSummaries['en']!;
  }

  /// Demo 신청 사유: 지시서의 정해진 정리본·역번역
  /// [흐름:신청서작성 4] [AI] text와 상관없이 정해진 ReasonDraft(const)를 돌려준다.
  @override
  Future<ReasonDraft> polishReason(String text, {required String from}) async {
    await Future.delayed(const Duration(seconds: 1));
    return const ReasonDraft(
      korean: '생활비 부담을 줄이고 학업에 집중할 수 있도록 장학금 지원을 받고 싶습니다.',
      backTranslation: 'I would like to receive the scholarship to reduce my living expenses and focus on my studies.',
    );
  }

  // 언어별 고정 요약 (Map<String, CallSummary>, const) [수업:2장 Dart]
  static const _demoSummaries = <String, CallSummary>{
    'ko': CallSummary(
      eligibility: '해당 재학 구분은 신청 대상이며, 최종 선발은 서류 심사 후 결정됩니다.',
      documents: '신청서, 재학증명서(영문 가능), 성적증명서',
      formLocation: '공지 첨부파일',
      submitMethod: '공지에 적힌 이메일',
      deadline: '12월 11일 오후 5시',
    ),
    'en': CallSummary(
      eligibility: 'Your enrollment status is eligible; final selection is decided after document review.',
      documents: 'Application form, certificate of enrollment (English accepted), transcript',
      formLocation: 'Attachment in the notice',
      submitMethod: 'The email address in the notice',
      deadline: 'December 11, 5 p.m.',
    ),
    'zh': CallSummary(
      eligibility: '您的在读类别符合申请条件，最终录取将在材料审核后决定。',
      documents: '申请表、在读证明（可提交英文版）、成绩证明',
      formLocation: '公告附件',
      submitMethod: '公告中写明的电子邮箱',
      deadline: '12月11日下午5点',
    ),
    'bn': CallSummary(
      eligibility: 'আপনার ভর্তির ধরন আবেদনের যোগ্য; চূড়ান্ত নির্বাচন কাগজপত্র যাচাইয়ের পর হবে।',
      documents: 'আবেদনপত্র, ভর্তির সনদ (ইংরেজি গ্রহণযোগ্য), ট্রান্সক্রিপ্ট',
      formLocation: 'নোটিশের সংযুক্ত ফাইল',
      submitMethod: 'নোটিশে দেওয়া ইমেইল ঠিকানা',
      deadline: '১১ ডিসেম্বর, বিকেল ৫টা',
    ),
  };

  // [강의 밖] 영어는 RegExp 단어 경계(\b)로 비교, 대소문자 무시.
  // 이유: 포함 여부로 비교하면 "information"이 "form"에 걸려 감사 인사가 서류 질문으로 번역됨.
  // 한국어는 조사가 붙으므로("서류를", "마감은") 포함 여부로 비교하고,
  // 음성 인식이 띄어쓰기를 다르게 적어도("신청대상") 걸리도록 양쪽 공백을 지우고 비교.
  bool _matches(String text, String keyword, String from) {
    if (from == 'en') {
      return RegExp('\\b${RegExp.escape(keyword)}\\b', caseSensitive: false).hasMatch(text);
    }
    return _noSpace(text).contains(_noSpace(keyword));
  }

  String _noSpace(String s) => s.replaceAll(RegExp(r'\s+'), '');
}

/// 키워드 묶음 1개와 돌려줄 번역
class _DemoLine {
  final List<String> keywords;
  final String translated;

  const _DemoLine(this.keywords, this.translated);
}
