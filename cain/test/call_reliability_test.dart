// ===== [구조] call_reliability_test.dart =====
// 역할: 폰 음성 인식 경로(CAIN_STT=device, sendMessage·acknowledge)에서 통역 통화가 실패·중복·지연에도 꼬이지 않는지 확인한다.
//       안내 음성 뒤에만 마이크, 6번 왕복의 순서·메시지당 재생 1번, 재생 대기 중 중복 차단, TTS·재생 확인·전송·번역 실패 뒤 [다시 시도],
//       오프라인·스트림 오류·재생 중 종료, 말풍선은 보는 사람 언어만.
// 계층: 테스트 (ViewModel 테스트 + 위젯 테스트 1개)
// 누가 나를 쓰나: flutter test test/call_reliability_test.dart
// 내가 쓰는 것: CallViewModel(start·startSpeaking·finishSpeaking·retry·end·canRetry·online·currentText·textFor), CallState, CallMessageBubble(screens/call_screen.dart),
//               call_language_test.dart의 LinkedCalls·TestVoice·TestTranslation·TestSpeech·TestForms
// 관련 흐름: [흐름:통역통화 4] [흐름:통역통화 5] [흐름:통역통화 6] [흐름:통역통화 7] [흐름:통역통화 8]
// 관련 시험 문제: [시험:Q15] (CallState) [시험:Q21] (재생 확인 뒤 차례) [시험:Q44] (오류 → [다시 시도]) [시험:Q46] (재생이 끝나야 차례)
// 수업 개념: [수업:6장 비동기HTTP] (TimeoutException·재시도) [수업:7장 Provider MVVM] [수업:8장 실시간통신] [강의 밖] (flutter_test)
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cain/app_strings.dart';
import 'package:cain/models/call_message.dart';
import 'package:cain/models/call_room.dart';
import 'package:cain/screens/call_screen.dart';
import 'package:cain/viewmodels/call_view_model.dart';
import 'call_language_test.dart' as support;

/// 시험용 통화방: 준비 상태·오프라인(cached)·전송 응답 유실·재생 확인 실패를 켜고 끌 수 있는 LinkedCalls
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

  /// 지금 발화 목록을 메시지 snapshot으로 한 번 더 보낸다 (Firestore 중복 snapshot 흉내)
  void publish() => messages.add(List.of(history));

  /// 같은 messageId는 한 번만 저장. loseSendResponse면 저장은 됐는데 응답만 잃은 것처럼 TimeoutException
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

  /// 재생 확인: 메시지를 played로 바꾸고 pending을 비운 뒤 차례를 role로 넘긴다 (failAck면 실패)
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

  /// 종료: status를 ended로 바꿔 양쪽에 알린다
  @override
  Future<void> end(String callId) async {
    status = 'ended';
    changeTurn(turn);
  }
}

/// 실패(fail)·재생 지연(gate)을 넣을 수 있는 가짜 음성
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

/// 실패(fail)를 넣을 수 있고 호출 횟수(count)를 세는 가짜 번역 (목표 언어:원문)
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

/// 시작 횟수(starts)와 마이크가 켜져 있는지(active)를 기록하는 가짜 폰 음성 인식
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

/// 시험 하나에 필요한 것 묶음: 통화방 1개 + 학생·담당자 CallViewModel 2개
class Rig {
  final Session calls = Session();
  final Translation translation = Translation();
  final Speech studentSpeech = Speech();
  final Speech staffSpeech = Speech();
  final Voice studentVoice = Voice();
  final Voice staffVoice = Voice();
  late final student = make('student', studentSpeech, studentVoice);
  late final staff = make('staff', staffSpeech, staffVoice);
  /// 역할별 CallViewModel (학생 locale en, 담당자 ko. stt를 안 넘겨 device 경로)
  CallViewModel make(String role, Speech speech, Voice voice) => CallViewModel(
      callRepo: calls,
      translation: translation,
      voice: voice,
      formRepo: support.TestForms(),
      callId: 'call',
      role: role,
      locale: role == 'student' ? 'en' : 'ko',
      speech: speech);
  /// 두 ViewModel을 시작하고 학생 차례 통화방을 보낸다
  Future<void> start(WidgetTester tester) async {
    student.start();
    staff.start();
    calls.publish();
    calls.changeTurn('student');
    await tester.pump();
  }

  /// 학생이 통화를 끝내고 ViewModel·스트림을 정리한다
  Future<void> close(WidgetTester tester) async {
    await student.end();
    await tester.pump();
    student.dispose();
    staff.dispose();
    await calls.rooms.close();
    await calls.messages.close();
  }
}

// 시험 목록: 아래 testWidgets 12개
void main() {
  // 상대 폰 안내 음성이 끝나기 전(staffReady false)에는 [말하기 시작]을 눌러도 마이크가 켜지지 않는다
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

  // 6번 왕복: sequence 1~12 순서, 언어, 양쪽 기록 12개, 재생은 메시지당 1번(안내 포함 7번), 모두 played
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

  // 처음 받은 snapshot: 이미 played인 옛 메시지는 건너뛰고 확인 안 된 메시지만 재생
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

  // 재생 대기 중 같은 snapshot이 다시 와도 마이크를 켜거나 다시 재생하지 않고, 재생이 끝나야 재생 확인 1번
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

  // TTS 실패: 메시지는 남기고 [다시 시도]로 재생한 뒤에야 차례를 넘긴다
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

  // 재생 확인 실패 뒤 [다시 시도]: 음성을 다시 만들거나 재생하지 않고 확인만 다시 보낸다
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

  // 전송 응답 유실 뒤 [다시 시도]: 같은 messageId·같은 번역문으로 다시 보내 저장 1개, 번역 1번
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

  // 번역 실패: 원문(currentText)을 남겨 두고 [다시 시도]로 번역·전송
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

  // 오프라인(fromCache) snapshot: 음성 인식을 멈추고 말한 내용은 보관, 온라인이 되면 [다시 시도]로 전송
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

  // 안내 음성 실패: [다시 시도] 전에는 마이크를 켜지 않는다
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

  // 통화방 스트림 오류: 마이크를 멈추고 [다시 시도]로 구독을 다시 연다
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

  // 재생 중 종료: 늦게 끝난 재생이 재생 확인을 보내거나 마이크를 다시 켜지 않는다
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

  // CallMessageBubble: 내 말풍선은 원문, 상대 말풍선은 번역문만 보인다 (보는 사람 언어)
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
