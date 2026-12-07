// ===== [구조] live_translation_test.dart =====
// 역할: 실제 Gemini 번역 API 점검 (선택 실행). env.json으로 키를 넣은 경우에만 돌고, 키가 없으면 skip 된다.
//       한국어 고정 문장을 en·zh·bn으로 번역해 한글이 남지 않고 대상 언어 글자가 나오는지 확인한다.
// 계층: 테스트 (실제 API를 부르는 점검용)
// 누가 이 파일을 쓰나: flutter test --dart-define-from-file=env.json test/live_translation_test.dart (키 없이 flutter test만 하면 skip)
// 이 파일이 쓰는 것: ApiTranslationRepository.translate (lib/repositories/api_translation_repository.dart), AiTextService·apiKey (lib/services/ai_text_service.dart)
// 관련 흐름: [흐름:통역통화 6]
// 관련 시험 문제: [시험:Q37] (Gemini 텍스트 호출, API 키 String.fromEnvironment)
// 수업 개념: [수업:5장 생성형AI] [수업:6장 비동기HTTP] [강의 밖] (실제 API 점검 테스트)
import 'package:flutter_test/flutter_test.dart';
import 'package:cain/services/ai_text_service.dart';
import 'package:cain/repositories/api_translation_repository.dart';

void main() {
  // 실제 API로 한국어 문장이 각 학생 언어(en·zh·bn)로 번역되는지 (apiKey가 비면 skip, 제한 시간 3분)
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
