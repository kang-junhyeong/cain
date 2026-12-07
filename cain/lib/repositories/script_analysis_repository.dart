// ===== [구조] script_analysis_repository.dart =====
// 역할: [시연 고정] 대화 속 대본 문장을 찾아, 대본에 적힌 칸 값과 찾은 서류 카드를 돌려준다 (항상 같은 결과).
//       대본 문장이 하나도 없으면 키워드 규칙(DemoAnalysisRepository)으로 넘긴다
// 계층: Repository (ConversationAnalysisRepository 구현)
// 누가 나를 쓰나: main.dart (CAIN_SCRIPT=true|auto) → ApiFormRepository.analyzeConversation
// 관련 흐름: [흐름:시나리오 4] [흐름:요구사항분석 3]
// 수업 개념: [수업:7장 Provider MVVM] 같은 계약의 구현 교체
import '../models/analysis_result.dart';
import '../models/application_form.dart';
import '../models/call_message.dart';
import '../models/glossary_term.dart';
import '../models/notice.dart';
import 'conversation_analysis_repository.dart';
import 'demo_analysis_repository.dart';
import 'script_repository.dart';

class ScriptAnalysisRepository implements ConversationAnalysisRepository {
  final ScriptRepository _script;
  final ConversationAnalysisRepository _rules;
  final double threshold;

  ScriptAnalysisRepository(this._script,
      {this.threshold = 0.5, ConversationAnalysisRepository rules = const DemoAnalysisRepository()})
      : _rules = rules;

  /// [흐름:시나리오 4] 메시지마다 대본 문장을 찾아 그 대사의 칸 값을 순서대로 쌓는다 (뒤 대사가 같은 칸을 덮어씀)
  @override
  Future<AnalysisResult> analyze({
    required List<CallMessage> messages,
    required List<Notice> candidates,
    required ApplicationForm? form,
    required List<GlossaryTerm> glossary,
    String? currentNoticeId,
  }) async {
    final script = await _script.load();
    final fields = <String, AnalyzedField>{};
    String? noticeId;
    var confidence = 0.0;
    var hits = 0;
    for (final m in messages) {
      final hit = matchScriptLine(m.original, script.lines, speaker: m.speaker, threshold: threshold);
      if (hit == null) continue; // 대본에서 벗어난 말은 칸에 영향 없음
      hits++;
      hit.line.fields.forEach((key, value) {
        fields[key] = AnalyzedField(value: value, confidence: 0.95, evidenceMessageId: m.id);
      });
      noticeId = hit.line.noticeId ?? noticeId;
      confidence = hit.line.noticeConfidence ?? confidence;
    }
    if (hits == 0) {
      return _rules.analyze(
          messages: messages,
          candidates: candidates,
          form: form,
          glossary: glossary,
          currentNoticeId: currentNoticeId);
    }
    // 첫 대사를 놓쳤어도 카드는 대본의 서류로
    noticeId ??= script.lines.firstWhere((l) => l.noticeId != null, orElse: () => script.lines.first).noticeId;
    if (confidence == 0) confidence = 0.86;
    return AnalysisResult(
      intent: noticeId ?? '',
      noticeId: noticeId,
      confidence: confidence,
      candidates: [if (noticeId != null) AnalysisCandidate(noticeId: noticeId, confidence: confidence)],
      fields: fields,
      intentChanged: false,
    );
  }
}
