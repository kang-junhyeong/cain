// ===== [구조] stt_event.dart =====
// 역할: 연속 받아쓰기(CAIN_STT=live) 이벤트 1개: 자막(interim) / 확정 문장(segment) / 오류(error)
// 계층: Model
// 누가 나를 쓰나: LiveSttService → SttRepository(Live·Device·Fallback·Script) → CallViewModel·ApplicationViewModel
// 내가 쓰는 것: 없음 (순수 Dart)
// 관련 흐름: [흐름:통역통화 5] [흐름:통역통화 6]
// 수업 개념: [수업:2장 Dart]

/// 받아쓰기 이벤트 종류
enum SttEventType {
  // [시험:Q30] 중간 결과: CallViewModel._onLiveEvent가 _preview로 넘겨 '확인 중' 칸을 만든다
  interim, // 말하는 중 자막 (계속 바뀜)
  // [시험:Q19] 확정 문장: _onLiveEvent → SegmentGuard.accept → _enqueueSegment → _pumpSegments
  segment, // 확정 문장 (쉼마다 1개) → 번역·전송 단위
  error, // 연결 실패 (재연결도 실패)
  notice, // 상태 알림 (text: 'switched' = 폰 음성 인식으로 전환, 'reconnecting' = 재연결 중). 화면 한 줄 표시용
}

/// [수업:2장 Dart] final 필드 + const 생성자
class SttEvent {
  /// 이벤트 종류
  final SttEventType type;
  /// 자막·확정 문장 글자, 또는 오류·알림 내용
  final String text;

  const SttEvent(this.type, this.text);

  const SttEvent.interim(this.text) : type = SttEventType.interim;
  const SttEvent.segment(this.text) : type = SttEventType.segment;
  const SttEvent.error(this.text) : type = SttEventType.error;
  const SttEvent.notice(this.text) : type = SttEventType.notice;
}
