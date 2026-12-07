// ===== [구조] segment_splitter.dart =====
// 역할: 받아쓰기 자막(interim)·확정(final)을 문장(segment)으로 나누는 순수 로직 (시각은 인자로 받아 테스트할 수 있다)
//       기본은 서버의 확정 이벤트(쉼마다). 확정이 8초 넘게 안 오면 지금 자막을 강제로 한 문장으로 자른다.
//       강제로 자른 앞부분은 뒤에 오는 자막·확정에서 빼서 같은 말이 두 번 전송되지 않게 한다.
// 계층: Repository (LiveSttRepository가 쓴다)
// 누가 나를 쓰나: LiveSttRepository(api_stt_repository.dart: 자막·확정 이벤트마다 onInterim·onFinal, 1초마다 tick, stop 때 flush)
// 내가 쓰는 것: 없음 (Dart 기본 String·DateTime·Duration만)
// 관련 흐름: [흐름:통역통화 5]
// 수업 개념: [강의 밖]

/// [강의 밖] 받아쓰기 자막·확정을 문장 단위로 나누는 도우미 (ChangeNotifier 아님)
class SegmentSplitter {
  /// 확정 없이 이만큼 지나면 자막을 강제로 한 문장으로 자른다 (기본 8초)
  final Duration maxWait;

  SegmentSplitter({this.maxWait = const Duration(seconds: 8)});

  String _sent = ''; // 강제 분할로 이미 내보낸 앞부분 (이번 발화 기준)
  String _interim = ''; // 최신 자막 (서버가 준 그대로, 이번 발화 누적)
  DateTime? _since; // 마지막 문장 이후 첫 자막 시각

  /// 자막 → 화면에 보일 문구 (이미 내보낸 앞부분 제외)
  String onInterim(String text, DateTime now) {
    _since ??= now;
    _interim = text.trim();
    return _strip(_interim);
  }

  /// 확정 → 내보낼 문장 (없으면 null). 다음 발화를 위해 상태를 비운다
  String? onFinal(String text) {
    final out = _strip(text.trim());
    _sent = '';
    _interim = '';
    _since = null;
    return out.isEmpty ? null : out;
  }

  /// 주기 확인(1초마다): 확정 없이 maxWait가 지나면 지금 자막을 강제로 한 문장으로
  String? tick(DateTime now) {
    if (_since == null || now.difference(_since!) < maxWait) return null;
    final out = _strip(_interim);
    if (out.isEmpty) return null;
    _sent = _interim;
    _since = now;
    return out;
  }

  /// 받아쓰기를 끝낼 때: 확정되지 않은 자막이 남아 있으면 마지막 문장으로
  String? flush() {
    final out = _strip(_interim);
    _sent = '';
    _interim = '';
    _since = null;
    return out.isEmpty ? null : out;
  }

  String _strip(String text) {
    if (_sent.isNotEmpty && text.startsWith(_sent)) return text.substring(_sent.length).trim();
    return text;
  }
}
