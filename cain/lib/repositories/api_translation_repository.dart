import 'dart:convert';
import '../models/application_form.dart';
import '../models/call_message.dart';
import '../models/call_summary.dart';
import '../services/ai_text_service.dart';
import 'translation_repository.dart';

/// AiTextService로 번역하는 실제 구현 (GEMINI_API_KEY가 있을 때)
class ApiTranslationRepository implements TranslationRepository {
  final AiTextService _service;

  ApiTranslationRepository(this._service);

  // [강의 밖] 언어 코드를 지시문용 이름으로 바꿈. 이유: "en 문장을 ko로"보다 지시가 분명함
  static const _names = {'en': '영어', 'ko': '한국어', 'zh': '중국어', 'bn': '벵골어'};

  @override
  Future<String> translate(String text, {required String from, required String to}) async {
    final fromName = _names[from] ?? from;
    final toName = _names[to] ?? to;
    // 시나리오 03 "CAIN은 대신 답변하지 않는다"를 지키는 지시문
    final translated = await _service.ask(
      '다음 $fromName 문장을 $toName로 번역만 해. 답변·설명·추가 문장 금지.\n$text',
    );
    return translated.trim();
  }

  @override
  Future<CallSummary> summarize(List<CallMessage> messages, {required String lang}) async {
    if (messages.isEmpty) throw StateError('no messages');
    final langName = _names[lang] ?? lang;
    final dialog = messages.map((m) {
      final speaker = m.speaker == 'student' ? '학생' : '담당자';
      return '$speaker: ${m.original} (번역: ${m.translated})';
    }).join('\n');
    final answer = await _service.ask(
      '다음은 장학금 담당 부서와 외국인 유학생의 통화 내용이야.\n'
      '대화에 나온 내용만 근거로 아래 5개 키를 가진 JSON 객체 하나만 답해.\n'
      '설명·코드 블록·다른 문장은 쓰지 마. 값은 $langName로 쓰고, 대화에 없는 항목은 빈 문자열로 둬.\n'
      '키: eligibility(신청 대상 여부), documents(준비 서류), formLocation(신청서 위치), '
      'submitMethod(제출 방법), deadline(마감)\n'
      '대화:\n$dialog',
      maxOutputTokens: 600,
    );
    return CallSummary.fromJson(_decodeObject(answer));
  }

  @override
  Future<ReasonDraft> polishReason(String text, {required String from}) async {
    final fromName = _names[from] ?? from;
    // 장면 06: "학생이 말하지 않은 사실은 쓰지 말 것" (임의 작성 금지)
    final answer = await _service.ask(
      '학생이 말한 내용만 사용해 장학금 신청 사유를 한국어 2~3문장으로 정리하고, '
      '그 한국어를 다시 영어로 번역해 JSON {korean, backTranslation}으로만 답해. '
      '학생이 말하지 않은 사실은 쓰지 마.\n'
      '학생 발화($fromName): $text',
      maxOutputTokens: 400,
    );
    return ReasonDraft.fromJson(_decodeObject(answer));
  }

  /// AI 답에서 JSON 객체 하나를 꺼낸다. 실패하면 FormatException → 화면에서 오류 문구 + [다시 시도]
  Map<String, dynamic> _decodeObject(String answer) {
    // [강의 밖] 모델이 ```json 코드 블록으로 감싸는 경우가 있어 앞뒤 ``` 표시만 지운다
    var text = answer.trim();
    if (text.startsWith('```')) {
      text = text.replaceFirst(RegExp(r'^```[a-zA-Z]*'), '');
      if (text.endsWith('```')) text = text.substring(0, text.length - 3);
    }
    // 5장 jsonDecode
    final data = jsonDecode(text.trim());
    if (data is! Map<String, dynamic>) throw const FormatException('answer is not an object');
    return data;
  }
}
