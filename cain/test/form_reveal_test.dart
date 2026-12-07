// ===== [구조] form_reveal_test.dart =====
// 역할: [흐름:요구사항분석 5] 서류 공개 시점 시험 (12/07 폰 B모드: 서류 카드·원본 양식이 통화 시작부터 보이던 문제)
//       - 통화 시작: 신청서 영역에 '서류를 찾는 중…'만, 카드·양식 숨김 (form/current revealed false)
//       - B(대본): 학생 1번 대사(revealsForm)가 확정되는 순간 양쪽 폰에 동시에 공개 (말하는 도중 중간 결과로는 공개 안 함)
//       - A(AI): 공지 + 확신도 0.7 이상일 때 공개 (mergeAnalysis 규칙)
//       - 양식이 나타난 뒤 인적사항(프로필) 칸이 타이핑으로 채워진다
//       - 7개 대사를 차례로 말하면 담당자 폰이 7번 재생을 마친 뒤에만 통화를 끝낸다 [흐름:통역통화 8]
// 계층: 테스트 (두 폰 CallViewModel 메모리 시험 + 통화 화면 위젯 시험)
// 누가 이 파일을 쓰나: flutter test test/form_reveal_test.dart
// 이 파일이 쓰는 것: ApiFormRepository.mergeAnalysis, ApplicationForm.revealed, CallViewModel(formRevealed·checkingNotice·analysis·startSpeaking·finishSpeaking),
//       CallScreen, FormOverlayView, NoticeCheckingRow, ScriptAnalysisRepository·ScriptTranslationRepository·LocalScriptRepository·scriptClosesCall,
//       kDemoStudent, call_segment_test.dart의 가짜(SegmentCalls·FakeStt·EchoTranslation·RecordVoice·IdleSpeech), test/support/mem_cloud.dart
// 관련 흐름: [흐름:요구사항분석 2] [흐름:요구사항분석 4] [흐름:요구사항분석 5] [흐름:시연대본 4] [흐름:통역통화 8]
// 관련 시험 문제: [시험:Q27] (서류가 화면에 나타나는 조건) [시험:Q26] (인적사항 6칸)
// 수업 개념: [수업:7장 Provider MVVM] (MultiProvider + Provider.value로 가짜 Repository 주입) [수업:8장 실시간통신] (Stream 구독) [강의 밖] (위젯 테스트 pump·runAsync)
import 'dart:async';
import 'dart:convert';
import 'package:cain/app_strings.dart';
import 'package:cain/models/analysis_result.dart';
import 'package:cain/models/application_form.dart';
import 'package:cain/repositories/api_form_repository.dart';
import 'package:cain/repositories/call_repository.dart';
import 'package:cain/repositories/form_repository.dart';
import 'package:cain/repositories/notice_repository.dart';
import 'package:cain/repositories/profile_repository.dart';
import 'package:cain/repositories/script_analysis_repository.dart';
import 'package:cain/repositories/script_repository.dart';
import 'package:cain/repositories/script_translation_repository.dart';
import 'package:cain/repositories/stt_repository.dart';
import 'package:cain/repositories/translation_repository.dart';
import 'package:cain/repositories/voice_repository.dart';
import 'package:cain/screens/call_screen.dart';
import 'package:cain/services/form_fill_service.dart';
import 'package:cain/viewmodels/call_view_model.dart';
import 'package:cain/widgets/form_overlay_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'call_segment_test.dart' as seg;
import 'support/mem_cloud.dart';

// 시연 대본 학생 1번 대사 (revealsForm: true — 이 문장이 확정되면 서류 공개)
const _line1 = "Hi, I'd like to apply for the International Student Academic Encouragement Scholarship. Am I eligible?";

