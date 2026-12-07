// ===== [구조] live_stt_service.dart =====
// 역할: 마이크 PCM16 16kHz mono 연속 스트림(record) → Gemini Live 받아쓰기 WebSocket → 자막·확정 이벤트
//       말하는 동안 마이크를 한 번도 멈추지 않는다(안드로이드 음성 인식처럼 2~3초 쉼에 꺼지지 않음).
// 계층: Service (장치·네트워크 호출만. 문장 나누기는 LiveSttRepository)
// 누가 나를 쓰나: LiveSttRepository(repositories/api_stt_repository.dart: prepare·start·stop)
//   ← main.dart가 CAIN_SCRIPT=auto가 아니면 항상 만들어 FallbackSttRepository의 primary로 넘긴다 (CallScreen이 CAIN_STT=live(kLiveStt)일 때만 CallViewModel에 넘김)
// 내가 쓰는 것: record(AudioRecorder.startStream) [강의 밖], dart:io WebSocket [강의 밖], ai_text_service.dart의 apiKey,
//   gemini_models.dart(geminiLiveSttModel), file_mic_service.dart(FileMicService, CAIN_MIC=file 자체 테스트), models/stt_event.dart(SttEvent)
// 관련 흐름: [흐름:통역통화 5]
// 수업 개념: [수업:8장 실시간통신(Stream·WebSocket)] [수업:9장 장치연결] [강의 밖]
//
// 동작 요약
// 1) 연결: wss://…BidiGenerateContent?key=… → setup(model, responseModalities TEXT, inputAudioTranscription{languageCodes, customVocabulary, mode})
// 2) 오디오: 약 100ms(3200바이트)씩 base64 → {realtimeInput: {audio: {data, mimeType: audio/pcm;rate=16000}}}
// 3) 수신: serverContent.interimInputTranscription.text → 자막 / serverContent.inputTranscription.text → 확정 문장
// 4) 세션은 최대 10분: 9분(또는 서버 goAway)에 새 세션을 연다. 그동안 오디오는 버퍼에 모았다가 새 세션에 보낸다(손실 0)
// 5) 네트워크 오류: 0.5→1→2→4→8초 지수 백오프로 재연결, 그동안 오디오 버퍼링(최대 30초). 5번 실패하면 error 이벤트
// 6) stop(): 마이크 정지 → 남은 오디오 + audioStreamEnd → 마지막 확정을 1.5초 기다린 뒤 닫는다
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:record/record.dart';
import '../models/stt_event.dart';
import 'ai_text_service.dart';
import 'gemini_models.dart';
import 'file_mic_service.dart';

/// [강의 밖] [통신] 실시간 받아쓰기 서비스: 마이크 Stream → Gemini Live WebSocket → SttEvent Stream
// [시험:Q39] 실시간 받아쓰기: AudioRecorder.startStream(16kHz PCM) → WebSocket.connect(Gemini Live) → interim·segment 수신
class LiveSttService {
  // [자체 테스트 전용] CAIN_MIC=file이면 실제 마이크 대신 대사 음성 파일 (null이면 실제 마이크 = 촬영 빌드)
  final FileMicService? _fileMic;
  LiveSttService({FileMicService? fileMic}) : _fileMic = fileMic;
  bool _reason = false; // 이번 받아쓰기가 신청 사유인지 (가상 마이크가 사유 음성을 고른다)

  static const _url = 'wss://generativelanguage.googleapis.com/ws/'
      'google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent';
  static const _chunkBytes = 3200; // 16000Hz × 2바이트 × 0.1초
  static const _maxBuffered = 300; // 30초 분량
  static const _rollover = Duration(minutes: 9);

