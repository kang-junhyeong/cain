// ===== [구조] demo_analysis_repository.dart =====
// 역할: AI 없이 키워드 규칙으로 대화를 분석하는 Demo 구현. 신청서 키워드 규칙(keywordFields)도 이 파일 한곳에 둔다.
//       선택 조건: --dart-define=CAIN_DEMO=true이고 CAIN_SCRIPT가 꺼져 있을 때 (CAIN_FORM=api일 때), 테스트
//       DemoFormRepository.updateFromMessage()·previewFromSpeech()(CAIN_FORM=demo, 기존 동작)도 keywordFields()를 그대로 쓴다
//       AI 분석이 실패하면 ApiFormRepository.ruleFallback()이 모드와 상관없이 이 클래스의 analyze()를 쓴다
// 계층: Repository
// 누가 나를 쓰나: main.dart, DemoFormRepository, ApiFormRepository.ruleFallback, ApiAnalysisRepository.previewFields, ScriptAnalysisRepository(keywordFields), 테스트
// 내가 쓰는 것: AnalysisResult, ApplicationForm, CallMessage, Notice
// 관련 흐름: [흐름:신청서작성 1] [흐름:요구사항분석 3]
// 수업 개념: [수업:7장 Provider MVVM]
import '../models/analysis_result.dart';
import '../models/application_form.dart';
import '../models/call_message.dart';
import '../models/glossary_term.dart';
import '../models/notice.dart';
import 'conversation_analysis_repository.dart';
import 'notice_repository.dart';

/// [구조] ConversationAnalysisRepository의 Demo 구현 ★ AI가 아니다
class DemoAnalysisRepository implements ConversationAnalysisRepository {
  const DemoAnalysisRepository();

  // [시연 고정] 최종 대본 2·4·6번 담당자 대사의 칸 값 (assets/demo/script.json fields와 같다)
  static const _eligibilityValue = '외국인 학부생 신청 가능(서류 심사로 최종 선발)';
  static const _documentsValue = '신청서, 재학증명서, 성적증명서';
  static const _documentsEnglish = '신청서, 재학증명서(영문 가능), 성적증명서';
  static const _englishOk = '(영문 가능)';

  /// Demo 키워드 표: 정보를 말한 사람의 발화로만 채운다 (학생 질문으로는 채우지 않음)
  /// - 학생 발화: 채우는 칸 없음 (학년 같은 인적사항은 로그인 프로필 값이고 대화로 바꾸지 않는다)
  /// - 담당자: eligibility ← 신청 대상 | 신청할 수 있 | 신청 가능 / documents ← 재학증명서 | 성적증명서
  ///          영문 → 재학증명서(영문 가능) 한 번만 / deadline ← 12월 | 마감 / submitMethod ← 이메일
  /// [흐름:신청서작성 1] 반환: 새로 채울 칸 키 → 값 (통화로 이미 채운 칸은 다시 채우지 않음)
  static Map<String, String> keywordFields(String speaker, String text, ApplicationForm? current) {
    // 'call'(AI)과 'rule'(AI 실패 대체) 모두 통화에서 채운 값
    // 말하는 도중 미리 보기 값(provisional)은 아직 채운 값으로 보지 않는다 (확정 문장으로 다시 채운다)
    bool filledByCall(String key) =>
        current?.fields[key]?.fromCall == true && current?.fields[key]?.provisional != true;
    final out = <String, String>{};
    if (speaker != 'student') {
      if (!filledByCall('eligibility') &&
          (_hasKo(text, '신청 대상') || _hasKo(text, '신청할 수 있') || _hasKo(text, '신청 가능'))) {
        out['eligibility'] = _eligibilityValue;
      }

      final existingDocs = current?.fields['documents'];
      var docs = existingDocs != null && existingDocs.fromCall && !existingDocs.provisional ? existingDocs.value : null;
      var docsChanged = false;
      if (docs == null && (_hasKo(text, '재학증명서') || _hasKo(text, '성적증명서'))) {
        docs = _documentsValue;
        docsChanged = true;
      }
      if (_hasKo(text, '영문')) {
        docs ??= _documentsValue;
        if (!docs.contains(_englishOk)) {
          docs = docs == _documentsValue ? _documentsEnglish : '$docs $_englishOk'; // 한 번만 추가
          docsChanged = true;
        }
      }
      if (docsChanged && docs != null) out['documents'] = docs;

      if (!filledByCall('deadline') && (_hasKo(text, '12월') || _hasKo(text, '마감'))) {
        out['deadline'] = '12/11 17:00';
      }
      if (!filledByCall('submitMethod') && _hasKo(text, '이메일')) {
        out['submitMethod'] = '이메일';
      }
    }
    return out;
  }

