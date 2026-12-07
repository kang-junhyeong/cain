// [강의 밖] [자체 테스트 전용] 학생 폰 자동 시연 (R5CT221071T). 빌드 옵션: CAIN_SCRIPT=true CAIN_MIC=file (역할 기본 학생)
// 홈 → 장학금 문의 → 통화 요청 → 차례마다 [말하기 시작](가상 마이크가 대사 원문 음성을 흘려 넣음) → (7번 뒤 자동 종료) 요약
// → 신청서 → 사유 → PDF 미리보기 → 내용 수정(연락처) → 다시 생성 → 다운로드(공유 창)
// 담당자 폰과의 순서는 Firestore 상태(turn·revealed)가 화면에 반영되는 것(버튼 켜짐·양식 등장)을 기다려 맞춘다
import 'dart:convert';
import 'package:cain/main.dart' as app;
import 'package:cain/screens/call_screen.dart';
import 'package:cain/widgets/form_overlay_view.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'selftest_common.dart';

const _lines = 4; // 학생 통화 대사 수 (script.json 1·3·5·7번)

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('학생 폰 시연 전체', (tester) async {
    mark('START student');
    app.main();
    await waitUntil(tester, () => visible('Cain'), label: 'home');
    await Future<void>.delayed(const Duration(seconds: 2));
    // 장학금 문의 카드는 홈 화면 아래쪽: 보일 때까지 내린다
    final card = find.text('Scholarship inquiry (interpreted call)');
    await tester.scrollUntilVisible(card, 300,
        scrollable: find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first);
    await shot(tester, 'student_01_home');
    await tester.tap(card);
    await waitUntil(tester, () => buttonEnabled('Find the office'), label: 'inquiry');
    await tapButton(tester, 'Find the office');
    await waitUntil(tester, () => buttonEnabled('Start interpreted call'), label: 'lookup');
    await shot(tester, 'student_02_inquiry');
    await tapButton(tester, 'Start interpreted call');

    await waitUntil(tester, () => find.byType(CallScreen).evaluate().isNotEmpty, label: 'call screen');
    final callId = tester.widget<CallScreen>(find.byType(CallScreen)).callId;
    mark('CALL $callId');
    final formRef =
        FirebaseFirestore.instance.collection('calls').doc(callId).collection('form').doc('current');
    Future<void> dumpForm(String when) async {
      try {
        final d = (await formRef.get()).data() ?? const {};
        final f = (d['fields'] as Map?) ?? const {};
        String v(String k) => ((f[k] as Map?)?['value'] as String?) ?? '';
        mark('FS $when revealed=${d['revealed']} '
            '${jsonEncode({for (final k in ['eligibility', 'documents', 'deadline', 'submitMethod', 'reason', 'phone']) k: v(k)})}');
      } catch (e) {
        mark('FS $when read failed: $e');
      }
    }

    await waitUntil(tester, () => visible('Listening to find the documents you need…'), label: 'finding');
    await shot(tester, 'student_03_call_start');
    await dumpForm('call_start');

    for (var n = 1; n <= _lines; n++) {
      final ok = await waitUntil(tester, () => buttonEnabled('Start speaking'),
          label: 'student ready $n', timeout: const Duration(seconds: 150));
      if (!ok) break;
      await shot(tester, 'student_10_ready_$n');
      mark('SPEAK $n');
      await tapButton(tester, 'Start speaking');
      if (n == 1) {
        // 1번 대사: 장학금 이름이 들리면 '확인 중' → 확정되면 카드 → 0.6초 뒤 양식 → 프로필 6칸 타이핑
        if (await waitUntil(tester, () => find.textContaining('Checking ·').evaluate().isNotEmpty,
            label: 'checking', timeout: const Duration(seconds: 15))) {
          mark('CHECKING');
          await shot(tester, 'student_06_checking');
        }
        if (await waitUntil(tester, () => find.textContaining('Document found').evaluate().isNotEmpty,
            label: 'card', timeout: const Duration(seconds: 40))) {
          mark('CARD');
        }
        if (await waitUntil(tester, () => find.byType(FormOverlayView).evaluate().isNotEmpty,
            label: 'revealed', timeout: const Duration(seconds: 10))) {
          mark('REVEALED');
          await Future<void>.delayed(const Duration(milliseconds: 800));
          await shot(tester, 'student_04_revealed');
          await Future<void>.delayed(const Duration(seconds: 4)); // 프로필 6칸 타이핑
          await shot(tester, 'student_05_profile_typed');
        }
      } else {
        await Future<void>.delayed(const Duration(milliseconds: 3000)); // 가상 마이크 0.5초 무음 + 말하는 중
        await shot(tester, 'student_11_speaking_$n');
      }
      await waitUntil(tester, () => !visible('Done speaking'), label: 'student turn end $n', timeout: const Duration(seconds: 60));
      mark('TURNEND $n');
      await dumpForm('after_student_$n');
    }

    // 7번 대사 재생이 담당자 폰에서 끝나면 통화가 저절로 끝나 요약 화면
    await waitUntil(tester, () => buttonEnabled('Write the application'),
        label: 'summary', timeout: const Duration(seconds: 90));
    mark('SUMMARY');
    await dumpForm('call_end');
    await shot(tester, 'student_20_summary');
    await tapButton(tester, 'Write the application');

    await Future<void>.delayed(const Duration(seconds: 3));
    await shot(tester, 'student_21_formwork');
    await waitButtonScrolling(tester, 'Next: Review information', timeout: const Duration(seconds: 60));
    await shot(tester, 'student_21b_formwork_bottom');
    await tapButton(tester, 'Next: Review information');
    await waitTextScrolling(tester, '🎤 Listening', timeout: const Duration(seconds: 40));
    await Future<void>.delayed(const Duration(milliseconds: 3500));
    await shot(tester, 'student_22_reason_live');
    await waitButtonScrolling(tester, "That's right", timeout: const Duration(seconds: 60));
    await dumpForm('reason_draft');
    await shot(tester, 'student_23_reason_draft');
    await tapButton(tester, "That's right");

    await waitUntil(tester, () => visible('Review application') && buttonEnabled('Edit content'),
        label: 'pdf review', timeout: const Duration(seconds: 60));
    await Future<void>.delayed(const Duration(seconds: 4)); // PDF 그리기
    await dumpForm('review');
    await shot(tester, 'student_30_pdf_review');

    // 내용 수정: 연락처 한 칸 → 저장 → PDF 다시 생성
    await waitButtonScrolling(tester, 'Edit content');
    await tapButton(tester, 'Edit content');
    await waitUntil(tester, () => visible('Edit application'), label: 'edit screen');
    final phone = find.widgetWithText(TextFormField, 'Phone');
    await tester.ensureVisible(phone);
    await tester.enterText(phone, '010-1234-5678');
    await tester.pump();
    await shot(tester, 'student_31_edit');
    await waitButtonScrolling(tester, 'Save');
    await tapButton(tester, 'Save');
    await waitUntil(tester, () => visible('Review application') && buttonEnabled('Edit content'),
        label: 'pdf rebuilt', timeout: const Duration(seconds: 60));
    await Future<void>.delayed(const Duration(seconds: 4));
    await dumpForm('edited');
    await tester.scrollUntilVisible(find.text('Documents ready · Not submitted'), -300,
        scrollable: find.byType(Scrollable).first);
    await shot(tester, 'student_32_pdf_edited');

    // 다운로드(공유·열기) → 안드로이드 공유 창
    await waitButtonScrolling(tester, 'Download (share/open)');
    await tapButton(tester, 'Download (share/open)');
    await Future<void>.delayed(const Duration(seconds: 4));
    mark('SHOT student_33_share');
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    mark('DONE student');
  }, timeout: const Timeout(Duration(minutes: 20)));
}