  final AudioRecorder _recorder = AudioRecorder();
  StreamSubscription<Uint8List>? _micSub;
  StreamController<SttEvent>? _out;
  _LiveSession? _active;
  final List<Uint8List> _pending = []; // 세션이 준비되지 않았을 때(전환·재연결) 모아 두는 오디오
  final BytesBuilder _chunk = BytesBuilder(copy: false);
  Timer? _rolloverTimer;
  Timer? _aliveLog;
  bool _running = false;
  bool _connecting = false;
  bool _everReady = false; // 이번 start() 뒤 세션이 한 번이라도 준비됐는지
  int _retry = 0;
  int _sentChunks = 0;
  String _languageCode = 'en-US';
  List<String> _vocabulary = const [];
  final Stopwatch _clock = Stopwatch();

  /// 마이크 권한 (처음이면 요청)
  Future<bool> prepare() async => _fileMic != null || await _recorder.hasPermission();

  /// [흐름:통역통화 5] 연속 받아쓰기 시작. 반환 Stream: interim(자막) / segment(서버 확정) / error
  Stream<SttEvent> start({required String languageCode, required List<String> vocabulary, bool reason = false}) {
    _reason = reason;
    _out?.close();
    _out = StreamController<SttEvent>();
    _running = true;
    _retry = 0;
    _everReady = false;
    _sentChunks = 0;
    _pending.clear();
    _chunk.clear();
    _languageCode = languageCode;
    _vocabulary = vocabulary;
    _clock
      ..reset()
      ..start();
    _openSession();
    _startMic();
    // 완료 기준 확인용 로그: 말하는 동안 5초마다 마이크 조각 수가 계속 늘어야 한다
    _aliveLog?.cancel();
    _aliveLog = Timer.periodic(const Duration(seconds: 5), (_) {
      debugPrint('[LiveSTT] mic alive t=${_clock.elapsed.inSeconds}s chunks=$_sentChunks '
          'pending=${_pending.length} session=${_active == null ? 'none' : 'ok'}');
    });
    return _out!.stream;
  }

  /// 마이크(또는 가상 마이크) Stream을 열어 _onAudio로 구독한다. 실패하면 error 이벤트
  Future<void> _startMic() async {
    try {
      final fileMic = _fileMic;
      final stream = fileMic != null
          ? await fileMic.open(_languageCode, reason: _reason) // [자체 테스트 전용] 가상 마이크
          // [시험:Q39] record 패키지 AudioRecorder.startStream: PCM16, sampleRate 16000(16kHz), mono 연속 스트림
          : await _recorder.startStream(const RecordConfig(
              encoder: AudioEncoder.pcm16bits,
              sampleRate: 16000,
              numChannels: 1,
              echoCancel: true, // 상대 폰 스피커 소리가 덜 들어오게
              noiseSuppress: true,
            ));
      if (!_running) {
        await _recorder.stop();
        return;
      }
      _micSub = stream.listen(_onAudio);
    } catch (e) {
      _emitError('mic: $e');
    }
  }

  /// 마이크 바이트를 100ms 조각으로 모아 보낸다
  void _onAudio(Uint8List bytes) {
    _chunk.add(bytes);
    while (_chunk.length >= _chunkBytes) {
      final all = _chunk.takeBytes();
      _send(Uint8List.sublistView(all, 0, _chunkBytes));
      if (all.length > _chunkBytes) _chunk.add(Uint8List.sublistView(all, _chunkBytes));
    }
  }

  void _send(Uint8List chunk) {
    final session = _active;
    if (session == null || !session.ready) {
      _pending.add(chunk);
      if (_pending.length > _maxBuffered) _pending.removeAt(0);
      return;
    }
    session.sendAudio(chunk);
    _sentChunks++;
  }

