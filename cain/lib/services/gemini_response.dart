// [강의 밖] 빈 응답·중단된 응답을 검사하고 일시적 서버 오류만 재시도한다.
import 'dart:convert';
import 'package:http/http.dart' as http;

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

String geminiText(http.Response response) {
  final text = geminiParts(response)
      .where((part) => part['thought'] != true && part['text'] is String)
      .map((part) => part['text'] as String)
      .join()
      .trim();
  if (text.isEmpty) throw const FormatException('Gemini returned no text');
  return text;
}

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
