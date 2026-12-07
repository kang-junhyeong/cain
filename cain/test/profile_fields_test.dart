// ===== [구조] profile_fields_test.dart =====
// 역할: 인적사항 6칸 시험. [흐름:장학금문의 4] 인적사항 6칸 = 로그인 정보(시연용 고정 프로필)로 통화 시작 때 채움,
//       대화·AI·대본이 덮어쓰지 않음 (AI 병합·대본 분석·Demo 키워드 규칙 모두 확인)
// 계층: 테스트 (메모리 Firestore로 Repository 시험)
// 누가 이 파일을 쓰나: flutter test test/profile_fields_test.dart
// 이 파일이 쓰는 것: DemoFormRepository(initFromProfile·updateFromMessage), ApiFormRepository(mergeAnalysis·analyzeConversation),
//       kDemoStudent (lib/repositories/profile_repository.dart), kProfileFieldKeys·kCallFieldKeys (lib/models/application_form.dart),
//       ScriptAnalysisRepository·LocalScriptRepository, test/support/mem_cloud.dart(MemCloud·MemFormRepository·ListNotices)
// 관련 흐름: [흐름:장학금문의 4] [흐름:요구사항분석 4] [흐름:시연대본 4]
// 관련 시험 문제: [시험:Q25] (칸 키 목록) [시험:Q26] (인적사항 6칸을 채우는 함수와 값의 출처)
// 수업 개념: [수업:7장 Provider MVVM] (abstract Repository + 구현 교체) [수업:10장 Firebase] (form/current 문서를 메모리로 흉내)
import 'package:cain/models/analysis_result.dart';
import 'package:cain/models/application_form.dart';
import 'package:cain/models/call_message.dart';
import 'package:cain/repositories/api_form_repository.dart';
import 'package:cain/repositories/demo_form_repository.dart';
import 'package:cain/repositories/profile_repository.dart';
import 'package:cain/repositories/script_analysis_repository.dart';
import 'package:cain/repositories/script_repository.dart';
import 'package:cain/services/form_fill_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'support/mem_cloud.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // kDemoStudent에서 와야 하는 인적사항 6칸 값
  const expected = {
    'name': 'Minh Tran',
    'studentId': '2026000001',
    'department': '컴퓨터공학부',
    'grade': '2학년',
    'phone': '010-0000-0000',
    'email': 'student@example.com',
  };

  // initFromProfile이 인적사항 6칸을 프로필 값(source profile)으로 채우고 대화 칸·신청 사유는 비워 두는지
  test('통화 시작(initFromProfile): 인적사항 6칸이 로그인 프로필 값으로 바로 채워진다 (source profile)', () async {
    final cloud = MemCloud();
    await DemoFormRepository(service: cloud, fill: FormFillService()).initFromProfile('call', kDemoStudent);
    final form = cloud.currentForm!;
    expect(kProfileFieldKeys, expected.keys.toList());
    for (final e in expected.entries) {
      expect(form.fields[e.key]?.value, e.value, reason: e.key);
      expect(form.fields[e.key]?.source, 'profile', reason: e.key);
    }
    // 대화로 채울 칸·신청 사유는 비어 있다
    for (final key in [...kCallFieldKeys, 'reason']) {
      expect(form.fields[key]?.value, '', reason: key);
    }
  });

  // AI 병합·대본 전체 분석·Demo 키워드 규칙 어느 쪽도 프로필 칸을 덮어쓰지 않고, 대화 칸(deadline)은 채우는지
  test('프로필 칸은 AI 결과(병합)·키워드 규칙·대본이 덮어쓰지 않는다', () async {
    final cloud = MemCloud();
    final repo = MemFormRepository(cloud,
        analysis: ScriptAnalysisRepository(script: LocalScriptRepository()), notices: ListNotices(const []));
    await repo.initFromProfile('call', kDemoStudent);

    // 1) AI가 인적사항 칸을 돌려줘도 병합에서 버린다
    final updates = ApiFormRepository.mergeAnalysis(
      cloud.currentForm,
      const AnalysisResult(
        intent: '',
        noticeId: null,
        confidence: 0.9,
        candidates: [],
        fields: {
          'grade': AnalyzedField(value: '3학년', confidence: 0.99, evidenceMessageId: 'm1'),
          'name': AnalyzedField(value: 'Someone', confidence: 0.99, evidenceMessageId: 'm1'),
          'deadline': AnalyzedField(value: '12/11 17:00', confidence: 0.9, evidenceMessageId: 'm2'),
        },
        intentChanged: false,
      ),
      elapsed: 3,
    );
    expect(updates.keys, ['fields.deadline']);

    // 2) 대본 전체를 말해도(학생 "second-year" 포함) 인적사항은 그대로
    final script = await LocalScriptRepository().load();
    final talk = [
      for (final (i, l) in script.lines.indexed)
        CallMessage(id: 'm$i', speaker: l.speaker, original: l.original, translated: l.translated, sequence: i),
    ];
    await repo.analyzeConversation('call', messages: talk, elapsed: 30);

    // 3) Demo 키워드 규칙(학생 발화)도 칸을 채우지 않는다
    await DemoFormRepository(service: cloud, fill: FormFillService()).updateFromMessage('call',
        messageId: 'x', speaker: 'student', original: "I'm a sophomore, third-year actually", translated: '3학년', elapsed: 40);

    final form = cloud.currentForm!;
    for (final e in expected.entries) {
      expect(form.fields[e.key]?.value, e.value, reason: e.key);
      expect(form.fields[e.key]?.source, 'profile', reason: e.key);
    }
    expect(form.fields['deadline']?.value, '12/11 17:00'); // 대화 칸은 정상으로 채워진다
  });
}