  /// 새 세션 연결 → 준비되면 _active로 바꾸고, 모아 둔 오디오를 순서대로 보낸다
  Future<void> _openSession() async {
    if (_connecting || !_running) return;
    _connecting = true;
    try {
      // [시험:Q39] Live 세션 연결 (_LiveSession.connect 안에서 WebSocket.connect). 키는 URL의 ?key=, 모델은 geminiLiveSttModel
      final session = await _LiveSession.connect(
        url: '$_url?key=$apiKey',
        setup: {
          'model': 'models/$geminiLiveSttModel',
          'generationConfig': {
            'responseModalities': ['TEXT'],
          },
          'inputAudioTranscription': {
            'languageCodes': [_languageCode],
            if (_vocabulary.isNotEmpty) 'customVocabulary': _vocabulary,
            'mode': 'SMART',
          },
        },
        onEvent: (e) {
          if (_running || e.type == SttEventType.segment) _out?.add(e);
        },
        onGoAway: _rotate,
        onClosed: _onSessionClosed,
      );
      if (!_running) {
        await session.close();
        return;
      }
      final old = _active;
      _active = session;
      _retry = 0;
      for (final chunk in _pending) {
        session.sendAudio(chunk);
        _sentChunks++;
      }
      _pending.clear();
      if (old != null) old.finish(); // 이전 세션: 받은 오디오의 마지막 확정까지 받고 닫힌다
      _everReady = true;
      _rolloverTimer?.cancel();
      _rolloverTimer = Timer(_rollover, _rotate);
      debugPrint('[LiveSTT] session ready t=${_clock.elapsed.inSeconds}s');
    } catch (e) {
      debugPrint('[LiveSTT] connect failed: ${'$e'.replaceAll(apiKey, '[KEY]')}');
      // [시연 고정] 이번 받아쓰기에서 한 번도 연결되지 않았으면 재시도(최대 15초)를 기다리지 않고 바로 error
      //   → FallbackSttRepository가 폰 음성 인식으로 전환하고 화면에 한 줄 표시한다
      // [시험:Q39][시험:Q44] 첫 연결 실패 → error 이벤트 → FallbackSttRepository가 DeviceSttRepository(SpeechService)로 전환
      if (!_everReady) {
        _emitError('Live transcription first connection failed');
      } else {
        _scheduleReconnect();
      }
    } finally {
      _connecting = false;
    }
  }

  /// 9분 또는 goAway: 지금 세션에는 더 보내지 않고(버퍼에 모음) 새 세션을 연다
  void _rotate() {
    if (!_running) return;
    debugPrint('[LiveSTT] rollover t=${_clock.elapsed.inSeconds}s');
    final old = _active;
    _active = null; // 이 순간부터 오디오는 _pending으로
    old?.finish();
    _openSession();
  }

  void _onSessionClosed(_LiveSession session, int? code, String? reason) {
    if (session != _active) return; // 끝낸 이전 세션은 무시
    _active = null;
    if (!_running) return;
    debugPrint('[LiveSTT] closed code=$code reason=$reason → reconnect');
    _out?.add(const SttEvent.notice('reconnecting')); // 화면 한 줄: 재연결 중
    _scheduleReconnect();
  }

  void _scheduleReconnect() {
    if (!_running) return;
    if (_retry >= 5) {
      _emitError('Live transcription connection failed');
      return;
    }
    final delay = Duration(milliseconds: 500 * (1 << _retry)); // 0.5, 1, 2, 4, 8초
    _retry++;
    Timer(delay, _openSession);
  }

  void _emitError(String message) {
    _out?.add(SttEvent.error(message));
  }

  /// [흐름:통역통화 6] 받아쓰기 끝: 마이크 정지 → 남은 오디오와 audioStreamEnd → 마지막 확정 1.5초 대기 → 닫기
  Future<void> stop() async {
    if (!_running) return;
    _running = false;
    _rolloverTimer?.cancel();
    _aliveLog?.cancel();
    await _micSub?.cancel();
    _micSub = null;
    try {
      await _recorder.stop();
    } catch (_) {}
    final session = _active;
    _active = null;
    if (session != null && session.ready) {
      if (_chunk.length > 0) session.sendAudio(_chunk.takeBytes());
      for (final chunk in _pending) {
        session.sendAudio(chunk);
      }
      await session.finish(wait: const Duration(milliseconds: 1500));
    }
    _pending.clear();
    _chunk.clear();
    final out = _out;
    _out = null;
    await out?.close();
    debugPrint('[LiveSTT] stopped t=${_clock.elapsed.inSeconds}s chunks=$_sentChunks');
  }

