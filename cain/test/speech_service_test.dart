// [강의 밖] 실제 마이크 없이 권한 대기·종료 콜백 순서의 회귀를 검증한다.
import 'dart:async';
import 'package:cain/services/speech_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

class FakeRecognizer extends Fake implements SpeechToText {
  final ready = Completer<bool>();
  Completer<void>? listenPending;
  int initializes = 0;
  int listens = 0;
  int cancels = 0;
  bool failListen = false;
  SpeechResultListener? result;
  @override
  SpeechStatusListener? statusListener;
  @override
  SpeechErrorListener? errorListener;
  @override
  bool get isListening => false;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #initialize) {
      initializes++;
      return ready.future;
    }
    if (invocation.memberName == #listen) {
      listens++;
      result = invocation.namedArguments[#onResult] as SpeechResultListener?;
      if (failListen) {
        return Future<void>.error(StateError('engine unavailable'));
      }
      return listenPending?.future ?? Future<void>.value();
    }
    if (invocation.memberName == #stop) return Future<void>.value();
    if (invocation.memberName == #cancel) {
      cancels++;
      return Future<void>.value();
    }
    return super.noSuchMethod(invocation);
  }
}

void main() {
  late FakeRecognizer engine;
  late SpeechService service;
  late List<String> events;
  Future<void> start() => service.start(
        onText: (words, _) => events.add('text'),
        onStatus: events.add,
        onError: () => events.add('error'),
        localeId: 'ko_KR',
      );

  setUp(() {
    engine = FakeRecognizer();
    service = SpeechService(recognizer: engine);
    events = [];
  });

  test('concurrent permission requests initialize only once', () async {
    final first = service.prepare();
    final second = service.prepare();
    engine.ready.complete(true);
    expect(await first, isTrue);
    expect(await second, isTrue);
    expect(engine.initializes, 1);
  });

  test('stop during permission request prevents listening', () async {
    final pending = start();
    await service.stop();
    engine.ready.complete(true);
    await pending;
    expect(engine.listens, 0);
  });

  test('stop during listen startup cancels the late microphone session',
      () async {
    engine.ready.complete(true);
    engine.listenPending = Completer<void>();
    final pending = start();
    await Future<void>.delayed(Duration.zero);
    await service.stop();
    engine.listenPending!.complete();
    await pending;
    expect(engine.cancels, 1);
  });

  test('callbacks from a stopped session are ignored', () async {
    engine.ready.complete(true);
    await start();
    await service.stop();
    engine.statusListener!('done');
    engine.result!(SpeechRecognitionResult([], 0));
    engine.errorListener!(SpeechRecognitionError('error_audio', true));
    expect(events, isEmpty);
  });

  test('silence is recoverable but device errors reach the screen', () async {
    engine.ready.complete(true);
    await start();
    engine.errorListener!(SpeechRecognitionError('error_no_match', true));
    engine.errorListener!(SpeechRecognitionError('error_speech_timeout', true));
    expect(events, isEmpty);
    engine.errorListener!(SpeechRecognitionError('error_audio', true));
    expect(events, ['error']);
  });

  test('listen exceptions reach the screen', () async {
    engine.ready.complete(true);
    engine.failListen = true;
    await start();
    expect(events, ['error']);
  });
}
