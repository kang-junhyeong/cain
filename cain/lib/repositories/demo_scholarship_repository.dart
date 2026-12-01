import 'dart:convert';
import 'package:flutter/services.dart';
import '../models/scholarship.dart';
import 'scholarship_repository.dart';

/// assets/data/scholarships.json을 읽는 Demo 구현 (기존 LocalServiceRepository와 같은 방식)
class DemoScholarshipRepository implements ScholarshipRepository {
  List<Scholarship>? _cache;

  @override
  Future<List<Scholarship>> getAll() async {
    if (_cache != null) return _cache!;
    final raw = await rootBundle.loadString('assets/data/scholarships.json');
    final list = jsonDecode(raw) as List<dynamic>;
    _cache = list.map((e) => Scholarship.fromJson(e as Map<String, dynamic>)).toList();
    return _cache!;
  }

  /// 데모: 링크가 맞지 않아도(빈 값 포함) 데모 장학금 1건을 돌려준다.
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
