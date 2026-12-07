// ===== [구조] segment_guard.dart =====
// 역할: 받아쓰기 확정 문장(segment) 거름망(데이터만). CallViewModel에서 떼어 낸 도우미 클래스로, ChangeNotifier가 아니다.
//       "한 발화 = 번역 1회·전송 1회·재생 1회"를 지키려고, 번역·전송 전에 아래 문장을 버린다.
//       1) 상대 언어 문장 = 상대 폰 스피커 소리(번역문)가 내 마이크로 들어온 것 (에코)
//          12/07 폰 B모드: 학생 마이크(en-US)가 담당자 폰이 재생한 한국어 번역문을 한국어 그대로 받아써서
//          새 문장으로 전송 → 담당자 폰이 또 재생 → 같은 번역이 계속 반복됐다 (tool/live_stt_check.dart로 확인)
//       2) 내가 이번 차례에 보낸 번역문과 비슷한 문장 (에코가 같은 언어로 받아써진 경우)
//       3) 이번 차례에 이미 보낸 문장과 같은 문장 (같은 확정이 두 번 온 경우)
//       4) 이미 보낸 문장을 앞부분에 포함한 누적 문장은 새 부분만 남긴다
// 계층: ViewModel 도우미 (위젯·Navigator·Repository 호출 없음. 낱말 비교는 script_repository.dart의 순수 함수 wordOverlap)
// 누가 나를 쓰나: CallViewModel(_startListening: start / _onLiveEvent: isEcho·accept / _pumpSegments: addEcho)
// 내가 쓰는 것: wordOverlap (repositories/script_repository.dart의 순수 함수), RegExp
// 관련 흐름: [흐름:통역통화 5] [흐름:통역통화 6]
// 수업 개념: [수업:2장 Dart] [강의 밖] (정규식 RegExp)
import '../repositories/script_repository.dart' show wordOverlap;

/// [흐름:통역통화 6] 보내는 쪽 확정 문장 거름망: 에코·중복 문장을 번역·전송 전에 버린다 (CallViewModel._guard)
/// [시험:Q20] 보내는 쪽 중복 전송 방지 = SegmentGuard(accept, isEcho)
class SegmentGuard {
  static const _sameLimit = 0.8; // 이미 보낸 문장과 이만큼 겹치면 같은 문장
  static const _echoLimit = 0.6; // 내가 보낸 번역문과 이만큼 겹치면 에코

  String _lang = 'en'; // 내가 말하는 언어
  final List<String> _sent = []; // 이번 차례에 보낸 원문 (순서대로)
  final List<String> _echoes = []; // 이번 차례에 상대 폰이 재생할 번역문

  /// 새 차례 시작: 이전 차례 기록을 비운다
  void start(String lang) {
    _lang = lang;
    _sent.clear();
    _echoes.clear();
  }

  /// 상대 언어 문장인가 (학생 영어 ↔ 담당자 한국어)
  bool isForeign(String text) {
    final hangul = RegExp(r'[가-힣]').allMatches(text).length;
    final latin = RegExp(r'[A-Za-z]').allMatches(text).length;
    if (_lang == 'ko') return hangul == 0 && latin > 0;
    return hangul > latin;
  }

  /// 중간 결과(자막)도 에코면 무시한다: 화면 자막·3초 침묵 타이머에 쓰지 않는다
  /// [시험:Q20] isEcho: 상대 언어 문장이거나 내가 보낸 번역문과 60% 이상 겹치면 에코
  bool isEcho(String text) {
    final t = text.trim();
    if (t.isEmpty) return false;
    if (isForeign(t)) return true;
    return _echoes.any((e) => wordOverlap(t, e) >= _echoLimit);
  }

  /// 확정 문장 → 번역·전송할 문장. 보내지 않을 문장이면 null. 통과한 문장은 '보냄'으로 기록한다
  /// [시험:Q19][시험:Q20] accept: CallViewModel._onLiveEvent(segment)가 부른다 → 통과하면 _enqueueSegment
  String? accept(String text) {
    final t = text.trim();
    if (t.isEmpty || isEcho(t)) return null;
    final rest = _stripSent(t);
    if (rest.isEmpty || isEcho(rest)) return null;
    if (_sent.any((s) => wordOverlap(rest, s) >= _sameLimit)) return null;
    _sent.add(rest);
    return rest;
  }

  /// 보낸 문장의 번역문 기록 (상대 폰이 이것을 소리 내어 읽는다)
  void addEcho(String translated) {
    if (translated.trim().isNotEmpty) _echoes.add(translated.trim());
  }

  /// 누적 문장: 앞부분이 이미 보낸 문장(전체 이어 붙인 것 또는 마지막 문장)과 같으면 그 뒤만 남긴다.
  /// 낱말 단위로 비교하고, 대소문자·문장부호 차이는 무시한다
  String _stripSent(String text) {
    if (_sent.isEmpty) return text;
    final words = text.split(RegExp(r'\s+'));
    final norm = words.map(_norm).toList();
    for (final prefix in [_sent.join(' '), ..._sent.reversed]) {
      final p = prefix.split(RegExp(r'\s+')).map(_norm).where((w) => w.isNotEmpty).toList();
      if (p.isEmpty || p.length > norm.length) continue;
      var same = true;
      for (var i = 0; i < p.length; i++) {
        if (norm[i] != p[i]) {
          same = false;
          break;
        }
      }
      if (same) return words.skip(p.length).join(' ').trim();
    }
    return text;
  }

  static String _norm(String w) =>
      w.toLowerCase().replaceAll(RegExp(r"[^\p{L}\p{N}']", unicode: true), '');
}