  /// [흐름:요구사항분석 0] 말하는 도중 미리 보기: 키워드 규칙 그대로
  @override
  Future<Map<String, String>> previewFields({required String speaker, required String text}) async =>
      keywordFields(speaker, text, null);

  /// [흐름:요구사항분석 3] Demo 분석: 키워드로 공지를 고르고(근로 → 근로장학금 공지), 발화마다 keywordFields를 모은다
  // [시험:Q29] AI 실패 시 ruleFallback이 이 analyze를 부른다 (결과 source 'rule')
  @override
  Future<AnalysisResult> analyze({
    required List<CallMessage> messages,
    required List<Notice> candidates,
    required ApplicationForm? form,
    required List<GlossaryTerm> glossary,
    String? currentNoticeId,
  }) async {
    final all = messages.map((m) => '${m.original}\n${m.translated}').join('\n');
    Notice? picked;
    if (candidates.isNotEmpty) {
      picked = candidates.first;
      if (_hasKo(all, '근로') || _hasWord(all, 'work-study')) {
        for (final n in candidates) {
          if (n.title.contains('근로')) picked = n;
        }
      }
      // [흐름:요구사항분석 2] 대화에 공지 이름이 그대로 나오면 그 공지가 우선
      picked = noticeNamedIn(all, candidates) ?? picked;
    }
    final fields = <String, AnalyzedField>{};
    var working = form;
    for (final m in messages) {
      final found = keywordFields(m.speaker, '${m.original}\n${m.translated}', working);
      found.forEach((key, value) {
        fields[key] = AnalyzedField(value: value, confidence: 0.9, evidenceMessageId: m.id);
      });
      if (found.isNotEmpty) {
        working = ApplicationForm(
          status: working?.status ?? 'filling',
          fields: {
            ...?working?.fields,
            for (final e in found.entries)
              e.key: FormFieldValue(label: e.key, value: e.value, source: 'call', messageId: m.id),
          },
        );
      }
    }
    final noticeId = picked?.id;
    return AnalysisResult(
      intent: picked == null ? '' : picked.title,
      noticeId: noticeId,
      confidence: picked == null ? 0 : 0.8,
      candidates: [for (final n in candidates) AnalysisCandidate(noticeId: n.id, confidence: n.id == noticeId ? 0.8 : 0.1)],
      fields: fields,
      intentChanged: currentNoticeId != null && noticeId != null && currentNoticeId != noticeId,
      source: 'rule', // ★ AI가 아니다 (키워드 규칙)
    );
  }

  // 한국어는 음성 인식이 띄어쓰기를 다르게 적어도("신청대상", "12 월") 걸리도록 양쪽 공백을 지우고 비교
  static bool _hasKo(String text, String keyword) =>
      text.replaceAll(RegExp(r'\s+'), '').contains(keyword.replaceAll(RegExp(r'\s+'), ''));

  // [강의 밖] 영어는 RegExp 단어 경계로 비교 (P2 Demo 번역과 같은 방식)
  static bool _hasWord(String text, String word) =>
      RegExp('\\b${RegExp.escape(word)}\\b', caseSensitive: false).hasMatch(text);
}
