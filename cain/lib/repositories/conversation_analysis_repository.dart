// ===== [구조] conversation_analysis_repository.dart =====
// 역할: 통화 대화 분석 계약(abstract): 대화 + 공지 후보 + 현재 신청서 + 용어 사전 → 요구사항 판단과 칸 값(AnalysisResult)
//       구현은 main.dart가 CAIN_DEMO로 고른다(기본 ApiAnalysisRepository, CAIN_DEMO=true면 DemoAnalysisRepository)
// 계층: Repository
// 누가 나를 쓰나: ApiFormRepository.analyzeConversation(), main.dart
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
  Future<AnalysisResult> analyze({
    required List<CallMessage> messages,
    required List<Notice> candidates,
    required ApplicationForm? form,
    required List<GlossaryTerm> glossary,
    String? currentNoticeId,
  });
}
