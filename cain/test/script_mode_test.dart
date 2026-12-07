// [시연 고정] 대본 모드(CAIN_SCRIPT) 시험: script.json 내용·음성 파일, 대본 매칭(단어 겹침), Script 구현 4개의 대체 경로.
// 실제 API·마이크는 쓰지 않는다.
import 'dart:convert';
import 'dart:io';
import 'package:cain/app_strings.dart';
import 'package:cain/models/application_form.dart';
import 'package:cain/models/call_message.dart';
import 'package:cain/models/call_summary.dart';
import 'package:cain/models/demo_script.dart';
import 'package:cain/models/stt_event.dart';
import 'package:cain/repositories/script_analysis_repository.dart';
import 'package:cain/repositories/script_repository.dart';
import 'package:cain/repositories/script_stt_repository.dart';
import 'package:cain/repositories/script_translation_repository.dart';
import 'package:cain/repositories/script_voice_repository.dart';
import 'package:cain/repositories/translation_repository.dart';
import 'package:cain/repositories/voice_repository.dart';
import 'package:cain/services/asset_audio_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// 테스트용: rootBundle 대신 파일에서 읽는다 (같은 script.json)
class FileScriptRepository implements ScriptRepository {
  DemoScript? _cache;
  @override
  Future<DemoScript> load() async =>
      _cache ??= DemoScript.fromJson(jsonDecode(File('assets/demo/script.json').readAsStringSync()));
}

class RecordingTranslation implements TranslationRepository {
  final calls = <String>[];
  bool fail = false;
  @override
  Future<String> translate(String text, {required String from, required String to}) async {
    calls.add(text);
    if (fail) throw StateError('api down');
    return 'API:$text';
  }

  @override
  Future<CallSummary> summarize(List<CallMessage> messages, {required String lang}) async {
    calls.add('summary');
    if (fail) throw StateError('api down');
    return const CallSummary(eligibility: 'API', documents: '', formLocation: '', submitMethod: '', deadline: '');
  }

  @override
  Future<ReasonDraft> polishReason(String text, {required String from}) async {
    calls.add('reason');
    return const ReasonDraft(korean: 'API', backTranslation: 'API');
  }
}

class FakeFiles extends Fake implements AssetAudioService {
  final Set<String> present;
  final played = <String>[];
  FakeFiles(this.present);
  @override
  Future<bool> exists(String path) async => present.contains(path);
  @override
  Future<void> play(String path) async => played.add(path);
  @override
  Future<void> stop() async {}
}

class FakeVoice implements VoiceRepository {
  bool fail;
  final spoken = <String>[];
  FakeVoice({this.fail = false});
  @override
  Future<void> speak(String text, {required String lang}) async {
    if (fail) throw StateError('tts down');
    spoken.add(text);
  }

  @override
  Future<void> stop() async {}
}

