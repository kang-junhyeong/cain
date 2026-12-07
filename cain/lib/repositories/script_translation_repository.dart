// ===== [구조] script_translation_repository.dart =====
// 역할: [시연 고정] 대본 모드(CAIN_SCRIPT=true|auto) 번역·요약·사유 정리. 인식된 문장이 대본 문장과 비슷하면(단어 겹침 ≥ 기준)
//       대본 번역문을 쓰고, 아니면 실제 구현(fallback: true면 ApiTranslationRepository, auto면 DemoTranslationRepository)으로 넘긴다.
//       통화 요약은 대본 대사가 하나라도 있으면 대본 요약, 신청 사유는 대본 사유와 비슷하면 대본 정리본.
// 계층: Repository
// 누가 나를 쓰나: main.dart(Provider<TranslationRepository>.value) → CallViewModel, CallSummaryScreen, ApplicationViewModel
// 내가 쓰는 것: ScriptRepository(load), matchScript·speakerForLang·wordOverlap(script_repository.dart 순수 함수), TranslationRepository(fallback)
//       대본 판정 기준: Dice 단어 겹침 ≥ script.json의 matchThreshold(0.6) (생성자 threshold로 바꿀 수 있음)
// 관련 흐름: [흐름:시연대본 2] [흐름:통역통화 6] [흐름:통화요약 3] [흐름:신청서작성 4]
// 수업 개념: [수업:7장 Provider MVVM] (같은 계약의 다른 구현을 main.dart에서 교체)
import '../models/application_form.dart';
import '../models/call_message.dart';
import '../models/call_summary.dart';
import 'script_repository.dart';
import 'translation_repository.dart';

/// [구조] TranslationRepository의 대본 구현 [시연 고정]
// [시험:Q06][시험:Q47] 시연 B모드의 TranslationRepository 구현: 대본 문장이면 대본 번역문, 아니면 _fallback(ApiTranslationRepository)
class ScriptTranslationRepository implements TranslationRepository {
  final ScriptRepository _script;
  final TranslationRepository _fallback;
  final double? _threshold; // null이면 script.json의 matchThreshold

  ScriptTranslationRepository(
      {required ScriptRepository script, required TranslationRepository fallback, double? threshold})
      : _script = script,
        _fallback = fallback,
        _threshold = threshold;

  /// [흐름:시연대본 2] [흐름:통역통화 6] 대본 문장이면 대본 번역문, 아니면 실제 번역
  @override
  Future<String> translate(String text, {required String from, required String to}) async {
    final script = await _script.load();
    // [시험:Q47] 대본 매칭: Dice 겹침 점수 ≥ matchThreshold(0.6)이면 대본 번역문을 돌려준다
    final unit = matchScript(script, text, speaker: speakerForLang(from), threshold: _threshold);
    if (unit != null) return unit.translated;
    return _fallback.translate(text, from: from, to: to);
  }

  /// [흐름:통화요약 3] 대본 대사가 하나라도 있으면 대본 요약(같은 결과). 아니면 실제 요약, 실패해도 대본 요약
  @override
  Future<CallSummary> summarize(List<CallMessage> messages, {required String lang}) async {
    final script = await _script.load();
    final scripted = script.summary[lang] ?? script.summary['en'];
    final anyScripted = messages.any((m) =>
        matchScript(script, m.original, speaker: m.speaker, threshold: _threshold) != null);
    if (anyScripted && scripted != null) return scripted;
    try {
      return await _fallback.summarize(messages, lang: lang);
    } catch (_) {
      if (scripted != null) return scripted; // 요약 화면이 비지 않게
      rethrow;
    }
  }

  /// [흐름:신청서작성 4] 대본 사유와 비슷하면 대본 정리본, 아니면 실제 정리
  // [시험:Q32] B모드의 polishReason: wordOverlap ≥ matchThreshold(0.6)면 script.json reason의 korean·backTranslation으로 ReasonDraft
  @override
  Future<ReasonDraft> polishReason(String text, {required String from}) async {
    final script = await _script.load();
    final limit = _threshold ?? script.matchThreshold;
    if (wordOverlap(text, script.reason.original) >= limit) {
      return ReasonDraft(korean: script.reason.korean, backTranslation: script.reason.backTranslation);
    }
    return _fallback.polishReason(text, from: from);
  }
}
