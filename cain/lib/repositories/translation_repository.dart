/// 번역 계약 (Demo / Api 구현 교체, 기존 ChatRepository와 같은 방식)
/// from·to는 언어 코드 'en' / 'ko'
abstract class TranslationRepository {
  Future<String> translate(String text, {required String from, required String to});
}
