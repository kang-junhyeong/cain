# CAIN 시험 탐색 메뉴

[시험 메뉴](README.md) · [기존 통합 정리](../../시험_정리.md)

> 검토 기준: main `e301380` (12/8 02:13 KST, 최종 제출 전). 시험 답안은 `lib/`부터 경로 작성. 링크가 막히면 실제 파일에서 Ctrl+F로 이름을 검색. Q번호는 자체 예상문제 번호.

문제에서 묻는 단어를 아래 표에서 찾아 클릭한다. 기존 [시험:Qnn] 태그는 Q01~48에만 해당한다. 새 예상문제 번호와 실제 시험 번호는 별개다.

## 문제 유형별 바로가기

| 문제 유형 | 정리 문서 |
| --- | --- |
| 시작, 구조, 역할 분기, Provider 등록 | [앱 구조](01_앱구조.md#a1) |
| 위젯, 화면 클래스, 입력, 변수, 버튼 | [8개 화면](02_화면별_종합표.md) |
| 화면 이동, 전달값, 반환값, 기능 순서 | [기능별 흐름](03_기능별_실행흐름.md#f1) |
| Dart, 모델, 생성자, enum, null safety | [Dart](04_강의개념별_정리.md#c1) |
| UI, Provider, MVVM, setState, watch/read | [상태관리](04_강의개념별_정리.md#c2) |
| HTTP, JSON, async/await, Firebase, Stream | [통신·비동기](04_강의개념별_정리.md#c3) |
| 라이브러리, 패키지, pubspec | [패키지](04_강의개념별_정리.md#c4) |
| STT, 번역, TTS, 프롬프트, 분석 | [AI 상세](05_AI_상세분석.md) |
| 오류, 예외, 서술형, 설계 이유 | [오류 처리](07_오류처리_서술형.md) |
| 예상문제 | [Q01~Q86](06_예상문제_답안.md) |
| 파일 위치 및 역할 | [코드 색인](08_전체_코드_색인.md) |

## 화면별 바로가기

| 화면 | 종합표 | 코드 |
| --- | --- | --- |
| HomeScreen | [S1](02_화면별_종합표.md#s1) | [`lib/screens/home_screen.dart:21`](../../cain/lib/screens/home_screen.dart#L21) |
| ScholarshipInquiryScreen | [S2](02_화면별_종합표.md#s2) | [`lib/screens/scholarship_inquiry_screen.dart:25`](../../cain/lib/screens/scholarship_inquiry_screen.dart#L25) |
| StaffWaitingScreen | [S3](02_화면별_종합표.md#s3) | [`lib/screens/staff_waiting_screen.dart:21`](../../cain/lib/screens/staff_waiting_screen.dart#L21) |
| CallScreen | [S4](02_화면별_종합표.md#s4) | [`lib/screens/call_screen.dart:32`](../../cain/lib/screens/call_screen.dart#L32) |
| CallSummaryScreen | [S5](02_화면별_종합표.md#s5) | [`lib/screens/call_summary_screen.dart:24`](../../cain/lib/screens/call_summary_screen.dart#L24) |
| FormWorkScreen | [S6](02_화면별_종합표.md#s6) | [`lib/screens/form_work_screen.dart:29`](../../cain/lib/screens/form_work_screen.dart#L29) |
| FormReviewScreen | [S7](02_화면별_종합표.md#s7) | [`lib/screens/form_review_screen.dart:28`](../../cain/lib/screens/form_review_screen.dart#L28) |
| FormEditScreen | [S8](02_화면별_종합표.md#s8) | [`lib/screens/form_edit_screen.dart:17`](../../cain/lib/screens/form_edit_screen.dart#L17) |

## 핵심 기능

- [통화 요청·화면 이동](03_기능별_실행흐름.md#f1)
- [음성 통역·차례](03_기능별_실행흐름.md#f2)
- [신청서 자동 작성](03_기능별_실행흐름.md#f3)
- [요약·신청 사유·PDF](03_기능별_실행흐름.md#f4)

[기존 예상문제](../기말_예상문제.md) · [기존 앱 README](../../cain/README.md) · [과제4 전략](과제4_전략.md)
