// ===== [구조] translation_check_test.dart =====
// 역할: 번역 결과 검사 + 한 번 재시도(방안 A) 시험. 실제 API는 부르지 않는다(가짜 AiTextService).
//       원문 그대로·목표 언어가 아님·빈 답은 실패로 보고, 첫 답이 실패면 한 번 더 요청, 두 번 다 실패면 FormatException인지 확인한다.
// 계층: 테스트 (단위 시험)
// 누가 이 파일을 쓰나: flutter test test/translation_check_test.dart
// 이 파일이 쓰는 것: ApiTranslationRepository(translate, static isTranslationValid) (lib/repositories/api_translation_repository.dart), AiTextService.ask (lib/services/ai_text_service.dart)
// 관련 흐름: [흐름:통역통화 6]
// 관련 시험 문제: [시험:Q19] (TranslationRepository.translate) [시험:Q06] (Repository 계약의 Api 구현)
// 수업 개념: [수업:5장 생성형AI] [수업:7장 Provider MVVM] (Service를 가짜로 바꿔 Repository 시험) [강의 밖] (번역 결과 검사·재시도)
import 'package:flutter_test/flutter_test.dart';
import 'package:cain/services/ai_text_service.dart';
import 'package:cain/repositories/api_translation_repository.dart';

/// 정해 둔 답을 차례대로 돌려주는 가짜 AiTextService
class _FakeAi extends AiTextService {
  _FakeAi(this.answers);
  final List<String> answers;
  int calls = 0;

  @override
  Future<String> ask(String prompt,
          {int maxOutputTokens = 300, Map<String, dynamic>? responseSchema}) async =>
      answers[calls++];
}

void main() {
  // 번역 결과 검사 함수(isTranslationValid) 시험 모음
  group('isTranslationValid', () {
    // 검사 도우미: 원문 src, 번역 out, 목표 언어 to
    bool ok(String src, String out, String to) =>
        ApiTranslationRepository.isTranslationValid(src, out, to: to);

    // 영어↔한국어 정상 번역은 통과하는지
    test('정상 번역은 통과', () {
      expect(ok('영문 재학증명서도 가능합니다.', 'An English certificate of enrollment is also accepted.', 'en'), isTrue);
      expect(ok('Can I apply for this scholarship?', '이 장학금에 신청할 수 있나요?', 'ko'), isTrue);
    });

    // CAIN·PDF 같은 고유명사·약어가 섞여도 통과하는지
    test('고유명사·약어가 섞여도 통과', () {
      expect(ok('Can I get the PDF from CAIN?', 'CAIN에서 PDF를 받을 수 있나요?', 'ko'), isTrue);
      expect(ok('학생지원팀 이메일로 보내 주세요.', 'Please send it to the Student Support Team email.', 'en'), isTrue);
    });

    // 원문을 그대로 돌려준 답은 실패로 보는지
    test('원문을 그대로 돌려주면 실패', () {
      expect(ok('Thank you.', 'Thank you', 'ko'), isFalse);
      expect(ok('감사합니다.', '감사합니다.', 'en'), isFalse);
    });

    // 원문 언어(한글)가 섞였거나 목표 언어로 쓰이지 않은 답은 실패로 보는지
    test('목표 언어가 아니면 실패', () {
      expect(ok('서류가 필요합니다.', '서류가 필요합니다. (Documents are needed.)', 'en'), isFalse);
      expect(ok('What documents do I need?', 'You need an application form.', 'ko'), isFalse);
    });

    // 빈 답은 실패로 보는지
    test('빈 답은 실패', () {
      expect(ok('Hello', '', 'ko'), isFalse);
    });
  });

  // translate의 한 번 재시도 시험 모음
  group('translate 재시도', () {
    // 첫 답이 정상이면 AI를 한 번만 부르는지
    test('첫 답이 정상이면 한 번만 호출', () async {
      final ai = _FakeAi(['감사합니다.']);
      final out = await ApiTranslationRepository(ai).translate('Thank you.', from: 'en', to: 'ko');
      expect(out, '감사합니다.');
      expect(ai.calls, 1);
    });

    // 첫 답이 원문 그대로면 한 번 더 요청해 두 번째 정상 답을 쓰는지
    test('첫 답이 원문 그대로면 한 번 더 요청해 정상 답을 쓴다', () async {
      final ai = _FakeAi(['Thank you.', '감사합니다.']);
      final out = await ApiTranslationRepository(ai).translate('Thank you.', from: 'en', to: 'ko');
      expect(out, '감사합니다.');
      expect(ai.calls, 2);
    });

    // 두 번 다 검사에 실패하면 FormatException을 던지는지(호출은 2번)
    test('두 번 다 실패하면 오류를 던진다', () async {
      final ai = _FakeAi(['서류가 필요합니다.', '서류가 필요합니다.']);
      await expectLater(
        ApiTranslationRepository(ai).translate('서류가 필요합니다.', from: 'ko', to: 'en'),
        throwsFormatException,
      );
      expect(ai.calls, 2);
    });
  });
}