// 원본 양식 이미지 대신 쓰는 1x1 PNG
final _png = Uint8List.fromList(base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII='));

/// 화면 시험용: 메모리 Firestore + 1x1 PNG 렌더러 (원본 양식 이미지 대신)
class _ScreenForms extends ApiFormRepository {
  final MemCloud cloud;
  _ScreenForms(this.cloud, {required super.analysis, required super.notices})
      : super(service: cloud, fill: FormFillService(renderer: (_) async => _png), glossary: EmptyGlossary());
  @override
  Stream<ApplicationForm> watchForm(String callId) => cloud.formChanges.stream;
  @override
  Stream<AnalysisResult> watchAnalysis(String callId) => cloud.analysisChanges.stream;
}

// 시험용 분석 결과: campusNotice를 찾았고 확신도만 바꿔 넣는다
AnalysisResult _result(double confidence) => AnalysisResult(
      intent: 'scholarship',
      noticeId: campusNotice.id,
      confidence: confidence,
      candidates: const [],
      fields: const {},
      intentChanged: false,
      notice: campusNotice,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // 시연 대본(script.json)을 모든 시험 전에 한 번 읽는다
  final scripts = LocalScriptRepository();
  setUpAll(() async => scripts.load());

  // A(AI) 공개 규칙: mergeAnalysis가 revealed를 넣는 조건 시험 모음
  group('공개 규칙 (mergeAnalysis)', () {
    const hidden = ApplicationForm(fields: {}, status: 'filling', revealed: false);
    // 공지가 있고 확신도 0.7 이상이면 revealed true를 넣는지
    test('공지 + 확신도 0.7 이상이면 revealed true', () {
      expect(ApiFormRepository.mergeAnalysis(hidden, _result(0.82), elapsed: 3)['revealed'], isTrue);
    });
    // 확신도 0.7 미만이거나 공지가 없으면 revealed를 넣지 않는지
    test('확신도 0.7 미만이거나 공지가 없으면 숨긴 채로', () {
      expect(ApiFormRepository.mergeAnalysis(hidden, _result(0.6), elapsed: 3).containsKey('revealed'), isFalse);
      const none = AnalysisResult(
          intent: '', noticeId: null, confidence: 0.9, candidates: [], fields: {}, intentChanged: false);
      expect(ApiFormRepository.mergeAnalysis(hidden, none, elapsed: 3).containsKey('revealed'), isFalse);
    });
    // 이미 공개된 신청서에는 revealed를 다시 쓰지 않는지
    test('이미 공개된 신청서는 다시 쓰지 않는다', () {
      const shown = ApplicationForm(fields: {}, status: 'filling', revealed: true);
      expect(ApiFormRepository.mergeAnalysis(shown, _result(0.9), elapsed: 3).containsKey('revealed'), isFalse);
    });
    // revealed 키가 없는 이전 통화 문서는 공개된 것으로(true) 읽는지
    test('문서에 revealed가 없으면(이전 통화) 공개된 것으로 읽는다', () {
      expect(ApplicationForm.fromJson(const {'fields': <String, dynamic>{}}).revealed, isTrue);
      expect(ApplicationForm.fromJson(const {'fields': <String, dynamic>{}, 'revealed': false}).revealed, isFalse);
    });
  });

  // B(대본) 모드 두 폰(학생·담당자 CallViewModel)이 같은 메모리 Firestore를 쓰는 시험 모음
  group('두 폰: B 대본 모드 공개 시점', () {
    late seg.SegmentCalls calls;
    late seg.FakeStt studentStt;
    late seg.FakeStt staffStt;
    late MemCloud cloud;
    late CallViewModel student;
    late CallViewModel staff;

    // 비동기 작업이 끝나도록 pump를 n번 한다
    Future<void> settle(WidgetTester tester, [int n = 40]) async {
      for (var i = 0; i < n; i++) {
        await tester.pump();
      }
    }

    // 두 폰 연결: 가짜 저장소·받아쓰기를 만들고 두 CallViewModel을 start, 통화 시작(initFromProfile) 상태로 만든다
    Future<void> connect(WidgetTester tester) async {
      calls = _EndCalls();
      studentStt = seg.FakeStt();
      staffStt = seg.FakeStt();
      cloud = MemCloud();
      final forms = MemFormRepository(cloud,
          analysis: ScriptAnalysisRepository(script: scripts), notices: ListNotices(const []));
      final translation = ScriptTranslationRepository(script: scripts, fallback: seg.EchoTranslation());
      CallViewModel make(String role, seg.FakeStt stt) => CallViewModel(
            callRepo: calls,
            translation: translation,
            voice: seg.RecordVoice(),
            formRepo: forms,
            callId: 'call',
            role: role,
            locale: role == 'student' ? 'en' : 'ko',
            speech: seg.IdleSpeech(),
            stt: stt,
            aiForm: true,
            notices: ListNotices(const [campusNotice]), // 장학금 이름이 들리면 '확인 중'
            // [흐름:통역통화 8] 담당자 폰: 학생 마지막 대사(7번) 재생 뒤 자동 종료 (call_screen과 같은 연결)
            closesCall: role == 'staff' ? (text) => scriptClosesCall(scripts, text) : null,
          );
      student = make('student', studentStt)..start();
      staff = make('staff', staffStt)..start();
      await forms.initFromProfile('call', kDemoStudent); // 통화 시작: 프로필 6칸 + revealed false
      calls.messages.add([]);
      calls.emitRoom();
      await settle(tester);
    }

    // 두 ViewModel dispose 뒤 Stream들을 닫는다
    Future<void> close(WidgetTester tester) async {
      student.dispose();
      staff.dispose();
      await calls.rooms.close();
      await calls.messages.close();
      await settle(tester);
      await cloud.close();
    }

    // 공개 전에는 양쪽 숨김, 1번 대사 중간 결과에도 숨김('확인 중'만), 확정되는 순간 양쪽 폰 공개
    testWidgets('공개 전에는 양쪽 다 숨김, 1번 대사를 말하는 도중에도 숨김, 확정되는 순간 양쪽 공개', (tester) async {
      await connect(tester);
      expect(cloud.currentForm!.revealed, isFalse);
      expect(student.formRevealed, isFalse);
      expect(staff.formRevealed, isFalse);
      // 프로필 6칸은 문서에는 이미 있다 (화면에는 공개 후 타이핑으로 나타난다)
      expect(cloud.currentForm!.fields['name']?.source, 'profile');

      await student.startSpeaking();
      await settle(tester);
      final words = _line1.split(' ');
      for (var i = 1; i < words.length; i++) {
        studentStt.interim(words.take(i).join(' ')); // 중간 결과로는 공개하지 않는다
      }
      await settle(tester);
      expect(student.formRevealed, isFalse);
      expect(staff.formRevealed, isFalse);
      expect(student.analysis?.notice, isNull);
      // 장학금 이름이 들린 순간부터 말하는 사람 화면에 '확인 중' (공개 전)
      expect(student.checkingNotice, 'International Student Academic Encouragement Scholarship');
      expect(staff.checkingNotice, isNull);

      studentStt.say(_line1); // 확정
      await settle(tester, 60);
      expect(cloud.currentForm!.revealed, isTrue);
      expect(student.formRevealed, isTrue);
      expect(staff.formRevealed, isTrue);
      expect(student.analysis?.notice?.id, 'scholarship_intl_academic_2026');
      expect(staff.analysis?.notice?.id, 'scholarship_intl_academic_2026');
      expect(student.checkingNotice, isNull); // 공개되면 카드·양식으로 바뀐다
      await close(tester);
    });

    // 대본 7개 대사를 차례로 말하면 담당자 폰이 7번 재생을 마친 뒤에만 end를 한 번 부르는지
    testWidgets('7개 대사를 차례로 말하면 담당자 폰이 7번 재생을 마친 뒤에만 통화를 끝낸다', (tester) async {
      await connect(tester);
      final ends = calls as _EndCalls;
      for (final line in (await scripts.load()).lines) {
        final speaker = line.speaker == 'student' ? student : staff;
        final stt = line.speaker == 'student' ? studentStt : staffStt;
        expect(speaker.state, CallState.ready, reason: '${line.id} 차례');
        expect(ends.ends, 0, reason: '${line.id} 전에는 끝나지 않는다');
        await speaker.startSpeaking();
        await settle(tester);
        stt.say(line.original);
        await settle(tester);
        unawaited(speaker.finishSpeaking());
        await settle(tester, 60);
      }
      expect(ends.ends, 1); // 담당자 폰이 7번 번역 음성을 다 들려준 뒤 한 번
      expect(staff.messages.last.translated, '알겠습니다. 정말 감사합니다!');
      await close(tester);
    });

    // 대본에 없는 말만 하면 서류를 공개하지 않는지
    testWidgets('대본에 없는 말만 하면 공개하지 않는다', (tester) async {
      await connect(tester);
      await student.startSpeaking();
      await settle(tester);
      studentStt.say('Hello, can you hear me?');
      await settle(tester, 60);
      expect(student.formRevealed, isFalse);
      expect(staff.formRevealed, isFalse);
      await close(tester);
    });
  });

  // 실제 CallScreen 위젯으로 공개 전·후 화면을 보는 시험
  group('통화 화면', () {
    setUp(() => rootBundle.clear());

    // 원본 양식 오버레이가 다 그려졌는지('추가 정보' 줄이 보이는지)
    bool overlayReady() =>
        find.text('Additional info').evaluate().isNotEmpty || find.text('추가 정보').evaluate().isNotEmpty;

    // 공개 전: '서류 찾는 중'만 / 공개 후: 카드 → 양식이 나타나고 프로필 칸이 한 글자씩 타이핑되는지
    testWidgets('공개 전: 서류 찾는 중만 / 공개 후: 양식이 나타나고 프로필 칸이 타이핑으로 채워진다', (tester) async {
      final calls = seg.SegmentCalls();
      final stt = seg.FakeStt();
      final cloud = MemCloud();
      final forms = _ScreenForms(cloud,
          analysis: ScriptAnalysisRepository(script: scripts), notices: ListNotices(const []));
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
      await forms.initFromProfile('call', kDemoStudent);
      calls.emitRoom();
      calls.messages.add(const []);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // 공개 전: 한 줄 + 작은 진행 표시만, 양식·카드·프로필 값 없음
      expect(find.text('Listening to find the documents you need…'), findsOneWidget);
      expect(find.byType(FormOverlayView), findsNothing);
      expect(find.textContaining('Found'), findsNothing);
      expect(find.text(kDemoStudent.name), findsNothing);

      // 서류 찾음 (분석이 저장한 것과 같은 값)
      await cloud.setAnalysis('call', _result(0.82).toJson());
      await cloud.updateForm('call', {'revealed': true});
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700)); // 카드 → 0.6초 뒤 양식
      expect(find.byType(FormOverlayView), findsOneWidget);
      await tester.runAsync(() async {
        for (var i = 0; i < 200 && !overlayReady(); i++) {
          await Future<void>.delayed(const Duration(milliseconds: 20));
          await tester.pump();
        }
      });
      expect(overlayReady(), isTrue, reason: 'overlay loaded');
      // 양식이 막 나타난 순간: 프로필 값은 아직 다 보이지 않는다 (한 글자씩 타이핑)
      expect(find.text(kDemoStudent.name), findsNothing);
      await tester.pump(const Duration(seconds: 10)); // 35ms/글자 × 6칸
      expect(find.text(kDemoStudent.name), findsWidgets);
      expect(find.text('Listening to find the documents you need…'), findsNothing);

      await tester.pumpWidget(const SizedBox()); // 화면 닫기 → ViewModel dispose
      await tester.pump(const Duration(seconds: 4));
      await cloud.close();
    });
  });

  // NoticeCheckingRow가 들린 장학금 이름을 '🔎 Checking · 이름'으로 보여 주는지
  testWidgets("'확인 중' 점선 상자: 들린 장학금 이름을 보여 준다 (공개 전 신청서 영역)", (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
            body: NoticeCheckingRow(
                title: 'International Student Academic Encouragement Scholarship', strings: AppStrings('en')))));
    expect(find.text('🔎 Checking · International Student Academic Encouragement Scholarship'), findsOneWidget);
  });
}

/// 종료 호출 횟수를 세는 가짜 통화 저장소
class _EndCalls extends seg.SegmentCalls {
  int ends = 0;
  @override
  Future<void> end(String callId) async => ends++;
}
