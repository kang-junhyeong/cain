// [시연 고정] 장면 01~07 전체 흐름을 메모리에서 두 폰(학생·담당자 ViewModel 2개)으로 돌리는 시험.
//   A: 실제 기능 경로 + 실패 주입 (Live 첫 연결 실패, 공지 permission-denied, AI 분석 429)
//   B: CAIN_SCRIPT=true — 받아쓰기는 사람 말(받아쓰기 차이·문장 나눔 포함), 번역·음성·칸·카드는 대본. 두 번 돌려 결과 비교
//   C: CAIN_SCRIPT=auto — 마이크 없이 ScriptSttRepository + 자동 진행 간격
// 실제 Firebase·Gemini·마이크·스피커는 쓰지 않는다. Firestore 트랜잭션 규칙은 MemCalls가 cloud_call_service.dart와 같게 흉내 낸다.
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:cain/app_strings.dart';
import 'package:cain/models/application_form.dart';
import 'package:cain/models/call_message.dart';
import 'package:cain/models/call_room.dart';
import 'package:cain/models/call_summary.dart';
import 'package:cain/models/demo_script.dart';
import 'package:cain/models/stt_event.dart';
import 'package:cain/repositories/call_repository.dart';
import 'package:cain/repositories/contact_repository.dart';
import 'package:cain/repositories/conversation_analysis_repository.dart';
import 'package:cain/repositories/demo_scholarship_repository.dart';
import 'package:cain/repositories/fallback_stt_repository.dart';
import 'package:cain/repositories/notice_repository.dart';
import 'package:cain/repositories/profile_repository.dart';
import 'package:cain/repositories/script_analysis_repository.dart';
import 'package:cain/repositories/script_repository.dart';
import 'package:cain/repositories/script_stt_repository.dart';
import 'package:cain/repositories/script_translation_repository.dart';
import 'package:cain/repositories/script_voice_repository.dart';
import 'package:cain/repositories/stt_repository.dart';
import 'package:cain/repositories/translation_repository.dart';
import 'package:cain/repositories/voice_repository.dart';
import 'package:cain/services/ai_text_service.dart';
import 'package:cain/services/asset_audio_service.dart';
import 'package:cain/services/form_fill_service.dart';
import 'package:cain/services/speech_service.dart';
import 'package:cain/viewmodels/application_view_model.dart';
import 'package:cain/viewmodels/call_view_model.dart';
import 'package:cain/viewmodels/scholarship_inquiry_view_model.dart';
import 'package:cain/viewmodels/staff_waiting_view_model.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'support/mem_cloud.dart';

// ───────── 가짜 Firestore 통화방 (cloud_call_service.dart 트랜잭션 규칙과 같게) ─────────
class MemCalls implements CallRepository {
  final _rooms = StreamController<CallRoom>.broadcast();
  final _messages = StreamController<List<CallMessage>>.broadcast();
  final _incoming = StreamController<List<CallRoom>>.broadcast();
  final history = <CallMessage>[];
  final log = <String>[];
  String status = 'none';
  String scholarshipId = '';
  String turn = 'student';
  bool studentReady = false, staffReady = false, speakerDone = false;
  String? pendingMessageId, activeTurnId, turnLastMessageId;

  CallRoom get room => CallRoom(
        id: 'call1',
        studentUid: 'stu',
        staffUid: status == 'calling' ? null : 'staff',
        staffDepartmentId: 'contact_student_support',
        scholarshipId: scholarshipId,
        studentLang: 'en',
        staffLang: 'ko',
        status: status,
        turn: turn,
        studentReady: studentReady,
        staffReady: staffReady,
        pendingMessageId: pendingMessageId,
        activeTurnId: activeTurnId,
        speakerDone: speakerDone,
        turnLastMessageId: turnLastMessageId,
      );

  void _emit() {
    _rooms.add(room);
    _incoming.add(status == 'calling' ? [room] : []);
  }

  @override
  String? get currentUid => 'uid';

  @override
  Future<String> createCall(
      {required String staffDepartmentId, required String scholarshipId, required String studentLang}) async {
    status = 'calling';
    this.scholarshipId = scholarshipId;
    log.add('createCall');
    _emit();
    return 'call1';
  }

  @override
  Stream<List<CallRoom>> watchIncoming(String departmentId) async* {
    yield status == 'calling' ? [room] : [];
    yield* _incoming.stream;
  }

