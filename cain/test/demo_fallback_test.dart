// ===== [구조] demo_fallback_test.dart =====
// 역할: AI·네트워크가 실패해도 신청서 칸과 받아쓰기가 멈추지 않는지 확인한다 (group 이름의 A1·A2·A4는 대체 경로 번호).
// [시연 고정] A단계 대체 경로 시험: AI 분석 실패 → 키워드 규칙(source 'rule'), 공지 읽기 실패 → 분석 계속,
// 'rule' 칸 덮어쓰기 규칙, Live 받아쓰기 실패 → 폰 음성 인식 자동 전환. 실제 API·Firestore·마이크는 쓰지 않는다.
// 계층: 테스트 (Repository 테스트)
// 누가 나를 쓰나: flutter test test/demo_fallback_test.dart
// 내가 쓰는 것: ApiFormRepository(analyzeConversation·mergeAnalysis, 시험용 하위 클래스 MemFormRepository), DemoAnalysisRepository.keywordFields,
//               FallbackSttRepository(switched), AiApiException, AppStrings.analysisRuleFallback,
//               test/support/mem_cloud.dart(MemCloud·MemFormRepository·FailingAnalysis·ListNotices·FailingNotices·campusNotice)
// 관련 흐름: [흐름:요구사항분석 2] [흐름:요구사항분석 4] [흐름:통역통화 5] (Live 실패 → 폰 음성 인식)
// 관련 시험 문제: [시험:Q29] (AI 분석 실패 → 키워드 규칙, source 'rule') [시험:Q39] (첫 연결 실패만 폰 음성 인식으로 전환) [시험:Q44]
// 수업 개념: [수업:6장 비동기HTTP] (429·401·타임아웃 오류) [수업:8장 실시간통신] (Stream) [시연 고정] [강의 밖] (flutter_test)
import 'dart:async';
import 'package:cain/app_strings.dart';
import 'package:cain/models/analysis_result.dart';
import 'package:cain/models/application_form.dart';
import 'package:cain/models/call_message.dart';
import 'package:cain/models/stt_event.dart';
import 'package:cain/repositories/api_form_repository.dart';
import 'package:cain/repositories/demo_analysis_repository.dart';
import 'package:cain/repositories/fallback_stt_repository.dart';
import 'package:cain/repositories/stt_repository.dart';
import 'package:cain/services/ai_text_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/mem_cloud.dart';

// 시험용 대화 3줄: 학생 지원 문의, 담당자 서류 안내, 담당자 마감·제출 방법
const _talk = [
  CallMessage(
      id: 'm1',
      speaker: 'student',
      original: "Hi, I'd like to apply for the International Student Academic Encouragement Scholarship. Am I eligible?",
      translated: '안녕하세요, 외국인 유학생 학업장려장학금을 신청하고 싶어요. 제가 신청할 수 있나요?',
      sequence: 1),
  CallMessage(
      id: 'm2',
      speaker: 'staff',
      original: '신청서 외에 재학증명서와 성적증명서가 필요합니다. 재학증명서는 영문도 됩니다.',
      translated: 'You need the form, enrollment and transcript.',
      sequence: 2),
  CallMessage(
      id: 'm3',
      speaker: 'staff',
      original: '12월 11일 오후 5시까지 이메일로 제출하시면 됩니다.',
      translated: 'By email by Dec 11 5 p.m.',
      sequence: 3),
];

/// 스크립트로 이벤트를 흘려보내는 가짜 받아쓰기
class ScriptedStt implements SttRepository {
  final String name;
  final List<SttEvent> events;
  int starts = 0;
  int stops = 0;
  StreamController<SttEvent>? c;
  ScriptedStt(this.name, this.events);
  @override
  Future<bool> prepare() async => true;
  /// [흐름:신청서작성 3] 신청 사유 받아쓰기 = 통화 받아쓰기와 같다
  @override
  Stream<SttEvent> startReason({required String lang}) => start(lang: lang);

  @override
  Stream<SttEvent> start({required String lang}) {
    starts++;
    c = StreamController<SttEvent>();
    scheduleMicrotask(() {
      for (final e in events) {
        if (!c!.isClosed) c!.add(e);
      }
    });
    return c!.stream;
  }

  /// 멈추면 '이름 final' 확정 문장을 하나 더 내보내고 닫는다 (실제 받아쓰기의 마지막 확정 흉내)
  @override
  Future<void> stop() async {
    stops++;
    final out = c;
    if (out != null && !out.isClosed) {
      out.add(SttEvent.segment('$name final'));
      unawaited(out.close());
    }
  }
}

