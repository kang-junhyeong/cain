// ===== [구조] staff_waiting_view_model.dart =====
// 역할: 담당자 부서로 들어오는 통화 요청 목록을 실시간으로 받고, [받기] 처리를 맡는다.
// 계층: ViewModel
// 누가 나를 쓰나: staff_waiting_screen.dart StaffWaitingScreen(ChangeNotifierProvider create: ..start(kAppLang)),
//   _WaitingBody(build에서 watch, _accept에서 read().accept(request.id, locale))
// 내가 쓰는 것: CallRepository(watchIncoming, accept, currentUid), ContactRepository(getById), CallRoom, Contact, AppStrings
// 관련 흐름: [흐름:통역통화 1] [흐름:통역통화 2]
// 수업 개념: [수업:6장 비동기HTTP] [수업:7장 Provider MVVM] [수업:8장 실시간통신] [수업:10장 Firebase]
import 'dart:async';
import 'package:flutter/foundation.dart';
import '../app_strings.dart';
import '../models/call_room.dart';
import '../models/contact.dart';
import '../repositories/call_repository.dart';
import '../repositories/contact_repository.dart';

/// [구조] [상태관리] StaffWaitingScreen 수명 ViewModel
/// 장면 02: 담당자 부서로 들어오는 통화 요청을 실시간으로 받고 [받기]를 처리한다.
class StaffWaitingViewModel extends ChangeNotifier {
  // [수업:7장 Provider MVVM] Repository들은 생성자로 받는다 (화면이 context.read로 꺼내 넘김)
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

  // [상태관리] private 상태 변수 묶음: 요청 목록, 부서 정보, 받기 처리 중, 오류 문구, dispose 여부
  List<CallRoom> _requests = [];
  Contact? _department;
  bool _isAccepting = false;
  String? _errorMessage;
  // [비동기] dispose 뒤 notifyListeners를 막는 플래그
  bool _disposed = false;
  // [비동기] [수업:8장 실시간통신] 요청 목록 Stream 구독. dispose에서 cancel한다.
  StreamSubscription<List<CallRoom>>? _sub;

  // [상태관리] getter로만 공개: 요청 목록(요청 카드), 부서 정보(AppBar 아래 부서명), 받기 처리 중, 오류 문구
  List<CallRoom> get requests => List.unmodifiable(_requests);
  Contact? get department => _department;
  bool get isAccepting => _isAccepting;
  String? get errorMessage => _errorMessage;

  /// [흐름:통역통화 1] [비동기] [통신] 부서로 온 'calling' 요청을 실시간 구독하고, 부서 이름을 읽는다.
  /// 이전 단계: _StartScreen 분기 → StaffWaitingScreen의 ChangeNotifierProvider(create: ..start) [흐름:앱시작 5]
  /// 다음 단계: listen 콜백 → _requests → notifyListeners → 요청 카드 표시 → [받기] accept() [흐름:통역통화 2]
  /// [수업:8장 실시간통신] Stream.listen + StreamSubscription
  /// 10장 32쪽: snapshots → listen으로 요청 목록을 계속 받는다
  /// [시험:Q10] start(locale): CallRepository.watchIncoming(departmentId)를 listen → _requests
  Future<void> start(String locale) async {
    // [비동기] 다시 start될 때 이전 구독을 먼저 끊는다.
    _sub?.cancel();
    // [통신] [수업:8장 실시간통신] CallRepository.watchIncoming(where + snapshots) → listen
    // [시험:Q10] 부서로 온 'calling' 요청 실시간 구독
    _sub = _calls.watchIncoming(_departmentId).listen(
      (list) {
        // [비동기] dispose된 뒤 도착한 데이터는 무시
        if (_disposed) return;
        // [흐름:통역통화 1] 새 요청 목록으로 교체
        _requests = list;
        // [상태관리] notifyListeners → 요청 목록 재빌드
        notifyListeners();
      },
      // [비동기] 스트림 오류 → 오류 문구 표시
      onError: (Object _) {
        if (_disposed) return;
        _errorMessage = AppStrings(locale).incomingLoadFailed;
        // [상태관리] 오류 알림
        notifyListeners();
      },
    );
    // [비동기] 부서 정보는 구독과 별개로 한 번 읽는다.
    try {
      // [비동기] contacts.json에서 부서를 기다려 읽은 뒤 dispose 여부 확인
      final department = await _contacts.getById(_departmentId);
      if (_disposed) return;
      _department = department;
      // [상태관리] 부서 이름 표시 알림
      notifyListeners();
    } catch (_) {
      // 부서 이름은 표시용이라 실패해도 대기는 계속한다
    }
  }

  /// [흐름:통역통화 2] [비동기] [통신] [받기] 버튼 → CallRepository.accept(status 'talking', staffUid)
  /// 이전 단계: start()의 요청 목록 표시 [흐름:통역통화 1]
  /// 다음 단계: true를 받은 StaffWaitingScreen이 Navigator.push(CallScreen(callId, role: 'staff')) → CallViewModel.start() [흐름:통역통화 3]
  /// [받기]: status 'talking', staffUid 저장. 성공하면 true
  /// [시험:Q10] accept(callId, locale): _WaitingBody._accept가 호출 → CallRepository.accept(callId, uid) → true면 CallScreen(role: 'staff')
  Future<bool> accept(String callId, String locale) async {
    // [비동기] 중복 받기 차단
    if (_isAccepting || _disposed) return false;
    // 익명 로그인 uid가 없으면 받을 수 없다.
    final uid = _calls.currentUid;
    if (uid == null) {
      _errorMessage = AppStrings(locale).acceptFailed;
      // [상태관리] 오류 알림
      notifyListeners();
      return false;
    }
    // [상태관리] 받기 처리 중으로 바꾼다 (버튼 비활성)
    _isAccepting = true;
    _errorMessage = null;
    // [상태관리] 받기 시작 알림
    notifyListeners();

    var accepted = false;
    try {
      // [비동기] [통신] Firestore 통화 문서 갱신을 기다린다.
      // [시험:Q10] CallRepository.accept: 트랜잭션으로 status 'talking' + staffUid 저장
      await _calls.accept(callId, uid);
      accepted = true;
    } catch (_) {
      // [비동기] 실패: 받기 실패 문구
      _errorMessage = AppStrings(locale).acceptFailed;
    } finally {
      // [비동기] finally: 받기 처리 중 해제
      _isAccepting = false;
      // [상태관리] _disposed가 아니면 notifyListeners
      if (!_disposed) notifyListeners();
    }
    // [화면이동] 화면은 true일 때만 CallScreen으로 이동
    return accepted;
  }

  @override
  void dispose() {
    // [수업:4장 상태관리] dispose: 플래그를 세우고
    _disposed = true;
    // [비동기] [수업:8장 실시간통신] Stream 구독 해제 (화면을 나가면 실시간 수신 중단)
    _sub?.cancel();
    super.dispose();
  }
}
