// [시연 고정] 시나리오 모드(CAIN_SCRIPT) 시험: 대본 매칭, 대본에서 벗어난 말의 대체 경로,
// 두 폰 auto 진행(대사 9줄 전체)과 두 번 실행 결과 동일성. 실제 Firestore·Gemini·마이크는 쓰지 않는다.
import 'dart:convert';
import 'dart:io';
import 'package:cain/models/application_form.dart';
import 'package:cain/models/call_message.dart';
import 'package:cain/models/call_summary.dart';
import 'package:cain/models/demo_script.dart';
import 'package:cain/models/notice.dart';
import 'package:cain/repositories/script_analysis_repository.dart';
import 'package:cain/repositories/script_repository.dart';
import 'package:cain/repositories/script_stt_repository.dart';
import 'package:cain/repositories/script_translation_repository.dart';
import 'package:cain/repositories/translation_repository.dart';
import 'package:cain/viewmodels/call_view_model.dart';
import 'package:flutter_test/flutter_test.dart';

import 'call_segment_test.dart' show SegmentCalls, RecordVoice, NoForms, IdleSpeech;

class FileScript implements ScriptRepository {
  final DemoScript script =
      DemoScript.fromJson(jsonDecode(File('assets/demo/script.json').readAsStringSync()) as Map<String, dynamic>);
  @override
  Future<DemoScript> load() async => script;
}

/// 실제 번역: 대본에서 벗어난 말만 여기로 온다
class RealTranslation implements TranslationRepository {
  final calls = <String>[];
  @override
  Future<String> translate(String text, {required String from, required String to}) async {
    calls.add(text);
    return 'REAL:$text';
  }

  @override
  Future<CallSummary> summarize(List<CallMessage> messages, {required String lang}) async =>
      const CallSummary(eligibility: 'REAL', documents: '', formLocation: '', submitMethod: '', deadline: '');
  @override
  Future<ReasonDraft> polishReason(String text, {required String from}) async =>
      const ReasonDraft(korean: 'REAL', backTranslation: 'REAL');
}

