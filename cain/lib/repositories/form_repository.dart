import '../models/application_form.dart';
import '../models/user_profile.dart';

/// 신청서 계약. 지금은 Demo만 있고, 나중에 ApiFormRepository(askAi로 항목 추출)로 바꿀 수 있다.
abstract class FormRepository {
  /// 장면 01: 통화 시작 시 가입 정보 6칸을 채워 form/current.set()
  Future<void> initFromProfile(String callId, UserProfile profile);

  /// 발화 1개에서 신청서 칸을 찾아 채운다. 정보를 말한 사람(speaker)의 발화로만 채운다.
  Future<void> updateFromMessage(
    String callId, {
    required String messageId,
    required String speaker,
    required String original,
    required String translated,
    required int elapsed,
  });

  Stream<ApplicationForm> watchForm(String callId);

  /// 장면 06: 학생 입력(신청 사유·빈 칸)을 source 'student'로 저장하고 status를 'drafted'로
  Future<void> saveStudentAnswers(String callId, Map<String, String> values);

  /// 장면 07: 원본 양식에 현재 값을 채워 파일을 만들고 경로를 돌려준다. status 'ready'
  /// 수정 뒤에도 항상 원본 양식에서 다시 채워 새로 만든다
  Future<String> buildFile(String callId);

  /// 장면 05: 공지에서 신청서 양식을 찾는 AI 작업 단계
  Stream<FormStep> findForm(String noticeUrl);
}
