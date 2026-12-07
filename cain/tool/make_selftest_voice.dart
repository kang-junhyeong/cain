// ===== [구조] make_selftest_voice.dart =====
// 역할: [강의 밖] [자체 테스트 전용] 가상 마이크(CAIN_MIC=file)가 흘려 넣을 '사람 목소리 대신' 대사 원문 음성을 한 번만 만든다
//       assets/demo/script.json의 통화 대사 원문(학생 영어·담당자 한국어) + 신청 사유 원문을
//       Gemini TTS(목소리 Puck — 앱 재생 목소리 Kore와 다르게)로 읽어
//       16kHz mono PCM WAV(Live 받아쓰기 입력과 같은 형식)로 assets/selftest/voice/<대사 id>.wav에 저장한다.
//       같은 언어 대사는 한 번의 요청으로 읽힌 뒤 줄마다 잘라 나눈다 (tool/tts_batch.dart, 받아쓰기로 확인)
//       키는 env.json에서 읽고 출력하지 않는다.
// 계층: 개발 도구 (앱에 들어가지 않는다. 만든 wav는 CAIN_MIC=file 빌드에서 FileMicService가 읽는다)
// 누가 나를 쓰나: 개발자 — cain 폴더에서
//   dart run tool/make_selftest_voice.dart          ← 없는 파일만 만든다
//   dart run tool/make_selftest_voice.dart --dry    ← 호출 없이 목록만
//   --model=<TTS 모델>  ← 기본 geminiTtsModel. 무료 등급은 모델마다 하루 10회라, 다 쓰면 gemini-3.8-flash-lite-tts
//   --only=<대사 id>  ← 그 대사만, --keep ← 받아쓰기가 철자만 달라도 저장(표를 보고 사람이 판단)
// 내가 쓰는 것: TtsBatch·resample·pcmToWav·estimateUsd (tool/tts_batch.dart), geminiTtsModel·geminiTextModel (lib/services/gemini_models.dart),
//              assets/demo/script.json, env.json
// 관련 흐름: 없음 (자체 테스트 integration_test/*_selftest_test.dart의 입력 음성)
// 수업 개념: [강의 밖] (dart:io 스크립트)
import 'dart:convert';
import 'dart:io';

import 'package:cain/services/gemini_models.dart';

import 'tts_batch.dart';

/// 만들 목록 정리 → (--dry면 출력만) → 언어별로 한 번에 TTS → 16kHz로 바꿔 저장. 실패가 있으면 exitCode 1
Future<void> main(List<String> args) async {
  final dry = args.contains('--dry');
  final keep = args.contains('--keep'); // 받아쓰기가 맞지 않아도 저장 (철자 차이 등 사람이 표를 보고 판단할 때)
  final model = args.firstWhere((a) => a.startsWith('--model='), orElse: () => '--model=$geminiTtsModel').substring(8);
  final root = Platform.script.resolve('../').toFilePath(); // cain/
  final script = jsonDecode(await File('${root}assets/demo/script.json').readAsString()) as Map<String, dynamic>;
  final jobs = <(String, String)>[
    for (final l in script['lines'] as List) (l['id'] as String, l['original'] as String),
    (script['reason']['id'] as String, script['reason']['original'] as String),
  ];
  File file(String id) => File('${root}assets/selftest/voice/$id.wav');
  final only = args.where((a) => a.startsWith('--only=')).map((a) => a.substring(7)).toSet(); // 이 id만
  final missing = jobs.where((j) => !file(j.$1).existsSync() && (only.isEmpty || only.contains(j.$1))).toList();
  if (dry) {
    for (final (id, text) in missing) {
      stdout.writeln('[만들 예정] $id ← "$text"');
    }
    return;
  }
  final key = (jsonDecode(await File('${root}env.json').readAsString()) as Map)['GEMINI_API_KEY'] as String? ?? '';
  if (key.isEmpty) {
    stderr.writeln('GEMINI_API_KEY 없음');
    exitCode = 1;
    return;
  }
  final tts = TtsBatch(key, model);
  var failed = 0;
  for (final korean in [true, false]) {
    final group = missing.where((j) => RegExp(r'[가-힣]').hasMatch(j.$2) == korean).toList();
    if (group.isEmpty) continue;
    stdout.writeln('== ${korean ? '한국어' : '영어'} ${group.length}개 한 번에 ($model, Puck)');
    final got = await tts.speakAll([for (final j in group) j.$2], voice: 'Puck', labels: [for (final j in group) '${j.$1}.wav']);
    if (got == null) {
      failed += group.length;
      continue;
    }
    final (parts, rate, ok) = got;
    for (var i = 0; i < group.length; i++) {
      if (!ok[i]) {
        failed++;
        if (!keep) continue;
        stdout.writeln('  [--keep] 일치하지 않았지만 저장: ${group[i].$1}');
      }
      final pcm16k = resample(parts[i], rate, 16000);
      file(group[i].$1)
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(pcmToWav(pcm16k, 16000));
    }
  }
  stdout.writeln('\n결과: TTS 요청 ${tts.requests}회($model), 받아쓰기 확인 ${tts.checkRequests}회($geminiTextModel), 실패 $failed개');
  stdout.writeln('새 음성 ${tts.audioSeconds.toStringAsFixed(1)}초, 비용 약 \$${estimateUsd(tts.audioSeconds, tts.inputChars).toStringAsFixed(4)} (추정 상한)');
  if (failed > 0) exitCode = 1;
}
