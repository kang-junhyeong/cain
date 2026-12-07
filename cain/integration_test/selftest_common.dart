// [강의 밖] [자체 테스트 전용] 실제 폰 두 대 자동 시연의 공용 도우미 (학생·담당자 integration_test가 같이 쓴다)
// - mark: logcat에 [SELFTEST] 표시 → PC의 tool/selftest/run_selftest.sh가 보고 화면을 캡처하거나 진행을 판단한다
// - shot: 캡처 요청 후 1.5초 기다림(그동안 PC가 adb screencap) + 화면 글자에서 오류 문구 검사
// - waitUntil: 조건이 맞을 때까지 실제 시간으로 기다린다 (두 폰의 순서는 Firestore 상태가 화면에 반영되는 것으로 맞춘다)
// 실행: flutter build apk --debug -t integration_test/<역할>_selftest_test.dart … (run_selftest.sh가 한 대씩 빌드·설치)
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

// ignore: avoid_print
void mark(String message) => print('[SELFTEST] $message');

/// 화면에 보이는 모든 글자 (Text·RichText)
List<String> screenTexts() {
  final out = <String>[];
  for (final e in find.byType(RichText).evaluate()) {
    out.add((e.widget as RichText).text.toPlainText());
  }
  return out;
}

/// 오류로 볼 글자: 예외·스택트레이스·실패 문구 (AppStrings의 오류 문구는 '못했어요/Could not/failed' 형태)
final _errorPattern = RegExp(
    r'Exception|Error|error|Stack|#0 |failed|Failed|Could not|could not|못했어요|실패|오류|다시 시도|Try again|Retry',
    caseSensitive: true);

Future<void> shot(WidgetTester tester, String name) async {
  await tester.pump();
  mark('SHOT $name');
  final bad = screenTexts().where(_errorPattern.hasMatch).toList();
  for (final b in bad) {
    mark('ERRTEXT $name ${b.replaceAll('\n', ' ')}');
  }
  await Future<void>.delayed(const Duration(milliseconds: 1500));
}

Future<bool> waitUntil(WidgetTester tester, bool Function() done,
    {required String label, Duration timeout = const Duration(seconds: 90)}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await tester.pump();
    if (done()) return true;
    await Future<void>.delayed(const Duration(milliseconds: 200));
  }
  mark('TIMEOUT $label');
  return false;
}

/// 글자 label이 있는 버튼 (FilledButton.icon 같은 하위 클래스 포함)
Finder buttonWith(String label) => find.ancestor(
    of: find.text(label), matching: find.byWidgetPredicate((w) => w is ButtonStyleButton));

bool buttonEnabled(String label) {
  final f = buttonWith(label);
  if (f.evaluate().isEmpty) return false;
  return f.evaluate().any((e) => (e.widget as ButtonStyleButton).onPressed != null);
}

bool visible(String text) => find.text(text).evaluate().isNotEmpty;

Future<void> tapButton(WidgetTester tester, String label) async {
  await tester.tap(buttonWith(label).first, warnIfMissed: false);
  await tester.pump();
}

/// 버튼이 켜질 때까지 기다리며 화면을 아래로 내린다 (ListView는 화면 밖 위젯을 만들지 않아 찾을 수 없다)
Future<bool> waitButtonScrolling(WidgetTester tester, String label,
    {Duration timeout = const Duration(seconds: 90)}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await tester.pump();
    if (buttonEnabled(label)) {
      await tester.ensureVisible(buttonWith(label).first);
      await tester.pump(const Duration(milliseconds: 300));
      return true;
    }
    try {
      await tester.scrollUntilVisible(find.text(label), 400,
          scrollable: find.byType(Scrollable).first, maxScrolls: 10);
    } catch (_) {
      // 아직 안 만들어짐(단계 진행 중): 잠시 뒤 다시
    }
    await Future<void>.delayed(const Duration(milliseconds: 400));
  }
  mark('TIMEOUT button $label');
  return false;
}

/// 화면에 글자가 나올 때까지 기다리며 내린다
Future<bool> waitTextScrolling(WidgetTester tester, String text,
    {Duration timeout = const Duration(seconds: 60)}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await tester.pump();
    if (visible(text)) {
      await tester.ensureVisible(find.text(text).first);
      await tester.pump();
      return true;
    }
    try {
      await tester.scrollUntilVisible(find.text(text), 400,
          scrollable: find.byType(Scrollable).first, maxScrolls: 10);
    } catch (_) {}
    await Future<void>.delayed(const Duration(milliseconds: 300));
  }
  mark('TIMEOUT text $text');
  return false;
}
