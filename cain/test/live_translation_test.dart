// [강의 밖] 명시적으로 env.json을 주입한 경우에만 실제 번역 API를 점검한다.
import 'package:flutter_test/flutter_test.dart';
import 'package:cain/services/ai_text_service.dart';
import 'package:cain/repositories/api_translation_repository.dart';

void main() {
  test('live Korean reply translates to each supported student language',
      () async {
    final repository = ApiTranslationRepository(AiTextService());
    for (final lang in ['en', 'zh', 'bn']) {
      final result = await repository.translate('장학금 신청 마감일은 다음 주 금요일입니다.',
          from: 'ko', to: lang);
      // 고정된 시험 문장의 원문이 그대로 반환되지 않아야 한다.
      expect(result, isNotEmpty);
      expect(RegExp(r'[가-힣]').hasMatch(result), isFalse);
      final script = {
        'en': RegExp('[A-Za-z]'),
        'zh': RegExp(r'[\u4e00-\u9fff]'),
        'bn': RegExp(r'[\u0980-\u09ff]')
      }[lang]!;
      expect(script.hasMatch(result), isTrue);
      // 실제 사용자 발화가 아닌 고정 시험 문장만 출력한다.
      // ignore: avoid_print
      print('$lang: $result');
    }
  }, skip: apiKey.isEmpty, timeout: const Timeout(Duration(minutes: 3)));
}
