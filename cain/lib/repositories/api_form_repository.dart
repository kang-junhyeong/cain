// ===== [구조] api_form_repository.dart =====
// 역할: AI 대화 분석 결과를 신청서(form/current)에 병합하는 실제 구현. 선택 조건: main.dart에서 CAIN_FORM=api(기본)
//       신청서 만들기·구독·학생 입력 저장·PDF 만들기는 DemoFormRepository와 같아서 물려받고(extends),
//       칸 채우기만 "키워드 규칙" 대신 "AI 분석 + 병합 규칙"으로 바꾼다.
// 계층: Repository
// 누가 나를 쓰나: main.dart(Provider<FormRepository>.value) → CallViewModel(analyzeConversation, previewFromSpeech, watchAnalysis), 나머지는 DemoFormRepository와 같음
//   (initFromProfile·watchForm·saveStudentAnswers·buildFile 등은 고치지 않고 DemoFormRepository 코드를 그대로 물려받는다)
// 내가 쓰는 것: ConversationAnalysisRepository(analyze·previewFields), NoticeRepository(latest) + notice_repository.dart의 rankNotices·noticeNamedIn, GlossaryRepository(load),
//   CloudCallService(getForm·updateForm·getAnalysis·setAnalysis), AnalysisResult, FormFieldValue
// 관련 흐름: [흐름:요구사항분석 1] [흐름:요구사항분석 2] [흐름:요구사항분석 3] [흐름:요구사항분석 4] [흐름:요구사항분석 5]
// 수업 개념: [수업:7장 Provider MVVM] [수업:10장 Firebase] [수업:5장 생성형AI]
import 'dart:async';
import '../models/analysis_result.dart';
import '../models/application_form.dart';
import '../models/call_message.dart';
import '../models/glossary_term.dart';
import '../models/notice.dart';
import '../services/ai_text_service.dart';
import 'conversation_analysis_repository.dart';
import 'demo_analysis_repository.dart';
import 'demo_form_repository.dart';
import 'glossary_repository.dart';
import 'notice_repository.dart';

/// [구조] [AI] FormRepository의 Api 구현 (CAIN_FORM=api)
// [시험:Q26] initFromProfile은 여기서 override하지 않는다 → 기본(api) 모드에서도 DemoFormRepository.initFromProfile이 실행된다
class ApiFormRepository extends DemoFormRepository {
  final ConversationAnalysisRepository _analysis;
  final NoticeRepository _notices;
  final GlossaryRepository _glossary;

  ApiFormRepository({
    required super.service,
    required super.fill,
    required ConversationAnalysisRepository analysis,
    required NoticeRepository notices,
    required GlossaryRepository glossary,
  })  : _analysis = analysis,
        _notices = notices,
        _glossary = glossary;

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

  /// [흐름:요구사항분석 0] 말하는 도중 미리 보기: 분석 구현의 빠른 규칙(previewFields)으로 '확인 중' 값을 먼저 저장한다
  /// - 대본(B): 중간 결과가 대사와 50% 이상 겹치면 그 대사의 칸 / Api(A)·Demo: 키워드 규칙
  // [시험:Q30] previewFromSpeech: ConversationAnalysisRepository.previewFields → writePreview('확인 중' 값 저장)
  @override
  Future<void> previewFromSpeech(
    String callId, {
    required String speaker,
    required String text,
    required String turnId,
    required int elapsed,
  }) async {
    final fields = await _analysis.previewFields(speaker: speaker, text: text);
    await writePreview(callId, fields, turnId: turnId, elapsed: elapsed);
  }

