/// 음성 재생 계약 (Demo / Api 구현 교체)
/// P5에서 speak()가 끝난 시점에 turn을 넘긴다.
abstract class VoiceRepository {
  /// 재생이 끝나면 완료되는 Future (stop()하면 바로 완료)
  Future<void> speak(String text, {required String lang});
  Future<void> stop();
}