// 시험 목록: A2 실패 4종, A1 공지 실패, A1+A2, A2 덮어쓰기 규칙, A4 받아쓰기 전환
void main() {
  // AI 분석이 429·401·타임아웃·형식 오류로 실패하면 키워드 규칙으로 칸을 채우고 실패 이유를 analysis에 남긴다
  group('A2 AI 분석 실패 → 키워드 규칙(source rule)', () {
    for (final entry in {
      'quota': const AiApiException(429, 'quota'),
      'invalidKey': const AiApiException(401, 'invalidKey'),
      'timeout': TimeoutException('slow'),
      'format': const FormatException('analysis is not JSON'),
    }.entries) {
      // 오류 종류마다: 서류·마감·제출 방법 3칸이 source 'rule', 학년은 비움, 카드 공지와 한국어·영어 안내 문구
      test('${entry.key}: 칸이 rule로 채워지고 이유가 analysis에 저장된다', () async {
        final cloud = MemCloud();
        final repo = MemFormRepository(cloud,
            analysis: FailingAnalysis(entry.value), notices: ListNotices([campusNotice]));
        await repo.analyzeConversation('call', messages: _talk, elapsed: 42);

        final form = cloud.currentForm!;
        expect(form.fields['grade'], isNull); // 인적사항은 대화·규칙으로 채우지 않는다 (로그인 프로필)
        expect(form.fields['documents']?.value, '신청서, 재학증명서(영문 가능), 성적증명서');
        expect(form.fields['deadline']?.value, '12/11 17:00');
        expect(form.fields['submitMethod']?.value, '이메일');
        for (final key in ['documents', 'deadline', 'submitMethod']) {
          expect(form.fields[key]?.source, 'rule', reason: key);
          expect(form.fields[key]?.filledAt, 42);
        }
        final saved = AnalysisResult.fromJson(cloud.analysis!);
        expect(saved.source, 'rule');
        expect(saved.fallbackReason, entry.key);
        expect(saved.notice?.id, campusNotice.id); // 카드도 나온다
        // 양쪽 화면 한 줄 문구 (한국어·영어)
        expect(const AppStrings('ko').analysisRuleFallback(saved.fallbackReason), contains('키워드 규칙'));
        expect(const AppStrings('en').analysisRuleFallback(saved.fallbackReason), contains('keyword rules'));
      });
    }
  });

  // 공지 읽기가 실패해도 후보 0개로 분석은 호출되고 칸이 채워진다
  test('A1 공지 읽기가 실패해도(permission-denied) 빈 후보로 분석을 계속한다', () async {
    final cloud = MemCloud();
    final seen = <int>[];
    final repo = MemFormRepository(cloud,
        analysis: _CountingAnalysis(seen), notices: FailingNotices());
    await repo.analyzeConversation('call', messages: _talk, elapsed: 10);
    expect(seen, [0]); // 분석은 호출됐고 후보는 0개
    expect(cloud.currentForm!.fields['deadline']?.value, '12/11 17:00');
  });

  // 공지·AI 둘 다 실패해도 키워드 규칙으로 3칸이 채워지고 카드만 없다
  test('A1+A2 공지·AI 둘 다 실패해도 패널은 비지 않는다', () async {
    final cloud = MemCloud();
    final repo = MemFormRepository(cloud,
        analysis: FailingAnalysis(const AiApiException(429, 'quota')), notices: FailingNotices());
    await repo.analyzeConversation('call', messages: _talk, elapsed: 10);
    expect(cloud.currentForm!.fields.values.where((f) => f.value.isNotEmpty).length, 3); // 서류·마감·제출 방법 (학년은 프로필 칸)
    expect(AnalysisResult.fromJson(cloud.analysis!).notice, isNull); // 공지가 없으니 카드만 없다
  });

  // rule 값도 통화에서 채운 값이라 mergeAnalysis의 확신도 규칙(규칙 3)을 똑같이 받는다
  group('A2 덮어쓰기 규칙: rule도 통화에서 채운 값', () {
    // 시험용 rule 칸 / AI 분석 결과 도우미
    FormFieldValue rule(String v, double c) =>
        FormFieldValue(label: 'x', value: v, source: 'rule', confidence: c);
    AnalysisResult ai(Map<String, AnalyzedField> f) => AnalysisResult(
        intent: '', noticeId: 'n', confidence: 0.9, candidates: const [], fields: f, intentChanged: false);

    // 확신도 0.9 AI 값은 0.75 rule 값을 바꾸고 source는 call
    test('나중에 AI가 성공하면 확신도가 같거나 높은 AI 값이 rule 값을 바꾸고 source는 call', () {
      final form = ApplicationForm(status: 'filling', noticeId: 'n', fields: {'deadline': rule('12/11 17:00', 0.75)});
      final updates = ApiFormRepository.mergeAnalysis(
          form, ai({'deadline': const AnalyzedField(value: '12월 11일 17:00', confidence: 0.9, evidenceMessageId: 'm1')}), elapsed: 3);
      expect(updates['fields.deadline']['source'], 'call');
    });

    // 확신도 0.5 AI 값은 rule 값을 못 바꾼다
    test('확신도가 낮은 AI 값은 rule 값을 바꾸지 않는다 (규칙 3)', () {
      final form = ApplicationForm(status: 'filling', noticeId: 'n', fields: {'deadline': rule('12/11 17:00', 0.75)});
      final updates = ApiFormRepository.mergeAnalysis(
          form, ai({'deadline': const AnalyzedField(value: '12월', confidence: 0.5, evidenceMessageId: 'm1')}), elapsed: 3);
      expect(updates.containsKey('fields.deadline'), isFalse);
    });

    // keywordFields는 rule로 이미 채운 칸을 다시 채우지 않는다
    test('키워드 규칙은 rule로 이미 채운 칸을 다시 채우지 않는다', () {
      final form = ApplicationForm(status: 'filling', fields: {'deadline': rule('12/11 17:00', 0.75)});
      final out = DemoAnalysisRepository.keywordFields('staff', '12월 11일까지', form);
      expect(out.containsKey('deadline'), isFalse);
    });
  });

  // FallbackSttRepository: Live 첫 연결이 실패하면 폰 음성 인식(fallback)으로 바꾼다
  group('A4 Live 실패 → 폰 음성 인식 자동 전환', () {
    // 첫 error에 바로 전환: Live 정리, fallback 시작, 'switched' notice → fallback 문장이 한 Stream으로 이어진다
    test('첫 연결 오류가 오면 기다리지 않고 바꾸고, notice와 fallback 문장이 같은 Stream으로 온다', () async {
      final live = ScriptedStt('live', [const SttEvent.error('first connection failed')]);
      final device = ScriptedStt('device', [const SttEvent.interim('hello')]);
      final stt = FallbackSttRepository(primary: live, fallback: device);
      final got = <SttEvent>[];
      final done = Completer<void>();
      stt.start(lang: 'en').listen(got.add, onDone: done.complete);
      await pumpEventQueue();
      expect(stt.switched, isTrue);
      expect(live.stops, 1); // Live는 뒤에서 정리
      expect(device.starts, 1);
      await stt.stop();
      await done.future;
      expect(got.map((e) => '${e.type.name}:${e.text}'),
          ['notice:switched', 'interim:hello', 'segment:device final']);
    });

    // 한 번 전환되면 다음 차례에는 Live를 다시 시도하지 않고 처음부터 fallback (첫 이벤트는 notice)
    test('한 번 바뀐 뒤 다음 차례는 처음부터 폰 음성 인식', () async {
      final live = ScriptedStt('live', [const SttEvent.error('x')]);
      final device = ScriptedStt('device', const []);
      final stt = FallbackSttRepository(primary: live, fallback: device);
      stt.start(lang: 'en').listen((_) {});
      await pumpEventQueue();
      await stt.stop();
      final second = <SttEvent>[];
      stt.start(lang: 'ko').listen(second.add);
      await pumpEventQueue();
      expect(live.starts, 1); // Live는 다시 시도하지 않는다
      expect(device.starts, 2);
      expect(second.first.type, SttEventType.notice);
    });

    // Live가 정상이면 전환하지 않는다
    test('Live가 정상이면 그대로 쓴다 (전환 없음)', () async {
      final live = ScriptedStt('live', [const SttEvent.segment('Hi.')]);
      final device = ScriptedStt('device', const []);
      final stt = FallbackSttRepository(primary: live, fallback: device);
      final got = <String>[];
      stt.start(lang: 'en').listen((e) => got.add(e.text));
      await pumpEventQueue();
      await stt.stop();
      await pumpEventQueue();
      expect(stt.switched, isFalse);
      expect(device.starts, 0);
      expect(got, ['Hi.', 'live final']);
    });
  });
}

/// 분석에 넘어온 공지 후보 개수를 seen에 기록하고 마감 칸 하나를 돌려주는 가짜 분석
class _CountingAnalysis extends FailingAnalysis {
  final List<int> seen;
  _CountingAnalysis(this.seen) : super(StateError('unused'));
  @override
  Future<AnalysisResult> analyze({
    required messages,
    required candidates,
    required form,
    required glossary,
    String? currentNoticeId,
  }) async {
    seen.add((candidates as List).length);
    return const AnalysisResult(
      intent: 'x',
      noticeId: null,
      confidence: 0,
      candidates: [],
      fields: {'deadline': AnalyzedField(value: '12/11 17:00', confidence: 0.9, evidenceMessageId: 'm1')},
      intentChanged: false,
    );
  }
}
