// ===== [구조] segment_splitter_test.dart =====
// 역할: 문장 분할기 시험. 서버 확정 = 문장, 8초 넘게 확정이 없으면 강제 분할, 강제로 보낸 앞부분은 다시 보내지 않음,
//       끝낼 때 남은 자막은 마지막 문장으로 내보내는지 확인한다. 시각은 인자로 넣어 실제로 기다리지 않는다.
// 계층: 테스트 (단위 시험)
// 누가 이 파일을 쓰나: flutter test test/segment_splitter_test.dart
// 이 파일이 쓰는 것: SegmentSplitter(onInterim·onFinal·tick·flush) (lib/repositories/segment_splitter.dart)
// 관련 흐름: [흐름:통역통화 5]
// 관련 시험 문제: [시험:Q19] (말한 내용이 문장 단위로 전송되는 순서의 앞 단계)
// 수업 개념: [수업:2장 Dart] [강의 밖] (문장 분할 로직)
import 'package:cain/repositories/segment_splitter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // 기준 시각 t0와, t0에서 몇 초 뒤 시각을 만드는 도우미 at()
  final t0 = DateTime(2026, 12, 7, 12);
  DateTime at(int seconds) => t0.add(Duration(seconds: seconds));

  // 서버 확정(onFinal)이 오면 그 문장을 내보내고, 확정 뒤에는 강제 분할(tick)이 없는지
  test('서버 확정이 오면 그 문장을 내보내고 다음 발화로 넘어간다', () {
    final s = SegmentSplitter();
    expect(s.onInterim('Hello I', at(0)), 'Hello I');
    expect(s.onFinal('Hello, I am Minh.'), 'Hello, I am Minh.');
    expect(s.tick(at(20)), isNull); // 확정 뒤에는 자막이 없으니 강제 분할도 없음
    expect(s.onInterim('I want', at(21)), 'I want');
    expect(s.onFinal('I want to apply.'), 'I want to apply.');
  });

  // 8초 넘게 확정이 없으면 tick이 지금 자막을 한 문장으로 자르고, 그 앞부분은 뒤 자막·확정에서 빠지는지
  test('8초 넘게 확정이 없으면 지금 자막을 강제로 한 문장으로 자른다', () {
    final s = SegmentSplitter();
    s.onInterim('I would like to ask', at(0));
    expect(s.tick(at(7)), isNull);
    s.onInterim('I would like to ask about the scholarship', at(8));
    expect(s.tick(at(8)), 'I would like to ask about the scholarship');
    // 강제로 보낸 앞부분은 자막·확정에서 빠진다 (같은 말이 두 번 전송되지 않음)
    expect(s.onInterim('I would like to ask about the scholarship and the deadline', at(9)), 'and the deadline');
    expect(s.onFinal('I would like to ask about the scholarship and the deadline'), 'and the deadline');
  });

  // 강제 분할한 앞부분과 같은 확정이 오면 빈 문장을 내보내지 않는지(null)
  test('강제 분할 뒤 확정이 앞부분과 같으면 빈 문장은 내보내지 않는다', () {
    final s = SegmentSplitter();
    s.onInterim('Thank you', at(0));
    expect(s.tick(at(9)), 'Thank you');
    expect(s.onFinal('Thank you'), isNull);
  });

  // flush가 확정되지 않은 남은 자막을 마지막 문장으로 내보내고 두 번째는 null인지
  test('끝낼 때 확정되지 않은 자막이 남으면 마지막 문장으로', () {
    final s = SegmentSplitter();
    s.onInterim('One more question', at(0));
    expect(s.flush(), 'One more question');
    expect(s.flush(), isNull);
  });
}
