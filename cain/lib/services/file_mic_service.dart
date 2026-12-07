// ===== [구조] file_mic_service.dart =====
// 역할: [강의 밖] [자체 테스트 전용] 가상 마이크 (CAIN_MIC=file일 때만 만든다. 촬영 빌드는 쓰지 않음)
//       실제 마이크(record) 대신, 이 폰 화자(ko-KR = 담당자, 그 밖 = 학생)의 다음 대사 원문 음성 파일
//       assets/selftest/voice/<대사 id>.wav(16kHz mono PCM16, tool/make_selftest_voice.dart가 만든다)를
//       실제 마이크처럼 100ms(3200바이트)씩 실시간 속도로 내보낸다. 앞 0.5초·뒤는 무음(실제 마이크가 조용할 때와 같다)
//       → LiveSttService가 이 조각을 Gemini Live에 보내므로 받아쓰기 → 대본 매칭 → 번역 → 전송 경로가 실제와 같다
// 계층: Service (파일 읽기. rootBundle)
// 누가 나를 쓰나: LiveSttService(_startMic) ← main.dart(kFileMic이면 LiveSttService(fileMic: FileMicService()))
// 내가 쓰는 것: rootBundle(assets/demo/script.json, assets/selftest/voice/*.wav), DemoScript(대사 순서·id), app_strings.dart(diagLog)
// 관련 흐름: [흐름:통역통화 5] [흐름:신청서작성 3]
// 수업 개념: [수업:8장 실시간통신] (async* + yield로 Stream 만들기) [수업:6장 비동기HTTP] (jsonDecode) [강의 밖]
import 'dart:async';
import 'dart:convert';
import 'package:flutter/services.dart';
import '../app_strings.dart';
import '../models/demo_script.dart';

/// [강의 밖] [자체 테스트 전용] 실제 마이크 Stream과 같은 모양(Stream<Uint8List>)으로 대사 음성 파일을 흘려보내는 가상 마이크
class FileMicService {
  static const _chunk = 3200; // 16000Hz × 2바이트 × 0.1초
  final Map<String, int> _next = {}; // 화자 → 다음 통화 대사 번호

  /// 다음 대사 음성 Stream. reason이면 신청 사유 대사(통화 대사 위치와 상관없이)
  Future<Stream<Uint8List>> open(String languageCode, {bool reason = false}) async {
    final script = DemoScript.fromJson(
        jsonDecode(await rootBundle.loadString('assets/demo/script.json')) as Map<String, dynamic>);
    final speaker = languageCode.startsWith('ko') ? 'staff' : 'student';
    String? id;
    if (reason) {
      id = script.reason.id;
    } else {
      final lines = [for (final l in script.lines) if (l.speaker == speaker) l.id];
      final i = _next[speaker] ?? 0;
      if (i < lines.length) id = lines[i];
      _next[speaker] = i + 1;
    }
    Uint8List pcm = Uint8List(0);
    if (id != null) {
      final wav = await rootBundle.load('assets/selftest/voice/$id.wav');
      pcm = Uint8List.sublistView(wav, 44); // WAV 머리말 44바이트 뒤가 PCM
    }
    diagLog('mic open speaker=$speaker line=${id ?? '(없음: 무음)'} seconds=${(pcm.length / 32000).toStringAsFixed(1)}');
    return _play(pcm);
  }

  /// 실시간 속도로 100ms 조각: 무음 0.5초 → 음성 → 무음(구독을 끊을 때까지)
  Stream<Uint8List> _play(Uint8List pcm) async* {
    final silence = Uint8List(_chunk);
    for (var i = 0; i < 5; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      yield silence;
    }
    for (var off = 0; off < pcm.length; off += _chunk) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      final end = off + _chunk < pcm.length ? off + _chunk : pcm.length;
      yield Uint8List.fromList(pcm.sublist(off, end));
    }
    diagLog('mic speech done');
    while (true) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
      yield silence;
    }
  }
}
