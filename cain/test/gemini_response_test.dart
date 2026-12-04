// [강의 밖] 외부 API 호출 없이 실패 응답과 제한된 재시도를 검증한다.
import 'dart:convert';
import 'package:cain/services/ai_text_service.dart';
import 'package:cain/services/gemini_response.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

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
  test('combines UTF-8 text parts and excludes thinking', () {
    expect(
        geminiText(answer([
          {'text': 'internal', 'thought': true},
          {'text': '안녕'},
          {'text': '하세요'},
        ])),
        '안녕하세요');
  });
  test('blocked or empty response is a controlled error', () {
    expect(() => geminiText(http.Response('{"candidates":[]}', 200)),
        throwsFormatException);
    expect(() => geminiText(answer([])), throwsFormatException);
  });
  test('truncated output is not accepted as a complete translation', () {
    expect(
        () => geminiText(answer([
              {'text': 'partial'}
            ], reason: 'MAX_TOKENS')),
        throwsFormatException);
  });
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
  test('quota errors stop after three total requests', () async {
    var calls = 0;
    final response = await requestGemini(() async {
      calls++;
      return http.Response('', 429);
    }, wait: (_) async {});
    expect(calls, 3);
    expect(response.statusCode, 429);
  });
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
