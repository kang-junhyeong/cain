// [강의 밖] [자체 테스트 전용] 담당자 폰 자동 시연 (R5CT22109EX). 빌드 옵션: CAIN_ROLE=staff CAIN_SCRIPT=true CAIN_MIC=file
// 대기 → 새 요청 받기 → 차례마다 [말하기 시작](가상 마이크) → 학생 7번 대사 재생 뒤 자동 종료 → 2초 뒤 대기 화면
// 학생 폰과의 순서는 Firestore 상태(turn·revealed)가 화면에 반영되는 것(버튼 켜짐·양식 등장)을 기다려 맞춘다
import 'package:cain/main.dart' as app;
import 'package:cain/widgets/form_overlay_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'selftest_common.dart';

const _lines = 3; // 담당자 통화 대사 수 (script.json 2·4·6번)

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('담당자 폰 시연 전체', (tester) async {
    mark('START staff');
    app.main();
    await waitUntil(tester, () => visible('통화 요청 대기'), label: 'waiting');
    await Future<void>.delayed(const Duration(seconds: 3)); // 남아 있는 이전 요청까지 목록에 뜨게
    await tester.pump();
    final stale = buttonWith('받기').evaluate().length; // 이전 실행에서 남은 요청 수 (이것은 받지 않는다)
    mark('STAFF_WAITING stale=$stale');
    await shot(tester, 'staff_01_waiting');

    await waitUntil(tester, () => buttonWith('받기').evaluate().length > stale,
        label: 'incoming', timeout: const Duration(minutes: 3));
    await shot(tester, 'staff_02_incoming');
    await tapButton(tester, '받기'); // 목록은 최신 순 → 첫 번째가 방금 온 요청

    await waitUntil(tester, () => visible('대화를 듣고 필요한 서류를 찾는 중…'), label: 'finding');
    await shot(tester, 'staff_03_call_start');

    var cardSeen = false, revealedShot = false;
    Future<void> watchReveal() async {
      if (!cardSeen && find.textContaining('찾은 서류').evaluate().isNotEmpty) {
        cardSeen = true;
        mark('CARD');
      }
      if (revealedShot || find.byType(FormOverlayView).evaluate().isEmpty) return;
      revealedShot = true;
      mark('REVEALED');
      await Future<void>.delayed(const Duration(milliseconds: 800));
      await shot(tester, 'staff_04_revealed');
      await Future<void>.delayed(const Duration(seconds: 4));
      await shot(tester, 'staff_05_profile_typed');
    }

    bool ended() => visible('통화가 종료되었어요');
    Future<bool> waitReady(String label) async {
      final end = DateTime.now().add(const Duration(seconds: 150));
      while (DateTime.now().isBefore(end)) {
        await tester.pump();
        await watchReveal();
        if (buttonEnabled('말하기 시작')) return true;
        if (ended()) return false;
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      mark('TIMEOUT $label');
      return false;
    }

    for (var n = 1; n <= _lines; n++) {
      if (!await waitReady('staff ready $n')) break;
      await shot(tester, 'staff_10_ready_$n');
      mark('SPEAK $n');
      await tapButton(tester, '말하기 시작');
      await Future<void>.delayed(const Duration(milliseconds: 3000));
      await shot(tester, 'staff_11_speaking_$n');
      await waitUntil(tester, () => !visible('말 끝내기'), label: 'staff turn end $n', timeout: const Duration(seconds: 60));
      mark('TURNEND $n');
    }

    // 학생 7번 대사(감사 인사) 재생이 끝나면 버튼을 누르지 않아도 통화가 끝난다 → 2초 뒤 대기 화면
    final auto = await waitUntil(tester, ended, label: 'auto end', timeout: const Duration(seconds: 90));
    if (auto) {
      mark('AUTO_END');
      await shot(tester, 'staff_20_ended');
      if (await waitUntil(tester, () => visible('통화 요청 대기'), label: 'back to waiting', timeout: const Duration(seconds: 15))) {
        mark('BACK_WAITING');
        await shot(tester, 'staff_21_back_waiting');
      }
    }
    mark('DONE staff');
  }, timeout: const Timeout(Duration(minutes: 20)));
}
