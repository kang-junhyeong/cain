import 'package:cloud_firestore/cloud_firestore.dart';

/// 발화 1개 calls/{callId}/messages/{auto} (기획서 1-5)
class CallMessage {
  final String id;
  final String speaker; // 'student' | 'staff'
  final String original;
  final String translated;
  final DateTime? createdAt;

  const CallMessage({
    required this.id,
    required this.speaker,
    required this.original,
    required this.translated,
    this.createdAt,
  });

  // [이전 개념 복습: 2주차 factory fromJson, 9장 13쪽 null 검사]
  factory CallMessage.fromDoc(String id, Map<String, dynamic> json) {
    final ts = json['createdAt'] as Timestamp?; // ★ 내 폰 첫 snapshot에서는 null
    return CallMessage(
      id: id,
      speaker: json['speaker'] as String,
      original: json['original'] as String,
      translated: json['translated'] as String,
      createdAt: ts?.toDate(),
    );
  }
}
