// ===== [구조] script_translation_repository.dart =====
// 역할: [시연 고정] 인식된 문장이 대본 문장과 비슷하면 대본 번역문을, 아니면 실제 번역(Gemini)을 돌려준다.
//       통화 요약·신청 사유 정리도 대본 대화면 대본 결과를 쓴다
// 계층: Repository (TranslationRepository 구현, 실제 구현을 감싼다)
// 누가 나를 쓰나: main.dart (CAIN_SCRIPT=true|auto) → CallViewModel·CallSummaryScreen·ApplicationViewModel
// 관련 흐름: [흐름:시나리오 2] [흐름:통역통화 6]
// 수업 개념: [수업:7장 Provider MVVM] 같은 계약의 구현 교체
import '../models/application_form.dart';
import '../models/call_message.dart';
import '../models/call_summary.dart';
import 'script_repository.dart';
import 'translation_repository.dart';

class ScriptTranslationRepository implements TranslationRepository {
  final ScriptRepository _script;
  final TranslationRepository _real; // 대본에서 벗어난 말은 실제 번역
  final double threshold; // 겹침 점수 기준 (CAIN_SCRIPT_MATCH, 기본 0.5)

  ScriptTranslationRepository(this._script, this._real, {this.threshold = 0.5});

  /// [흐름:시나리오 2] [흐름:통역통화 6] 대본 문장이면 대본 번역문 (Gemini 호출 없음, 결과가 항상 같다)
  @override
  Future<String> translate(String text, {required String from, required String to}) async {
    final script = await _script.load();
    final hit = matchScriptLine(text, script.lines, lang: from, threshold: threshold);
    if (hit != null && hit.line.targetLang == to) return hit.line.translated;
    return _real.translate(text, from: from, to: to);
  }

  /// [흐름:통화요약 3] 대화의 절반 이상이 대본 문장이면 대본 요약
  @override
  Future<CallSummary> summarize(List<CallMessage> messages, {required String lang}) async {
    final script = await _script.load();
    final matched = messages
        .where((m) => matchScriptLine(m.original, script.lines, speaker: m.speaker, threshold: threshold) != null)
        .length;
    final fixed = script.summary[lang];
    if (fixed != null && messages.isNotEmpty && matched * 2 >= messages.length) return fixed;
    return _real.summarize(messages, lang: lang);
  }

  /// [흐름:신청서작성 4] 신청 사유가 대본 문장과 비슷하면 대본 정리본
  @override
  Future<ReasonDraft> polishReason(String text, {required String from}) async {
    final script = await _script.load();
    final fixed = script.reason;
    if (fixed != null && scriptSimilarity(text, script.reasonOriginal) >= threshold) return fixed;
    return _real.polishReason(text, from: from);
  }
}
