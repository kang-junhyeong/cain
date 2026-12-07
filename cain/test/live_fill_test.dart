// ===== [구조] live_fill_test.dart =====
// 역할: 4단계: 실제로 말한 내용만, 말하는 도중에 작성 (두 폰 메모리 시험, CAIN_STT=live 경로)
//       - 중간 결과는 바로 자막으로, 자막은 실제 받아쓰기 그대로 (대본 문장으로 바꾸지 않음)
//       - B(대본): 중간 결과가 대사와 50% 이상 겹치는 순간 '확인 중' 칸 → 확정 문장이 오면 확정
//       - 말하지 않은 대사의 칸은 비어 있다, 끝까지 다른 말을 하면 미리 보기 값은 지워진다
//       - 양쪽 폰(form/current 구독)에 같은 칸
//       - A(AI): 중간 결과 키워드 규칙 → AI 결과가 덮어씀, 근거 없는 값은 쓰지 않음
// 계층: 테스트 (두 폰 CallViewModel·FormRepository 메모리 시험)
// 누가 이 파일을 쓰나: flutter test test/live_fill_test.dart
// 이 파일이 쓰는 것: matchPartialScript·LocalScriptRepository (lib/repositories/script_repository.dart), ScriptAnalysisRepository, ScriptTranslationRepository,
//       CallViewModel(startSpeaking·finishSpeaking·currentText·messages·textFor·form), ApiFormRepository(previewFromSpeech·analyzeConversation·mergeAnalysis),
//       DemoAnalysisRepository.keywordFields, kDemoStudent, kCallFieldKeys·kProfileFieldKeys, call_segment_test.dart의 가짜, test/support/mem_cloud.dart
// 관련 흐름: [흐름:요구사항분석 0] [흐름:요구사항분석 3] [흐름:요구사항분석 4] [흐름:시연대본 2] [흐름:시연대본 4] [흐름:통역통화 5]
// 관련 시험 문제: [시험:Q17] (말하는 중 자막 currentText) [시험:Q28] (대화로 칸이 채워지는 과정) [시험:Q30] ('확인 중' 칸) [시험:Q47] (B모드 대본 매칭)
// 수업 개념: [수업:7장 Provider MVVM] [수업:8장 실시간통신] (form/current 구독을 Stream으로 흉내) [시연 고정] (대본 모드)
import 'dart:async';
import 'package:cain/models/analysis_result.dart';
import 'package:cain/models/application_form.dart';
import 'package:cain/models/call_message.dart';
import 'package:cain/models/demo_script.dart';
import 'package:cain/repositories/api_form_repository.dart';
import 'package:cain/repositories/demo_analysis_repository.dart';
import 'package:cain/repositories/profile_repository.dart';
import 'package:cain/repositories/script_analysis_repository.dart';
import 'package:cain/repositories/script_repository.dart';
import 'package:cain/repositories/script_translation_repository.dart';
import 'package:cain/viewmodels/call_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'call_segment_test.dart' as seg;
import 'support/mem_cloud.dart';

/// AI 분석 자리: 정해 둔 결과를 돌려주고, 미리 보기는 키워드 규칙 (ApiAnalysisRepository와 같은 규칙)
class FixedAnalysis extends FailingAnalysis {
  final AnalysisResult result;
  FixedAnalysis(this.result) : super(StateError('unused'));
  @override
  Future<AnalysisResult> analyze({
    required messages,
    required candidates,
    required form,
    required glossary,
    String? currentNoticeId,
  }) async =>
      result;
  @override
  Future<Map<String, String>> previewFields({required String speaker, required String text}) async =>
      DemoAnalysisRepository.keywordFields(speaker, text, null); // ApiAnalysisRepository.previewFields와 같은 규칙
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // 시연 대본(script.json) 저장소와, 모든 시험 전에 한 번 읽어 둔 대본
  final scripts = LocalScriptRepository();
  late DemoScript script;
  setUpAll(() async => script = await scripts.load()); // 실제 비동기에서 한 번 읽어 캐시

  // 말하는 도중 미리 보기용 대본 부분 매칭(matchPartialScript, 기준 50%) 시험 모음
  group('대본 부분 매칭 (matchPartialScript)', () {
    // 대사의 절반 미만은 고르지 않고 절반 이상이면 그 대사, 다른 화자·대본 밖 말은 고르지 않는지
    test('대사의 절반 미만은 고르지 않고, 절반 이상이면 그 대사', () {
      expect(matchPartialScript(script, '네 외국인', speaker: 'staff'), isNull);
      final unit = matchPartialScript(script, '네 외국인 학부생이면 신청할 수 있습니다 최종', speaker: 'staff');
      expect(unit?.line.id, 'l2_staff_eligibility');
      // 다른 화자의 대사, 대본에 없는 말은 고르지 않는다
      expect(matchPartialScript(script, '네 외국인 학부생이면 신청할 수 있습니다 최종', speaker: 'student'), isNull);
      expect(matchPartialScript(script, '오늘 점심 메뉴는 무엇인가요 학식은 맛있나요', speaker: 'staff'), isNull);
    });

    // 문장이 2개인 대사는 첫 문장만으로도 그 대사를 고르는지
    test('문장이 2개인 대사는 첫 문장만으로도 고른다 (Live가 문장을 나눠 보내는 경우)', () {
      final unit = matchPartialScript(script, '신청서 외에 재학증명서와 성적증명서가 필요합니다', speaker: 'staff');
      expect(unit?.line.id, 'l4_staff_documents');
    });
  });

