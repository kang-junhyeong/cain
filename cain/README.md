# Cain

외국인 유학생이 장학금 담당 부서와 **AI 통역 통화**를 하고, 그 대화로 **신청서까지 채우는** Flutter 앱 (시연용 정리 버전)

- 학생 폰: 영어 화면. 홈 → 장학금 문의 → 통역 통화 → 통화 요약 → 신청서 작성·검토·수정·공유
- 담당자 폰: 한국어 화면. 통화 요청 대기 → 통역 통화
- 가입·역할 선택·언어 선택 화면은 없다. 역할은 실행할 때 `CAIN_ROLE`로 정한다.

---

## 개발 환경 설정 (Windows · Android Studio 기준)

1. Android Studio → `File > New > Project from Version Control` → GitHub → `cain` 저장소 `Clone`
2. `File > Settings > Languages & Frameworks > Flutter`에서 Flutter SDK 경로 입력 (최초 1회)
3. 아래 비밀 파일 2개를 준비하고 `cain` 폴더에서 실행 명령을 쓴다

### 1. 비밀 파일 2개 (GitHub에 없음, 팀원에게 따로 받기)

| 파일 | 내용 | 만드는 법 |
|---|---|---|
| `cain/env.json` | `GEMINI_API_KEY` | `cain/env.example.json`을 복사해 값 입력 |
| `cain/lib/config/firebase_config.dart` | `firebaseOptions` (apiKey, appId, messagingSenderId, projectId, storageBucket) | `cain/lib/config/firebase_config.example.dart`를 복사해 값 입력 (10장 lab10 형식). 값은 팀원에게 받기 |

- 두 파일과 `flutterfire configure` 생성물(`lib/firebase_options.dart`, `android/app/google-services.json`, `firebase.json`)은 `.gitignore`에 있다. **커밋하지 않는다.**

### 2. 실행 명령 (`cain` 폴더에서)

```
flutter pub get
flutter run --dart-define-from-file=env.json                              # 학생 폰
flutter run --dart-define-from-file=env.json --dart-define=CAIN_ROLE=staff # 담당자 폰
```

- 학생 폰은 앱을 열면 바로 홈(영어), 담당자 폰은 바로 학생지원팀 통화 대기 화면(한국어)이 나온다.
- 학생 프로필(이름·학번 등)은 `lib/repositories/profile_repository.dart`의 `kDemoStudent`에 고정돼 있다.
- 두 폰 시연 순서와 점검 항목: `cain/docs/two_phone_demo.md`, 촬영 순서: `기획/시연_체크리스트.md`

### 3. Demo / Api 모드

기본은 Api(실제 Gemini)다. `--dart-define=CAIN_DEMO=true`를 붙이면 번역·음성만 Demo로 바뀐다 (`main.dart`에서 교체). 키가 없거나 틀리면 Demo로 숨기지 않고 오류 문구를 보여 준다.

| 기능 | Api (기본) | Demo (`CAIN_DEMO=true`) |
|---|---|---|
| 번역 | Gemini 번역 + 결과 언어 검사, 실패하면 한 번 재시도 | 시나리오 대사 키워드로 정해진 번역, 그 외 `[DEMO] 원문` |
| 통화 요약 | Gemini가 대화 전체를 5항목 JSON으로 요약 | 정해진 요약 |
| 신청 사유 정리 | Gemini 정리 + 영어 역번역 ("말하지 않은 사실은 쓰지 않음") | 정해진 정리본 + 역번역 |
| 음성 | Gemini TTS 재생 | 소리 없이 글자 수만큼 기다림 |
| 신청서 칸 채우기·양식 찾기 | 항상 Demo (담당자 발화 키워드 규칙, 정해진 3단계) | 같음 |

### 4. Firebase 구성

- 익명 로그인 사용 (콘솔 → Authentication → 로그인 방법 → 익명)
- Firestore 위치 `asia-northeast3`(서울)
- 보안 규칙: `cain/firestore.rules`. 배포: `firebase deploy --only firestore:rules --project <프로젝트 ID>`

### 5. 라이선스 주의

- `syncfusion_flutter_pdf`, `syncfusion_flutter_pdfviewer`: **Syncfusion Community License**(조건 충족 시 무료) 필요
- 한글 폰트 `assets/fonts/NotoSansKR-Regular.ttf`: SIL Open Font License 1.1 (`assets/fonts/OFL.txt`)
- 신청서 양식 `assets/forms/교내장학금신청서.pdf`: 학교 교내 장학금 신청서 양식 원본(입력 칸 없음). 칸 좌표는 `assets/forms/form_map.json`

---

## 기술 스택

- Flutter / Dart, Provider (상태 관리, MVVM)
- 한국어·영어 2개 언어 (`AppStrings`), 역할은 `CAIN_ROLE`로 고정
- Firebase (익명 로그인, Cloud Firestore): 통역 통화·신청서 공유
- speech_to_text (음성 인식), http (Gemini 번역·요약·음성)
- audioplayers (AI 음성 재생) [강의 밖]
- Syncfusion PDF·PDF Viewer (원본 양식 채우기·미리보기) [강의 밖]
- share_plus, path_provider (결과 파일 저장·공유) [강의 밖]
- url_launcher (공지 링크 열기)

---

## 📌 기말 시험용 정리 (Ctrl+F 가이드)

> 이 섹션은 저장소 안의 코드만 근거로 정리했다. 경로는 모두 `cain/lib/` 기준이다.
> 예: `viewmodels/call_view_model.dart` = `cain/lib/viewmodels/call_view_model.dart`

### 0. 사용법

1. 찾고 싶은 내용의 **태그**(예: `[상태관리]`, `[흐름:통역통화 6]`)를 Ctrl+F로 찾는다.
2. 아래 **1. 검색 색인 표**에 나온 파일을 GitHub에서 연다.
3. 그 파일에서 **같은 태그로 다시 Ctrl+F** → 해당 함수·줄의 주석이 나온다. (모든 Dart 파일 첫머리에 `// ===== [구조] 파일명.dart =====` 블록이 있다)

### 1. 검색 색인 표