  /// [흐름:요구사항분석 2] 공지 후보 고르기 → [흐름:요구사항분석 3] AI 분석 → [흐름:요구사항분석 4] 저장·병합
  /// 1) NoticeRepository.latest() → rankNotices(대화와 겹치는 낱말 순, 마감 전, 상위 10개)
  /// 2) ConversationAnalysisRepository.analyze(대화, 후보, 현재 신청서, 용어 사전, 직전 noticeId)
  /// 3) analysis/current set (양쪽 폰 카드가 snapshots로 받음)
  /// 4) mergeAnalysis()로 바꿀 칸만 form/current update
  // [시험:Q28][시험:Q29] 대화 전체 분석 → analysis/current 저장 → mergeAnalysis로 form/current 병합. AI 실패 시 ruleFallback
  @override
  Future<void> analyzeConversation(String callId,
      {required List<CallMessage> messages, required int elapsed}) async {
    if (messages.isEmpty) return;
    // [흐름:요구사항분석 2] 공지·용어 사전 읽기가 실패해도(권한 없음·빈 컬렉션 등) 빈 목록으로 분석을 계속한다
    // [시험:Q29] 공지 읽기 실패 → 빈 목록(const [])으로 분석을 계속한다
    List<Notice> all = const [];
    try {
      all = await _notices.latest();
    } catch (_) {
      all = const []; // 공지 없이도 칸 값은 대화에서 뽑을 수 있다
    }
    final conversation = messages.map((m) => '${m.original}\n${m.translated}').join('\n');
    final candidates = rankNotices(all, conversation);
    List<GlossaryTerm> glossary = const [];
    try {
      glossary = await _glossary.load();
    } catch (_) {
      glossary = const [];
    }
    final formData = await service.getForm(callId);
    final form = formData == null ? null : ApplicationForm.fromJson(formData);
    final previous = await service.getAnalysis(callId);
    final previousId = previous?['noticeId'] as String?;

    // [흐름:요구사항분석 3] AI 분석. 실패하면(키 오류·429·시간 초과·JSON 오류) 키워드 규칙으로 대신 채운다 (source 'rule')
    AnalysisResult result;
    try {
      // [시험:Q28] ConversationAnalysisRepository.analyze (실제 ApiAnalysisRepository / B모드 ScriptAnalysisRepository / CAIN_DEMO DemoAnalysisRepository)
      result = await _analysis.analyze(
        messages: messages,
        candidates: candidates,
        form: form,
        glossary: glossary,
        currentNoticeId: previousId,
      );
    } catch (error) {
      // [시험:Q29] AI 분석 실패 → ruleFallback(키워드 규칙, source 'rule', 실패 이유 failureKind)
      result = await ruleFallback(
        messages: messages,
        candidates: candidates,
        form: form,
        currentNoticeId: previousId,
        reason: failureKind(error),
      );
    }
    // [흐름:요구사항분석 2] 대화에 공지 이름이 그대로 나오면 그 공지를 우선한다 (확신도 0.9 → 바로 공개)
    result = preferNamedNotice(result, noticeNamedIn(conversation, all));
    // 공지 목록에서 찾지 못해도 분석이 공지 내용을 함께 준 경우(대본 모드)는 그 내용을 쓴다
    Notice? notice = result.notice;
    for (final n in all) {
      if (n.id == result.noticeId) notice = n;
    }
    // AI가 intentChanged를 빠뜨려도, 고른 공지가 직전과 다르면 의도 변경으로 본다
    final changed = result.intentChanged ||
        (previousId != null && result.noticeId != null && previousId != result.noticeId);
    final saved = result.withNotice(notice, intentChanged: changed);
    await service.setAnalysis(callId, saved.toJson());

    // 병합 전에 신청서를 다시 읽는다: 분석하는 동안 들어온 미리 보기 값까지 보고 판단한다
    final latestData = await service.getForm(callId);
    final latest = latestData == null ? form : ApplicationForm.fromJson(latestData);
    final updates = mergeAnalysis(latest, saved,
        elapsed: elapsed, analyzedMessageIds: {for (final m in messages) m.id});
    // [시험:Q27][시험:Q28] 병합 결과(revealed·칸 값)를 form/current에 update → 양쪽 폰 watchForm
    if (updates.isNotEmpty) await service.updateForm(callId, updates);
  }

  /// [흐름:요구사항분석 2] 이름이 맞는 공지 우선 (순수 함수, 테스트 대상): 대화에 공지 이름이 나왔는데
  /// 분석이 다른 공지를 골랐거나 확신도가 0.7 미만이면, 그 공지·확신도 0.9로 바꾼다. 칸 값은 그대로
  static AnalysisResult preferNamedNotice(AnalysisResult result, Notice? named) {
    if (named == null) return result;
    if (result.noticeId == named.id && result.confidence >= AnalysisResult.confirmThreshold) return result;
    return AnalysisResult(
      intent: result.noticeId == named.id && result.intent.isNotEmpty ? result.intent : named.title,
      noticeId: named.id,
      confidence: result.confidence > 0.9 ? result.confidence : 0.9,
      candidates: result.candidates,
      fields: result.fields,
      intentChanged: result.intentChanged,
      followUpQuestion: result.followUpQuestion,
      notice: result.notice?.id == named.id ? result.notice : named,
      source: result.source,
      fallbackReason: result.fallbackReason,
    );
  }

  /// [흐름:요구사항분석 3] AI 분석 실패 → DemoAnalysisRepository 키워드 규칙으로 같은 대화를 분석한다 (패널이 비지 않게)
  /// 확신도는 0.75로 낮춰 둔다: 나중에 AI가 성공하면 0.75 이상인 AI 값이 규칙 값을 바꿀 수 있다 (병합 규칙 3)
  // [시험:Q29] ruleFallback: DemoAnalysisRepository().analyze 결과를 source 'rule' + fallbackReason으로 돌려준다
  static Future<AnalysisResult> ruleFallback({
    required List<CallMessage> messages,
    required List<Notice> candidates,
    required ApplicationForm? form,
    required String? currentNoticeId,
    required String reason,
  }) async {
    final rule = await const DemoAnalysisRepository().analyze(
      messages: messages,
      candidates: candidates,
      form: form,
      glossary: const [],
      currentNoticeId: currentNoticeId,
    );
    return AnalysisResult(
      intent: rule.intent,
      noticeId: rule.noticeId,
      confidence: rule.confidence,
      candidates: rule.candidates,
      fields: rule.fields.map((key, f) => MapEntry(key,
          AnalyzedField(value: f.value, confidence: 0.75, evidenceMessageId: f.evidenceMessageId))),
      intentChanged: rule.intentChanged,
      source: 'rule',
      fallbackReason: reason,
    );
  }

