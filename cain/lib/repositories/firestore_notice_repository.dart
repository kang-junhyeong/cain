// ===== [구조] firestore_notice_repository.dart =====
// 역할: 크롤러가 Firestore notices에 저장한 실제 공지를 Notice로 바꿔 돌려준다. 선택 조건: --dart-define=CAIN_NOTICE=firestore (기본은 demo라 시연에서는 쓰지 않는다)
// 계층: Repository
// 누가 나를 쓰나: main.dart(Provider<NoticeRepository>.value) → ApiFormRepository(analyzeConversation의 latest), CallViewModel(_checkNoticeName의 latest)
// 내가 쓰는 것: NoticeService, Notice.fromJson
// 관련 흐름: [흐름:공지수집 3] [흐름:요구사항분석 2]
// 수업 개념: [수업:7장 Provider MVVM] [수업:10장 Firebase]
//
// 크롤러 문서에는 contactId·templateId가 없다 → Notice.fromJson 기본값(contact_student_support, null).
// templateId가 null이면 "찾은 서류" 카드에 "등록된 양식 없음"이 뜬다 (관리자가 문서에 templateId를 넣으면 양식 연결)
// 실패는 여기서 숨기지 않고 그대로 던진다. 받는 쪽이 처리한다: ApiFormRepository.analyzeConversation은 빈 목록으로 분석을 계속하고,
// CallViewModel._checkNoticeName은 빈 목록으로 두어 '확인 중' 카드만 띄우지 않는다
import '../models/notice.dart';
import '../services/notice_service.dart';
import 'notice_repository.dart';

/// [구조] [수업:10장 Firebase] NoticeRepository의 Firestore 구현 (CAIN_NOTICE=firestore)
class FirestoreNoticeRepository implements NoticeRepository {
  final NoticeService _service;
  List<Notice>? _cache;
  DateTime? _cachedAt;
  // 캐시 유지 시간 10분. 분석은 확정 문장이 올 때마다(디바운스 없음) 돌지만 Firestore 공지 읽기는 10분에 한 번이다
  static const _cacheFor = Duration(minutes: 10); // 통화 중 1.5초마다 분석해도 Firestore는 10분에 한 번만 읽는다

  FirestoreNoticeRepository(this._service);

  /// [흐름:공지수집 3] Firestore 문서(id + Map) → Notice. 문서에 id 필드가 없으니 문서 id를 넣는다
  static Notice fromDoc(String id, Map<String, dynamic> data) =>
      Notice.fromJson({...data, 'id': id});

  /// 만료(expiresAt 지남)·마감 지난 공지는 뺀다
  static bool isOpen(Map<String, dynamic> data, Notice n, DateTime now) {
    final expires = Notice.fromJson({'deadline': data['expiresAt']}).deadline;
    if (expires != null && expires.isBefore(now)) return false;
    final deadline = n.deadline;
    return deadline == null || !deadline.isBefore(DateTime(now.year, now.month, now.day));
  }

  /// [흐름:요구사항분석 2] 최근 공지 중 아직 열린(만료·마감 전) 공지 목록. 10분 캐시
  @override
  Future<List<Notice>> latest() async {
    final now = DateTime.now();
    if (_cache != null && _cachedAt != null && now.difference(_cachedAt!) < _cacheFor) {
      return _cache!;
    }
    final query = await _service.recent();
    final list = <Notice>[];
    for (final d in query.docs) {
      final n = fromDoc(d.id, d.data());
      if (isOpen(d.data(), n, now)) list.add(n);
    }
    _cache = list;
    _cachedAt = now;
    return list;
  }

  /// latest() 결과에서 제목·영문 제목·요약·서류 이름에 검색어가 들어간 공지 (빈 검색어면 전체)
  @override
  Future<List<Notice>> search(String query) async {
    final q = query.trim().toLowerCase();
    final all = await latest();
    if (q.isEmpty) return all;
    return all
        .where((n) => '${n.title} ${n.titleEn} ${n.summary} ${n.documents.join(' ')}'.toLowerCase().contains(q))
        .toList();
  }

  /// 캐시에서 먼저 찾고, 없으면 Firestore 문서 1개를 읽는다 (없으면 null)
  @override
  Future<Notice?> findById(String id) async {
    for (final n in _cache ?? const <Notice>[]) {
      if (n.id == id) return n;
    }
    final doc = await _service.byId(id);
    final data = doc.data();
    return data == null ? null : fromDoc(doc.id, data);
  }
}
