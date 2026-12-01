import '../models/scholarship.dart';

/// 장학금 조회 계약. 지금은 Demo만 있고, 나중에 공지 분석 서버로 바꿀 수 있다.
abstract class ScholarshipRepository {
  /// 공지 링크로 장학금을 찾는다. 못 찾으면 null
  Future<Scholarship?> findByUrl(String url);
  Future<List<Scholarship>> getAll();
}
