// ===== [구조] script_repository.dart =====
// 역할: [시연 고정] 시연 대본(assets/demo/script.json) 읽기 계약 + 구현, 그리고 "인식된 문장이 어느 대사인지" 찾는 순수 함수.
//       매칭 기준: 단어 겹침(Dice 계수 = 2 × 겹친 낱말 수 ÷ (양쪽 낱말 수 합)). 한국어는 띄어쓰기가 흔들려서 음절 2개 묶음으로 비교한다.
//       문장이 2개인 대사는 문장 하나씩도 후보로 둔다 (Live 받아쓰기가 쉼마다 문장을 나눠 보내는 경우)
// 계층: Repository
// 누가 나를 쓰나: main.dart(CAIN_SCRIPT=true|auto, Provider<ScriptRepository>.value), ScriptTranslationRepository·ScriptVoiceRepository·ScriptAnalysisRepository·ScriptSttRepository,
//               CallScreen(scriptClosesCall: 마지막 대사 뒤 자동 종료), SegmentGuard(wordOverlap: 에코·중복 문장 판정)
//       매칭 기준값: script.json의 matchThreshold = 0.6 (확정 문장, matchScript). 말하는 도중 미리 보기는 matchPartialScript의 덮은 비율·정확도 0.5
// 내가 쓰는 것: rootBundle, jsonDecode, DemoScript
// 관련 흐름: [흐름:시연대본 1]
// 수업 개념: [수업:7장 Provider MVVM] (abstract 계약 + 구현) [수업:6장 비동기HTTP] (rootBundle + jsonDecode)
import 'dart:convert';
import 'package:flutter/services.dart';
import '../models/demo_script.dart';

/// [구조] [수업:7장 Provider MVVM] 대본 읽기 계약
abstract class ScriptRepository {
  /// 대본 전체 (대사·안내 문구·신청 사유·요약·카드·matchThreshold)
  Future<DemoScript> load();
}

/// [구조] assets/demo/script.json을 한 번 읽어 보관하는 구현
class LocalScriptRepository implements ScriptRepository {
  DemoScript? _cache;

  /// 처음 한 번만 script.json을 읽고, 그다음부터는 _cache를 돌려준다
  @override
  Future<DemoScript> load() async {
    if (_cache != null) return _cache!;
    final raw = await rootBundle.loadString('assets/demo/script.json');
    _cache = DemoScript.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    return _cache!;
  }
}

/// 매칭 후보 1개: 대사 전체(sentence == null) 또는 대사의 문장 하나
class ScriptUnit {
  final ScriptLine line;
  final int? sentence; // 0부터. null이면 대사 전체
  /// 비교에 쓰는 원문 (대사 전체 또는 문장 하나)
  final String original;
  /// 상대 폰에 보낼 대본 번역문
  final String translated;
  final String audio; // 대사 전체는 line.audio, 문장은 ..._s0.wav처럼 번호를 붙인 파일

  const ScriptUnit(this.line, this.sentence, this.original, this.translated, this.audio);
}

/// 문장 나누기: . ? ! 뒤 공백에서 자른다 (영어·한국어 대본 모두 같은 규칙)
List<String> splitSentences(String text) =>
    text.trim().split(RegExp(r'(?<=[.?!])\s+')).where((s) => s.trim().isNotEmpty).toList();

/// 대본의 모든 매칭 후보. 원문과 번역문의 문장 수가 같고 2개 이상이면 문장 단위 후보도 넣는다
List<ScriptUnit> scriptUnits(DemoScript script) {
  final units = <ScriptUnit>[];
  for (final line in script.lines) {
    units.add(ScriptUnit(line, null, line.original, line.translated, line.audio));
    final src = splitSentences(line.original);
    final dst = splitSentences(line.translated);
    if (src.length > 1 && src.length == dst.length) {
      for (var i = 0; i < src.length; i++) {
        units.add(ScriptUnit(line, i, src[i], dst[i], sentenceAudio(line.audio, i)));
      }
    }
  }
  return units;
}

/// 문장 단위 음성 파일 이름: demo/audio/x.wav → demo/audio/x_s0.wav
String sentenceAudio(String audio, int index) => audio.replaceFirst(RegExp(r'\.wav$'), '_s$index.wav');

/// [강의 밖] 비교용 낱말 집합. 한글이 있으면 공백을 지운 뒤 음절 2개씩(받아쓰기 띄어쓰기 차이 무시), 아니면 영어 낱말
Set<String> scriptTokens(String text) {
  final clean = text.toLowerCase().replaceAll(RegExp(r"[^\p{L}\p{N}\s']", unicode: true), ' ');
  if (RegExp(r'[가-힣]').hasMatch(clean)) {
    final s = clean.replaceAll(RegExp(r'\s+'), '');
    if (s.length < 2) return {s};
    return {for (var i = 0; i < s.length - 1; i++) s.substring(i, i + 2)};
  }
  return clean.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toSet();
}

