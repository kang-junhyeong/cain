// ===== [구조] profile_repository.dart =====
// 역할: 익명 로그인을 보장하고, 실행할 때 정한 역할(CAIN_ROLE)의 '로그인 사용자 프로필'을 돌려준다.
//       [시연 고정] 시연용 고정 로그인 정보(실서비스에서는 학교 계정 로그인으로 교체). 가입·입력 화면 없이 코드에 고정한다. abstract 없이 구체 클래스 하나.
// 계층: Repository
// 누가 나를 쓰나: ProfileViewModel(main.dart의 ChangeNotifierProvider에서 생성), main.dart(Provider<ProfileRepository>.value 등록)
// 내가 쓰는 것: CloudCallService(Firebase Auth), UserProfile
// 관련 흐름: [흐름:앱시작 4]
// 수업 개념: [수업:7장 Provider MVVM] [수업:6장 비동기HTTP] [수업:10장 Firebase]

import '../models/user_profile.dart';
import '../services/cloud_call_service.dart';

/// [시연 고정] 시연용 고정 로그인 정보 (실서비스에서는 학교 계정 로그인으로 교체).
/// '로그인 사용자 프로필'로 쓰며, 통화 시작 순간 신청서 인적사항 6칸(이름·학번·학과·학년·연락처·이메일)에 그대로 들어간다
// [시험:Q26] 인적사항 6칸 값의 출처: kDemoStudent → load() → ProfileViewModel.profile → ScholarshipInquiryViewModel.startCall → FormRepository.initFromProfile(source: 'profile')
const kDemoStudent = UserProfile(
  role: 'student',
  name: 'Minh Tran',
  phone: '010-0000-0000',
  email: 'student@example.com',
  studentId: '2026000001',
  department: '컴퓨터공학부',
  grade: '2학년',
  nationality: 'Vietnam',
  language: 'en',
);

/// [시연 고정] 시연용 고정 로그인 정보 (실서비스에서는 학교 계정 로그인으로 교체). 담당자 프로필: departmentId로 이 부서에 걸려 온 통화만 받는다 (scholarships.json의 contactId와 같게)
const kDemoStaff = UserProfile(
  role: 'staff',
  name: '학생지원팀 담당자',
  phone: '041-000-0000',
  email: 'staff@example.com',
  language: 'ko',
  departmentId: 'contact_student_support',
);

/// [구조] [통신] 익명 로그인은 CloudCallService에 맡기고, 역할에 맞는 시연용 프로필을 돌려준다.
class ProfileRepository {
  final CloudCallService _service;
  final String role; // 'student' | 'staff' (main.dart의 kAppRole)

  ProfileRepository({required CloudCallService service, required this.role})
      : _service = service;

  /// 로그인되어 있으면 그 uid를, 아니면 익명 로그인 후 uid를 돌려준다.
  /// 10장 37쪽: 앱을 지우기 전까지 같은 uid가 유지된다.
  /// 통화방의 studentUid·staffUid와 보안 규칙(request.auth != null)에 쓰인다.
  Future<String> ensureSignedIn() async {
    final uid = _service.currentUid;
    if (uid != null) return uid;
    return await _service.signInAnonymously();
  }

  /// [흐름:앱시작 4] [비동기] 익명 로그인 → 역할에 맞는 시연용 프로필
  /// 이전 단계: ProfileViewModel.load() → 다음 단계: _StartScreen이 HomeScreen / StaffWaitingScreen 선택
  // [시험:Q26] 학생이면 kDemoStudent, 담당자면 kDemoStaff를 돌려준다 (역할은 main.dart의 kAppRole)
  Future<UserProfile> load() async {
    await ensureSignedIn();
    return role == 'staff' ? kDemoStaff : kDemoStudent;
  }
}
