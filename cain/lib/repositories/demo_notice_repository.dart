// ===== [구조] demo_notice_repository.dart =====
// 역할: 시연용 공지 3건(assets/data/notices_demo.json)을 돌려주는 Demo 구현. 선택 조건: CAIN_NOTICE=demo(기본, firestore가 아니면 모두 이 구현)
// 계층: Repository
// 누가 나를 쓰나: main.dart(Provider<NoticeRepository>.value) → ApiFormRepository(analyzeConversation의 latest), CallViewModel(_checkNoticeName의 latest, CallScreen이 read로 넘김)
// 내가 쓰는 것: rootBundle, jsonDecode, Notice.fromJson
// 관련 흐름: [흐름:요구사항분석 2]
// 수업 개념: [수업:7장 Provider MVVM] [수업:6장 비동기HTTP]
import 'dart:convert';
import 'package:flutter/services.dart';
import '../models/notice.dart';
import 'notice_repository.dart';

/// [구조] NoticeRepository의 Demo 구현 [시연 고정] 공지 3건 (교내 학업장려 / 국가근로 / 성적우수)
class DemoNoticeRepository implements NoticeRepository {
  List<Notice>? _cache;

  Future<List<Notice>> _all() async {
    if (_cache != null) return _cache!;
    final raw = await rootBundle.loadString('assets/data/notices_demo.json');
    final list = jsonDecode(raw) as List<dynamic>;
    _cache = list.map((e) => Notice.fromJson(e as Map<String, dynamic>)).toList();
    return _cache!;
  }

  /// [시연 고정] 시연 날짜와 상관없이 3건을 모두 돌려준다 (마감 순)
  @override
  Future<List<Notice>> latest() async {
    final all = List.of(await _all());
    all.sort((a, b) => (a.deadline ?? DateTime(9999)).compareTo(b.deadline ?? DateTime(9999)));
    return all;
  }

  /// 제목·영문 제목·요약·서류 이름에 검색어가 들어간 공지 (빈 검색어면 전체)
  @override
  Future<List<Notice>> search(String query) async {
    final q = query.trim().toLowerCase();
    final all = await latest();
    if (q.isEmpty) return all;
    return all
        .where((n) => '${n.title} ${n.titleEn} ${n.summary} ${n.documents.join(' ')}'.toLowerCase().contains(q))
        .toList();
  }

  /// id가 같은 공지 1건, 없으면 null
  @override
  Future<Notice?> findById(String id) async {
    for (final n in await _all()) {
      if (n.id == id) return n;
    }
    return null;
  }
}