  /// [AI] 실패 종류 (화면 문구 선택용): TimeoutException → timeout, AiApiException → kind, FormatException → format
  static String failureKind(Object error) {
    if (error is TimeoutException) return 'timeout';
    if (error is AiApiException) return error.kind;
    if (error is FormatException) return 'format';
    return 'error';
  }

  /// [흐름:요구사항분석 4] 병합 규칙 (순수 함수, 테스트 대상). 반환: form/current에 update할 'fields.키' Map
  /// 규칙 1) 학생이 직접 고친 칸(source 'student')과 프로필 칸은 덮어쓰지 않는다
  /// 규칙 2) 의도가 바뀌면(intentChanged) noticeId를 바꾸고, 통화로 채운 칸 중 이번에 다시 안 나온 칸은
  ///         지우지 않고 stale로 보관한다. 이름·학번 같은 공통(프로필) 칸은 그대로 둔다
  /// 규칙 3) 같은 서류에서 같은 칸의 새 값이 기존 값보다 확신도가 낮으면 바꾸지 않는다
  /// 규칙 4) 근거 발화(evidenceMessageId)가 없는 값은 칸에 쓰지 않는다 (실제로 말한 내용만)
  /// 규칙 5) 말하는 도중 미리 보기 값(provisional): 그 차례의 발화가 분석에 들어왔는데 이번 결과에 그 칸이 없으면 지운다
  ///         (중간 결과는 대사와 겹쳤지만 끝까지 다른 말을 한 경우 → 말하지 않은 값이 남지 않게). 같은 칸이 나오면 확정 값으로 바뀐다
  /// 표시) 확신도 0.7 이상은 확정, 미만은 '확인 중' (FormFieldValue.checking)
  static Map<String, dynamic> mergeAnalysis(ApplicationForm? current, AnalysisResult result,
      {required int elapsed, Set<String> analyzedMessageIds = const {}}) {
    final updates = <String, dynamic>{};
    // 공개) 서류를 찾았으면(공지 + 확신도 0.7 이상) revealed true → 양쪽 폰이 같은 snapshot으로 카드·양식을 동시에 보여 준다
    // [시험:Q27] 서류 공개 조건: 아직 숨김 + result.revealsForm(noticeId 있음 + 확신도 0.7 이상) → updates['revealed'] = true
    if (current != null && !current.revealed && result.revealsForm) {
      updates['revealed'] = true;
    }
    if (result.noticeId != null && result.noticeId != current?.noticeId) {
      updates['noticeId'] = result.noticeId;
    }
    final filled = <String>{};
    // AI 실패 대체(source 'rule')로 채운 칸은 'rule'로 저장한다. AI·대본은 'call'
    // [시험:Q29] 칸에 저장되는 source 'rule' 표시
    final source = result.source == 'rule' ? 'rule' : 'call';
    result.fields.forEach((key, field) {
      if (!kCallFieldKeys.contains(key) || field.value.trim().isEmpty) return;
      if ((field.evidenceMessageId ?? '').isEmpty) return; // 규칙 4
      final existing = current?.fields[key];
      if (existing != null) {
        if (existing.editedByUser) return; // 규칙 1
        if (existing.source == 'profile' && existing.value.isNotEmpty) return; // 규칙 1 (프로필)
        final sameNotice = !result.intentChanged && !existing.stale;
        // 'rule'도 통화에서 채운 값으로 본다 (fromCall)
        if (existing.fromCall &&
            !existing.provisional && // 미리 보기 값은 확정 값으로 언제든 바뀐다
            sameNotice &&
            (existing.confidence ?? 1.0) > field.confidence) {
          return; // 규칙 3
        }
        if (existing.fromCall &&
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
    // 규칙 5: 확정되지 않은 미리 보기 값 지우기 (그 차례의 발화가 이번 분석에 들어온 경우만)
    current?.fields.forEach((key, value) {
      if (!value.provisional || filled.contains(key) || updates.containsKey('fields.$key')) return;
      final turnId = value.messageId!.substring(kPreviewPrefix.length);
      final spoken = analyzedMessageIds.any((id) => id == turnId || id.startsWith('${turnId}_'));
      if (!spoken) return; // 아직 말하는 중 → 그대로 둔다
      updates['fields.$key'] = FormFieldValue(label: value.label, value: '', source: '').toJson();
    });
    if (result.intentChanged && current != null) {
      current.fields.forEach((key, value) {
        if (value.fromCall && !value.provisional && !value.stale && !filled.contains(key) && value.value.isNotEmpty) {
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
