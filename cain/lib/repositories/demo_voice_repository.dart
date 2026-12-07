// ===== [구조] demo_voice_repository.dart =====
// 역할: 키 없이 시연용: 소리 없이 글자 수만큼 기다렸다가 '재생 완료'로 끝나는 Demo 구현. 선택 조건: main.dart에서 CAIN_DEMO=true 또는 CAIN_SCRIPT=auto일 때 DemoVoiceRepository()로 만든다(realVoice).
//       CAIN_SCRIPT가 켜져 있으면(true·auto) ScriptVoiceRepository가 이 구현을 fallback으로 감싼다.
// 계층: Repository
// 누가 나를 쓰나: main.dart(그대로 또는 ScriptVoiceRepository(fallback)로 감싸 Provider<VoiceRepository>.value 등록) → CallViewModel, ApplicationViewModel
// 내가 쓰는 것: dart:async(Timer, Completer), VoiceRepository
// 관련 흐름: [흐름:앱시작 1] [흐름:통역통화 4] [흐름:통역통화 7] [흐름:신청서작성 3]
// 수업 개념: [수업:7장 Provider MVVM] [수업:6장 비동기HTTP]

import 'dart:async';
import 'voice_repository.dart';

/// 키 없이 시험하는 Demo 구현: 소리 없이 '재생 중'이 보이도록 기다리기만 한다.
/// [구조] [수업:7장 Provider MVVM] VoiceRepository의 Demo 구현. 재생 시간만 흉내 내 turn 넘김 흐름을 키 없이 시험한다.
class DemoVoiceRepository implements VoiceRepository {
  // [비동기] 남은 대기 시간 타이머와 완료 신호(Completer). stop()에서 둘 다 정리한다
  Timer? _timer;
  Completer<void>? _done;

  /// [흐름:통역통화 4] [흐름:통역통화 7] [흐름:신청서작성 3] [비동기] 정해진 시간 뒤 완료되는 Future를 돌려준다.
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
    // [비동기] 호출한 ViewModel은 await로 이 Future가 끝날 때(=재생 완료)까지 기다린다
    return done.future;
  }

  /// [비동기] 타이머 취소 + 기다리던 Future를 바로 완료시킨다.
  @override
  Future<void> stop() async {
    _timer?.cancel();
    final done = _done;
    if (done != null && !done.isCompleted) done.complete();
    _done = null;
  }
}