/// 단어 겹침 점수 0~1 (Dice 계수). 같은 문장이면 1
// [시험:Q47] 겹침 점수 = 2 × 겹친 낱말 수 ÷ (양쪽 낱말 수 합)
double wordOverlap(String a, String b) {
  final x = scriptTokens(a);
  final y = scriptTokens(b);
  if (x.isEmpty || y.isEmpty) return 0;
  final common = x.intersection(y).length;
  return 2 * common / (x.length + y.length);
}

/// 인식된 문장과 가장 비슷한 대본 후보 (speaker가 같은 것만). 점수가 threshold 미만이면 null
/// 점수가 같으면 대사 전체 → 대본 앞쪽 순서로 고른다 (같은 입력이면 항상 같은 결과)
// [시험:Q47] 대본 매칭 임계값: threshold가 없으면 script.matchThreshold(script.json 0.6, 없으면 DemoScript 기본 0.6)
ScriptUnit? matchScript(DemoScript script, String text,
    {required String speaker, double? threshold}) {
  final limit = threshold ?? script.matchThreshold;
  ScriptUnit? best;
  var bestScore = 0.0;
  for (final unit in scriptUnits(script)) {
    if (unit.line.speaker != speaker) continue;
    final score = wordOverlap(text, unit.original);
    if (score > bestScore) {
      best = unit;
      bestScore = score;
    }
  }
  if (best == null || bestScore < limit) return null;
  // 문장 단위 후보가 뽑혔어도, 말한 문장에 같은 대사의 '다른 문장에만 있는 낱말'이 들어 있으면 대사 전체로 본다
  // (사람이 대사 전체를 조금 다르게 말하면 첫 문장 후보 점수가 더 높게 나올 수 있다. 예: "...Scholarship. Can I?")
  if (best.sentence != null && wordOverlap(text, best.line.original) >= limit) {
    final said = scriptTokens(text);
    final mine = scriptTokens(best.original);
    final others = scriptTokens(best.line.original).difference(mine);
    if (said.intersection(others).isNotEmpty) {
      return scriptUnits(script).firstWhere((u) => u.line.id == best!.line.id && u.sentence == null);
    }
  }
  return best;
}

/// [흐름:시연대본 4] 말하는 도중(받아쓰기 중간 결과) 대사 찾기.
/// - 덮은 비율(coverage) = 겹친 낱말 수 ÷ 대사(또는 대사의 문장 하나) 낱말 수. 대사의 절반 이상을 말했으면 그 대사로 본다
/// - 정확도(precision) = 겹친 낱말 수 ÷ 지금까지 말한 낱말 수. 절반 미만이면 다른 말을 하는 중으로 보고 고르지 않는다
/// 같은 화자의 후보만, 덮은 비율이 가장 큰 것 (같으면 대본 앞쪽). 기준 미만이면 null
ScriptUnit? matchPartialScript(DemoScript script, String text,
    {required String speaker, double minCoverage = 0.5, double minPrecision = 0.5}) {
  final said = scriptTokens(text);
  if (said.isEmpty) return null;
  ScriptUnit? best;
  var bestCoverage = 0.0;
  for (final unit in scriptUnits(script)) {
    if (unit.line.speaker != speaker) continue;
    final line = scriptTokens(unit.original);
    if (line.isEmpty) continue;
    final common = said.intersection(line).length;
    final coverage = common / line.length;
    final precision = common / said.length;
    if (precision < minPrecision) continue;
    if (coverage > bestCoverage) {
      best = unit;
      bestCoverage = coverage;
    }
  }
  return bestCoverage >= minCoverage ? best : null;
}

/// 말하는 사람: 학생은 영어, 담당자는 한국어로 말한다 (번역의 from 언어로 정한다)
String speakerForLang(String lang) => lang == 'ko' ? 'staff' : 'student';

/// [흐름:통역통화 8] 받은 번역문이 '통화를 끝내는 대사'(endsCall)의 끝인지: 대사 전체이거나 그 대사의 마지막 문장
/// (받아쓰기가 "Got it." / "Thank you so much!"를 나눠 보내면 두 번째 문장 재생 뒤에 끝낸다)
Future<bool> scriptClosesCall(ScriptRepository repository, String translated) async {
  final script = await repository.load();
  final key = translated.trim();
  for (final unit in scriptUnits(script)) {
    if (!unit.line.endsCall || unit.translated.trim() != key) continue;
    if (unit.sentence == null) return true;
    return unit.sentence == splitSentences(unit.line.translated).length - 1;
  }
  return false;
}
