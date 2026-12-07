// ===== [구조] echo_dedup_test.dart =====
// 역할: 에코(상대 폰 스피커의 번역문이 내 마이크로 들어온 것)·같은 확정 반복·중복 snapshot이 와도
//       한 발화가 번역 1회·전송 1회·재생 1회로 끝나는지 확인한다.
// [흐름:통역통화 5·6·7] 한 발화 = 번역 1회·전송 1회·재생 1회 시험 (12/07 폰 B모드: 같은 번역이 계속 반복된 문제)
// 원인: 말하는 사람 폰의 마이크(Live 받아쓰기)는 차례 내내 켜져 있고, 상대 폰은 첫 문장을 그 사이에 바로 재생한다.
//       상대 폰 스피커 소리(번역문)가 내 마이크로 들어가 Live가 그 언어 그대로 받아쓴다 → 새 문장으로 전송 → 상대가 또 재생 → 반복.
// 실제 Firestore·마이크는 쓰지 않는다 (call_segment_test.dart의 메모리 저장소·가짜 받아쓰기를 같이 쓴다).
// 계층: 테스트 (ViewModel·도우미 클래스 테스트)
// 누가 나를 쓰나: flutter test test/echo_dedup_test.dart
// 내가 쓰는 것: CallViewModel(live 경로, 안의 SegmentGuard accept·isEcho), PlaybackQueue(sync·complete·ids),
//               call_segment_test.dart의 SegmentCalls·FakeStt·RecordVoice·NoForms·IdleSpeech
// 관련 흐름: [흐름:통역통화 5] [흐름:통역통화 6] [흐름:통역통화 7]
// 관련 시험 문제: [시험:Q20] (보내는 쪽 SegmentGuard, 받는 쪽 PlaybackQueue) [시험:Q19] [시험:Q46] (에코 방지)
// 수업 개념: [수업:8장 실시간통신] [수업:2장 Dart] (RegExp) [강의 밖] (flutter_test)
import 'package:cain/models/call_message.dart';
import 'package:cain/repositories/translation_repository.dart';
import 'package:cain/repositories/voice_repository.dart';
import 'package:cain/viewmodels/call_view_model.dart';
import 'package:cain/viewmodels/playback_queue.dart';
import 'package:flutter_test/flutter_test.dart';

import 'call_segment_test.dart' show SegmentCalls, FakeStt, RecordVoice, NoForms, IdleSpeech;

// 학생 대사 1번(영어)과 그 대본 번역문(한국어)
const _line = "I'm a second-year international undergraduate student. Can I apply for this scholarship?";
const _lineKo = '저는 2학년 외국인 학부생입니다. 이 장학금을 신청할 수 있나요?';

/// 대본처럼 고정 번역. 한국어가 들어오면(에코) 실제 Gemini처럼 그대로 돌려준다
class _ScriptLikeTranslation extends Fake implements TranslationRepository {
  int calls = 0;
  @override
  Future<String> translate(String text, {required String from, required String to}) async {
    calls++;
    if (RegExp(r'[가-힣]').hasMatch(text)) return text;
    if (text.contains('second-year')) return _lineKo;
    return '$to:$text';
  }
}

/// 상대 폰 스피커: 재생하는 문장이 말하는 사람 폰 마이크로 들어간다 (Live가 그 언어 그대로 자막·확정을 낸다)
class _LeakyVoice implements VoiceRepository {
  final FakeStt mic; // 소리가 들어가는 쪽(말하는 사람) 받아쓰기
  final spoken = <String>[];
  bool _intro = true;
  int leaks = 0; // 시험이 끝나지 않는 것을 막는 상한 (고치기 전 재현용)
  _LeakyVoice(this.mic);

  @override
  Future<void> speak(String text, {required String lang}) async {
    spoken.add(text);
    if (_intro) {
      _intro = false;
      return;
    }
    final c = mic.controller;
    if (c == null || c.isClosed || leaks >= 5) return;
    leaks++;
    final words = text.split(' ');
    for (var i = 1; i <= words.length; i++) {
      mic.interim(words.take(i).join(' '));
    }
    mic.say(text);
  }

  @override
  Future<void> stop() async {}
}

