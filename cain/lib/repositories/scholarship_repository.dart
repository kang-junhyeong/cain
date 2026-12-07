// ===== [구조] scholarship_repository.dart =====
// 역할: 장학금 조회 계약(abstract). main.dart는 키와 상관없이 항상 DemoScholarshipRepository()를 넣는다.
// 계층: Repository
// 누가 나를 쓰나: ScholarshipInquiryViewModel(findByUrl), ApplicationViewModel(getAll), FormReviewScreen(getAll), main.dart(Provider<ScholarshipRepository>.value 등록)
// 내가 쓰는 것: Scholarship(models/scholarship.dart)
// 관련 흐름: [흐름:장학금문의 3] [흐름:신청서작성 2] [흐름:신청서작성 6]
// 수업 개념: [수업:7장 Provider MVVM] [수업:6장 비동기HTTP]

import '../models/scholarship.dart';

/// 장학금 조회 계약. 지금은 Demo만 있고, 나중에 공지 분석 서버로 바꿀 수 있다.
/// [구조] [수업:7장 Provider MVVM] abstract Repository 계약.
/// 구현 교체: Api 구현이 없어 키와 상관없이 항상 DemoScholarshipRepository.
abstract class ScholarshipRepository {
  /// 공지 링크로 장학금을 찾는다. 못 찾으면 null
  /// [흐름:장학금문의 3] ScholarshipInquiryViewModel.lookup()이 호출한다.
  // [시험:Q08] [Find the office] → _InquiryBodyState._lookup → ScholarshipInquiryViewModel.lookup(url, locale) → findByUrl → ContactRepository.getById
  Future<Scholarship?> findByUrl(String url);
  /// 전체 장학금: [흐름:신청서작성 2] ApplicationViewModel.start() / [흐름:신청서작성 6] _FormReviewScreenState._load()
  Future<List<Scholarship>> getAll();
}
