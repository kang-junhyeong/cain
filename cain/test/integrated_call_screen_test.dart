// ===== [구조] integrated_call_screen_test.dart =====
// 역할: 3단계: 통화와 신청서를 한 화면에 (학생·담당자 폰 모두) 시험
//       - 버튼을 누르지 않아도 원본 양식 오버레이가 통화 화면에 보인다
//       - 내가 말하는 중간 결과가 자막(▌)으로 바로 보인다, 상단 '말하는 중/듣는 중'
//       - 오버레이: 새 값은 한 글자씩 타이핑, liveValues(임시 값)는 점선
// 계층: 테스트 (위젯 시험)
// 누가 이 파일을 쓰나: flutter test test/integrated_call_screen_test.dart
// 이 파일이 쓰는 것: CallScreen (lib/screens/call_screen.dart), FormOverlayView (lib/widgets/form_overlay_view.dart),
//       DemoFormRepository, FormFillService(renderer 주입), ApplicationForm·FormFieldValue·kProfileFieldKeys, AppStrings,
//       call_segment_test.dart의 가짜(SegmentCalls·FakeStt·EchoTranslation·RecordVoice), test/support/mem_cloud.dart(MemCloud·ListNotices·campusNotice)
// 관련 흐름: [흐름:통역통화 5] [흐름:요구사항분석 0] [흐름:신청서작성 1]
// 관련 시험 문제: [시험:Q16] (말하기 버튼) [시험:Q17] (말하는 중 자막 currentText) [시험:Q30] ('확인 중' 칸)
// 수업 개념: [수업:7장 Provider MVVM] (MultiProvider + Provider.value) [수업:3장 레이아웃] [강의 밖] (위젯 테스트 pump·runAsync)
import 'dart:convert';
import 'package:cain/app_strings.dart';
import 'package:cain/models/analysis_result.dart';
import 'package:cain/models/application_form.dart';
import 'package:cain/repositories/call_repository.dart';
import 'package:cain/repositories/demo_form_repository.dart';
import 'package:cain/repositories/form_repository.dart';
import 'package:cain/repositories/notice_repository.dart';
import 'package:cain/repositories/stt_repository.dart';
import 'package:cain/repositories/translation_repository.dart';
import 'package:cain/repositories/voice_repository.dart';
import 'package:cain/screens/call_screen.dart';
import 'package:cain/services/form_fill_service.dart';
import 'package:cain/widgets/form_overlay_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'call_segment_test.dart' as seg;
import 'support/mem_cloud.dart';

