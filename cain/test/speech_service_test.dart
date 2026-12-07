// ===== [구조] speech_service_test.dart =====
// 역할: 폰 음성 인식 서비스 시험. 실제 마이크 없이 가짜 SpeechToText로 권한 대기·종료 콜백 순서의 회귀를 검증한다.
//       권한 요청은 한 번만, 권한 대기·듣기 시작 중 stop이면 마이크를 열지 않거나 취소, 멈춘 뒤 콜백 무시,
//       침묵 오류는 넘기고 장치 오류·listen 예외만 화면(onError)에 알리는지 확인한다.
// 계층: 테스트 (단위 시험)
// 누가 이 파일을 쓰나: flutter test test/speech_service_test.dart
// 이 파일이 쓰는 것: SpeechService(prepare·start·stop, recognizer 주입) (lib/services/speech_service.dart), speech_to_text 패키지 타입
// 관련 흐름: [흐름:통역통화 5] [흐름:신청서작성 3]
// 관련 시험 문제: [시험:Q39] (실시간 받아쓰기 첫 연결 실패 때 넘어가는 폰 음성 인식 SpeechService)
// 수업 개념: [수업:9장 장치연결] [수업:6장 비동기HTTP] (Future·Completer) [강의 밖] (flutter_test의 Fake·noSuchMethod)
import 'dart:async';
import 'package:cain/services/speech_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

/// 가짜 음성 인식 엔진: initialize·listen·stop·cancel 호출 횟수를 세고, 권한 대기(ready)·듣기 시작 대기(listenPending)를 시험에서 조절한다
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
  // 시험마다 setUp에서 새로 만드는 가짜 엔진·서비스·받은 콜백 기록
  late FakeRecognizer engine;
  late SpeechService service;
  late List<String> events;
  // 서비스 start 도우미: 글자·상태·오류 콜백을 events에 기록한다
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

  // 권한 요청(prepare)을 동시에 두 번 해도 initialize는 한 번만 하는지
  test('concurrent permission requests initialize only once', () async {
    final first = service.prepare();
    final second = service.prepare();
    engine.ready.complete(true);
    expect(await first, isTrue);
    expect(await second, isTrue);
    expect(engine.initializes, 1);
  });

  // 권한을 기다리는 중 stop하면 그 뒤 듣기(listen)를 시작하지 않는지
  test('stop during permission request prevents listening', () async {
    final pending = start();
    await service.stop();
    engine.ready.complete(true);
    await pending;
    expect(engine.listens, 0);
  });

  // 듣기 시작 중 stop하면 늦게 열린 마이크 세션을 cancel하는지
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

  // 멈춘 세션에서 늦게 온 상태·결과·오류 콜백은 무시하는지
  test('callbacks from a stopped session are ignored', () async {
    engine.ready.complete(true);
    await start();
    await service.stop();
    engine.statusListener!('done');
    engine.result!(SpeechRecognitionResult([], 0));
    engine.errorListener!(SpeechRecognitionError('error_audio', true));
    expect(events, isEmpty);
  });

  // 침묵 오류(error_no_match·error_speech_timeout)는 넘기고 장치 오류(error_audio)만 onError로 알리는지
  test('silence is recoverable but device errors reach the screen', () async {
    engine.ready.complete(true);
    await start();
    engine.errorListener!(SpeechRecognitionError('error_no_match', true));
    engine.errorListener!(SpeechRecognitionError('error_speech_timeout', true));
    expect(events, isEmpty);
    engine.errorListener!(SpeechRecognitionError('error_audio', true));
    expect(events, ['error']);
  });

  // listen이 예외를 던지면 onError로 화면에 알리는지
  test('listen exceptions reach the screen', () async {
    engine.ready.complete(true);
    engine.failListen = true;
    await start();
    expect(events, ['error']);
  });
}
