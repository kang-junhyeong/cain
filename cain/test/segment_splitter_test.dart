// [흐름:통역통화 5] 문장 분할기: 서버 확정 = 문장, 8초 넘게 확정이 없으면 강제 분할, 강제로 보낸 앞부분은 다시 보내지 않음
import 'package:cain/repositories/segment_splitter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final t0 = DateTime(2026, 12, 7, 12);
  DateTime at(int seconds) => t0.add(Duration(seconds: seconds));

  test('서버 확정이 오면 그 문장을 내보내고 다음 발화로 넘어간다', () {
    final s = SegmentSplitter();
    expect(s.onInterim('Hello I', at(0)), 'Hello I');
    expect(s.onFinal('Hello, I am Minh.'), 'Hello, I am Minh.');
    expect(s.tick(at(20)), isNull); // 확정 뒤에는 자막이 없으니 강제 분할도 없음
    expect(s.onInterim('I want', at(21)), 'I want');
    expect(s.onFinal('I want to apply.'), 'I want to apply.');
  });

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

  test('강제 분할 뒤 확정이 앞부분과 같으면 빈 문장은 내보내지 않는다', () {
    final s = SegmentSplitter();
    s.onInterim('Thank you', at(0));
    expect(s.tick(at(9)), 'Thank you');
    expect(s.onFinal('Thank you'), isNull);
  });

  test('끝낼 때 확정되지 않은 자막이 남으면 마지막 문장으로', () {
    final s = SegmentSplitter();
    s.onInterim('One more question', at(0));
    expect(s.flush(), 'One more question');
    expect(s.flush(), isNull);
  });
}
