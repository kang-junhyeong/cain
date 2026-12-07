// ===== [구조] demo_script.dart =====
// 역할: [시연 고정] 시연 영상 대본(assets/demo/script.json) 모델. 대사(화자·원문·번역문·음성 파일·이 대사 뒤 칸 값·카드 확신도),
//       고정 안내 음성(연결 안내·사유 질문), 찾은 서류 카드(공지), 통화 요약, 신청 사유 정리본
// 계층: Model
// 누가 나를 쓰나: ScriptRepository(읽기·매칭), ScriptAnalysisRepository, FileMicService(자체 테스트)
//               ScriptTranslationRepository·ScriptVoiceRepository·ScriptSttRepository·CallScreen은 ScriptRepository를 거쳐 ScriptLine을 쓴다
// 내가 쓰는 것: call_summary.dart(CallSummary), notice.dart(Notice)
// 관련 흐름: [흐름:시연대본 1]
// 수업 개념: [수업:2장 Dart] (final 필드 + const 생성자 + factory fromJson)
import 'call_summary.dart';
import 'notice.dart';

/// 대사 1개 (통화 9개 + 신청 사유 1개)
class ScriptLine {
  final String id;
  final String scene; // 장면 번호 '02'~'06'
  final String speaker; // 'student' | 'staff'
  final String original; // 말할 문장 (학생 영어, 담당자 한국어)
  final String translated; // 상대 폰에 보일·들릴 번역문
  final String audio; // 번역문 음성 파일 (assets/ 아래 경로, 예: demo/audio/s02_student_grade.wav)
  final Map<String, String> fields; // 이 대사 뒤 신청서에 채워질 칸 값 (kCallFieldKeys)
  final double cardConfidence; // 이 대사 뒤 '찾은 서류' 카드 확신도
  final String? followUpQuestion; // 이 대사 뒤 담당자 카드의 '더 물어볼 것'
  // [흐름:시연대본 4] 이 대사가 실제로 말해져 확정되는 순간 찾은 서류 카드·원본 양식이 나타난다 (학생 1번 대사)
  // [시험:Q27] 시연 대본에서 서류가 나타나는 조건: 이 대사의 revealsForm: true
  final bool revealsForm;
  // [흐름:통역통화 8] 이 대사의 번역 음성이 담당자 폰에서 끝나면 통화를 자동으로 끝낸다 (학생 마지막 대사)
  final bool endsCall;

  const ScriptLine({
    required this.id,
    required this.scene,
    required this.speaker,
    required this.original,
    required this.translated,
    required this.audio,
    required this.fields,
    required this.cardConfidence,
    this.followUpQuestion,
    this.revealsForm = false,
    this.endsCall = false,
  });

  factory ScriptLine.fromJson(Map<String, dynamic> json) {
    return ScriptLine(
      id: json['id'] as String? ?? '',
      scene: json['scene'] as String? ?? '',
      speaker: json['speaker'] as String? ?? 'student',
      original: json['original'] as String? ?? '',
      translated: json['translated'] as String? ?? '',
      audio: json['audio'] as String? ?? '',
      fields: Map<String, String>.from(json['fields'] as Map? ?? const {}),
      cardConfidence: (json['cardConfidence'] as num? ?? 0.9).toDouble(),
      followUpQuestion: json['followUpQuestion'] as String?,
      revealsForm: json['revealsForm'] as bool? ?? false,
      endsCall: json['endsCall'] as bool? ?? false,
    );
  }
}

/// 고정 안내 음성 1개 (연결 안내 en·ko, 신청 사유 질문)
class ScriptPrompt {
  final String id;
  final String lang;
  final String text; // AppStrings의 문구와 같아야 한다 (script_mode_test가 확인)
  final String audio;

  const ScriptPrompt({required this.id, required this.lang, required this.text, required this.audio});

  factory ScriptPrompt.fromJson(Map<String, dynamic> json) {
    return ScriptPrompt(
      id: json['id'] as String? ?? '',
      lang: json['lang'] as String? ?? 'en',
      text: json['text'] as String? ?? '',
      audio: json['audio'] as String? ?? '',
    );
  }
}

/// 장면 06 신청 사유: 학생이 말할 문장 + 정리본(한국어) + 역번역(영어)
class ScriptReason {
  final String id;
  final String original;
  final String korean;
  final String backTranslation;

  const ScriptReason({
    required this.id,
    required this.original,
    required this.korean,
    required this.backTranslation,
  });

  factory ScriptReason.fromJson(Map<String, dynamic> json) {
    return ScriptReason(
      id: json['id'] as String? ?? 's06_student_reason',
      original: json['original'] as String? ?? '',
      korean: json['korean'] as String? ?? '',
      backTranslation: json['backTranslation'] as String? ?? '',
    );
  }
}

/// 대본 전체
class DemoScript {
  // [시험:Q47] 말한 문장이 대본과 이 비율(script.json 0.6 = 60%) 이상 겹치면 Script 구현이 대본 값을 쓴다
  final double matchThreshold; // 단어 겹침 기준 (0~1). 이 값 이상이면 대본 문장으로 본다
  final Notice card; // '찾은 서류' 카드에 보일 공지
  final List<ScriptPrompt> prompts;
  final List<ScriptLine> lines;
  final Map<String, CallSummary> summary; // 언어 코드 → 통화 요약 5항목
  final ScriptReason reason;

  const DemoScript({
    required this.matchThreshold,
    required this.card,
    required this.prompts,
    required this.lines,
    required this.summary,
    required this.reason,
  });

  factory DemoScript.fromJson(Map<String, dynamic> json) {
    final rawSummary = json['summary'] as Map<String, dynamic>? ?? const {};
    return DemoScript(
      matchThreshold: (json['matchThreshold'] as num? ?? 0.6).toDouble(),
      card: Notice.fromJson(json['card'] as Map<String, dynamic>? ?? const {}),
      prompts: (json['prompts'] as List? ?? const [])
          .map((e) => ScriptPrompt.fromJson(e as Map<String, dynamic>))
          .toList(),
      lines: (json['lines'] as List? ?? const [])
          .map((e) => ScriptLine.fromJson(e as Map<String, dynamic>))
          .toList(),
      summary: rawSummary.map((lang, value) => MapEntry(lang, CallSummary.fromJson(value as Map<String, dynamic>))),
      reason: ScriptReason.fromJson(json['reason'] as Map<String, dynamic>? ?? const {}),
    );
  }
}
