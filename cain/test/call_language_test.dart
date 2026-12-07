// ===== [구조] call_language_test.dart =====
// 역할: 폰 음성 인식 경로(CAIN_STT=device: stt 없이 speech만 넘김, sendMessage·acknowledge)에서 통화방 언어(학생 en / 담당자 ko)가
//       번역 방향(from→to)·음성 인식 locale(en_US / ko_KR)·받는 폰 음성 언어까지 맞게 전달되는지 확인한다.
// [강의 밖] 통화방 언어가 양방향 번역·음성 인식·수신 재생까지 전달되는지 검증한다.
// 계층: 테스트 (ViewModel 테스트. 다른 테스트가 import하는 가짜(Fake) 저장소도 여기 둔다)
// 누가 나를 쓰나: flutter test test/call_language_test.dart / call_reliability_test.dart가 import해서 LinkedCalls·TestVoice 등을 물려받는다
// 내가 쓰는 것: CallViewModel(start·startSpeaking·state·messages), CallState, ApiVoiceRepository.speak, FirebaseCallRepository.createCall,
//               계약 CallRepository·TranslationRepository·VoiceRepository·FormRepository와 SpeechService·CloudCallService·VoiceService (모두 Fake로 대신)
// 관련 흐름: [흐름:장학금문의 4] (createCall에 studentLang 저장) [흐름:통역통화 4] [흐름:통역통화 5] [흐름:통역통화 6] [흐름:통역통화 7]
// 관련 시험 문제: [시험:Q06] (ViewModel은 계약 타입만 알아 Fake로 바꿔 넣을 수 있다) [시험:Q15] (CallState) [시험:Q21] (device 경로 acknowledge로 차례)
// 수업 개념: [수업:7장 Provider MVVM] (abstract Repository + 구현 교체) [수업:8장 실시간통신] (StreamController로 snapshots 흉내) [강의 밖] (flutter_test Fake)
import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:cain/models/application_form.dart';
import 'package:cain/app_strings.dart';
import 'package:cain/models/call_message.dart';
import 'package:cain/models/call_room.dart';
import 'package:cain/repositories/call_repository.dart';
import 'package:cain/repositories/firebase_call_repository.dart';
import 'package:cain/repositories/form_repository.dart';
import 'package:cain/repositories/translation_repository.dart';
import 'package:cain/repositories/voice_repository.dart';
import 'package:cain/repositories/api_voice_repository.dart';
import 'package:cain/services/voice_service.dart';
import 'package:cain/services/cloud_call_service.dart';
import 'package:cain/services/speech_service.dart';
import 'package:cain/viewmodels/call_view_model.dart';

/// 가짜 통화 저장소: Firestore snapshots 대신 StreamController(sync)로 통화방·메시지를 흘리고, 마지막 전송 번역문을 sent에 남긴다
class TestCalls extends Fake implements CallRepository {
  final rooms = StreamController<CallRoom>.broadcast(sync: true);
  final messages = StreamController<List<CallMessage>>.broadcast(sync: true);
  String? sent;
  @override
  Stream<CallRoom> watchCall(String callId) => rooms.stream;
  @override
  Stream<List<CallMessage>> watchMessages(String callId) => messages.stream;
  @override
  Future<void> end(String callId) async {}
  // 재생 확인(acknowledge)이 차례를 넘긴다. 여기 passTurn은 아무것도 안 하고, 아래 LinkedCalls가 changeTurn으로 흉내 낸다
  Future<void> passTurn(String callId, String role) async {}
  @override
  Future<void> markReady(String callId, String role) async {}
  @override
  Future<void> acknowledge(String callId, String messageId, String role) =>
      passTurn(callId, role);
  @override
  Future<String> sendMessage(String callId,
      {required String speaker,
      required String original,
      required String translated,
      required String messageId,
      required String sourceLang,
      required String targetLang}) async {
    sent = translated;
    return 'message';
  }
}

/// 가짜 번역: 번역 방향('from->to')만 기록하고 'translated:목표 언어'를 돌려준다
class TestTranslation extends Fake implements TranslationRepository {
  String? direction;
  @override
  Future<String> translate(String text,
      {required String from, required String to}) async {
    direction = '$from->$to';
    return 'translated:$to';
  }
}

/// 가짜 음성: 재생 대신 '언어:문장'을 spoken에 쌓는다
class TestVoice extends Fake implements VoiceRepository {
  final spoken = <String>[];
  @override
  Future<void> speak(String text, {required String lang}) async {
    spoken.add('$lang:$text');
  }

  @override
  Future<void> stop() async {}
}

