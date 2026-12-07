// ===== [구조] script_stt_repository.dart =====
// 역할: [시연 고정] CAIN_SCRIPT=auto 받아쓰기 (보험용: 자동 진행, 실제 발화 아님). 마이크를 쓰지 않고, 이 폰 화자(학생 'en' / 담당자 'ko')의
//       다음 대사를 자막(interim)처럼 낱말 단위로 흘려보낸 뒤 확정 문장(segment) 1개로 내보낸다.
//       → CallViewModel의 문장 단위 전송·3초 침묵 차례 끝·재생 확인(ackSegment)이 실제 받아쓰기와 똑같이 돈다.
//       통화 대사(start)와 신청 사유(startReason)는 따로 고른다:
//       - start: 화자의 통화 대사를 대본 순서대로 (최종 대본 7줄: 학생 4개, 담당자 3개). 다 쓰면 notice('scriptEnd') → CallViewModel이 통화 종료
//       - startReason: 언제나 신청 사유 대사 (ApplicationViewModel). 통화가 끝났으므로 통화 대사 위치를 처음으로 되돌린다
//       (12/07 폰 시험: 사유 단계에 통화 첫 대사가 나왔다. 이전 코드는 사유를 학생 통화 대사 목록의 6번째로 두고 같은 위치값을 써서,
//        통화 중 시작 횟수가 하나라도 달라지면 사유 단계가 다른 대사를 골랐다 → 사유는 위치값과 상관없이 고르게 바꿈)
// 계층: Repository
// 누가 나를 쓰나: main.dart(CAIN_SCRIPT=auto) → CallViewModel(start), ApplicationViewModel(startReason)
// 내가 쓰는 것: ScriptRepository(load), SttEvent, Timer
// 관련 흐름: [흐름:시연대본 5] [흐름:통역통화 5] [흐름:신청서작성 3]
// 수업 개념: [수업:7장 Provider MVVM] (SttRepository 계약의 다른 구현) [수업:8장 실시간통신] (StreamController, Timer.periodic)
import 'dart:async';
import '../models/stt_event.dart';
import 'script_repository.dart';
import 'stt_repository.dart';

/// [구조] SttRepository의 대본 구현 [시연 고정] ★ 마이크·네트워크를 쓰지 않는다
class ScriptSttRepository implements SttRepository {
  final ScriptRepository _script;
  final Duration wordInterval; // 자막 낱말 하나가 나타나는 간격

  ScriptSttRepository({required ScriptRepository script, this.wordInterval = const Duration(milliseconds: 180)})
      : _script = script;

  final Map<String, int> _next = {}; // 화자 → 다음 통화 대사 번호 (신청 사유는 여기에 들어가지 않는다)
  StreamController<SttEvent>? _out;
  Timer? _timer;
  String? _pending; // 아직 확정 문장으로 내보내지 않은 이번 대사

  /// 마이크 권한 확인: 마이크를 쓰지 않으므로 언제나 true
  @override
  Future<bool> prepare() async => true; // 마이크 권한 필요 없음

  /// 화자의 통화 대사 목록 (대본 순서)
  Future<List<String>> _callLines(String speaker) async {
    final script = await _script.load();
    return [
      for (final l in script.lines)
        if (l.speaker == speaker) l.original,
    ];
  }

  /// 다음에 말할 통화 대사 (테스트용). 진행하지는 않는다. 다 썼으면 null
  Future<String?> peek(String lang) async {
    final lines = await _callLines(speakerForLang(lang));
    final i = _next[speakerForLang(lang)] ?? 0;
    return i < lines.length ? lines[i] : null;
  }

  /// [흐름:시연대본 5] 통화 대사: 이 화자의 다음 대사. 다 썼으면 'scriptEnd' 알림(→ 통화 종료) 후 처음으로
  @override
  Stream<SttEvent> start({required String lang}) {
    final out = _open();
    () async {
      final speaker = speakerForLang(lang);
      final lines = await _callLines(speaker);
      if (out.isClosed) return;
      final i = _next[speaker] ?? 0;
      if (i >= lines.length) {
        _next[speaker] = 0; // 다음 촬영을 위해 처음으로
        out.add(const SttEvent.notice('scriptEnd'));
        unawaited(out.close());
        return;
      }
      _next[speaker] = i + 1;
      _speak(out, lines[i]);
    }();
    return out.stream;
  }

  /// [흐름:신청서작성 3] 신청 사유: 언제나 대본의 사유 대사. 통화가 끝났으니 통화 대사 위치를 처음으로 (앱을 다시 켜지 않아도 다음 촬영)
  @override
  Stream<SttEvent> startReason({required String lang}) {
    final out = _open();
    () async {
      final script = await _script.load();
      if (out.isClosed) return;
      _next.clear();
      _speak(out, script.reason.original);
    }();
    return out.stream;
  }

  /// 이전 Stream을 닫고 새 Stream을 연다
  StreamController<SttEvent> _open() {
    _timer?.cancel();
    _out?.close();
    final out = StreamController<SttEvent>();
    _out = out;
    return out;
  }

  /// 낱말이 하나씩 늘어나는 자막 → 마지막에 확정 문장
  void _speak(StreamController<SttEvent> out, String text) {
    _pending = text;
    final words = text.split(' ');
    var shown = 0;
    _timer = Timer.periodic(wordInterval, (t) {
      if (out.isClosed) {
        t.cancel();
        return;
      }
      shown++;
      if (shown < words.length) {
        out.add(SttEvent.interim(words.take(shown).join(' ')));
      } else {
        t.cancel();
        _pending = null;
        out.add(SttEvent.segment(text));
      }
    });
  }

  /// 받아쓰기 끝: 남은 대사는 확정 문장으로 내보내고 Stream을 닫는다
  @override
  Future<void> stop() async {
    _timer?.cancel();
    final out = _out;
    _out = null;
    if (out != null && !out.isClosed) {
      // 자막이 다 나오기 전에 [말 끝내기]를 눌러도 대사 전체를 보낸다 (실제 받아쓰기의 stop과 같은 규칙)
      final rest = _pending;
      _pending = null;
      if (rest != null) out.add(SttEvent.segment(rest));
      unawaited(out.close());
    }
  }
}
