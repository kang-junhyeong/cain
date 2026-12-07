// 테스트 공용: Firestore(form/current, analysis/current)를 메모리 Map으로 흉내 낸 CloudCallService와
// 그 위에서 도는 ApiFormRepository(watchForm·watchAnalysis만 메모리 Stream으로 바꿈). 실제 Firebase는 부르지 않는다.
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
  Map<String, dynamic>? form;
  Map<String, dynamic>? analysis;
  final formChanges = StreamController<ApplicationForm>.broadcast();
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

  ApplicationForm? get currentForm => form == null ? null : ApplicationForm.fromJson(_copy(form!));

  Map<String, dynamic> _copy(Map<String, dynamic> m) => {
        for (final e in m.entries)
          e.key: e.value is Map<String, dynamic>
              ? _copy(e.value as Map<String, dynamic>)
              : e.value is List
                  ? List.of(e.value as List)
                  : e.value,
      };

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

const campusNotice = Notice(
  id: 'scholarship_intl_academic_2026',
  title: '2026 외국인 유학생 학업장려장학금 (시연용)',
  titleEn: '2026 International Student Academic Encouragement Scholarship (Demo)',
  summary: '',
  documents: ['신청서', '재학증명서', '성적증명서'],
  url: '',
  contactId: 'contact_student_support',
  templateId: 'koreatech_campus_scholarship',
);
