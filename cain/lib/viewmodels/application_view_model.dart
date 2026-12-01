import 'dart:async';
import 'package:flutter/foundation.dart';
import '../app_strings.dart';
import '../models/application_form.dart';
import '../models/scholarship.dart';
import '../repositories/call_repository.dart';
import '../repositories/form_repository.dart';
import '../repositories/scholarship_repository.dart';

/// 장면 05~06: 신청서 AI 작업 진행과 신청서 상태 (P8에서 신청 사유 입력을 추가)
/// 7장 ChangeNotifier: private 상태 + getter, notifyListeners, _disposed
class ApplicationViewModel extends ChangeNotifier {
  final CallRepository _calls;
  final ScholarshipRepository _scholarships;
  final FormRepository _forms;
  final String callId;

  ApplicationViewModel({
    required CallRepository calls,
    required ScholarshipRepository scholarships,
    required FormRepository forms,
    required this.callId,
  })  : _calls = calls,
        _scholarships = scholarships,
        _forms = forms;

  static const stepCount = 3;

  ApplicationForm? _form;
  Scholarship? _scholarship;
  int _stepsDone = 0;
  String? _errorMessage;
  bool _disposed = false;
  StreamSubscription<ApplicationForm>? _formSub;
  StreamSubscription<FormStep>? _stepSub;

  ApplicationForm? get form => _form;
  Scholarship? get scholarship => _scholarship;
  int get stepsDone => _stepsDone;
  bool get allStepsDone => _stepsDone >= stepCount;
  String? get errorMessage => _errorMessage;

  Future<void> start(String locale) async {
    // 10장 32쪽: snapshots로 신청서 칸을 계속 받는다
    _formSub = _forms.watchForm(callId).listen(
      (form) {
        if (_disposed) return;
        _form = form;
        notifyListeners();
      },
      onError: (Object _) => _showError(AppStrings(locale).formLoadFailed),
    );

    try {
      // 통화방의 scholarshipId → 데모 장학금(공지 링크)
      final room = await _calls.watchCall(callId).first;
      final all = await _scholarships.getAll();
      if (_disposed) return;
      Scholarship? found;
      for (final s in all) {
        if (s.id == room.scholarshipId) found = s;
      }
      if (found == null) {
        _showError(AppStrings(locale).formLoadFailed);
        return;
      }
      _scholarship = found;
      notifyListeners();

      // AI 작업 진행 단계 (Demo: 한 단계씩)
      _stepSub = _forms.findForm(found.noticeUrl).listen(
        (step) {
          if (_disposed) return;
          if (step.done) _stepsDone = step.index + 1;
          notifyListeners();
        },
        onError: (Object _) => _showError(AppStrings(locale).formLoadFailed),
      );
    } catch (_) {
      _showError(AppStrings(locale).formLoadFailed);
    }
  }

  void _showError(String message) {
    if (_disposed) return;
    _errorMessage = message;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _formSub?.cancel();
    _stepSub?.cancel();
    super.dispose();
  }
}