| 검색어(태그) | 무엇을 찾나 | 열어볼 파일 | 핵심 코드 이름 |
|---|---|---|---|
| `[구조]` | 파일·클래스가 계층에서 맡는 역할 | 모든 파일 첫머리, `main.dart` | `main()`, `MultiProvider`, `CainApp`, `_StartScreen` |
| `[화면이동]` | 화면 이동, 생성자로 값 전달, pop 반환값 | `screens/*.dart` | `Navigator.push<String>`, `Navigator.pop(context, 'home')`, `Navigator.push<Map<String, String>>` |
| `[상태관리]` | 상태 보관·변경·화면 반영 | `viewmodels/*.dart`, `screens/*.dart` | `ChangeNotifierProvider`, `context.watch<T>()`, `context.read<T>()`, `notifyListeners()`, `setState` |
| `[AI]` | AI 호출, 프롬프트, 응답 파싱 | `services/ai_text_service.dart`, `services/voice_service.dart`, `services/gemini_response.dart`, `repositories/api_translation_repository.dart` | `AiTextService.ask`, `VoiceService.speak`, `ApiTranslationRepository.translate/summarize/polishReason` |
| `[비동기]` | 비동기 처리, 로딩·에러 처리 | 거의 모든 ViewModel·화면 | `try/catch/finally`, `if (!mounted) return;`, `_disposed`, `Timer`, `StreamSubscription` |
| `[통신]` | HTTP, JSON 변환, Firestore 읽기·쓰기 | `services/*.dart`, `models/*.dart`, `repositories/*.dart` | `http.post`, `jsonEncode`, `jsonDecode`, `fromJson`, `toJson`, `fromDoc`, `CloudCallService` |
| `[입력검증]` | 입력 폼과 검증 | `screens/scholarship_inquiry_screen.dart`, `form_work_screen.dart`, `form_edit_screen.dart` | `GlobalKey<FormState>`, `_formKey.currentState!.validate()`, `validator:`, `TextEditingController` |
| `[흐름:앱시작 N]` | 앱 실행 → 첫 화면 결정 (1~5) | `main.dart`, `viewmodels/profile_view_model.dart`, `repositories/profile_repository.dart` | `main()`, `ProfileViewModel.load()`, `ProfileRepository.load()`, `_StartScreen.build()` |
| `[흐름:서비스검색 N]` | 홈 카드 목록·검색 탭 (1~3) | `screens/home_screen.dart`, `viewmodels/home_view_model.dart`, `repositories/local_service_repository.dart` | `HomeViewModel.loadFeatured()`, `search()`, `clearSearch()` |
| `[흐름:장학금문의 N]` | 공지 링크 → 담당 부서 → 통화 요청 (1~5) | `screens/scholarship_inquiry_screen.dart`, `viewmodels/scholarship_inquiry_view_model.dart` | `lookup()`, `startCall()`, `CallRepository.createCall()` |
| `[흐름:통역통화 N]` | 담당자 받기 → 안내 → 말하기 → 번역 → 상대 재생 → 차례 넘김 → 종료 (1~8) | `screens/staff_waiting_screen.dart`, `screens/call_screen.dart`, `viewmodels/call_view_model.dart`, `viewmodels/staff_waiting_view_model.dart` | `CallViewModel.start()`, `_onRoom()`, `startSpeaking()`, `_finishTurn()`, `_drainQueue()`, `end()` |
| `[흐름:통화요약 N]` | 통화 종료 → AI 5항목 요약 (1~5) | `screens/call_summary_screen.dart`, `repositories/api_translation_repository.dart` | `_CallSummaryScreenState._load()`, `TranslationRepository.summarize()`, `CallSummary.fromJson` |
| `[흐름:신청서작성 N]` | 통화 중 칸 채움 → 신청 사유 → PDF 생성·수정·공유 (1~8) | `widgets/form_live_panel.dart`, `screens/form_work_screen.dart`, `screens/form_review_screen.dart`, `screens/form_edit_screen.dart`, `viewmodels/application_view_model.dart`, `repositories/demo_form_repository.dart`, `services/form_fill_service.dart` | `updateFromMessage()`, `startReview()`, `_polish()`, `confirm()`, `buildFile()`, `_edit()` |
| `[수업:2장 Dart]` | Dart 문법 | `models/*.dart` | `factory ...fromJson`, `required this.x`, `get` |
| `[수업:3장 레이아웃]` | 위젯 트리 | `screens/*.dart`, `widgets/*.dart`의 `build()` | `Scaffold`, `Column`, `ListView`, `Card` |
| `[수업:4장 상태관리]` | StatefulWidget과 화면 간 값 왕복 | `screens/*.dart` | `initState`, `dispose`, `setState`, `Navigator.push<T>` + `pop<T>` |
| `[수업:5장 생성형AI]` | AI API 호출과 로딩·에러 화면 | `services/ai_text_service.dart`, `repositories/api_translation_repository.dart` | `AiTextService.ask`, 프롬프트 문자열, `_aiError` |
| `[수업:6장 비동기HTTP]` | HTTP와 JSON 파싱 | `services/*.dart`, `repositories/local_service_repository.dart` | `http.post`, `statusCode != 200`, `jsonDecode` (`.timeout`은 [강의 밖]) |
| `[수업:7장 Provider MVVM]` | MVVM 계층, Provider 등록, 구현 교체 | `main.dart`, `viewmodels/*.dart`, `repositories/*.dart` | `MultiProvider`, `Provider<T>.value`, `ChangeNotifierProvider`, abstract `XxxRepository` |
| `[수업:8장 실시간통신]` | Stream(listen·cancel·map), Timer, async*/yield (8장) | `viewmodels/*.dart`, `repositories/firebase_call_repository.dart`, `repositories/demo_form_repository.dart` | `listen`, `StreamSubscription`, `.map()`, `Timer.periodic`, `Timer`, `async*`/`yield` |
| `[수업:9장 장치연결]` | 음성 인식(speech_to_text): 권한, initialize 한 번, listen/onResult, onStatus (9장 25~32쪽) | `services/speech_service.dart`, `viewmodels/call_view_model.dart`, `viewmodels/application_view_model.dart` | `SpeechService.prepare/start/stop`, `_onText`, `_onStatus` |
| `[수업:10장 Firebase]` | Firebase 초기화, 익명 로그인, Firestore add/set/update, get·snapshots (10장 28~32쪽) | `main.dart`, `services/cloud_call_service.dart`, `repositories/firebase_call_repository.dart`, `repositories/profile_repository.dart` | `Firebase.initializeApp`, `signInAnonymously`, `snapshots()`, `runTransaction`([강의 밖]) |
| `[수업:11장 AI활용]` | Gemini 모델 선택·생각 줄이기, base64 inlineData (11장 10·14쪽) | `services/ai_text_service.dart`, `services/voice_service.dart`, `services/gemini_response.dart`, `services/gemini_models.dart` | `gemini-3.5-flash-lite`, `thinkingLevel: 'minimal'`, `inlineData` |

> 참고: 수업 태그는 위 10개 이름을 쓴다. Firestore 실시간 구독은 Stream 개념(8장)과 Firebase(10장)를 함께 쓰므로 두 태그가 같이 붙어 있다. 주석에 "10장 30쪽"처럼 쪽수가 적힌 곳은 강의 PDF 쪽수다.
>
> 실제 강의 PDF 번호: 4주차 Navigator·Form, 5주차 HTTP·생성형 AI, 7장 Provider·MVVM, 8장 Stream·WebSocket(`Timer.periodic`, `async*`/`yield`는 8장 5·11쪽), 9장 장치·음성 인식, 10장 Firebase, 11장 생성형 AI 활용. 위 태그 이름은 검색용이라 실제 번호와 다를 수 있다. `.timeout`, `runTransaction`은 강의 밖이다.

### 2. 앱 개요

- **앱 이름**: Cain (`main.dart`의 `MaterialApp(title: 'Cain')`)
- **한 줄 설명**: 한국어 전화가 어려운 외국인 유학생이 장학금 담당 부서와 AI 통역 통화를 하고, 그 대화로 신청서까지 채우는 앱이다.
- **주요 기능**
  1. 장학금 문의: 공지 링크 → 담당 부서 확인 → 통화 요청
  2. AI 통역 통화: [말하기 시작] → 음성 인식 → AI 번역 → Firestore 트랜잭션으로 전달 → 상대 폰 AI 음성 재생 → 재생 확인(`acknowledge`)으로 차례 넘김
  3. 통화 요약: AI가 대화를 5항목 JSON으로 요약
  4. 신청서 작성: 통화 중 칸 자동 채움 → 신청 사유 음성 입력·AI 정리 → 원본 PDF 양식에 채워 미리보기·수정·공유
  5. 홈 화면: 장학금 문의 카드만 동작한다. 서비스 카드·검색·설정 탭은 **[시연 고정]** 모양만 남았다
- **사용한 패키지** (`cain/pubspec.yaml` 기준)

| 패키지 | 쓰임새 | 쓰는 곳 |
|---|---|---|
| `provider` | ChangeNotifierProvider, MultiProvider, watch/read | `main.dart`, 모든 화면 |
| `http` | Gemini HTTP 요청 | `services/ai_text_service.dart`, `services/voice_service.dart` |
| `url_launcher` | 공지 링크 열기 | `scholarship_inquiry_screen.dart`, `form_work_screen.dart`, `form_review_screen.dart` |
| `speech_to_text` | 음성 → 글자 | `services/speech_service.dart` |
| `firebase_core`, `firebase_auth`, `cloud_firestore` | 초기화, 익명 로그인, 실시간 DB | `main.dart`, `services/cloud_call_service.dart` |
| `audioplayers` [강의 밖] | AI 음성(Gemini PCM을 WAV로 감싼 bytes) 재생 | `services/voice_service.dart` |
| `syncfusion_flutter_pdf`, `syncfusion_flutter_pdfviewer` [강의 밖] | 원본 PDF 양식 채우기·미리보기 | `services/form_fill_service.dart`, `screens/form_review_screen.dart` |
| `share_plus`, `path_provider` [강의 밖] | 결과 파일 저장 경로·공유 | `services/form_fill_service.dart`, `screens/form_review_screen.dart` |

### 3. 전체 구조 [구조]

#### 폴더 트리

```
cain/
├── pubspec.yaml               패키지·assets 목록
├── env.example.json           키 이름만 (실제 키는 env.json, Git 제외)
├── firestore.rules            Firestore 보안 규칙
├── assets/data/*.json         services(홈 카드), contacts(담당 부서), scholarships(장학금)
├── assets/forms/              원본 신청서 PDF + form_map.json(칸 대응표)
├── test/                      통역 통화·번역 검사·Gemini 응답 테스트
└── lib/
    ├── main.dart              앱 시작, Repository 선택, MultiProvider, CainApp, _StartScreen
    ├── app_theme.dart         색·테마
    ├── app_strings.dart       AppStrings(한국어·영어), kAppRole, kAppLang, kStudentLang
    ├── models/                데이터 클래스 + fromJson/toJson
    ├── services/              HTTP·Firebase·음성·PDF 같은 외부 호출만
    ├── repositories/          abstract 계약 + local_/api_/demo_/firebase_ 구현
    ├── viewmodels/            ChangeNotifier 상태
    ├── screens/               화면 1개 = 파일 1개 (8개)
    └── widgets/               2개 이상 화면이 쓰는 위젯
```

