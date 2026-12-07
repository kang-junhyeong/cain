// [시연 고정] 대체 경로 시험: 공지 읽기 실패 → 앱 안 공지, AI 분석 실패 → 키워드 규칙(source 'rule'),
// Live 받아쓰기 실패 → 폰 음성 인식으로 전환. 실제 Firestore·Gemini·마이크는 쓰지 않는다.
import 'dart:async';
import 'package:cain/models/analysis_result.dart';
import 'package:cain/models/application_form.dart';
import 'package:cain/models/call_message.dart';
import 'package:cain/models/glossary_term.dart';
import 'package:cain/models/notice.dart';
import 'package:cain/models/stt_event.dart';
import 'package:cain/repositories/api_form_repository.dart';
import 'package:cain/repositories/conversation_analysis_repository.dart';
import 'package:cain/repositories/glossary_repository.dart';
import 'package:cain/repositories/notice_repository.dart';
import 'package:cain/services/ai_text_service.dart';
import 'package:cain/services/cloud_call_service.dart';
import 'package:cain/services/form_fill_service.dart';
import 'package:cain/services/speech_service.dart';
import 'package:cain/viewmodels/call_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import 'call_segment_test.dart'
    show SegmentCalls, FakeStt, EchoTranslation, RecordVoice, NoForms;

const _notice = Notice(
  id: 'scholarship_intl_academic_2026',
  title: '교내 학업장려 장학금',
  titleEn: 'Campus scholarship',
  summary: '',
  documents: ['신청서'],
  url: '',
  contactId: 'contact_student_support',
  templateId: 'koreatech_campus_scholarship',
);

class MemoryCloud extends Fake implements CloudCallService {
  Map<String, dynamic>? form = {'status': 'filling', 'fields': <String, dynamic>{}};
  Map<String, dynamic>? analysis;
  final updates = <String, dynamic>{};
  @override
  Future<Map<String, dynamic>?> getForm(String callId) async => form;
  @override
  Future<Map<String, dynamic>?> getAnalysis(String callId) async => analysis;
  @override
  Future<void> setAnalysis(String callId, Map<String, dynamic> data) async => analysis = data;
  @override
  Future<void> updateForm(String callId, Map<String, dynamic> data) async => updates.addAll(data);
}

class FailingNotices implements NoticeRepository {
  @override
  Future<List<Notice>> latest() async => throw StateError('permission-denied');
  @override
  Future<List<Notice>> search(String query) async => latest();
  @override
  Future<Notice?> findById(String id) async => null;
}

class FixedNotices implements NoticeRepository {
  @override
  Future<List<Notice>> latest() async => [_notice];
  @override
  Future<List<Notice>> search(String query) async => [_notice];
  @override
  Future<Notice?> findById(String id) async => _notice;
}

class EmptyGlossary implements GlossaryRepository {
  @override
  Future<List<GlossaryTerm>> load() async => const [];
}

class FailingAi implements ConversationAnalysisRepository {
  final Object error;
  FailingAi(this.error);
  @override
  Future<AnalysisResult> analyze({
    required List<CallMessage> messages,
    required List<Notice> candidates,
    required ApplicationForm? form,
    required List<GlossaryTerm> glossary,
    String? currentNoticeId,
  }) async =>
      throw error;
}

class SilentAi implements ConversationAnalysisRepository {
  @override
  Future<AnalysisResult> analyze({
    required List<CallMessage> messages,
    required List<Notice> candidates,
    required ApplicationForm? form,
    required List<GlossaryTerm> glossary,
    String? currentNoticeId,
  }) async =>
      AnalysisResult(
          intent: 'x',
          noticeId: candidates.first.id,
          confidence: 0.9,
          candidates: const [],
          fields: const {},
          intentChanged: false);
}

const _messages = [
  CallMessage(
      id: 'm1',
      speaker: 'student',
      original: "I'm a second-year international undergraduate student.",
      translated: '저는 2학년 유학생입니다.',
      sequence: 1),
  CallMessage(
      id: 'm2',
      speaker: 'staff',
      original: '신청서와 재학증명서, 성적증명서가 필요합니다.',
      translated: 'You need the form and certificates.',
      sequence: 2),
];

/// SpeechService fake: start가 불렸는지 기록
class RecordSpeech extends Fake implements SpeechService {
  int starts = 0;
  @override
  Future<bool> prepare() async => true;
  @override
  Future<void> start(
      {required void Function(String, bool) onText,
      required void Function(String) onStatus,
      required String localeId,
      void Function()? onError}) async {
    starts++;
  }

  @override
  Future<void> stop() async {}
}

void main() {
  ApiFormRepository repo(MemoryCloud cloud, NoticeRepository notices, ConversationAnalysisRepository ai) =>
      ApiFormRepository(
        service: cloud,
        fill: FormFillService(),
        analysis: ai,
        notices: notices,
        glossary: EmptyGlossary(),
        fallbackNotices: FixedNotices(),
      );

  test('공지 읽기가 실패해도 앱 안 공지로 분석을 계속하고 원인을 돌려준다', () async {
    final cloud = MemoryCloud();
    final issue = await repo(cloud, FailingNotices(), SilentAi())
        .analyzeConversation('call', messages: _messages, elapsed: 10);
    expect(issue?.stage, 'notice');
    expect(cloud.analysis?['noticeId'], _notice.id);
  });

  for (final error in [
    const AiApiException(429, 'quota'),
    const AiApiException(400, 'invalidKey'),
    TimeoutException('slow'),
    const FormatException('bad json'),
  ]) {
    test('AI 분석 실패(${error.runtimeType})면 키워드 규칙으로 칸을 채우고 source는 rule', () async {
      final cloud = MemoryCloud();
      final issue = await repo(cloud, FixedNotices(), FailingAi(error))
          .analyzeConversation('call', messages: _messages, elapsed: 12);
      expect(issue?.stage, 'ai');
      expect(cloud.updates['fields.grade']['value'], '2학년');
      expect(cloud.updates['fields.grade']['source'], 'rule');
      expect(cloud.updates['fields.documents']['source'], 'rule');
      expect(cloud.analysis?['noticeId'], _notice.id); // 카드도 뜬다
    });
  }

  testWidgets('Live 받아쓰기가 실패하면 같은 차례를 폰 음성 인식으로 다시 듣는다', (tester) async {
    final calls = SegmentCalls();
    final stt = FakeStt();
    final speech = RecordSpeech();
    final vm = CallViewModel(
      callRepo: calls,
      translation: EchoTranslation(),
      voice: RecordVoice(),
      formRepo: NoForms(),
      callId: 'call',
      role: 'student',
      locale: 'ko',
      speech: speech,
      stt: stt,
    )..start();
    calls.messages.add([]);
    calls.emitRoom();
    for (var i = 0; i < 10; i++) {
      await tester.pump();
    }
    expect(vm.state, CallState.ready);
    await vm.startSpeaking();
    await tester.pump();
    expect(stt.startCalls, 1);
    expect(vm.liveStt, isTrue);
    stt.controller!.add(const SttEvent.error('Live transcription connection failed'));
    for (var i = 0; i < 10; i++) {
      await tester.pump();
    }
    expect(vm.liveStt, isFalse);
    expect(vm.sttNotice, isNotNull);
    expect(speech.starts, 1); // 폰 음성 인식으로 다시 듣기 시작
    expect(vm.state, CallState.listening);
    vm.dispose();
    await calls.rooms.close();
    await calls.messages.close();
    await tester.pump();
  });
}
