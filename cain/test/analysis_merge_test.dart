// ===== [구조] analysis_merge_test.dart =====
// 역할: 통화 대화 분석 결과를 신청서에 합치는 규칙(ApiFormRepository.mergeAnalysis), Gemini 응답 JSON 정리(ApiAnalysisRepository.parse),
//       공지 후보 고르기(rankNotices), 키워드 규칙(DemoAnalysisRepository), 장학금 이름으로 공지 고르기(noticeNamedIn·preferNamedNotice)를 확인한다.
// [흐름:요구사항분석] AI 분석 결과 병합 규칙·JSON 파싱·공지 후보 고르기·키워드 규칙 시험. 실제 API·Firestore는 부르지 않는다.
// 계층: 테스트 (단위 테스트. 순수 함수·static 함수만 부른다)
// 누가 나를 쓰나: flutter test test/analysis_merge_test.dart
// 내가 쓰는 것: ApiFormRepository.mergeAnalysis·preferNamedNotice, ApiAnalysisRepository.parse, rankNotices·noticeNamedIn(repositories/notice_repository.dart),
//               DemoAnalysisRepository.keywordFields·analyze, AnalysisResult·AnalyzedField, ApplicationForm·FormFieldValue, Notice
// 관련 흐름: [흐름:요구사항분석 2] [흐름:요구사항분석 3] [흐름:요구사항분석 4]
// 관련 시험 문제: [시험:Q27] (revealsForm: 확신도가 높으면 서류 공개) [시험:Q28] (대화로 칸이 채워지는 과정) [시험:Q29] (키워드 규칙)
// 수업 개념: [수업:11장 구조화된 출력] (parse) [수업:2장 Dart] (Map·컬렉션 for) [강의 밖] (flutter_test)
import 'package:cain/models/analysis_result.dart';
import 'package:cain/models/application_form.dart';
import 'package:cain/models/call_message.dart';
import 'package:cain/models/notice.dart';
import 'package:cain/repositories/api_analysis_repository.dart';
import 'package:cain/repositories/api_form_repository.dart';
import 'package:cain/repositories/demo_analysis_repository.dart';
import 'package:cain/repositories/notice_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// 시험용 신청서 칸 하나를 만드는 도우미 (label은 'x'로 고정)
FormFieldValue field(String value, String source, {double? confidence, bool stale = false}) =>
    FormFieldValue(label: 'x', value: value, source: source, confidence: confidence, stale: stale);

/// 시험용 분석 결과를 만드는 도우미 (기본 공지 'campus', 전체 확신도 0.9)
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

/// 시험용 공지를 만드는 도우미 (id·제목·마감·서류만 바꾼다)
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

