// ===== [구조] gemini_response_test.dart =====
// 역할: Gemini 응답 처리 함수 시험. 외부 API 호출 없이 가짜 http.Response로 확인한다.
//       글자 parts 합치기(thought 제외), 빈·차단·잘린(MAX_TOKENS) 응답은 FormatException, 음성 inlineData 찾기,
//       503 재시도(1초·2초 대기), 429는 총 3번까지, 400·401·403·404는 재시도 없음, 잘못된 키 메시지 → invalidKey
// 계층: 테스트 (단위 시험)
// 누가 이 파일을 쓰나: flutter test test/gemini_response_test.dart
// 이 파일이 쓰는 것: geminiText·geminiAudio·requestGemini (lib/services/gemini_response.dart), geminiError·AiApiException.kind (lib/services/ai_text_service.dart)
// 관련 흐름: [흐름:통역통화 6] [흐름:통역통화 7] [흐름:통화요약 3]
// 관련 시험 문제: [시험:Q37] (응답 JSON에서 답 글자 꺼내기·재시도) [시험:Q44] (오류 kind)
// 수업 개념: [수업:5장 생성형AI] [수업:6장 비동기HTTP] [강의 밖] (재시도·응답 검사)
import 'dart:convert';
import 'package:cain/services/ai_text_service.dart';
import 'package:cain/services/gemini_response.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

// 시험용 가짜 Gemini 응답 만들기: candidates[0].content.parts와 finishReason을 넣은 200 응답
http.Response answer(List<Map<String, dynamic>> parts,
        {String reason = 'STOP'}) =>
    http.Response.bytes(
        utf8.encode(jsonEncode({
          'candidates': [
            {
              'finishReason': reason,
              'content': {'parts': parts}
            }
          ],
        })),
        200);

void main() {
  // 여러 글자 parts를 이어 붙이고 생각(thought: true) 부분은 빼는지
  test('combines UTF-8 text parts and excludes thinking', () {
    expect(
        geminiText(answer([
          {'text': 'internal', 'thought': true},
          {'text': '안녕'},
          {'text': '하세요'},
        ])),
        '안녕하세요');
  });
  // 후보가 없거나 parts가 빈 응답은 FormatException으로 막는지
  test('blocked or empty response is a controlled error', () {
    expect(() => geminiText(http.Response('{"candidates":[]}', 200)),
        throwsFormatException);
    expect(() => geminiText(answer([])), throwsFormatException);
  });
  // 중간에 잘린 응답(finishReason MAX_TOKENS)은 완성된 번역으로 받지 않는지
  test('truncated output is not accepted as a complete translation', () {
    expect(
        () => geminiText(answer([
              {'text': 'partial'}
            ], reason: 'MAX_TOKENS')),
        throwsFormatException);
  });
  // 첫 part가 글자여도 inlineData(음성)를 찾고, 음성이 없으면 FormatException인지
  test('finds audio even if the first part is text', () {
    expect(
        geminiAudio(answer([
          {'text': 'description'},
          {
            'inlineData': {'data': 'AAAA', 'mimeType': 'audio/L16;rate=24000'}
          },
        ]))['data'],
        'AAAA');
    expect(
        () => geminiAudio(answer([
              {'text': 'no audio'}
            ])),
        throwsFormatException);
  });
  // 503 서버 오류는 1초·2초 기다린 뒤 다시 보내 세 번째에 성공하는지
  test('server failure recovers with bounded backoff', () async {
    var calls = 0;
    final delays = <Duration>[];
    final response = await requestGemini(() async {
      calls++;
      return http.Response('', calls < 3 ? 503 : 200);
    }, wait: (duration) async {
      delays.add(duration);
    });
    expect(response.statusCode, 200);
    expect(calls, 3);
    expect(delays, [const Duration(seconds: 1), const Duration(seconds: 2)]);
  });
  // 429(사용량 초과)는 총 3번 요청한 뒤 멈추고 429를 그대로 돌려주는지
  test('quota errors stop after three total requests', () async {
    var calls = 0;
    final response = await requestGemini(() async {
      calls++;
      return http.Response('', 429);
    }, wait: (_) async {});
    expect(calls, 3);
    expect(response.statusCode, 429);
  });
  // 400·401·403·404는 다시 보내도 소용없으므로 한 번만 요청하는지
  test('invalid keys and unsupported models are not retried', () async {
    for (final code in [400, 401, 403, 404]) {
      var calls = 0;
      await requestGemini(() async {
        calls++;
        return http.Response('', code);
      }, wait: (_) async {});
      expect(calls, 1);
    }
  });
  // 폰 로그에 나온 400 "API key not valid" 응답을 invalidKey 오류로 바꾸는지
  test('device log invalid-key message maps to the key error', () {
    final error = geminiError(http.Response(
        jsonEncode({
          'error': {
            'status': 'INVALID_ARGUMENT',
            'message': 'API key not valid. Please pass a valid API key.'
          },
        }),
        400));
    expect(error.kind, 'invalidKey');
  });
}
