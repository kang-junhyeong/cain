// ===== [구조] demo_form_repository.dart =====
// 역할: 키 없이 시연용: AI 항목 추출 대신 시나리오 키워드로 정해진 칸·값을 채우는 Demo 구현. 저장은 실제 Firestore에 한다.
//       선택 조건: main.dart에서 CAIN_FORM=demo일 때 DemoFormRepository(service: cloudCallService, fill: FormFillService())로 직접 만든다.
//       기본(CAIN_FORM=api)에서는 ApiFormRepository가 이 클래스를 extends하므로 initFromProfile·watchForm·saveStudentAnswers·buildFile·findForm·
//       writePreview·loadTemplate·loadPageImage·watchAnalysis는 기본 모드에서도 이 파일의 코드가 실행된다.
// 계층: Repository
// 누가 나를 쓰나: main.dart(Provider<FormRepository>.value 등록) → ScholarshipInquiryViewModel, CallViewModel, ApplicationViewModel, FormReviewScreen, FormOverlayView / ApiFormRepository(자식 클래스)
// 내가 쓰는 것: CloudCallService(setForm·updateForm·getForm·formSnapshots·analysisSnapshots), FormFillService(fillBytes·saveFile·loadMap·renderFirstPage), DemoAnalysisRepository.keywordFields, ApplicationForm·FormFieldValue·FormStep·kFormFieldKeys, UserProfile
// 관련 흐름: [흐름:앱시작 1] [흐름:장학금문의 4] [흐름:신청서작성 1] [흐름:신청서작성 2] [흐름:신청서작성 5] [흐름:신청서작성 6] [흐름:신청서작성 7]
// 수업 개념: [수업:7장 Provider MVVM] [수업:8장 실시간통신] [수업:6장 비동기HTTP] [수업:2장 Dart] [수업:10장 Firebase]

import '../models/analysis_result.dart';
import '../models/application_form.dart';
import 'dart:typed_data';
import '../models/call_message.dart';
import '../models/form_template.dart';
import '../models/user_profile.dart';
import '../services/cloud_call_service.dart';
import '../services/form_fill_service.dart';
import 'demo_analysis_repository.dart';
import 'form_repository.dart';

/// 시나리오 키워드로 정해진 칸을 채우는 Demo 구현. 저장은 실제 Firestore(calls/{id}/form/current)에 한다.
/// [구조] [수업:7장 Provider MVVM] FormRepository의 Demo 구현. 키 없이 정해진 값(키워드 → 칸)을 채운다.
class DemoFormRepository implements FormRepository {
  // 생성자로 주입: Firestore 접근(CloudCallService), PDF 채우기(FormFillService)
  final CloudCallService _service;
  final FormFillService _fill;

  DemoFormRepository({required CloudCallService service, required FormFillService fill})
      : _service = service,
        _fill = fill;

  // ApiFormRepository(자식 클래스)가 같은 Firestore 서비스를 쓰도록 읽기 전용으로 연다
  CloudCallService get service => _service;

  // 원본 양식(한국어)의 칸 이름 (ApiFormRepository도 같은 이름을 쓴다)
  static const fieldLabels = {
    'name': '이름',
    'studentId': '학번',
    'department': '학과',
    'grade': '학년',
    'phone': '연락처',
    'email': '이메일',
    'eligibility': '신청 자격',
    'documents': '제출 서류',
    'deadline': '마감',
    'submitMethod': '제출 방법',
    'reason': '신청 사유',
  };

