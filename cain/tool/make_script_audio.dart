// ===== [구조] make_script_audio.dart =====
// 역할: [강의 밖] [시연 고정] 시연 대본 음성 미리 만들기 (앱 밖에서 한 번만 실행)
//       assets/demo/script.json의 안내 음성(prompts) + 대사 번역문(lines.translated)을
//       Gemini TTS(목소리 Kore — 앱 VoiceService와 같음)로 읽어 assets/demo/audio/*.wav로 저장한다.
//       - 같은 언어 번역문은 한 번의 요청으로 읽힌 뒤 줄마다 잘라 나눈다 (tool/tts_batch.dart, 받아쓰기로 확인)
//       - 여러 문장 대사의 문장별 파일(_s0·_s1…)은 TTS를 다시 부르지 않고 대사 전체 음성을 가장 긴 쉼에서 잘라 만든다
//       문장별 파일 규칙은 lib/repositories/script_repository.dart의 scriptUnits·sentenceAudio와 같다 (test/script_mode_test.dart가 대조)
//       키는 env.json에서 읽고 출력하지 않는다.
// 계층: 개발 도구 (앱에 들어가지 않는다. 만든 wav만 assets/demo/audio/로 앱에 들어간다)
// 누가 나를 쓰나: 개발자 — cain 폴더에서
//   dart run tool/make_script_audio.dart          ← 없는 파일만 만든다
//   dart run tool/make_script_audio.dart --dry    ← 호출 없이 만들 목록만 출력
//   --model=<TTS 모델>  ← 기본 geminiTtsModel. 무료 등급은 모델마다 하루 10회라, 다 쓰면 gemini-3.8-flash-lite-tts
// 내가 쓰는 것: TtsBatch·pcmToWav·wavToPcm·splitAtGaps·estimateUsd (tool/tts_batch.dart), geminiTtsModel·geminiTextModel (lib/services/gemini_models.dart),
//              assets/demo/script.json, env.json
// 관련 흐름: [흐름:시연대본 3] (여기서 만든 파일을 ScriptVoiceRepository가 재생)
// 수업 개념: [강의 밖] (dart:io 스크립트, 레코드 (a, b) 문법)
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cain/services/gemini_models.dart';

import 'tts_batch.dart';

/// 만들 목록 정리 → (--dry면 출력만) → 언어별로 한 번에 TTS → 조각 저장 → 문장별 파일 자르기. 실패가 있으면 exitCode 1
Future<void> main(List<String> args) async {
  final dry = args.contains('--dry');
  final model = args.firstWhere((a) => a.startsWith('--model='), orElse: () => '--model=$geminiTtsModel').substring(8);
  final root = Platform.script.resolve('../').toFilePath(); // cain/ 폴더 (끝에 구분자 포함)
  final script = jsonDecode(await File('${root}assets/demo/script.json').readAsString()) as Map<String, dynamic>;
  File file(String path) => File('${root}assets/$path');

  // 1) 통째로 읽을 것: 안내 음성 + 대사 번역문. 2) 문장별 파일: 대사 전체 음성에서 자른다
  final whole = <(String, String)>[
    for (final p in script['prompts'] as List) (p['audio'] as String, p['text'] as String),
    for (final l in script['lines'] as List) (l['audio'] as String, l['translated'] as String),
  ];
  final sentences = <(String, List<String>)>[]; // (대사 음성 경로, 문장들)
  for (final l in script['lines'] as List) {
    final src = _split(l['original'] as String);
    final dst = _split(l['translated'] as String);
    if (src.length > 1 && src.length == dst.length) sentences.add((l['audio'] as String, dst));
  }
  final missing = whole.where((j) => !file(j.$1).existsSync()).toList();
  if (dry) {
    for (final (path, text) in missing) {
      stdout.writeln('[만들 예정] $path ← "$text"');
    }
    for (final (path, parts) in sentences) {
      for (var i = 0; i < parts.length; i++) {
        final p = _sentencePath(path, i);
        if (!file(p).existsSync()) stdout.writeln('[자를 예정] $p ← "${parts[i]}"');
      }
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
  // 언어별로 묶어 한 번에 (한글이 있으면 한국어)
  for (final korean in [true, false]) {
    final group = missing.where((j) => RegExp(r'[가-힣]').hasMatch(j.$2) == korean).toList();
    if (group.isEmpty) continue;
    stdout.writeln('== ${korean ? '한국어' : '영어'} ${group.length}개 한 번에 ($model, Kore)');
    final got = await tts.speakAll([for (final j in group) j.$2], voice: 'Kore', labels: [for (final j in group) j.$1]);
    if (got == null) {
      failed += group.length;
      continue;
    }
    final (parts, rate, ok) = got;
    for (var i = 0; i < group.length; i++) {
      if (!ok[i]) {
        failed++;
        continue; // 받아쓰기가 맞지 않은 조각은 저장하지 않는다 (다시 실행하면 이 파일만 다시 만든다)
      }
      file(group[i].$1)
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(pcmToWav(parts[i], rate));
      stdout.writeln('[저장] ${group[i].$1} (${(parts[i].length / 2 / rate).toStringAsFixed(1)}초)');
    }
  }
  // 문장별 파일: 대사 전체 음성 → 가장 긴 쉼에서 자르기 → 받아쓰기로 확인 (TTS 호출 없음)
  final cutParts = <Uint8List>[];
  final cutTexts = <String>[];
  final cutPaths = <String>[];
  var cutRate = 24000;
  for (final (path, texts) in sentences) {
    final paths = [for (var i = 0; i < texts.length; i++) _sentencePath(path, i)];
    if (paths.every((p) => file(p).existsSync()) || !file(path).existsSync()) continue;
    final (pcm, rate) = wavToPcm(file(path).readAsBytesSync());
    final parts = splitAtGaps(pcm, rate, texts.length);
    if (parts == null) {
      stdout.writeln('[자르기 실패] $path');
      failed++;
      continue;
    }
    cutRate = rate;
    cutParts.addAll(parts);
    cutTexts.addAll(texts);
    cutPaths.addAll(paths);
  }
  if (cutParts.isNotEmpty) {
    stdout.writeln('== 문장별 파일 ${cutParts.length}개 (대사 음성에서 자름, TTS 호출 없음)');
    final ok = await tts.check(cutParts, cutRate, cutTexts, cutPaths);
    for (var i = 0; i < cutParts.length; i++) {
      if (!ok[i]) {
        failed++;
        continue;
      }
      file(cutPaths[i]).writeAsBytesSync(pcmToWav(cutParts[i], cutRate));
    }
  }
  stdout.writeln('\n결과: TTS 요청 ${tts.requests}회($model), 받아쓰기 확인 ${tts.checkRequests}회($geminiTextModel), 실패 $failed개');
  stdout.writeln('새 음성 ${tts.audioSeconds.toStringAsFixed(1)}초, 비용 약 \$${estimateUsd(tts.audioSeconds, tts.inputChars).toStringAsFixed(4)} (추정 상한)');
  if (failed > 0) exitCode = 1;
}

/// 문장 나누기: . ? ! 뒤 공백에서 자른다
List<String> _split(String text) =>
    text.trim().split(RegExp(r'(?<=[.?!])\s+')).where((s) => s.trim().isNotEmpty).toList();

/// 문장별 파일 경로: xxx.wav → xxx_s{i}.wav (lib/repositories/script_repository.dart의 sentenceAudio와 같은 규칙)
String _sentencePath(String audio, int i) => audio.replaceFirst(RegExp(r'\.wav$'), '_s$i.wav');
