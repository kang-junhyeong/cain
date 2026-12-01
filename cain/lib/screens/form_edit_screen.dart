import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_strings.dart';
import '../app_theme.dart';
import '../models/application_form.dart';
import '../viewmodels/locale_provider.dart';

/// 장면 07 [내용 수정]: 현재 값을 생성자로 받아 Form으로 고치고, 바뀐 값만 pop으로 돌려준다
/// (4주차 데이터 왕복: Navigator.push<Map<String, String>> + 생성자 전달 + pop<T>)
class FormEditScreen extends StatefulWidget {
  final Map<String, String> values;

  const FormEditScreen({super.key, required this.values});

  @override
  State<FormEditScreen> createState() => _FormEditScreenState();
}

class _FormEditScreenState extends State<FormEditScreen> {
  static const _maxLength = 100;
  static const _maxReasonLength = 500;

  final _formKey = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _ctrls = {
    for (final key in kFormFieldKeys) key: TextEditingController(text: widget.values[key] ?? ''),
  };

  @override
  void dispose() {
    for (final c in _ctrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    // 4주차 Form + validator
    if (!_formKey.currentState!.validate()) return;
    final changed = <String, String>{};
    _ctrls.forEach((key, ctrl) {
      final value = ctrl.text.trim();
      if (value != (widget.values[key] ?? '')) changed[key] = value;
    });
    Navigator.pop<Map<String, String>>(context, changed);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings(context.watch<LocaleProvider>().locale);

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(title: Text(strings.editTitle)),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            for (final key in kFormFieldKeys)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: TextFormField(
                  controller: _ctrls[key],
                  maxLines: key == 'reason' ? 6 : 1,
                  decoration: InputDecoration(labelText: strings.formFieldLabel(key)),
                  validator: (value) {
                    final text = (value ?? '').trim();
                    // 신청 사유는 비울 수 없다 (장면 06에서 학생이 확인한 칸)
                    if (key == 'reason' && text.isEmpty) return strings.validationRequired;
                    final max = key == 'reason' ? _maxReasonLength : _maxLength;
                    if (text.length > max) return strings.extraInfoTooLong(max);
                    return null;
                  },
                ),
              ),
            FilledButton(onPressed: _save, child: Text(strings.saveEdit)),
          ],
        ),
      ),
    );
  }
}
