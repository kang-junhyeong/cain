// ===== [구조] contact_repository.dart =====
// 역할: assets/data/contacts.json(부서 연락처) 읽기. abstract 없이 구체 클래스 하나. main.dart에서 조건 없이 항상 ContactRepository()를 등록한다.
// 계층: Repository
// 누가 나를 쓰나: main.dart(Provider<ContactRepository>.value 등록), ScholarshipInquiryViewModel, StaffWaitingViewModel
// 내가 쓰는 것: rootBundle(assets), jsonDecode, Contact.fromJson
// 관련 흐름: [흐름:장학금문의 3] [흐름:통역통화 1]
// 수업 개념: [수업:6장 비동기HTTP] [수업:7장 Provider MVVM]

import 'dart:convert';
import 'package:flutter/services.dart';
import '../models/contact.dart';

/// [구조] [수업:7장 Provider MVVM] abstract 없이 바로 쓰는 Repository. MultiProvider로 공유한다.
class ContactRepository {
  List<Contact>? _cache;

  /// [비동기] 전체 부서 목록 (getById가 쓴다). _cache로 한 번만 읽는다.
  Future<List<Contact>> getAll() async {
    if (_cache != null) return _cache!;
    // [비동기] assets/data/contacts.json 파일을 문자열로 읽는다 (await)
    final raw = await rootBundle.loadString('assets/data/contacts.json');
    // [통신] [수업:6장 비동기HTTP] JSON 파싱: 문자열 → List<dynamic>
    final list = jsonDecode(raw) as List<dynamic>;
    // [통신] 각 Map → 모델.fromJson (factory 생성자) → 캐시에 저장
    _cache = list
        .map((e) => Contact.fromJson(e as Map<String, dynamic>))
        .toList();
    return _cache!;
  }

  /// [흐름:장학금문의 3] contactId로 담당 부서 1개, 없으면 null (ScholarshipInquiryViewModel.lookup, StaffWaitingViewModel.start)
  // [시험:Q08] ScholarshipInquiryViewModel.lookup()이 findByUrl 다음에 부른다: 장학금의 contactId → 담당 부서(Contact)
  Future<Contact?> getById(String id) async {
    final all = await getAll();
    try {
      return all.firstWhere((c) => c.id == id);
    } catch (_) {
      return null;
    }
  }
}
