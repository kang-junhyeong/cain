// [강의 밖] 번역 결과 검사 + 한 번 재시도(방안 A) 시험. 실제 API는 부르지 않는다.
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
  group('isTranslationValid', () {
    bool ok(String src, String out, String to) =>
        ApiTranslationRepository.isTranslationValid(src, out, to: to);

    test('정상 번역은 통과', () {
      expect(ok('영문 재학증명서도 가능합니다.', 'An English certificate of enrollment is also accepted.', 'en'), isTrue);
      expect(ok('Can I apply for this scholarship?', '이 장학금에 신청할 수 있나요?', 'ko'), isTrue);
    });

    test('고유명사·약어가 섞여도 통과', () {
      expect(ok('Can I get the PDF from CAIN?', 'CAIN에서 PDF를 받을 수 있나요?', 'ko'), isTrue);
      expect(ok('학생지원팀 이메일로 보내 주세요.', 'Please send it to the Student Support Team email.', 'en'), isTrue);
    });

    test('원문을 그대로 돌려주면 실패', () {
      expect(ok('Thank you.', 'Thank you', 'ko'), isFalse);
      expect(ok('감사합니다.', '감사합니다.', 'en'), isFalse);
    });

    test('목표 언어가 아니면 실패', () {
      expect(ok('서류가 필요합니다.', '서류가 필요합니다. (Documents are needed.)', 'en'), isFalse);
      expect(ok('What documents do I need?', 'You need an application form.', 'ko'), isFalse);
    });

    test('빈 답은 실패', () {
      expect(ok('Hello', '', 'ko'), isFalse);
    });
  });

  group('translate 재시도', () {
    test('첫 답이 정상이면 한 번만 호출', () async {
      final ai = _FakeAi(['감사합니다.']);
      final out = await ApiTranslationRepository(ai).translate('Thank you.', from: 'en', to: 'ko');
      expect(out, '감사합니다.');
      expect(ai.calls, 1);
    });

    test('첫 답이 원문 그대로면 한 번 더 요청해 정상 답을 쓴다', () async {
      final ai = _FakeAi(['Thank you.', '감사합니다.']);
      final out = await ApiTranslationRepository(ai).translate('Thank you.', from: 'en', to: 'ko');
      expect(out, '감사합니다.');
      expect(ai.calls, 2);
    });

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
