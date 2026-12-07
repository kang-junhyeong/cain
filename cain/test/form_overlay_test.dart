// ===== [구조] form_overlay_test.dart =====
// 역할: 원본 양식 오버레이의 좌표 계산(overlayRect: pt × 화면 너비/페이지 너비), form_map.json 해석(FormTemplate·extraKeys),
//       오버레이 값 = PDF 출력 값(FormFillService.valueOf), 영어 안내 라벨 위치(labelAt)를 확인한다.
// [흐름:요구사항분석 5] 원본 양식 오버레이: 좌표 변환·대응표(form_map.json) 해석·출력과 같은 값 규칙 시험
// 계층: 테스트 (위젯 파일의 순수 함수·모델 단위 테스트)
// 누가 나를 쓰나: flutter test test/form_overlay_test.dart
// 내가 쓰는 것: overlayRect(widgets/form_overlay_view.dart), FormTemplate·TemplateField(models/form_template.dart), FormFillService.valueOf, assets/forms/form_map.json
// 관련 흐름: [흐름:요구사항분석 5]
// 관련 시험 문제: [시험:Q34] (form_map.json 좌표)
// 수업 개념: [수업:3장 레이아웃] (Rect 좌표) [수업:6장 비동기HTTP] (jsonDecode → fromJson) [강의 밖] (flutter_test)
import 'dart:convert';
import 'dart:io';
import 'package:cain/models/form_template.dart';
import 'package:cain/services/form_fill_service.dart';
import 'package:cain/widgets/form_overlay_view.dart';
import 'package:flutter_test/flutter_test.dart';

// 시험 목록: 좌표 1개, 대응표 2개, 라벨 위치 1개
void main() {
  // overlayRect: 화면 너비가 페이지의 절반이면 모든 값이 절반, 같으면 그대로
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

  // FormTemplate.fromJson: 페이지 크기, 칸 라벨(한국어·영어), extraKeys(원본에 칸이 없는 추가 정보)는 fields에 없음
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

  // 전화번호처럼 칸이 여러 개면 valueOf의 part로 나눈 조각, applyYear는 고정 값 2026
  test('오버레이 값 규칙 = 출력(FormFillService.valueOf) 규칙', () {
    final json = jsonDecode(File('assets/forms/form_map.json').readAsStringSync()) as Map<String, dynamic>;
    final t = FormTemplate.fromJson(json);
    final phone = t.fields.where((f) => f.key == 'phone').toList();
    final values = {'phone': '010-1234-5678'};
    expect(phone.map((f) => FormFillService.valueOf(f.spec, values)), ['010', '1234', '5678']);
    final year = t.fields.firstWhere((f) => f.key == 'applyYear');
    expect(FormFillService.valueOf(year.spec, const {}), '2026');
  });

  // labelAt: 기본 below, 원본 글자와 겹치는 칸은 above·left. 신청 사유 칸 rect 확인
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
