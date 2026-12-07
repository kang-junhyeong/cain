// ===== [구조] stt_repository.dart =====
// 역할: 연속 받아쓰기 계약(abstract). 구현은 main.dart가 CAIN_STT로 고른다
//       - live(기본): LiveSttRepository(api_stt_repository.dart) — Gemini Live, 문장 단위 segment 이벤트
//       - device: 이 계약을 쓰지 않고, CallViewModel이 기존 SpeechService(speech_to_text) 경로를 그대로 쓴다 (이전 동작과 100% 같게)
// 계층: Repository
// 누가 나를 쓰나: CallViewModel(_startListening·_finishTurn), main.dart
// 내가 쓰는 것: SttEvent
// 관련 흐름: [흐름:통역통화 5] [흐름:통역통화 6]
// 수업 개념: [수업:7장 Provider MVVM] [수업:8장 실시간통신]
import '../models/stt_event.dart';

/// [구조] [수업:7장 Provider MVVM] abstract Repository 계약
abstract class SttRepository {
  /// 마이크 권한 확인(처음이면 요청)
  Future<bool> prepare();

  /// 연속 받아쓰기 시작. lang: 'en' | 'ko'. 반환: interim(자막) / segment(확정 문장) / error
  Stream<SttEvent> start({required String lang});

  /// 받아쓰기 끝 (남은 자막은 마지막 segment로 내보낸 뒤 Stream을 닫는다)
  Future<void> stop();

  /// 새 통화를 시작할 때 CallViewModel.start()가 부른다. Live는 할 일이 없고,
  /// [시연 고정] ScriptSttRepository(CAIN_SCRIPT=auto)는 대본을 첫 대사부터 다시 시작한다
  void reset();
}