  /// [흐름:장학금문의 4] [통신] 통화 시작 순간: 로그인 프로필로 인적사항 6칸(source 'profile')을 채워 신청서 문서를 처음 만든다.
  /// 나머지 칸(대화로 채울 칸·신청 사유)은 빈 값. 프로필 칸은 이후 대화·AI가 덮어쓰지 않는다 (mergeAnalysis 규칙 1)
  // [시험:Q26] 인적사항 6칸 채우기 (기본 api 모드도 ApiFormRepository가 물려받아 이 코드). profile = ProfileRepository의 kDemoStudent
  @override
  Future<void> initFromProfile(String callId, UserProfile profile) async {
    final profileValues = {
      'name': profile.name,
      'studentId': profile.studentId ?? '',
      'department': profile.department ?? '',
      'grade': profile.grade ?? '',
      'phone': profile.phone,
      'email': profile.email,
    };
    final fields = <String, dynamic>{};
    // [시험:Q25] kFormFieldKeys 11칸을 모두 만든다 (프로필 6칸만 값이 있고 source 'profile')
    for (final key in kFormFieldKeys) {
      final value = profileValues[key] ?? '';
      // [통신] 모델(FormFieldValue) → Map(toJson)으로 바꿔 Firestore에 넣는다
      fields[key] = FormFieldValue(
        label: fieldLabels[key]!,
        value: value,
        source: value.isEmpty ? '' : 'profile',
      ).toJson();
    }
    // 10장 30쪽: doc('current').set()
    // [통신] [비동기] form/current 문서 set (status 'filling')
    // revealed false: 통화 화면은 서류를 찾을 때까지 양식을 숨긴다 (ApiFormRepository.mergeAnalysis가 true로 바꾼다)
    // [시험:Q27] 처음 저장은 revealed: false
    await _service.setForm(callId, {'fields': fields, 'status': 'filling', 'revealed': false});
  }

  /// Demo 키워드 표(DemoAnalysisRepository.keywordFields): 정보를 말한 사람의 발화로만 채운다
  /// - 학생 발화: 채우는 칸 없음 (인적사항 6칸은 initFromProfile의 로그인 프로필 값)
  /// - 담당자: eligibility ← 신청 대상 / documents ← 재학증명서 | 성적증명서
  ///          영문 → documents에 (영문 가능) 한 번만 / deadline ← 12월 | 마감 / submitMethod ← 이메일
  /// [흐름:신청서작성 1] [AI] AI 추출 대신 키워드 표로 칸을 채우는 Demo.
  /// 이전 단계: CallViewModel._updateForm() → 다음 단계: watchForm 스트림 → FormLivePanel 갱신
  @override
  Future<void> updateFromMessage(
    String callId, {
    required String messageId,
    required String speaker,
    required String original,
    required String translated,
    required int elapsed,
  }) async {
    // 보완 a) 현재 값을 한 번 읽어, 통화로 이미 채운 칸은 다시 채우지 않는다 (덮어쓰기·재강조 방지)
    // [통신] [비동기] 현재 문서 Map을 한 번 읽어 ApplicationForm.fromJson
    final data = await _service.getForm(callId);
    final current = data == null ? null : ApplicationForm.fromJson(data);

    final text = '$original\n$translated';
    final updates = <String, dynamic>{};
    // 지역 함수: 채울 칸을 'fields.키' 점 표기 Map에 모은다 (source 'call', 근거 messageId, 경과 시간 filledAt)
    void fill(String key, String value) {
      updates['fields.$key'] = FormFieldValue(
        label: fieldLabels[key]!,
        value: value,
        source: 'call',
        messageId: messageId,
        filledAt: elapsed,
      ).toJson();
    }

    // 키워드 규칙은 DemoAnalysisRepository.keywordFields() 한곳에 있다 (규칙·결과는 이전과 같다)
    DemoAnalysisRepository.keywordFields(speaker, text, current).forEach((key, value) {
      if (!kProfileFieldKeys.contains(key)) fill(key, value); // 프로필 칸은 대화로 덮어쓰지 않는다
    });

    if (updates.isEmpty) return;
    // 10장 30쪽: update({'fields.deadline': {...}}) — 점 표기로 칸 하나만 바꾼다
    // [통신] [비동기] 바뀐 칸만 update
    await _service.updateForm(callId, updates);
  }

  /// [흐름:요구사항분석 0] 말하는 도중 미리 보기 (CAIN_FORM=demo): 중간 결과에 키워드 규칙 → '확인 중'으로 저장
  @override
  Future<void> previewFromSpeech(
    String callId, {
    required String speaker,
    required String text,
    required String turnId,
    required int elapsed,
  }) async {
    final fields = DemoAnalysisRepository.keywordFields(speaker, text, null);
    await writePreview(callId, fields, turnId: turnId, elapsed: elapsed);
  }

