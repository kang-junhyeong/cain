// ===== [구조] form_edit_screen.dart =====
// 역할: 신청서 칸 값을 Form으로 고치고, 바뀐 칸만 Map으로 돌려주는 수정 화면(장면 07 [내용 수정]).
// 계층: View
// 누가 나를 쓰나: FormReviewScreen _FormReviewScreenState._edit() (Navigator.push<Map<String, String>>)
// 내가 쓰는 것: ApplicationForm(kFormFieldKeys), kStudentLang(영어 고정), AppStrings, AppTheme
// 관련 흐름: [흐름:신청서작성 7]
// 수업 개념: [수업:2장 Dart] [수업:3장 레이아웃] [수업:4장 상태관리]
import 'package:flutter/material.dart';
import '../app_strings.dart';
import '../app_theme.dart';
import '../models/application_form.dart';

/// 장면 07 [내용 수정]: 현재 값을 생성자로 받아 Form으로 고치고, 바뀐 값만 pop으로 돌려준다
/// (4주차 데이터 왕복: Navigator.push<Map<String, String>> + 생성자 전달 + pop<T>)
/// [흐름:신청서작성 7] [화면이동] 생성자로 values(현재 칸 값 Map)를 받는다 → 결과: pop<Map<String, String>>(바뀐 칸)
/// [시험:Q13] ViewModel 없이 StatefulWidget + setState만 쓰는 화면 ③ (입력만 받는 화면)
class FormEditScreen extends StatefulWidget {
  final Map<String, String> values;

  const FormEditScreen({super.key, required this.values});

  @override
  State<FormEditScreen> createState() => _FormEditScreenState();
}

class _FormEditScreenState extends State<FormEditScreen> {
  // [입력검증] 일반 칸 100자, 신청 사유 500자 제한
  static const _maxLength = 100;
  static const _maxReasonLength = 500;

  // [입력검증] [수업:4장 상태관리] Form 키 + 칸마다 TextEditingController
  // [수업:2장 Dart] late: widget.values를 쓰려고 처음 쓸 때 만든다. Map 리터럴 안의 컬렉션 for
  final _formKey = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _ctrls = {
    for (final key in kFormFieldKeys) key: TextEditingController(text: widget.values[key] ?? ''),
  };

  /// [수업:4장 상태관리] dispose: 컨트롤러 모두 정리
  @override
  void dispose() {
    for (final c in _ctrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  /// [흐름:신청서작성 7] [저장]: validate → 원래 값과 다른 칸만 changed에 담아 pop<Map>으로 돌려준다
  /// [시험:Q11] _FormEditScreenState._save(): validate 후 Navigator.pop<Map<String, String>>(context, changed)
  void _save() {
    // 4주차 Form + validator
    // [시험:Q11][시험:Q36] _formKey.currentState!.validate(): 칸마다 validator를 실행해 하나라도 문구를 돌려주면 저장하지 않는다
    if (!_formKey.currentState!.validate()) return;
    final changed = <String, String>{};
    _ctrls.forEach((key, ctrl) {
      final value = ctrl.text.trim();
      if (value != (widget.values[key] ?? '')) changed[key] = value;
    });
    // [화면이동] [수업:4장 상태관리] pop<T> 결과 반환 → _FormReviewScreenState._edit()의 await가 changed를 받는다
    // [시험:Q11] 바뀐 칸만 담은 changed를 pop<T>로 돌려준다
    Navigator.pop<Map<String, String>>(context, changed);
  }

  /// [수업:3장 레이아웃] 위젯 트리: Scaffold(AppBar) > Form > ListView[칸마다 Padding(TextFormField), [저장] FilledButton]
  @override
  Widget build(BuildContext context) {
    const strings = AppStrings(kStudentLang);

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
                  // [입력검증] 신청 사유는 빈 값 금지, 길이 제한 초과 차단
                  // [시험:Q36] validator ③: 신청 사유(reason)는 빈 값 금지(validationRequired), 길이는 사유 500자·나머지 칸 100자 초과 차단(extraInfoTooLong)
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
