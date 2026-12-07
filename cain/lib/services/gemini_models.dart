// ===== [구조] gemini_models.dart =====
// 역할: 앱이 쓰는 Gemini 모델 이름을 한곳에 모은 상수 (모델을 바꿀 때는 이 파일만 고친다)
// 계층: Service (상수만, import 없음: tool/gemini_key_test.dart도 같은 값을 쓴다)
// 누가 나를 쓰나: ai_text_service.dart(텍스트), voice_service.dart(TTS), tool/gemini_key_test.dart

/// [AI] 번역·요약·신청 사유 정리용 텍스트 모델
const geminiTextModel = 'gemini-3.5-flash-lite';

/// [AI] [강의 밖] AI 음성(TTS) 모델
const geminiTtsModel = 'gemini-3.8-flash-tts';

/// [AI] [강의 밖] 연속 받아쓰기(Live WebSocket) 모델 — CAIN_STT=live. 연결 점검: dart run tool/live_stt_check.dart
const geminiLiveSttModel = 'gemini-3.5-transcribe-live';
