// ===== [구조] api_stt_repository.dart =====
// 역할: Gemini Live 받아쓰기(LiveSttService)를 문장 단위 이벤트로 바꾸는 실제 구현. 선택 조건: CAIN_STT=live(기본)
//       용어 사전(glossary.json)을 customVocabulary로 넘긴다 = "자주 쓰는 단어를 미리 학습"
// 계층: Repository
// 누가 나를 쓰나: main.dart → CallViewModel
// 내가 쓰는 것: LiveSttService(start·stop·prepare), GlossaryRepository(load), SegmentSplitter(8초 강제 분할)
// 관련 흐름: [흐름:통역통화 5]
// 수업 개념: [수업:7장 Provider MVVM] [수업:8장 실시간통신] [강의 밖]
import 'dart:async';
import '../models/stt_event.dart';
import '../services/live_stt_service.dart';
import 'glossary_repository.dart';
import 'segment_splitter.dart';
import 'stt_repository.dart';

/// [구조] SttRepository의 Api 구현 (Gemini Live)
class LiveSttRepository implements SttRepository {
  final LiveSttService _service;
  final GlossaryRepository _glossary;

  LiveSttRepository({required LiveSttService service, required GlossaryRepository glossary})
      : _service = service,
        _glossary = glossary;

  StreamController<SttEvent>? _out;
  StreamSubscription<SttEvent>? _sub;
  SegmentSplitter? _splitter;
  Timer? _tick;

  @override
  Future<bool> prepare() => _service.prepare();

  /// [흐름:통역통화 5] Live 받아쓰기 시작 → 서버 확정마다 segment, 8초 넘게 확정이 없으면 강제 segment
  @override
  Stream<SttEvent> start({required String lang}) {
    _cleanup();
    final out = StreamController<SttEvent>();
    _out = out;
    final splitter = SegmentSplitter();
    _splitter = splitter;
    () async {
      final terms = await _glossary.load();
      // 말하는 언어 쪽 단어 (100개 이내)
      final vocabulary = {
        // [시연 고정] 말하는 언어의 용어만 보낸다. 영어 화자에게 한국어 용어를 주면 "campus scholarship"이
        // "교내장학금"으로 바뀌어 적히는 것을 연결 점검(tool/live_stt_check.dart)에서 확인했다 (2026-12-07)
        for (final t in terms) lang == 'ko' ? t.ko : t.en,
      }.where((w) => w.isNotEmpty).take(100).toList();
      if (_out != out) return; // 그새 stop됨
      _sub = _service
          .start(languageCode: lang == 'ko' ? 'ko-KR' : 'en-US', vocabulary: vocabulary)
          .listen((e) {
        if (out.isClosed) return;
        switch (e.type) {
          case SttEventType.interim:
            out.add(SttEvent.interim(splitter.onInterim(e.text, DateTime.now())));
          case SttEventType.segment:
            final text = splitter.onFinal(e.text);
            if (text != null) out.add(SttEvent.segment(text));
          case SttEventType.error:
            out.add(e);
        }
      });
      _tick = Timer.periodic(const Duration(seconds: 1), (_) {
        final forced = splitter.tick(DateTime.now());
        if (forced != null && !out.isClosed) out.add(SttEvent.segment(forced));
      });
    }();
    return out.stream;
  }

  /// [흐름:통역통화 6] 받아쓰기 끝: 서비스 stop(마지막 확정까지 받음) → 남은 자막을 마지막 segment로 → 닫기
  @override
  void reset() {} // 통화마다 새로 연결하므로 할 일 없음

  @override
  Future<void> stop() async {
    final out = _out;
    _tick?.cancel();
    await _service.stop();
    await _sub?.cancel();
    final rest = _splitter?.flush();
    if (out != null && !out.isClosed) {
      if (rest != null) out.add(SttEvent.segment(rest));
      // close()의 Future는 듣는 쪽이 구독을 끊을 때 끝날 수 있다 → 기다리면 CallViewModel._endLiveTurn이 멈춘다. 닫기만 한다
      unawaited(out.close());
    }
    _cleanup();
  }

  void _cleanup() {
    _tick?.cancel();
    _tick = null;
    _sub = null;
    _splitter = null;
    _out = null;
  }
}
