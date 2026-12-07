// ===== [구조] ai_text_service.dart =====
// 역할: Gemini API(generateContent)에 프롬프트를 보내 글자 답을 받는 HTTP 서비스 (번역·요약·신청 사유 정리 공용)
// 계층: Service
// 누가 나를 쓰나: ApiTranslationRepository·ApiAnalysisRepository (main.dart가 CAIN_DEMO가 아닐 때 AiTextService()를 만들어 넘김),
//   VoiceService(apiKey·checkGeminiKey·geminiError 재사용), LiveSttService(apiKey),
//   CallViewModel·ApplicationViewModel._aiError, CallSummaryScreen, ApiFormRepository(AiApiException.kind로 오류 종류 분기)
// 내가 쓰는 것: http, dart:convert(jsonEncode/jsonDecode), String.fromEnvironment('GEMINI_API_KEY'),
//   gemini_models.dart(geminiTextModel), gemini_response.dart(requestGemini 재시도, geminiText 응답 글자 꺼내기)
// 관련 흐름: [흐름:통역통화 6] [흐름:통화요약 3] [흐름:신청서작성 4]
// 수업 개념: [수업:5장 생성형AI] [수업:6장 비동기HTTP] [수업:2장 Dart] [수업:11장 AI활용]
import 'dart:convert';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:http/http.dart' as http;
import 'gemini_models.dart';
import 'gemini_response.dart';

// 5장 askAi: 키는 실행 시 --dart-define-from-file=env.json 으로 주입
// [AI] [수업:5장 생성형AI] 키 값은 코드에 쓰지 않고 실행할 때 주입받는다 (Demo 구현은 키가 아니라 --dart-define=CAIN_DEMO=true일 때만 main이 고른다. 키가 비면 오류 문구를 보여 준다)
// [시험:Q37] API 키: const apiKey = String.fromEnvironment('GEMINI_API_KEY') (env.json → --dart-define-from-file)
const apiKey = String.fromEnvironment('GEMINI_API_KEY');

// 모델 이름은 gemini_models.dart의 geminiTextModel 한곳에서 관리한다

/// 6장: 서버가 200이 아닌 상태 코드를 돌려줬을 때 던지는 예외 (P3 음성에서도 재사용)
/// [통신] [수업:6장 비동기HTTP] statusCode와 오류 종류(kind)를 담아 던진다 → ViewModel._aiError()가 kind로 오류 문구를 고른다
// [시험:Q44] AI 오류 예외 AiApiException(statusCode, kind) — kind는 checkGeminiKey·geminiError가 정한다
class AiApiException implements Exception {
  /// HTTP 상태 코드 (키가 없어 요청을 보내지 않은 noKey는 0)
  final int statusCode;
  // [강의 밖] 오류 종류: noKey / invalidKey / blocked / quota / model / other
  // ViewModel._aiError()가 이 값으로 오류 문구를 고른다
  // [시험:Q44] kind 값: noKey(키 없음, 0) / invalidKey(401, 400 API_KEY_INVALID) / blocked(403) / quota(429) / model(404) / other
  final String kind;

  const AiApiException(this.statusCode, [this.kind = 'other']);

  @override
  String toString() => 'AiApiException($statusCode, $kind)';
}

/// [강의 밖] 진단 로그에는 키의 존재 여부만 출력한다.
void logGeminiKey() {
  if (apiKey.isEmpty) {
    debugPrint(
        '[Gemini] 키 없음: env.json이 전달되지 않음 (--dart-define-from-file=env.json 확인)');
  } else {
    debugPrint('[Gemini] API 키 설정됨');
  }
}

/// 키가 비었으면 호출 전에 막는다 (main은 키가 없어도 Api 구현을 쓰므로 여기서 AiApiException(0, 'noKey') → 화면에 키 오류 문구)
// [시험:Q44] 키가 비면 noKey (요청을 보내지 않으므로 statusCode 0)
void checkGeminiKey() {
  if (apiKey.isEmpty) {
    logGeminiKey();
    throw const AiApiException(0, 'noKey');
  }
}

/// Gemini 오류 응답을 오류 종류(kind)로 나눈다.
/// Gemini는 키 오류를 401이 아니라 400(API_KEY_INVALID)·403(PERMISSION_DENIED)으로 돌려준다.
/// [강의 밖] 실패하면 statusCode, error.status, error.message를 debugPrint로 남긴다.
// [시험:Q44] 상태 코드 → kind: 401·400(API_KEY_INVALID) invalidKey, 403·PERMISSION_DENIED blocked, 429·RESOURCE_EXHAUSTED quota, 404 model, 그 밖 other
AiApiException geminiError(http.Response response) {
  final code = response.statusCode;
  var status = '';
  var message = '';
  try {
    final error = jsonDecode(utf8.decode(response.bodyBytes))['error'];
    status = error['status'] ?? '';
    message = error['message'] ?? '';
  } catch (_) {
    // body가 JSON이 아니면 상태 코드만으로 나눈다
  }
  debugPrint(
      '[Gemini] 실패 statusCode=$code, error.status=$status, error.message=$message');
  logGeminiKey();

  final body = response.body;
  if (code == 401 ||
      (code == 400 &&
          (body.contains('API_KEY_INVALID') ||
              message.contains('API key not valid')))) {
    return AiApiException(code, 'invalidKey');
  }
  if (code == 403 ||
      status == 'PERMISSION_DENIED' ||
      body.contains('API_KEY_SERVICE_BLOCKED')) {
    return AiApiException(code, 'blocked');
  }
  if (code == 429 || status == 'RESOURCE_EXHAUSTED') {
    return AiApiException(code, 'quota');
  }
  if (code == 404) return AiApiException(code, 'model');
  return AiApiException(code);
}