void main() {
  final repo = FileScriptRepository();
  late DemoScript script;
  setUpAll(() async => script = await repo.load());

  group('script.json', () {
    test('장면 02~06 대사 10개(통화 9 + 사유 1), 화자가 번갈아 나온다', () {
      expect(script.lines.length, 9);
      for (var i = 0; i < script.lines.length; i++) {
        expect(script.lines[i].speaker, i.isEven ? 'student' : 'staff');
      }
      expect(script.reason.original, isNotEmpty);
      expect(script.card.templateId, 'koreatech_campus_scholarship');
      expect(script.summary.keys, containsAll(['en', 'ko']));
    });

    test('고정 안내 문장은 AppStrings와 글자까지 같다 (음성 파일을 찾는 열쇠)', () {
      String prompt(String id) => script.prompts.firstWhere((p) => p.id == id).text;
      expect(prompt('intro_en'), const AppStrings('en').callIntro);
      expect(prompt('intro_ko'), const AppStrings('ko').callIntro);
      expect(prompt('reason_question'), const AppStrings('en').reasonQuestion);
    });

    test('칸 키는 신청서 통화 칸만 쓴다', () {
      for (final l in script.lines) {
        expect(kCallFieldKeys, containsAll(l.fields.keys), reason: l.id);
      }
    });

    test('대본이 쓰는 음성 파일(대사·문장·안내)이 모두 assets/demo/audio에 있다', () {
      final paths = {
        for (final p in script.prompts) p.audio,
        for (final u in scriptUnits(script)) u.audio,
      };
      final missing = paths.where((p) => !File('assets/$p').existsSync()).toList();
      expect(missing, isEmpty);
    });
  });

  group('대본 매칭 (단어 겹침)', () {
    String? idOf(String text, String speaker, {double? threshold}) {
      final u = matchScript(script, text, speaker: speaker, threshold: threshold);
      return u == null ? null : '${u.line.id}${u.sentence == null ? '' : '#${u.sentence}'}';
    }

    test('같은 문장은 1.0, 받아쓰기 차이(대소문자·문장부호·낱말 1개)는 기준 0.6을 넘는다', () {
      expect(wordOverlap(script.lines[0].original, script.lines[0].original), 1.0);
      expect(idOf("i'm a second year international undergraduate student can i apply for the scholarship",
          'student'), 's02_student_grade');
      expect(idOf('What documents do I need and where can I get an application form', 'student'),
          's03_student_documents');
    });

    test('한국어는 띄어쓰기가 달라도 맞춘다', () {
      expect(idOf('12월11일 오후5시까지 공지에 적힌 이메일로 제출하시면됩니다', 'staff'), 's04_staff_deadline');
      expect(idOf('영문 재학 증명서도 가능합니다', 'staff'), 's04_staff_english');
    });

    test('Live가 문장을 나눠 보내면 문장 단위 번역문을 고른다', () {
      expect(idOf("I'm a second-year international undergraduate student.", 'student'), 's02_student_grade#0');
      expect(idOf('Can I apply for this scholarship?', 'student'), 's02_student_grade#1');
      final unit = matchScript(script, 'Can I apply for this scholarship?', speaker: 'student')!;
      expect(unit.translated, '이 장학금을 신청할 수 있나요?');
      expect(unit.audio, 'demo/audio/s02_student_grade_s1.wav');
    });

    test('대본에 없는 말, 다른 화자의 대사는 매칭하지 않는다', () {
      expect(idOf('Where is the cafeteria?', 'student'), isNull);
      expect(idOf('Thank you.', 'staff'), isNull);
      expect(idOf('오늘 날씨가 좋네요', 'staff'), isNull);
    });

    test('기준값은 바꿀 수 있다', () {
      const half = 'What documents do I need?';
      expect(idOf(half, 'student', threshold: 0.95), isNull);
      expect(idOf(half, 'student', threshold: 0.3), 's03_student_documents');
    });
  });

  group('ScriptTranslationRepository', () {
    test('대본 문장 → 대본 번역문 (API 호출 없음), 대본 밖 → 실제 API', () async {
      final api = RecordingTranslation();
      final t = ScriptTranslationRepository(script: repo, fallback: api);
      expect(await t.translate('영문 재학증명서도 가능합니다.', from: 'ko', to: 'en'),
          'An English certificate of enrollment is also accepted.');
      expect(api.calls, isEmpty);
      expect(await t.translate('Where is the library?', from: 'en', to: 'ko'), 'API:Where is the library?');
      expect(api.calls, ['Where is the library?']);
    });

    test('요약: 대본 대사가 있으면 대본 요약, 없고 API도 실패하면 그래도 대본 요약', () async {
      final api = RecordingTranslation()..fail = true;
      final t = ScriptTranslationRepository(script: repo, fallback: api);
      final scripted = [CallMessage(id: 'a', speaker: 'staff', original: script.lines[1].original, translated: '', sequence: 1)];
      expect((await t.summarize(scripted, lang: 'en')).deadline, 'December 11, 5:00 p.m.');
      const offScript = [CallMessage(id: 'b', speaker: 'student', original: 'hello there', translated: '', sequence: 1)];
      expect((await t.summarize(offScript, lang: 'ko')).deadline, '12월 11일 오후 5시');
      expect(api.calls, ['summary']);
    });

    test('신청 사유: 대본 사유와 비슷하면 대본 정리본, 아니면 API', () async {
      final api = RecordingTranslation();
      final t = ScriptTranslationRepository(script: repo, fallback: api);
      final draft = await t.polishReason(
          'I would like to receive this scholarship to reduce my living expenses and focus on my study',
          from: 'en');
      expect(draft.korean, script.reason.korean);
      expect((await t.polishReason('I need money for travel', from: 'en')).korean, 'API');
    });
  });

  group('ScriptVoiceRepository: 파일 → 실제 TTS → 소리 없이 기다림', () {
    test('대본 번역문·안내 문장은 음성 파일을 재생한다', () async {
      final files = FakeFiles({'demo/audio/s04_staff_english.wav', 'demo/audio/intro_en.wav'});
      final api = FakeVoice();
      final v = ScriptVoiceRepository(script: repo, files: files, fallback: api);
      await v.speak('An English certificate of enrollment is also accepted.', lang: 'en');
      await v.speak(const AppStrings('en').callIntro, lang: 'en');
      expect(files.played, ['demo/audio/s04_staff_english.wav', 'demo/audio/intro_en.wav']);
      expect(api.spoken, isEmpty);
      expect(v.lastRoute, 'file');
    });

    test('파일이 없으면 실제 TTS', () async {
      final api = FakeVoice();
      final v = ScriptVoiceRepository(script: repo, files: FakeFiles({}), fallback: api);
      await v.speak('감사합니다.', lang: 'ko');
      expect(api.spoken, ['감사합니다.']);
      expect(v.lastRoute, 'fallback');
    });

    testWidgets('TTS도 실패하면 소리 없이 기다렸다가 끝난다 (통화가 멈추지 않음)', (tester) async {
      final v = ScriptVoiceRepository(script: repo, files: FakeFiles({}), fallback: FakeVoice(fail: true));
      var done = false;
      v.speak('대본에 없는 아주 긴 문장입니다', lang: 'ko').then((_) => done = true);
      await tester.pump(const Duration(milliseconds: 100));
      expect(done, isFalse);
      await tester.pump(const Duration(seconds: 2));
      expect(done, isTrue);
      expect(v.lastRoute, 'silent');
    });
  });

  group('ScriptAnalysisRepository', () {
    CallMessage msg(String id, String speaker, String text) =>
        CallMessage(id: id, speaker: speaker, original: text, translated: '', sequence: 0);

    test('대본 순서대로 칸이 쌓이고, 뒤 대사가 앞 값을 바꾼다 (영문 가능 추가)', () async {
      final a = ScriptAnalysisRepository(script: repo);
      final talk = <CallMessage>[];
      final snapshots = <Map<String, String>>[];
      for (final (i, l) in script.lines.indexed) {
        talk.add(msg('m$i', l.speaker, l.original));
        final r = await a.analyze(messages: talk, candidates: const [], form: null, glossary: const []);
        snapshots.add(r.fields.map((k, v) => MapEntry(k, v.value)));
        expect(r.notice?.id, script.card.id);
        expect(r.source, 'script');
        expect(r.confidence, l.cardConfidence);
      }
      expect(snapshots[0], isEmpty); // 학생 첫 대사(2학년)는 인적사항이라 칸을 채우지 않는다
      expect(snapshots[3]['documents'], '신청서, 재학증명서, 성적증명서');
      expect(snapshots[5]['documents'], '신청서, 재학증명서, 성적증명서 (영문 가능)');
      expect(snapshots.last, {
        'eligibility': '신청 대상 (최종 선발은 서류 심사 후 결정)',
        'documents': '신청서, 재학증명서, 성적증명서 (영문 가능)',
        'deadline': '12/11 17:00',
        'submitMethod': '공지에 적힌 이메일',
      });
    });

    test('대본에 없는 말만 있으면 카드 없이 빈 결과, 키워드가 있으면 규칙으로 보충', () async {
      final a = ScriptAnalysisRepository(script: repo);
      final none = await a.analyze(
          messages: [msg('x', 'student', 'Where is the gym?')], candidates: const [], form: null, glossary: const []);
      expect(none.fields, isEmpty);
      expect(none.notice, isNull);
      final kw = await a.analyze(
          messages: [msg('y', 'staff', '마감은 12월 20일이에요')], candidates: const [], form: null, glossary: const []);
      expect(kw.fields['deadline']?.value, '12/11 17:00');
    });
  });

  group('ScriptSttRepository (auto)', () {
    testWidgets('화자별 다음 대사를 자막 → 확정으로 내보내고, 다 쓰면 scriptEnd', (tester) async {
      final stt = ScriptSttRepository(script: repo, wordInterval: const Duration(milliseconds: 10));
      Future<List<SttEvent>> turn(String lang) async {
        final got = <SttEvent>[];
        stt.start(lang: lang).listen(got.add);
        for (var i = 0; i < 60; i++) {
          await tester.pump(const Duration(milliseconds: 10));
        }
        await stt.stop();
        await tester.pump();
        return got;
      }

      final staffLines = script.lines.where((l) => l.speaker == 'staff').toList();
      for (final l in staffLines) {
        final ev = await turn('ko');
        expect(ev.where((e) => e.type == SttEventType.segment).map((e) => e.text), [l.original]);
        expect(ev.first.type, SttEventType.interim);
      }
      final end = await turn('ko');
      expect(end.single.text, 'scriptEnd');
      expect(await stt.peek('ko'), staffLines.first.original); // 다음 촬영을 위해 처음으로
    });

    testWidgets('자막이 끝나기 전에 stop해도 대사 전체가 확정된다', (tester) async {
      final stt = ScriptSttRepository(script: repo, wordInterval: const Duration(seconds: 1));
      final got = <SttEvent>[];
      stt.start(lang: 'en').listen(got.add);
      await tester.pump(const Duration(milliseconds: 1500));
      await stt.stop();
      await tester.pump();
      expect(got.last.type, SttEventType.segment);
      expect(got.last.text, script.lines.first.original);
    });
  });
}
