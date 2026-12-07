// [흐름:통역통화 6·7] 문장 단위 전송(CAIN_STT=live) 시험: 문장 순서 보장, 말하는 중 마이크 유지,
// 첫 문장이 말이 끝나기 전에 재생됨, 마지막 문장 재생 뒤에만 차례가 넘어감. 실제 Firestore·마이크는 쓰지 않는다.
import 'dart:async';
import 'package:cain/models/application_form.dart';
import 'package:cain/models/call_message.dart';
import 'package:cain/models/call_room.dart';
import 'package:cain/models/stt_event.dart';
import 'package:cain/repositories/call_repository.dart';
import 'package:cain/repositories/form_repository.dart';
import 'package:cain/repositories/stt_repository.dart';
import 'package:cain/repositories/translation_repository.dart';
import 'package:cain/repositories/voice_repository.dart';
import 'package:cain/services/speech_service.dart';
import 'package:cain/viewmodels/call_view_model.dart';
import 'package:cain/viewmodels/playback_queue.dart';
import 'package:flutter_test/flutter_test.dart';

/// cloud_call_service.dart의 sendSegment·finishTurn·ackSegment 트랜잭션 규칙을 메모리에서 흉내 낸 저장소
class SegmentCalls extends Fake implements CallRepository {
  final rooms = StreamController<CallRoom>.broadcast(); // Firestore처럼 비동기 전달
  final messages = StreamController<List<CallMessage>>.broadcast();
  final history = <CallMessage>[];
  final sentIndexes = <int>[];
  String turn = 'student';
  String? activeTurnId;
  String? pendingMessageId;
  bool speakerDone = false;
  String? turnLastMessageId;

  void emitRoom() => rooms.add(CallRoom(
        id: 'call',
        studentUid: 'student',
        staffUid: 'staff',
        staffDepartmentId: 'd',
        scholarshipId: 's',
        studentLang: 'en',
        staffLang: 'ko',
        status: 'talking',
        turn: turn,
        studentReady: true,
        staffReady: true,
        pendingMessageId: pendingMessageId,
        activeTurnId: activeTurnId,
        speakerDone: speakerDone,
        turnLastMessageId: turnLastMessageId,
      ));

  @override
  Stream<CallRoom> watchCall(String callId) => rooms.stream;
  @override
  Stream<List<CallMessage>> watchMessages(String callId) => messages.stream;
  @override
  Future<void> markReady(String callId, String role) async {}
  @override
  Future<void> end(String callId) async {}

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
    sentIndexes.add(segmentIndex);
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
    messages.add(List.of(history));
    emitRoom();
  }

  @override
  Future<void> finishTurn(String callId,
      {required String turnId, required String lastMessageId, required String role}) async {
    if (activeTurnId != turnId) return;
    speakerDone = true;
    turnLastMessageId = lastMessageId;
    emitRoom();
  }

  @override
  Future<void> ackSegment(String callId, String messageId, String role) async {
    final i = history.indexWhere((m) => m.id == messageId);
    final m = history[i];
    if (m.delivery != 'played') {
      history[i] = CallMessage(
          id: m.id,
          speaker: m.speaker,
          original: m.original,
          translated: m.translated,
          sequence: m.sequence,
          delivery: 'played',
          turnId: m.turnId,
          segmentIndex: m.segmentIndex);
    }
    if (speakerDone && turnLastMessageId == messageId && turn != role) {
      turn = role;
      pendingMessageId = null;
      activeTurnId = null;
      speakerDone = false;
      turnLastMessageId = null;
    }
    messages.add(List.of(history));
    emitRoom();
  }
}

class FakeStt implements SttRepository {
  StreamController<SttEvent>? controller;
  int startCalls = 0;
  int stopCalls = 0;
  @override
  Future<bool> prepare() async => true;
  /// [흐름:신청서작성 3] 신청 사유 받아쓰기 = 통화 받아쓰기와 같다
  @override
  Stream<SttEvent> startReason({required String lang}) => start(lang: lang);

  @override
  Stream<SttEvent> start({required String lang}) {
    startCalls++;
    controller = StreamController<SttEvent>(sync: true);
    return controller!.stream;
  }

  @override
  Future<void> stop() async {
    stopCalls++;
    final c = controller;
    if (c != null) unawaited(c.close()); // 실제 LiveSttRepository와 같이 기다리지 않는다
  }

  void say(String sentence) => controller!.add(SttEvent.segment(sentence));
  void interim(String text) => controller!.add(SttEvent.interim(text));
}

class EchoTranslation extends Fake implements TranslationRepository {
  @override
  Future<String> translate(String text, {required String from, required String to}) async => '$to:$text';
}

class RecordVoice extends Fake implements VoiceRepository {
  final spoken = <String>[];
  @override
  Future<void> speak(String text, {required String lang}) async => spoken.add(text);
  @override
  Future<void> stop() async {}
}

class NoForms extends Fake implements FormRepository {
  @override
  Future<void> previewFromSpeech(String callId,
      {required String speaker, required String text, required String turnId, required int elapsed}) async {}
  @override
  Stream<ApplicationForm> watchForm(String callId) => const Stream.empty();
  @override
  Future<void> updateFromMessage(String callId,
      {required String messageId,
      required String speaker,
      required String original,
      required String translated,
      required int elapsed}) async {}
}

class IdleSpeech extends Fake implements SpeechService {
  @override
  Future<bool> prepare() async => true;
  @override
  Future<void> stop() async {}
}

