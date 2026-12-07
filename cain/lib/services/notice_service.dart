// ===== [구조] notice_service.dart =====
// 역할: Firestore notices 컬렉션 읽기 (공지 크롤러 tools/notice_crawler가 매일 06:10 채운다). 외부 작업만 한다
// 계층: Service
// 누가 나를 쓰나: FirestoreNoticeRepository(recent·byId) ← main.dart가 CAIN_NOTICE=firestore일 때만 NoticeService()를 만든다 (기본 demo는 이 파일을 쓰지 않음)
// 내가 쓰는 것: cloud_firestore(FirebaseFirestore, notices 컬렉션 get)
// 관련 흐름: [흐름:공지수집 3]
// 수업 개념: [수업:10장 Firebase] [수업:6장 비동기HTTP]
import 'package:cloud_firestore/cloud_firestore.dart';

/// [통신] Firestore notices 컬렉션 읽기 전용 서비스 (쓰기는 앱 밖의 크롤러가 한다)
// [시험:Q42] cloud_firestore 사용처 중 하나: notices 컬렉션 (CAIN_NOTICE=firestore일 때만)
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

  /// [통신] 공지 문서 하나 notices/{id}를 get()으로 한 번 읽는다
  Future<DocumentSnapshot<Map<String, dynamic>>> byId(String id) {
    return _db.collection('notices').doc(id).get();
  }
}
