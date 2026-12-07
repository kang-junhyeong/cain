// [흐름:공지수집 3] 크롤러가 저장한 문서 → Notice 변환과 만료 판단 (Firestore 없이)
import 'package:cain/repositories/firestore_notice_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 8, 10);
  final crawled = {
    'title': '2026학년도 동계 국가근로장학생 모집',
    'titleEn': 'Winter 2026 National Work-Study Recruitment',
    'summary': '근로장학생 모집',
    'documents': ['신청서', '재학증명서'],
    'deadline': '2026-12-12',
    'url': 'https://www.koreatech.ac.kr/notice/view.es?post_seq=1',
    'expiresAt': '2027-01-10T00:00:00',
    'source': 'koreatech',
  };

  test('크롤러 문서는 문서 id와 기본 담당 부서를 갖는 Notice가 된다', () {
    final n = FirestoreNoticeRepository.fromDoc('koreatech_1', crawled);
    expect(n.id, 'koreatech_1');
    expect(n.contactId, 'contact_student_support');
    expect(n.templateId, isNull);
    expect(n.documents, ['신청서', '재학증명서']);
    expect(n.deadline, DateTime(2026, 12, 12));
  });

  test('마감이 지났거나 만료된 공지는 빠진다', () {
    final n = FirestoreNoticeRepository.fromDoc('a', crawled);
    expect(FirestoreNoticeRepository.isOpen(crawled, n, now), isTrue);
    final late = {...crawled, 'deadline': '2026-12-01'};
    expect(FirestoreNoticeRepository.isOpen(late, FirestoreNoticeRepository.fromDoc('b', late), now), isFalse);
    final expired = {...crawled, 'expiresAt': '2026-12-07T00:00:00'};
    expect(FirestoreNoticeRepository.isOpen(expired, FirestoreNoticeRepository.fromDoc('c', expired), now), isFalse);
  });
}
