# Cain 작업 규칙

기획 기준 문서: @기획/장학금_통역통화_기획서.md

**작업 시작 전 필독(인수인계):** @기획/작업_인수인계.md — 0장의 "첫 답변에서 먼저 알릴 것"을 사용자에게 먼저 알린다.

Flutter 앱은 `cain/`(pubspec.yaml 위치)에 있다. 이 앱은 **장학금 AI 통역 통화 시연용**으로 정리한 버전이다. 팀원 3명이 합의한 내용이며, 모든 작업은 이 파일을 따른다.

## 절대 기준

- 앱의 범위는 시연 시나리오(`기획/시연_체크리스트.md`)다. 홈 → 장학금 문의 → 통역 통화 → 통화 요약 → 신청서 작성·검토·수정·공유, 담당자 대기 → 통역 통화.
- 기말 서술형은 이 저장소 코드와 과제4(구조·실행 흐름 정리)를 보고 푼다. 그래서 **시연에 쓰지 않는 코드는 남기지 않는다.** 새 기능은 시연 시나리오에 필요한 것만 넣는다.
- 지금 화면·데이터 모델·`assets/data`의 JSON·AppStrings 문구가 기준이다. 임의로 바꾸지 않는다.
- 코드 작성 방식은 수업 기준이다.
  - `Navigator.push<T>(MaterialPageRoute)` + 생성자 전달 + `pop<T>` 결과 반환
  - await 뒤 `mounted` 확인, try/catch/finally
  - Form + validator
  - ChangeNotifier + Provider(watch/read)
  - abstract Repository + 실제/Demo 구현 교체
- 금지: 아래 목록 밖의 새 패키지 추가, 화면 추가, 시연과 무관한 기능 추가.
- 수업에 없는 API는 쓰지 않는다. `pushNamed`, `pushReplacementNamed`, `pushNamedAndRemoveUntil`, `onGenerateRoute`, `PageRouteBuilder`를 쓰지 않는다.
- 예외 하나: Repository 공유는 provider 패키지의 `Provider<T>.value`를 쓴다.
- 강의에 없는 코드는 주석과 커밋 메시지에 **[강의 밖]**으로 표시한다. 시연 때문에 값을 고정한 곳은 **[시연 고정]**으로 표시한다.

## 패키지

provider, http, url_launcher, speech_to_text, firebase_core, firebase_auth, cloud_firestore, audioplayers **[강의 밖]**, path_provider **[강의 밖]**, share_plus **[강의 밖]**, syncfusion_flutter_pdf·syncfusion_flutter_pdfviewer **[강의 밖]**. 이 목록 밖은 금지.

## 화면 (`screens/xxx_screen.dart`, 8개)

| 화면 | 역할 |
|---|---|
| home | 학생 첫 화면. 장학금 문의 카드만 동작한다. 서비스 카드·검색·설정 탭은 **[시연 고정]** 모양만 남겼고 누르면 아무 동작도 하지 않는다 |
| scholarship_inquiry | 장학금·담당 부서 확인 → 통화 요청 |
| staff_waiting | 담당자 첫 화면. 부서로 들어온 요청 받기 |
| call | 학생·담당자 공용 통역 통화 |
| call_summary | 통화 요약 5항목 |
| form_work | 양식 찾기 3단계 + 신청 사유 말하기 |
| form_review | 원본 양식 PDF 미리보기·공유 |
| form_edit | 신청서 내용 수정 |

공용 위젯: `widgets/form_live_panel.dart`(통화·신청서 화면), `widgets/service_card.dart`(홈 탭·검색 탭).

## 역할과 언어 (가입·역할 선택·언어 선택 화면 없음)

- 역할은 실행할 때 정한다: `String.fromEnvironment('CAIN_ROLE')` → `kAppRole` (`app_strings.dart`). 기본은 학생.
  - 학생 폰: `flutter run --dart-define-from-file=env.json`
  - 담당자 폰: `flutter run --dart-define-from-file=env.json --dart-define=CAIN_ROLE=staff`
- 언어: 학생 화면과 통역은 영어(`kStudentLang`), 담당자는 한국어. 앱 공용 언어는 `kAppLang`(역할로 정해짐). AppStrings는 한국어·영어 두 언어만 둔다.
- 프로필: `ProfileRepository`가 익명 로그인 뒤 역할에 맞는 시연용 프로필(`kDemoStudent`·`kDemoStaff`)을 돌려준다. 담당자 부서는 `contact_student_support`(scholarships.json의 contactId와 같음).
- MaterialApp은 `home:` 하나다. `_StartScreen`이 ProfileViewModel 상태를 보고 로딩 / 오류 / StaffWaitingScreen / HomeScreen 중 하나를 고른다.

