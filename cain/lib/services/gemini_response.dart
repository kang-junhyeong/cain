// ===== [구조] gemini_response.dart =====
// 역할: Gemini HTTP 응답 처리 공용 함수. 일시적 서버 오류 재시도(requestGemini), 응답 JSON에서
//       글자(geminiText)·음성(geminiAudio)이 들어 있는 위치를 꺼낸다. 빈 응답·중간에 끊긴 응답은 FormatException.
// 계층: Service (AiTextService·VoiceService가 함께 쓴다)
// 누가 나를 쓰나: services/ai_text_service.dart AiTextService.ask()(requestGemini·geminiText), services/voice_service.dart VoiceService.speak()(requestGemini·geminiAudio), tool/gemini_key_test.dart
// 내가 쓰는 것: package:http(http.Response), dart:convert(jsonDecode, utf8)
// 관련 흐름: [흐름:통역통화 6] [흐름:통역통화 7] [흐름:통화요약 3] [흐름:신청서작성 4]
// 수업 개념: [수업:5장 생성형AI] [수업:6장 비동기HTTP] [수업:11장 AI활용] — 5주차 jsonDecode로 응답에서 답 글자 위치 찾기
// [강의 밖] 빈 응답·중단된 응답을 검사하고 일시적 서버 오류만 재시도한다.
//
// Gemini generateContent 응답 모양 (시험: 답 글자가 어디 있나)
//   { "candidates": [ { "content": { "parts": [ { "text": "번역문" } ] }, "finishReason": "STOP" } ] }
//   음성(TTS)은 parts 안에 { "inlineData": { "mimeType": "audio/L16;...", "data": "base64 PCM" } }
import 'dart:convert';
import 'package:http/http.dart' as http;

/// [비동기] [강의 밖] 요청을 보내고, 429(사용량 초과)·500·502·503·504(일시적 서버 오류)면 최대 2번 더 보낸다.
/// 대기 시간: 1초(1 << 0) → 2초(1 << 1). 그 밖의 상태 코드(200, 400, 401, 403, 404)는 바로 돌려준다
/// → 호출한 쪽이 statusCode != 200이면 geminiError()로 AiApiException을 만든다.
/// wait는 테스트에서 실제로 기다리지 않게 바꿔 끼우는 용도다.
// [시험:Q37][시험:Q44] ask·speak의 http.post를 감싸는 재시도: 429·5xx는 최대 2번 더 보낸 뒤에도 실패하면 그 응답으로 geminiError(429 → quota)
Future<http.Response> requestGemini(
  Future<http.Response> Function() send, {
  Future<void> Function(Duration)? wait,
}) async {
  for (var attempt = 0;; attempt++) {
    final response = await send();
    if (attempt >= 2 ||
        ![429, 500, 502, 503, 504].contains(response.statusCode)) {
      return response;
    }
    final delay = Duration(seconds: 1 << attempt);
    if (wait != null) {
      await wait(delay);
    } else {
      await Future<void>.delayed(delay);
    }
  }
}

/// [통신] [수업:6장 비동기HTTP] 응답 본문 → jsonDecode → candidates[0].content.parts 목록
/// finishReason이 STOP이 아니면(예: MAX_TOKENS 토큰 한도, SAFETY 차단) 답이 잘렸으므로 FormatException
// [시험:Q37] 응답 jsonDecode는 여기서 한다 (utf8.decode(bodyBytes) → jsonDecode → candidates[0].content.parts)
List<Map<String, dynamic>> geminiParts(http.Response response) {
  final data = jsonDecode(utf8.decode(response.bodyBytes));
  final candidates = data is Map ? data['candidates'] : null;
  if (candidates is! List || candidates.isEmpty || candidates.first is! Map) {
    throw const FormatException('Gemini returned no candidates');
  }
  final candidate = candidates.first as Map;
  final reason = candidate['finishReason'];
  if (reason != null && reason != 'STOP') {
    throw FormatException('Gemini generation ended: $reason');
  }
  final content = candidate['content'];
  final parts = content is Map ? content['parts'] : null;
  if (parts is! List) throw const FormatException('Gemini returned no content');
  return parts.whereType<Map<String, dynamic>>().toList();
}

/// [AI] parts에서 text만 이어 붙인다. 생각(thought: true) 조각은 빼고, 비어 있으면 FormatException
String geminiText(http.Response response) {
  final text = geminiParts(response)
      .where((part) => part['thought'] != true && part['text'] is String)
      .map((part) => part['text'] as String)
      .join()
      .trim();
  if (text.isEmpty) throw const FormatException('Gemini returned no text');
  return text;
}

/// [AI] [강의 밖] parts에서 음성(inlineData, mimeType audio/...)을 찾는다 → VoiceService가 base64Decode → WAV로 감싸 재생
/// (11장 14쪽: inlineData에 base64로 담긴 데이터를 주고받는 모양)
// [시험:Q40] TTS 응답에서 음성(inlineData: base64 PCM + mimeType)을 꺼낸다 → VoiceService.speak가 WAV로 감싼다
Map<String, dynamic> geminiAudio(http.Response response) {
  for (final part in geminiParts(response)) {
    final inline = part['inlineData'];
    if (inline is Map<String, dynamic> &&
        inline['data'] is String &&
        (inline['data'] as String).isNotEmpty &&
        inline['mimeType'] is String &&
        (inline['mimeType'] as String).startsWith('audio/')) {
      return inline;
    }
  }
  throw const FormatException('Gemini returned no audio');
}
