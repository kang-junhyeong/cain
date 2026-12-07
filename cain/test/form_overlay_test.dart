// [흐름:요구사항분석 5] 원본 양식 오버레이: 좌표 변환·대응표(form_map.json) 해석·출력과 같은 값 규칙 시험
import 'dart:convert';
import 'dart:io';
import 'package:cain/models/form_template.dart';
import 'package:cain/services/form_fill_service.dart';
import 'package:cain/widgets/form_overlay_view.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('pt 좌표를 화면 너비 비율로 바꾼다', () {
    final r = overlayRect([145, 106, 108, 25], pageWidth: 595, viewWidth: 297.5);
    expect(r.left, closeTo(72.5, 1e-9));
    expect(r.top, closeTo(53, 1e-9));
    expect(r.width, closeTo(54, 1e-9));
    expect(r.height, closeTo(12.5, 1e-9));
    // 화면 너비 = 페이지 너비면 그대로
    final same = overlayRect([1, 2, 3, 4], pageWidth: 595, viewWidth: 595);
    expect([same.left, same.top, same.width, same.height], [1, 2, 3, 4]);
  });

  test('form_map.json: 페이지 크기·영어 라벨·추가 정보 키', () {
    final json = jsonDecode(File('assets/forms/form_map.json').readAsStringSync()) as Map<String, dynamic>;
    final t = FormTemplate.fromJson(json);
    expect(t.pageWidth, 595);
    expect(t.pageHeight, 841);
    final name = t.fields.firstWhere((f) => f.key == 'name');
    expect(name.labelKo, '성명');
    expect(name.labelEn, 'Name');
    expect(name.labelRect, isNotNull);
    // 원본에 칸이 없는 정보는 추가 정보로만 (좌표 없음 → 출력 안 됨)
    expect(t.extraKeys, containsAll(['grade', 'email', 'documents', 'deadline']));
    for (final key in t.extraKeys) {
      expect(t.fields.any((f) => f.key == key), isFalse, reason: key);
    }
  });

  test('오버레이 값 규칙 = 출력(FormFillService.valueOf) 규칙', () {
    final json = jsonDecode(File('assets/forms/form_map.json').readAsStringSync()) as Map<String, dynamic>;
    final t = FormTemplate.fromJson(json);
    final phone = t.fields.where((f) => f.key == 'phone').toList();
    final values = {'phone': '010-1234-5678'};
    expect(phone.map((f) => FormFillService.valueOf(f.spec, values)), ['010', '1234', '5678']);
    final year = t.fields.firstWhere((f) => f.key == 'applyYear');
    expect(FormFillService.valueOf(year.spec, const {}), '2026');
  });

  test('영어 안내 라벨 위치: 겹치던 곳만 위·왼쪽으로, 값 칸 좌표는 그대로 (PDF 출력과 무관)', () {
    final raw = jsonDecode(File('assets/forms/form_map.json').readAsStringSync()) as Map<String, dynamic>;
    final fields = [for (final f in raw['fields'] as List) TemplateField.fromJson(f as Map<String, dynamic>)];
    String at(String key) => fields.firstWhere((f) => f.key == key && f.labelEn != null).labelAt;
    expect(at('reason'), 'above'); // 아래에 원본 '(간략 기재)'
    expect(at('applySemester'), 'above'); // 아래에 작성일 '2026', 옆에 'Academic year'
    expect(at('phone'), 'left'); // 아래에 다음 줄 '소속'
    expect(at('applyYear'), 'below');
    expect(at('department'), 'below');
    expect(fields.firstWhere((f) => f.key == 'reason').rect, [104, 232, 456, 66]);
  });
}
