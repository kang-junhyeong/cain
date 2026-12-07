// [흐름:요구사항분석] AI 분석 결과 병합 규칙·JSON 파싱·공지 후보 고르기·키워드 규칙 시험. 실제 API·Firestore는 부르지 않는다.
import 'package:cain/models/analysis_result.dart';
import 'package:cain/models/application_form.dart';
import 'package:cain/models/call_message.dart';
import 'package:cain/models/notice.dart';
import 'package:cain/repositories/api_analysis_repository.dart';
import 'package:cain/repositories/api_form_repository.dart';
import 'package:cain/repositories/demo_analysis_repository.dart';
import 'package:cain/repositories/notice_repository.dart';
import 'package:flutter_test/flutter_test.dart';

FormFieldValue field(String value, String source, {double? confidence, bool stale = false}) =>
    FormFieldValue(label: 'x', value: value, source: source, confidence: confidence, stale: stale);

AnalysisResult result(Map<String, AnalyzedField> fields,
        {String? noticeId = 'campus', bool intentChanged = false}) =>
    AnalysisResult(
      intent: '',
      noticeId: noticeId,
      confidence: 0.9,
      candidates: const [],
      fields: fields,
      intentChanged: intentChanged,
    );

Notice notice(String id, String title, {DateTime? deadline, List<String> documents = const []}) => Notice(
      id: id,
      title: title,
      titleEn: '',
      summary: '',
      documents: documents,
      url: '',
      contactId: 'c',
      deadline: deadline,
    );

