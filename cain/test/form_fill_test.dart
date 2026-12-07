// 학교 교내 장학금 신청서(assets/forms/scholarship_form.pdf)에 FormFillService로 값을 채우는 테스트.
// 실제 API·Firestore 없이 assets만 쓴다.
// [영상용] --dart-define=CAIN_FILL_OUT=<폴더> 를 주면 채운 PDF(filled.pdf)를 그 폴더에 저장한다
// (기획/video_work/make_fill_video.sh가 시연 영상 뒷부분을 만들 때 쓴다).
import 'dart:io';
import 'package:cain/repositories/profile_repository.dart';
import 'package:cain/services/form_fill_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

/// 시연 학생 프로필 + 신청 사유(학생이 영어로 말한 사유를 AI가 정리했다고 가정한 문장)
final demoValues = <String, String>{
  'name': kDemoStudent.name,
  'studentId': kDemoStudent.studentId ?? '',
  'department': kDemoStudent.department ?? '',
  'phone': kDemoStudent.phone,
  'email': kDemoStudent.email,
  'reason': '생활비 부담을 줄이고 학업에 더 집중하기 위해 장학금을 신청합니다. '
      '현재 학업과 아르바이트를 병행하고 있어 공부할 시간이 부족합니다.',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('valueOf: 고정 값, 키 값, - 로 나눈 조각', () {
    final values = {'phone': '010-1234-5678', 'name': ' Minh '};
    expect(FormFillService.valueOf({'key': 'applyYear', 'value': '2026'}, values), '2026');
    expect(FormFillService.valueOf({'key': 'name'}, values), 'Minh');
    expect(FormFillService.valueOf({'key': 'phone', 'part': 1}, values), '1234');
    expect(FormFillService.valueOf({'key': 'phone', 'part': 5}, values), '');
    expect(FormFillService.valueOf({'key': 'email'}, values), '');
  });

  test('학교 양식에 프로필·신청 사유가 들어가고 칸을 넘치지 않는다', () async {
    final filled = await FormFillService().fillBytes(demoValues);
    expect(filled.overflowKeys, isEmpty);

    final document = PdfDocument(inputBytes: filled.bytes);
    final text = PdfTextExtractor(document).extractText();
    document.dispose();
    for (final v in ['2026000001', 'Minh Tran', '010', '컴퓨터공학부', '생활비']) {
      expect(text, contains(v));
    }

    const out = String.fromEnvironment('CAIN_FILL_OUT');
    if (out.isNotEmpty) {
      await File('$out/filled.pdf').writeAsBytes(filled.bytes, flush: true);
    }
  });
}
