// ===== [구조] user_profile.dart =====
// 역할: 가입 정보(학생·담당자 공통) 모델. Firestore users/{uid} 문서 1개
// 계층: Model
// 누가 나를 쓰나: ProfileRepository, ProfileViewModel, SignUpScreen, StaffSetupScreen, ScholarshipInquiryViewModel, FormRepository·DemoFormRepository.initFromProfile()
// 내가 쓰는 것: 없음 (순수 Dart)
// 관련 흐름: [흐름:앱시작 5] [흐름:가입 2] [흐름:가입 4] [흐름:장학금문의 4]
// 수업 개념: [수업:2장 Dart]
/// 가입 정보 (학생·담당자 공통). Firestore users/{uid} 문서 1개에 해당한다.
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

  // [흐름:가입 2] _SignUpScreenState._submit() / _StaffSetupScreenState._submit()이 validate 뒤 이 생성자로 만든다 → 다음 단계: ProfileViewModel.save() [흐름:가입 3]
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

  // 2주차: factory fromJson
  // [통신] [수업:2장 Dart] [흐름:앱시작 5] 이전 단계: CloudCallService.getUserDoc(uid) → ProfileRepository.load()에서 fromJson → 다음 단계: [흐름:앱시작 6] ProfileViewModel → _StartScreen 분기
  // null 처리: 키가 빠진 문서여도 멈추지 않게 `as String? ?? ''`, role 기본값 'student'
  factory UserProfile.fromJson(Map<String, dynamic> json) {
    return UserProfile(
      role: json['role'] as String? ?? 'student',
      name: json['name'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      email: json['email'] as String? ?? '',
      studentId: json['studentId'] as String?,
      department: json['department'] as String?,
      grade: json['grade'] as String?,
      nationality: json['nationality'] as String?,
      language: json['language'] as String?,
      departmentId: json['departmentId'] as String?,
    );
  }

  // 10장 30쪽: set()에 넘길 Map. 값이 없는 칸은 문서에 넣지 않는다.
  // [통신] [수업:2장 Dart] [흐름:가입 4] 이전 단계: ProfileRepository.save() → toJson() → 다음 단계: CloudCallService.setUserDoc(uid, data). 컬렉션 if로 null 칸은 문서에서 뺀다
  Map<String, dynamic> toJson() {
    return {
      'role': role,
      'name': name,
      'phone': phone,
      'email': email,
      if (studentId != null) 'studentId': studentId,
      if (department != null) 'department': department,
      if (grade != null) 'grade': grade,
      if (nationality != null) 'nationality': nationality,
      if (language != null) 'language': language,
      if (departmentId != null) 'departmentId': departmentId,
    };
  }
}
