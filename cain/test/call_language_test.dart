// [강의 밖] 통화방 언어가 양방향 번역·음성 인식·수신 재생까지 전달되는지 검증한다.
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
  // 재생 확인(acknowledge)이 차례를 넘긴다. 시험용 저장소는 changeTurn으로 흉내 낸다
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

class TestTranslation extends Fake implements TranslationRepository {
  String? direction;
  @override
  Future<String> translate(String text,
      {required String from, required String to}) async {
    direction = '$from->$to';
    return 'translated:$to';
  }
}

class TestVoice extends Fake implements VoiceRepository {
  final spoken = <String>[];
  @override
  Future<void> speak(String text, {required String lang}) async {
    spoken.add('$lang:$text');
  }

  @override
  Future<void> stop() async {}
}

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

void main() {
  final conversations = {
    'en': ['When is the deadline?', 'The deadline is Friday.'],
  };
  for (final entry in conversations.entries) {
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
  test('voice repository forwards the recipient language to TTS', () async {
    final service = TestVoiceService();
    await ApiVoiceRepository(service).speak('Translated message', lang: 'en');
    expect(service.receivedLang, 'en');
  });
  for (final lang in [kStudentLang]) {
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
