// ===== [구조] api_form_repository.dart =====
// 역할: AI 대화 분석 결과를 신청서(form/current)에 병합하는 실제 구현. 선택 조건: main.dart에서 CAIN_FORM=api(기본)
//       신청서 만들기·구독·학생 입력 저장·PDF 만들기는 DemoFormRepository와 같아서 물려받고(extends),
//       칸 채우기만 "키워드 규칙" 대신 "AI 분석 + 병합 규칙"으로 바꾼다.
// 계층: Repository
// 누가 나를 쓰나: main.dart(Provider<FormRepository>.value) → CallViewModel(analyzeConversation, watchAnalysis), 나머지는 DemoFormRepository와 같음
// 내가 쓰는 것: ConversationAnalysisRepository(analyze), NoticeRepository(latest, rankNotices), GlossaryRepository(load),
//   CloudCallService(getForm·updateForm·getAnalysis·setAnalysis), AnalysisResult, FormFieldValue
// 관련 흐름: [흐름:요구사항분석 1] [흐름:요구사항분석 2] [흐름:요구사항분석 3] [흐름:요구사항분석 4] [흐름:요구사항분석 5]
// 수업 개념: [수업:7장 Provider MVVM] [수업:10장 Firebase] [수업:5장 생성형AI]
import '../models/analysis_result.dart';
import '../models/application_form.dart';
import '../models/call_message.dart';
import '../models/notice.dart';
import 'conversation_analysis_repository.dart';
import 'demo_analysis_repository.dart';
import 'demo_form_repository.dart';
import 'demo_notice_repository.dart';
import 'form_repository.dart';
import 'glossary_repository.dart';
import 'notice_repository.dart';

/// [구조] [AI] FormRepository의 Api 구현 (CAIN_FORM=api)
class ApiFormRepository extends DemoFormRepository {
  final ConversationAnalysisRepository _analysis;
  final NoticeRepository _notices;
  final GlossaryRepository _glossary;
  final NoticeRepository _fallbackNotices; // [시연 고정] 공지 읽기 실패 시 앱 안 공지 3건
  final ConversationAnalysisRepository _rules; // [시연 고정] AI 분석 실패 시 키워드 규칙

  ApiFormRepository({
    required super.service,
    required super.fill,
    required ConversationAnalysisRepository analysis,
    required NoticeRepository notices,
    required GlossaryRepository glossary,
    NoticeRepository? fallbackNotices,
    ConversationAnalysisRepository rules = const DemoAnalysisRepository(),
  })  : _analysis = analysis,
        _notices = notices,
        _glossary = glossary,
        _fallbackNotices = fallbackNotices ?? DemoNoticeRepository(),
        _rules = rules;

  /// 키워드 규칙을 쓰지 않는다. 칸은 analyzeConversation()이 AI 결과로 채운다
  @override
  Future<void> updateFromMessage(
    String callId, {
    required String messageId,
    required String speaker,
    required String original,
    required String translated,
    required int elapsed,
  }) async {}

  /// [흐름:요구사항분석 2] 공지 후보 고르기 → [흐름:요구사항분석 3] AI 분석 → [흐름:요구사항분석 4] 저장·병합
  /// 1) NoticeRepository.latest() → rankNotices(대화와 겹치는 낱말 순, 마감 전, 상위 10개)
  /// 2) ConversationAnalysisRepository.analyze(대화, 후보, 현재 신청서, 용어 사전, 직전 noticeId)
  /// 3) analysis/current set (양쪽 폰 카드가 snapshots로 받음)
  /// 4) mergeAnalysis()로 바꿀 칸만 form/current update
  @override
  /// [시연 고정] 대체 경로 2개 (어떤 상황에서도 패널이 비지 않게):
  ///  - 공지 읽기 실패 → 앱 안 공지 3건(fallbackNotices)으로 계속, AnalysisIssue('notice')
  ///  - AI 분석 실패(키 오류·429·시간 초과·JSON 오류) → 키워드 규칙(DemoAnalysisRepository)으로 칸을 채우고 source 'rule', AnalysisIssue('ai')
  Future<AnalysisIssue?> analyzeConversation(String callId,
      {required List<CallMessage> messages, required int elapsed}) async {
    if (messages.isEmpty) return null;
    AnalysisIssue? issue;
    List<Notice> all;
    try {
      all = await _notices.latest();
    } catch (error) {
      issue = AnalysisIssue('notice', error);
      all = await _fallbackNotices.latest();
    }
    final conversation = messages.map((m) => '${m.original}\n${m.translated}').join('\n');
    final candidates = rankNotices(all, conversation);
    final glossary = await _glossary.load();
    final formData = await service.getForm(callId);
    final form = formData == null ? null : ApplicationForm.fromJson(formData);
    final previous = await service.getAnalysis(callId);
    final previousId = previous?['noticeId'] as String?;

    AnalysisResult result;
    var source = 'call';
    try {
      result = await _analysis.analyze(
        messages: messages,
        candidates: candidates,
        form: form,
        glossary: glossary,
        currentNoticeId: previousId,
      );
    } catch (error) {
      issue = AnalysisIssue('ai', error);
      source = 'rule'; // 키워드 규칙으로 채운 칸 (패널에 🔎 규칙)
      result = await _rules.analyze(
        messages: messages,
        candidates: candidates,
        form: form,
        glossary: glossary,
        currentNoticeId: previousId,
      );
    }
    Notice? notice;
    for (final n in all) {
      if (n.id == result.noticeId) notice = n;
    }
    // AI가 intentChanged를 빠뜨려도, 고른 공지가 직전과 다르면 의도 변경으로 본다
    final changed = result.intentChanged ||
        (previousId != null && result.noticeId != null && previousId != result.noticeId);
    final saved = result.withNotice(notice, intentChanged: changed);
    await service.setAnalysis(callId, saved.toJson());

    final updates = mergeAnalysis(form, saved, elapsed: elapsed, source: source);
    if (updates.isNotEmpty) await service.updateForm(callId, updates);
    return issue;
  }