| 폴더 | 계층 | 파일 | 역할 |
|---|---|---|---|
| `lib/` | 앱 진입점 | `main.dart` | Firebase 초기화, Demo/Api 구현 선택, `MultiProvider` 등록, `_StartScreen` 첫 화면 분기 |
| `lib/` | 공통 | `app_strings.dart`, `app_theme.dart` | 문구(`AppStrings(locale)`), 역할·언어 상수, 색 |
| `models/` | Model | `localized_text.dart`, `service.dart`, `contact.dart`, `user_profile.dart`, `scholarship.dart`, `call_room.dart`, `call_message.dart`, `call_summary.dart`, `application_form.dart`(`ApplicationForm`, `FormFieldValue`, `FormStep`, `ReasonDraft`) | 필드 + 생성자 + `factory fromJson` (Firestore 저장 모델은 `toJson`) |
| `services/` | Service | `ai_text_service.dart`, `voice_service.dart`, `gemini_models.dart`, `gemini_response.dart`, `speech_service.dart`, `cloud_call_service.dart`, `form_fill_service.dart` | Gemini HTTP, Firebase, 음성 인식, PDF |
| `repositories/` | Repository | 계약: `translation_repository.dart`, `voice_repository.dart`, `call_repository.dart`, `form_repository.dart`, `scholarship_repository.dart`, `service_repository.dart` / 구현: `api_translation_repository.dart`, `demo_translation_repository.dart`, `api_voice_repository.dart`, `demo_voice_repository.dart`, `firebase_call_repository.dart`, `demo_form_repository.dart`, `demo_scholarship_repository.dart`, `local_service_repository.dart` / 단일 클래스: `profile_repository.dart`, `contact_repository.dart` | Service 결과(Map)를 Model로 바꾸고, Demo/Api 구현을 교체할 수 있게 한다 |
| `viewmodels/` | ViewModel | `profile_view_model.dart`, `home_view_model.dart`, `scholarship_inquiry_view_model.dart`, `staff_waiting_view_model.dart`, `call_view_model.dart`, `application_view_model.dart` | `extends ChangeNotifier`. private 상태 + getter, `notifyListeners()`, `_disposed` |
| `screens/` | View | 아래 5절 화면 표 | 화면과 그 화면 전용 private 위젯 |
| `widgets/` | 공용 위젯 | `form_live_panel.dart`(통화·신청서 화면), `service_card.dart`(홈 탭·검색 탭) | 여러 화면이 함께 쓰는 위젯 |

#### 계층 다이어그램

```mermaid
flowchart TD
  V["View: screens/*.dart, widgets/*.dart"] -->|"context.watch / read"| VM["ViewModel: viewmodels/*.dart (ChangeNotifier)"]
  V -->|"context.read&lt;XxxRepository&gt;()"| R
  VM -->|"await"| R["Repository: abstract + demo_/api_/local_/firebase_"]
  R --> S["Service: http / Firebase / speech_to_text / audioplayers / PDF"]
  R --> M["Model: fromJson / toJson"]
  S --> EXT["외부: Gemini, Firestore, 마이크, assets"]
  MAIN["main.dart: MultiProvider"] -.->|"Provider&lt;T&gt;.value 등록"| R
  MAIN -.->|"ChangeNotifierProvider"| VM
```

글로 된 화살표 버전:

- View(`screens/`) → `context.watch/read` → ViewModel(`viewmodels/`) → `await` → Repository(abstract 계약 + 구현) → Service(`services/`) → 외부(Gemini, Firestore, 마이크, assets)
- 돌아오는 길: Service가 Map/bytes 반환 → Repository가 Model(`fromJson`)로 변환 → ViewModel이 상태 갱신 + `notifyListeners()` → `context.watch`하는 View의 `build()` 재실행
- `main.dart`의 `MultiProvider`가 Repository를 `Provider<T>.value`로, 앱 전체 상태(`ProfileViewModel`)를 `ChangeNotifierProvider`로 등록한다.
- 통화 요약·PDF 검토 화면은 ViewModel 없이 `context.read<XxxRepository>()` + `setState`로 직접 불러온다.

#### 구현 교체 (`main.dart`의 `main()`)

| 계약 | 조건 | 선택되는 구현 |
|---|---|---|
| `TranslationRepository` | `bool.fromEnvironment('CAIN_DEMO')`가 false(기본) / true | `ApiTranslationRepository(AiTextService)` / `DemoTranslationRepository` |
| `VoiceRepository` | 위와 같음 | `ApiVoiceRepository(VoiceService)` / `DemoVoiceRepository` |
| `CallRepository` | 항상 (Demo 없음) | `FirebaseCallRepository(CloudCallService)` |
| `FormRepository` | 항상 | `DemoFormRepository(CloudCallService, FormFillService)` |
| `ScholarshipRepository` | 항상 | `DemoScholarshipRepository` (`assets/data/scholarships.json`) |
| `ServiceRepository` | 항상 | `LocalServiceRepository` (`assets/data/services.json`, 홈 카드) |

역할과 언어는 화면이 아니라 실행 옵션으로 정한다 (`app_strings.dart`):

```dart
const String kStudentLang = 'en';
const String kAppRole = String.fromEnvironment('CAIN_ROLE', defaultValue: 'student');
const String kAppLang = kAppRole == 'staff' ? 'ko' : kStudentLang;
```

#### Firestore 데이터 구조 (`services/cloud_call_service.dart`)

- `calls/{callId}`: 통화방. `status`(`'calling'` → `'talking'` → `'ended'`), `turn`(`'student'`/`'staff'`), `studentReady`·`staffReady`(안내 음성을 마친 쪽), `pendingMessageId`(상대가 아직 재생 확인하지 않은 발화), `lastSequence`, `staffDepartmentId`, `scholarshipId`, `studentLang`(`'en'`)
- `calls/{callId}/messages`: 발화 1개 = 문서 1개 (`speaker`, `original`, `translated`, `sourceLang`, `targetLang`, `sequence`, `delivery`, `createdAt`)
- `calls/{callId}/form/current`: 신청서 칸(`fields.xxx`)과 `status`(`'filling'` → `'drafted'` → `'ready'`)
- 받기(`acceptCall`), 발화 저장(`sendTurn`), 재생 확인(`acknowledgeTurn`)은 `runTransaction`으로 처리한다 [강의 밖]. 두 폰이 동시에 써도 차례가 꼬이지 않게 하기 위해서다.

### 4. 주요 기능 실행 흐름 [흐름]

#### 4-1. 앱시작 `[흐름:앱시작 N]`

| 단계 | 파일 | 함수 | 하는 일 |
|---|---|---|---|
| 1 | `main.dart` | `main()` | `WidgetsFlutterBinding.ensureInitialized()` → `await Firebase.initializeApp` → `CAIN_DEMO`로 Demo/Api Repository 선택 |
| 2 | `main.dart` | `runApp(MultiProvider)` | `Provider<T>.value` Repository들, `ProfileViewModel(...)..load(kAppLang)` 등록 |
| 3 | `main.dart` | `_StartScreen.build()` | `context.watch<ProfileViewModel>()` → 아직 로드 전·로딩 중이면 `CircularProgressIndicator` |
| 4 | `viewmodels/profile_view_model.dart`, `repositories/profile_repository.dart` | `ProfileViewModel.load()` → `ProfileRepository.load()` | `ensureSignedIn()`(익명 로그인) → 역할(`kAppRole`)에 맞는 시연용 프로필 `kDemoStudent` / `kDemoStaff` → `notifyListeners()` |
| 5 | `main.dart` | `_StartScreen.build()` | 실패 → `_LoadErrorView`(다시 시도) / 담당자 → `StaffWaitingScreen(departmentId)` / 학생 → `HomeScreen` |

화살표 요약: `main()` → `Firebase.initializeApp` → Repository 선택 → `runApp(MultiProvider)` → `_StartScreen` watch → `ProfileViewModel.load()` → 익명 로그인 → `notifyListeners()` → 첫 화면 결정(화면 이동이 아니라 상태 분기)

#### 4-2. 장학금문의 `[흐름:장학금문의 N]`

| 단계 | 파일 | 함수 | 하는 일 |
|---|---|---|---|
| 1 | `screens/home_screen.dart` | `_ScholarshipCallCard` onTap | `Navigator.push(ScholarshipInquiryScreen)` |
| 2 | `screens/scholarship_inquiry_screen.dart` | `_InquiryBodyState._lookup()` | `ChangeNotifierProvider(ScholarshipInquiryViewModel)` → `vm.lookup(url, locale)` |
| 3 | `viewmodels/scholarship_inquiry_view_model.dart` | `lookup()` | `ScholarshipRepository.findByUrl` → `ContactRepository.getById` → `notifyListeners()` → 결과 카드(장학금·담당 부서) |
| 4 | 같은 파일 | `startCall()` | `CallRepository.createCall`(`status: 'calling'`, `turn: 'student'`, `studentLang: 'en'`) → `FormRepository.initFromProfile`(프로필 6칸으로 신청서 시작) |
| 5 | `screens/scholarship_inquiry_screen.dart` | `_InquiryBodyState._startCall()` | `await Navigator.push<String>(CallScreen(callId: callId, role: 'student'))` → `'home'`이면 `pop 'home'` |

화살표 요약: 링크 입력 → `lookup()` → `findByUrl()` → `getById()` → `notifyListeners()` → [통화 요청] → `startCall()` → `createCall()` → `push(CallScreen(role: 'student'))`

#### 4-3. 통역통화 `[흐름:통역통화 N]` (앱의 핵심 기능)

