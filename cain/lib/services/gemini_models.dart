// ===== [구조] gemini_models.dart =====
// 역할: 앱이 쓰는 Gemini 모델 이름을 한곳에 모은 상수 (모델을 바꿀 때는 이 파일만 고친다)
// 계층: Service (상수만, import 없음: tool/gemini_key_test.dart도 같은 값을 쓴다)
// 누가 나를 쓰나: ai_text_service.dart AiTextService.ask(geminiTextModel), voice_service.dart VoiceService.speak(geminiTtsModel),
//   live_stt_service.dart LiveSttService._openSession(geminiLiveSttModel), tool/gemini_key_test.dart·live_stt_check.dart·make_script_audio.dart·make_selftest_voice.dart·tts_batch.dart
// 내가 쓰는 것: 없음 (문자열 상수 3개)
// 관련 흐름: [흐름:통역통화 5] [흐름:통역통화 6] [흐름:통역통화 7] [흐름:통화요약 3] [흐름:신청서작성 4]
// 수업 개념: [수업:2장 Dart] (const 상수) [수업:5장 생성형AI] (모델 이름)

/// [AI] 번역·요약·신청 사유 정리용 텍스트 모델
// [시험:Q38] 텍스트 모델 상수 geminiTextModel = 'gemini-3.5-flash-lite' (AiTextService.ask의 요청 URL에 들어간다)
const geminiTextModel = 'gemini-3.5-flash-lite';

/// [AI] [강의 밖] AI 음성(TTS) 모델
// [시험:Q38][시험:Q40] 음성 모델 상수 geminiTtsModel = 'gemini-3.8-flash-tts' (VoiceService.speak의 요청 URL에 들어간다)
const geminiTtsModel = 'gemini-3.8-flash-tts';

/// [AI] [강의 밖] 연속 받아쓰기(Live WebSocket) 모델 — CAIN_STT=live. 연결 점검: dart run tool/live_stt_check.dart
// [시험:Q38][시험:Q39] 실시간 받아쓰기 모델 상수 geminiLiveSttModel = 'gemini-3.5-transcribe-live' (LiveSttService setup의 'model')
const geminiLiveSttModel = 'gemini-3.5-transcribe-live';
