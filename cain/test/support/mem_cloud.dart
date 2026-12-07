// ===== [구조] mem_cloud.dart =====
// 역할: 테스트 공용 가짜 구현 모음. Firestore(form/current, analysis/current)를 메모리 Map으로 흉내 낸 CloudCallService와
//       그 위에서 도는 ApiFormRepository(watchForm·watchAnalysis만 메모리 Stream으로 바꿈). 실제 Firebase는 부르지 않는다.
//       그 밖에 빈 용어 사전, 메모리 공지·항상 실패하는 공지, 항상 실패하는 AI 분석, 시험용 공지 1건(campusNotice)을 둔다.
// 계층: 테스트 지원 (lib 코드 아님, 앱 빌드에 들어가지 않음)
// 누가 이 파일을 쓰나: flutter test — demo_fallback_test, demo_flow_test, form_overlay_load_test, form_reveal_test,
//       integrated_call_screen_test, live_fill_test, profile_fields_test 가 import 한다
// 이 파일이 쓰는 것: CloudCallService(Fake로 대체), ApiFormRepository(상속), FormFillService, GlossaryRepository,
//       NoticeRepository, ConversationAnalysisRepository, ApplicationForm·AnalysisResult·Notice·GlossaryTerm 모델
// 관련 흐름: [흐름:요구사항분석 2] [흐름:요구사항분석 3] [흐름:요구사항분석 4] [흐름:요구사항분석 5]
// 수업 개념: [수업:7장 Provider MVVM] (abstract Repository 구현 교체) [수업:8장 실시간통신] (StreamController.broadcast) [강의 밖] (flutter_test의 Fake)
import 'dart:async';
import 'package:cain/models/analysis_result.dart';
import 'package:cain/models/application_form.dart';
import 'package:cain/models/glossary_term.dart';
import 'package:cain/models/notice.dart';
import 'package:cain/repositories/api_form_repository.dart';
import 'package:cain/repositories/conversation_analysis_repository.dart';
import 'package:cain/repositories/glossary_repository.dart';
import 'package:cain/repositories/notice_repository.dart';
import 'package:cain/services/cloud_call_service.dart';
import 'package:cain/services/form_fill_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// form/current·analysis/current 문서를 Map으로 보관. updateForm은 'fields.키' 점 표기를 그대로 적용한다
class MemCloud extends Fake implements CloudCallService {
  // form/current 문서 내용 (null = 아직 없음)
  Map<String, dynamic>? form;
  // analysis/current 문서 내용 (null = 아직 없음)
  Map<String, dynamic>? analysis;
  // form/current가 바뀔 때마다 새 ApplicationForm을 흘려보낸다 (watchForm 대신)
  final formChanges = StreamController<ApplicationForm>.broadcast();
  // analysis/current가 바뀔 때마다 새 AnalysisResult를 흘려보낸다 (watchAnalysis 대신)
  final analysisChanges = StreamController<AnalysisResult>.broadcast();

  @override
  Future<void> setForm(String callId, Map<String, dynamic> data) async {
    form = _copy(data);
    formChanges.add(ApplicationForm.fromJson(form!));
  }

  @override
  Future<void> updateForm(String callId, Map<String, dynamic> data) async {
    final doc = form ??= {'fields': <String, dynamic>{}, 'status': 'filling'};
    data.forEach((key, value) {
      if (key.startsWith('fields.')) {
        (doc['fields'] as Map<String, dynamic>)[key.substring(7)] = value;
      } else {
        doc[key] = value;
      }
    });
    formChanges.add(ApplicationForm.fromJson(_copy(doc)));
  }

  @override
  Future<Map<String, dynamic>?> getForm(String callId) async => form == null ? null : _copy(form!);

  @override
  Future<void> setAnalysis(String callId, Map<String, dynamic> data) async {
    analysis = _copy(data);
    analysisChanges.add(AnalysisResult.fromJson(analysis!));
  }

  @override
  Future<Map<String, dynamic>?> getAnalysis(String callId) async =>
      analysis == null ? null : _copy(analysis!);

  // 시험에서 지금 form/current 내용을 ApplicationForm으로 꺼내 볼 때 쓴다
  ApplicationForm? get currentForm => form == null ? null : ApplicationForm.fromJson(_copy(form!));

  Map<String, dynamic> _copy(Map<String, dynamic> m) => {
        for (final e in m.entries)
          e.key: e.value is Map<String, dynamic>
              ? _copy(e.value as Map<String, dynamic>)
              : e.value is List
                  ? List.of(e.value as List)
                  : e.value,
      };

  // 시험 끝에 두 StreamController를 닫는다
  Future<void> close() async {
    await formChanges.close();
    await analysisChanges.close();
  }
}

/// ApiFormRepository 그대로 + 구독만 메모리 Stream (실제 코드의 analyzeConversation·mergeAnalysis를 그대로 시험)
class MemFormRepository extends ApiFormRepository {
  final MemCloud cloud;
  MemFormRepository(this.cloud,
      {required super.analysis, required super.notices, GlossaryRepository? glossary})
      : super(service: cloud, fill: FormFillService(), glossary: glossary ?? EmptyGlossary());

  @override
  Stream<ApplicationForm> watchForm(String callId) => cloud.formChanges.stream;
  @override
  Stream<AnalysisResult> watchAnalysis(String callId) => cloud.analysisChanges.stream;
}

/// 항목이 하나도 없는 용어 사전 (assets를 읽지 않음)
class EmptyGlossary implements GlossaryRepository {
  @override
  Future<List<GlossaryTerm>> load() async => const [];
}

/// 공지 3건 대신 쓰는 메모리 공지 (assets를 읽지 않음)
class ListNotices implements NoticeRepository {
  final List<Notice> items;
  ListNotices(this.items);
  @override
  Future<List<Notice>> latest() async => items;
  @override
  Future<List<Notice>> search(String query) async => items;
  @override
  Future<Notice?> findById(String id) async => items.where((n) => n.id == id).firstOrNull;
}

/// 읽기가 항상 실패하는 공지 저장소 (Firestore permission-denied 흉내)
class FailingNotices implements NoticeRepository {
  @override
  Future<List<Notice>> latest() async => throw StateError('permission-denied');
  @override
  Future<List<Notice>> search(String query) async => throw StateError('permission-denied');
  @override
  Future<Notice?> findById(String id) async => throw StateError('permission-denied');
}

/// 항상 실패하는 AI 분석 (키 오류·429·시간 초과·JSON 오류 흉내)
class FailingAnalysis implements ConversationAnalysisRepository {
  final Object error;
  int calls = 0;
  FailingAnalysis(this.error);
  @override
  Future<AnalysisResult> analyze({
    required messages,
    required candidates,
    required form,
    required glossary,
    String? currentNoticeId,
  }) async {
    calls++;
    throw error;
  }

  @override
  Future<Map<String, String>> previewFields({required String speaker, required String text}) async => const {};
}

/// 시험용 공지 1건: 외국인 유학생 학업장려장학금 (담당 부서 contact_student_support, 양식 koreatech_campus_scholarship)
const campusNotice = Notice(
  id: 'scholarship_intl_academic_2026',
  title: '2026 외국인 유학생 학업장려장학금',
  titleEn: 'International Student Academic Encouragement Scholarship',
  summary: '',
  documents: ['신청서', '재학증명서', '성적증명서'],
  url: '',
  contactId: 'contact_student_support',
  templateId: 'koreatech_campus_scholarship',
);
