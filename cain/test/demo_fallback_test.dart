// [시연 고정] A단계 대체 경로 시험: AI 분석 실패 → 키워드 규칙(source 'rule'), 공지 읽기 실패 → 분석 계속,
// 'rule' 칸 덮어쓰기 규칙, Live 받아쓰기 실패 → 폰 음성 인식 자동 전환. 실제 API·Firestore·마이크는 쓰지 않는다.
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

void main() {
  group('A2 AI 분석 실패 → 키워드 규칙(source rule)', () {
    for (final entry in {
      'quota': const AiApiException(429, 'quota'),
      'invalidKey': const AiApiException(401, 'invalidKey'),
      'timeout': TimeoutException('slow'),
      'format': const FormatException('analysis is not JSON'),
    }.entries) {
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

  test('A1 공지 읽기가 실패해도(permission-denied) 빈 후보로 분석을 계속한다', () async {
    final cloud = MemCloud();
    final seen = <int>[];
    final repo = MemFormRepository(cloud,
        analysis: _CountingAnalysis(seen), notices: FailingNotices());
    await repo.analyzeConversation('call', messages: _talk, elapsed: 10);
    expect(seen, [0]); // 분석은 호출됐고 후보는 0개
    expect(cloud.currentForm!.fields['deadline']?.value, '12/11 17:00');
  });

  test('A1+A2 공지·AI 둘 다 실패해도 패널은 비지 않는다', () async {
    final cloud = MemCloud();
    final repo = MemFormRepository(cloud,
        analysis: FailingAnalysis(const AiApiException(429, 'quota')), notices: FailingNotices());
    await repo.analyzeConversation('call', messages: _talk, elapsed: 10);
    expect(cloud.currentForm!.fields.values.where((f) => f.value.isNotEmpty).length, 3); // 서류·마감·제출 방법 (학년은 프로필 칸)
    expect(AnalysisResult.fromJson(cloud.analysis!).notice, isNull); // 공지가 없으니 카드만 없다
  });

  group('A2 덮어쓰기 규칙: rule도 통화에서 채운 값', () {
    FormFieldValue rule(String v, double c) =>
        FormFieldValue(label: 'x', value: v, source: 'rule', confidence: c);
    AnalysisResult ai(Map<String, AnalyzedField> f) => AnalysisResult(
        intent: '', noticeId: 'n', confidence: 0.9, candidates: const [], fields: f, intentChanged: false);

    test('나중에 AI가 성공하면 확신도가 같거나 높은 AI 값이 rule 값을 바꾸고 source는 call', () {
      final form = ApplicationForm(status: 'filling', noticeId: 'n', fields: {'deadline': rule('12/11 17:00', 0.75)});
      final updates = ApiFormRepository.mergeAnalysis(
          form, ai({'deadline': const AnalyzedField(value: '12월 11일 17:00', confidence: 0.9, evidenceMessageId: 'm1')}), elapsed: 3);
      expect(updates['fields.deadline']['source'], 'call');
    });

    test('확신도가 낮은 AI 값은 rule 값을 바꾸지 않는다 (규칙 3)', () {
      final form = ApplicationForm(status: 'filling', noticeId: 'n', fields: {'deadline': rule('12/11 17:00', 0.75)});
      final updates = ApiFormRepository.mergeAnalysis(
          form, ai({'deadline': const AnalyzedField(value: '12월', confidence: 0.5, evidenceMessageId: 'm1')}), elapsed: 3);
      expect(updates.containsKey('fields.deadline'), isFalse);
    });

    test('키워드 규칙은 rule로 이미 채운 칸을 다시 채우지 않는다', () {
      final form = ApplicationForm(status: 'filling', fields: {'deadline': rule('12/11 17:00', 0.75)});
      final out = DemoAnalysisRepository.keywordFields('staff', '12월 11일까지', form);
      expect(out.containsKey('deadline'), isFalse);
    });
  });

  group('A4 Live 실패 → 폰 음성 인식 자동 전환', () {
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
