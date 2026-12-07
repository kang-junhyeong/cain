// ===== [구조] demo_scholarship_repository.dart =====
// 역할: 키 없이 시연용: assets/data/scholarships.json의 데모 장학금을 정해진 답으로 돌려주는 Demo 구현. 선택 조건: GEMINI_API_KEY와 상관없이 항상(main.dart: final ScholarshipRepository scholarshipRepository = DemoScholarshipRepository()).
// 계층: Repository
// 누가 나를 쓰나: main.dart(Provider<ScholarshipRepository>.value 등록) → ScholarshipInquiryViewModel, ApplicationViewModel, FormReviewScreen
// 내가 쓰는 것: rootBundle(assets), jsonDecode, Scholarship.fromJson, ScholarshipRepository
// 관련 흐름: [흐름:앱시작 1] [흐름:장학금문의 3] [흐름:신청서작성 2] [흐름:신청서작성 6]
// 수업 개념: [수업:7장 Provider MVVM] [수업:6장 비동기HTTP]

import 'dart:convert';
import 'package:flutter/services.dart';
import '../models/scholarship.dart';
import 'scholarship_repository.dart';

/// assets/data/scholarships.json을 읽는 Demo 구현 (기존 LocalServiceRepository와 같은 방식)
/// [구조] [수업:7장 Provider MVVM] ScholarshipRepository의 Demo 구현. 공지 분석 AI 없이 정해진 데이터를 돌려준다.
class DemoScholarshipRepository implements ScholarshipRepository {
  List<Scholarship>? _cache;

  /// [흐름:신청서작성 2] [흐름:신청서작성 6] [비동기] JSON 읽기 → Scholarship.fromJson. _cache로 한 번만 읽는다.
  @override
  Future<List<Scholarship>> getAll() async {
    if (_cache != null) return _cache!;
    // [비동기] assets/data/scholarships.json 파일을 문자열로 읽는다 (await)
    final raw = await rootBundle.loadString('assets/data/scholarships.json');
    // [통신] [수업:6장 비동기HTTP] JSON 파싱: 문자열 → List<dynamic>
    final list = jsonDecode(raw) as List<dynamic>;
    // [통신] 각 Map → 모델.fromJson (factory 생성자) → 캐시에 저장
    _cache = list.map((e) => Scholarship.fromJson(e as Map<String, dynamic>)).toList();
    return _cache!;
  }

  /// 데모: 링크가 맞지 않아도(빈 값 포함) 데모 장학금 1건을 돌려준다.
  /// [흐름:장학금문의 3] noticeUrl이 같은 장학금, 없으면 첫 번째 (시연용 정해진 답)
  // [시험:Q08] ScholarshipInquiryViewModel.lookup()이 먼저 부른다 → 결과의 contactId로 ContactRepository.getById
  @override
  Future<Scholarship?> findByUrl(String url) async {
    final all = await getAll();
    if (all.isEmpty) return null;
    final trimmed = url.trim();
    for (final s in all) {
      if (s.noticeUrl == trimmed) return s;
    }
    return all.first;
  }
}