  // B(대본) 모드 두 폰이 같은 메모리 Firestore를 쓰며 실제 발화로 칸을 채우는 시험 모음
  group('두 폰: 실제 발화 기반 칸 채우기 (B 대본 모드)', () {
    late seg.SegmentCalls calls;
    late seg.FakeStt studentStt;
    late seg.FakeStt staffStt;
    late MemCloud cloud;
    late CallViewModel student;
    late CallViewModel staff;

    // 비동기 작업이 끝나도록 pump를 n번 한다
    Future<void> settle(WidgetTester tester, [int n = 30]) async {
      for (var i = 0; i < n; i++) {
        await tester.pump();
      }
    }

    // 두 폰 연결: 가짜 저장소·받아쓰기를 만들고 두 CallViewModel을 start, 통화 시작(initFromProfile) 상태로 만든다
    Future<void> connect(WidgetTester tester) async {
      calls = seg.SegmentCalls();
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
          );
      student = make('student', studentStt)..start();
      staff = make('staff', staffStt)..start();
      await forms.initFromProfile('call', kDemoStudent); // 통화 시작: 프로필 6칸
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

    // 대화로 채우는 칸(kCallFieldKeys) 중 값이 있는 것만 Map으로 모은다
    Map<String, String> callFields(ApplicationForm? f) => {
          for (final k in kCallFieldKeys)
            if ((f?.fields[k]?.value ?? '').isNotEmpty) k: f!.fields[k]!.value,
        };

    // 자막은 실제 받아쓰기 그대로 바로 보이고, 상대 폰에는 겹치는 대사의 번역문, 학생 대사로는 칸이 안 채워지는지
    testWidgets('자막은 실제 받아쓰기 그대로, 중간 결과가 바로 보이고, 대본은 번역에만 쓴다', (tester) async {
      await connect(tester);
      await student.startSpeaking();
      await settle(tester);
      // 대본과 조금 다르게 말한다 (받아쓰기 차이)
      studentStt.interim('Hi I want to apply');
      await tester.pump();
      expect(student.currentText, 'Hi I want to apply'); // 문장 끝을 기다리지 않고 바로
      const said = 'Hi, I want to apply for the International Student Academic Encouragement Scholarship. Can I?';
      studentStt.say(said);
      await settle(tester);
      unawaited(student.finishSpeaking());
      await settle(tester);
      // 내 화면: 실제로 말한 문장 (대본 문장으로 바뀌지 않음)
      final mine = student.messages.where((m) => m.speaker == 'student').map(student.textFor).join(' ');
      expect(mine, contains('Hi, I want to apply for the International Student Academic Encouragement Scholarship. Can I?'));
      expect(mine, isNot(contains("I'd like to apply")));
      // 상대 화면: 실제 문장이 대사와 겹치므로 그 대사의 번역문
      final theirs = staff.messages.where((m) => m.speaker == 'student').map(staff.textFor).join(' ');
      expect(theirs, '안녕하세요, 외국인 유학생 학업장려장학금을 신청하고 싶어요. 제가 신청할 수 있나요?'); // 대사 전체 번역
      // 학생 대사로는 칸이 채워지지 않는다 (인적사항은 프로필)
      expect(callFields(cloud.currentForm), isEmpty);
      expect(cloud.currentForm!.fields['grade']?.source, 'profile');
      await close(tester);
    });

    // 50% 겹치는 순간 '확인 중'(점선) → 확정 문장에 확정, 다른 말로 끝나면 미리 보기 삭제, 양쪽 폰 같은 칸인지
    testWidgets('50% 겹치는 순간 확인 중 → 확정, 말하지 않은 대사 칸은 비어 있음, 양쪽 폰 같은 칸', (tester) async {
      await connect(tester);
      // 학생 첫 대사 → 차례가 담당자에게
      await student.startSpeaking();
      await settle(tester);
      studentStt.say("Hi, I'd like to apply for the International Student Academic Encouragement Scholarship. Am I eligible?");
      await settle(tester);
      unawaited(student.finishSpeaking());
      await settle(tester);
      expect(staff.state, CallState.ready);

      await staff.startSpeaking();
      await settle(tester);
      // 아직 절반 미만 → 칸 없음
      staffStt.interim('네 외국인');
      await settle(tester);
      expect(callFields(cloud.currentForm), isEmpty);
      // 절반 이상 → 신청 자격 칸이 '확인 중'으로 (담당자가 말하는 도중)
      staffStt.interim('네 외국인 학부생이면 신청할 수 있습니다 최종');
      await settle(tester);
      final preview = cloud.currentForm!.fields['eligibility']!;
      expect(preview.value, '외국인 학부생 신청 가능(서류 심사로 최종 선발)');
      expect(preview.provisional, isTrue);
      expect(preview.checking, isTrue); // 점선
      // 양쪽 폰 모두 같은 값을 받았다 (form/current 구독)
      expect(student.form?.fields['eligibility']?.value, preview.value);
      expect(staff.form?.fields['eligibility']?.value, preview.value);

      // 확정 문장 → 확정 (근거 = 실제 발화 id, 점선 아님)
      staffStt.say('네, 외국인 학부생이면 신청할 수 있습니다. 최종 선발은 서류 심사로 결정됩니다.');
      await settle(tester, 60);
      final confirmed = cloud.currentForm!.fields['eligibility']!;
      expect(confirmed.provisional, isFalse);
      expect(confirmed.checking, isFalse);
      expect(confirmed.messageId, startsWith('staff_'));
      expect(student.form?.fields['eligibility']?.checking, isFalse);
      expect(staff.form?.fields['eligibility']?.checking, isFalse);

      // 서류 대사를 절반 넘게 말하다가 끝까지 다른 말을 함 → 미리 보기 값은 지워진다
      staffStt.interim('신청서 외에 재학증명서와 성적증명서가 필요합니다');
      await settle(tester);
      expect(cloud.currentForm!.fields['documents']?.provisional, isTrue);
      staffStt.say('아 잠시만요, 다시 확인해 보고 말씀드릴게요.');
      await settle(tester, 60);
      expect(cloud.currentForm!.fields['documents']?.value, '');

      // 말하지 않은 대사(서류·마감·제출 방법)의 칸은 비어 있다. 인적사항은 그대로
      expect(callFields(cloud.currentForm), {'eligibility': '외국인 학부생 신청 가능(서류 심사로 최종 선발)'});
      expect(callFields(student.form), callFields(staff.form));
      for (final k in kProfileFieldKeys) {
        expect(cloud.currentForm!.fields[k]?.source, 'profile', reason: k);
      }
      await close(tester);
    });
  });