  @override
  Future<void> accept(String callId, String staffUid) async {
    status = 'talking';
    log.add('accept');
    _emit();
  }

  @override
  Stream<CallRoom> watchCall(String callId) async* {
    yield room;
    yield* _rooms.stream;
  }

  @override
  Stream<List<CallMessage>> watchMessages(String callId) async* {
    yield List.of(history);
    yield* _messages.stream;
  }

  @override
  Future<void> markReady(String callId, String role) async {
    if (role == 'student') studentReady = true;
    if (role == 'staff') staffReady = true;
    _emit();
  }

  @override
  Future<void> end(String callId) async {
    if (status == 'ended') return;
    status = 'ended';
    log.add('end');
    _emit();
  }

  @override
  Future<List<CallMessage>> getMessages(String callId) async => List.of(history);

  @override
  Future<void> sendSegment(String callId,
      {required String messageId,
      required String turnId,
      required int segmentIndex,
      required String speaker,
      required String original,
      required String translated,
      required String sourceLang,
      required String targetLang}) async {
    if (history.any((m) => m.id == messageId)) return;
    final sameTurn = activeTurnId == turnId && !speakerDone;
    final newTurn = activeTurnId == null && pendingMessageId == null;
    if (turn != speaker || !(sameTurn || newTurn)) throw StateError('Turn is not available');
    history.add(CallMessage(
        id: messageId,
        speaker: speaker,
        original: original,
        translated: translated,
        sequence: history.length + 1,
        turnId: turnId,
        segmentIndex: segmentIndex));
    activeTurnId = turnId;
    pendingMessageId = messageId;
    _messages.add(List.of(history));
    _emit();
  }

  @override
  Future<void> finishTurn(String callId,
      {required String turnId, required String lastMessageId, required String role}) async {
    if (activeTurnId != turnId) return;
    speakerDone = true;
    turnLastMessageId = lastMessageId;
    _emit();
  }

  @override
  Future<void> ackSegment(String callId, String messageId, String role) async {
    final i = history.indexWhere((m) => m.id == messageId);
    final m = history[i];
    history[i] = CallMessage(
        id: m.id,
        speaker: m.speaker,
        original: m.original,
        translated: m.translated,
        sequence: m.sequence,
        delivery: 'played',
        turnId: m.turnId,
        segmentIndex: m.segmentIndex);
    if (speakerDone && turnLastMessageId == messageId && turn != role) {
      turn = role;
      pendingMessageId = null;
      activeTurnId = null;
      speakerDone = false;
      turnLastMessageId = null;
      log.add('turn→$role');
    }
    _messages.add(List.of(history));
    _emit();
  }

  @override
  Future<void> acknowledge(String callId, String messageId, String role) => throw UnimplementedError('device 모드');
  @override
  Future<String> sendMessage(String callId,
          {required String speaker,
          required String original,
          required String translated,
          required String messageId,
          required String sourceLang,
          required String targetLang}) =>
      throw UnimplementedError('device 모드');
}

// ───────── 사람이 말하는 것을 흉내 내는 받아쓰기 ─────────
/// 차례마다 다음 문장을 내보낸다. splitSentences면 Live처럼 문장마다 확정, noisy면 받아쓰기 차이(소문자·문장부호 없음)
class HumanStt implements SttRepository {
  final List<String> say;
  final bool bySentence;
  final bool noisy;
  int _i = 0;
  StreamController<SttEvent>? _c;
  HumanStt(this.say, {this.bySentence = false, this.noisy = false});

  String _hear(String s) => noisy ? s.toLowerCase().replaceAll(RegExp(r'[.,?!]'), '') : s;

  @override
  Future<bool> prepare() async => true;

  /// [흐름:신청서작성 3] 신청 사유 받아쓰기 = 통화 받아쓰기와 같다
  @override
  Stream<SttEvent> startReason({required String lang}) => start(lang: lang);

  @override
  Stream<SttEvent> start({required String lang}) {
    final c = _c = StreamController<SttEvent>();
    final text = _i < say.length ? say[_i++] : '';
    final parts = bySentence ? splitSentences(text) : [text];
    Timer(const Duration(milliseconds: 300), () {
      for (final p in parts) {
        if (c.isClosed || p.isEmpty) continue;
        c.add(SttEvent.interim(_hear(p)));
        c.add(SttEvent.segment(_hear(p)));
      }
    });
    return c.stream;
  }

