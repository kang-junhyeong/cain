// ===== [구조] device_stt_repository.dart =====
// 역할: 폰 음성 인식(SpeechService, speech_to_text)을 받아쓰기 계약(SttRepository) 모양으로 바꾼 구현.
//       Live 연결이 실패했을 때 FallbackSttRepository가 이 구현으로 바꿔 끼운다.
//       차례 하나 = 문장 하나: 말하는 동안 interim(자막)만 내보내고, stop() 때 지금까지 문장 전체를 segment 1개로 내보낸다
//       → CallViewModel의 문장 단위 전송·차례 넘김(sendSegment → finishTurn → ackSegment)이 그대로 쓰인다
// 계층: Repository
// 누가 나를 쓰나: FallbackSttRepository(fallback으로 받음. main.dart에서 DeviceSttRepository(SpeechService())로 만든다), 테스트
// 내가 쓰는 것: SpeechService(prepare·start·stop), SttEvent
// 관련 흐름: [흐름:통역통화 5] [흐름:통역통화 6]
// 수업 개념: [수업:9장 장치연결] [수업:8장 실시간통신] [수업:7장 Provider MVVM]
import 'dart:async';
import '../models/stt_event.dart';
import '../services/speech_service.dart';
import 'stt_repository.dart';

/// [구조] SttRepository의 폰 음성 인식 구현
// [시험:Q39] Live 연결 실패 시 FallbackSttRepository가 바꿔 끼우는 구현 (SpeechService = speech_to_text)
class DeviceSttRepository implements SttRepository {
  final SpeechService _speech;

  DeviceSttRepository(this._speech);

  StreamController<SttEvent>? _out;
  String _confirmed = ''; // 안드로이드가 듣기를 끊었다가 다시 시작할 때 앞부분 보관 (CallViewModel._onStatus와 같은 방식)
  String _current = '';
  String _localeId = 'en_US';
  Timer? _restart;

  /// 마이크 권한 확인 + speech_to_text initialize (SpeechService.prepare)
  @override
  Future<bool> prepare() => _speech.prepare();

  /// [흐름:통역통화 5] 9장 27~28쪽 listen + partialResults → interim 이벤트
  /// [흐름:신청서작성 3] 신청 사유 받아쓰기 = 통화 받아쓰기와 같다
  @override
  Stream<SttEvent> startReason({required String lang}) => start(lang: lang);

  /// [흐름:통역통화 5] 받아쓰기 시작: 이전 Stream을 닫고 새 Stream을 만든 뒤 _listen (언어 'ko'면 ko_KR, 그 밖은 en_US)
  @override
  Stream<SttEvent> start({required String lang}) {
    _restart?.cancel();
    _out?.close();
    final out = StreamController<SttEvent>();
    _out = out;
    _confirmed = '';
    _current = '';
    _localeId = lang == 'ko' ? 'ko_KR' : 'en_US';
    _listen(out);
    return out.stream;
  }

  /// SpeechService.start로 듣기 시작. 자막은 interim으로, 'done'이면 0.5초 뒤 앞부분을 보관하고 다시 듣는다
  Future<void> _listen(StreamController<SttEvent> out) async {
    await _speech.start(
      onText: (words, isFinal) {
        if (out.isClosed || words.trim().isEmpty) return;
        _current = '$_confirmed $words'.trim();
        out.add(SttEvent.interim(_current));
      },
      // 9장 30쪽: 'done'이면 0.5초 뒤 다시 듣기 (2~3초 쉼에 안드로이드가 스스로 끝내는 것 보완)
      onStatus: (status) {
        if (status != 'done' || out.isClosed || _out != out) return;
        _restart?.cancel();
        _restart = Timer(const Duration(milliseconds: 500), () {
          if (out.isClosed || _out != out || _speech.speech.isListening) return;
          _confirmed = _current;
          _listen(out);
        });
      },
      localeId: _localeId,
      onError: () {
        if (!out.isClosed) out.add(const SttEvent.error('device speech recognition failed'));
      },
    );
  }

  /// [흐름:통역통화 6] 듣기 끝: 지금까지 문장 전체를 segment 1개로 내보내고 닫는다
  @override
  Future<void> stop() async {
    _restart?.cancel();
    final out = _out;
    _out = null;
    await _speech.stop();
    if (out != null && !out.isClosed) {
      if (_current.trim().isNotEmpty) out.add(SttEvent.segment(_current.trim()));
      unawaited(out.close()); // LiveSttRepository와 같이 close를 기다리지 않는다
    }
    _confirmed = '';
    _current = '';
  }
}