## 구현 교체

- TranslationRepository, VoiceRepository: main에서 `bool.fromEnvironment('CAIN_DEMO')`가 true면 Demo(`demo_` 접두어), 아니면(기본) Api(`api_` 접두어). 키가 없거나 틀리면 Demo로 숨기지 않고 오류를 보여 준다.
- FormRepository(신청서 칸 채우기·양식 찾기), ScholarshipRepository: 항상 Demo.
- CallRepository: Firebase 구현만. ServiceRepository: LocalServiceRepository(홈 카드용 services.json)만.

## 키 관리

- `cain/lib/config/firebase_config.dart`, `cain/env.json`은 커밋하지 않는다. 키 이름은 `cain/env.example.json`에 적는다(`GEMINI_API_KEY`).
- 실행은 `cain` 폴더에서 `--dart-define-from-file=env.json`.

## 폴더 규칙 (`cain/lib/`)

```
lib/
├── main.dart          앱 시작, Repository 선택, MultiProvider 등록, _StartScreen 분기
├── app_theme.dart
├── app_strings.dart   AppStrings(한국어·영어), kAppRole, kAppLang, kStudentLang, kSupportedLocales
├── models/
├── services/
├── repositories/
├── viewmodels/
├── screens/           화면 1개 = 파일 1개
└── widgets/
```

- models: 필드, 생성자, factory fromJson만 둔다. Firestore에 저장하는 모델은 toJson 허용. http, rootBundle, 위젯 import는 금지.
- services: http 요청·Firebase·음성·파일 같은 외부 작업만 한다.
- repositories: abstract 계약과 구현을 둔다(`local_` / `api_` / `demo_` / `firebase_` 접두어). BuildContext와 로딩 상태는 금지.
- viewmodels: `extends ChangeNotifier`. private 상태 + getter, `notifyListeners()`, `_disposed` 플래그를 둔다. 위젯과 Navigator는 금지.
- screens: 화면과 그 화면 전용 private 위젯을 둔다. http, rootBundle, jsonDecode, `XxxRepository()` 직접 생성은 금지.
- widgets: 2개 이상의 화면이 쓰는 위젯만 둔다.

## 코드 규칙

1. 화면 이동: `Navigator.push(MaterialPageRoute(builder: (_) => XxxScreen(필요한 값)))` + 생성자 전달. 'home' 결과는 `pop(context, 'home')`으로 위로 전달한다(통화 → 장학금 문의 → 홈).
2. 비동기 로드: `try { … if (!mounted) return; setState } catch { 오류 문구 } finally { if (mounted) 로딩 해제 }`. `.then` 대신 async/await를 쓴다.
3. ViewModel 수명: `ChangeNotifierProvider(create: …)`로 만든다. `_disposed` 플래그, dispose 오버라이드, `if (_isLoading || _disposed) return;` 중복 요청 차단을 둔다.
4. Repository 공유: main의 MultiProvider에 등록하고 화면은 `context.read<…>()`로만 가져온다.
5. AI 호출: AiTextService·VoiceService(HTTP) → ApiTranslationRepository·ApiVoiceRepository → CallViewModel·ApplicationViewModel(상태, 401·403·404·429·타임아웃 오류 문구) → 화면. 오류 문구는 app_strings.dart에 두고 한국어·영어 둘 다 넣는다.
6. 입력: Form + TextFormField + validator, 전송 전에 `_formKey.currentState!.validate()`를 확인한다. TextEditingController는 dispose에서 정리한다.
7. 통역 통화: 버튼 방식([말하기 시작] → [전송], 5초 침묵이면 자동 전송). 차례는 상대 폰이 번역 음성 재생을 마치고 `acknowledge` 트랜잭션을 저장해야 넘어간다.

바꾸지 않는 것:

- 홈 화면의 모양(탭 3개, 카드 배치)
- withOpacity 경고
- flutter_localizations 미도입

## 커밋 규칙

- 커밋 메시지는 한국어로 `refactor: …`, `feat: …`, `fix: …`, `docs: …` 형식을 쓴다.
- 각 커밋 전 `flutter analyze` 오류 0. 구조·기능 변경 뒤에는 `flutter build apk --debug` 성공까지 확인한다.
- push 전에는 항상 `git pull --rebase origin main`을 한다. 충돌이 나면 해결을 추측하지 말고 멈추고 보고한다.
- force push, 히스토리 수정, API 키나 서버 주소 커밋은 금지한다.