// 시험 목록: 두 폰 testWidgets 4개 + PlaybackQueue 단위 시험 1개
void main() {
  late SegmentCalls calls;
  late FakeStt studentStt;
  late FakeStt staffStt;
  late _LeakyVoice staffVoice;
  late _ScriptLikeTranslation translation;
  late CallViewModel student;
  late CallViewModel staff;

  // 비동기 전달이 다 돌도록 pump를 n번
  Future<void> settle(WidgetTester tester, [int n = 10]) async {
    for (var i = 0; i < n; i++) {
      await tester.pump();
    }
  }

  // 두 폰 연결: 담당자 음성은 _LeakyVoice라 재생한 문장이 학생 마이크(studentStt)로 새어 들어간다
  Future<void> connect(WidgetTester tester) async {
    calls = SegmentCalls();
    studentStt = FakeStt();
    staffStt = FakeStt();
    staffVoice = _LeakyVoice(studentStt);
    translation = _ScriptLikeTranslation();
    CallViewModel make(String role, FakeStt stt, VoiceRepository voice) => CallViewModel(
          callRepo: calls,
          translation: translation,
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

  // 두 ViewModel·스트림 정리
  Future<void> close(WidgetTester tester) async {
    student.dispose();
    staff.dispose();
    await calls.rooms.close();
    await calls.messages.close();
    await settle(tester);
  }

  // 대사 1개: 재생 소리가 학생 마이크로 새어 들어와도 전송·번역·재생 1번, 3초 침묵 뒤 담당자 차례
  testWidgets('대사 1개: 상대 폰 재생 소리가 마이크로 들어와도 번역 1회·전송 1회·재생 1회', (tester) async {
    await connect(tester);
    await student.startSpeaking();
    await settle(tester);
    final words = _line.split(' ');
    for (var i = 1; i <= words.length; i++) {
      studentStt.interim(words.take(i).join(' '));
    }
    studentStt.say(_line);
    await settle(tester, 40);
    expect(calls.sentIndexes, [0], reason: '전송 횟수');
    expect(translation.calls, 1, reason: '번역 횟수');
    expect(staffVoice.spoken.skip(1).toList(), [_lineKo], reason: '재생 횟수 (안내 제외)');
    // 에코는 3초 침묵 타이머도 다시 걸지 않는다 → 말 끝 3초 뒤 차례가 넘어간다
    await tester.pump(const Duration(seconds: 4));
    await settle(tester, 20);
    expect(calls.turn, 'staff');
    expect(calls.history.length, 1);
    await close(tester);
  });

  // 중간 결과(interim)가 누적돼 10번 와도 전송은 확정 1번만
  testWidgets('누적 중간 결과 10번 + 확정 1번 → 전송 1회', (tester) async {
    await connect(tester);
    await student.startSpeaking();
    await settle(tester);
    final words = 'I would like to apply for this scholarship next semester please'.split(' ');
    for (var i = 1; i <= 10; i++) {
      studentStt.interim(words.take(i).join(' '));
    }
    studentStt.say(words.join(' '));
    await settle(tester, 30);
    expect(calls.sentIndexes, [0]);
    expect(translation.calls, 1);
    await close(tester);
  });

  // SegmentGuard: 같은 확정 반복은 버리고, 앞부분을 포함한 누적 확정은 새 부분만 보낸다
  testWidgets('같은 확정 문장이 두 번 오면 한 번만, 누적 확정이면 새 부분만 전송', (tester) async {
    await connect(tester);
    await student.startSpeaking();
    await settle(tester);
    studentStt.say('Hello, I am Minh.');
    studentStt.say('Hello, I am Minh.'); // 같은 확정 반복
    studentStt.say('Hello, I am Minh. What documents do I need?'); // 앞부분을 포함한 누적 확정
    await settle(tester, 30);
    expect(calls.history.map((m) => m.original).toList(), ['Hello, I am Minh.', 'What documents do I need?']);
    await close(tester);
  });

  // PlaybackQueue: 같은 메시지를 여러 번 sync해도 1번만, complete 뒤에는 다시 넣지 않는다
  test('같은 메시지 snapshot 3번 → 재생 대기열에 1번만', () {
    const m = CallMessage(id: 'a', speaker: 'student', original: 'x', translated: 'y', sequence: 1);
    final q = PlaybackQueue();
    q.sync([m], 'staff');
    q.sync([m], 'staff');
    q.sync([m], 'staff');
    expect(q.ids, ['a']);
    q.complete('a');
    q.sync([m], 'staff'); // 재생 확인 뒤 같은 문서가 다시 와도(delivery 갱신 전 snapshot) 다시 넣지 않는다
    expect(q.ids, isEmpty);
  });

  // 받는 폰: 같은 메시지 목록 snapshot이 3번 와도 재생은 1번
  testWidgets('같은 메시지 snapshot 3번 → 받는 폰 재생 1번', (tester) async {
    await connect(tester);
    await student.startSpeaking();
    await settle(tester);
    studentStt.say('Thank you.');
    await settle(tester, 20);
    // Firestore가 같은 목록을 여러 번 보내는 경우 (메타데이터 변경 등)
    for (var i = 0; i < 3; i++) {
      calls.messages.add(List.of(calls.history));
      await settle(tester);
    }
    expect(staffVoice.spoken.skip(1).toList(), ['ko:Thank you.']);
    await close(tester);
  });
}
