// ===== [구조] conversation_analysis_repository.dart =====
// 역할: 통화 대화 분석 계약(abstract): 대화 + 공지 후보 + 현재 신청서 + 용어 사전 → 요구사항 판단과 칸 값(AnalysisResult)
//       구현은 main.dart가 고른다: CAIN_SCRIPT=true/auto면 ScriptAnalysisRepository(대본), 아니면 CAIN_DEMO=true → DemoAnalysisRepository,
//       기본 → ApiAnalysisRepository(Gemini)
// 계층: Repository
// 누가 나를 쓰나: ApiFormRepository.analyzeConversation()(analyze)·previewFromSpeech()(previewFields), main.dart
// 내가 쓰는 것: CallMessage, Notice, ApplicationForm, GlossaryTerm, AnalysisResult
// 관련 흐름: [흐름:요구사항분석 3]
// 수업 개념: [수업:7장 Provider MVVM] [수업:5장 생성형AI]
import '../models/analysis_result.dart';
import '../models/application_form.dart';
import '../models/call_message.dart';
import '../models/glossary_term.dart';
import '../models/notice.dart';

/// [구조] [AI] [수업:7장 Provider MVVM] abstract Repository 계약
abstract class ConversationAnalysisRepository {
  /// 지금까지의 대화를 분석한다. 개인정보(프로필 칸)는 넘기지 않는다
  /// - candidates: 마감 전 공지 중 대화와 관련 있는 상위 10개 (rankNotices)
  /// - form: 현재 신청서 (학생이 고친 칸은 editedByUser로 알려 준다)
  /// - currentNoticeId: 직전 분석이 고른 공지 (바뀌면 intentChanged)
  // [시험:Q28] FormRepository.analyzeConversation 다음 단계: ConversationAnalysisRepository.analyze
  Future<AnalysisResult> analyze({
    required List<CallMessage> messages,
    required List<Notice> candidates,
    required ApplicationForm? form,
    required List<GlossaryTerm> glossary,
    String? currentNoticeId,
  });

  /// [흐름:요구사항분석 0] 말하는 도중(받아쓰기 중간 결과) 미리 보기: 이 문장으로 채울 수 있는 칸 키 → 값.
  /// 네트워크를 부르지 않는 빠른 규칙만 쓴다 (Api·Demo = 키워드 규칙, 대본 = 대사와 50% 이상 겹칠 때 그 대사의 칸).
  /// 결과는 '확인 중'(점선)으로만 보이고, 확정 문장 분석(analyze)이 확정하거나 지운다
  // [시험:Q30] ApiFormRepository.previewFromSpeech가 부르는 빠른 규칙
  Future<Map<String, String>> previewFields({required String speaker, required String text});
}
