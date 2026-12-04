// ===== [구조] staff_setup_screen.dart =====
// 역할: 담당자 이름·연락처와 담당 부서(contacts.json의 id)를 Form으로 받아 프로필을 저장한다(장면 00).
// 계층: View
// 누가 나를 쓰나: RoleSelectScreen (_RoleCard 담당자 onTap → Navigator.push<bool>)
// 내가 쓰는 것: ContactRepository(getAll, context.read), ProfileViewModel(save), LocaleProvider, UserProfile, Contact, AppStrings, AppTheme
// 관련 흐름: [흐름:가입 2] [흐름:가입 3] [흐름:가입 5]
// 수업 개념: [수업:3장 레이아웃] [수업:4장 상태관리] [수업:6장 비동기HTTP] [수업:7장 Provider MVVM]
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_strings.dart';
import '../app_theme.dart';
import '../models/contact.dart';
import '../models/user_profile.dart';
import '../repositories/contact_repository.dart';
import '../viewmodels/locale_provider.dart';
import '../viewmodels/profile_view_model.dart';

/// 장면 00: 담당자 이름·연락처 + 부서 선택
/// [구조] StatefulWidget: 부서 목록은 setState로, 프로필 저장은 ProfileViewModel로 처리한다.
/// 결과: 저장 성공 시 pop(context, true)
class StaffSetupScreen extends StatefulWidget {
  const StaffSetupScreen({super.key});

  @override
  State<StaffSetupScreen> createState() => _StaffSetupScreenState();
}

class _StaffSetupScreenState extends State<StaffSetupScreen> {
  // [입력검증] [수업:4장 상태관리] Form 키 + 이름·전화 TextEditingController
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();

  // [상태관리] setState로 바꾸는 화면 상태: 부서 목록, 선택한 부서 id, 로딩 여부, 오류 문구
  List<Contact> _contacts = [];
  String? _departmentId;
  bool _isLoadingContacts = true;
  String? _contactsError;

  /// [수업:4장 상태관리] initState: 화면이 처음 만들어질 때 부서 목록 로드 시작 ([흐름:가입 2])
  @override
  void initState() {
    super.initState();
    _loadContacts();
  }

  /// [수업:4장 상태관리] dispose: 컨트롤러 정리
  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  // 비동기 로드: try / mounted 확인 / catch / finally
  /// [비동기] [흐름:가입 2] 부서 드롭다운용 ContactRepository.getAll() (contacts.json)
  Future<void> _loadContacts() async {
    final strings = AppStrings(context.read<LocaleProvider>().locale);
    try {
      // [상태관리] Repository는 main의 MultiProvider에 등록된 것을 context.read로만 가져온다
      final contacts = await context.read<ContactRepository>().getAll();
      if (!mounted) return;
      // [상태관리] 성공: setState로 목록 반영 → 드롭다운 다시 그림
      setState(() => _contacts = contacts);
    } catch (_) {
      if (!mounted) return;
      // [비동기] 실패: 오류 문구 표시
      setState(() => _contactsError = strings.departmentLoadFailed);
    } finally {
      // [비동기] finally: 성공·실패 모두 로딩 해제 (mounted 확인 후 setState)
      if (mounted) setState(() => _isLoadingContacts = false);
    }
  }

  /// [흐름:가입 2] 담당자 제출: validate → UserProfile(role 'staff', departmentId) 생성 → ProfileViewModel.save
  /// 이전 단계: [흐름:가입 1] RoleSelectScreen _RoleCard onTap → 다음 단계: [흐름:가입 3] ProfileViewModel.save()
  Future<void> _submit() async {
    // [입력검증] 이름·전화·부서 validator를 모두 통과해야 저장
    if (!_formKey.currentState!.validate()) return;

    final locale = context.read<LocaleProvider>().locale;
    final profile = UserProfile(
      role: 'staff',
      name: _nameController.text.trim(),
      phone: _phoneController.text.trim(),
      email: '', // 담당자는 이메일을 받지 않는다 (기획서 장면 00)
      language: locale,
      departmentId: _departmentId,
    );

    // [비동기] [상태관리] [흐름:가입 3] await ProfileViewModel.save → 내부에서 ProfileRepository.save([흐름:가입 4])
    final saved = await context.read<ProfileViewModel>().save(profile, locale);
    // [비동기] await 뒤 mounted 확인
    if (!mounted) return;
    // 4주차: pop으로 결과 돌려주기. 홈 전환은 ProfileViewModel 상태로 이미 끝나 있다.
    // [화면이동] [흐름:가입 5] 성공 시 pop(context, true). 아래의 _StartScreen은 이미 StaffWaitingScreen으로 재빌드되어 있다
    if (saved) Navigator.pop(context, true);
  }

  /// [수업:3장 레이아웃] 위젯 트리: Scaffold(AppBar) > SafeArea > Form > ListView[이름·전화 TextFormField, 부서(로딩 바 / 오류 Text / DropdownButtonFormField), 저장 진행 바, 오류 Text, ElevatedButton]
  @override
  Widget build(BuildContext context) {
    final locale = context.watch<LocaleProvider>().locale;
    final strings = AppStrings(locale);
    // [상태관리] watch<ProfileViewModel>: 저장 중·오류 상태가 바뀌면 재빌드
    final vm = context.watch<ProfileViewModel>();

    // [입력검증] 공통 validator: 빈 값 금지
    String? required(String? value) {
      if (value == null || value.trim().isEmpty) return strings.validationRequired;
      return null;
    }

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(title: Text(strings.staffSetupTitle)),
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
                controller: _phoneController,
                decoration: InputDecoration(labelText: strings.fieldPhone),
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                validator: required,
              ),
              const SizedBox(height: 12),
              const SizedBox(height: 12),
              if (_isLoadingContacts)
                const LinearProgressIndicator()
              else if (_contactsError != null)
                Text(_contactsError!, style: const TextStyle(color: Colors.red))
              else
                // 4주차 Form의 입력 칸. 부서는 contacts.json의 id로 저장한다.
                DropdownButtonFormField<String>(
                  initialValue: _departmentId,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: strings.fieldStaffDepartment),
                  items: _contacts
                      .map((c) => DropdownMenuItem(
                            value: c.id,
                            child: Text(c.department.resolve(locale)),
                          ))
                      .toList(),
                  // [상태관리] 부서 선택 → setState로 _departmentId 저장
                  onChanged: (value) => setState(() => _departmentId = value),
                  // [입력검증] 부서 미선택 차단
                  validator: (value) => value == null ? strings.validationRequired : null,
                ),
              const SizedBox(height: 20),
              if (vm.isLoading) const LinearProgressIndicator(),
              if (vm.errorMessage != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(vm.errorMessage!, style: const TextStyle(color: Colors.red)),
                ),
              const SizedBox(height: 12),
              ElevatedButton(
                // [비동기] 저장 중이거나 부서 목록이 없으면 버튼 비활성화
                onPressed: vm.isLoading || _contacts.isEmpty ? null : _submit,
                child: Text(strings.saveAndStart),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
