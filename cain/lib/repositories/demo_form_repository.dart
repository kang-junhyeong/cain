import '../models/application_form.dart';
import '../models/user_profile.dart';
import '../services/cloud_call_service.dart';
import '../services/form_fill_service.dart';
import 'form_repository.dart';

/// 시나리오 키워드로 정해진 칸을 채우는 Demo 구현. 저장은 실제 Firestore(calls/{id}/form/current)에 한다.
class DemoFormRepository implements FormRepository {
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
      fields[key] = FormFieldValue(
        label: _labels[key]!,
        value: value,
        source: value.isEmpty ? '' : 'profile',
      ).toJson();
    }
    // 10장 30쪽: doc('current').set()
    await _service.setForm(callId, {'fields': fields, 'status': 'filling'});
  }

  /// Demo 키워드 표: 정보를 말한 사람의 발화로만 채운다 (학생 질문으로는 채우지 않음)
  /// - 학생: grade ← second-year | sophomore | 학년
  /// - 담당자: eligibility ← 신청 대상 / documents ← 재학증명서 | 성적증명서
  ///          영문 → documents에 (영문 가능) 한 번만 / deadline ← 12월 | 마감 / submitMethod ← 이메일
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
    final data = await _service.getForm(callId);
    final current = data == null ? null : ApplicationForm.fromJson(data);
    bool filledByCall(String key) => current?.fields[key]?.source == 'call';

    final text = '$original\n$translated';
    final updates = <String, dynamic>{};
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
    await _service.updateForm(callId, updates);
  }

  // 한국어는 음성 인식이 띄어쓰기를 다르게 적어도("신청대상", "12 월") 걸리도록 양쪽 공백을 지우고 비교
  bool _hasKo(String text, String keyword) =>
      text.replaceAll(RegExp(r'\s+'), '').contains(keyword.replaceAll(RegExp(r'\s+'), ''));

  // [강의 밖] 영어는 RegExp 단어 경계로 비교 (P2 Demo 번역과 같은 방식)
  bool _hasWord(String text, String word) =>
      RegExp('\\b${RegExp.escape(word)}\\b', caseSensitive: false).hasMatch(text);

  @override
  Stream<ApplicationForm> watchForm(String callId) {
    return _service
        .formSnapshots(callId)
        .where((snap) => snap.exists)
        .map((snap) => ApplicationForm.fromJson(snap.data()!));
  }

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

  @override
  Future<String> buildFile(String callId) async {
    final data = await _service.getForm(callId);
    if (data == null) throw StateError('no form');
    final form = ApplicationForm.fromJson(data);
    final values = {for (final key in kFormFieldKeys) key: form.fields[key]?.value ?? ''};
    // 항상 assets의 원본 양식에서 다시 채운다 (FormFillService)
    final filled = await _fill.fillBytes(values);
    final path = await _fill.saveFile(filled.bytes, values['name'] ?? '');
    await _service.updateForm(callId, {'status': 'ready'});
    return path;
  }

  /// [강의 밖] async* + yield: Future.delayed로 한 단계씩 진행 상황을 흘려보낸다
  @override
  Stream<FormStep> findForm(String noticeUrl) async* {
    for (var i = 0; i < 3; i++) {
      await Future.delayed(const Duration(milliseconds: 1500));
      yield FormStep(index: i, done: true);
    }
  }
}
