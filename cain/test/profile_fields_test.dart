// [흐름:장학금문의 4] 인적사항 6칸 = 로그인 정보(시연용 고정 프로필)로 통화 시작 때 채움, 대화·AI·대본이 덮어쓰지 않음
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

  const expected = {
    'name': 'Minh Tran',
    'studentId': '2026000001',
    'department': '컴퓨터공학부',
    'grade': '2학년',
    'phone': '010-0000-0000',
    'email': 'student@example.com',
  };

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
