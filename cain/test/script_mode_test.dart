// ===== [구조] script_mode_test.dart =====
// 역할: [시연 고정] 대본 모드(CAIN_SCRIPT) 시험: script.json 내용·음성 파일, 대본 매칭(단어 겹침), Script 구현 4개의 대체 경로.
//       실제 API·마이크는 쓰지 않는다. script.json은 rootBundle 대신 파일(assets/demo/script.json)에서 읽는다.
//       대체 경로: 번역·요약·사유는 대본 → 실제 API, 음성은 파일 → 실제 TTS → 소리 없이 기다림, 분석은 대본 → 키워드 규칙
// 계층: 테스트 (단위 시험, cain 폴더에서 실행해야 assets 파일 경로가 맞다)
// 누가 이 파일을 쓰나: flutter test test/script_mode_test.dart
// 이 파일이 쓰는 것: DemoScript·ScriptRepository·matchScript·wordOverlap·scriptUnits·scriptClosesCall (lib/repositories/script_repository.dart),
//       ScriptTranslationRepository, ScriptVoiceRepository(lastRoute), ScriptAnalysisRepository, ScriptSttRepository(start·stop·peek),
//       AssetAudioService(가짜), AppStrings(callIntro·reasonQuestion), kCallFieldKeys
// 관련 흐름: [흐름:시연대본 1] [흐름:시연대본 2] [흐름:시연대본 3] [흐름:시연대본 4] [흐름:시연대본 5] [흐름:통역통화 8]
// 관련 시험 문제: [시험:Q47] (시연 영상 B모드: wordOverlap 0.6 이상이면 대본 번역·음성·칸) [시험:Q06] (Repository 구현 교체)
// 수업 개념: [시연 고정] [수업:7장 Provider MVVM] (abstract Repository + 구현 교체) [수업:2장 Dart] (레코드·구조 분해) [강의 밖] (dart:io 파일 읽기)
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

/// [시험용] 가짜 실제 번역 API: 부른 문장을 calls에 기록하고, fail이면 예외를 던진다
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

/// [시험용] 가짜 음성 파일 서비스: present에 있는 경로만 있다고 하고, 재생한 경로를 played에 기록한다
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