  /// [흐름:요구사항분석 4] 병합 규칙 (순수 함수, 테스트 대상). 반환: form/current에 update할 'fields.키' Map
  /// 규칙 1) 학생이 직접 고친 칸(source 'student')과 프로필 칸은 덮어쓰지 않는다
  /// 규칙 2) 의도가 바뀌면(intentChanged) noticeId를 바꾸고, 통화로 채운 칸 중 이번에 다시 안 나온 칸은
  ///         지우지 않고 stale로 보관한다. 이름·학번 같은 공통(프로필) 칸은 그대로 둔다
  /// 규칙 3) 같은 서류에서 같은 칸의 새 값이 기존 값보다 확신도가 낮으면 바꾸지 않는다
  /// 표시) 확신도 0.7 이상은 확정, 미만은 '확인 중' (FormFieldValue.checking)
  /// source: 'call'(AI) 또는 'rule'(AI 실패 시 키워드 규칙). 둘 다 '통화로 채운 칸'으로 같은 규칙을 따른다
  static Map<String, dynamic> mergeAnalysis(ApplicationForm? current, AnalysisResult result,
      {required int elapsed, String source = 'call'}) {
    bool fromCall(FormFieldValue v) => v.source == 'call' || v.source == 'rule';
    final updates = <String, dynamic>{};
    if (result.noticeId != null && result.noticeId != current?.noticeId) {
      updates['noticeId'] = result.noticeId;
    }
    final filled = <String>{};
    result.fields.forEach((key, field) {
      if (!kCallFieldKeys.contains(key) || field.value.trim().isEmpty) return;
      final existing = current?.fields[key];
      if (existing != null) {
        if (existing.editedByUser) return; // 규칙 1
        if (existing.source == 'profile' && existing.value.isNotEmpty) return; // 규칙 1 (프로필)
        final sameNotice = !result.intentChanged && !existing.stale;
        if (fromCall(existing) &&
            sameNotice &&
            (existing.confidence ?? 1.0) > field.confidence) {
          return; // 규칙 3
        }
        if (fromCall(existing) &&
            !existing.stale &&
            existing.value == field.value &&
            existing.confidence == field.confidence) {
          filled.add(key);
          return; // 바뀐 것이 없으면 다시 쓰지 않는다 (재강조 방지)
        }
      }
      updates['fields.$key'] = FormFieldValue(
        label: DemoFormRepository.fieldLabels[key] ?? key,
        value: field.value,
        source: source,
        messageId: field.evidenceMessageId,
        filledAt: elapsed,
        confidence: field.confidence,
      ).toJson();
      filled.add(key);
    });
    if (result.intentChanged && current != null) {
      current.fields.forEach((key, value) {
        if (fromCall(value) && !value.stale && !filled.contains(key) && value.value.isNotEmpty) {
          updates['fields.$key'] = FormFieldValue(
            label: value.label,
            value: value.value,
            source: value.source,
            messageId: value.messageId,
            filledAt: value.filledAt,
            confidence: value.confidence,
            stale: true, // 규칙 2: 버리지 않고 보관
          ).toJson();
        }
      });
    }
    return updates;
  }
}