void main() {
  final script = FileScript();
  final lines = script.script.lines;

  test('대본은 대사 9줄, 음성 파일이 모두 있다', () {
    expect(lines.length, 9);
    for (final l in lines) {
      expect(File(l.audio).existsSync(), isTrue, reason: l.audio);
    }
    for (final v in script.script.voices) {
      expect(File(v.audio).existsSync(), isTrue, reason: v.audio);
    }
  });

  test('받아쓰기가 조금 달라도(축약·문장부호·띄어쓰기) 같은 대사로 찾는다', () {
    const threshold = 0.5;
    expect(matchScriptLine('I am a second year international undergraduate student can I apply for this scholarship',
            lines, lang: 'en', threshold: threshold)!.line.id, 'l01');
    expect(matchScriptLine('when is the deadline and where do i submit it', lines, lang: 'en', threshold: threshold)!.line.id,
        'l07');
    expect(matchScriptLine('영문재학증명서도 가능합니다', lines, lang: 'ko', threshold: threshold)!.line.id, 'l06');
    expect(matchScriptLine('Where is the cafeteria?', lines, lang: 'en', threshold: threshold), isNull);
  });

  test('임계값을 높이면 덜 비슷한 문장은 대본으로 보지 않는다', () {
    const text = 'What documents do I need?';
    expect(matchScriptLine(text, lines, lang: 'en', threshold: 0.5)?.line.id, 'l03');
    expect(matchScriptLine(text, lines, lang: 'en', threshold: 0.9), isNull);
  });

  test('대본 문장은 대본 번역문, 벗어난 말은 실제 번역으로 넘어간다', () async {
    final real = RealTranslation();
    final repo = ScriptTranslationRepository(script, real);
    expect(await repo.translate('Thank you.', from: 'en', to: 'ko'), '감사합니다.');
    expect(await repo.translate('Where is the cafeteria?', from: 'en', to: 'ko'), 'REAL:Where is the cafeteria?');
    expect(real.calls, ['Where is the cafeteria?']);
  });

  test('대본 분석: 대사 순서대로 칸 값과 서류 카드, 두 번 실행해도 같다', () async {
    final repo = ScriptAnalysisRepository(script);
    final messages = [
      for (var i = 0; i < lines.length; i++)
        CallMessage(
            id: 'm$i', speaker: lines[i].speaker, original: lines[i].original, translated: lines[i].translated, sequence: i + 1)
    ];
    Future<Map<String, String>> run() async {
      final r = await repo.analyze(messages: messages, candidates: const <Notice>[], form: null, glossary: const []);
      return {'noticeId': r.noticeId ?? '', for (final e in r.fields.entries) e.key: e.value.value};
    }

    final first = await run();
    expect(first, {
      'noticeId': 'scholarship_intl_academic_2026',
      'grade': '2학년',
      'eligibility': '신청 대상 (최종 선발은 서류 심사 후 결정)',
      'documents': '신청서, 재학증명서, 성적증명서 (영문 가능)',
      'deadline': '12/11 17:00',
      'submitMethod': '공지에 적힌 이메일',
    });
    expect(await run(), first);
  });

  test('대본 분석: 대본 문장이 없으면 키워드 규칙으로 넘어가 멈추지 않는다', () async {
    final repo = ScriptAnalysisRepository(script);
    final r = await repo.analyze(messages: const [
      CallMessage(id: 'x', speaker: 'staff', original: '마감은 12월입니다.', translated: 'December.', sequence: 1)
    ], candidates: const <Notice>[], form: null, glossary: const []);
    expect(r.fields['deadline']?.value, '12/11 17:00');
  });

  // C단계(auto)와 B단계 결과 동일성: 두 폰이 대사 9줄을 끝까지 주고받는다
  Future<Map<String, List<String>>> runAuto(WidgetTester tester) async {
    final calls = SegmentCalls();
    final studentVoice = RecordVoice();
    final staffVoice = RecordVoice();
    final real = RealTranslation();
    CallViewModel make(String role, RecordVoice voice) => CallViewModel(
          callRepo: calls,
          translation: ScriptTranslationRepository(script, real),
          voice: voice,
          formRepo: NoForms(),
          callId: 'call',
          role: role,
          locale: 'ko',
          speech: IdleSpeech(),
          stt: ScriptSttRepository(script, role: role, wordInterval: const Duration(milliseconds: 50)),
          autoSpeakAfter: const Duration(milliseconds: 500),
        );
    final student = make('student', studentVoice)..start();
    final staff = make('staff', staffVoice)..start();
    calls.messages.add([]);
    calls.emitRoom();
    for (var i = 0; i < 400 && calls.history.length < 9; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    final result = {
      'original': [for (final m in calls.history) m.original],
      'translated': [for (final m in calls.history) m.translated],
      'studentHeard': List.of(studentVoice.spoken.skip(1)), // [0]은 안내 음성
      'staffHeard': List.of(staffVoice.spoken.skip(1)),
      'real': List.of(real.calls),
    };
    student.dispose();
    staff.dispose();
    await calls.rooms.close();
    await calls.messages.close();
    await tester.pump();
    return result;
  }

  testWidgets('auto: 두 폰이 대사 9줄을 순서대로 주고받고, 두 번 실행해도 결과가 같다', (tester) async {
    final first = await runAuto(tester);
    expect(first['original'], [for (final l in lines) l.original]);
    expect(first['translated'], [for (final l in lines) l.translated]);
    expect(first['staffHeard'], [for (final l in lines.where((l) => l.speaker == 'student')) l.translated]);
    expect(first['studentHeard'], [for (final l in lines.where((l) => l.speaker == 'staff')) l.translated]);
    expect(first['real'], isEmpty); // 실제 번역 호출 0회
    final second = await runAuto(tester);
    expect(second, first);
  });
}
