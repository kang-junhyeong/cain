// ===== [구조] stt_repository.dart =====
// 역할: 연속 받아쓰기 계약(abstract). 구현은 main.dart가 CAIN_STT로 고른다
//       - live(기본): FallbackSttRepository(primary: LiveSttRepository(api_stt_repository.dart) — Gemini Live, 문장 단위 segment 이벤트,
//         첫 연결이 실패하면 fallback: DeviceSttRepository(SpeechService))
//       - CAIN_SCRIPT=auto: ScriptSttRepository (마이크 없이 대본 대사를 자막처럼 흘려보냄)
//       - device: 이 계약을 쓰지 않고, CallViewModel이 기존 SpeechService(speech_to_text) 경로를 그대로 쓴다 (이전 동작과 100% 같게)
// 계층: Repository
// 누가 나를 쓰나: CallViewModel(_prepareMic·_startListening의 start·_endLiveTurn 등의 stop, CallScreen이 read로 주입),
//               ApplicationViewModel(_listenScript의 startReason, FormWorkScreen이 auto·파일 마이크일 때만 주입), main.dart, FallbackSttRepository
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

  /// [흐름:신청서작성 3] 신청 사유 받아쓰기. 실제 구현은 start와 같다.
  /// 대본 자동 모드(ScriptSttRepository)만 통화 대사 순서와 상관없이 신청 사유 대사를 쓴다
  Stream<SttEvent> startReason({required String lang});

  /// 받아쓰기 끝 (남은 자막은 마지막 segment로 내보낸 뒤 Stream을 닫는다)
  Future<void> stop();
}