/// [시험용] 가짜 실제 TTS: 읽은 문장을 spoken에 기록하고, fail이면 예외를 던진다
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
  // 파일에서 읽는 대본 저장소와, 모든 시험 전에 한 번 읽어 둔 대본
  final repo = FileScriptRepository();
  late DemoScript script;
  setUpAll(() async => script = await repo.load());

  // script.json 내용 시험 모음
  group('script.json', () {
    // 대사 7개(학생·담당자 번갈아), 1번만 서류 공개·7번만 통화 종료, 카드·사유·요약 언어가 맞는지
    test('최종 대본 7개(학생 4·담당자 3) + 사유 1, 화자가 번갈아 나오고 1번이 공개·7번이 종료', () {
      expect(script.lines.length, 7);
      expect([for (final l in script.lines) l.revealsForm], [true, false, false, false, false, false, false]);
      expect([for (final l in script.lines) l.endsCall], [false, false, false, false, false, false, true]);
      expect(script.card.title, '2026 외국인 유학생 학업장려장학금');
      expect(script.card.titleEn, 'International Student Academic Encouragement Scholarship');
      for (var i = 0; i < script.lines.length; i++) {
        expect(script.lines[i].speaker, i.isEven ? 'student' : 'staff');
      }
      expect(script.reason.original, isNotEmpty);
      expect(script.card.templateId, 'koreatech_campus_scholarship');
      expect(script.summary.keys, containsAll(['en', 'ko']));
    });

    // 대본의 안내 문장이 AppStrings 문구와 글자까지 같은지 (같아야 음성 파일을 찾는다)
    test('고정 안내 문장은 AppStrings와 글자까지 같다 (음성 파일을 찾는 열쇠)', () {
      String prompt(String id) => script.prompts.firstWhere((p) => p.id == id).text;
      expect(prompt('intro_en'), const AppStrings('en').callIntro);
      expect(prompt('intro_ko'), const AppStrings('ko').callIntro);
      expect(prompt('reason_question'), const AppStrings('en').reasonQuestion);
    });

    // 대사가 채우는 칸 키가 모두 통화 칸(kCallFieldKeys)인지
    test('칸 키는 신청서 통화 칸만 쓴다', () {
      for (final l in script.lines) {
        expect(kCallFieldKeys, containsAll(l.fields.keys), reason: l.id);
      }
    });

    // 대본이 쓰는 음성 파일이 assets/demo/audio에 모두 있는지
    test('대본이 쓰는 음성 파일(대사·문장·안내)이 모두 assets/demo/audio에 있다', () {
      final paths = {
        for (final p in script.prompts) p.audio,
        for (final u in scriptUnits(script)) u.audio,
      };
      final missing = paths.where((p) => !File('assets/$p').existsSync()).toList();
      expect(missing, isEmpty);
    });
  });

  // matchScript(단어 겹침 점수) 시험 모음
  group('대본 매칭 (단어 겹침)', () {
    // 매칭된 대사 id(문장 단위면 '#문장 번호'), 없으면 null
    String? idOf(String text, String speaker, {double? threshold}) {
      final u = matchScript(script, text, speaker: speaker, threshold: threshold);
      return u == null ? null : '${u.line.id}${u.sentence == null ? '' : '#${u.sentence}'}';
    }

    // 같은 문장은 1.0, 대소문자·문장부호·낱말 1개 차이는 기준 0.6을 넘어 매칭되는지
    test('같은 문장은 1.0, 받아쓰기 차이(대소문자·문장부호·낱말 1개)는 기준 0.6을 넘는다', () {
      expect(wordOverlap(script.lines[0].original, script.lines[0].original), 1.0);
      expect(idOf("hi i'd like to apply for the international student academic encouragement scholarship am i eligible",
          'student'), 'l1_student_apply');
      expect(idOf('I see the application form on my screen are there other documents I need to submit', 'student'),
          'l3_student_documents');
    });

    // 한국어는 띄어쓰기가 달라도 매칭되는지
    test('한국어는 띄어쓰기가 달라도 맞춘다', () {
      expect(idOf('12월11일 오후5시까지 이메일로 제출하시면됩니다', 'staff'), 'l6_staff_deadline');
      expect(idOf('신청서 외에 재학 증명서와 성적 증명서가 필요합니다 재학 증명서는 영문도 됩니다', 'staff'),
          'l4_staff_documents');
    });

    // 문장 하나만 오면 그 문장 단위 번역문·음성 파일을 고르는지
    test('Live가 문장을 나눠 보내면 문장 단위 번역문을 고른다', () {
      expect(idOf("Hi, I'd like to apply for the International Student Academic Encouragement Scholarship.", 'student'),
          'l1_student_apply#0');
      expect(idOf('Got it.', 'student'), 'l7_student_thanks#0');
      final unit = matchScript(script, 'Thank you so much!', speaker: 'student')!;
      expect(unit.translated, '정말 감사합니다!');
      expect(unit.audio, 'demo/audio/l7_student_thanks_s1.wav');
    });

    // 대본에 없는 말·다른 화자의 대사는 매칭하지 않는지
    test('대본에 없는 말, 다른 화자의 대사는 매칭하지 않는다', () {
      expect(idOf('Where is the cafeteria?', 'student'), isNull);
      expect(idOf('Thank you.', 'staff'), isNull);
      expect(idOf('오늘 날씨가 좋네요', 'staff'), isNull);
    });

    // threshold 인자로 매칭 기준값을 바꿀 수 있는지
    test('기준값은 바꿀 수 있다', () {
      const half = 'When is the deadline?';
      expect(idOf(half, 'student', threshold: 0.95), isNull);
      expect(idOf(half, 'student', threshold: 0.3), 'l5_student_deadline');
    });
  });

  // 대본 번역 저장소: 대본이면 대본 값, 아니면 fallback(실제 API) 시험 모음
  group('ScriptTranslationRepository', () {
    // 대본 문장은 API 호출 없이 대본 번역문, 대본 밖 문장은 fallback API로 번역하는지
    test('대본 문장 → 대본 번역문 (API 호출 없음), 대본 밖 → 실제 API', () async {
      final api = RecordingTranslation();
      final t = ScriptTranslationRepository(script: repo, fallback: api);
      expect(await t.translate('12월 11일 오후 5시까지 이메일로 제출하시면 됩니다.', from: 'ko', to: 'en'),
          'Please submit it by email by 5 p.m. on December 11.');
      expect(api.calls, isEmpty);
      expect(await t.translate('Where is the library?', from: 'en', to: 'ko'), 'API:Where is the library?');
      expect(api.calls, ['Where is the library?']);
    });

    // 요약은 대본 대사가 있으면 대본 요약, 없고 API도 실패하면 그래도 대본 요약인지
    test('요약: 대본 대사가 있으면 대본 요약, 없고 API도 실패하면 그래도 대본 요약', () async {
      final api = RecordingTranslation()..fail = true;
      final t = ScriptTranslationRepository(script: repo, fallback: api);
      final scripted = [CallMessage(id: 'a', speaker: 'staff', original: script.lines[1].original, translated: '', sequence: 1)];
      expect((await t.summarize(scripted, lang: 'en')).deadline, 'December 11, 5:00 p.m.');
      const offScript = [CallMessage(id: 'b', speaker: 'student', original: 'hello there', translated: '', sequence: 1)];
      expect((await t.summarize(offScript, lang: 'ko')).deadline, '12월 11일 오후 5시');
      expect(api.calls, ['summary']);
    });

    // 신청 사유가 대본 사유와 비슷하면 대본 정리본, 아니면 API 결과인지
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

  // 대본 음성 저장소: 파일 → 실제 TTS → 소리 없이 기다림 순서 시험 모음
  group('ScriptVoiceRepository: 파일 → 실제 TTS → 소리 없이 기다림', () {
    // 대본 번역문·안내 문장은 음성 파일을 재생하고 실제 TTS는 부르지 않는지 (lastRoute 'file')
    test('대본 번역문·안내 문장은 음성 파일을 재생한다', () async {
      final files = FakeFiles({'demo/audio/l6_staff_deadline.wav', 'demo/audio/intro_en.wav'});
      final api = FakeVoice();
      final v = ScriptVoiceRepository(script: repo, files: files, fallback: api);
      await v.speak('Please submit it by email by 5 p.m. on December 11.', lang: 'en');
      await v.speak(const AppStrings('en').callIntro, lang: 'en');
      expect(files.played, ['demo/audio/l6_staff_deadline.wav', 'demo/audio/intro_en.wav']);
      expect(api.spoken, isEmpty);
      expect(v.lastRoute, 'file');
    });

    // 음성 파일이 없으면 실제 TTS로 읽는지 (lastRoute 'fallback')
    test('파일이 없으면 실제 TTS', () async {
      final api = FakeVoice();
      final v = ScriptVoiceRepository(script: repo, files: FakeFiles({}), fallback: api);
      await v.speak('감사합니다.', lang: 'ko');
      expect(api.spoken, ['감사합니다.']);
      expect(v.lastRoute, 'fallback');
    });

    // TTS도 실패하면 소리 없이 잠시 기다렸다 끝나 통화가 멈추지 않는지 (lastRoute 'silent')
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

  // 대본 분석 저장소 시험 모음
  group('ScriptAnalysisRepository', () {
    // 시험용 발화 만들기
    CallMessage msg(String id, String speaker, String text) =>
        CallMessage(id: id, speaker: speaker, original: text, translated: '', sequence: 0);

    // 대사 순서대로 칸이 쌓이고 학생 대사는 칸을 채우지 않으며, 카드·source·확신도가 대본 값인지
    test('대본 순서대로 칸이 쌓이고, 학생 대사는 칸을 채우지 않는다', () async {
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
      expect(snapshots[0], isEmpty); // 학생 1번 대사는 칸을 채우지 않는다 (서류 공개만)
      expect(snapshots[1], {'eligibility': '외국인 학부생 신청 가능(서류 심사로 최종 선발)'});
      expect(snapshots[2], snapshots[1]); // 학생 3번: 칸 없음
      expect(snapshots[3]['documents'], '신청서, 재학증명서(영문 가능), 성적증명서');
      expect(snapshots[4], snapshots[3]);
      expect(snapshots.last, {
        'eligibility': '외국인 학부생 신청 가능(서류 심사로 최종 선발)',
        'documents': '신청서, 재학증명서(영문 가능), 성적증명서',
        'deadline': '12/11 17:00',
        'submitMethod': '이메일',
      });
    });

    // 대본에 없는 말만 있으면 카드 없이 빈 결과, 키워드가 있으면 규칙으로 보충하는지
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

  // C모드(auto) 대본 받아쓰기 시험 모음
  group('ScriptSttRepository (auto)', () {
    // 화자별 다음 대사를 자막(interim) → 확정(segment)으로 내보내고, 다 쓰면 scriptEnd 뒤 처음으로 돌아가는지
    testWidgets('화자별 다음 대사를 자막 → 확정으로 내보내고, 다 쓰면 scriptEnd', (tester) async {
      final stt = ScriptSttRepository(script: repo, wordInterval: const Duration(milliseconds: 10));
      // 한 차례 받아쓰기: 이벤트를 모으고 stop한다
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

    // 자막이 다 나오기 전에 stop해도 대사 전체가 확정 문장으로 나오는지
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

  // [시연 고정] 사람이 직접 말하면 낱말이 조금씩 달라진다: 같은 뜻의 다른 문장도 맞는 대사(대사 전체)로, 다른 대사와는 섞이지 않게
  group('대본 매칭: 사람이 조금 다르게 말해도 (최종 대본 7개)', () {
    // (화자, 조금 다르게 말한 문장, 맞아야 하는 대사 id) 목록
    const paraphrases = <(String, String, String)>[
      ('student', 'Hi, I want to apply for the International Student Academic Encouragement Scholarship. Can I?',
          'l1_student_apply'),
      ('staff', '네 외국인 학부생은 신청할 수 있어요. 최종 선발은 서류 심사로 결정돼요.', 'l2_staff_eligibility'),
      ('student', 'I can see the application form on my screen. Do I need to submit any other documents?',
          'l3_student_documents'),
      ('staff', '신청서 외에 재학증명서랑 성적증명서가 필요해요. 재학증명서는 영문도 돼요.', 'l4_staff_documents'),
      ('student', "When's the deadline and how should I submit it?", 'l5_student_deadline'),
      ('staff', '12월 11일 오후 5시까지 이메일로 내시면 됩니다.', 'l6_staff_deadline'),
      ('student', 'Okay, got it. Thanks so much!', 'l7_student_thanks'),
    ];

    // 조금 다르게 말한 문장도 점수 0.6 이상으로 대사 전체에 매칭되는지
    test('같은 뜻의 조금 다른 문장도 대사 전체로 맞춘다 (점수 0.6 이상, 문장 하나가 아니라 대사 전체)', () {
      for (final (speaker, said, id) in paraphrases) {
        final unit = matchScript(script, said, speaker: speaker);
        expect(unit?.line.id, id, reason: said);
        expect(unit?.sentence, isNull, reason: '$said → 대사 전체 번역·음성');
        expect(wordOverlap(said, unit!.line.original), greaterThanOrEqualTo(0.6), reason: said);
      }
    });

    // 원문은 자기 대사에 매칭되고, 같은 화자의 다른 대사와 겹침은 기준 미만인지
    test('대사끼리 서로 잘못 매칭되지 않는다: 원문은 자기 자신, 다른 대사와의 겹침은 기준 미만', () {
      for (final a in script.lines) {
        expect(matchScript(script, a.original, speaker: a.speaker)?.line.id, a.id);
        for (final b in script.lines) {
          if (a.id == b.id || a.speaker != b.speaker) continue;
          expect(wordOverlap(a.original, b.original), lessThan(script.matchThreshold), reason: '${a.id} ↔ ${b.id}');
        }
      }
      for (final (speaker, said, id) in paraphrases) {
        for (final other in script.lines.where((l) => l.speaker == speaker && l.id != id)) {
          expect(wordOverlap(said, other.original), lessThan(script.matchThreshold), reason: '$said ↔ ${other.id}');
        }
      }
    });

    // Live가 나눠 보낸 문장 하나는 여전히 문장 단위(#0, #1)로 매칭되는지
    test('Live가 나눠 보낸 문장 하나는 여전히 문장 단위 (그 문장만 번역·재생)', () {
      final first = matchScript(script, "Hi, I'd like to apply for the International Student Academic Encouragement Scholarship.",
          speaker: 'student')!;
      expect('${first.line.id}#${first.sentence}', 'l1_student_apply#0');
      final second = matchScript(script, 'Am I eligible?', speaker: 'student')!;
      expect('${second.line.id}#${second.sentence}', 'l1_student_apply#1');
    });
  });

  // 담당자 폰 통화 자동 종료 판단(scriptClosesCall) 시험 [흐름:통역통화 8]
  group('통화 자동 종료 판단 (scriptClosesCall)', () {
    // 7번 대사 전체·마지막 문장 번역이면 true, 첫 문장·다른 대사면 false인지
    test('7번 대사 전체 또는 마지막 문장의 번역이면 끝, 첫 문장·다른 대사는 계속', () async {
      expect(await scriptClosesCall(repo, '알겠습니다. 정말 감사합니다!'), isTrue);
      expect(await scriptClosesCall(repo, '정말 감사합니다!'), isTrue);
      expect(await scriptClosesCall(repo, '알겠습니다.'), isFalse);
      expect(await scriptClosesCall(repo, '마감은 언제이고, 어떻게 제출하나요?'), isFalse);
      expect(await scriptClosesCall(repo, 'Please submit it by email by 5 p.m. on December 11.'), isFalse);
    });
  });
}