| 단계 | 파일 | 함수 | 하는 일 |
|---|---|---|---|
| 1 | `screens/staff_waiting_screen.dart`, `viewmodels/staff_waiting_view_model.dart` | `StaffWaitingViewModel.start()` | `CallRepository.watchIncoming(departmentId)`(where 2개 + `snapshots()`) `listen` → 최근 10분 요청만 최신 순 → `notifyListeners()` |
| 2 | 같은 파일 | `_WaitingBody._accept()` → `StaffWaitingViewModel.accept()` | `CallRepository.accept`(트랜잭션: `status: 'talking'`, `staffUid`) → `Navigator.push(CallScreen(role: 'staff'))` |
| 3 | `screens/call_screen.dart`, `viewmodels/call_view_model.dart` | `CallScreen.build()`, `CallViewModel.start()`, `_CallBodyState.initState()` | `watchCall`, `watchMessages`(학생은 `watchForm`도) `listen`. 화면은 `addListener(_onVmChanged)` |
| 4 | `viewmodels/call_view_model.dart` | `_onRoom()` → `_startClock()`, `_playIntro()` | `status == 'talking'`이면 통화 시간 `Timer.periodic` 시작 → 안내 음성(`VoiceRepository.speak`) → 마이크 준비 → `markReady`(`studentReady`/`staffReady`) → `waitingOther` |
| 5 | 같은 파일 | `_checkMyTurn()` → `startSpeaking()` → `_startListening()` → `_onText()` / `_onStatus()` | 양쪽 준비 + 내 차례 + 재생 대기 발화 없음이면 `ready`([말하기 시작] 버튼). 누르면 `listening`. 새 단어마다 `_currentText` 갱신 + 5초 침묵 타이머(`_resetTimer(_silence, _finishTurn)`). 10초 동안 말이 없으면 듣기를 멈추고 [다시 시도] |
| 6 | 같은 파일 | `finishSpeaking()`([전송]) / 5초 침묵 → `_finishTurn()` → `_sendCurrent()` | `translating` → `_speech.stop()` → `TranslationRepository.translate`(AI, 결과 언어 검사) → `CallRepository.sendMessage`(트랜잭션: 메시지 저장 + `pendingMessageId`) → `waitingOther` |
| 7 | 같은 파일(상대 폰) | `_onMessages()` → `_drainQueue()` | 새 메시지를 `_queue`에 넣음 → `playing` → `VoiceRepository.speak(번역문)` → 재생이 끝나면 `CallRepository.acknowledge`(트랜잭션: `delivery: 'played'`, `turn`을 재생한 폰으로) → `_checkMyTurn()` |
| 8 | `viewmodels/call_view_model.dart`, `screens/call_screen.dart` | `CallViewModel.end()` → `_onRoom()` → `_endLocal()` → `_CallBodyState._onVmChanged()` | `status: 'ended'` → 양쪽 폰이 snapshots로 받음 → 학생은 `_openSummary()`, 담당자는 2초 뒤 `_returnToWaiting()` |

화살표 요약: (학생 폰) `ready` → [말하기 시작] → `_startListening()` → `_onText()` → [전송] 또는 5초 침묵 → `_finishTurn()` → `translate()`(AI) → `sendMessage()`(트랜잭션) → (담당자 폰) `watchMessages` snapshots → `_onMessages()` → `_drainQueue()` → `speak()` → `acknowledge()`(turn → staff) → `_checkMyTurn()` → `ready` … 반복 → `end()` → `status 'ended'` → 양쪽 `_onRoom()` → `_endLocal()`

- 차례 규칙: `calls.turn`이 기준이다. turn을 바꾸는 곳은 `acknowledgeTurn` 트랜잭션 하나뿐이다(상대 음성 재생을 마친 폰이 turn을 자기로 바꿈). 재생을 마치기 전에는 `pendingMessageId`가 남아 있어 누구도 말할 수 없다.
- 상태(`CallState`): `connecting` → `playing`(안내) → `waitingOther` → `ready` → `listening` → `translating` → `waitingOther` → (상대 폰) `playing` → … → `ended`
- 언어: 학생은 영어(`en_US`)로 말하고 한국어로 번역된다. 담당자는 한국어(`ko_KR`)로 말하고 영어로 번역된다(`_myLang`, `_otherLang`, `_myLocaleId`). 말풍선은 보는 사람 언어로 한 줄만 보인다.
- 실패 복구: 번역·저장·재생 확인이 실패하면 `_fail()`이 오류 문구와 `_retryAction`을 남기고, 화면의 [다시 시도]가 `retry()`로 같은 단계를 다시 한다.

#### 4-4. 통화요약 `[흐름:통화요약 N]`

| 단계 | 파일 | 함수 | 하는 일 |
|---|---|---|---|
| 1 | `screens/call_screen.dart` | `_CallBodyState._openSummary()` | `await Navigator.push<String>(CallSummaryScreen(callId: ...))` |
| 2 | `screens/call_summary_screen.dart` | `initState()` → `_load()` | `CallRepository.getMessages` → `TranslationRepository.summarize(messages, lang: 'en')` |
| 3 | `repositories/api_translation_repository.dart` | `ApiTranslationRepository.summarize()` | 5개 키(eligibility, documents, formLocation, submitMethod, deadline) JSON만 답하라는 프롬프트 → `AiTextService.ask` → ``` 표시 제거 → `jsonDecode` → `CallSummary.fromJson` |
| 4 | `screens/call_summary_screen.dart` | `_load()`의 `setState`, `_aiError()`, `_retry()` | 성공 → 요약 5줄 / 실패 → 오류 문구 + [다시 시도] |
| 5 | 같은 파일 | `_openFormWork()` | `await Navigator.push<String>(FormWorkScreen(callId: ...))`. [홈으로] → `Navigator.pop(context, 'home')` |

#### 4-5. 신청서작성 `[흐름:신청서작성 N]`

| 단계 | 파일 | 함수 | 하는 일 |
|---|---|---|---|
| 1 | `viewmodels/call_view_model.dart`, `repositories/demo_form_repository.dart`, `widgets/form_live_panel.dart` | `CallViewModel._updateForm()` → `FormRepository.updateFromMessage()` | 통화 중 담당자 발화의 키워드(재학증명서, 12월, 이메일 등)로 칸 채움(`'fields.xxx'` update, `source: 'call'`) → `watchForm` → `FormLivePanel`이 새 칸을 2초 강조 |
| 2 | `screens/form_work_screen.dart`, `viewmodels/application_view_model.dart` | `ApplicationViewModel.start()` | `watchForm` listen, `watchCall(callId).first`로 장학금 찾기, `FormRepository.findForm`(양식 찾기 3단계를 `async*`로 진행) |
| 3 | `viewmodels/application_view_model.dart` | `startReview()` → `_ask()` → `_startListening()` → `_onText()` → `_finishListening()` | 신청 사유 질문 음성 → 듣기(5초 침묵 종료, 10초 무응답이면 다시 질문) |
| 4 | 같은 파일 | `_polish()`, `retryPolish()`, `retell()` | `TranslationRepository.polishReason`(AI: 학생이 말한 내용만으로 한국어 정리 + 영어 역번역 JSON) → `ReasonDraft` → `preview` |
| 5 | `screens/form_work_screen.dart` | `_confirm()` → `ApplicationViewModel.confirm()` → `_openReview()` | 다른 빈 칸 `validate()` → `FormRepository.saveStudentAnswers`(`source: 'student'`, `status: 'drafted'`) → `await Navigator.push<String>(FormReviewScreen)` |
| 6 | `screens/form_review_screen.dart`, `services/form_fill_service.dart` | `_load()` → `FormRepository.buildFile()` → `FormFillService.fillBytes()/saveFile()` | 원본 PDF 양식에 값 채움 → 파일 저장 → `status: 'ready'` → `setState` 미리보기 |
| 7 | `screens/form_review_screen.dart`, `screens/form_edit_screen.dart` | `_edit()`, `_FormEditScreenState._save()` | `await Navigator.push<Map<String, String>>(FormEditScreen(values: _values))` → `Navigator.pop<Map<String, String>>(context, changed)` → `saveStudentAnswers` → `_load()`로 PDF 다시 생성 |
| 8 | `screens/form_review_screen.dart` | `_share()`, `_openSummary()` | `SharePlus` 공유 시트. [통화 요약]에서 `'home'`을 돌려받으면 `pop 'home'` |

화살표 요약: 통화 중 `_updateForm()` → `updateFromMessage()` → Firestore update → `watchForm` → `FormLivePanel` / 요약 후 `FormWorkScreen` → `start()` → `startReview()` → 음성 → `_polish()`(AI) → `confirm()` → `saveStudentAnswers()` → `FormReviewScreen._load()` → `buildFile()`(PDF) → `_edit()`(push/pop Map 왕복) → `_share()`

### 5. 화면 구성과 이동 [화면이동]

#### 화면 목록 (8개 + 시작 분기)

| 화면(파일) | 클래스 | 받는 값(생성자) | 돌려주는 값(pop) | 상태관리 |
|---|---|---|---|---|
| `main.dart` | `_StartScreen` | 없음 | 없음 (상태로 첫 화면 결정) | `watch<ProfileViewModel>` |
| `home_screen.dart` | `HomeScreen` | 없음 | - | `setState(_currentTab)` + `HomeViewModel` |
| `scholarship_inquiry_screen.dart` | `ScholarshipInquiryScreen` | 없음 | `'home'` 전달 | `ScholarshipInquiryViewModel` + Form |
| `staff_waiting_screen.dart` | `StaffWaitingScreen` | `departmentId` | - (담당자 첫 화면) | `StaffWaitingViewModel` |
| `call_screen.dart` | `CallScreen` | `callId`, `role` | 학생: `'home'` 전달 / 담당자: 값 없이 pop | `CallViewModel` + `addListener` |
| `call_summary_screen.dart` | `CallSummaryScreen` | `callId` | `'home'` | `setState` |
| `form_work_screen.dart` | `FormWorkScreen` | `callId` | `'home'` 전달 | `ApplicationViewModel` + Form |
| `form_review_screen.dart` | `FormReviewScreen` | `callId` | `'home'` 전달 | `setState` |
| `form_edit_screen.dart` | `FormEditScreen` | `values`(Map) | 바뀐 값 `Map<String, String>` | `setState` + Form |

#### 이동 경로 다이어그램

```mermaid
flowchart TD
  START["_StartScreen (main.dart)"] -->|"상태 분기: 학생"| HOME["HomeScreen"]
  START -->|"상태 분기: 담당자"| WAIT["StaffWaitingScreen"]
  HOME -->|"push"| INQ["ScholarshipInquiryScreen"]
  INQ -->|"push&lt;String&gt; role student"| CALL["CallScreen"]
  WAIT -->|"push role staff"| CALL
  CALL -->|"push&lt;String&gt;"| SUM["CallSummaryScreen"]
  SUM -->|"push&lt;String&gt;"| WORK["FormWorkScreen"]
  WORK -->|"push&lt;String&gt;"| REVIEW["FormReviewScreen"]
  REVIEW -->|"push&lt;Map&gt;"| EDIT["FormEditScreen"]
  REVIEW -->|"push&lt;String&gt;"| SUM
