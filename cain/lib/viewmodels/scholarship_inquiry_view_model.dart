// ===== [구조] scholarship_inquiry_view_model.dart =====
// 역할: 공지 URL로 장학금과 담당 부서를 찾고, 통화방을 만들어 통화를 요청한다.
// 계층: ViewModel
// 누가 나를 쓰나: scholarship_inquiry_screen.dart ScholarshipInquiryScreen(ChangeNotifierProvider create),
//   _InquiryBodyState(_lookup·_startCall에서 read, build에서 watch)
// 내가 쓰는 것: ScholarshipRepository(findByUrl), ContactRepository(getById), CallRepository(createCall), FormRepository(initFromProfile), Scholarship, Contact, UserProfile, AppStrings
// 관련 흐름: [흐름:장학금문의 2] [흐름:장학금문의 3] [흐름:장학금문의 4] [흐름:장학금문의 5]
// 수업 개념: [수업:6장 비동기HTTP] [수업:7장 Provider MVVM] [수업:10장 Firebase]
import 'package:flutter/foundation.dart';
import '../app_strings.dart';
import '../models/contact.dart';
import '../models/scholarship.dart';
import '../models/user_profile.dart';
import '../repositories/call_repository.dart';
import '../repositories/contact_repository.dart';
import '../repositories/form_repository.dart';
import '../repositories/scholarship_repository.dart';

/// [구조] [상태관리] ScholarshipInquiryScreen 수명 ViewModel
/// 장면 01: 공지 링크로 장학금·담당 부서를 찾고 통화를 요청한다.
/// 7장 ChangeNotifier: private 상태 + getter, notifyListeners, _disposed
class ScholarshipInquiryViewModel extends ChangeNotifier {
  // [수업:7장 Provider MVVM] Repository 4개를 생성자로 받는다 (abstract 타입, 화면이 context.read로 넘김)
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

  // [상태관리] private 상태 변수 묶음: 찾은 장학금, 담당 부서, 조회 중, 통화 시작 중, 오류 문구, dispose 여부
  Scholarship? _scholarship;
  Contact? _contact;
  bool _isLoading = false;
  bool _isStarting = false;
  String? _errorMessage;
  // [비동기] dispose 뒤 notifyListeners를 막는 플래그
  bool _disposed = false;

  // [상태관리] getter로만 공개: 찾은 장학금·담당 부서(_ResultCard), 조회 중·통화 시작 중(진행 바·버튼 비활성), 오류 문구
  Scholarship? get scholarship => _scholarship;
  Contact? get contact => _contact;
  bool get isLoading => _isLoading;
  bool get isStarting => _isStarting;
  String? get errorMessage => _errorMessage;

  /// [흐름:장학금문의 3] [비동기]
  /// 이전 단계: ScholarshipInquiryScreen 공지 URL 입력 → vm.lookup(url, locale) [흐름:장학금문의 2]
  /// 다음 단계: notifyListeners → _ResultCard 표시 → [통화 요청] startCall() [흐름:장학금문의 4]
  /// 1. findByUrl로 장학금 → 2. 기존 ContactRepository.getById로 담당 부서 (기획서 장면 01)
  /// [시험:Q08] lookup(url, locale) → ScholarshipRepository.findByUrl, ContactRepository.getById
  Future<void> lookup(String url, String locale) async {
    // [비동기] 중복 요청 차단 (조회 중·통화 시작 중·dispose)
    if (_isLoading || _isStarting || _disposed) return;
    // 이전 결과를 비우고 조회 시작
    _isLoading = true;
    _errorMessage = null;
    _scholarship = null;
    _contact = null;
    // [상태관리] 조회 시작 알림 → 로딩 표시
    notifyListeners();

    try {
      // [비동기] 데모 장학금 목록에서 공지 URL로 찾기
      final found = await _scholarships.findByUrl(url);
      // 없으면 오류 문구 (return해도 finally는 실행됨)
      if (found == null) {
        _errorMessage = AppStrings(locale).scholarshipNotFound;
        return;
      }
      _scholarship = found;
      // [비동기] 장학금의 contactId로 담당 부서(contacts.json) 찾기
      _contact = await _contacts.getById(found.contactId);
      if (_contact == null) {
        _errorMessage = AppStrings(locale).scholarshipNotFound;
      }
    } catch (_) {
      // [비동기] 실패: 찾지 못함 문구
      _errorMessage = AppStrings(locale).scholarshipNotFound;
    } finally {
      // [비동기] finally: 조회 중 해제
      _isLoading = false;
      // [상태관리] [흐름:장학금문의 3] _disposed가 아니면 notifyListeners → _ResultCard 재빌드
      if (!_disposed) notifyListeners();
    }
  }

  /// [흐름:장학금문의 4] [비동기] [통신]
  /// 이전 단계: _ResultCard [통화 요청] 버튼 (lookup 성공 뒤) [흐름:장학금문의 3]
  /// 다음 단계: callId를 받은 화면이 await Navigator.push<String>(CallScreen(callId, role: 'student')) [흐름:장학금문의 5]
  /// 3. calls.add(status 'calling', turn 'student') → 4. form/current.set(프로필). 성공하면 callId
  /// [시험:Q09][시험:Q26] startCall(locale, profile): CallRepository.createCall + FormRepository.initFromProfile → callId
  Future<String?> startCall(String locale, UserProfile? profile) async {
    final scholarship = _scholarship;
    final contact = _contact;
    // 조회 결과가 없으면 통화를 만들 수 없다.
    if (scholarship == null || contact == null) return null;
    // [비동기] 중복 요청 차단
    if (_isLoading || _isStarting || _disposed) return null;
    // [상태관리] 통화 시작 중으로 바꾼다 (버튼 비활성)
    _isStarting = true;
    _errorMessage = null;
    // [상태관리] 통화 시작 알림
    notifyListeners();

    String? callId;
    try {
      // [비동기] [통신] [흐름:장학금문의 4] calls 컬렉션에 통화방 추가(status 'calling', turn 'student') → 문서 id
      // [시험:Q09] CallRepository.createCall
      callId = await _calls.createCall(
        staffDepartmentId: contact.id,
        scholarshipId: scholarship.id,
        // 현재 선택 언어를 저장해 담당자 기기에서도 같은 번역 방향을 사용한다.
        studentLang: locale,
      );
      // [흐름:장학금문의 4] 프로필로 신청서(form/current) 칸을 미리 채운다.
      if (profile != null) {
        try {
          // [비동기] [통신] 신청서 초기화 대기 (실패는 무시)
          // [시험:Q09][시험:Q26] FormRepository.initFromProfile(callId, profile): 인적사항 6칸(source 'profile', 값은 kDemoStudent)
          await _forms.initFromProfile(callId, profile);
        } catch (_) {
          // 신청서 초기화가 실패해도 통화는 계속한다 (패널만 비어 있음)
        }
      }
    } catch (_) {
      // [비동기] 실패: 통화 시작 실패 문구, callId는 null로 남는다.
      _errorMessage = AppStrings(locale).callStartFailed;
    } finally {
      // [비동기] finally: 통화 시작 중 해제
      _isStarting = false;
      // [상태관리] _disposed가 아니면 notifyListeners
      if (!_disposed) notifyListeners();
    }
    // [흐름:장학금문의 5] [화면이동] 성공하면 callId → 화면이 CallScreen 생성자로 전달
    return callId;
  }

  @override
  void dispose() {
    // [수업:4장 상태관리] dispose: 이후 notifyListeners 차단
    _disposed = true;
    super.dispose();
  }
}
