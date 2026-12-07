// ===== [구조] firestore_notice_test.dart =====
// 역할: 크롤러가 Firestore notices에 저장한 문서(Map)를 FirestoreNoticeRepository.fromDoc이 Notice로 바꾸는지,
//       isOpen이 마감일·만료일(expiresAt)이 지난 공지를 빼는지 확인한다.
// [흐름:공지수집 3] 크롤러가 저장한 문서 → Notice 변환과 만료 판단 (Firestore 없이)
// 계층: 테스트 (Repository의 static 함수 단위 테스트, Firestore 연결 없음)
// 누가 나를 쓰나: flutter test test/firestore_notice_test.dart
// 내가 쓰는 것: FirestoreNoticeRepository.fromDoc·isOpen (repositories/firestore_notice_repository.dart, CAIN_NOTICE=firestore일 때 쓰는 구현)
// 관련 흐름: [흐름:공지수집 3]
// 수업 개념: [수업:10장 Firebase] (Firestore 문서 → 모델) [수업:2장 Dart] (Map 펼치기 ...) [강의 밖] (flutter_test)
import 'package:cain/repositories/firestore_notice_repository.dart';
import 'package:flutter_test/flutter_test.dart';

// 시험 목록: fromDoc 변환 1개, isOpen 마감 판단 1개
void main() {
  // 시험 기준 시각 (2026-12-08 10시)
  final now = DateTime(2026, 12, 8, 10);
  // 크롤러가 저장한 공지 문서 예 (contactId·templateId 없음)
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

  // fromDoc: 문서 id가 Notice.id, contactId는 기본값 contact_student_support, templateId null, 서류·마감 변환
  test('크롤러 문서는 문서 id와 기본 담당 부서를 갖는 Notice가 된다', () {
    final n = FirestoreNoticeRepository.fromDoc('koreatech_1', crawled);
    expect(n.id, 'koreatech_1');
    expect(n.contactId, 'contact_student_support');
    expect(n.templateId, isNull);
    expect(n.documents, ['신청서', '재학증명서']);
    expect(n.deadline, DateTime(2026, 12, 12));
  });

  // isOpen: 마감일(deadline)이나 만료일(expiresAt)이 지났으면 false
  test('마감이 지났거나 만료된 공지는 빠진다', () {
    final n = FirestoreNoticeRepository.fromDoc('a', crawled);
    expect(FirestoreNoticeRepository.isOpen(crawled, n, now), isTrue);
    final late = {...crawled, 'deadline': '2026-12-01'};
    expect(FirestoreNoticeRepository.isOpen(late, FirestoreNoticeRepository.fromDoc('b', late), now), isFalse);
    final expired = {...crawled, 'expiresAt': '2026-12-07T00:00:00'};
    expect(FirestoreNoticeRepository.isOpen(expired, FirestoreNoticeRepository.fromDoc('c', expired), now), isFalse);
  });
}