```

글로 된 화살표 버전:

- `_StartScreen` →(상태 분기, push 아님) `HomeScreen`(학생) / `StaffWaitingScreen`(담당자)
- `HomeScreen` → `ScholarshipInquiryScreen` → `push<String>` → `CallScreen(role: 'student')`
- `StaffWaitingScreen` → `push` → `CallScreen(role: 'staff')` → 종료 2초 뒤 `pop` (`_returnToWaiting()`)
- `CallScreen`(학생) → `CallSummaryScreen` → `FormWorkScreen` → `FormReviewScreen` → `push<Map<String, String>>` → `FormEditScreen` → `pop<Map<String, String>>(changed)`
- 어느 화면에서든 [홈으로] → `pop(context, 'home')` → 부모 화면이 `if (result == 'home') Navigator.pop(context, 'home');`로 위로 전달 → 홈까지 돌아감

#### 화면 간 데이터 전달 방식

1. **생성자 인자**: `MaterialPageRoute(builder: (_) => CallScreen(callId: callId, role: 'student'))`처럼 필요한 값만 넘긴다. 예: `callId`, `role`, `departmentId`, `values`
2. **pop 반환값**: `final result = await Navigator.push<String>(...)` → 자식이 `Navigator.pop(context, 'home')`. 예: `'home'`, `Map<String, String>`(신청서 수정)
3. **Provider 공유**: Repository는 `main.dart`에서 `Provider<T>.value`로 등록하고 화면은 `context.read<T>()`로 꺼낸다. 프로필(`ProfileViewModel`)은 앱 전체에서 읽는다.
4. **Firestore 공유(두 폰 사이)**: 학생 폰과 담당자 폰은 화면 전달이 아니라 `calls/{callId}` 문서와 `snapshots()`로 데이터를 주고받는다.
5. **쓰지 않는 방식**: `pushNamed`, `onGenerateRoute` 같은 이름 기반 라우트는 쓰지 않는다(`CLAUDE.md` 규칙). `MaterialApp`은 `home:` 하나다.

### 6. 상태관리 [상태관리]

#### 어떤 상태를 어디서 들고 있나

| 상태 변수 | 보유 클래스(파일) | 바꾸는 함수 | 반응하는 위젯 |
|---|---|---|---|
| `_profile`, `_isLoading`, `_isLoaded`, `_loadFailed`, `_errorMessage` | `ProfileViewModel` | `load()` | `_StartScreen` |
| `_featured`, `_searchResults`, `_isLoading` | `HomeViewModel` | `loadFeatured()`, `search()`, `clearSearch()` | `_HomeTab`, `_SearchTab` (`Consumer<HomeViewModel>`) |
| `_scholarship`, `_contact`, `_isLoading`, `_isStarting` | `ScholarshipInquiryViewModel` | `lookup()`, `startCall()` | `_InquiryBodyState.build()` |
| `_requests`, `_department`, `_isAccepting` | `StaffWaitingViewModel` | `start()`(listen 콜백), `accept()` | `_WaitingBody.build()` |
| `_state`(`CallState`), `_room`, `_messages`, `_currentText`, `_error`, `_seconds`, `_muted`, `_form` | `CallViewModel` | `_onRoom()`, `_onMessages()`, `startSpeaking()`, `_onText()`, `_finishTurn()`, `_drainQueue()`, `toggleMute()`, `retry()`, `end()` | `_CallBodyState.build()`, `_onVmChanged()`(addListener) |
| `_form`, `_stepsDone`, `_reviewState`(`ReviewState`), `_draft`, `_currentText`, `_reviewError` | `ApplicationViewModel` | `start()`, `startReview()`, `_polish()`, `confirm()` 등 | `_FormWorkBodyState.build()` |
| `_currentTab` | `_HomeScreenState` | `setState` (BottomNavigationBar onTap) | `IndexedStack` |
| `_summary`, `_isLoading`, `_errorMessage` | `_CallSummaryScreenState` | `_load()`, `_retry()` | 요약 화면 |
| `_path`, `_values`, `_version`, `_isLoading` | `_FormReviewScreenState` | `_load()`, `_edit()` | PDF 미리보기 |
| `_highlighted` | `_FormLivePanelState` | `didUpdateWidget()` + `Timer` 안의 `setState` | 신청서 패널 강조 |

#### setState와 Provider를 각각 어디서 왜 썼나

- **setState**: 한 화면 안에서만 쓰는 단순한 상태. 예: 탭 번호(`_currentTab`), 통화 요약·PDF 검토 화면의 한 번 로드(`_load()`), 수정 화면 입력. 다른 화면과 나눌 필요가 없어서 StatefulWidget 안에 둔다.
- **ChangeNotifier + Provider**: 상태가 복잡하거나, 비동기·스트림·타이머가 얽히거나, 여러 위젯이 같이 봐야 할 때. 예: 통역 통화(`CallViewModel`), 신청서 작업(`ApplicationViewModel`), 담당자 대기(`StaffWaitingViewModel`), 앱 전체 프로필(`ProfileViewModel`). 로직을 위젯 밖으로 빼서 화면은 그리기만 한다(MVVM).
- **수명**: 화면용 ViewModel은 그 화면 `build()`의 `ChangeNotifierProvider(create: ...)`로 만든다 → 화면이 닫히면 `dispose()`가 불려 `_disposed = true`, 구독·타이머 취소. `ProfileViewModel`만 `main.dart`에서 만들어 앱 전체에서 산다.
- **watch와 read**: `build()` 안에서는 `context.watch<T>()`(바뀌면 다시 그림), 버튼 콜백·`initState`에서는 `context.read<T>()`(한 번 읽기만).

#### 상태 변경 → build() 재실행 주기

1. 사용자 이벤트 또는 비동기 결과(await 응답, Stream `listen` 콜백, `Timer`)가 온다.
2. ViewModel이 private 상태 변수를 바꾸고 `notifyListeners()`를 부른다. (setState 화면은 `setState(() { ... })`)
3. Provider가 `context.watch<T>()`로 구독 중인 위젯(또는 `Consumer<T>`)을 dirty로 표시한다.
4. 다음 프레임에 그 위젯의 `build()`가 다시 실행된다.
5. await 뒤에는 `if (!mounted) return;`(화면)과 `if (_disposed) return;`(ViewModel)로 이미 닫힌 화면을 건드리지 않는다.

- 예외: 화면 이동은 ViewModel이 할 수 없으므로, `CallScreen`은 `initState`에서 `_vm.addListener(_onVmChanged)`로 상태를 듣다가 `CallState.ended`가 되면 한 번만 `Navigator.push`한다.

### 7. AI 기능 동작 방식 [AI]

AI는 Gemini 하나를 두 경로(텍스트, 음성)로 쓴다. 모델 이름은 `services/gemini_models.dart` 한 곳에 있다.

| 기능 | 화면 → 상태 | Repository | Service(HTTP) |
|---|---|---|---|
| 통역 번역 | `CallViewModel._sendCurrent()` | `ApiTranslationRepository.translate()` | `AiTextService.ask()` → `gemini-3.5-flash-lite` `generateContent` |
| 통화 요약 | `_CallSummaryScreenState._load()` | `ApiTranslationRepository.summarize()` | 같음 |
| 신청 사유 정리 | `ApplicationViewModel._polish()` | `ApiTranslationRepository.polishReason()` | 같음 |
| AI 음성 [강의 밖] | `CallViewModel._playIntro()`, `_drainQueue()`, `ApplicationViewModel._ask()` | `ApiVoiceRepository.speak()` | `VoiceService.speak()` → `gemini-3.8-flash-tts` (base64 PCM → WAV) → `audioplayers` |
| 신청서 칸 채우기 | `CallViewModel._updateForm()` | `DemoFormRepository.updateFromMessage()` | **AI 아님.** 담당자 원문 키워드 규칙 |

#### 순서

1. **요청 구성**
   - 번역: `translate()` 프롬프트는 "번역 엔진이다, 번역문만 출력하라, 질문에 답하지 마라" + 문장 하나. 이전 대화는 보내지 않는다.
   - 요약: `summarize()`가 대화 전체를 `학생: 원문 (번역: …)` 줄로 이어 붙이고, 5개 키 JSON만 답하게 한다. 대화에 없는 항목은 빈 문자열.
   - 신청 사유: `polishReason()`은 "학생이 말하지 않은 사실은 쓰지 마"라고 지시하고 `{korean, backTranslation}` JSON으로 받는다.
2. **호출**: `AiTextService.ask(prompt, {maxOutputTokens = 300})` → `http.post('…/models/gemini-3.5-flash-lite:generateContent', headers: x-goog-api-key, body: jsonEncode({contents, generationConfig: {maxOutputTokens, thinkingConfig: {thinkingLevel: 'minimal'}}}))` → `.timeout(20초)`. 키는 `String.fromEnvironment('GEMINI_API_KEY')`로 실행 때 주입되고, 저장소에는 없다.
3. **응답 파싱**: `statusCode != 200`이면 `geminiError(response)`가 `AiApiException(kind)`을 던진다 (`invalidKey` 400·401 / `blocked` 403 / `quota` 429 / `model` 404). 성공하면 `jsonDecode` → `candidates[0].content.parts`의 text (`gemini_response.dart`). 요약·사유는 `_decodeObject()`가 ``` 코드 블록 표시를 지우고 `jsonDecode` → `fromJson`.
4. **번역 검사** [강의 밖]: `ApiTranslationRepository.isTranslationValid()`가 결과를 폰 안에서 검사한다. 빈 답·원문 그대로·목표 언어와 다른 글자(영어로 번역해야 하는데 한글 30% 이상 등)면 "목표 언어로 번역만 다시 하라"를 덧붙여 **한 번 더** 요청한다. 두 번 다 실패하면 오류 → 통화 화면 [다시 시도].
5. **음성** [강의 밖]: `VoiceService.speak()`가 `responseModalities: ['AUDIO']`로 요청 → `inlineData.data`(base64 PCM)를 `base64Decode` → `_pcmToWav()` → `audioplayers` 재생 → 재생이 끝나면 `Completer` 완료. 음성을 받는 중에 `stop()`되면 세대 번호(`_generation`)로 알아채고 재생하지 않는다.
6. **화면 반영과 오류**: ViewModel이 결과를 상태에 넣고 `notifyListeners()`(요약 화면은 `setState`). 로딩은 `CallState.translating`, `ReviewState.polishing`, `_isLoading`. 오류는 `_aiError()`가 `TimeoutException` / `AiApiException.kind`별로 `AppStrings` 문구(`aiTimeout`, `aiNoKey`, `aiKeyInvalid`, `aiKeyBlocked`, `aiBusy`, `aiModelNotFound`)를 고른다.

