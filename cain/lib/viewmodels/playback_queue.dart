// ===== [구조] playback_queue.dart =====
// 역할: 상대 발화 재생 대기열(데이터만). CallViewModel에서 떼어 낸 도우미 클래스로, ChangeNotifier가 아니다
//       (상태 알림·재생·재생 확인은 CallViewModel._drainQueue()가 하고, 여기서는 "무엇을 어떤 순서로 재생할지"만 관리)
// 계층: ViewModel 도우미 (위젯·Navigator·Repository를 쓰지 않는다)
// 누가 나를 쓰나: CallViewModel(_onMessages: sync / _drainQueue: first·isAudioDone·markAudioDone·complete
//   / _onRoom: isPlayed / _checkMyTurn: isNotEmpty / _endLocal: clear), 테스트(call_segment_test, echo_dedup_test)
// 내가 쓰는 것: CallMessage (models/call_message.dart)
// 관련 흐름: [흐름:통역통화 7]
// 수업 개념: [수업:2장 Dart] [수업:4장 상태관리]
//
// ★ 순서 보장: 메시지가 늦게·뒤섞여 도착해도 sequence 순서로 끼워 넣는다 (문장 단위 전송에서 문장 순서가 바뀌지 않게)
import '../models/call_message.dart';

/// [흐름:통역통화 7] 받는 쪽 재생 대기열: 상대 발화를 sequence 순서로 한 번씩만 재생하게 한다 (CallViewModel._queue)
/// [시험:Q20][시험:Q45] 받는 쪽 중복 재생 방지 = PlaybackQueue(isPlayed, complete)
class PlaybackQueue {
  final List<CallMessage> _queue = []; // 재생할 상대 발화 (sequence 오름차순)
  final Set<String> _queued = {}; // 대기열에 넣은 id (한 번만 넣는다)
  final Set<String> _audioDone = {}; // 음성 재생까지 끝낸 id (재생 확인만 재시도할 때 다시 재생하지 않게)
  final Set<String> _played = {}; // delivery == 'played'인 id (지난 음성을 다시 재생하지 않게)

  /// 재생할 발화가 없는가
  bool get isEmpty => _queue.isEmpty;
  /// 재생할 발화가 남았는가 (_checkMyTurn: 남아 있으면 내 차례가 되지 않는다)
  bool get isNotEmpty => _queue.isNotEmpty;
  /// 다음에 재생할 발화 (sequence가 가장 작은 것)
  CallMessage get first => _queue.first;
  List<String> get ids => [for (final m in _queue) m.id]; // 테스트용

  /// [시험:Q20] 이미 재생 확인(played)까지 끝난 발화인가 → 다시 재생하지 않는다
  bool isPlayed(String id) => _played.contains(id);
  /// 음성 재생은 끝났는가 (재생 확인만 재시도할 때 소리를 다시 내지 않게)
  bool isAudioDone(String id) => _audioDone.contains(id);

  /// [흐름:통역통화 7] 새 발화 목록 반영: played는 기록, 상대(speaker != role)가 보낸 새 메시지만 sequence 순서로 끼워 넣는다
  /// [시험:Q45] watchMessages → CallViewModel._onMessages → sync
  void sync(List<CallMessage> messages, String role) {
    for (final m in messages) {
      if (m.delivery == 'played') _played.add(m.id);
      if (m.speaker != role && !_played.contains(m.id) && _queued.add(m.id)) {
        var at = _queue.length;
        while (at > 0 && _queue[at - 1].sequence > m.sequence) {
          at--;
        }
        _queue.insert(at, m);
      }
    }
  }

  /// 음성 재생이 끝난 발화로 기록한다 (재생 확인 전)
  void markAudioDone(String id) => _audioDone.add(id);

  /// 재생 확인까지 끝난 맨 앞 메시지를 뺀다
  /// [시험:Q20] complete: played로 기록 + 대기열에서 제거 (ack 성공 뒤 CallViewModel._drainQueue가 부른다)
  void complete(String id) {
    _played.add(id);
    _queued.remove(id);
    _queue.removeWhere((m) => m.id == id);
  }

  /// 대기열 비우기 (통화 종료 _endLocal)
  void clear() => _queue.clear();
}
