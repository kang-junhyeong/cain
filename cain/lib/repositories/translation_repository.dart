// ===== [구조] translation_repository.dart =====
// 역할: 통역 번역·통화 요약·신청 사유 정리 계약(abstract). 구현은 main.dart가 고른다:
//       CAIN_SCRIPT=true|auto면 ScriptTranslationRepository(대본 문장이면 대본 번역, 아니면 아래 실제 구현으로 넘김),
//       아니면 CAIN_DEMO=true → DemoTranslationRepository, 기본 → ApiTranslationRepository(AiTextService())
// 계층: Repository
// 누가 나를 쓰나: CallViewModel(_sendCurrent·_pumpSegments의 translate), CallSummaryScreen(_load의 summarize), ApplicationViewModel(_polish의 polishReason),
//               main.dart(Provider<TranslationRepository>.value 등록), ScriptTranslationRepository(fallback)
// 내가 쓰는 것: CallMessage, CallSummary, ReasonDraft(models/application_form.dart)
// 관련 흐름: [흐름:통역통화 6] [흐름:통화요약 2] [흐름:통화요약 3] [흐름:신청서작성 4]
// 수업 개념: [수업:7장 Provider MVVM] [수업:5장 생성형AI]

import '../models/application_form.dart';
import '../models/call_message.dart';
import '../models/call_summary.dart';

/// 번역·요약 계약 (Script / Demo / Api 구현 교체, main.dart의 CAIN_SCRIPT·CAIN_DEMO로 고른다)
/// from·to는 언어 코드 'en' / 'ko'
/// [구조] [AI] [수업:7장 Provider MVVM] abstract Repository 계약.
/// 구현 교체: main.dart에서 CAIN_SCRIPT=true|auto면 ScriptTranslationRepository(fallback: 실제 구현),
/// 아니면 CAIN_DEMO=true → DemoTranslationRepository, 기본 → ApiTranslationRepository(AiTextService()).
// [시험:Q06] 계약(abstract) 예: VM은 TranslationRepository 타입만 알고, 시연 B모드 구현은 ScriptTranslationRepository(fallback: ApiTranslationRepository)
abstract class TranslationRepository {
  /// [흐름:통역통화 6] 문장(발화) 1개 번역. CallViewModel._pumpSegments()(실시간 받아쓰기)·_sendCurrent()(폰 음성 인식)가 호출한다.
  Future<String> translate(String text, {required String from, required String to});

  /// 통화 전체를 5항목으로 요약한다. lang은 요약을 읽는 학생 언어(CallSummaryScreen은 kStudentLang 'en'을 넘긴다)
  /// [흐름:통화요약 2] CallSummaryScreen의 _load()가 호출한다.
  Future<CallSummary> summarize(List<CallMessage> messages, {required String lang});

  /// 장면 06: 학생이 말한 신청 사유 → 한국어 정리본 + 영어 역번역 (from은 학생이 말한 언어)
  /// [흐름:신청서작성 4] ApplicationViewModel._polish()가 호출한다.
  // [시험:Q32] _polish → polishReason(_currentText, from: _studentLang) → ReasonDraft(korean 정리본 + backTranslation 영어 역번역) → ReviewState.preview
  Future<ReasonDraft> polishReason(String text, {required String from});
}