화살표 요약: [전송]/침묵 감지 → ViewModel(로딩 상태 + `notifyListeners()`) → Repository(프롬프트 구성) → `AiTextService.ask()`(`http.post`) → `await` 응답 → `statusCode` 확인 → `jsonDecode` → 번역 검사(실패 시 1회 재시도) → ViewModel 상태 갱신 → `notifyListeners()` → `build()` 재실행

### 8. 예상 문제 & 모범답안 (서술형)

#### Q1. 앱 전체 구조를 설명하시오

🔎 `[구조]` `[수업:7장 Provider MVVM]`

**한 줄 결론**: View(screens) → ViewModel(ChangeNotifier) → Repository(abstract + 구현) → Service(외부 호출) → Model의 MVVM 계층이고, `main.dart`의 `MultiProvider`가 계층을 연결한다.

**본문**: `cain/lib`는 `models`, `services`, `repositories`, `viewmodels`, `screens`, `widgets`로 나뉜다. 화면은 그리기와 입력만 맡고, 상태와 로직은 `CallViewModel`, `ApplicationViewModel` 같은 `ChangeNotifier`가 맡는다. ViewModel은 `TranslationRepository`, `CallRepository` 같은 abstract 계약에 요청하고, 실제 외부 호출은 `AiTextService`(Gemini HTTP), `CloudCallService`(Firestore), `SpeechService`(음성 인식)가 한다. Repository는 Service가 돌려준 Map을 `fromJson`으로 Model 객체로 바꾼다. `main()`은 `bool.fromEnvironment('CAIN_DEMO')`로 `ApiTranslationRepository`와 `DemoTranslationRepository` 중 하나를 골라 `Provider<T>.value`로 등록하고, 화면은 `context.read<T>()`로만 꺼낸다. 역할은 `CAIN_ROLE`로 정해지고, `_StartScreen`이 `ProfileViewModel` 상태를 보고 홈 또는 담당자 대기 화면을 고른다.

**빠뜨리기 쉬운 포인트**: ① 구현 교체가 `main.dart` 한 곳에서 일어난다 ② 요약·PDF 검토 화면은 일부러 ViewModel 없이 `setState`를 쓴다

#### Q2. AI 통역 통화의 실행 흐름을 처음부터 끝까지 설명하시오

🔎 `[흐름:통역통화 1]` ~ `[흐름:통역통화 8]` `[수업:8장 실시간통신]`

**한 줄 결론**: 두 폰이 Firestore `calls/{callId}`의 `turn`을 기준으로 무전기처럼 번갈아 말한다. 말한 폰이 듣기 → AI 번역 → 트랜잭션 저장을 하고, 상대 폰이 snapshots로 받아 AI 음성으로 재생한 뒤 `acknowledge` 트랜잭션으로 차례를 가져온다.

**본문**: 학생이 장학금 문의 화면에서 통화를 요청하면 `createCall()`이 `status: 'calling'`, `turn: 'student'` 문서를 만든다. 담당자 폰의 `StaffWaitingViewModel`은 `watchIncoming()` 스트림으로 요청을 받고, [받기]를 누르면 `accept()` 트랜잭션이 `status: 'talking'`으로 바꾼 뒤 `CallScreen(role: 'staff')`로 이동한다. 두 폰의 `CallViewModel.start()`는 `watchCall`, `watchMessages`를 listen한다. `_onRoom()`이 `talking`을 받으면 안내 음성을 재생하고 `markReady`로 준비를 알린다. 양쪽이 준비되고 내 차례면 상태가 `ready`가 되어 [말하기 시작] 버튼이 나온다. 누르면 `_startListening()`이 음성 인식을 시작하고, [전송]을 누르거나 5초 동안 새 단어가 없으면 `_finishTurn()`이 `translate()`로 번역해 `sendMessage()` 트랜잭션으로 저장한다. 상대 폰은 `_onMessages()`에서 새 메시지를 큐에 넣고 `_drainQueue()`가 번역문을 음성으로 재생한 뒤 `acknowledge()`로 `turn`을 자기로 바꾼다. [종료]는 `status: 'ended'`를 저장하고, 양쪽 `_onRoom()`이 받아 학생은 요약 화면, 담당자는 대기 화면으로 간다.

**빠뜨리기 쉬운 포인트**: ① turn을 바꾸는 곳은 재생 확인 트랜잭션 하나다 ② 화면 이동은 ViewModel이 아니라 화면의 `addListener(_onVmChanged)`에서 한다 ③ 실패하면 `_retryAction`이 남아 [다시 시도]로 같은 단계를 반복한다

#### Q3. 화면 구성과 화면 이동, 데이터 전달 방식을 설명하시오

🔎 `[화면이동]` `[수업:4장 상태관리]`

**한 줄 결론**: 화면 8개를 `Navigator.push(MaterialPageRoute)`로 쌓고, 값은 생성자로 넘기며, 결과는 `pop<T>`로 돌려받는다.

**본문**: `MaterialApp`은 `home: _StartScreen` 하나이고, `_StartScreen`은 역할에 따라 `HomeScreen` 또는 `StaffWaitingScreen`을 반환한다(이동이 아니라 상태 분기). 학생은 `HomeScreen` → `ScholarshipInquiryScreen` → `CallScreen(callId, role: 'student')` → `CallSummaryScreen(callId)` → `FormWorkScreen(callId)` → `FormReviewScreen(callId)` 순으로 push한다. 신청서 수정은 `await Navigator.push<Map<String, String>>(FormEditScreen(values: _values))`로 열고, 수정 화면이 `Navigator.pop(context, changed)`로 바뀐 값을 돌려준다. [홈으로]는 `pop(context, 'home')`이고, 부모가 `if (result == 'home') Navigator.pop(context, 'home');`로 위로 전달해 홈까지 돌아간다. 두 폰 사이 데이터는 화면 전달이 아니라 Firestore 스트림으로 주고받는다.

