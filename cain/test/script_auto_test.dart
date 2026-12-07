// ===== [구조] script_auto_test.dart =====
// 역할: 5단계: C모드(CAIN_SCRIPT=auto, 보험용 — 자동 진행, 실제 발화 아님) 정리 시험
//       - 신청 사유 단계는 통화 중 몇 번 말했는지와 상관없이 사유 대사 (12/07 폰: 통화 첫 대사가 나온 버그)
//       - 앞 대사의 상대 폰 음성 재생이 끝나기 전에는 다음 대사로 넘어가지 않는다
// 계층: 테스트 (ScriptSttRepository 단위 시험 + 두 폰 CallViewModel 메모리 시험)
// 누가 이 파일을 쓰나: flutter test test/script_auto_test.dart
// 이 파일이 쓰는 것: ScriptSttRepository(start·startReason·stop·peek) (lib/repositories/script_stt_repository.dart), LocalScriptRepository,
//       CallViewModel(scriptAuto·autoAdvance), VoiceRepository(가짜 GateVoice), SttEvent, call_segment_test.dart의 가짜(SegmentCalls·NoForms 등)
// 관련 흐름: [흐름:시연대본 5] [흐름:통역통화 7]
// 관련 시험 문제: [시험:Q21] [시험:Q46] (상대 폰 재생이 끝나야 차례가 넘어간다) [시험:Q47] (시연 대본 모드)
// 수업 개념: [시연 고정] (CAIN_SCRIPT=auto) [수업:8장 실시간통신] (Stream·await for) [수업:6장 비동기HTTP] (Future·Completer)
import 'dart:async';
import 'package:cain/models/demo_script.dart';
import 'package:cain/models/stt_event.dart';
import 'package:cain/repositories/script_repository.dart';
import 'package:cain/repositories/script_stt_repository.dart';
import 'package:cain/repositories/voice_repository.dart';
import 'package:cain/viewmodels/call_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'call_segment_test.dart' as seg;

/// 상대 번역 음성: gate가 있으면 열릴 때까지 '재생 중' (안내 음성은 바로 끝)
class GateVoice extends Fake implements VoiceRepository {
  final spoken = <String>[];
  Completer<void>? gate;
  bool introDone = false;
  @override
  Future<void> speak(String text, {required String lang}) async {
    spoken.add(text);
    if (!introDone) {
      introDone = true;
      return;
    }
    final g = gate;
    if (g != null) await g.future;
  }

  @override
  Future<void> stop() async {}
}

