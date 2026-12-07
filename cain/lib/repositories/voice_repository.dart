// ===== [구조] voice_repository.dart =====
// 역할: 음성 재생 계약(abstract). 구현은 main.dart가 CAIN_DEMO로 고른다(기본 Api, --dart-define=CAIN_DEMO=true면 Demo).
// 계층: Repository
// 누가 나를 쓰나: CallViewModel(_playIntro·_speak·_onNoSpeech), ApplicationViewModel(_ask), main.dart(Provider<VoiceRepository>.value 등록)
// 내가 쓰는 것: 없음
// 관련 흐름: [흐름:통역통화 4] [흐름:통역통화 7] [흐름:신청서작성 3]
// 수업 개념: [수업:7장 Provider MVVM] [수업:6장 비동기HTTP]

/// 음성 재생 계약 (Demo / Api 구현 교체)
/// P5에서 speak()가 끝난 시점에 turn을 넘긴다.
/// [구조] [수업:7장 Provider MVVM] abstract Repository 계약.
/// 구현 교체: main.dart에서 CAIN_DEMO=true면 DemoVoiceRepository, 아니면(기본) ApiVoiceRepository(VoiceService()).
abstract class VoiceRepository {
  /// 재생이 끝나면 완료되는 Future (stop()하면 바로 완료)
  /// [흐름:통역통화 4] 안내 음성 / [흐름:통역통화 7] 번역문 재생 / [흐름:신청서작성 3] 질문 재생.
  /// [비동기] 호출한 ViewModel은 await로 재생 끝을 기다린다.
  Future<void> speak(String text, {required String lang});
  /// 재생 중단 (ViewModel 종료·dispose 때 호출)
  Future<void> stop();
}