/// 가짜 신청서 저장소: 통화 중 신청서 호출을 아무 일 없이 받는다
class TestForms extends Fake implements FormRepository {
  @override
  Future<void> previewFromSpeech(String callId,
      {required String speaker, required String text, required String turnId, required int elapsed}) async {}
  @override
  Stream<ApplicationForm> watchForm(String callId) => const Stream.empty();
  @override
  Future<void> updateFromMessage(String callId,
      {required String messageId,
      required String speaker,
      required String original,
      required String translated,
      required int elapsed}) async {}
}

/// 가짜 폰 음성 인식: 받은 localeId와 onText 콜백(result)을 보관해 시험이 직접 문장을 넣는다
class TestSpeech extends Fake implements SpeechService {
  String? locale;
  void Function(String, bool)? result;
  @override
  Future<bool> prepare() async => true;
  @override
  Future<void> start(
      {required void Function(String, bool) onText,
      required void Function(String) onStatus,
      required String localeId,
      void Function()? onError}) async {
    locale = localeId;
    result = onText;
  }

  @override
  Future<void> stop() async {}
}

/// 가짜 Firestore 서비스: createCall이 저장하려던 통화방 문서(Map)를 saved에 남긴다
class TestCloud extends Fake implements CloudCallService {
  Map<String, dynamic>? saved;
  @override
  String? get currentUid => 'student';
  @override
  Future<String> addCall(Map<String, dynamic> data) async {
    saved = data;
    return 'call';
  }
}

/// 가짜 VoiceService(Gemini TTS 자리): ApiVoiceRepository가 넘긴 언어만 기록한다
class TestVoiceService extends Fake implements VoiceService {
  String? receivedLang;
  @override
  Future<void> speak(String text, {required String lang}) async {
    receivedLang = lang;
  }
}

// [강의 밖] 두 기기의 ViewModel이 동일한 통화방과 메시지를 주고받는 시험용 저장소.
class LinkedCalls extends TestCalls {
  final String studentLang;
  final history = <CallMessage>[];
  LinkedCalls(this.studentLang);
  /// 양쪽 준비가 끝난 통화방 snapshot을 turn만 바꿔 보낸다
  void changeTurn(String turn) {
    rooms.add(CallRoom(
        id: 'call',
        studentUid: 'student',
        staffUid: 'staff',
        staffDepartmentId: 'department',
        scholarshipId: 'scholarship',
        studentLang: studentLang,
        staffLang: 'ko',
        status: 'talking',
        studentReady: true,
        staffReady: true,
        turn: turn));
  }

  @override
  Future<String> sendMessage(String callId,
      {required String speaker,
      required String original,
      required String translated,
      required String messageId,
      required String sourceLang,
      required String targetLang}) async {
    final message = CallMessage(
        id: messageId,
        sequence: history.length + 1,
        sourceLang: sourceLang,
        targetLang: targetLang,
        speaker: speaker,
        original: original,
        translated: translated);
    history.add(message);
    messages.add(List.of(history));
    return message.id;
  }

  @override
  Future<void> passTurn(String callId, String role) async => changeTurn(role);
}

/// 대화 한 왕복용 번역: 정해진 방향·문장이 아니면 StateError로 시험을 실패시킨다
class ConversationTranslation extends Fake implements TranslationRepository {
  final String question;
  final String answer;
  final String lang;
  ConversationTranslation(this.lang, this.question, this.answer);
  @override
  Future<String> translate(String text,
      {required String from, required String to}) async {
    if (from == lang && to == 'ko' && text == question) return '마감일은 언제인가요?';
    if (from == 'ko' && to == lang && text == '마감일은 금요일입니다.') return answer;
    throw StateError('Wrong translation direction or source');
  }
}

