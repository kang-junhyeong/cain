// ===== [구조] script_stt_repository.dart =====
// 역할: [시연 고정] CAIN_SCRIPT=auto 전용 받아쓰기. 마이크 없이 내 역할의 다음 대본 대사를 받아쓰기처럼 흘려보낸다
//       (단어가 하나씩 늘어나는 자막 → 확정 문장). 그 뒤는 실제와 같은 경로(번역 → Firestore 전송 → 상대 재생 → 차례 넘김)
// 계층: Repository (SttRepository 구현)
// 누가 나를 쓰나: main.dart (CAIN_SCRIPT=auto) → CallScreen → CallViewModel
// 관련 흐름: [흐름:시나리오 5] [흐름:통역통화 5]
// 수업 개념: [수업:8장 실시간통신] StreamController + Timer
import 'dart:async';
import '../models/stt_event.dart';
import 'script_repository.dart';
import 'stt_repository.dart';

class ScriptSttRepository implements SttRepository {
  final ScriptRepository _script;
  final String role; // 이 폰의 역할 (kAppRole): 이 화자의 대사만 말한다
  final Duration wordInterval; // 자막 단어가 늘어나는 간격
  int _cursor = 0; // 내 역할 대사 중 다음 차례 (대사를 다 쓰면 더 말하지 않는다. 새 통화에서 reset()으로 처음부터)
  StreamController<SttEvent>? _out;
  Timer? _timer;

  ScriptSttRepository(this._script,
      {required this.role, this.wordInterval = const Duration(milliseconds: 120)});

  @override
  Future<bool> prepare() async => true; // 마이크 권한이 필요 없다

  /// [흐름:시나리오 5] 다음 대사를 단어 단위 자막으로 보내고 마지막에 확정(segment) 1번
  @override
  Stream<SttEvent> start({required String lang}) {
    _timer?.cancel();
    final out = StreamController<SttEvent>();
    _out = out;
    () async {
      final script = await _script.load();
      final mine = script.lines.where((l) => l.speaker == role).toList();
      if (_cursor >= mine.length || _out != out) return; // 대본 끝: 아무 말도 하지 않음
      final line = mine[_cursor];
      _cursor++;
      final words = line.original.split(' ');
      var shown = 0;
      _timer = Timer.periodic(wordInterval, (t) {
        if (_out != out || out.isClosed) {
          t.cancel();
          return;
        }
        shown++;
        if (shown < words.length) {
          out.add(SttEvent.interim(words.take(shown).join(' ')));
        } else {
          t.cancel();
          out.add(SttEvent.segment(line.original));
        }
      });
    }();
    return out.stream;
  }

  @override
  void reset() => _cursor = 0;

  @override
  Future<void> stop() async {
    _timer?.cancel();
    final out = _out;
    _out = null;
    if (out != null && !out.isClosed) unawaited(out.close());
  }
}
