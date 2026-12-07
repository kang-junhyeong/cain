// ===== [구조] notice_repository.dart =====
// 역할: 장학 공지 조회 계약(abstract) + 대화와 관련 있는 공지 후보를 고르는 순수 함수(rankNotices)
//       구현은 main.dart가 CAIN_NOTICE로 고른다(기본 firestore → FirestoreNoticeRepository, demo → DemoNoticeRepository)
// 계층: Repository
// 누가 나를 쓰나: ApiFormRepository(분석용 공지 후보), ScholarshipInquiryViewModel(최신 공지 목록·검색), main.dart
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