void main() {
  group('mergeAnalysis 병합 규칙', () {
    test('규칙 1: 학생이 직접 고친 칸은 덮어쓰지 않는다', () {
      final form = ApplicationForm(status: 'filling', noticeId: 'campus', fields: {
        'deadline': field('12/20', 'student'),
      });
      final updates = ApiFormRepository.mergeAnalysis(
          form, result({'deadline': const AnalyzedField(value: '12/11 17:00', confidence: 0.95, evidenceMessageId: 'm1')}),
          elapsed: 30);
      expect(updates.containsKey('fields.deadline'), isFalse);
    });

    test('규칙 1: 프로필 칸은 AI가 채우지 않는다', () {
      final form = ApplicationForm(status: 'filling', fields: {'grade': field('3학년', 'profile')});
      final updates = ApiFormRepository.mergeAnalysis(
          form, result({'grade': const AnalyzedField(value: '2학년', confidence: 0.9, evidenceMessageId: 'm1')}), elapsed: 5);
      expect(updates.containsKey('fields.grade'), isFalse);
    });

    test('규칙 3: 같은 서류에서 확신도가 낮은 새 값은 무시한다', () {
      final form = ApplicationForm(status: 'filling', noticeId: 'campus', fields: {
        'deadline': field('12/11 17:00', 'call', confidence: 0.9),
      });
      final updates = ApiFormRepository.mergeAnalysis(
          form, result({'deadline': const AnalyzedField(value: '12/12', confidence: 0.4, evidenceMessageId: 'm1')}), elapsed: 10);
      expect(updates.containsKey('fields.deadline'), isFalse);
    });

    test('확신도가 높으면 교체하고, 0.7 미만이면 확인 중으로 저장된다', () {
      final form = ApplicationForm(status: 'filling', noticeId: 'campus', fields: {
        'documents': field('재학증명서', 'call', confidence: 0.5),
      });
      final updates = ApiFormRepository.mergeAnalysis(
          form,
          result({
            'documents': const AnalyzedField(value: '재학증명서, 성적증명서', confidence: 0.8, evidenceMessageId: 'm2'),
            'submitMethod': const AnalyzedField(value: '이메일', confidence: 0.6, evidenceMessageId: 'm1'),
          }),
          elapsed: 42);
      final docs = FormFieldValue.fromJson(updates['fields.documents'] as Map<String, dynamic>);
      expect(docs.value, '재학증명서, 성적증명서');
      expect(docs.messageId, 'm2');
      expect(docs.filledAt, 42);
      expect(docs.checking, isFalse);
      final submit = FormFieldValue.fromJson(updates['fields.submitMethod'] as Map<String, dynamic>);
      expect(submit.checking, isTrue);
    });

    test('규칙 2: 의도가 바뀌면 noticeId를 바꾸고, 공통 칸은 유지, 이전 통화 칸은 stale로 보관', () {
      final form = ApplicationForm(status: 'filling', noticeId: 'campus', fields: {
        'name': field('Minh Tran', 'profile'),
        'deadline': field('12/11 17:00', 'call', confidence: 0.9),
        'documents': field('재학증명서', 'call', confidence: 0.9),
      });
      final updates = ApiFormRepository.mergeAnalysis(
          form,
          result({'documents': const AnalyzedField(value: '한국장학재단 온라인 신청', confidence: 0.6, evidenceMessageId: 'm1')},
              noticeId: 'work', intentChanged: true),
          elapsed: 60);
      expect(updates['noticeId'], 'work');
      expect(updates.containsKey('fields.name'), isFalse); // 공통 칸 그대로
      final deadline = FormFieldValue.fromJson(updates['fields.deadline'] as Map<String, dynamic>);
      expect(deadline.stale, isTrue);
      expect(deadline.value, '12/11 17:00'); // 버리지 않음
      // 의도가 바뀌면 확신도가 더 낮아도 새 서류 값으로 교체
      final docs = FormFieldValue.fromJson(updates['fields.documents'] as Map<String, dynamic>);
      expect(docs.value, '한국장학재단 온라인 신청');
      expect(docs.stale, isFalse);
    });

    test('바뀐 것이 없으면 아무것도 쓰지 않는다', () {
      final form = ApplicationForm(status: 'filling', noticeId: 'campus', fields: {
        'deadline': field('12/11 17:00', 'call', confidence: 0.9),
      });
      final updates = ApiFormRepository.mergeAnalysis(
          form, result({'deadline': const AnalyzedField(value: '12/11 17:00', confidence: 0.9, evidenceMessageId: 'm1')}), elapsed: 10);
      expect(updates, isEmpty);
    });
  });

  group('ApiAnalysisRepository.parse', () {
    test('JSON이 아니면 FormatException', () {
      expect(() => ApiAnalysisRepository.parse('not json', noticeIds: {'a'}, messageIds: {'m'}),
          throwsFormatException);
      expect(() => ApiAnalysisRepository.parse('[1,2]', noticeIds: {'a'}, messageIds: {'m'}),
          throwsFormatException);
    });

    test('모르는 공지 id·칸 키·발화 id는 버리고 확신도는 0~1로 자른다', () {
      final r = ApiAnalysisRepository.parse(
        '```json\n{"intent":"장학금 신청","noticeId":"ghost","confidence":3,'
        '"candidates":[{"noticeId":"a","confidence":0.9},{"noticeId":"ghost","confidence":1}],'
        '"fields":[{"key":"deadline","value":"12/11","confidence":1.4,"evidenceMessageId":"m1"},'
        '{"key":"name","value":"해킹","confidence":1},'
        '{"key":"documents","value":"재학증명서","confidence":0.5,"evidenceMessageId":"zzz"}],'
        '"intentChanged":true,"followUpQuestion":""}\n```',
        noticeIds: {'a'},
        messageIds: {'m1'},
      );
      expect(r.noticeId, isNull);
      expect(r.confidence, 0);
      expect(r.candidates.map((c) => c.noticeId), ['a']);
      expect(r.fields.keys, containsAll(['deadline', 'documents']));
      expect(r.fields.containsKey('name'), isFalse);
      expect(r.fields['deadline']!.confidence, 1.0);
      expect(r.fields['deadline']!.evidenceMessageId, 'm1');
      expect(r.fields['documents']!.evidenceMessageId, isNull);
      expect(r.intentChanged, isTrue);
      expect(r.followUpQuestion, isNull);
    });
  });

  group('rankNotices', () {
    final now = DateTime(2026, 12, 7);
    test('마감 지난 공지는 빼고, 대화와 겹치는 공지를 위로', () {
      final list = [
        notice('campus', '외국인 유학생 학업장려장학금', deadline: DateTime(2026, 12, 11)),
        notice('work', '동계방학 국가근로장학금', deadline: DateTime(2026, 12, 18)),
        notice('old', '지난 장학금', deadline: DateTime(2026, 11, 1)),
      ];
      final ranked = rankNotices(list, '아니 그게 아니라 국가근로장학금이요', now: now);
      expect(ranked.map((n) => n.id), ['work', 'campus']);
    });

    test('겹치는 낱말이 없으면 마감 순, limit 만큼만', () {
      final list = [
        for (var i = 0; i < 12; i++) notice('n$i', '공지 $i', deadline: DateTime(2026, 12, 30 - i)),
      ];
      final ranked = rankNotices(list, 'hello', now: now, limit: 10);
      expect(ranked.length, 10);
      expect(ranked.first.id, 'n11');
    });
  });

  group('DemoAnalysisRepository', () {
    test('keywordFields: 기존 키워드 규칙과 같은 값', () {
      // 학생 발화로는 칸을 채우지 않는다 (학년 등 인적사항은 로그인 프로필 값)
      expect(DemoAnalysisRepository.keywordFields('student', "I'm a second-year student", null), isEmpty);
      expect(DemoAnalysisRepository.keywordFields('staff', '재학증명서와 성적증명서가 필요하고 영문도 됩니다. 마감은 12월 11일', null), {
        'documents': '신청서, 재학증명서(영문 가능), 성적증명서',
        'deadline': '12/11 17:00',
      });
      // 최종 대본 2·4·6번 담당자 대사 그대로
      expect(DemoAnalysisRepository.keywordFields('staff', '네, 외국인 학부생이면 신청할 수 있습니다. 최종 선발은 서류 심사로 결정됩니다.', null),
          {'eligibility': '외국인 학부생 신청 가능(서류 심사로 최종 선발)'});
      expect(DemoAnalysisRepository.keywordFields('staff', '12월 11일 오후 5시까지 이메일로 제출하시면 됩니다.', null),
          {'deadline': '12/11 17:00', 'submitMethod': '이메일'});
      // 학생 질문(번역문에 '신청할 수 있나요')으로는 채우지 않는다
      expect(DemoAnalysisRepository.keywordFields('student', '제가 신청할 수 있나요?', null), isEmpty);
      // 통화로 이미 채운 칸은 다시 채우지 않는다
      final form = ApplicationForm(status: 'filling', fields: {'deadline': field('12/11 17:00', 'call')});
      expect(DemoAnalysisRepository.keywordFields('staff', '마감', form), isEmpty);
    });

    test('analyze: "근로"가 나오면 근로장학금 공지로 바꾸고 intentChanged', () async {
      final r = await const DemoAnalysisRepository().analyze(
        messages: const [
          CallMessage(id: 'm1', speaker: 'student', original: 'No, the national work-study scholarship', translated: '아니요, 국가근로장학금이요'),
        ],
        candidates: [notice('campus', '교내 장학금'), notice('work', '국가근로장학금')],
        form: null,
        glossary: const [],
        currentNoticeId: 'campus',
      );
      expect(r.noticeId, 'work');
      expect(r.intentChanged, isTrue);
    });
  });

  // [흐름:요구사항분석 2] A모드: 대화에 장학금 이름이 나오면 이름이 맞는 공지를 우선 매칭해서 공개한다
  group('공지 이름 우선 (noticeNamedIn·preferNamedNotice)', () {
    const campus = Notice(
        id: 'campus',
        title: '2026 외국인 유학생 학업장려장학금',
        titleEn: 'International Student Academic Encouragement Scholarship',
        summary: '',
        documents: [],
        url: '',
        contactId: '');
    const excellence = Notice(
        id: 'excellence',
        title: '2027-1학기 성적우수장학금 (시연용)',
        titleEn: '2027 Spring Academic Excellence Scholarship (Demo)',
        summary: '',
        documents: [],
        url: '',
        contactId: '');

    test('영어·한국어 이름(연도·괄호·띄어쓰기 무시)이 나오면 그 공지, 비슷한 이름은 고르지 않는다', () {
      expect(noticeNamedIn("Hi, I'd like to apply for the International Student Academic Encouragement Scholarship.",
              [excellence, campus])?.id,
          'campus');
      expect(noticeNamedIn('외국인 유학생 학업 장려 장학금을 신청하고 싶어요', [excellence, campus])?.id, 'campus');
      expect(noticeNamedIn('I want an academic scholarship', [excellence, campus]), isNull);
    });

    test('분석이 다른 공지를 고르거나 확신도가 낮으면 이름이 맞는 공지로, 확신도 0.9 (바로 공개)', () {
      const weak = AnalysisResult(
          intent: '', noticeId: 'excellence', confidence: 0.5, candidates: [], fields: {}, intentChanged: false);
      final r = ApiFormRepository.preferNamedNotice(weak, campus);
      expect(r.noticeId, 'campus');
      expect(r.confidence, 0.9);
      expect(r.revealsForm, isTrue);
      expect(ApiFormRepository.preferNamedNotice(weak, null), same(weak)); // 이름이 안 나오면 그대로
    });
  });
}
