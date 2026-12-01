import '../models/call_message.dart';
import '../models/call_room.dart';

/// 통화방 계약. 기획서 1-2: Demo 없이 FirebaseCallRepository만 쓴다.
abstract class CallRepository {
  /// 로그인한 내 uid (P1에서 익명 로그인 완료)
  String? get currentUid;

  /// 학생이 통화를 요청한다. status 'calling', turn 'student'로 만들고 callId를 돌려준다.
  Future<String> createCall({
    required String staffDepartmentId,
    required String scholarshipId,
  });

  Stream<CallRoom> watchCall(String callId);

  /// 담당자 부서로 들어온 'calling' 요청 목록
  Stream<List<CallRoom>> watchIncoming(String departmentId);

  /// 담당자가 받는다: status 'talking', staffUid 저장
  Future<void> accept(String callId, String staffUid);

  Future<void> setTurn(String callId, String role);

  Future<void> end(String callId);

  /// 발화를 보내고 messageId를 돌려준다 (신청서 칸의 근거로 저장)
  Future<String> sendMessage(
    String callId, {
    required String speaker,
    required String original,
    required String translated,
  });

  Stream<List<CallMessage>> watchMessages(String callId);

  /// 대화 전체를 한 번 읽는다 (통화 요약용)
  Future<List<CallMessage>> getMessages(String callId);
}
