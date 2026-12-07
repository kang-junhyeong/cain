// ===== [구조] demo_script.dart =====
// 역할: 시연 대본(assets/demo/script.json) 모델. 대사·번역문·음성 파일·대사 뒤 칸 값·찾은 서류 카드·요약·신청 사유
// 계층: Model (필드 + 생성자 + factory fromJson만)
// 누가 나를 쓰나: LocalScriptRepository → Script*Repository (CAIN_SCRIPT=true|auto)
// 관련 흐름: [흐름:시나리오 1]
// 수업 개념: [수업:2장 Dart] factory fromJson
import 'application_form.dart';
import 'call_summary.dart';

/// 대사 1줄 [시연 고정]
class ScriptLine {
  final String id;
  final int step; // 기획/시연_체크리스트.md 순서 번호
  final String scene; // 영상 장면 (call_s2 …)
  final String speaker; // student | staff
  final String original;
  final String translated;
  final String sourceLang;
  final String targetLang;
  final String audio; // 번역 음성 파일 (assets/demo/audio/…)
  final Map<String, String> fields; // 이 대사 뒤에 채워질 칸 값
  final String? noticeId; // 찾은 서류 카드 (notices_demo.json id)
  final double? noticeConfidence;

  const ScriptLine({
    required this.id,
    required this.step,
    required this.scene,
    required this.speaker,
    required this.original,
    required this.translated,
    required this.sourceLang,
    required this.targetLang,
    required this.audio,
    this.fields = const {},
    this.noticeId,
    this.noticeConfidence,
  });

  factory ScriptLine.fromJson(Map<String, dynamic> json) {
    return ScriptLine(
      id: json['id'] as String,
      step: (json['step'] as num?)?.toInt() ?? 0,
      scene: json['scene'] as String? ?? '',
      speaker: json['speaker'] as String,
      original: json['original'] as String,
      translated: json['translated'] as String,
      sourceLang: json['sourceLang'] as String,
      targetLang: json['targetLang'] as String,
      audio: json['audio'] as String? ?? '',
      fields: Map<String, String>.from(json['fields'] as Map? ?? const {}),
      noticeId: json['noticeId'] as String?,
      noticeConfidence: (json['noticeConfidence'] as num?)?.toDouble(),
    );
  }
}

/// 대사가 아닌 고정 음성 (연결 안내, 신청 사유 질문)
class ScriptVoice {
  final String id;
  final String lang;
  final String text;
  final String audio;

  const ScriptVoice({required this.id, required this.lang, required this.text, required this.audio});

  factory ScriptVoice.fromJson(Map<String, dynamic> json) {
    return ScriptVoice(
      id: json['id'] as String,
      lang: json['lang'] as String,
      text: json['text'] as String,
      audio: json['audio'] as String,
    );
  }
}

class DemoScript {
  final List<ScriptLine> lines;
  final List<ScriptVoice> voices;
  final Map<String, CallSummary> summary; // 언어 → 통화 요약
  final String reasonOriginal; // 신청 사유 대사
  final ReasonDraft? reason; // 그 정리본

  const DemoScript({
    required this.lines,
    required this.voices,
    required this.summary,
    required this.reasonOriginal,
    this.reason,
  });

  factory DemoScript.fromJson(Map<String, dynamic> json) {
    final rawSummary = json['summary'] as Map<String, dynamic>? ?? const {};
    final rawReason = json['reason'] as Map<String, dynamic>?;
    return DemoScript(
      lines: [
        for (final e in json['lines'] as List? ?? const []) ScriptLine.fromJson(e as Map<String, dynamic>)
      ],
      voices: [
        for (final e in json['voices'] as List? ?? const []) ScriptVoice.fromJson(e as Map<String, dynamic>)
      ],
      summary: {
        for (final e in rawSummary.entries) e.key: CallSummary.fromJson(e.value as Map<String, dynamic>)
      },
      reasonOriginal: rawReason?['original'] as String? ?? '',
      reason: rawReason == null ? null : ReasonDraft.fromJson(rawReason),
    );
  }
}
