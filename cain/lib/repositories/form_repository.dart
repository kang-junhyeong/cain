// ===== [구조] form_repository.dart =====
// 역할: 신청서(calls/{id}/form/current) 계약(abstract). main.dart는 키와 상관없이 항상 DemoFormRepository(service, fill)를 넣는다.
// 계층: Repository
// 누가 나를 쓰나: ScholarshipInquiryViewModel(initFromProfile), CallViewModel(updateFromMessage·watchForm), ApplicationViewModel(watchForm·findForm·saveStudentAnswers), FormReviewScreen(buildFile·watchForm·saveStudentAnswers), main.dart
// 내가 쓰는 것: ApplicationForm·FormStep(models/application_form.dart), UserProfile
// 관련 흐름: [흐름:장학금문의 4] [흐름:신청서작성 1] [흐름:신청서작성 2] [흐름:신청서작성 5] [흐름:신청서작성 6] [흐름:신청서작성 7]
// 수업 개념: [수업:7장 Provider MVVM] [수업:8장 실시간통신] [수업:6장 비동기HTTP] [수업:10장 Firebase]

import '../models/analysis_result.dart';
import '../models/application_form.dart';
import 'dart:typed_data';
import '../models/call_message.dart';
import '../models/form_template.dart';
import '../models/user_profile.dart';

/// 신청서 계약. 지금은 Demo만 있고, 나중에 ApiFormRepository(askAi로 항목 추출)로 바꿀 수 있다.
/// [구조] [수업:7장 Provider MVVM] abstract Repository 계약.
/// 구현 교체: 실제 구현이 아직 없어 키와 상관없이 항상 DemoFormRepository.
/// [흐름:요구사항분석 4] [시연 고정] 분석 중 대체 경로를 쓴 원인. stage: 'notice'(공지 읽기 실패) | 'ai'(AI 분석 실패 → 키워드 규칙)
class AnalysisIssue {
  final String stage;
  final Object error;
  const AnalysisIssue(this.stage, this.error);
}

abstract class FormRepository {
  /// 장면 01: 통화 시작 시 프로필 6칸을 채워 form/current.set()
  /// [흐름:장학금문의 4] ScholarshipInquiryViewModel.startCall()이 createCall 뒤에 호출한다.
  Future<void> initFromProfile(String callId, UserProfile profile);

  /// 발화 1개에서 신청서 칸을 찾아 채운다. 정보를 말한 사람(speaker)의 발화로만 채운다.
  /// [흐름:신청서작성 1] CallViewModel._updateForm()이 발화마다 호출한다.
  Future<void> updateFromMessage(
    String callId, {
    required String messageId,
    required String speaker,
    required String original,
    required String translated,
    required int elapsed,
  });

  /// [흐름:신청서작성 1] [흐름:신청서작성 2] [수업:8장 실시간통신] 신청서 실시간 구독
  /// (CallViewModel·ApplicationViewModel은 listen, FormReviewScreen은 .first로 한 번)
  Stream<ApplicationForm> watchForm(String callId);

  /// 장면 06: 학생 입력(신청 사유·빈 칸)을 source 'student'로 저장하고 status를 'drafted'로
  /// [흐름:신청서작성 5] ApplicationViewModel.confirm() / [흐름:신청서작성 7] _FormReviewScreenState._edit()
  Future<void> saveStudentAnswers(String callId, Map<String, String> values);

  /// 장면 07: 원본 양식에 현재 값을 채워 파일을 만들고 경로를 돌려준다. status 'ready'
  /// 수정 뒤에도 항상 원본 양식에서 다시 채워 새로 만든다
  /// [흐름:신청서작성 6] _FormReviewScreenState._load()가 호출한다.
  Future<String> buildFile(String callId);

  /// 장면 05: 공지에서 신청서 양식을 찾는 AI 작업 단계
  /// [흐름:신청서작성 2] ApplicationViewModel.start()가 listen한다 (Stream).
  Stream<FormStep> findForm(String noticeUrl);

  /// [흐름:요구사항분석 1] CAIN_FORM=api일 때 CallViewModel이 1.5초 디바운스 뒤 부른다 (학생 폰만).
  /// 대화 전체를 AI로 분석 → analysis/current 저장 → 병합 규칙으로 form/current 갱신.
  /// Demo(CAIN_FORM=demo)는 아무것도 하지 않는다 (칸 채우기는 updateFromMessage 키워드 규칙)
  /// 반환: 중간에 대체 경로를 썼으면 그 원인(AnalysisIssue), 정상이면 null → CallViewModel이 통화 화면에 한 줄로 표시
  Future<AnalysisIssue?> analyzeConversation(String callId,
      {required List<CallMessage> messages, required int elapsed});

  /// [흐름:요구사항분석 5] [수업:8장 실시간통신] analysis/current 실시간 구독 (양쪽 폰의 '찾은 서류' 카드)
  Stream<AnalysisResult> watchAnalysis(String callId);

  /// [흐름:요구사항분석 5] 좌표가 등록된 원본 양식(form_map.json) → FormOverlayView
  Future<FormTemplate> loadTemplate();

  /// [흐름:요구사항분석 5] 원본 양식 1쪽 이미지(PNG bytes) → FormOverlayView 배경
  Future<Uint8List> loadPageImage();
}
