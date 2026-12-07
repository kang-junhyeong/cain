// ===== [구조] script_repository.dart =====
// 역할: 시연 대본 계약 + 대본 문장 찾기(유사도). 구현: LocalScriptRepository(assets/demo/script.json)
// 계층: Repository
// 누가 나를 쓰나: ScriptTranslationRepository·ScriptVoiceRepository·ScriptAnalysisRepository·ScriptSttRepository, main.dart
// 관련 흐름: [흐름:시나리오 1] [흐름:시나리오 2]
// 수업 개념: [수업:7장 Provider MVVM] abstract Repository 계약
//
// [시연 고정] CAIN_SCRIPT=true|auto일 때만 쓴다. 실제 기능(Gemini)은 그대로 두고, 대본 문장만 미리 정한 결과로 바꾼다
import '../models/demo_script.dart';

abstract class ScriptRepository {
  Future<DemoScript> load();
}

/// 찾은 대본 문장과 점수
class ScriptMatch {
  final ScriptLine line;
  final int index;
  final double score;
  const ScriptMatch(this.line, this.index, this.score);
}

/// [흐름:시나리오 2] 두 문장의 겹침 점수 0~1.
/// 단어 겹침(Dice: 2×공통 단어 ÷ 두 문장 단어 수 합)이 기본이고, 한국어는 띄어쓰기·조사 차이가 커서
/// 글자 2개 묶음 겹침도 함께 계산해 큰 값을 쓴다. 대소문자·문장부호는 무시한다
double scriptSimilarity(String a, String b) {
  String norm(String s) => s.toLowerCase().replaceAll(RegExp(r"[^\p{L}\p{N}\s]", unicode: true), '');
  final wa = norm(a).split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toSet();
  final wb = norm(b).split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toSet();
  double dice(Set<String> x, Set<String> y) =>
      x.isEmpty || y.isEmpty ? 0 : 2 * x.intersection(y).length / (x.length + y.length);
  Set<String> bigrams(String s) {
    final t = norm(s).replaceAll(RegExp(r'\s+'), '');
    return {for (var i = 0; i + 1 < t.length; i++) t.substring(i, i + 2)};
  }

  final words = dice(wa, wb);
  final chars = dice(bigrams(a), bigrams(b));
  return words > chars ? words : chars;
}

/// [흐름:시나리오 2] text와 가장 비슷한 대본 문장 (threshold 미만이면 null = 대본에서 벗어난 말).
/// lang·speaker를 주면 그 언어·화자의 문장만 본다
ScriptMatch? matchScriptLine(String text, List<ScriptLine> lines,
    {String? lang, String? speaker, required double threshold}) {
  ScriptMatch? best;
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    if (lang != null && line.sourceLang != lang) continue;
    if (speaker != null && line.speaker != speaker) continue;
    final score = scriptSimilarity(text, line.original);
    if (score >= threshold && (best == null || score > best.score)) best = ScriptMatch(line, i, score);
  }
  return best;
}