  @override
  Future<void> stop() async {
    final c = _c;
    if (c != null && !c.isClosed) unawaited(c.close());
  }
}

/// Live 첫 연결 실패 흉내: 시작하자마자 error
class DeadLive implements SttRepository {
  int stops = 0;
  @override
  Future<bool> prepare() async => true;
  /// [흐름:신청서작성 3] 신청 사유 받아쓰기 = 통화 받아쓰기와 같다
  @override
  Stream<SttEvent> startReason({required String lang}) => start(lang: lang);

  @override
  Stream<SttEvent> start({required String lang}) =>
      Stream.fromIterable([const SttEvent.error('Live transcription first connection failed')]);
  @override
  Future<void> stop() async => stops++;
}

/// Gemini 번역 흉내 (A단계: 실제 API 자리). 대본과 다른 문장을 돌려준다
class MockApiTranslation implements TranslationRepository {
  final calls = <String>[];
  @override
  Future<String> translate(String text, {required String from, required String to}) async {
    calls.add(text);
    return '[$to] $text';
  }

  @override
  Future<CallSummary> summarize(List<CallMessage> messages, {required String lang}) async =>
      const CallSummary(eligibility: 'api', documents: 'api', formLocation: 'api', submitMethod: 'api', deadline: 'api');

  @override
  Future<ReasonDraft> polishReason(String text, {required String from}) async =>
      ReasonDraft(korean: '[ko] $text', backTranslation: text);
}

class RecordVoice implements VoiceRepository {
  final spoken = <String>[];
  @override
  Future<void> speak(String text, {required String lang}) async => spoken.add(text);
  @override
  Future<void> stop() async {}
}

/// 실제 assets/demo/audio에 있는 파일만 "있음"으로 보고 재생 기록만 남긴다
class DiskFiles extends Fake implements AssetAudioService {
  final played = <String>[];
  @override
  Future<bool> exists(String path) async => File('assets/$path').existsSync();
  @override
  Future<void> play(String path) async => played.add(path);
  @override
  Future<void> stop() async {}
}

class IdleSpeech extends Fake implements SpeechService {
  @override
  Future<bool> prepare() async => true;
  @override
  Future<void> stop() async {}
}

class FileScriptRepository implements ScriptRepository {
  DemoScript? _cache;
  @override
  Future<DemoScript> load() async =>
      _cache ??= DemoScript.fromJson(jsonDecode(File('assets/demo/script.json').readAsStringSync()));
}

// ───────── 장면별 결과 기록 ─────────
class LineResult {
  final String id;
  final String heard; // 받은 폰 말풍선(번역문). 문장이 나뉘면 ' / '로 잇는다
  final Map<String, String> fields; // 이 대사 뒤 신청서 통화 칸
  final String? card; // 찾은 서류 카드 공지 id
  final double? cardConfidence;
  LineResult(this.id, this.heard, this.fields, this.card, this.cardConfidence);
  @override
  String toString() => '$id | $heard | $fields | $card ${cardConfidence ?? ''}';
}

class FlowResult {
  final scenes = <String, String>{}; // 장면 → 실제 결과 한 줄
  final lines = <LineResult>[];
  CallSummary? summary;
  ReasonDraft? reason;
  final notices = <String>{};
  final studentAudio = <String>[];
  final staffAudio = <String>[];
}

enum Mode { a, b, c }