void main() {
  test('재생 대기열은 늦게 도착한 메시지도 sequence 순서로 끼워 넣는다', () {
    CallMessage m(String id, int seq) =>
        CallMessage(id: id, speaker: 'student', original: id, translated: id, sequence: seq);
    final q = PlaybackQueue();
    q.sync([m('a', 1), m('c', 3)], 'staff');
    q.sync([m('a', 1), m('b', 2), m('c', 3)], 'staff');
    expect(q.ids, ['a', 'b', 'c']);
    q.complete('a');
    q.sync([m('a', 1), m('b', 2), m('c', 3)], 'staff'); // 이미 재생한 것은 다시 넣지 않음
    expect(q.ids, ['b', 'c']);
    q.sync([const CallMessage(id: 'mine', speaker: 'staff', original: '', translated: '', sequence: 4)], 'staff');
    expect(q.ids, ['b', 'c']); // 내 발화는 넣지 않음
  });

  late SegmentCalls calls;
  late FakeStt studentStt;
  late FakeStt staffStt;
  late RecordVoice staffVoice;
  late CallViewModel student;
  late CallViewModel staff;

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump();
    }
  }

  Future<void> connect(WidgetTester tester) async {
    calls = SegmentCalls();
    studentStt = FakeStt();
    staffStt = FakeStt();
    staffVoice = RecordVoice();
    CallViewModel make(String role, FakeStt stt, RecordVoice voice) => CallViewModel(
          callRepo: calls,
          translation: EchoTranslation(),
          voice: voice,
          formRepo: NoForms(),
          callId: 'call',
          role: role,
          locale: 'ko',
          speech: IdleSpeech(),
          stt: stt,
        );
    student = make('student', studentStt, RecordVoice())..start();
    staff = make('staff', staffStt, staffVoice)..start();
    calls.messages.add([]);
    calls.emitRoom();
    await settle(tester);
  }

  Future<void> close(WidgetTester tester) async {
    student.dispose();
    staff.dispose();
    await calls.rooms.close();
    await calls.messages.close();
    await settle(tester);
  }

  testWidgets('세 문장: 첫 문장은 말이 끝나기 전에 재생되고, 순서대로 전송되며, 말하는 동안 마이크는 멈추지 않는다',
      (tester) async {
    await connect(tester);
    expect(student.state, CallState.ready);
    await student.startSpeaking();
    await settle(tester);
    expect(student.state, CallState.listening);
    expect(studentStt.startCalls, 1);

    studentStt.say('Hello, I am Minh.');
    await settle(tester);
    // 학생은 아직 말하는 중인데 담당자 폰은 첫 문장을 이미 재생했다
    expect(student.state, CallState.listening);
    expect(staffVoice.spoken.skip(1), ['ko:Hello, I am Minh.']); // [0]은 안내 음성

    studentStt.interim('I want');
    studentStt.say('I want to apply.');
    studentStt.say('What do I need?');
    await settle(tester);
    expect(calls.sentIndexes, [0, 1, 2]);
    expect(staffVoice.spoken.length, 4); // 안내 + 3문장
    expect(studentStt.stopCalls, 0); // 말하는 동안 받아쓰기(마이크)를 한 번도 멈추지 않음
    expect(calls.turn, 'student'); // 다 재생했어도 학생이 말을 끝내기 전에는 차례가 안 넘어감
    expect(staff.state, isNot(CallState.ready));

    unawaited(student.finishSpeaking()); // [말 끝내기]
    await settle(tester);
    await settle(tester);
    expect(studentStt.stopCalls, 1);
    expect(calls.turn, 'staff'); // 마지막 문장 재생 확인 뒤 차례가 넘어옴
    expect(staff.state, CallState.ready);
    expect(student.state, CallState.waitingOther);
    await close(tester);
  });

  testWidgets('마지막 문장 재생이 끝나야만 차례가 넘어간다 (재생이 늦는 경우)', (tester) async {
    await connect(tester);
    await student.startSpeaking();
    await settle(tester);
    // 담당자 재생을 막아 둔다: 음성이 끝나지 않으면 ackSegment도 없다
    final gate = Completer<void>();
    staffVoice.spoken.clear();
    final slowVoice = _GateVoice(gate);
    staff.dispose();
    staff = CallViewModel(
      callRepo: calls,
      translation: EchoTranslation(),
      voice: slowVoice,
      formRepo: NoForms(),
      callId: 'call',
      role: 'staff',
      locale: 'ko',
      speech: IdleSpeech(),
      stt: staffStt,
    )..start();
    calls.messages.add(List.of(calls.history));
    calls.emitRoom();
    await settle(tester);

    studentStt.say('One sentence.');
    await settle(tester);
    unawaited(student.finishSpeaking());
    await settle(tester);
    await settle(tester);
    expect(calls.speakerDone, isTrue);
    expect(calls.turn, 'student'); // 재생 중이라 아직 안 넘어감
    gate.complete();
    await settle(tester);
    expect(calls.turn, 'staff');
    await close(tester);
  });

  testWidgets('3초 넘게 새 말이 없으면 차례를 끝낸다', (tester) async {
    await connect(tester);
    await student.startSpeaking();
    await settle(tester);
    studentStt.say('Thank you.');
    await tester.pump(const Duration(seconds: 2));
    expect(studentStt.stopCalls, 0);
    await tester.pump(const Duration(seconds: 2));
    await settle(tester);
    expect(studentStt.stopCalls, 1);
    expect(calls.turn, 'staff');
    await close(tester);
  });
}

class _GateVoice extends Fake implements VoiceRepository {
  final Completer<void> gate;
  _GateVoice(this.gate);
  bool _introDone = false;
  @override
  Future<void> speak(String text, {required String lang}) async {
    if (!_introDone) {
      _introDone = true; // 안내 음성은 바로 끝
      return;
    }
    await gate.future;
  }

  @override
  Future<void> stop() async {}
}