// 시험 목록: 두 폰 한 왕복, TTS 언어 전달, 통화방 언어 저장, 역할별 송수신 언어
void main() {
  // 언어별 대화 한 왕복 (질문, 답). 지금은 영어(en) 하나
  final conversations = {
    'en': ['When is the deadline?', 'The deadline is Friday.'],
  };
  for (final entry in conversations.entries) {
    // 두 폰: 학생 질문이 한국어로 번역돼 담당자 폰에서 재생되고, 담당자 답이 영어로 번역돼 학생 폰에서 재생된다 (원문은 재생하지 않음)
    testWidgets('two phones translate before speaking: ${entry.key}',
        (tester) async {
      final calls = LinkedCalls(entry.key);
      final studentVoice = TestVoice();
      final staffVoice = TestVoice();
      final studentSpeech = TestSpeech();
      final staffSpeech = TestSpeech();
      final translation =
          ConversationTranslation(entry.key, entry.value[0], entry.value[1]);
      CallViewModel make(String role, TestVoice voice, TestSpeech speech) =>
          CallViewModel(
              callRepo: calls,
              translation: translation,
              voice: voice,
              formRepo: TestForms(),
              callId: 'call',
              role: role,
              locale: 'ko',
              speech: speech);
      final student = make('student', studentVoice, studentSpeech)..start();
      final staff = make('staff', staffVoice, staffSpeech)..start();
      calls.messages.add([]);
      calls.changeTurn('student');
      await tester.pump();
      expect(student.state, CallState.ready);
      await student.startSpeaking();
      await tester.pump();
      studentSpeech.result!(entry.value[0], true);
      await tester.pump(const Duration(seconds: 5));
      await tester.pump();
      expect(staff.messages.single.original, entry.value[0]);
      expect(staffVoice.spoken.last, 'ko:마감일은 언제인가요?');
      expect(staff.state, CallState.ready);
      await staff.startSpeaking();
      await tester.pump();
      staffSpeech.result!('마감일은 금요일입니다.', true);
      await tester.pump(const Duration(seconds: 5));
      await tester.pump();
      expect(student.messages.last.original, '마감일은 금요일입니다.');
      expect(student.messages.last.translated, entry.value[1]);
      expect(studentVoice.spoken.last, '${entry.key}:${entry.value[1]}');
      expect(studentVoice.spoken, isNot(contains('${entry.key}:마감일은 금요일입니다.')));
      student.dispose();
      staff.dispose();
      await calls.rooms.close();
      await calls.messages.close();
      await tester.pump();
    });
  }
  // ApiVoiceRepository.speak가 받는 사람 언어(lang)를 VoiceService에 그대로 넘긴다
  test('voice repository forwards the recipient language to TTS', () async {
    final service = TestVoiceService();
    await ApiVoiceRepository(service).speak('Translated message', lang: 'en');
    expect(service.receivedLang, 'en');
  });
  for (final lang in [kStudentLang]) {
    // createCall이 통화방 문서에 studentLang(en)·staffLang(ko)을 저장한다
    test('persists selected student language $lang', () async {
      final cloud = TestCloud();
      await FirebaseCallRepository(service: cloud).createCall(
          staffDepartmentId: 'department',
          scholarshipId: 'scholarship',
          studentLang: lang);
      expect(cloud.saved!['studentLang'], lang);
      expect(cloud.saved!['staffLang'], 'ko');
    });

    for (final role in ['staff', 'student']) {
      // 역할별 한 폰: 안내 음성 언어, 음성 인식 locale, 번역 방향, 받은 번역문 재생 언어가 모두 통화방 언어를 따른다
      testWidgets('$role sends and receives using room language $lang',
          (tester) async {
        final calls = TestCalls();
        final translation = TestTranslation();
        final voice = TestVoice();
        final speech = TestSpeech();
        final vm = CallViewModel(
            callRepo: calls,
            translation: translation,
            voice: voice,
            formRepo: TestForms(),
            callId: 'call',
            role: role,
            locale: 'ko',
            speech: speech);
        vm.start();
        calls.messages.add([]);
        calls.rooms.add(CallRoom(
            id: 'call',
            studentUid: 'student',
            staffDepartmentId: 'department',
            scholarshipId: 'scholarship',
            studentLang: lang,
            staffLang: 'ko',
            status: 'talking',
            studentReady: true,
            staffReady: true,
            turn: role));
        await tester.pump();
        expect(vm.state, CallState.ready);
        await vm.startSpeaking();
        await tester.pump();
        expect(vm.state, CallState.listening);
        final ownLang = role == 'student' ? lang : 'ko';
        expect(voice.spoken.first, '$ownLang:${AppStrings(ownLang).callIntro}');
        expect(
            speech.locale,
            role == 'staff'
                ? 'ko_KR'
                : 'en_US');
        speech.result!('source text', true);
        await tester.pump(const Duration(seconds: 5));
        final target = role == 'staff' ? lang : 'ko';
        expect(
            translation.direction, role == 'staff' ? 'ko->$lang' : '$lang->ko');
        expect(calls.sent, 'translated:$target');
        final receivedLang = role == 'student' ? lang : 'ko';
        calls.messages.add([
          CallMessage(
              id: 'remote',
              speaker: role == 'student' ? 'staff' : 'student',
              original: 'original text',
              translated: 'recipient translation')
        ]);
        await tester.pump();
        expect(voice.spoken.last, '$receivedLang:recipient translation');
        expect(vm.messages.single.original, 'original text');
        expect(vm.messages.single.translated, 'recipient translation');
        expect(voice.spoken, isNot(contains('$receivedLang:original text')));
        vm.dispose();
        await calls.rooms.close();
        await calls.messages.close();
        await tester.pump();
      });
    }
  }
}
