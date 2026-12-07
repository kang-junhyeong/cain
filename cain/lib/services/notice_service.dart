// ===== [구조] notice_service.dart =====
// 역할: Firestore notices 컬렉션 읽기 (공지 크롤러 tools/notice_crawler가 매일 06:10 채운다). 외부 작업만 한다
// 계층: Service
// 누가 나를 쓰나: FirestoreNoticeRepository
// 관련 흐름: [흐름:공지수집 3]
// 수업 개념: [수업:10장 Firebase] [수업:6장 비동기HTTP]
import 'package:cloud_firestore/cloud_firestore.dart';

class NoticeService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// [흐름:공지수집 3] [통신] 최근 수집한 공지 [limit]건 (collectedAt 내림차순, 단일 필드라 복합 색인 불필요)
  Future<QuerySnapshot<Map<String, dynamic>>> recent({int limit = 50}) {
    return _db
        .collection('notices')
        .orderBy('collectedAt', descending: true)
        .limit(limit)
        .get();
  }

  Future<DocumentSnapshot<Map<String, dynamic>>> byId(String id) {
    return _db.collection('notices').doc(id).get();
  }
}