  // 마지막으로 저장한 미리 보기 (통화 id → '차례|키=값…'). 같은 내용이면 다시 읽고 쓰지 않는다 (중간 결과는 초당 여러 번 온다)
  final Map<String, String> _lastPreview = {};

  /// [흐름:요구사항분석 0] [통신] 미리 보기 칸 저장 (ApiFormRepository도 같은 규칙으로 쓴다)
  /// 쓰지 않는 칸: 대화로 채우는 칸(kCallFieldKeys)이 아닌 칸(프로필·사유), 학생이 고친 칸, 이미 같은 값으로 확정된 칸
  /// 저장 값: source 'call', messageId 'preview_{turnId}', 확신도 0.5('확인 중' 점선)
  // [시험:Q30] previewFromSpeech(Demo·Api 공통)의 저장 단계
  Future<void> writePreview(String callId, Map<String, String> fields,
      {required String turnId, required int elapsed}) async {
    final wanted = {
      for (final e in fields.entries)
        if (kCallFieldKeys.contains(e.key) && e.value.trim().isNotEmpty) e.key: e.value,
    };
    if (wanted.isEmpty) return;
    final signature = '$turnId|${wanted.entries.map((e) => '${e.key}=${e.value}').join('|')}';
    if (_lastPreview[callId] == signature) return;
    _lastPreview[callId] = signature;
    // [통신] [비동기] 현재 값을 한 번 읽어 확정·학생 입력 칸을 지킨다
    final data = await _service.getForm(callId);
    final current = data == null ? null : ApplicationForm.fromJson(data);
    final updates = <String, dynamic>{};
    wanted.forEach((key, value) {
      final existing = current?.fields[key];
      if (existing != null) {
        if (existing.editedByUser || existing.source == 'profile') return;
        if (existing.value == value && existing.fromCall) return; // 이미 같은 값(확정 또는 미리 보기)
      }
      updates['fields.$key'] = FormFieldValue(
        label: fieldLabels[key] ?? key,
        value: value,
        source: 'call',
        messageId: '$kPreviewPrefix$turnId',
        filledAt: elapsed,
        confidence: kPreviewConfidence,
      ).toJson();
    });
    if (updates.isEmpty) return;
    // [통신] [비동기] 바뀐 칸만 update → 양쪽 폰 watchForm으로 전달
    await _service.updateForm(callId, updates);
  }

  /// [흐름:신청서작성 1] [흐름:신청서작성 2] [통신] [수업:8장 실시간통신] form/current snapshots() → where(존재) → map(ApplicationForm.fromJson)
  // [시험:Q24][시험:Q27] watchForm 구현: 양쪽 폰이 같은 form/current(revealed·칸 값)를 받는다
  @override
  Stream<ApplicationForm> watchForm(String callId) {
    // [강의 밖] Stream.where: 스트림에서 조건에 맞는 값만 통과시킨다. 이유: 10장은 Firestore 쿼리의 where(필드 조건)만 다루고,
    // 스트림 자체를 거르는 Stream.where는 다루지 않는다. 문서가 없는 snapshot(data() == null)을 map 전에 걸러야 한다.
    return _service
        .formSnapshots(callId)
        .where((snap) => snap.exists)
        // [통신] 스냅샷 Map → ApplicationForm 모델 (fromJson)
        .map((snap) => ApplicationForm.fromJson(snap.data()!));
  }

  /// [흐름:신청서작성 5] [흐름:신청서작성 7] [통신] 학생 입력 칸(source 'student') + status 'drafted'를 update 한 번으로 저장
  // [시험:Q11][시험:Q33] saveStudentAnswers 구현 (Api 모드도 물려받음): 칸마다 source 'student' + status 'drafted'
  @override
  Future<void> saveStudentAnswers(String callId, Map<String, String> values) async {
    final updates = <String, dynamic>{'status': 'drafted'};
    values.forEach((key, value) {
      updates['fields.$key'] = FormFieldValue(
        label: fieldLabels[key] ?? key,
        value: value,
        source: 'student',
      ).toJson();
    });
    // 10장 30쪽: update() 한 번으로 칸들과 status를 함께 바꾼다
    await _service.updateForm(callId, updates);
  }

