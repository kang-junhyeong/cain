import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_strings.dart';
import '../app_theme.dart';
import '../models/user_profile.dart';
import '../viewmodels/locale_provider.dart';
import '../viewmodels/profile_view_model.dart';

/// 장면 00: 학생 가입 정보 입력
class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  // 4주차: Form + GlobalKey<FormState>
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _studentIdController = TextEditingController();
  final _majorController = TextEditingController();
  final _gradeController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _nationalityController = TextEditingController();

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

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final locale = context.read<LocaleProvider>().locale;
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

    final saved = await context.read<ProfileViewModel>().save(profile, locale);
    if (!mounted) return;
    // 4주차: pop으로 결과 돌려주기. 홈 전환은 ProfileViewModel 상태로 이미 끝나 있다.
    if (saved) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings(context.watch<LocaleProvider>().locale);
    final vm = context.watch<ProfileViewModel>();

    // 4주차: validator — 빈 값 금지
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
              if (vm.isLoading) const LinearProgressIndicator(),
              if (vm.errorMessage != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(vm.errorMessage!, style: const TextStyle(color: Colors.red)),
                ),
              const SizedBox(height: 12),
              ElevatedButton(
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
