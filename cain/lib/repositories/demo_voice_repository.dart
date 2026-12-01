import 'dart:async';
import 'voice_repository.dart';

/// 키 없이 시험하는 Demo 구현: 소리 없이 '재생 중'이 보이도록 기다리기만 한다.
class DemoVoiceRepository implements VoiceRepository {
  Timer? _timer;
  Completer<void>? _done;

  @override
  Future<void> speak(String text, {required String lang}) {
    stop(); // 이전 재생이 남아 있으면 끝낸다
    // 글자 수 × 80ms, 최소 1.5초, 최대 5초
    final ms = (text.length * 80).clamp(1500, 5000);
    // [강의 밖] Future.delayed 대신 Timer + Completer.
    // 이유: stop()(화면 나가기·취소) 때 남은 시간을 기다리지 않고 바로 끝내기 위해.
    final done = Completer<void>();
    _done = done;
    _timer = Timer(Duration(milliseconds: ms), () {
      if (!done.isCompleted) done.complete();
    });
    return done.future;
  }

  @override
  Future<void> stop() async {
    _timer?.cancel();
    final done = _done;
    if (done != null && !done.isCompleted) done.complete();
    _done = null;
  }
}