  /// [흐름:신청서작성 6] [비동기] Firestore 신청서 읽기 → 값 Map → FormFillService.fillBytes(원본 PDF 채우기)
  /// → FormFillService.saveFile(파일 저장) → status 'ready' → 파일 경로 반환
  /// 이전 단계: _FormReviewScreenState._load() → 다음 단계: _load()가 setState로 미리보기
  @override
  Future<String> buildFile(String callId) async {
    // [통신] [비동기] 현재 신청서 Map 읽기 (없으면 StateError)
    final data = await _service.getForm(callId);
    if (data == null) throw StateError('no form');
    final form = ApplicationForm.fromJson(data);
    // 칸 키 → 값 Map (컬렉션 for) [수업:2장 Dart]
    final values = {for (final key in kFormFieldKeys) key: form.fields[key]?.value ?? ''};
    // 항상 assets의 원본 양식에서 다시 채운다 (FormFillService)
    // [비동기] FormFillService.fillBytes: assets 원본 양식에 값을 채운 바이트
    // [시험:Q34] PDF 만들기: fillBytes(좌표에 drawString) → saveFile(앱 문서 폴더)
    final filled = await _fill.fillBytes(values);
    // [비동기] FormFillService.saveFile: 기기에 파일로 저장 → 경로
    final path = await _fill.saveFile(filled.bytes, values['name'] ?? '');
    // [통신] status 'ready'로 갱신
    await _service.updateForm(callId, {'status': 'ready'});
    return path;
  }

  /// 8장 11쪽 countStream()과 같은 모양: async* + Future.delayed + yield로 한 단계씩 진행 상황을 흘려보낸다
  /// [흐름:신청서작성 2] [비동기] [수업:8장 실시간통신] Stream을 돌려주는 함수: 1.5초마다 FormStep(index 0~2)을 하나씩 yield
  /// → ApplicationViewModel.start()가 listen으로 단계 표시. AI가 공지에서 양식을 찾는 과정을 흉내 낸 Demo (noticeUrl은 쓰지 않음)
  @override
  Stream<FormStep> findForm(String noticeUrl) async* {
    for (var i = 0; i < 3; i++) {
      await Future.delayed(const Duration(milliseconds: 1500));
      // yield: Stream에 값 1개를 내보내고 다음 반복으로
      yield FormStep(index: i, done: true);
    }
  }

  FormTemplate? _template;
  Future<Uint8List>? _pageImage;

  /// [흐름:요구사항분석 5] [비동기] form_map.json → FormTemplate (한 번만 읽어 캐시)
  @override
  Future<FormTemplate> loadTemplate() async {
    return _template ??= FormTemplate.fromJson(await _fill.loadMap());
  }

  /// [흐름:요구사항분석 5] [비동기] 원본 1쪽 이미지: 한 번만 렌더링해 캐시한다.
  /// Future를 보관하므로 통화 화면·신청서 화면이 동시에 불러도 렌더링은 한 번. 실패하면 캐시를 비워 다음에 다시 시도
  @override
  Future<Uint8List> loadPageImage() async {
    final pending = _pageImage ??= _fill.renderFirstPage();
    try {
      return await pending;
    } catch (_) {
      if (identical(_pageImage, pending)) _pageImage = null;
      rethrow;
    }
  }

  /// [흐름:요구사항분석 1] Demo(CAIN_FORM=demo)는 대화 분석을 하지 않는다 (칸은 updateFromMessage 키워드 규칙이 채움)
  @override
  Future<void> analyzeConversation(String callId,
      {required List<CallMessage> messages, required int elapsed}) async {}

  /// [흐름:요구사항분석 5] [통신] [수업:8장 실시간통신] analysis/current snapshots() → where(존재) → map(AnalysisResult.fromJson)
  // [시험:Q24] CallViewModel.start()가 listen하는 구독 (watchAnalysis)
  @override
  Stream<AnalysisResult> watchAnalysis(String callId) {
    return _service
        .analysisSnapshots(callId)
        .where((snap) => snap.exists)
        .map((snap) => AnalysisResult.fromJson(snap.data()!));
  }
}
