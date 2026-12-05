// ===== [구조] user_profile.dart =====
// 역할: 사용자 정보(학생·담당자 공통) 모델. [시연 고정] ProfileRepository의 kDemoStudent·kDemoStaff 상수로 만든다
// 계층: Model
// 누가 나를 쓰나: ProfileRepository, ProfileViewModel, main.dart(_StartScreen 분기), ScholarshipInquiryViewModel, FormRepository·DemoFormRepository.initFromProfile()
// 내가 쓰는 것: 없음 (순수 Dart)
// 관련 흐름: [흐름:앱시작 4] [흐름:장학금문의 4]
// 수업 개념: [수업:2장 Dart]
/// 사용자 정보 (학생·담당자 공통).
/// [수업:2장 Dart] 공통 필드는 String, 학생/담당자 전용 필드는 반대쪽에서 비어 있어 String?
class UserProfile {
  final String role; // 'student' | 'staff'
  final String name;
  final String phone;
  final String email;

  // 학생만
  final String? studentId;
  final String? department;
  final String? grade;
  final String? nationality;
  final String? language;

  // 담당자만: contacts.json의 id
  final String? departmentId;

  const UserProfile({
    required this.role,
    required this.name,
    required this.phone,
    required this.email,
    this.studentId,
    this.department,
    this.grade,
    this.nationality,
    this.language,
    this.departmentId,
  });
}