/// Stream의 마지막 확정 문장
// 받아쓰기 Stream이 끝날 때까지 읽어 마지막 확정 문장을 돌려준다
Future<String> _lastSegment(Stream<SttEvent> s) async {
  var last = '';
  await for (final e in s) {
    if (e.type == SttEventType.segment) last = e.text;
  }
  return last;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // 시연 대본(script.json) 저장소와, 모든 시험 전에 한 번 읽어 둔 대본
  final scripts = LocalScriptRepository();
  late DemoScript script;
  setUpAll(() async => script = await scripts.load());

  // 신청 사유 단계(startReason)가 늘 사유 대사를 내는지 시험 모음
  group('신청 사유 단계 대사', () {
    // 대본 받아쓰기 한 번: 마지막 확정 문장을 받고 stop한다
    Future<String> say(ScriptSttRepository stt, Stream<SttEvent> s) async {
      final text = _lastSegment(s);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await stt.stop();
      return text;
    }

    // 학생 대사를 차례로 다 말한 뒤 startReason이 사유 대사를 내는지
    test('통화 대사를 다 말한 뒤 → 사유 대사', () async {
      final stt = ScriptSttRepository(script: scripts, wordInterval: Duration.zero);
      final studentLines = script.lines.where((l) => l.speaker == 'student').toList();
      for (final l in studentLines) {
        expect(await say(stt, stt.start(lang: 'en')), l.original);
      }
      expect(await say(stt, stt.startReason(lang: 'en')), script.reason.original);
    });

    // 통화 중 시작 횟수가 달라도 사유 대사가 나오고, 그 뒤 다음 촬영은 첫 대사부터 시작하는지
    test('통화 중 시작 횟수가 달라도(중간에 끊김·한 번 더 시작) 사유 대사, 그 뒤 다음 촬영은 첫 대사부터', () async {
      final stt = ScriptSttRepository(script: scripts, wordInterval: Duration.zero);
      // 학생 대사 2개만 말하고 끊긴 통화
      await say(stt, stt.start(lang: 'en'));
      await say(stt, stt.start(lang: 'en'));
      expect(await say(stt, stt.startReason(lang: 'en')), script.reason.original);
      // 다음 촬영: 첫 대사부터 (이전 코드는 사유를 6번째 대사로 두고 같은 위치값을 써서 여기서 어긋났다)
      expect(await say(stt, stt.start(lang: 'en')), script.lines.first.original);
      // 대사를 모두 쓰고 한 번 더 시작한 통화(scriptEnd)도 사유는 그대로
      for (var i = 0; i < 6; i++) {
        await say(stt, stt.start(lang: 'en'));
      }
      expect(await say(stt, stt.startReason(lang: 'en')), script.reason.original);
      expect(script.lines.first.original, startsWith("Hi, I'd like to apply"));
      expect(script.reason.original, isNot(script.lines.first.original));
    });
  });

  // 상대 폰 재생이 끝나기 전에는 자동 진행 간격이 지나도 차례가 넘어가지 않고, 재생이 끝나면 담당자 대사가 시작되는지
  testWidgets('앞 대사의 상대 폰 음성 재생이 끝나기 전에는 다음 대사로 넘어가지 않는다 (자동 진행 간격이 지나도)', (tester) async {
    final calls = seg.SegmentCalls();
    final studentStt = ScriptSttRepository(script: scripts, wordInterval: const Duration(milliseconds: 20));
    final staffStt = ScriptSttRepository(script: scripts, wordInterval: const Duration(milliseconds: 20));
    final staffVoice = GateVoice();
    CallViewModel make(String role, ScriptSttRepository stt, VoiceRepository voice) => CallViewModel(
          callRepo: calls,
          translation: seg.EchoTranslation(),
          voice: voice,
          formRepo: seg.NoForms(),
          callId: 'call',
          role: role,
          locale: role == 'student' ? 'en' : 'ko',
          speech: seg.IdleSpeech(),
          stt: stt,
          scriptAuto: true,
          autoAdvance: const Duration(seconds: 1),
        );
    final student = make('student', studentStt, seg.RecordVoice())..start();
    final staff = make('staff', staffStt, staffVoice)..start();
    calls.messages.add([]);
    calls.emitRoom();
    for (var i = 0; i < 10; i++) {
      await tester.pump();
    }
    staffVoice.gate = Completer<void>(); // 담당자 폰: 학생 첫 대사 음성이 '재생 중'에서 멈춰 있다

    // 학생: 자동 진행(1초) → 첫 대사 → 3초 조용 → 차례 끝
    await tester.pump(const Duration(seconds: 1));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(calls.history.where((m) => m.speaker == 'student'), isNotEmpty);
    expect(calls.speakerDone, isTrue); // 학생은 말을 끝냈다

    // 재생이 끝나지 않았으니, 자동 진행 간격(1초)이 몇 번 지나도 담당자는 다음 대사를 시작하지 않는다
    for (var i = 0; i < 50; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(calls.turn, 'student');
    expect(staff.state, isNot(CallState.listening));
    expect(await staffStt.peek('ko'), script.lines.firstWhere((l) => l.speaker == 'staff').original); // 아직 첫 대사 전

    // 재생이 끝나면 → 재생 확인 → 차례 넘김 → 1초 뒤 담당자 대사 시작
    staffVoice.gate!.complete();
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(calls.turn, 'staff');
    expect(calls.history.any((m) => m.speaker == 'staff') || staff.state == CallState.listening, isTrue);

    student.dispose();
    staff.dispose();
    await calls.rooms.close();
    await calls.messages.close();
    await tester.pump(const Duration(seconds: 5));
  });
}
