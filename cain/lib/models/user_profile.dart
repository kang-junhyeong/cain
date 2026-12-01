/// 가입 정보 (학생·담당자 공통). Firestore users/{uid} 문서 1개에 해당한다.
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

  // 2주차: factory fromJson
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
