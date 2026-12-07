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

  /// [흐름:요구사항분석 0] 말하는 도중 미리 보기: 받아쓰기 중간 결과(text)로 채울 수 있는 칸을 '확인 중'(점선)으로 먼저 저장한다.
  /// 근거는 messageId 'preview_{turnId}'. 같은 차례의 확정 문장 분석이 같은 값이면 확정, 그 칸이 안 나오면 지운다 (mergeAnalysis).
  /// 학생·담당자 폰 모두 부르고, form/current에 저장하므로 상대 폰에도 같은 방식으로 나타난다
  /// CallViewModel._onLiveEvent(interim)·_onText()가 부른다
  Future<void> previewFromSpeech(
    String callId, {
    required String speaker,
    required String text,
    required String turnId,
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

  /// [흐름:요구사항분석 1] CAIN_FORM=api일 때 CallViewModel이 확정 문장이 올 때마다 디바운스 없이 바로 부른다 (학생 폰만).
  /// 대화 전체를 AI로 분석 → analysis/current 저장 → 병합 규칙으로 form/current 갱신.
  /// Demo(CAIN_FORM=demo)는 아무것도 하지 않는다 (칸 채우기는 updateFromMessage 키워드 규칙)
  Future<void> analyzeConversation(String callId,
      {required List<CallMessage> messages, required int elapsed});

  /// [흐름:요구사항분석 5] [수업:8장 실시간통신] analysis/current 실시간 구독 (양쪽 폰의 '찾은 서류' 카드)
  Stream<AnalysisResult> watchAnalysis(String callId);

  /// [흐름:요구사항분석 5] 좌표가 등록된 원본 양식(form_map.json) → FormOverlayView
  Future<FormTemplate> loadTemplate();

  /// [흐름:요구사항분석 5] 원본 양식 1쪽 이미지(PNG bytes) → FormOverlayView 배경
  Future<Uint8List> loadPageImage();
}
