import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cain/app_strings.dart';
import 'package:cain/models/call_message.dart';
import 'package:cain/models/call_room.dart';
import 'package:cain/screens/call_screen.dart';
import 'package:cain/viewmodels/call_view_model.dart';
import 'call_language_test.dart' as support;

class Session extends support.LinkedCalls {
  Session() : super('en');
  bool studentReady = true;
  bool staffReady = true;
  bool cached = false;
  bool loseSendResponse = false;
  bool failAck = false;
  int ackCount = 0;
  String turn = 'student';
  String status = 'talking';
  String? pending;
  final sentIds = <String>[];

  @override
  void changeTurn(String value) {
    turn = value;
    rooms.add(CallRoom(
      id: 'call',
      studentUid: 'student',
      staffUid: 'staff',
      staffDepartmentId: 'department',
      scholarshipId: 'scholarship',
      studentLang: 'en',
      staffLang: 'ko',
      status: status,
      turn: turn,
      studentReady: studentReady,
      staffReady: staffReady,
      fromCache: cached,
      pendingMessageId: pending,
    ));
  }

  void publish() => messages.add(List.of(history));

  @override
  Future<String> sendMessage(
    String callId, {
    required String speaker,
    required String original,
    required String translated,
    required String messageId,
    required String sourceLang,
    required String targetLang,
  }) async {
    sentIds.add(messageId);
    if (!history.any((m) => m.id == messageId)) {
      history.add(CallMessage(
          id: messageId,
          speaker: speaker,
          original: original,
          translated: translated,
          sequence: history.length + 1,
          sourceLang: sourceLang,
          targetLang: targetLang));
      pending = messageId;
      changeTurn(turn);
      publish();
    }
    if (loseSendResponse) {
      loseSendResponse = false;
      throw TimeoutException('Response lost after commit');
    }
    return messageId;
  }

  @override
  Future<void> acknowledge(String callId, String messageId, String role) async {
    if (failAck) throw TimeoutException('Ack failed');
    ackCount++;
    final index = history.indexWhere((m) => m.id == messageId);
    if (index >= 0) {
      final m = history[index];
      history[index] = CallMessage(
          id: m.id,
          speaker: m.speaker,
          original: m.original,
          translated: m.translated,
          sequence: m.sequence,
          sourceLang: m.sourceLang,
          targetLang: m.targetLang,
          delivery: 'played');
      publish();
    }
    pending = null;
    changeTurn(role);
  }

  @override
  Future<void> end(String callId) async {
    status = 'ended';
    changeTurn(turn);
  }
}

class Voice extends support.TestVoice {
  bool fail = false;
  Completer<void>? gate;
  @override
  Future<void> speak(String text, {required String lang}) async {
    if (fail) throw StateError('TTS failed');
    await super.speak(text, lang: lang);
    await gate?.future;
  }
}

class Translation extends support.TestTranslation {
  bool fail = false;
  int count = 0;
  @override
  Future<String> translate(String text,
      {required String from, required String to}) async {
    count++;
    if (fail) throw TimeoutException('Translation failed');
    return '$to:$text';
  }
}

class Speech extends support.TestSpeech {
  int starts = 0;
  bool active = false;
  @override
  Future<void> start(
      {required void Function(String, bool) onText,
      required void Function(String) onStatus,
      required String localeId,
      void Function()? onError}) async {
    starts++;
    active = true;
    await super.start(
        onText: onText,
        onStatus: onStatus,
        localeId: localeId,
        onError: onError);
  }

  @override
  Future<void> stop() async {
    active = false;
  }
}

class Rig {
  final Session calls = Session();
  final Translation translation = Translation();
  final Speech studentSpeech = Speech();
  final Speech staffSpeech = Speech();
  final Voice studentVoice = Voice();
  final Voice staffVoice = Voice();
  late final student = make('student', studentSpeech, studentVoice);
  late final staff = make('staff', staffSpeech, staffVoice);
  CallViewModel make(String role, Speech speech, Voice voice) => CallViewModel(
      callRepo: calls,
      translation: translation,
      voice: voice,
      formRepo: support.TestForms(),
      callId: 'call',
      role: role,
      locale: role == 'student' ? 'en' : 'ko',
      speech: speech,
      pushToTalk: true);
  Future<void> start(WidgetTester tester) async {
    student.start();
    staff.start();
    calls.publish();
    calls.changeTurn('student');
    await tester.pump();
  }

  Future<void> close(WidgetTester tester) async {
    await student.end();
    await tester.pump();
    student.dispose();
    staff.dispose();
    await calls.rooms.close();
    await calls.messages.close();
  }
}

