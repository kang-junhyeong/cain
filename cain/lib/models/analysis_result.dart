// ===== [구조] analysis_result.dart =====
// 역할: AI 대화 분석 결과(요구사항 판단 + 신청서 칸 값) 모델. calls/{id}/analysis/current 문서와 같은 모양
// 계층: Model
// 누가 나를 쓰나: ConversationAnalysisRepository(Api·Demo·Script), FormRepository·ApiFormRepository(병합·저장)·DemoFormRepository, CallViewModel(watchAnalysis), CallScreen('찾은 서류' 카드)
// 내가 쓰는 것: notice.dart(Notice)
// 관련 흐름: [흐름:요구사항분석 3] [흐름:요구사항분석 4] [흐름:요구사항분석 5]
// 수업 개념: [수업:2장 Dart] [수업:11장 구조화된 출력]
import 'notice.dart';

/// 공지 후보 1개 (AI가 판단한 확신도)
class AnalysisCandidate {
  /// 후보 공지 id
  final String noticeId;
  /// 그 공지일 확신도 (0~1)
  final double confidence;

  const AnalysisCandidate({required this.noticeId, required this.confidence});

  factory AnalysisCandidate.fromJson(Map<String, dynamic> json) {
    return AnalysisCandidate(
      noticeId: json['noticeId'] as String? ?? '',
      confidence: (json['confidence'] as num? ?? 0).toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {'noticeId': noticeId, 'confidence': confidence};
}

/// AI가 대화에서 찾은 칸 값 1개 (근거 발화 id 포함)
class AnalyzedField {
  /// 칸에 넣을 값
  final String value;
  /// 값의 확신도 (0~1, 0.7 미만이면 '확인 중')
  final double confidence;
  /// 근거가 된 발화(CallMessage) id
  final String? evidenceMessageId;

  const AnalyzedField({required this.value, required this.confidence, this.evidenceMessageId});

  factory AnalyzedField.fromJson(Map<String, dynamic> json) {
    return AnalyzedField(
      value: json['value'] as String? ?? '',
      confidence: (json['confidence'] as num? ?? 0).toDouble(),
      evidenceMessageId: json['evidenceMessageId'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'value': value,
        'confidence': confidence,
        if (evidenceMessageId != null) 'evidenceMessageId': evidenceMessageId,
      };
}

/// [AI] 분석 결과: intent(요구사항 한 줄), noticeId(찾은 공지), confidence(0~1), candidates, fields(칸 키 → 값),
/// intentChanged(처음 판단이 바뀜), followUpQuestion(더 물어볼 것), notice(양쪽 카드에 보여 줄 공지 내용)
/// source: 'ai'(Gemini) | 'rule'(AI 실패 → 키워드 규칙 대체) | 'script'(CAIN_SCRIPT 대본)
/// fallbackReason: source 'rule'일 때 AI 실패 이유 (noKey·invalidKey·blocked·quota·model·timeout·format·error)
class AnalysisResult {
  final String intent;
  final String? noticeId;
  final double confidence;
  final List<AnalysisCandidate> candidates;
  final Map<String, AnalyzedField> fields;
  final bool intentChanged;
  final String? followUpQuestion;
  final Notice? notice;
  /// [시험:Q29] 결과 출처: 'ai' / 'rule'(AI 실패 → ruleFallback 키워드 규칙) / 'script'
  final String source;
  /// [시험:Q29][시험:Q44] source 'rule'일 때 AI 실패 이유 코드
  final String? fallbackReason;

  const AnalysisResult({
    required this.intent,
    required this.noticeId,
    required this.confidence,
    required this.candidates,
    required this.fields,
    required this.intentChanged,
    this.followUpQuestion,
    this.notice,
    this.source = 'ai',
    this.fallbackReason,
  });

  /// 확신도 0.7 이상이면 확정, 미만이면 '확인 중'
  static const confirmThreshold = 0.7;

  /// [흐름:요구사항분석 5] 서류를 찾았다고 볼 수 있는가: 공지가 있고 확신도 0.7 이상 → 찾은 서류 카드·원본 양식 공개
  /// (대본 B: revealsForm 대사가 확정된 뒤에만 공지가 생긴다 / AI A: Gemini 결과)
  /// [시험:Q27] 이 값이 true면 ApiFormRepository.analyzeConversation이 form/current에 revealed: true를 저장한다
  bool get revealsForm => noticeId != null && confidence >= confirmThreshold;

  // 2주차 factory fromJson: analysis/current 문서 → 객체 (fields는 키 → Map)
  factory AnalysisResult.fromJson(Map<String, dynamic> json) {
    final rawFields = json['fields'] as Map<String, dynamic>? ?? {};
    final rawNotice = json['notice'] as Map<String, dynamic>?;
    return AnalysisResult(
      intent: json['intent'] as String? ?? '',
      noticeId: json['noticeId'] as String?,
      confidence: (json['confidence'] as num? ?? 0).toDouble(),
      candidates: (json['candidates'] as List? ?? const [])
          .map((e) => AnalysisCandidate.fromJson(e as Map<String, dynamic>))
          .toList(),
      fields: rawFields.map((key, value) => MapEntry(key, AnalyzedField.fromJson(value as Map<String, dynamic>))),
      intentChanged: json['intentChanged'] as bool? ?? false,
      followUpQuestion: json['followUpQuestion'] as String?,
      notice: rawNotice == null ? null : Notice.fromJson(rawNotice),
      source: json['source'] as String? ?? 'ai',
      fallbackReason: json['fallbackReason'] as String?,
    );
  }

  // 10장 30쪽: analysis/current에 저장할 Map
  Map<String, dynamic> toJson() {
    return {
      'intent': intent,
      'noticeId': noticeId,
      'confidence': confidence,
      'candidates': candidates.map((c) => c.toJson()).toList(),
      'fields': fields.map((key, value) => MapEntry(key, value.toJson())),
      'intentChanged': intentChanged,
      'followUpQuestion': followUpQuestion,
      if (notice != null) 'notice': notice!.toJson(),
      'source': source,
      if (fallbackReason != null) 'fallbackReason': fallbackReason,
    };
  }

  /// 저장 직전에 공지 내용과 의도 변경 여부를 붙인 새 결과 (나머지 값은 그대로)
  /// source·fallbackReason을 넘기면 바꾸고, 안 넘기면 그대로 둔다
  AnalysisResult withNotice(Notice? notice,
      {required bool intentChanged, String? source, String? fallbackReason}) {
    return AnalysisResult(
      intent: intent,
      noticeId: noticeId,
      confidence: confidence,
      candidates: candidates,
      fields: fields,
      intentChanged: intentChanged,
      followUpQuestion: followUpQuestion,
      notice: notice,
      source: source ?? this.source,
      fallbackReason: fallbackReason ?? this.fallbackReason,
    );
  }
}
