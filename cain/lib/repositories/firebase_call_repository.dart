import '../models/call_message.dart';
import '../models/call_room.dart';
import '../services/cloud_call_service.dart';
import 'call_repository.dart';

/// Firestore로 통화방을 다루는 구현. Firestore 문서(Map)를 CallRoom·CallMessage로 바꾼다.
class FirebaseCallRepository implements CallRepository {
  final CloudCallService _service;

  FirebaseCallRepository({required CloudCallService service}) : _service = service;

  @override
  String? get currentUid => _service.currentUid;

  @override
  Future<String> createCall({
    required String staffDepartmentId,
    required String scholarshipId,
  }) async {
    final uid = _service.currentUid;
    if (uid == null) throw StateError('not signed in');
    return await _service.addCall({
      'studentUid': uid,
      'staffDepartmentId': staffDepartmentId,
      'scholarshipId': scholarshipId,
      'studentLang': 'en',
      'staffLang': 'ko',
      'status': 'calling',
      'turn': 'student',
    });
  }

  @override
  Stream<CallRoom> watchCall(String callId) {
    // 문서가 없으면(삭제 등) 건너뛴다
    return _service
        .callSnapshots(callId)
        .where((snap) => snap.exists)
        .map((snap) => CallRoom.fromDoc(snap.id, snap.data()!));
  }

  @override
  Stream<List<CallRoom>> watchIncoming(String departmentId) {
    return _service
        .incomingSnapshots(departmentId)
        .map((query) => query.docs.map((d) => CallRoom.fromDoc(d.id, d.data())).toList());
  }

  @override
  Future<void> accept(String callId, String staffUid) async {
    await _service.updateCall(callId, {'status': 'talking', 'staffUid': staffUid});
  }

  @override
  Future<void> setTurn(String callId, String role) async {
    await _service.updateCall(callId, {'turn': role});
  }

  @override
  Future<void> end(String callId) async {
    await _service.updateCall(callId, {'status': 'ended'});
  }

  @override
  Future<String> sendMessage(
    String callId, {
    required String speaker,
    required String original,
    required String translated,
  }) async {
    return await _service.addMessage(callId, {
      'speaker': speaker,
      'original': original,
      'translated': translated,
    });
  }

  @override
  Future<List<CallMessage>> getMessages(String callId) async {
    final query = await _service.getMessages(callId);
    return query.docs.map((d) => CallMessage.fromDoc(d.id, d.data())).toList();
  }

  @override
  Stream<List<CallMessage>> watchMessages(String callId) {
    return _service
        .messageSnapshots(callId)
        .map((query) => query.docs.map((d) => CallMessage.fromDoc(d.id, d.data())).toList());
  }
}
