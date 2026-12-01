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
class StaffSetupScreen extends StatefulWidget {
  const StaffSetupScreen({super.key});

  @override
  State<StaffSetupScreen> createState() => _StaffSetupScreenState();
}

class _StaffSetupScreenState extends State<StaffSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();

  List<Contact> _contacts = [];
  String? _departmentId;
  bool _isLoadingContacts = true;
  String? _contactsError;

  @override
  void initState() {
    super.initState();
    _loadContacts();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  // 비동기 로드: try / mounted 확인 / catch / finally
  Future<void> _loadContacts() async {
    final strings = AppStrings(context.read<LocaleProvider>().locale);
    try {
      final contacts = await context.read<ContactRepository>().getAll();
      if (!mounted) return;
      setState(() => _contacts = contacts);
    } catch (_) {
      if (!mounted) return;
      setState(() => _contactsError = strings.departmentLoadFailed);
    } finally {
      if (mounted) setState(() => _isLoadingContacts = false);
    }
  }

  Future<void> _submit() async {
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

    final saved = await context.read<ProfileViewModel>().save(profile, locale);
    if (!mounted) return;
    // 4주차: pop으로 결과 돌려주기. 홈 전환은 ProfileViewModel 상태로 이미 끝나 있다.
    if (saved) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final locale = context.watch<LocaleProvider>().locale;
    final strings = AppStrings(locale);
    final vm = context.watch<ProfileViewModel>();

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
                  onChanged: (value) => setState(() => _departmentId = value),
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
