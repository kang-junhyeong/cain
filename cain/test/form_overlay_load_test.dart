// ===== [구조] form_overlay_load_test.dart =====
// 역할: 통화 화면 원본 양식 오버레이의 이미지 준비를 확인한다. 양식 파일명·대응표 source, 1쪽 렌더링을 한 번만 하는 캐시,
//       실패하면 캐시하지 않고 다시 시도, 렌더링 실패 화면은 오류 문장 대신 칸 목록 카드.
// [흐름:요구사항분석 5] 원본 양식 오버레이 로딩 시험 (12/07 폰 오류: pdfx openAsset "File not found")
// - 원본 PDF는 rootBundle bytes로 읽어 렌더러(openData)에 넘긴다 (에셋 경로를 렌더러에 넘기지 않는다)
// - 렌더링은 한 번만 (캐시), 실패하면 화면에 오류 문장 대신 칸 목록 카드
// 계층: 테스트 (Repository 테스트 + 위젯 테스트)
// 누가 나를 쓰나: flutter test test/form_overlay_load_test.dart
// 내가 쓰는 것: DemoFormRepository.loadPageImage, FormFillService(renderer 주입), FormOverlayView(widgets/form_overlay_view.dart),
//               AppStrings.overlayImageFailed, Provider<FormRepository>.value, test/support/mem_cloud.dart(MemCloud)
// 관련 흐름: [흐름:요구사항분석 5]
// 관련 시험 문제: [시험:Q27] (서류가 공개되면 _FormArea가 FormOverlayView를 그린다)
// 수업 개념: [수업:7장 Provider MVVM] (Provider.value로 Repository 공유) [수업:6장 비동기HTTP] (Future·실패 처리) [강의 밖] (flutter_test, pdfx 렌더러 자리)
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:cain/app_strings.dart';
import 'package:cain/models/application_form.dart';
import 'package:cain/repositories/demo_form_repository.dart';
import 'package:cain/repositories/form_repository.dart';
import 'package:cain/services/form_fill_service.dart';
import 'package:cain/widgets/form_overlay_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'support/mem_cloud.dart';

// 1x1 투명 PNG (가짜 렌더 결과)
final _png = Uint8List.fromList(base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII='));

// 시험용 신청서: 프로필에서 가져온 이름·학번 2칸
const _form = ApplicationForm(status: 'filling', fields: {
  'name': FormFieldValue(label: '이름', value: 'Minh Tran', source: 'profile'),
  'studentId': FormFieldValue(label: '학번', value: '2026000001', source: 'profile'),
});

// 시험 목록: 파일명 1개, 렌더링 캐시 2개, 실패 화면 1개
void main() {
  // rootBundle로 assets를 읽으려면 테스트 바인딩이 먼저 필요하다
  TestWidgetsFlutterBinding.ensureInitialized();

  // form_map.json의 source가 영문 파일명 PDF를 가리키고 그 파일이 있다 (출력 파일명은 한국어 그대로)
  test('원본 양식 파일명은 영문이고, 대응표 source와 같다', () {
    final map = jsonDecode(File('assets/forms/form_map.json').readAsStringSync()) as Map<String, dynamic>;
    expect(map['source'], 'assets/forms/scholarship_form.pdf');
    expect(File(map['source'] as String).existsSync(), isTrue);
    expect(map['outputPrefix'], '교내장학금신청서'); // 출력 파일명은 그대로
  });

  // 동시에 2번 + 나중에 1번 불러도 렌더러는 1번, 넘긴 바이트는 %PDF로 시작 (rootBundle bytes → openData)
  test('오버레이 이미지: rootBundle bytes(%PDF)를 openData 렌더러에 넘기고, 렌더링은 한 번만', () async {
    final received = <Uint8List>[];
    final fill = FormFillService(renderer: (bytes) async {
      received.add(bytes);
      return _png;
    });
    final repo = DemoFormRepository(service: MemCloud(), fill: fill);
    final results = await Future.wait([repo.loadPageImage(), repo.loadPageImage()]);
    await repo.loadPageImage();
    expect(results.every((r) => identical(r, _png)), isTrue);
    expect(received, hasLength(1)); // 동시에 두 번 + 나중에 한 번 불러도 렌더링 1번
    expect(ascii.decode(received.single.sublist(0, 4)), '%PDF');
  });

  // 첫 렌더링이 실패하면 캐시하지 않아 두 번째 호출에서 다시 렌더링해 성공한다
  test('렌더링이 실패하면 캐시하지 않고 다음 호출에서 다시 시도한다', () async {
    var calls = 0;
    final fill = FormFillService(renderer: (bytes) async {
      calls++;
      if (calls == 1) throw StateError('PdfRendererException: File not found');
      return _png;
    });
    final repo = DemoFormRepository(service: MemCloud(), fill: fill);
    await expectLater(repo.loadPageImage(), throwsStateError);
    expect(await repo.loadPageImage(), _png);
    expect(calls, 2);
  });

  // 렌더링 예외가 나도 화면에는 칸 목록 카드(formFieldListCard)와 한 줄 안내만, 예외 문장은 보이지 않는다
  testWidgets('렌더링 실패: 오류 문장 없이 칸 목록 카드 + 한 줄 안내', (tester) async {
    final repo = DemoFormRepository(
      service: MemCloud(),
      fill: FormFillService(renderer: (_) async => throw Exception(
          'PlatformException(PdfRendererException, io.scer.pdfx.PdfRendererException: File not found)')),
    );
    const strings = AppStrings('en');
    await tester.runAsync(() async {
      await tester.pumpWidget(Provider<FormRepository>.value(
        value: repo,
        child: const MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: FormOverlayView(form: _form, strings: strings, showEnglishLabels: true),
            ),
          ),
        ),
      ));
      // rootBundle 읽기는 실제 비동기 → runAsync 안에서 기다린다
      for (var i = 0; i < 20 && find.byKey(const ValueKey('formFieldListCard')).evaluate().isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        await tester.pump();
      }
    });
    await tester.pump();
    expect(find.byKey(const ValueKey('formFieldListCard')), findsOneWidget);
    expect(find.text(strings.overlayImageFailed), findsOneWidget);
    expect(find.text('Minh Tran'), findsOneWidget);
    expect(find.textContaining('PdfRendererException'), findsNothing);
    expect(find.textContaining('Exception'), findsNothing);
  });
}
