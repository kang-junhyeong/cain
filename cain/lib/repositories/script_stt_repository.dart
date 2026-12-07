// ===== [구조] script_stt_repository.dart =====
// 역할: [시연 고정] CAIN_SCRIPT=auto 받아쓰기. 마이크를 쓰지 않고, 이 폰 화자(학생 'en' / 담당자 'ko')의 다음 대사를
//       자막(interim)처럼 낱말 단위로 흘려보낸 뒤 확정 문장(segment) 1개로 내보낸다.
//       → CallViewModel의 문장 단위 전송·3초 침묵 차례 끝·재생 확인(ackSegment)이 실제 받아쓰기와 똑같이 돈다.
//       학생 쪽 순서: 통화 대사 5개 → 신청 사유(ApplicationViewModel) → 처음으로.
//       담당자 쪽: 통화 대사 4개 → 다음 차례에 notice('scriptEnd') → CallViewModel이 통화 종료 → 처음으로 (중간에 멈춘 촬영은 앱 재시작)
// 계층: Repository
// 누가 나를 쓰나: main.dart(CAIN_SCRIPT=auto) → CallViewModel, ApplicationViewModel(신청 사유)
// 내가 쓰는 것: ScriptRepository(load), SttEvent, Timer
// 관련 흐름: [흐름:시연대본 5] [흐름:통역통화 5]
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

  final Map<String, int> _next = {}; // 화자 → 다음 대사 번호
  StreamController<SttEvent>? _out;
  Timer? _timer;
  String? _pending; // 아직 확정 문장으로 내보내지 않은 이번 대사

  @override
  Future<bool> prepare() async => true; // 마이크 권한 필요 없음

  /// 화자의 대사 목록: 통화 대사(대본 순서) + 학생은 마지막에 신청 사유
  Future<List<String>> _linesFor(String speaker) async {
    final script = await _script.load();
    return [
      for (final l in script.lines)
        if (l.speaker == speaker) l.original,
      if (speaker == 'student') script.reason.original,
    ];
  }

  /// 다음에 말할 대사 (테스트용). 진행하지는 않는다. 다 썼으면 null
  Future<String?> peek(String lang) async {
    final lines = await _linesFor(speakerForLang(lang));
    final i = _next[speakerForLang(lang)] ?? 0;
    return i < lines.length ? lines[i] : null;
  }

  @override
  Stream<SttEvent> start({required String lang}) {
    _timer?.cancel();
    _out?.close();
    final out = StreamController<SttEvent>();
    _out = out;
    () async {
      final speaker = speakerForLang(lang);
      final lines = await _linesFor(speaker);
      if (out.isClosed) return;
      final i = _next[speaker] ?? 0;
      if (i >= lines.length) {
        // 이 화자의 대사를 다 썼다: 'scriptEnd' 알림 → CallViewModel이 통화를 끝낸다. 다음 촬영을 위해 처음으로
        _next[speaker] = 0;
        out.add(const SttEvent.notice('scriptEnd'));
        unawaited(out.close());
        return;
      }
      // 학생은 마지막(신청 사유)까지 쓰면 바로 처음으로 → 앱을 다시 켜지 않아도 다음 촬영 가능
      _next[speaker] = speaker == 'student' && i + 1 >= lines.length ? 0 : i + 1;
      final text = lines[i];
      _pending = text;
      final words = text.split(' ');
      var shown = 0;
      // 낱말이 하나씩 늘어나는 자막 → 마지막에 확정 문장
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
    }();
    return out.stream;
  }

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
