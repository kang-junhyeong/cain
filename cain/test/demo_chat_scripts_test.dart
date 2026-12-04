// ===== [구조] demo_chat_scripts_test.dart =====
// 역할: DemoChatScripts.match()가 시연 대본 질문에 맞는 답을 돌려주는지, 대본 밖 질문은 null인지 확인하는 단위 테스트
// 계층: 테스트
// 누가 나를 쓰나: flutter test (cain 폴더에서 실행)
// 내가 쓰는 것: repositories/demo_chat_scripts.dart(DemoChatScripts), flutter_test
// 관련 흐름: [흐름:AI도우미 5] (DemoChatRepository가 쓰는 대본)
// 수업 개념: [수업:2장 Dart] [수업:5장 생성형AI]
import 'package:cain/repositories/demo_chat_scripts.dart';
import 'package:flutter_test/flutter_test.dart';

// [AI] [수업:2장 Dart] => 한 줄 함수: 대본에 맞으면 답 문자열, 없으면 null
String? answer(String q) => DemoChatScripts.match(q)?.answer;

// 테스트 진입점: test()마다 설명 문자열과 확인할 내용을 묶는다.
void main() {
  // [AI] 3턴 시연 대본: 학생증 분실 → 결제 기능 없는 학생증 재발급 → 도서관 이용. 답에 핵심 단어가 들어 있는지 확인
  test('3턴 대본', () {
    expect(answer('학생증을 잃어버렸는데 어떻게 해야 해?'), contains('결제 기능'));
    expect(answer('아니, 결제 기능은 없고 학교에서 쓰는 학생증이야. 어디서 재발급받고 뭘 챙겨가야 해?'), contains('증명사진'));
    expect(answer('새 학생증이 나올 때까지 도서관은 어떻게 이용해?'), contains('모바일 학생증'));
  });

  // [AI] 4턴 시연 대본: 재발급 장소(전화번호) → 준비물(수수료)
  test('4턴 대본', () {
    expect(answer('아니, 결제 기능은 없고 학교에서 사용하는 학생증이야. 어디서 다시 발급받아?'), contains('041-123-4567'));
    expect(answer('신청할 때 준비해야 할 게 있어?'), contains('5,000원'));
  });

  // [AI] 증명서 질문·무관한 질문은 대본에 걸리지 않아 null
  test('증명서 질문·무관한 질문은 대본에 안 걸린다', () {
    expect(answer('재학 증명서 어디서 발급해?'), isNull);
    expect(answer('식당 메뉴 알려줘'), isNull);
  });
}