  // A(AI) 모드: 중간 결과 키워드 규칙 → AI 결과 덮어쓰기 시험 모음
  group('A(AI) 모드: 중간 결과 키워드 규칙 → AI 결과', () {
    // previewFromSpeech가 '확인 중' 값을 쓰고, 근거 있는 AI 결과(analyzeConversation)가 오면 확정 값으로 덮어쓰는지
    test('중간 결과 → 확인 중(점선), AI 결과(근거 있음)가 오면 덮어쓴다', () async {
      final cloud = MemCloud();
      final repo = MemFormRepository(cloud,
          analysis: FixedAnalysis(const AnalysisResult(
            intent: '',
            noticeId: null,
            confidence: 0.9,
            candidates: [],
            fields: {'deadline': AnalyzedField(value: '12월 11일 오후 5시', confidence: 0.9, evidenceMessageId: 't1_0')},
            intentChanged: false,
          )),
          notices: ListNotices(const []));
      await repo.initFromProfile('call', kDemoStudent);
      await repo.previewFromSpeech('call', speaker: 'staff', text: '12월 11일 오후', turnId: 't1', elapsed: 5);
      final preview = cloud.currentForm!.fields['deadline']!;
      expect(preview.value, '12/11 17:00');
      expect(preview.checking, isTrue);
      await repo.analyzeConversation('call',
          messages: const [CallMessage(id: 't1_0', speaker: 'staff', original: '12월 11일 오후 5시까지입니다.', translated: '', sequence: 1)],
          elapsed: 7);
      final ai = cloud.currentForm!.fields['deadline']!;
      expect(ai.value, '12월 11일 오후 5시');
      expect(ai.checking, isFalse);
      expect(ai.messageId, 't1_0');
      await cloud.close();
    });

    // mergeAnalysis가 근거 발화 id(evidenceMessageId)가 없는 AI 값은 버리는지
    test('근거(evidenceMessageId)가 없는 AI 값은 칸에 쓰지 않는다', () {
      final updates = ApiFormRepository.mergeAnalysis(
        null,
        const AnalysisResult(
          intent: '',
          noticeId: null,
          confidence: 0.9,
          candidates: [],
          fields: {
            'deadline': AnalyzedField(value: '12/11 17:00', confidence: 0.95),
            'submitMethod': AnalyzedField(value: '이메일', confidence: 0.95, evidenceMessageId: 'm2'),
          },
          intentChanged: false,
        ),
        elapsed: 1,
      );
      expect(updates.keys, ['fields.submitMethod']);
    });
  });
}

