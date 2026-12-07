// ===== [구조] script_analysis_repository.dart =====
// 역할: [시연 고정] 대본 모드 대화 분석. 발화마다 어느 대사인지 찾아(matchScript) 대본 순서대로 그 대사의 칸 값을 쌓고,
//       '찾은 서류' 카드(대본의 공지·확신도·더 물어볼 것)를 만든다. 대본에 없는 발화는 키워드 규칙(DemoAnalysisRepository)으로 보충한다.
//       AI를 부르지 않으므로 같은 대화면 언제나 같은 결과다. ApiFormRepository가 이 결과를 그대로 저장·병합한다.
// 계층: Repository
// 누가 나를 쓰나: main.dart(CAIN_SCRIPT=true|auto) → ApiFormRepository.analyzeConversation()
// 내가 쓰는 것: ScriptRepository(load), matchScript·matchPartialScript(script_repository.dart 순수 함수), DemoAnalysisRepository(keywordFields), AnalysisResult
// 관련 흐름: [흐름:시연대본 4] [흐름:요구사항분석 3]
// 수업 개념: [수업:7장 Provider MVVM] (ConversationAnalysisRepository 계약의 다른 구현)
import '../models/analysis_result.dart';
import '../models/application_form.dart';
import '../models/call_message.dart';
import '../models/demo_script.dart';
import '../models/glossary_term.dart';
import '../models/notice.dart';
import 'conversation_analysis_repository.dart';
import 'demo_analysis_repository.dart';
import 'script_repository.dart';

/// [구조] ConversationAnalysisRepository의 대본 구현 [시연 고정] ★ AI가 아니다
// [시험:Q28][시험:Q47] B모드 대화 분석 구현 (실제 모드는 ApiAnalysisRepository가 Gemini로 같은 자리를 처리)
class ScriptAnalysisRepository implements ConversationAnalysisRepository {
  final ScriptRepository _script;
  final double? _threshold;

  ScriptAnalysisRepository({required ScriptRepository script, double? threshold})
      : _script = script,
        _threshold = threshold;

  /// [흐름:시연대본 4] 말하는 도중 미리 보기: 중간 결과가 대사(또는 대사의 문장)와 50% 이상 겹치는 순간 그 대사의 칸 값.
  /// 대본은 '매칭'에만 쓴다: 대사를 실제로 말하고 있을 때만 값이 나오고, 말하지 않은 대사의 칸은 비어 있다
  @override
  Future<Map<String, String>> previewFields({required String speaker, required String text}) async {
    final script = await _script.load();
    final unit = matchPartialScript(script, text, speaker: speaker);
    if (unit == null) return const {};
    return {
      for (final e in unit.line.fields.entries)
        if (kCallFieldKeys.contains(e.key)) e.key: e.value,
    };
  }

  /// [흐름:시연대본 4] 발화 → 대사 매칭 → 대본 순서대로 칸 값(뒤 대사가 앞 값을 바꿈) + 카드
  // [시험:Q28] FormRepository.analyzeConversation → ConversationAnalysisRepository.analyze(B모드: 여기) → 결과를 form/current에 병합
  @override
  Future<AnalysisResult> analyze({
    required List<CallMessage> messages,
    required List<Notice> candidates,
    required ApplicationForm? form,
    required List<GlossaryTerm> glossary,
    String? currentNoticeId,
  }) async {
    final script = await _script.load();
    // 1) 발화마다 대사 찾기 (대사 id → 근거 발화 id). 같은 대사가 여러 번이면 마지막 발화
    final matched = <String, String>{};
    final unmatched = <CallMessage>[];
    for (final m in messages) {
      // [시험:Q47] 발화가 대본 대사와 Dice 겹침 ≥ matchThreshold(0.6)이면 그 대사로 본다
      final unit = matchScript(script, m.original, speaker: m.speaker, threshold: _threshold);
      if (unit == null) {
        unmatched.add(m);
      } else {
        matched[unit.line.id] = m.id;
      }
    }
    // 2) 대본에 없는 발화는 키워드 규칙으로 먼저 채운다 (대본 값이 있으면 아래에서 덮인다)
    final fields = <String, AnalyzedField>{};
    for (final m in unmatched) {
      DemoAnalysisRepository.keywordFields(m.speaker, '${m.original}\n${m.translated}', null)
          .forEach((key, value) {
        fields[key] = AnalyzedField(value: value, confidence: 0.8, evidenceMessageId: m.id);
      });
    }
    // 3) 대본 순서대로 매칭된 대사의 칸 값
    // [흐름:시연대본 4] 카드(서류 찾음)는 revealsForm 대사(학생 1번)가 확정된 뒤에만. 그 대사를 건너뛰고 뒤 대사를 말했으면 그때
    // [시험:Q27] revealsForm 대사(l1_student_apply) 위치. 이 대사나 그 뒤 대사가 매칭되면 noticeId + confidence(마지막 대사의 cardConfidence, 1번은 0.82)가 생겨 AnalysisResult.revealsForm(0.7 이상)이 true
    final revealAt = script.lines.indexWhere((l) => l.revealsForm); // 없으면 -1: 첫 대사부터
    ScriptLine? last;
    var found = false;
    for (var i = 0; i < script.lines.length; i++) {
      final line = script.lines[i];
      final evidence = matched[line.id];
      if (evidence == null) continue;
      last = line;
      if (i >= revealAt) found = true;
      line.fields.forEach((key, value) {
        fields[key] = AnalyzedField(value: value, confidence: 0.95, evidenceMessageId: evidence);
      });
    }
    if (!found) {
      // 아직 서류를 찾지 못함: 카드 없음(noticeId null) → 양식도 숨김. 그 사이 나온 칸 값은 저장해 두었다가 공개 때 보여 준다
      return AnalysisResult(
          intent: '', noticeId: null, confidence: 0, candidates: const [], fields: fields, intentChanged: false, source: 'script');
    }
    final card = script.card;
    final confidence = last?.cardConfidence ?? 0.6;
    return AnalysisResult(
      intent: card.title,
      noticeId: card.id,
      confidence: confidence,
      candidates: [AnalysisCandidate(noticeId: card.id, confidence: confidence)],
      fields: fields,
      intentChanged: false,
      followUpQuestion: last?.followUpQuestion,
      notice: card,
      source: 'script',
    );
  }
}
