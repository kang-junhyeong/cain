import 'dart:async';
import 'package:flutter/foundation.dart';
import '../app_strings.dart';
import '../models/call_room.dart';
import '../models/contact.dart';
import '../repositories/call_repository.dart';
import '../repositories/contact_repository.dart';

/// 장면 02: 담당자 부서로 들어오는 통화 요청을 실시간으로 받고 [받기]를 처리한다.
class StaffWaitingViewModel extends ChangeNotifier {
  final CallRepository _calls;
  final ContactRepository _contacts;
  final String _departmentId;

  StaffWaitingViewModel({
    required CallRepository calls,
    required ContactRepository contacts,
    required String departmentId,
  })  : _calls = calls,
        _contacts = contacts,
        _departmentId = departmentId;

  List<CallRoom> _requests = [];
  Contact? _department;
  bool _isAccepting = false;
  String? _errorMessage;
  bool _disposed = false;
  StreamSubscription<List<CallRoom>>? _sub;

  List<CallRoom> get requests => List.unmodifiable(_requests);
  Contact? get department => _department;
  bool get isAccepting => _isAccepting;
  String? get errorMessage => _errorMessage;

  /// 10장 32쪽: snapshots → listen으로 요청 목록을 계속 받는다
  Future<void> start(String locale) async {
    _sub?.cancel();
    _sub = _calls.watchIncoming(_departmentId).listen(
      (list) {
        if (_disposed) return;
        _requests = list;
        notifyListeners();
      },
      onError: (Object _) {
        if (_disposed) return;
        _errorMessage = AppStrings(locale).incomingLoadFailed;
        notifyListeners();
      },
    );
    try {
      final department = await _contacts.getById(_departmentId);
      if (_disposed) return;
      _department = department;
      notifyListeners();
    } catch (_) {
      // 부서 이름은 표시용이라 실패해도 대기는 계속한다
    }
  }

  /// [받기]: status 'talking', staffUid 저장. 성공하면 true
  Future<bool> accept(String callId, String locale) async {
    if (_isAccepting || _disposed) return false;
    final uid = _calls.currentUid;
    if (uid == null) {
      _errorMessage = AppStrings(locale).acceptFailed;
      notifyListeners();
      return false;
    }
    _isAccepting = true;
    _errorMessage = null;
    notifyListeners();

    var accepted = false;
    try {
      await _calls.accept(callId, uid);
      accepted = true;
    } catch (_) {
      _errorMessage = AppStrings(locale).acceptFailed;
    } finally {
      _isAccepting = false;
      if (!_disposed) notifyListeners();
    }
    return accepted;
  }

  @override
  void dispose() {
    _disposed = true;
    _sub?.cancel();
    super.dispose();
  }
}