#### Q4. 상태관리 방식과 상태 변화가 화면에 반영되는 과정을 설명하시오

🔎 `[상태관리]` `[수업:7장 Provider MVVM]`

**한 줄 결론**: 복잡한 상태는 `ChangeNotifier` ViewModel + `ChangeNotifierProvider`, 한 화면 안의 단순한 상태는 `setState`로 관리한다.

**본문**: 예를 들어 `CallViewModel`은 `_state`, `_messages`, `_currentText` 같은 private 변수와 getter를 갖는다. 음성 인식 결과가 오면 `_onText()`가 `_currentText`를 바꾸고 `notifyListeners()`를 부른다. `_CallBody`는 `context.watch<CallViewModel>()`로 구독 중이라 다음 프레임에 `build()`가 다시 실행되어 자막이 바뀐다. ViewModel은 `CallScreen.build()`의 `ChangeNotifierProvider(create: ...)`로 만들어져 화면이 닫히면 `dispose()`에서 `_disposed = true`, 스트림·타이머를 취소한다. await 뒤에는 `if (_disposed) return;`, 화면은 `if (!mounted) return;`으로 닫힌 화면을 건드리지 않는다. 버튼 콜백에서는 `context.read<T>()`로 재빌드 구독 없이 함수만 부른다.

#### Q5. AI 기능이 어떻게 동작하는지 설명하시오

🔎 `[AI]` `[수업:5장 생성형AI]` `[수업:6장 비동기HTTP]`

**한 줄 결론**: Repository가 프롬프트를 만들고 `AiTextService.ask()`가 Gemini에 `http.post`로 보내 JSON 응답에서 텍스트를 꺼낸다. 음성은 `VoiceService`가 같은 API로 오디오를 받아 재생한다.

**본문**: 통역은 `ApiTranslationRepository.translate()`가 "번역문만 출력하라"는 지시와 문장 하나로 프롬프트를 만든다. `AiTextService.ask()`는 `x-goog-api-key` 헤더와 `jsonEncode` body로 `gemini-3.5-flash-lite`의 `generateContent`를 부르고 20초 `timeout`을 건다. `statusCode`가 200이 아니면 `AiApiException`을 던지고, 성공하면 `jsonDecode`로 `candidates[0].content.parts`의 텍스트를 꺼낸다. 번역 결과는 목표 언어 글자인지 검사해 실패하면 한 번 더 요청한다. 요약과 신청 사유는 JSON으로만 답하게 하고 `jsonDecode` → `CallSummary.fromJson` / `ReasonDraft.fromJson`으로 바꾼다. 오류는 ViewModel의 `_aiError()`가 타임아웃·키 오류·사용량 초과 문구로 바꿔 화면에 보여 준다. 신청서 칸 채우기는 AI가 아니라 `DemoFormRepository`의 키워드 규칙이다.

#### Q6. 비동기 처리와 에러 처리를 어떻게 했는지 설명하시오

🔎 `[비동기]` `[수업:6장 비동기HTTP]`

**한 줄 결론**: `async/await` + `try/catch/finally`로 로딩·오류 상태를 관리하고, await 뒤에는 `mounted`/`_disposed`를 확인한다.

**본문**: `_CallSummaryScreenState._load()`는 `try`에서 `getMessages()`와 `summarize()`를 await하고, `if (!mounted) return;` 뒤 `setState`로 요약을 넣는다. `catch`에서는 `_aiError()`로 오류 문구를 고르고, `finally`에서 `if (mounted)` 로딩을 끈다. ViewModel은 `if (_isLoading || _disposed) return;`으로 중복 요청을 막는다. 통역 통화는 실패한 단계 함수를 `_retryAction`에 남겨 [다시 시도]가 그 함수를 다시 부른다. 네트워크 호출에는 모두 `.timeout(20초)`가 있다.

#### Q7. 실시간 통신(Firestore Stream)을 어디서 어떻게 썼는지 설명하시오

🔎 `[통신]` `[수업:8장 실시간통신]`

**한 줄 결론**: `snapshots()` Stream을 `listen`해 두 폰이 같은 통화방 상태를 실시간으로 공유한다.

**본문**: `CloudCallService`가 `calls` 문서·쿼리의 `snapshots()`를 돌려주고, `FirebaseCallRepository`가 `.map()`으로 `CallRoom.fromDoc` / `CallMessage.fromDoc` 목록으로 바꾼다. `StaffWaitingViewModel`은 `watchIncoming()`(부서 + `status == 'calling'`)을 listen해 요청 목록을 갱신하고, `CallViewModel`은 `watchCall()`, `watchMessages()`, 학생은 `watchForm()`까지 listen한다. 구독은 `StreamSubscription`으로 저장했다가 `dispose()`에서 `cancel()`한다. 차례가 꼬이지 않도록 받기·발화 저장·재생 확인은 `runTransaction`으로 처리한다.

#### Q8. 왜 abstract Repository + Demo/Api 구현 구조를 택했는지 설명하시오

🔎 `[구조]` `[수업:7장 Provider MVVM]`

**한 줄 결론**: 화면·ViewModel 코드를 바꾸지 않고 실행 옵션 하나로 구현을 바꾸기 위해서다.

**본문**: `TranslationRepository`는 `translate`, `summarize`, `polishReason` 계약만 정의한다. `ApiTranslationRepository`는 Gemini를 부르고, `DemoTranslationRepository`는 정해진 답을 돌려준다. `main()`이 `CAIN_DEMO` 값으로 하나를 골라 `Provider<TranslationRepository>.value`로 등록하므로, `CallViewModel`은 어떤 구현인지 모른 채 같은 코드로 동작한다. 시연에서는 통화는 Api, 신청서 칸 채우기(`DemoFormRepository`)와 장학금 데이터(`DemoScholarshipRepository`)는 Demo를 쓴다. 테스트도 `Fake` 구현을 넣어 실제 API 없이 통화 흐름을 검사한다(`test/call_language_test.dart`).

#### Q9. 신청서 작성 기능의 흐름을 설명하시오

🔎 `[흐름:신청서작성 1]` ~ `[흐름:신청서작성 8]` `[입력검증]`

**한 줄 결론**: 통화 중 담당자 발화로 칸을 채우고, 통화 후 신청 사유를 말로 받아 AI로 정리한 뒤, 원본 PDF 양식에 채워 수정·공유한다.

**본문**: 통화 시작 때 `initFromProfile()`이 프로필 6칸을 채운다. 통화 중 학생 폰의 `_updateForm()`이 발화마다 `updateFromMessage()`를 불러 키워드(재학증명서, 12월, 이메일 등)로 칸을 채우고, `FormLivePanel`이 `watchForm` 스트림으로 새 칸을 강조한다. 요약 후 `FormWorkScreen`에서 `ApplicationViewModel.start()`가 양식 찾기 3단계를 보여 주고, `startReview()`가 질문 음성 → 듣기 → `_polish()`(AI 정리 + 역번역)를 진행한다. 다른 빈 칸은 `Form` + `validator`로 받고 `_formKey.currentState!.validate()` 뒤 `confirm()`이 `saveStudentAnswers()`로 저장한다. `FormReviewScreen._load()`는 `buildFile()`로 원본 PDF에 값을 채워 미리보기하고, 수정은 `push<Map<String, String>>` / `pop` 왕복, 공유는 `SharePlus`로 한다.

#### Q10. 앱이 시작되어 첫 화면이 결정되는 과정을 설명하시오

🔎 `[흐름:앱시작 1]` ~ `[흐름:앱시작 5]`

**한 줄 결론**: `main()`이 Firebase 초기화와 구현 선택을 마치고 `MultiProvider`를 띄우면, `_StartScreen`이 `ProfileViewModel` 상태에 따라 홈 또는 담당자 대기 화면을 반환한다.

**본문**: `main()`은 `WidgetsFlutterBinding.ensureInitialized()`, `await Firebase.initializeApp()` 뒤 `CAIN_DEMO`로 Repository를 고르고 `runApp(MultiProvider(...))`를 부른다. `ProfileViewModel`은 `create`에서 `load(kAppLang)`을 시작하고, `ProfileRepository.load()`는 익명 로그인 뒤 `kAppRole`에 맞는 시연용 프로필을 돌려준다. `_StartScreen.build()`는 `context.watch<ProfileViewModel>()`로 로딩 중이면 진행 표시, 실패면 `_LoadErrorView`(다시 시도), 담당자면 `StaffWaitingScreen(departmentId)`, 학생이면 `HomeScreen`을 반환한다. 가입·역할 선택 화면 없이 `--dart-define=CAIN_ROLE=staff` 실행 옵션으로 역할이 정해진다.

#### Q11. `CallViewModel`의 역할과 `CallState`를 설명하시오

