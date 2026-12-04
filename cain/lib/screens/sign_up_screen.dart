// ===== [구조] sign_up_screen.dart =====
// 역할: 학생 가입 정보(이름·학번·전공·학년·전화·이메일·국적)를 Form으로 받아 프로필을 저장한다(장면 00).
// 계층: View
// 누가 나를 쓰나: RoleSelectScreen (_RoleCard 학생 onTap → Navigator.push<bool>)
// 내가 쓰는 것: ProfileViewModel(save, isLoading, errorMessage), LocaleProvider, UserProfile, AppStrings, AppTheme
// 관련 흐름: [흐름:가입 2] [흐름:가입 3] [흐름:가입 5]
// 수업 개념: [수업:2장 Dart] [수업:3장 레이아웃] [수업:4장 상태관리] [수업:7장 Provider MVVM]
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_strings.dart';
import '../app_theme.dart';
import '../models/user_profile.dart';
import '../viewmodels/locale_provider.dart';
import '../viewmodels/profile_view_model.dart';

/// 장면 00: 학생 가입 정보 입력
/// [구조] StatefulWidget: Form 키와 TextEditingController 7개를 State에 보관한다.
/// 결과: 저장 성공 시 pop(context, true)
class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  // 4주차: Form + GlobalKey<FormState>
  // [입력검증] [수업:4장 상태관리] _formKey로 Form 전체 validate() 호출, 입력 칸마다 TextEditingController
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _studentIdController = TextEditingController();
  final _majorController = TextEditingController();
  final _gradeController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _nationalityController = TextEditingController();

  /// [수업:4장 상태관리] State 생명주기 dispose: 컨트롤러 7개를 정리해 메모리 누수를 막는다
  @override
  void dispose() {
    _nameController.dispose();
    _studentIdController.dispose();
    _majorController.dispose();
    _gradeController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _nationalityController.dispose();
    super.dispose();
  }

  /// [흐름:가입 2] 학생 가입 제출: validate → UserProfile(role 'student') 생성 → ProfileViewModel.save
  /// 이전 단계: [흐름:가입 1] RoleSelectScreen _RoleCard onTap → 다음 단계: [흐름:가입 3] ProfileViewModel.save()
  Future<void> _submit() async {
    // [입력검증] 하나라도 validator가 문구를 돌려주면 저장하지 않는다
    if (!_formKey.currentState!.validate()) return;

    // [상태관리] 이벤트 함수 안에서는 watch가 아니라 read로 한 번만 읽는다
    final locale = context.read<LocaleProvider>().locale;
    // [수업:2장 Dart] 명명된 매개변수로 모델 생성. 입력값은 trim()
    final profile = UserProfile(
      role: 'student',
      name: _nameController.text.trim(),
      phone: _phoneController.text.trim(),
      email: _emailController.text.trim(),
      studentId: _studentIdController.text.trim(),
      department: _majorController.text.trim(),
      grade: _gradeController.text.trim(),
      nationality: _nationalityController.text.trim(),
      language: locale,
    );

    // [비동기] [상태관리] [흐름:가입 3] await ProfileViewModel.save → 내부에서 ProfileRepository.save([흐름:가입 4]). 성공 여부 bool 반환
    final saved = await context.read<ProfileViewModel>().save(profile, locale);
    // [비동기] await 뒤 화면이 이미 닫혔으면 context를 쓰지 않는다
    if (!mounted) return;
    // 4주차: pop으로 결과 돌려주기. 홈 전환은 ProfileViewModel 상태로 이미 끝나 있다.
    // [화면이동] [흐름:가입 5] 성공 시 pop(context, true). 아래의 _StartScreen은 이미 HomeScreen으로 재빌드되어 있다
    if (saved) Navigator.pop(context, true);
  }

  /// [수업:3장 레이아웃] 위젯 트리: Scaffold(AppBar) > SafeArea > Form > ListView[TextFormField x7, LinearProgressIndicator(저장 중), 오류 Text, ElevatedButton(저장)]
  @override
  Widget build(BuildContext context) {
    final strings = AppStrings(context.watch<LocaleProvider>().locale);
    // [상태관리] watch<ProfileViewModel>: isLoading·errorMessage가 바뀌면 재빌드 (앱 전체 ViewModel, main.dart에서 등록)
    final vm = context.watch<ProfileViewModel>();

    // 4주차: validator — 빈 값 금지
    // [입력검증] 공통 validator: null이면 통과, 문자열을 돌려주면 칸 아래 오류 문구로 표시
    String? required(String? value) {
      if (value == null || value.trim().isEmpty) return strings.validationRequired;
      return null;
    }

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(title: Text(strings.signUpTitle)),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              TextFormField(
                controller: _nameController,
                decoration: InputDecoration(labelText: strings.fieldName),
                textInputAction: TextInputAction.next,
                validator: required,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _studentIdController,
                decoration: InputDecoration(labelText: strings.fieldStudentId),
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                // 4주차: validator — 학번은 숫자 10자리
                // [입력검증] RegExp로 숫자 10자리인지 확인
                validator: (value) {
                  final text = value?.trim() ?? '';
                  if (text.isEmpty) return strings.validationRequired;
                  if (!RegExp(r'^\d{10}$').hasMatch(text)) return strings.validationStudentId;
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _majorController,
                decoration: InputDecoration(labelText: strings.fieldMajor),
                textInputAction: TextInputAction.next,
                validator: required,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _gradeController,
                decoration: InputDecoration(labelText: strings.fieldGrade),
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                validator: required,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phoneController,
                decoration: InputDecoration(labelText: strings.fieldPhone),
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                validator: required,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _emailController,
                decoration: InputDecoration(labelText: strings.fieldEmail),
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                // 4주차: validator — 이메일은 '@' 포함
                // [입력검증] '@' 포함 여부만 확인
                validator: (value) {
                  final text = value?.trim() ?? '';
                  if (text.isEmpty) return strings.validationRequired;
                  if (!text.contains('@')) return strings.validationEmail;
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nationalityController,
                decoration: InputDecoration(labelText: strings.fieldNationality),
                textInputAction: TextInputAction.done,
                validator: required,
              ),
              const SizedBox(height: 20),
              // [비동기] 저장 중 로딩 표시, 실패하면 vm.errorMessage 문구 표시
              if (vm.isLoading) const LinearProgressIndicator(),
              if (vm.errorMessage != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(vm.errorMessage!, style: const TextStyle(color: Colors.red)),
                ),
              const SizedBox(height: 12),
              ElevatedButton(
                // [비동기] 저장 중에는 onPressed null로 버튼 비활성화 → 중복 제출 차단
                onPressed: vm.isLoading ? null : _submit,
                child: Text(strings.saveAndStart),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