  /// [비동기] stop() 뒤 녹음기 자원까지 정리
  Future<void> dispose() async {
    await stop();
    await _recorder.dispose();
  }
}

/// Live WebSocket 세션 1개
class _LiveSession {
  final WebSocket _ws;
  final void Function(SttEvent) onEvent;
  final void Function() onGoAway;
  final void Function(_LiveSession, int?, String?) onClosed;
  final Completer<void> _setup = Completer<void>();
  final Completer<void> _done = Completer<void>();
  bool ready = false;
  bool _finishing = false;

  _LiveSession(this._ws, this.onEvent, this.onGoAway, this.onClosed);

  static Future<_LiveSession> connect({
    required String url,
    required Map<String, dynamic> setup,
    required void Function(SttEvent) onEvent,
    required void Function() onGoAway,
    required void Function(_LiveSession, int?, String?) onClosed,
  }) async {
    // [시험:Q39] dart:io WebSocket.connect로 Gemini Live에 연결 → setup 전송 → setupComplete를 받으면 ready
    final ws = await WebSocket.connect(url).timeout(const Duration(seconds: 10));
    final session = _LiveSession(ws, onEvent, onGoAway, onClosed);
    ws.listen(session._onData, onDone: session._onDone, onError: (_) {}, cancelOnError: false);
    ws.add(jsonEncode({'setup': setup}));
    await session._setup.future.timeout(const Duration(seconds: 10));
    session.ready = true;
    return session;
  }

  void _onData(dynamic data) {
    // Live API는 JSON을 텍스트 또는 바이너리 프레임으로 보낸다
    final Map<String, dynamic> msg;
    try {
      msg = jsonDecode(data is String ? data : utf8.decode(data as List<int>)) as Map<String, dynamic>;
    } catch (_) {
      return;
    }
    if (msg.containsKey('setupComplete') && !_setup.isCompleted) _setup.complete();
    if (msg.containsKey('goAway') && !_finishing) onGoAway();
    final content = msg['serverContent'];
    if (content is Map<String, dynamic>) {
      final interim = content['interimInputTranscription'];
      if (interim is Map && interim['text'] is String) onEvent(SttEvent.interim(interim['text'] as String));
      final fin = content['inputTranscription'];
      if (fin is Map && fin['text'] is String) onEvent(SttEvent.segment(fin['text'] as String));
    }
  }

  void _onDone() {
    if (!_setup.isCompleted) _setup.completeError(StateError('closed before setup: ${_ws.closeCode} ${_ws.closeReason}'));
    if (!_done.isCompleted) _done.complete();
    if (!_finishing) onClosed(this, _ws.closeCode, _ws.closeReason);
  }

  void sendAudio(List<int> chunk) {
    if (_finishing) return;
    _ws.add(jsonEncode({
      'realtimeInput': {
        'audio': {'data': base64Encode(chunk), 'mimeType': 'audio/pcm;rate=16000'},
      },
    }));
  }

  /// audioStreamEnd를 보내고, 서버가 마지막 확정을 보낼 시간을 준 뒤 닫는다
  Future<void> finish({Duration wait = const Duration(seconds: 3)}) async {
    if (_finishing) return;
    try {
      _ws.add(jsonEncode({
        'realtimeInput': {'audioStreamEnd': true},
      }));
    } catch (_) {}
    _finishing = true;
    await Future.any([_done.future, Future<void>.delayed(wait)]);
    await close();
  }

  Future<void> close() async {
    _finishing = true;
    try {
      await _ws.close();
    } catch (_) {}
  }
}
