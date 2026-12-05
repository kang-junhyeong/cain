// ===== [구조] demo_form_repository.dart =====
// 역할: 키 없이 시연용: AI 항목 추출 대신 시나리오 키워드로 정해진 칸·값을 채우는 Demo 구현. 저장은 실제 Firestore에 한다. 선택 조건: 키와 상관없이 항상(main.dart: DemoFormRepository(service: cloudCallService, fill: FormFillService())).
// 계층: Repository
// 누가 나를 쓰나: main.dart(Provider<FormRepository>.value 등록) → ScholarshipInquiryViewModel, CallViewModel, ApplicationViewModel, FormReviewScreen
// 내가 쓰는 것: CloudCallService(setForm·updateForm·getForm·formSnapshots), FormFillService(fillBytes·saveFile), ApplicationForm·FormFieldValue·FormStep·kFormFieldKeys, UserProfile
// 관련 흐름: [흐름:앱시작 1] [흐름:장학금문의 4] [흐름:신청서작성 1] [흐름:신청서작성 2] [흐름:신청서작성 5] [흐름:신청서작성 6] [흐름:신청서작성 7]
// 수업 개념: [수업:7장 Provider MVVM] [수업:8장 실시간통신] [수업:6장 비동기HTTP] [수업:2장 Dart] [수업:10장 Firebase]

import '../models/application_form.dart';
import '../models/user_profile.dart';
import '../services/cloud_call_service.dart';
import '../services/form_fill_service.dart';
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

  // 원본 양식(한국어)의 칸 이름
  static const _labels = {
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

  static const _documentsValue = '신청서, 재학증명서, 성적증명서';
  static const _englishOk = '(영문 가능)';

  /// [흐름:장학금문의 4] [통신] 프로필 6칸(source 'profile')으로 신청서 문서를 처음 만든다. 나머지 칸은 빈 값.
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
    for (final key in kFormFieldKeys) {
      final value = profileValues[key] ?? '';
      // [통신] 모델(FormFieldValue) → Map(toJson)으로 바꿔 Firestore에 넣는다
      fields[key] = FormFieldValue(
        label: _labels[key]!,
        value: value,
        source: value.isEmpty ? '' : 'profile',
      ).toJson();
    }
    // 10장 30쪽: doc('current').set()
    // [통신] [비동기] form/current 문서 set (status 'filling')
    await _service.setForm(callId, {'fields': fields, 'status': 'filling'});
  }

  /// Demo 키워드 표: 정보를 말한 사람의 발화로만 채운다 (학생 질문으로는 채우지 않음)
  /// - 학생: grade ← second-year | sophomore | 학년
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
    bool filledByCall(String key) => current?.fields[key]?.source == 'call';

    final text = '$original\n$translated';
    final updates = <String, dynamic>{};
    // 지역 함수: 채울 칸을 'fields.키' 점 표기 Map에 모은다 (source 'call', 근거 messageId, 경과 시간 filledAt)
    void fill(String key, String value) {
      updates['fields.$key'] = FormFieldValue(
        label: _labels[key]!,
        value: value,
        source: 'call',
        messageId: messageId,
        filledAt: elapsed,
      ).toJson();
    }

    if (speaker == 'student') {
      // 학년은 학생이 자기 정보를 말할 때 채운다 (프로필 값이 있어도 통화 값으로 한 번 갱신)
      if (!filledByCall('grade') &&
          (_hasWord(text, 'second-year') || _hasWord(text, 'sophomore') || _hasKo(text, '학년'))) {
        fill('grade', '2학년');
      }
    } else {
      if (!filledByCall('eligibility') && _hasKo(text, '신청 대상')) {
        fill('eligibility', '신청 대상 (최종 선발은 서류 심사 후 결정)');
      }

      final existingDocs = current?.fields['documents'];
      var docs = existingDocs != null && existingDocs.source == 'call' ? existingDocs.value : null;
      var docsChanged = false;
      if (docs == null && (_hasKo(text, '재학증명서') || _hasKo(text, '성적증명서'))) {
        docs = _documentsValue;
        docsChanged = true;
      }
      if (_hasKo(text, '영문')) {
        docs ??= _documentsValue;
        if (!docs.contains(_englishOk)) {
          docs = '$docs $_englishOk'; // 한 번만 추가
          docsChanged = true;
        }
      }
      if (docsChanged && docs != null) fill('documents', docs);

      if (!filledByCall('deadline') && (_hasKo(text, '12월') || _hasKo(text, '마감'))) {
        fill('deadline', '12/11 17:00');
      }
      if (!filledByCall('submitMethod') && _hasKo(text, '이메일')) {
        fill('submitMethod', '공지에 적힌 이메일');
      }
    }

    if (updates.isEmpty) return;
    // 10장 30쪽: update({'fields.deadline': {...}}) — 점 표기로 칸 하나만 바꾼다
    // [통신] [비동기] 바뀐 칸만 update
    await _service.updateForm(callId, updates);
  }

  // 한국어는 음성 인식이 띄어쓰기를 다르게 적어도("신청대상", "12 월") 걸리도록 양쪽 공백을 지우고 비교
  bool _hasKo(String text, String keyword) =>
      text.replaceAll(RegExp(r'\s+'), '').contains(keyword.replaceAll(RegExp(r'\s+'), ''));

  // [강의 밖] 영어는 RegExp 단어 경계로 비교 (P2 Demo 번역과 같은 방식)
  bool _hasWord(String text, String word) =>
      RegExp('\\b${RegExp.escape(word)}\\b', caseSensitive: false).hasMatch(text);

  /// [흐름:신청서작성 1] [흐름:신청서작성 2] [통신] [수업:8장 실시간통신] form/current snapshots() → where(존재) → map(ApplicationForm.fromJson)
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
  @override
  Future<void> saveStudentAnswers(String callId, Map<String, String> values) async {
    final updates = <String, dynamic>{'status': 'drafted'};
    values.forEach((key, value) {
      updates['fields.$key'] = FormFieldValue(
        label: _labels[key] ?? key,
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
}