void main() {
  testWidgets('both intros must finish before the microphone can start',
      (tester) async {
    final r = Rig();
    r.calls.staffReady = false;
    await r.start(tester);
    expect(r.student.state, CallState.waitingOther);
    await r.student.startSpeaking();
    expect(r.studentSpeech.starts, 0);
    r.calls.staffReady = true;
    r.calls.changeTurn('student');
    await tester.pump();
    expect(r.student.state, CallState.ready);
    expect(r.staffSpeech.starts, 0);
    await r.close(tester);
  });

  testWidgets(
      'six round trips preserve order, languages, history and one playback per message',
      (tester) async {
    final r = Rig();
    await r.start(tester);
    for (var i = 0; i < 6; i++) {
      await r.student.startSpeaking();
      expect(r.studentSpeech.locale, 'en_US');
      r.studentSpeech.result!('Question $i', true);
      await r.student.finishSpeaking();
      await tester.pump();
      expect(r.staff.state, CallState.ready);
      expect(r.staff.textFor(r.staff.messages.last), 'ko:Question $i');
      expect(r.student.textFor(r.student.messages.last), 'Question $i');
      expect(r.studentSpeech.active, false);
      await r.staff.startSpeaking();
      expect(r.staffSpeech.locale, 'ko_KR');
      r.staffSpeech.result!('Answer $i', true);
      await r.staff.finishSpeaking();
      await tester.pump();
      expect(r.student.state, CallState.ready);
      expect(r.student.textFor(r.student.messages.last), 'en:Answer $i');
      r.calls.publish();
      r.calls.publish();
      await tester.pump();
    }
    expect(r.calls.history.map((m) => m.sequence),
        List.generate(12, (i) => i + 1));
    expect(r.student.messages.length, 12);
    expect(r.staff.messages.length, 12);
    expect(r.studentVoice.spoken.length, 7);
    expect(r.staffVoice.spoken.length, 7);
    expect(r.calls.history.every((m) => m.delivery == 'played'), true);
    expect(r.calls.history.first.sourceLang, 'en');
    expect(r.calls.history.first.targetLang, 'ko');
    await r.close(tester);
  });

  testWidgets(
      'first snapshot plays an unacknowledged message, skips played history',
      (tester) async {
    final r = Rig();
    r.calls.history.addAll([
      const CallMessage(
          id: 'old',
          speaker: 'student',
          original: 'old',
          translated: 'old-ko',
          sequence: 1,
          delivery: 'played'),
      const CallMessage(
          id: 'new',
          speaker: 'student',
          original: 'new',
          translated: 'new-ko',
          sequence: 2),
    ]);
    r.calls.pending = 'new';
    await r.start(tester);
    expect(r.staffVoice.spoken.where((s) => s == 'ko:new-ko').length, 1);
    expect(r.staffVoice.spoken, isNot(contains('ko:old-ko')));
    expect(r.staff.messages.length, 2);
    await r.close(tester);
  });

  testWidgets(
      'duplicates while playback is pending cannot open a microphone or replay audio',
      (tester) async {
    final r = Rig();
    await r.start(tester);
    r.staffVoice.gate = Completer<void>();
    await r.student.startSpeaking();
    r.studentSpeech.result!('Question', true);
    await r.student.finishSpeaking();
    await tester.pump();
    r.calls.publish();
    r.calls.publish();
    await tester.pump();
    expect(r.staff.state, CallState.playing);
    expect(r.staffSpeech.active, false);
    expect(r.studentSpeech.active, false);
    expect(r.calls.ackCount, 0);
    expect(r.staffVoice.spoken.length, 2);
    r.staffVoice.gate!.complete();
    await tester.pump();
    expect(r.staff.state, CallState.ready);
    expect(r.calls.ackCount, 1);
    await r.close(tester);
  });

  testWidgets(
      'failed TTS keeps the message and retries before transferring the turn',
      (tester) async {
    final r = Rig();
    await r.start(tester);
    r.staffVoice.fail = true;
    await r.student.startSpeaking();
    r.studentSpeech.result!('Question', true);
    await r.student.finishSpeaking();
    await tester.pump();
    expect(r.staff.canRetry, true);
    expect(r.calls.ackCount, 0);
    expect(r.staff.messages.single.translated, 'ko:Question');
    r.staffVoice.fail = false;
    await r.staff.retry();
    await tester.pump();
    expect(r.calls.ackCount, 1);
    expect(r.staff.state, CallState.ready);
    await r.close(tester);
  });

  testWidgets(
      'retrying a failed ack does not synthesize or play the same message again',
      (tester) async {
    final r = Rig();
    await r.start(tester);
    r.calls.failAck = true;
    await r.student.startSpeaking();
    r.studentSpeech.result!('Question', true);
    await r.student.finishSpeaking();
    await tester.pump();
    expect(r.staff.canRetry, true);
    expect(r.staffVoice.spoken.length, 2);
    r.calls.failAck = false;
    await r.staff.retry();
    await tester.pump();
    expect(r.staffVoice.spoken.length, 2);
    expect(r.staff.state, CallState.ready);
    await r.close(tester);
  });

  testWidgets('uncertain send retries the same ID and translated text',
      (tester) async {
    final r = Rig();
    await r.start(tester);
    r.calls.loseSendResponse = true;
    await r.student.startSpeaking();
    r.studentSpeech.result!('Question', true);
    await r.student.finishSpeaking();
    await tester.pump();
    expect(r.student.currentText, 'Question');
    expect(r.student.canRetry, true);
    await r.student.retry();
    await tester.pump();
    expect(r.calls.history.length, 1);
    expect(r.calls.sentIds.length, 2);
    expect(r.calls.sentIds.toSet().length, 1);
    expect(r.translation.count, 1);
    expect(r.staffVoice.spoken.length, 2);
    await r.close(tester);
  });

  testWidgets(
      'translation failure retains the source for retry without speaking again',
      (tester) async {
    final r = Rig();
    await r.start(tester);
    r.translation.fail = true;
    await r.student.startSpeaking();
    r.studentSpeech.result!('Question', true);
    await r.student.finishSpeaking();
    await tester.pump();
    expect(r.student.currentText, 'Question');
    expect(r.calls.history, isEmpty);
    r.translation.fail = false;
    await r.student.retry();
    await tester.pump();
    expect(r.calls.history.single.original, 'Question');
    expect(r.staff.state, CallState.ready);
    await r.close(tester);
  });

  testWidgets('offline snapshots pause recognition and preserve unsent words',
      (tester) async {
    final r = Rig();
    await r.start(tester);
    await r.student.startSpeaking();
    r.studentSpeech.result!('Question', false);
    r.calls.cached = true;
    r.calls.changeTurn('student');
    await tester.pump();
    expect(r.studentSpeech.active, false);
    expect(r.student.online, false);
    expect(r.student.currentText, 'Question');
    r.calls.cached = false;
    r.calls.changeTurn('student');
    await tester.pump();
    await r.student.retry();
    await tester.pump();
    expect(r.calls.history.single.original, 'Question');
    await r.close(tester);
  });

  testWidgets('failed intro blocks the call until explicit retry',
      (tester) async {
    final r = Rig();
    r.studentVoice.fail = true;
    await r.start(tester);
    expect(r.student.canRetry, true);
    expect(r.studentSpeech.starts, 0);
    r.studentVoice.fail = false;
    await r.student.retry();
    await tester.pump();
    expect(r.student.state, CallState.ready);
    await r.close(tester);
  });

  testWidgets(
      'stream failure stops capture and explicit retry restores the session',
      (tester) async {
    final r = Rig();
    await r.start(tester);
    await r.student.startSpeaking();
    r.calls.rooms.addError(StateError('Stream disconnected'));
    await tester.pump();
    expect(r.studentSpeech.active, false);
    expect(r.student.canRetry, true);
    await r.student.retry();
    await r.staff.retry();
    r.calls.changeTurn('student');
    r.calls.publish();
    await tester.pump();
    expect(r.student.state, CallState.ready);
    await r.close(tester);
  });

  testWidgets(
      'ending during playback prevents late acknowledgment and microphone restart',
      (tester) async {
    final r = Rig();
    await r.start(tester);
    r.staffVoice.gate = Completer<void>();
    await r.student.startSpeaking();
    r.studentSpeech.result!('Question', true);
    await r.student.finishSpeaking();
    await tester.pump();
    await r.staff.end();
    await tester.pump();
    r.staffVoice.gate!.complete();
    await tester.pump();
    expect(r.student.state, CallState.ended);
    expect(r.staff.state, CallState.ended);
    expect(r.calls.ackCount, 0);
    expect(r.studentSpeech.active, false);
    expect(r.staffSpeech.active, false);
    await r.close(tester);
  });

  testWidgets('each bubble shows only the viewers language', (tester) async {
    const m = CallMessage(
        id: '1',
        speaker: 'student',
        original: 'English question',
        translated: 'Korean translation',
        sequence: 1);
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: CallMessageBubble(
                message: m, isMine: true, strings: AppStrings('en')))));
    expect(find.text('English question'), findsOneWidget);
    expect(find.text('Korean translation'), findsNothing);
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: CallMessageBubble(
                message: m, isMine: false, strings: AppStrings('ko')))));
    expect(find.text('Korean translation'), findsOneWidget);
    expect(find.text('English question'), findsNothing);
  });
}