🔎 `[상태관리]` `[흐름:통역통화 4]` ~ `[흐름:통역통화 7]`

**한 줄 결론**: 한 폰의 통역 통화 상태 기계다. `CallState`는 `connecting`, `ready`, `listening`, `translating`, `waitingOther`, `playing`, `ended` 7개다.

**본문**: `connecting`은 통화방을 기다리는 중, `playing`은 안내 음성이나 상대 번역문 재생 중, `waitingOther`는 상대 차례이거나 대기 중, `ready`는 내 차례라 [말하기 시작]을 누를 수 있는 상태, `listening`은 음성 인식 중, `translating`은 번역·저장 중, `ended`는 종료다. `_onRoom()`, `_onMessages()`가 스트림 값을 받아 상태를 바꾸고, `_checkMyTurn()`이 양쪽 준비·내 차례·대기 발화 없음이 모두 맞을 때만 `ready`로 바꾼다. 화면의 `_stateLabel()`은 상태에 맞는 문구를, 버튼은 상태에 맞는 동작(`startSpeaking`, `finishSpeaking`, `retry`, `end`)을 보여 준다.

### 9. 참고 (코드에서 확인한 사실)

- 홈 화면의 서비스 카드·AI 질문 카드·검색 결과·설정 탭 언어 목록은 **[시연 고정]** 모양만 남았고 누르면 아무 동작도 하지 않는다. 동작하는 것은 장학금 문의 카드와 검색 입력(목록 필터)뿐이다.
- `AppStrings`는 한국어·영어 두 언어다. 학생 화면은 `kStudentLang`('en'), 담당자 화면은 'ko'로 고정이다.
- 테스트: `flutter test` (실제 Gemini를 부르는 `live_translation_test.dart`는 키가 없으면 건너뜀)

### 10. 실제 구현 vs 시연용 목업 [시연 고정]

| 구분 | 내용 | 코드 |
|---|---|---|
| **실제 동작** | 익명 로그인 | `CloudCallService.signInAnonymously()` ← `ProfileRepository.load()` |
| | Firestore 통화방: 요청·받기·차례·발화·재생 확인(트랜잭션), 담당자 대기 목록 실시간 | `cloud_call_service.dart`, `firebase_call_repository.dart` |
| | 폰 음성 인식(학생 `en_US` / 담당자 `ko_KR`), 5초 침묵 자동 전송, 10초 무응답 처리 | `SpeechService`, `CallViewModel._startListening/_onText/_onNoSpeech` |
| | Gemini 번역·통화 요약·신청 사유 정리 (`CAIN_DEMO=true`면 Demo로 교체) | `ApiTranslationRepository` → `AiTextService.ask()` |
| | Gemini 음성(TTS) 재생 → 재생이 끝난 뒤 `acknowledge`로 차례 넘김 | `VoiceService.speak()`, `CallViewModel._drainQueue()` |
| | 번역 결과 언어 검사 + 1회 재시도 | `ApiTranslationRepository.isTranslationValid()` |
| | 학교 원본 양식 PDF 좌표 채우기, 미리보기, 수정 뒤 재생성, 공유 | `FormFillService`, `FormReviewScreen` |
| **코드 안의 목업** | 신청서 칸 채우기: **AI 아님.** 말한 사람의 발화에서 키워드가 들리면 **정해진 문자열**을 넣는다 (예: 담당자 "12월"/"마감" → `12/11 17:00`, 학생 "second-year" → `2학년`) | `DemoFormRepository.updateFromMessage()` |
| | 양식 찾기 3단계: 웹에 접속하지 않고 1.5초마다 체크만 켠다. PDF는 앱 assets 파일 | `DemoFormRepository.findForm()` (`async*`/`yield`) |
| | 장학금 찾기: 링크가 틀려도 데모 장학금 1건 | `DemoScholarshipRepository.findByUrl()` |
| | 프로필·역할·언어 고정 (가입 화면 없음) | `kDemoStudent`·`kDemoStaff`, `kAppRole`, `kStudentLang` |
| | 홈의 다른 카드·검색 결과·설정 탭은 모양만 | `home_screen.dart`의 `onTap: () {}` |
| | 담당자 대기 목록은 최근 10분 요청만 | `FirebaseCallRepository.watchIncoming()` |

발표·시험에서 말할 문장: "AI는 통역·요약·신청 사유 정리 세 곳과 음성에 쓴다. 신청서 칸 채우기와 양식 찾기는 규칙 기반 Demo이고, `FormRepository`로 분리해 두어 Api 구현을 만들면 AI로 바꿀 수 있다."

### 11. 강의 밖 코드 [강의 밖] 와 이유

| 코드 | 왜 썼나 |
|---|---|
| `runTransaction` (`acceptCall`, `sendTurn`, `acknowledgeTurn`) | 두 폰이 동시에 써도 읽기·쓰기가 한 번에 처리되어 차례·순번이 꼬이지 않게 |
| `.timeout(20초)` (HTTP·Firestore 호출) | 응답이 없을 때 무한 대기하지 않고 `TimeoutException` → 오류 문구 |
| `requestGemini()` 재시도 (429·5xx, 1초·2초) | 일시적 서버 오류에서 사용자가 다시 누르지 않아도 되게 |
| `isTranslationValid()` + 1회 재시도 | 번역 대신 원문·다른 언어가 상대에게 가지 않게 |
| ``` 제거 후 `jsonDecode` | AI가 JSON을 코드 블록으로 감싸 보내는 경우 대비 (11장 15쪽의 `responseMimeType`은 쓰지 않음) |
| audioplayers, `Completer`, PCM→WAV (`VoiceService`) | Gemini 음성은 base64 PCM이라 WAV 머리말을 붙여야 재생되고, **재생이 끝난 시점**에 차례를 넘겨야 해서 |
| `_onStatus`에서 다시 듣기, 상태 콜백 바꿔 끼우기 | 안드로이드가 2~3초 침묵에도 듣기를 끝내서, 우리 기준(5초)까지 문장을 이어 붙이려고 |
| `CallScreen`의 `addListener(_onVmChanged)` | ViewModel은 Navigator를 쓸 수 없어서, 화면이 상태를 듣다가 `ended`면 이동 |
| Syncfusion PDF·뷰어, path_provider, share_plus | 학교 원본 양식에 값을 그리고, 저장·미리보기·공유 |
| `FormLivePanel`의 `AnimatedContainer` 강조 | 통화 중 새로 채워진 칸을 2초 동안 보여 주려고 |

강의 안에 있는 것으로 확인한 것(헷갈리기 쉬움): `async*`/`yield`(8장 11쪽), `Timer.periodic`(8장 5쪽), `StreamSubscription.cancel()`(8장 14쪽), `signInAnonymously()`(10장 29쪽), `doc().update({...})`(10장 30쪽), `snapshots()`(10장 32쪽), `if (speechReady) return true;`(9장 26쪽).

### 12. 단답형 빠른 확인

| 질문 | 답 |
|---|---|
| 역할을 정하는 상수 | `kAppRole = String.fromEnvironment('CAIN_ROLE', defaultValue: 'student')` |
| 구현 교체 옵션 | `bool.fromEnvironment('CAIN_DEMO', defaultValue: false)` → `DemoTranslationRepository`·`DemoVoiceRepository` |
| 텍스트 / 음성 모델 | `gemini-3.5-flash-lite` / `gemini-3.8-flash-tts` (`services/gemini_models.dart`) |
| AI 호출 함수 | `AiTextService.ask(String prompt, {int maxOutputTokens = 300})`, 헤더 `x-goog-api-key` |
| 토큰 한도 | 번역 300 / 요약 600 / 신청 사유 400 |
| `CallState` 7개 | `connecting`, `ready`, `listening`, `translating`, `waitingOther`, `playing`, `ended` |
| `ReviewState` 7개 | `idle`, `asking`, `listening`, `polishing`, `preview`, `saving`, `drafted` |
| turn을 바꾸는 곳 | `CallViewModel._drainQueue()` → `CallRepository.acknowledge()` → `CloudCallService.acknowledgeTurn()` 트랜잭션 하나뿐 |
| ready로 바꾸는 곳 | `CallViewModel._checkMyTurn()` 하나뿐 |
| 침묵·무응답 | `_silence` 5초(자동 전송), `_noSpeech` 10초(듣기 중단) |
| 통화 요약 5키 | `eligibility`, `documents`, `formLocation`, `submitMethod`, `deadline` |
| 신청서 칸 출처 | `FormFieldValue.source`: `'profile'` / `'call'` / `'student'` |
| Firestore 상태 | `calls.status`: `'calling'` → `'talking'` → `'ended'`, `form.status`: `'filling'` → `'drafted'` → `'ready'` |
| 화면 수 / ViewModel 수 | 8개 / 6개 (요약·PDF 검토 화면은 ViewModel 없이 `setState`) |
| 첫 화면 결정 | `_StartScreen.build()`가 `ProfileViewModel` 상태로 위젯을 고른다 (push 아님) |
| 'home' 연쇄 pop | `if (result == 'home') Navigator.pop(context, 'home');` |
| 담당자 부서 id | `'contact_student_support'` |
