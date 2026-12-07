// ===== [구조] fallback_stt_repository.dart =====
// 역할: 받아쓰기 자동 전환. 기본은 Gemini Live(primary)를 쓰고, Live가 오류(첫 연결 실패, 재연결 5번 실패)를 내면
//       기다리지 않고 그 자리에서 폰 음성 인식(fallback, DeviceSttRepository)으로 바꿔 같은 Stream에 이어 붙인다.
//       한 번 바뀌면 앱을 다시 켤 때까지 폰 음성 인식을 쓴다(이번 통화·다음 통화 모두). 계약(SttRepository)은 그대로다.
//       전환할 때 SttEvent.notice('switched')를 내보내 통화 화면에 "기본 음성 인식으로 전환"을 한 줄 표시한다.
// 계층: Repository
// 누가 나를 쓰나: main.dart(Provider<SttRepository>.value) → CallViewModel
// 내가 쓰는 것: SttRepository 2개(LiveSttRepository, DeviceSttRepository), SttEvent
// 관련 흐름: [흐름:통역통화 5]
// 수업 개념: [수업:7장 Provider MVVM] (abstract 계약 + 구현 교체) [수업:8장 실시간통신] (Stream 이어 붙이기) [강의 밖]
import 'dart:async';
import '../models/stt_event.dart';
import 'stt_repository.dart';

/// [구조] [강의 밖] 두 구현을 감싸 실패하면 바꿔 끼우는 SttRepository
class FallbackSttRepository implements SttRepository {
  final SttRepository _primary;
  final SttRepository _fallback;

  FallbackSttRepository({required SttRepository primary, required SttRepository fallback})
      : _primary = primary,
        _fallback = fallback;

  bool _switched = false; // true면 폰 음성 인식 사용 중
  bool get switched => _switched;
  _Turn? _turn; // 지금 받아쓰는 차례 하나

  @override
  Future<bool> prepare() => _switched ? _fallback.prepare() : _primary.prepare();

  /// [흐름:통역통화 5] 받아쓰기 시작: 지금 쓰는 구현의 이벤트를 그대로 넘긴다. primary 오류면 fallback으로 바꿔 이어 간다
  /// [흐름:신청서작성 3] 신청 사유 받아쓰기 = 통화 받아쓰기와 같다
  @override
  Stream<SttEvent> startReason({required String lang}) => _begin(lang, reason: true);

  @override
  Stream<SttEvent> start({required String lang}) => _begin(lang, reason: false);

  Stream<SttEvent> _begin(String lang, {required bool reason}) {
    _turn?.sub?.cancel();
    final turn = _Turn(StreamController<SttEvent>(), lang, reason);
    _turn = turn;
    if (_switched) {
      turn.out.add(const SttEvent.notice('switched')); // 이번 차례도 기본 음성 인식이라는 표시
      _pipe(turn, _fallback);
    } else {
      _pipe(turn, _primary);
    }
    return turn.out.stream;
  }

  void _pipe(_Turn turn, SttRepository repo) {
    turn.active = repo;
    turn.sub = (turn.reason ? repo.startReason(lang: turn.lang) : repo.start(lang: turn.lang)).listen(
      (e) {
        if (turn.out.isClosed) return;
        if (e.type == SttEventType.error && identical(repo, _primary) && !turn.stopping) {
          _switchToFallback(turn);
          return;
        }
        turn.out.add(e);
      },
      onDone: () {
        // 지금 쓰는 구현의 Stream이 끝났을 때만 닫는다 (전환 중에 primary가 닫히는 것은 무시)
        if (identical(turn.active, repo) && !turn.out.isClosed) turn.out.close();
      },
    );
  }

  /// Live 실패 → 바로 폰 음성 인식으로. primary는 뒤에서 정리한다
  void _switchToFallback(_Turn turn) {
    _switched = true;
    final old = turn.sub;
    turn.sub = null;
    turn.active = _fallback;
    turn.out.add(const SttEvent.notice('switched'));
    // 이전 구독의 cancel()은 기다리지 않는다: 이미 끝난 Stream이면 그 Future가 끝나지 않을 수 있다 (demo_flow_test에서 확인)
    unawaited(old?.cancel());
    unawaited(() async {
      try {
        // 마이크를 폰 음성 인식에 넘기기 전에 Live 녹음을 멈춘다. 최대 2초만 기다린다
        await _primary.stop().timeout(const Duration(seconds: 2));
      } catch (_) {} // 정리 실패·시간 초과는 무시 (이미 연결이 끊긴 상태)
      if (turn.out.isClosed) return;
      if (turn.stopping) {
        // 전환 중에 차례가 끝났다: 받아쓸 것이 없으니 닫기만 한다
        unawaited(turn.out.close());
        return;
      }
      _pipe(turn, _fallback);
    }());
  }

  /// [흐름:통역통화 6] 지금 쓰는 구현을 stop (남은 문장은 그 구현이 segment로 내보낸 뒤 Stream을 닫는다)
  @override
  Future<void> stop() async {
    final turn = _turn;
    if (turn == null) return;
    turn.stopping = true;
    if (turn.sub == null) return; // 전환 중: _switchToFallback이 닫는다
    await turn.active?.stop();
  }
}

/// 차례 하나의 출력 Stream과 지금 연결된 구현
class _Turn {
  final StreamController<SttEvent> out;
  final String lang;
  SttRepository? active;
  StreamSubscription<SttEvent>? sub;
  bool stopping = false;

  final bool reason; // 신청 사유 받아쓰기 (구현에 startReason으로 넘긴다)

  _Turn(this.out, this.lang, this.reason);
}