/// 번역·요약·정리용 AI 텍스트 호출 (5장 askAi와 같은 모양, Gemini API)
/// [구조] [AI] Repository가 프롬프트만 넘기면 AI 답 문자열을 돌려준다. 화면·ViewModel은 직접 쓰지 않는다
// [시험:Q37][시험:Q41] Gemini 텍스트 호출 서비스 (http 패키지 사용처 1: 텍스트)
class AiTextService {
  // 5장 askAi 모양: http.post → jsonDecode → candidates[0].content.parts[0].text
  // [강의 밖] maxOutputTokens 선택 인자: 요약 5항목은 300토큰이면 잘릴 수 있어 요약만 늘린다
  // [AI] [비동기] [흐름:통역통화 6] [흐름:통화요약 3] [흐름:신청서작성 4]
  // - 통역통화 6: 이전 단계: CallViewModel._finishTurn() → ApiTranslationRepository.translate() → ask() → 다음 단계: CallRepository.sendMessage()
  //   (CAIN_STT=live 기본 경로: CallViewModel._pumpSegments() → translate() → ask() → 다음 단계: CallRepository.sendSegment())
  // - 통화요약 3: 이전 단계: ApiTranslationRepository.summarize()(5개 키 JSON 프롬프트, maxOutputTokens: 600) → ask() → 다음 단계: _decodeObject() → CallSummary.fromJson()
  // - 신청서작성 4: 이전 단계: ApplicationViewModel._polish() → ApiTranslationRepository.polishReason() → ask() → 다음 단계: _decodeObject() → ReasonDraft.fromJson()
  // 매개변수: prompt(완성된 지시문), maxOutputTokens(답 길이 상한, 명명된 선택 매개변수). 반환: AI 답 글자
  // [AI] [수업:11장 구조화된 출력] responseSchema를 넘기면 responseMimeType 'application/json' + 스키마로 JSON만 받는다
  //   ([흐름:요구사항분석 3] ApiAnalysisRepository.analyze가 쓴다. 기존 번역·요약 호출은 넘기지 않아 body가 그대로다)
  // [시험:Q37][시험:Q41] ask(prompt): requestGemini(http.post) → generateContent, 헤더 x-goog-api-key, 응답은 geminiText(jsonDecode)
  Future<String> ask(String prompt,
      {int maxOutputTokens = 300, Map<String, dynamic>? responseSchema}) async {
    checkGeminiKey(); // [강의 밖] 키가 비면 호출하지 않고 noKey 오류
    // [통신] [비동기] [수업:6장 비동기HTTP] await http.post: 응답이 올 때까지 기다린다 (Future)
    final response = await requestGemini(() => http
        .post(
          Uri.parse(
              'https://generativelanguage.googleapis.com/v1beta/models/$geminiTextModel:generateContent'),
          // [통신] 헤더: x-goog-api-key 키 인증 + body가 JSON이라고 알림
          // [시험:Q37] 키는 URL이 아니라 헤더 'x-goog-api-key'에 apiKey로 넣는다
          headers: {
            'x-goog-api-key': apiKey,
            'Content-Type': 'application/json',
          },
          // [통신] [AI] [수업:5장 생성형AI] body: Map → jsonEncode로 JSON 문자열. 'contents' → 'parts' → 'text'에 프롬프트를 넣는다
          body: jsonEncode({
            'contents': [
              {
                'parts': [
                  {'text': prompt},
                ],
              },
            ],
            'generationConfig': {
              'maxOutputTokens': maxOutputTokens,
              // 생각(thinking)을 최소로 줄여 출력 한도를 먹지 않게 한다 (5장 effort none과 같은 목적)
              // Gemini 3.x는 thinkingBudget: 0을 거부(400)하므로 thinkingLevel: 'minimal'을 쓴다
              'thinkingConfig': {'thinkingLevel': 'minimal'},
              if (responseSchema != null) 'responseMimeType': 'application/json',
              if (responseSchema != null) 'responseSchema': responseSchema,
            },
          }),
        )
        // [강의 밖] [비동기] .timeout: 20초 안에 응답이 없으면 TimeoutException → ViewModel catch에서 aiTimeout 문구
        .timeout(const Duration(seconds: 20)));
    // [통신] [수업:6장 비동기HTTP] 상태 코드 확인: 200이 아니면 geminiError()로 AiApiException (429 = 사용량 초과 등)
    if (response.statusCode != 200) throw geminiError(response); // 6장
    // [통신] [수업:6장 비동기HTTP] jsonDecode: JSON 문자열 → Map (한글이 깨지지 않게 bodyBytes를 utf8로 풀어서)
    // jsonDecode는 이 파일이 아니라 gemini_response.dart의 geminiText() → geminiParts()가 한다 (candidates[0].content.parts의 text)
    return geminiText(response);
  }
}
