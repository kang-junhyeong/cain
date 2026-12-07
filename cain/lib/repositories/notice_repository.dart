// ===== [구조] notice_repository.dart =====
// 역할: 장학 공지 조회 계약(abstract) + 대화와 관련 있는 공지 후보를 고르는 순수 함수(rankNotices)
//       구현은 main.dart가 CAIN_NOTICE로 고른다(기본 demo → DemoNoticeRepository, firestore → FirestoreNoticeRepository)
// 계층: Repository
// 누가 나를 쓰나: main.dart(Provider<NoticeRepository>.value 등록), ApiFormRepository(latest·rankNotices·noticeNamedIn: 분석용 공지 후보),
//               CallViewModel(_checkNoticeName: latest·noticeNamedIn, CallScreen이 read로 주입), DemoAnalysisRepository(noticeNamedIn)
//               (장학금 문의 화면은 쓰지 않는다: 2026-12-07 범위 제외)
// 내가 쓰는 것: Notice(models/notice.dart)
// 관련 흐름: [흐름:요구사항분석 2] [흐름:공지수집 3]
// 수업 개념: [수업:7장 Provider MVVM]
import '../models/notice.dart';

/// [구조] [수업:7장 Provider MVVM] abstract Repository 계약
abstract class NoticeRepository {
  /// 마감 전 공지(마감이 가까운 순). 마감이 없는 공지는 뒤에
  Future<List<Notice>> latest();

  /// 제목·요약·서류에 검색어가 들어간 공지
  Future<List<Notice>> search(String query);

  /// id로 한 건 (없으면 null)
  Future<Notice?> findById(String id);
}

/// [흐름:요구사항분석 2] [강의 밖] 대화와 겹치는 낱말이 많은 공지를 위로 올려 상위 [limit]개를 고른다.
/// - 마감이 지난 공지는 뺀다 (now 기준, 테스트에서 시각을 넘길 수 있게 인자로 받는다)
/// - 낱말: 공지 제목·서류의 2글자 이상 덩어리. 한국어는 띄어쓰기를 지우고 비교 (받아쓰기가 띄어쓰기를 다르게 적어도 걸리게)
/// - 겹치는 낱말이 없어도 마감 순으로 채워 AI가 후보를 볼 수 있게 한다
List<Notice> rankNotices(List<Notice> notices, String conversation, {int limit = 10, DateTime? now}) {
  final at = now ?? DateTime.now();
  final text = conversation.toLowerCase().replaceAll(RegExp(r'\s+'), '');
  int score(Notice n) {
    final words = <String>{};
    for (final source in [n.title, n.titleEn, ...n.documents]) {
      for (final w in source.toLowerCase().split(RegExp(r'[\s()\[\],./·\-]+'))) {
        if (w.length >= 2 && w != '시연용' && w != 'demo') words.add(w);
      }
    }
    return words.where(text.contains).length;
  }

  final open = notices.where((n) => n.deadline == null || n.deadline!.isAfter(at)).toList();
  final scored = {for (final n in open) n.id: score(n)};
  open.sort((a, b) {
    final s = scored[b.id]!.compareTo(scored[a.id]!);
    if (s != 0) return s;
    final da = a.deadline ?? DateTime(9999);
    final db = b.deadline ?? DateTime(9999);
    return da.compareTo(db);
  });
  return open.take(limit).toList();
}

/// [흐름:요구사항분석 2] [강의 밖] 이름 비교용 글자: 소문자, 연도(4자리)·괄호 안(시연용·Demo)·공백·문장부호를 지운다
/// 예: "2026 외국인 유학생 학업장려장학금 (시연용)" → "외국인유학생학업장려장학금"
String noticeNameKey(String text) => text
    .toLowerCase()
    .replaceAll(RegExp(r'\([^)]*\)'), '')
    .replaceAll(RegExp(r'\b\d{4}\b'), '')
    .replaceAll(RegExp(r"[^\p{L}\p{N}]", unicode: true), '');

/// [흐름:요구사항분석 2] 대화에 공지 이름(한국어 제목 또는 영어 제목)이 그대로 나오면 그 공지. 없으면 null
/// 여러 개면 이름이 긴 것(더 구체적인 것)을 고른다
Notice? noticeNamedIn(String conversation, List<Notice> notices) {
  final text = noticeNameKey(conversation);
  Notice? best;
  var bestLength = 0;
  for (final n in notices) {
    for (final name in [n.title, n.titleEn]) {
      final key = noticeNameKey(name);
      if (key.length >= 6 && text.contains(key) && key.length > bestLength) {
        best = n;
        bestLength = key.length;
      }
    }
  }
  return best;
}
