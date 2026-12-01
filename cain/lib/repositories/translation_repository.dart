import '../models/application_form.dart';
import '../models/call_message.dart';
import '../models/call_summary.dart';

/// 번역·요약 계약 (Demo / Api 구현 교체, 기존 ChatRepository와 같은 방식)
/// from·to는 언어 코드 'en' / 'ko'
abstract class TranslationRepository {
  Future<String> translate(String text, {required String from, required String to});

  /// 통화 전체를 5항목으로 요약한다. lang은 요약을 읽는 학생의 앱 언어(ko/en/zh/bn)
  Future<CallSummary> summarize(List<CallMessage> messages, {required String lang});

  /// 장면 06: 학생이 말한 신청 사유 → 한국어 정리본 + 영어 역번역 (from은 학생이 말한 언어)
  Future<ReasonDraft> polishReason(String text, {required String from});
}