// 시험 목록: mergeAnalysis·parse·rankNotices·DemoAnalysisRepository·공지 이름 우선 group 5개
void main() {
  // mergeAnalysis가 바꿀 칸만 updates Map('fields.키')으로 돌려주는지 (병합 규칙 ①~③과 확신도 0.7 기준)
  group('mergeAnalysis 병합 규칙', () {
    // 학생이 고친 칸(source 'student')은 AI 값이 와도 updates에 넣지 않는다
    test('규칙 1: 학생이 직접 고친 칸은 덮어쓰지 않는다', () {
      final form = ApplicationForm(status: 'filling', noticeId: 'campus', fields: {
        'deadline': field('12/20', 'student'),
      });
      final updates = ApiFormRepository.mergeAnalysis(
          form, result({'deadline': const AnalyzedField(value: '12/11 17:00', confidence: 0.95, evidenceMessageId: 'm1')}),
          elapsed: 30);
      expect(updates.containsKey('fields.deadline'), isFalse);
    });

    // 프로필 칸(source 'profile')은 AI 값으로 바뀌지 않는다
    test('규칙 1: 프로필 칸은 AI가 채우지 않는다', () {
      final form = ApplicationForm(status: 'filling', fields: {'grade': field('3학년', 'profile')});
      final updates = ApiFormRepository.mergeAnalysis(
          form, result({'grade': const AnalyzedField(value: '2학년', confidence: 0.9, evidenceMessageId: 'm1')}), elapsed: 5);
      expect(updates.containsKey('fields.grade'), isFalse);
    });

    // 같은 공지에서 확신도 0.4 새 값은 확신도 0.9 기존 값을 못 바꾼다
    test('규칙 3: 같은 서류에서 확신도가 낮은 새 값은 무시한다', () {
      final form = ApplicationForm(status: 'filling', noticeId: 'campus', fields: {
        'deadline': field('12/11 17:00', 'call', confidence: 0.9),
      });
      final updates = ApiFormRepository.mergeAnalysis(
          form, result({'deadline': const AnalyzedField(value: '12/12', confidence: 0.4, evidenceMessageId: 'm1')}), elapsed: 10);
      expect(updates.containsKey('fields.deadline'), isFalse);
    });

    // 확신도 0.8 값은 교체(근거 발화 id·경과 초 기록), 0.6 값은 checking(확인 중)으로 저장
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

    // intentChanged면 noticeId 교체, 프로필 칸 유지, 다시 안 나온 통화 칸은 stale로 보관, 새 값은 확신도가 낮아도 넣는다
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

    // 값이 같으면 updates가 비어 Firestore에 쓰지 않는다
    test('바뀐 것이 없으면 아무것도 쓰지 않는다', () {
      final form = ApplicationForm(status: 'filling', noticeId: 'campus', fields: {
        'deadline': field('12/11 17:00', 'call', confidence: 0.9),
      });
      final updates = ApiFormRepository.mergeAnalysis(
          form, result({'deadline': const AnalyzedField(value: '12/11 17:00', confidence: 0.9, evidenceMessageId: 'm1')}), elapsed: 10);
      expect(updates, isEmpty);
    });
  });

  // Gemini 응답 문자열을 AnalysisResult로 바꾸는 parse의 방어 규칙
  group('ApiAnalysisRepository.parse', () {
    // JSON 객체가 아니면(글자·배열) FormatException을 던진다
    test('JSON이 아니면 FormatException', () {
      expect(() => ApiAnalysisRepository.parse('not json', noticeIds: {'a'}, messageIds: {'m'}),
          throwsFormatException);
      expect(() => ApiAnalysisRepository.parse('[1,2]', noticeIds: {'a'}, messageIds: {'m'}),
          throwsFormatException);
    });

    // ```json 감싸기를 벗기고, 모르는 공지·발화 id와 프로필 칸(name)은 버리고, 확신도는 0~1로 자르고, 빈 followUpQuestion은 null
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

  // 공지 후보 고르기: 마감 지난 공지 제외 → 대화와 겹치는 낱말 많은 순 → 마감 순 → limit개
  group('rankNotices', () {
    // 시험 기준 날짜 (이날보다 마감이 앞이면 빠진다)
    final now = DateTime(2026, 12, 7);
    // '국가근로장학금'이 나오면 work가 먼저, 11월 마감인 old는 빠진다
    test('마감 지난 공지는 빼고, 대화와 겹치는 공지를 위로', () {
      final list = [
        notice('campus', '외국인 유학생 학업장려장학금', deadline: DateTime(2026, 12, 11)),
        notice('work', '동계방학 국가근로장학금', deadline: DateTime(2026, 12, 18)),
        notice('old', '지난 장학금', deadline: DateTime(2026, 11, 1)),
      ];
      final ranked = rankNotices(list, '아니 그게 아니라 국가근로장학금이요', now: now);
      expect(ranked.map((n) => n.id), ['work', 'campus']);
    });

    // 겹치는 낱말이 없으면 마감이 이른 순서(n11부터)로 10개만
    test('겹치는 낱말이 없으면 마감 순, limit 만큼만', () {
      final list = [
        for (var i = 0; i < 12; i++) notice('n$i', '공지 $i', deadline: DateTime(2026, 12, 30 - i)),
      ];
      final ranked = rankNotices(list, 'hello', now: now, limit: 10);
      expect(ranked.length, 10);
      expect(ranked.first.id, 'n11');
    });
  });

  // CAIN_FORM=demo·AI 실패 때 쓰는 키워드 규칙과 데모 분석
  group('DemoAnalysisRepository', () {
    // 담당자 대사에서만 칸을 채우고, 학생 발화와 이미 채운 칸은 건너뛴다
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

    // 대화에 '근로'가 나오면 공지를 work로 바꾸고 intentChanged=true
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
    // 시연 대본의 교내 장학금 공지 (영어·한국어 이름으로 찾힌다)
    const campus = Notice(
        id: 'campus',
        title: '2026 외국인 유학생 학업장려장학금',
        titleEn: 'International Student Academic Encouragement Scholarship',
        summary: '',
        documents: [],
        url: '',
        contactId: '');
    // 이름이 비슷한 다른 공지 (잘못 고르면 안 되는 쪽)
    const excellence = Notice(
        id: 'excellence',
        title: '2027-1학기 성적우수장학금 (시연용)',
        titleEn: '2027 Spring Academic Excellence Scholarship (Demo)',
        summary: '',
        documents: [],
        url: '',
        contactId: '');

    // noticeNamedIn: 공지 이름이 대화에 나올 때만 그 공지, 'academic scholarship'처럼 일부만 겹치면 null
    test('영어·한국어 이름(연도·괄호·띄어쓰기 무시)이 나오면 그 공지, 비슷한 이름은 고르지 않는다', () {
      expect(noticeNamedIn("Hi, I'd like to apply for the International Student Academic Encouragement Scholarship.",
              [excellence, campus])?.id,
          'campus');
      expect(noticeNamedIn('외국인 유학생 학업 장려 장학금을 신청하고 싶어요', [excellence, campus])?.id, 'campus');
      expect(noticeNamedIn('I want an academic scholarship', [excellence, campus]), isNull);
    });

    // preferNamedNotice: 이름이 나온 공지로 바꾸고 확신도 0.9 → revealsForm true, 이름이 안 나왔으면(null) 결과 그대로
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
