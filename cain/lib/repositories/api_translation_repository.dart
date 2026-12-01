import '../services/ai_text_service.dart';
import 'translation_repository.dart';

/// AiTextService로 번역하는 실제 구현 (OPENAI_API_KEY가 있을 때)
class ApiTranslationRepository implements TranslationRepository {
  final AiTextService _service;

  ApiTranslationRepository(this._service);

  // [강의 밖] 언어 코드를 지시문용 이름으로 바꿈. 이유: "en 문장을 ko로"보다 지시가 분명함
  static const _names = {'en': '영어', 'ko': '한국어'};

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
}