// 원본 양식 이미지 대신 쓰는 1x1 PNG
final _png = Uint8List.fromList(base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII='));

/// 메모리 Firestore + 가짜 렌더러 (원본 양식 이미지 대신 1x1 PNG)
class ScreenForms extends DemoFormRepository {
  final MemCloud cloud;
  ScreenForms(this.cloud) : super(service: cloud, fill: FormFillService(renderer: (_) async => _png));
  @override
  Stream<ApplicationForm> watchForm(String callId) => cloud.formChanges.stream;
  @override
  Stream<AnalysisResult> watchAnalysis(String callId) => cloud.analysisChanges.stream;
}

// 시험용 신청서 만들기: 프로필 키는 source 'profile', 나머지는 'call'
ApplicationForm _form(Map<String, String> values, {Map<String, double> confidence = const {}}) => ApplicationForm(
      status: 'filling',
      fields: {
        for (final e in values.entries)
          e.key: FormFieldValue(
              label: e.key,
              value: e.value,
              source: kProfileFieldKeys.contains(e.key) ? 'profile' : 'call',
              confidence: confidence[e.key]),
      },
    );

/// rootBundle(form_map.json) 읽기는 실제 비동기라 runAsync 안에서 조건이 맞을 때까지 기다린다
Future<void> _waitFor(WidgetTester tester, bool Function() done) async {
  await tester.runAsync(() async {
    for (var i = 0; i < 200 && !done(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await tester.pump();
    }
  });
}

// 원본 양식 오버레이가 다 그려졌는지('추가 정보' 줄이 보이는지)
bool _overlayReady() => find.text('Additional info').evaluate().isNotEmpty || find.text('추가 정보').evaluate().isNotEmpty;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // rootBundle이 앞 시험(가짜 시간 영역)에서 만든 Future를 캐시하면 다음 시험에서 완료 알림이 오지 않는다 → 매번 비운다
  setUp(() => rootBundle.clear());

  // 처음 값은 바로 보이고, 새로 들어온 값은 35ms마다 한 글자씩 타이핑된 뒤 전체 값이 보이는지
  testWidgets('오버레이: 새 값은 한 글자씩 타이핑되고(35ms/글자), 다 친 뒤 전체 값', (tester) async {
    final repo = ScreenForms(MemCloud());
    Widget app(ApplicationForm form) => Provider<FormRepository>.value(
          value: repo,
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: FormOverlayView(form: form, strings: const AppStrings('ko'), showEnglishLabels: false),
              ),
            ),
          ),
        );
    await tester.pumpWidget(app(_form({'name': 'Minh Tran'})));
    await _waitFor(tester, _overlayReady);
    expect(_overlayReady(), isTrue, reason: 'overlay loaded');
    expect(find.text('Minh Tran'), findsWidgets); // 처음 받은 프로필 값은 바로 보인다

    await tester.pumpWidget(app(_form({'name': 'Minh Tran', 'deadline': '12/11 17:00'})));
    await tester.pump(const Duration(milliseconds: 35 * 3 + 5));
    // 추가 정보 줄: "마감: 12/1" 처럼 앞부분만
    final partial = find.textContaining('12/11 17:00');
    expect(partial, findsNothing);
    expect(find.textContaining(': 12'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 35 * 12));
    expect(find.textContaining('12/11 17:00'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3)); // 강조 타이머 정리
  });

  // liveValues(말하는 중 임시 값)가 점선(CustomPaint) 칸으로 보이고, 학생 화면에 영어 라벨이 함께 보이는지
  testWidgets('오버레이: liveValues(말하는 중 사유)는 점선으로, 이어서 늘어나면 이어서 친다', (tester) async {
    final repo = ScreenForms(MemCloud());
    Widget app(Map<String, String> live) => Provider<FormRepository>.value(
          value: repo,
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: FormOverlayView(
                  form: _form({'name': 'Minh Tran'}),
                  strings: const AppStrings('en'),
                  showEnglishLabels: true,
                  liveValues: live,
                  typingInterval: Duration.zero, // 이 시험은 점선·영어 라벨만 본다
                ),
              ),
            ),
          ),
        );
    await tester.pumpWidget(app(const {}));
    await _waitFor(tester, _overlayReady);
    expect(_overlayReady(), isTrue, reason: 'overlay loaded');
    await tester.pumpWidget(app(const {'reason': 'I would like to receive'}));
    await tester.pump();
    expect(find.text('I would like to receive'), findsOneWidget);
    // 점선(CustomPaint painter)이 사유 칸에 있다
    final dashed = find.ancestor(of: find.text('I would like to receive'), matching: find.byWidgetPredicate((w) => w is CustomPaint && w.painter != null));
    expect(dashed, findsWidgets);
    // 학생 화면: 한국어 라벨 아래 영어 라벨
    expect(find.text('Reason'), findsOneWidget);
    expect(find.text('Name'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
  });

  // 통화 화면에 버튼 없이 양식이 보이고, [Start speaking] 뒤 중간 결과가 자막(▌)으로 바로 나오는지
  testWidgets('통화 화면: 양식이 버튼 없이 항상 보이고, 말하는 중간 결과가 자막(▌)으로 바로 나온다', (tester) async {
    final calls = seg.SegmentCalls();
    final stt = seg.FakeStt();
    final cloud = MemCloud();
    final forms = ScreenForms(cloud);
    await tester.pumpWidget(MultiProvider(
      providers: [
        Provider<CallRepository>.value(value: calls),
        Provider<TranslationRepository>.value(value: seg.EchoTranslation()),
        Provider<VoiceRepository>.value(value: seg.RecordVoice()),
        Provider<FormRepository>.value(value: forms),
        Provider<SttRepository>.value(value: stt),
        Provider<NoticeRepository>.value(value: ListNotices(const [campusNotice])),
      ],
      child: const MaterialApp(home: CallScreen(callId: 'call', role: 'student')),
    ));
    // 통화 시작 순간 프로필 6칸 (initFromProfile과 같은 값)
    await cloud.setForm('call', {
      'status': 'filling',
      'fields': {
        for (final e in {
          'name': 'Minh Tran',
          'studentId': '2026000001',
          'department': '컴퓨터공학부',
          'grade': '2학년',
          'phone': '010-0000-0000',
          'email': 'student@example.com',
        }.entries)
          e.key: FormFieldValue(label: e.key, value: e.value, source: 'profile').toJson(),
      },
    });
    calls.emitRoom();
    calls.messages.add(const []);
    await tester.pump();
    await _waitFor(tester, _overlayReady);
    expect(_overlayReady(), isTrue, reason: 'overlay loaded');

    // 버튼을 누르지 않아도 오버레이가 화면에 있다
    expect(find.byType(FormOverlayView), findsOneWidget);
    expect(find.textContaining('From your profile'), findsWidgets);
    expect(find.text('Minh Tran'), findsWidgets);

    // 내 차례 → [Start speaking]
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.text('Start speaking'));
    await tester.pump();
    expect(find.text('🎤 Speaking'), findsWidgets);
    // 중간 결과가 문장 끝을 기다리지 않고 바로 자막으로
    stt.interim("Hi, I'd like");
    await tester.pump();
    expect(find.text("Hi, I'd like ▌"), findsOneWidget);
    stt.interim("Hi, I'd like to apply for the");
    await tester.pump();
    expect(find.text("Hi, I'd like to apply for the ▌"), findsOneWidget);

    await tester.pumpWidget(const SizedBox()); // 화면 닫기 → ViewModel dispose
    await tester.pump(const Duration(seconds: 4));
    await cloud.close();
  });
}
