import 'package:flutter/foundation.dart';
import '../app_strings.dart';
import '../models/contact.dart';
import '../models/scholarship.dart';
import '../models/user_profile.dart';
import '../repositories/call_repository.dart';
import '../repositories/contact_repository.dart';
import '../repositories/form_repository.dart';
import '../repositories/scholarship_repository.dart';

/// 장면 01: 공지 링크로 장학금·담당 부서를 찾고 통화를 요청한다.
/// 7장 ChangeNotifier: private 상태 + getter, notifyListeners, _disposed
class ScholarshipInquiryViewModel extends ChangeNotifier {
  final ScholarshipRepository _scholarships;
  final ContactRepository _contacts;
  final CallRepository _calls;
  final FormRepository _forms;

  ScholarshipInquiryViewModel({
    required ScholarshipRepository scholarships,
    required ContactRepository contacts,
    required CallRepository calls,
    required FormRepository forms,
  })  : _scholarships = scholarships,
        _contacts = contacts,
        _calls = calls,
        _forms = forms;

  Scholarship? _scholarship;
  Contact? _contact;
  bool _isLoading = false;
  bool _isStarting = false;
  String? _errorMessage;
  bool _disposed = false;

  Scholarship? get scholarship => _scholarship;
  Contact? get contact => _contact;
  bool get isLoading => _isLoading;
  bool get isStarting => _isStarting;
  String? get errorMessage => _errorMessage;

  /// 1. findByUrl로 장학금 → 2. 기존 ContactRepository.getById로 담당 부서 (기획서 장면 01)
  Future<void> lookup(String url, String locale) async {
    if (_isLoading || _isStarting || _disposed) return;
    _isLoading = true;
    _errorMessage = null;
    _scholarship = null;
    _contact = null;
    notifyListeners();

    try {
      final found = await _scholarships.findByUrl(url);
      if (found == null) {
        _errorMessage = AppStrings(locale).scholarshipNotFound;
        return;
      }
      _scholarship = found;
      _contact = await _contacts.getById(found.contactId);
      if (_contact == null) _errorMessage = AppStrings(locale).scholarshipNotFound;
    } catch (_) {
      _errorMessage = AppStrings(locale).scholarshipNotFound;
    } finally {
      _isLoading = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// 3. calls.add(status 'calling', turn 'student') → 4. form/current.set(가입 정보). 성공하면 callId
  Future<String?> startCall(String locale, UserProfile? profile) async {
    final scholarship = _scholarship;
    final contact = _contact;
    if (scholarship == null || contact == null) return null;
    if (_isLoading || _isStarting || _disposed) return null;
    _isStarting = true;
    _errorMessage = null;
    notifyListeners();

    String? callId;
    try {
      callId = await _calls.createCall(
        staffDepartmentId: contact.id,
        scholarshipId: scholarship.id,
      );
      if (profile != null) {
        try {
          await _forms.initFromProfile(callId, profile);
        } catch (_) {
          // 신청서 초기화가 실패해도 통화는 계속한다 (패널만 비어 있음)
        }
      }
    } catch (_) {
      _errorMessage = AppStrings(locale).callStartFailed;
    } finally {
      _isStarting = false;
      if (!_disposed) notifyListeners();
    }
    return callId;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