void main() {
  final script = FileScriptRepository();
  late DemoScript s;
  setUpAll(() async => s = await script.load());
  // rootBundle 문자열 캐시는 앞 시험의 가짜 시간 영역에서 만든 Future를 들고 있어 다음 시험이 멈출 수 있다 → 시험마다 비운다
  tearDown(() => rootBundle.clear());

  Future<void> pumpUntil(WidgetTester tester, bool Function() done,
      {Duration step = const Duration(milliseconds: 250), int max = 400, String Function()? what}) async {
    for (var i = 0; i < max && !done(); i++) {
      await tester.pump(step);
    }
    expect(done(), isTrue, reason: '기다린 조건이 끝내 참이 되지 않음 ${what?.call() ?? ''}');
  }

  Future<FlowResult> runFlow(WidgetTester tester, Mode mode) async {
    final r = FlowResult();
    final cloud = MemCloud();
    final calls = MemCalls();
    final studentSays = [for (final l in s.lines) if (l.speaker == 'student') l.original];
    final staffSays = [for (final l in s.lines) if (l.speaker == 'staff') l.original];

    // main.dart와 같은 조합으로 Repository를 고른다
    final TranslationRepository api = MockApiTranslation();
    TranslationRepository translation;
    ConversationAnalysisRepository analysis;
    NoticeRepository notices;
    SttRepository studentStt, staffStt;
    VoiceRepository studentVoice, staffVoice;
    final studentFiles = DiskFiles(), staffFiles = DiskFiles();
    final studentRaw = RecordVoice(), staffRaw = RecordVoice();
    switch (mode) {
      case Mode.a:
        translation = api;
        analysis = FailingAnalysis(const AiApiException(429, 'quota'));
        notices = FailingNotices();
        studentStt = FallbackSttRepository(primary: DeadLive(), fallback: HumanStt(studentSays));
        staffStt = FallbackSttRepository(primary: DeadLive(), fallback: HumanStt(staffSays));
        studentVoice = studentRaw;
        staffVoice = staffRaw;
      case Mode.b:
        translation = ScriptTranslationRepository(script: script, fallback: api);
        analysis = ScriptAnalysisRepository(script: script);
        notices = ListNotices([campusNotice]);
        studentStt = HumanStt(studentSays, bySentence: true, noisy: true);
        staffStt = HumanStt(staffSays, bySentence: true);
        studentVoice = ScriptVoiceRepository(script: script, files: studentFiles, fallback: studentRaw);
        staffVoice = ScriptVoiceRepository(script: script, files: staffFiles, fallback: staffRaw);
      case Mode.c:
        translation = ScriptTranslationRepository(script: script, fallback: api);
        analysis = ScriptAnalysisRepository(script: script);
        notices = ListNotices([campusNotice]);
        studentStt = ScriptSttRepository(script: script, wordInterval: const Duration(milliseconds: 60));
        staffStt = ScriptSttRepository(script: script, wordInterval: const Duration(milliseconds: 60));
        studentVoice = ScriptVoiceRepository(script: script, files: studentFiles, fallback: studentRaw);
        staffVoice = ScriptVoiceRepository(script: script, files: staffFiles, fallback: staffRaw);
    }
    final forms = MemFormRepository(cloud, analysis: analysis, notices: notices);

    // ── 장면 01: 학생 장학금 문의 → 통화 요청 / 담당자 대기 → 받기
    final inquiry = ScholarshipInquiryViewModel(
        scholarships: DemoScholarshipRepository(), contacts: ContactRepository(), calls: calls, forms: forms);
    await inquiry.lookup('', 'en'); // 체크리스트 4: 공지 링크는 비워 두고 Find the office
    final callId = await inquiry.startCall('en', kDemoStudent);
    expect(callId, 'call1');
    final waiting = StaffWaitingViewModel(calls: calls, contacts: ContactRepository(), departmentId: 'contact_student_support');
    await waiting.start('ko');
    await tester.pump();
    r.scenes['01'] = '장학금=${inquiry.scholarship?.id}, 부서=${inquiry.contact?.id}, 대기 요청 ${waiting.requests.length}건, '
        '신청서 프로필 칸 ${cloud.currentForm?.fields.values.where((f) => f.source == 'profile').length}개';
    expect(await waiting.accept('call1', 'ko'), isTrue);

    // ── 장면 02~04: 통역 통화
    CallViewModel make(String role, SttRepository stt, VoiceRepository voice) => CallViewModel(
          callRepo: calls,
          translation: translation,
          voice: voice,
          formRepo: forms,
          callId: 'call1',
          role: role,
          locale: role == 'student' ? 'en' : 'ko',
          speech: IdleSpeech(),
          stt: stt,
          aiForm: true,
          scriptAuto: mode == Mode.c,
          autoAdvance: mode == Mode.c ? const Duration(seconds: kScriptInterval) : null, // 앱 기본값(3초)과 같게
        );
    final student = make('student', studentStt, studentVoice)..start();
    final staff = make('staff', staffStt, staffVoice)..start();
    await pumpUntil(tester, () => student.state == CallState.ready);
    r.scenes['02-connect'] = '양쪽 안내 음성 후 학생 ${student.state.name}, 담당자 ${staff.state.name}';

    for (final (i, line) in s.lines.indexed) {
      final speaker = line.speaker == 'student' ? student : staff;
      final listener = line.speaker == 'student' ? staff : student;
      final before = calls.history.length; // C는 자동 진행이라 기다리는 동안 이미 보낼 수 있어 먼저 센다
      await pumpUntil(tester, () => speaker.state == CallState.ready || speaker.state == CallState.listening);
      if (mode != Mode.c) await speaker.startSpeaking(); // C는 자동 진행 간격(3초)으로 저절로
      // 이 대사가 끝나 상대가 재생을 마치고 차례가 넘어올 때까지 (마지막 대사는 재생 확인까지)
      await pumpUntil(tester, () =>
          calls.history.length > before &&
          calls.history.skip(before).every((m) => m.delivery == 'played') &&
          (i == s.lines.length - 1 || calls.turn == listener.role),
          what: () => '${line.id}: 학생 ${student.state.name} 오류=${student.error} 알림=${student.notice} / '
              '담당자 ${staff.state.name} 오류=${staff.error} / 발화 ${calls.history.length}개 '
              '${calls.history.map((m) => '${m.speaker}:${m.delivery}')} turn=${calls.turn} done=${calls.speakerDone} log=${calls.log}');
      await tester.pump(const Duration(seconds: 2)); // 분석 디바운스(1.5초) + 저장
      final heard = calls.history.skip(before).map((m) => m.translated).join(' / ');
      final form = cloud.currentForm!;
      r.lines.add(LineResult(
        line.id,
        heard,
        {
          for (final k in kCallFieldKeys)
            if ((form.fields[k]?.value ?? '').isNotEmpty && form.fields[k]!.source != 'profile') k: form.fields[k]!.value
        },
        student.analysis?.notice?.id,
        student.analysis?.confidence,
      ));
      if (student.notice != null) r.notices.add(student.notice!);
      if (staff.notice != null) r.notices.add('staff:${staff.notice!}');
    }
    // 통화 종료: A·B는 학생 [종료], C는 담당자 대사가 다 떨어지면 scriptEnd로 저절로
    if (mode != Mode.c) await student.end();
    await pumpUntil(tester, () => student.state == CallState.ended && staff.state == CallState.ended);
    r.scenes['04-end'] = '통화 종료 (${calls.log.where((e) => e == 'end').length}회 저장), 발화 ${calls.history.length}개';

    // ── 장면 04 끝: 통화 요약
    r.summary = await translation.summarize(await calls.getMessages('call1'), lang: 'en');

    // ── 장면 05~06: 양식 찾기 3단계 + 신청 사유
    final app = ApplicationViewModel(
      calls: calls,
      scholarships: DemoScholarshipRepository(),
      forms: forms,
      translation: translation,
      voice: studentVoice,
      callId: 'call1',
      scriptStt: mode == Mode.c ? studentStt : null,
    );
    unawaited(app.start('en'));
    await pumpUntil(tester, () => app.allStepsDone);
    r.scenes['05'] = '양식 찾기 ${app.stepsDone}/${ApplicationViewModel.stepCount}단계';
    if (mode == Mode.c) {
      unawaited(app.startReview());
      await pumpUntil(tester, () => app.reviewState == ReviewState.preview);
      r.reason = app.draft;
    } else {
      // A·B는 사람이 마이크로 말한다 (SpeechService는 기기 플러그인이라 여기서는 정리 함수만 같은 입력으로 부른다)
      r.reason = await translation.polishReason(
          mode == Mode.b ? s.reason.original.toLowerCase() : s.reason.original, from: 'en');
    }
    await forms.saveStudentAnswers('call1', {'reason': r.reason!.korean});
    r.scenes['06'] = '사유 정리본="${r.reason!.korean}"';

    // ── 장면 07: 원본 양식에 채우기 (FormFillService.fillBytes, 저장·공유는 기기 기능이라 제외)
    final form = cloud.currentForm!;
    final values = {for (final k in kFormFieldKeys) k: form.fields[k]?.value ?? ''};
    final pdf = await FormFillService().fillBytes(values);
    r.scenes['07'] = 'PDF ${pdf.bytes.length}바이트, 넘친 칸 ${pdf.overflowKeys}, 상태 ${form.status}';

    r.studentAudio.addAll(studentFiles.played);
    r.staffAudio.addAll(staffFiles.played);
    inquiry.dispose();
    waiting.dispose();
    app.dispose();
    student.dispose();
    staff.dispose();
    await tester.pump(const Duration(seconds: 1));
    // ignore: avoid_print
    print('── 모드 ${mode.name.toUpperCase()} ──\n${r.scenes.entries.map((e) => '장면 ${e.key}: ${e.value}').join('\n')}\n'
        '${r.lines.join('\n')}\n요약: ${r.summary?.documents} / ${r.summary?.deadline}\n알림: ${r.notices}\n'
        '학생 폰 음성 파일 ${r.studentAudio.length}개, 담당자 폰 음성 파일 ${r.staffAudio.length}개, '
        '실제 TTS 학생 ${studentRaw.spoken.length}회·담당자 ${staffRaw.spoken.length}회');
    return r;
  }

  Map<String, String> expectedFieldsAfter(int i) {
    final out = <String, String>{};
    for (final l in s.lines.take(i + 1)) {
      out.addAll(l.fields);
    }
    return out;
  }

  testWidgets('A: 실패 주입(Live 실패·공지 실패·AI 429)에도 장면 01~07이 끝까지 가고 패널이 채워진다', (tester) async {
    final r = await runFlow(tester, Mode.a);
    expect(r.lines.length, 9);
    expect(r.notices.any((n) => n.contains(const AppStrings('en').sttSwitchedToDevice)), isTrue);
    expect(r.notices.any((n) => n.contains('keyword rules')), isTrue); // 학생 화면
    expect(r.notices.any((n) => n.startsWith('staff:') && n.contains('키워드 규칙')), isTrue); // 담당자 화면
    final last = r.lines.last.fields;
    expect(last.containsKey('grade'), isFalse); // 학년은 대화가 아니라 로그인 프로필 (아래 장면 01 프로필 6칸)
    expect(r.scenes['01'], contains('신청서 프로필 칸 6개'));
    expect(last['documents'], contains('재학증명서'));
    expect(last['deadline'], '12/11 17:00');
    expect(last['submitMethod'], '공지에 적힌 이메일');
    expect(r.lines.first.heard, startsWith('[ko] ')); // 번역은 실제 API 자리
    expect(r.scenes['07'], contains('넘친 칸 []'));
  });

  testWidgets('B: 대본 모드 — 받아쓰기 차이·문장 나눔이 있어도 번역문·칸·카드가 대본과 같고, 두 번 돌려도 같다', (tester) async {
    final first = await runFlow(tester, Mode.b);
    final second = await runFlow(tester, Mode.b);
    for (final (i, line) in s.lines.indexed) {
      final r = first.lines[i];
      // 문장이 나뉘어 왔으면 문장별 대본 번역문을 이어 붙인 것, 아니면 대사 번역문
      final parts = splitSentences(line.translated);
      expect(r.heard, anyOf(line.translated, parts.join(' / ')), reason: line.id);
      expect(r.fields, expectedFieldsAfter(i), reason: line.id);
      expect(r.card, s.card.id, reason: line.id);
      expect(r.cardConfidence, line.cardConfidence, reason: line.id);
    }
    expect(first.lines.map((l) => l.toString()), second.lines.map((l) => l.toString()));
    expect(first.summary?.deadline, s.summary['en']!.deadline);
    expect(second.summary?.documents, first.summary?.documents);
    expect(first.reason?.korean, s.reason.korean);
    expect(second.reason?.korean, first.reason?.korean);
    expect(first.studentAudio, second.studentAudio); // 같은 음성 파일을 같은 순서로
    expect(first.staffAudio, second.staffAudio);
    expect(first.studentAudio.first, 'demo/audio/intro_en.wav');
    expect(first.staffAudio.first, 'demo/audio/intro_ko.wav');
  });

  testWidgets('C: 자동 진행 — 마이크 없이 대본대로 진행하고 담당자 대사가 끝나면 통화가 저절로 끝난다', (tester) async {
    final r = await runFlow(tester, Mode.c);
    for (final (i, line) in s.lines.indexed) {
      expect(r.lines[i].heard, line.translated, reason: line.id); // 대사 1개 = 문장 1개로 전송
      expect(r.lines[i].fields, expectedFieldsAfter(i), reason: line.id);
    }
    expect(r.reason?.korean, s.reason.korean); // 신청 사유도 대본 자막으로
    // 받는 폰은 모든 번역문을 음성 파일로 재생 (실제 TTS 0회)
    expect(r.staffAudio, ['demo/audio/intro_ko.wav', for (final l in s.lines) if (l.speaker == 'student') l.audio]);
    expect(r.studentAudio,
        ['demo/audio/intro_en.wav', for (final l in s.lines) if (l.speaker == 'staff') l.audio, 'demo/audio/reason_question.wav']);
  });
}
