// ===== [구조] translation_repository.dart =====
// 역할: 통역 번역·통화 요약·신청 사유 정리 계약(abstract). 구현은 main.dart가 CAIN_DEMO로 고른다(기본 Api, --dart-define=CAIN_DEMO=true면 Demo).
// 계층: Repository
// 누가 나를 쓰나: CallViewModel(translate), CallSummaryScreen(summarize), ApplicationViewModel(polishReason), main.dart(Provider<TranslationRepository>.value 등록)
// 내가 쓰는 것: CallMessage, CallSummary, ReasonDraft(models/application_form.dart)
// 관련 흐름: [흐름:통역통화 6] [흐름:통화요약 2] [흐름:통화요약 3] [흐름:신청서작성 4]
// 수업 개념: [수업:7장 Provider MVVM] [수업:5장 생성형AI]

import '../models/application_form.dart';
import '../models/call_message.dart';
import '../models/call_summary.dart';

/// 번역·요약 계약 (Demo / Api 구현 교체, main.dart의 CAIN_DEMO로 고른다)
/// from·to는 언어 코드 'en' / 'ko'
/// [구조] [AI] [수업:7장 Provider MVVM] abstract Repository 계약.
/// 구현 교체: main.dart에서 CAIN_DEMO=true면 DemoTranslationRepository, 아니면(기본) ApiTranslationRepository(AiTextService()).
abstract class TranslationRepository {
  /// [흐름:통역통화 6] 발화 1개 번역. CallViewModel._finishTurn()이 호출한다.
  Future<String> translate(String text, {required String from, required String to});

  /// 통화 전체를 5항목으로 요약한다. lang은 요약을 읽는 학생의 앱 언어(ko/en/zh/bn)
  /// [흐름:통화요약 2] CallSummaryScreen의 _load()가 호출한다.
  Future<CallSummary> summarize(List<CallMessage> messages, {required String lang});

  /// 장면 06: 학생이 말한 신청 사유 → 한국어 정리본 + 영어 역번역 (from은 학생이 말한 언어)
  /// [흐름:신청서작성 4] ApplicationViewModel._polish()가 호출한다.
  Future<ReasonDraft> polishReason(String text, {required String from});
}
