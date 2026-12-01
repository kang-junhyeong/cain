import 'package:cloud_firestore/cloud_firestore.dart';

/// 통화방 calls/{callId} (기획서 1-5)
class CallRoom {
  final String id;
  final String studentUid;
  final String? staffUid; // 담당자가 받은 뒤에 생김
  final String staffDepartmentId;
  final String scholarshipId;
  final String studentLang; // 'en'
  final String staffLang; // 'ko'
  final String status; // 'calling' | 'talking' | 'ended'
  final String turn; // 'student' | 'staff' ★ 차례의 유일한 기준
  final DateTime? createdAt; // serverTimestamp는 내 폰 첫 snapshot에서 null

  const CallRoom({
    required this.id,
    required this.studentUid,
    this.staffUid,
    required this.staffDepartmentId,
    required this.scholarshipId,
    required this.studentLang,
    required this.staffLang,
    required this.status,
    required this.turn,
    this.createdAt,
  });

  // [이전 개념 복습: 2주차 factory fromJson, 9장 13쪽 null 검사]
  factory CallRoom.fromDoc(String id, Map<String, dynamic> json) {
    final ts = json['createdAt'] as Timestamp?;
    return CallRoom(
      id: id,
      studentUid: json['studentUid'] as String,
      staffUid: json['staffUid'] as String?,
      staffDepartmentId: json['staffDepartmentId'] as String,
      scholarshipId: json['scholarshipId'] as String,
      studentLang: json['studentLang'] as String? ?? 'en',
      staffLang: json['staffLang'] as String? ?? 'ko',
      status: json['status'] as String,
      turn: json['turn'] as String? ?? 'student',
      createdAt: ts?.toDate(),
    );
  }
}
