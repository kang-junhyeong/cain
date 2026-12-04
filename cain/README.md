# Cain

외국인 유학생을 위한 캠퍼스 안내 Flutter 앱

---

## 개발 환경 설정 (Windows · Android Studio 기준)

### 1. 저장소 클론

1. Android Studio 실행
2. 상단 메뉴 `File > New > Project from Version Control` (3번째 항목)
3. `GitHub` 선택
4. GitHub 계정 로그인
5. 저장소 목록에서 `cain` 선택 후 `Clone`

### 2. Flutter SDK 경로 설정 (최초 1회)

`File > Settings` (단축키: `Ctrl + Alt + S`)
→ `Languages & Frameworks > Flutter`
→ Flutter SDK path 입력

### 3. 실행

에뮬레이터 또는 실기기 연결 후 ▶ 버튼 클릭

---

## 장학금 AI 통역 통화 실행 방법

### 1. 비밀 파일 2개 준비 (GitHub에 없음, 팀원에게 따로 받기)

| 파일 | 내용 | 만드는 법 |
|---|---|---|
| `cain/env.json` | `MAPS_API_KEY`, `TMAP_APP_KEY`, `GEMINI_API_KEY` | `cain/env.example.json`을 복사해 값 입력. `GEMINI_API_KEY`는 비워도 됨(Demo 모드) |
| `cain/lib/config/firebase_config.dart` | `firebaseOptions` (apiKey, appId, messagingSenderId, projectId, storageBucket) | 10장 lab10 형식. 팀원에게 받기 |

- 두 파일과 `flutterfire configure` 생성물(`lib/firebase_options.dart`, `android/app/google-services.json`, `firebase.json`)은 `.gitignore`에 있다. **커밋하지 않는다.**

### 2. 실행 명령 (`cain` 폴더에서)

```
flutter pub get
flutter run --dart-define-from-file=env.json
```

### 3. Demo / Api 모드

`GEMINI_API_KEY`가 비어 있으면 Demo, 값이 있으면 Api 구현을 쓴다 (`main.dart`에서 교체).

| 기능 | Demo (키 없음) | Api (키 있음) |
|---|---|---|
| 번역 | 시나리오 대사 키워드로 정해진 번역, 그 외 `[DEMO] 원문` | AI 번역 |
| 통화 요약 | 시나리오 요약 (4개 언어) | AI가 대화 전체를 5항목 JSON으로 요약 |
| 신청 사유 정리 | 정해진 한국어 정리본 + 영어 역번역 | AI 정리 + 역번역 ("말하지 않은 사실은 쓰지 않음") |
| 음성 | 소리 없이 글자 수만큼 '재생 중' | AI 음성 재생 |
| 신청서 칸 채우기 | 항상 Demo (시나리오 키워드) | 같음 |

### 4. Firebase 구성

- 익명 로그인 사용 (콘솔 → Authentication → 로그인 방법 → 익명)
- Firestore 위치 `asia-northeast3`(서울)
- 보안 규칙: `cain/firestore.rules` (기획서 1-5). 배포: `firebase deploy --only firestore:rules --project <프로젝트 ID>`
- 시연 전 데이터 정리와 진행 순서: `기획/시연_체크리스트.md`

### 5. 라이선스 주의

- `syncfusion_flutter_pdf`, `syncfusion_flutter_pdfviewer`: **Syncfusion Community License**(조건 충족 시 무료) 필요
- 한글 폰트 `assets/fonts/NotoSansKR-Regular.ttf`: SIL Open Font License 1.1 (`assets/fonts/OFL.txt`)
- 신청서 양식 `assets/forms/장학금신청서_2026_시연용.pdf`: 시연용으로 만든 양식 (생성 스크립트 `기획/도구/make_form.py`)

---

## Git 작업 흐름

| 작업 | 단축키 (Windows) |
|------|----------------|
| 커밋 | `Ctrl + K` |
| 푸시 | `Ctrl + Shift + K` |
| 풀 | `Ctrl + T` |

수정 → 커밋 → 푸시 순서로 진행

---

## Claude Code CLI 설정 (선택)

Android Studio 내장 터미널에서 Claude AI 사용 가능

### 설치
1. Node.js 설치: https://nodejs.org (LTS 버전)
2. 터미널에서 설치:
```bash
npm install -g @anthropic-ai/claude-code
```
3. 터미널 재시작 후 실행:
```bash
claude
```

---

## 기술 스택

- Flutter / Dart
- Provider (상태 관리)
- SharedPreferences (로컬 저장)
- 4개국어 지원 (한국어 · 영어 · 중국어 · 벵골어)
- Firebase (익명 로그인, Cloud Firestore) — 통역 통화·신청서 공유
- speech_to_text (음성 인식), http (AI 번역·요약·음성)
- audioplayers (AI 음성 재생) [강의 밖]
- Syncfusion PDF·PDF Viewer (원본 양식 채우기·미리보기) [강의 밖]
- share_plus, path_provider (결과 파일 저장·공유) [강의 밖]

---

## 📌 기말 시험용 정리 (Ctrl+F 가이드)

> 이 섹션은 저장소 안의 코드만 근거로 정리했다. 외부 링크는 없다.
> 경로는 모두 `cain/lib/` 기준이다. 예: `viewmodels/call_view_model.dart` = `cain/lib/viewmodels/call_view_model.dart`

### 0. 사용법

1. 이 페이지에서 찾고 싶은 내용의 **태그**(예: `[상태관리]`, `[흐름:통역통화 6]`)를 Ctrl+F로 찾는다.
2. 아래 **1. 검색 색인 표**에 나온 파일을 GitHub에서 연다.
3. 그 파일에서 **같은 태그로 다시 Ctrl+F** → 해당 함수·줄의 주석이 바로 나온다. (모든 Dart 파일 첫머리에 `// ===== [구조] 파일명.dart =====` 블록이 있다)

### 1. 검색 색인 표

| 검색어(태그) | 무엇을 찾나 | 열어볼 파일 | 핵심 코드 이름 |
|---|---|---|---|
| `[구조]` (architecture, layer, MVVM) | 파일·클래스가 계층에서 맡는 역할 | 모든 파일 첫머리, `main.dart` | `main()`, `MultiProvider`, `CainApp`, `_StartScreen` |
| `[화면이동]` (Navigator, push, pop, MaterialPageRoute) | 화면 이동, 생성자로 값 전달, pop 반환값 | `screens/*.dart` | `Navigator.push<String>`, `Navigator.pop(context, 'home')`, `Navigator.push<Map<String, String>>` |
| `[상태관리]` (setState, ChangeNotifier, notifyListeners, Provider, watch, read, Consumer) | 상태 보관·변경·화면 반영 | `viewmodels/*.dart`, `screens/*.dart` | `ChangeNotifierProvider`, `context.watch<T>()`, `context.read<T>()`, `notifyListeners()`, `setState` |
| `[AI]` (Gemini, prompt, LLM, TTS) | AI 호출, 프롬프트 구성, 응답 파싱 | `services/ai_text_service.dart`, `services/chat_api_service.dart`, `services/voice_service.dart`, `repositories/api_translation_repository.dart` | `AiTextService.ask`, `ChatApiService.postChat`, `VoiceService.speak`, `ApiTranslationRepository.translate/summarize/polishReason`, `_decodeObject` |
| `[비동기]` (async, await, Future, Stream, Timer, try, catch, finally, mounted) | 비동기 처리, 로딩·에러 처리 | 거의 모든 ViewModel·화면 | `try/catch/finally`, `if (!mounted) return;`, `_disposed`, `Timer`, `StreamSubscription` |
| `[통신]` (http, JSON, jsonDecode, fromJson, toJson, Firestore, snapshots) | HTTP 요청, JSON 변환, Firestore 읽기·쓰기 | `services/*.dart`, `models/*.dart`, `repositories/*.dart` | `http.post`, `jsonEncode`, `jsonDecode`, `fromJson`, `toJson`, `fromDoc`, `CloudCallService` |
| `[입력검증]` (Form, validator, TextEditingController, GlobalKey) | 입력 폼과 검증 | `screens/assistant_screen.dart`, `sign_up_screen.dart`, `staff_setup_screen.dart`, `scholarship_inquiry_screen.dart`, `form_work_screen.dart`, `form_edit_screen.dart` | `GlobalKey<FormState>`, `_formKey.currentState!.validate()`, `validator:`, `TextEditingController` |
| `[흐름:앱시작 N]` (main, runApp, startup) | 앱 실행 → 첫 화면 결정 (1~6) | `main.dart`, `viewmodels/locale_provider.dart`, `viewmodels/profile_view_model.dart` | `main()`, `LocaleProvider.load()`, `ProfileViewModel.load()`, `_StartScreen.build()` |
| `[흐름:언어선택 N]` (locale, language) | 언어 선택·변경 (1~4) | `screens/language_select_screen.dart`, `screens/home_screen.dart`, `viewmodels/locale_provider.dart` | `_LanguageSelectScreenState._onConfirm()`, `LocaleProvider.setLocale()`, `AppStrings` |
| `[흐름:가입 N]` (sign up, profile, Firebase Auth) | 역할 선택·가입 저장 (1~5) | `screens/role_select_screen.dart`, `sign_up_screen.dart`, `staff_setup_screen.dart`, `viewmodels/profile_view_model.dart`, `repositories/profile_repository.dart` | `_SignUpScreenState._submit()`, `ProfileViewModel.save()`, `ProfileRepository.save()`, `CloudCallService.setUserDoc()` |
| `[흐름:서비스안내 N]` (service guide, S02~S05, S11) | 홈 → 목록 → 상세 → 준비 → 단계 → 완료 (1~6) | `screens/home_screen.dart`, `service_list_screen.dart`, `service_detail_screen.dart`, `pre_visit_screen.dart`, `guide_step_screen.dart`, `completion_screen.dart` | `HomeViewModel.loadFeatured()`, `_PreVisitScreenState._goToSteps()`, `GuideViewModel.next()`, `_GuideStepViewState._complete()` |
| `[흐름:서비스검색 N]` (search) | 홈 검색창 → 결과 목록 (1~3) | `screens/home_screen.dart`, `viewmodels/home_view_model.dart`, `repositories/local_service_repository.dart` | `HomeViewModel.search()`, `HomeViewModel.clearSearch()`, `LocalServiceRepository.search()` |
| `[흐름:AI도우미 N]` (chatbot, assistant, S09) | AI 도우미 질문 → 답변 (1~7) | `screens/assistant_screen.dart`, `viewmodels/assistant_view_model.dart`, `repositories/api_chat_repository.dart`, `repositories/demo_chat_repository.dart`, `services/chat_api_service.dart` | `_AssistantViewState._submit()`, `AssistantViewModel.send()`, `ChatRepository.ask()`, `ChatApiService.postChat()`, `ChatAnswer.fromJson` |
| `[흐름:장학금문의 N]` (scholarship inquiry) | 공지 링크 → 담당 부서 찾기 → 통화 요청 (1~5) | `screens/scholarship_inquiry_screen.dart`, `viewmodels/scholarship_inquiry_view_model.dart` | `ScholarshipInquiryViewModel.lookup()`, `ScholarshipInquiryViewModel.startCall()`, `CallRepository.createCall()` |
| `[흐름:통역통화 N]` (interpretation call, STT, translate, turn) | 담당자 수락 → 듣기 → 번역 → 상대 재생 → 차례 넘김 → 종료 (1~8) | `screens/staff_waiting_screen.dart`, `screens/call_screen.dart`, `viewmodels/call_view_model.dart`, `viewmodels/staff_waiting_view_model.dart` | `CallViewModel.start()`, `_onRoom()`, `_startListening()`, `_finishTurn()`, `_drainQueue()`, `end()` |
| `[흐름:통화요약 N]` (summary) | 통화 종료 → AI 5항목 요약 (1~5) | `screens/call_summary_screen.dart`, `repositories/api_translation_repository.dart` | `_CallSummaryScreenState._load()`, `TranslationRepository.summarize()`, `CallSummary.fromJson` |
| `[흐름:신청서작성 N]` (application form, PDF) | 통화 중 칸 채움 → 신청 사유 → PDF 생성·수정·공유 (1~8) | `widgets/form_live_panel.dart`, `screens/form_work_screen.dart`, `screens/form_review_screen.dart`, `screens/form_edit_screen.dart`, `viewmodels/application_view_model.dart`, `repositories/demo_form_repository.dart`, `services/form_fill_service.dart` | `FormRepository.updateFromMessage()`, `ApplicationViewModel.startReview()`, `_polish()`, `confirm()`, `FormRepository.buildFile()`, `_FormReviewScreenState._edit()` |
| `[수업:2장 Dart]` (class, final, const, getter, factory, named parameter) | Dart 문법 | `models/*.dart` | `factory ...fromJson`, `required this.x`, `get` |
| `[수업:3장 레이아웃]` (Column, Row, Stack, Expanded, Card, ListView) | 위젯 트리 | `screens/*.dart`, `widgets/*.dart`의 `build()` 위 | `Scaffold`, `Column`, `ListView`, `Card` |
| `[수업:4장 상태관리]` (StatefulWidget, setState, initState, dispose, Form, push/pop 데이터 왕복) | StatefulWidget과 화면 간 값 왕복 | `screens/*.dart` | `initState`, `dispose`, `setState`, `Navigator.push<T>` + `pop<T>` |
| `[수업:5장 생성형AI]` (AI API, prompt) | AI API 호출과 로딩·에러 화면 | `services/ai_text_service.dart`, `repositories/api_translation_repository.dart`, `viewmodels/assistant_view_model.dart` | `AiTextService.ask`, 프롬프트 문자열, `_aiError` |
| `[수업:6장 비동기HTTP]` (Future, async, await, http, statusCode, JSON) | HTTP와 JSON 파싱 | `services/*.dart`, `repositories/local_service_repository.dart` | `http.post`, `.timeout`, `statusCode != 200`, `jsonDecode` |
| `[수업:7장 Provider MVVM]` (ChangeNotifier, Provider, Repository) | MVVM 계층, Provider 등록, 구현 교체 | `main.dart`, `viewmodels/*.dart`, `repositories/*.dart` | `MultiProvider`, `Provider<T>.value`, `ChangeNotifierProvider`, abstract `XxxRepository` |
| `[수업:8장 실시간통신]` (Stream, listen, snapshots, speech_to_text, Timer.periodic) | 실시간 데이터(Firestore, 음성 인식) | `services/cloud_call_service.dart`, `services/speech_service.dart`, `viewmodels/call_view_model.dart`(`_startClock()`의 `Timer.periodic`, `dispose()`의 `_clock?.cancel()`) | `snapshots()`, `listen`, `StreamSubscription`, `SpeechService.start`, `Timer.periodic` |

> 참고: 코드의 기존 주석에는 강의 자료 장 번호가 "9장"(음성 인식·장치), "10장"(Firebase), "4주차"처럼 적힌 곳이 있다. 이 정리의 수업 태그(`[수업:2장 Dart]` ~ `[수업:8장 실시간통신]`)는 위 7개 이름만 쓴다. 예: Firestore snapshots와 음성 인식은 `[수업:8장 실시간통신]`으로 검색한다.

### 2. 앱 개요

- **앱 이름**: Cain (`main.dart`의 `MaterialApp(title: 'Cain')`)
- **한 줄 설명**: 외국인 유학생을 위한 4개 언어(한국어·영어·중국어·벵골어) 캠퍼스 생활 안내 앱이다. 장학금 담당 부서와 AI 통역 통화를 하고, 그 대화로 신청서까지 채운다.
- **주요 기능**
  1. 언어 선택·변경: `LocaleProvider`, `AppStrings`
  2. 캠퍼스 행정 서비스 안내: 목록 → 상세 → 방문 전 준비 → 단계 안내(지도·배치도) → 완료. 데이터는 `assets/data/services.json`
  3. 서비스 검색: `HomeViewModel.search()`
  4. AI 도우미 챗봇: `AssistantViewModel`, `ChatRepository`
  5. 가입(학생/담당자): Firebase 익명 로그인 + Firestore `users/{uid}`
  6. 장학금 문의: 공지 링크 → 담당 부서 → 통화 요청
  7. AI 통역 통화: 음성 인식 → AI 번역 → Firestore 실시간 전달 → AI 음성 재생 → 차례(turn) 넘김
  8. 통화 요약: AI가 대화를 5항목 JSON으로 요약
  9. 신청서 작성: 통화 중 칸 자동 채움 → 신청 사유 음성 입력·AI 정리 → 원본 PDF 양식에 채워 미리보기·수정·공유
- **사용한 패키지** (`cain/pubspec.yaml` 기준)

| 패키지 | 쓰임새 | 쓰는 곳 |
|---|---|---|
| `provider` | ChangeNotifierProvider, MultiProvider, watch/read | `main.dart`, 모든 화면 |
| `http` | AI 도우미 서버·Gemini·TMAP 경로 HTTP 요청 | `services/chat_api_service.dart`, `ai_text_service.dart`, `voice_service.dart`, `walking_route_service.dart` |
| `shared_preferences` | 선택한 언어 저장 | `viewmodels/locale_provider.dart` |
| `url_launcher` | 공지 링크·전화 열기 | `scholarship_inquiry_screen.dart`, `form_work_screen.dart`, `form_review_screen.dart` 등 |
| `google_maps_flutter`, `geolocator` | 단계 안내 지도와 현재 위치 | `widgets/step_route_map.dart` |
| `speech_to_text` | 음성 → 글자 | `services/speech_service.dart` |
| `firebase_core`, `firebase_auth`, `cloud_firestore` | 초기화, 익명 로그인, 실시간 DB | `main.dart`, `services/cloud_call_service.dart` |
| `audioplayers` [강의 밖] | AI 음성(Gemini PCM을 WAV로 감싼 bytes) 재생 | `services/voice_service.dart` |
| `syncfusion_flutter_pdf`, `syncfusion_flutter_pdfviewer` [강의 밖] | 원본 PDF 양식 채우기·미리보기 | `services/form_fill_service.dart`, `screens/form_review_screen.dart` |
| `share_plus`, `path_provider` [강의 밖] | 결과 파일 저장 경로·공유 | `services/form_fill_service.dart`, `screens/form_review_screen.dart` |

### 3. 전체 구조 [구조]

#### 폴더 트리 (팀 코드만)

```
cain/
├── pubspec.yaml               패키지·assets 목록
├── env.example.json           키 이름만 (실제 키는 env.json, Git 제외)
├── firestore.rules            Firestore 보안 규칙
├── android/app/build.gradle.kts, src/main/AndroidManifest.xml   권한·지도 키 주입
├── assets/data/*.json         services, contacts, buildings, scholarships, manifest
├── assets/forms/              원본 신청서 PDF + form_map.json(칸 대응표)
├── test/demo_chat_scripts_test.dart
└── lib/
    ├── main.dart              앱 시작, Repository 선택, MultiProvider, CainApp, _StartScreen
    ├── app_theme.dart         색·테마
    ├── app_strings.dart       AppStrings(4개 언어 문구), AppLocale, kSupportedLocales
    ├── models/                데이터 클래스 + fromJson/toJson
    ├── services/              HTTP·Firebase·음성·PDF 같은 외부 호출만
    ├── repositories/          abstract 계약 + local_/api_/demo_/firebase_ 구현
    ├── viewmodels/            ChangeNotifier 상태
    ├── screens/               화면 1개 = 파일 1개
    └── widgets/               2개 이상 화면이 쓰는 위젯
```

| 폴더 | 계층 | 파일 | 역할 |
|---|---|---|---|
| `lib/` | 앱 진입점 | `main.dart` | Firebase 초기화, Demo/Api 구현 선택, `MultiProvider` 등록, `_StartScreen` 첫 화면 분기 |
| `lib/` | 공통 | `app_strings.dart`, `app_theme.dart` | 다국어 문구(`AppStrings(locale)`), 색 |
| `models/` | Model | `service.dart`(`ServiceModel`, `GuideStep`), `localized_text.dart`, `contact.dart`, `building.dart`, `chat_message.dart`, `chat_answer.dart`, `user_profile.dart`, `scholarship.dart`, `call_room.dart`, `call_message.dart`, `call_summary.dart`, `application_form.dart`(`ApplicationForm`, `FormFieldValue`, `FormStep`, `ReasonDraft`) | 필드 + 생성자 + `factory fromJson` (Firestore 저장 모델은 `toJson`) |
| `services/` | Service | `chat_api_service.dart`, `ai_text_service.dart`, `voice_service.dart`, `speech_service.dart`, `cloud_call_service.dart`, `form_fill_service.dart`, `walking_route_service.dart` | http 요청·상태 코드·jsonDecode, Firebase, 음성 인식, PDF, 도보 경로 |
| `repositories/` | Repository | 계약: `chat_repository.dart`, `service_repository.dart`, `translation_repository.dart`, `voice_repository.dart`, `scholarship_repository.dart`, `form_repository.dart`, `call_repository.dart` / 구현: `api_chat_repository.dart`, `demo_chat_repository.dart`(+`demo_chat_scripts.dart`), `local_service_repository.dart`, `api_translation_repository.dart`, `demo_translation_repository.dart`, `api_voice_repository.dart`, `demo_voice_repository.dart`, `demo_scholarship_repository.dart`, `demo_form_repository.dart`, `firebase_call_repository.dart` / 단일 클래스: `profile_repository.dart`, `contact_repository.dart`, `building_repository.dart` | Service 결과(Map)를 Model로 바꾸고, Demo/Api 구현을 교체할 수 있게 한다 |
| `viewmodels/` | ViewModel | `locale_provider.dart`, `profile_view_model.dart`, `home_view_model.dart`, `guide_view_model.dart`, `assistant_view_model.dart`, `scholarship_inquiry_view_model.dart`, `staff_waiting_view_model.dart`, `call_view_model.dart`, `application_view_model.dart` | `extends ChangeNotifier`. private 상태 + getter, `notifyListeners()`, `_disposed` |
| `screens/` | View | 아래 5절 화면 표 | 화면과 그 화면 전용 private 위젯 |
| `widgets/` | 공용 위젯 | `service_card.dart`, `step_nav_button.dart`, `step_route_map.dart`, `floor_plan_guide.dart`, `form_live_panel.dart` | 여러 화면이 함께 쓰는 위젯 |

#### 계층 다이어그램

```mermaid
flowchart TD
  V["View: screens/*.dart, widgets/*.dart"] -->|"context.watch / read"| VM["ViewModel: viewmodels/*.dart (ChangeNotifier)"]
  V -->|"context.read&lt;XxxRepository&gt;()"| R
  VM -->|"await"| R["Repository: abstract + demo_/api_/local_/firebase_"]
  R --> S["Service: http / Firebase / speech_to_text / audioplayers / PDF"]
  R --> M["Model: fromJson / toJson"]
  S --> EXT["외부: AI 서버, Gemini, Firestore, 마이크, assets"]
  MAIN["main.dart: MultiProvider"] -.->|"Provider&lt;T&gt;.value 등록"| R
  MAIN -.->|"ChangeNotifierProvider"| VM
```

글로 된 화살표 버전:

- View(`screens/`) → `context.watch/read` → ViewModel(`viewmodels/`, ChangeNotifier) → `await` → Repository(abstract 계약 + 구현) → Service(`services/`: http·Firebase·음성·PDF) → 외부(AI 서버, Gemini, Firestore, 마이크, assets)
- 돌아오는 길: Service가 Map/bytes 반환 → Repository가 Model(`fromJson`)로 변환 → ViewModel이 상태 변수 갱신 + `notifyListeners()` → `context.watch`하는 View의 `build()` 재실행
- `main.dart`의 `MultiProvider`가 Repository를 `Provider<T>.value`로, 앱 전체 상태(`LocaleProvider`, `ProfileViewModel`)를 `ChangeNotifierProvider`로 등록한다.
- 목록·상세·준비·완료 화면(`ServiceListScreen`, `ServiceDetailScreen`, `PreVisitScreen`, `CompletionScreen` 등)은 ViewModel 없이 `context.read<ServiceRepository>()` + `setState`로 직접 불러온다.

#### 구현 교체 (`main.dart`의 `main()`)

| 계약 | 조건 | 선택되는 구현 |
|---|---|---|
| `ChatRepository` | `String.fromEnvironment('CAIN_API_BASE')`가 비었음 / 값 있음 | `DemoChatRepository` / `ApiChatRepository(ChatApiService)` |
| `TranslationRepository` | `String.fromEnvironment('GEMINI_API_KEY')`가 비었음 / 값 있음 | `DemoTranslationRepository` / `ApiTranslationRepository(AiTextService)` |
| `VoiceRepository` | 위와 같음 | `DemoVoiceRepository` / `ApiVoiceRepository(VoiceService)` |
| `ServiceRepository` | 항상 | `LocalServiceRepository` (`assets/data/services.json`) |
| `CallRepository` | 항상 (Demo 없음) | `FirebaseCallRepository(CloudCallService)` |
| `ScholarshipRepository` | 항상 | `DemoScholarshipRepository` (`assets/data/scholarships.json`) |
| `FormRepository` | 항상 | `DemoFormRepository(CloudCallService, FormFillService)` |

#### Firestore 데이터 구조 (`services/cloud_call_service.dart`)

- `users/{uid}`: 가입 정보 1명 = 문서 1개 (`UserProfile.toJson`)
- `calls/{callId}`: 통화방. `status`(`'calling'` → `'talking'` → `'ended'`), `turn`(`'student'`/`'staff'`), `staffDepartmentId`, `scholarshipId`
- `calls/{callId}/messages`: 발화 1개 = 문서 1개 (`speaker`, `original`, `translated`, `createdAt`)
- `calls/{callId}/form/current`: 신청서 칸(`fields.xxx`)과 `status`(`'filling'` → `'drafted'` → `'ready'`)

### 4. 주요 기능 실행 흐름 [흐름]

#### 4-1. 앱시작 `[흐름:앱시작 N]`

| 단계 | 파일 | 함수 | 하는 일 |
|---|---|---|---|
| 1 | `main.dart` | `main()` | `WidgetsFlutterBinding.ensureInitialized()` → `await Firebase.initializeApp` → 키 유무로 Demo/Api Repository 선택 |
| 2 | `main.dart` | `main()` → `runApp(MultiProvider)` | `LocaleProvider()..load()`, `Provider<T>.value` Repository들, `ProfileViewModel` 등록 |
| 3 | `viewmodels/locale_provider.dart` | `LocaleProvider.load()` | SharedPreferences에서 저장 언어 읽기 → `_isLoaded`, `_hasSelected` → `notifyListeners()` |
| 4 | `main.dart` | `_StartScreen.build()` | `context.watch<LocaleProvider>()` → 로딩 중이면 `CircularProgressIndicator`, 언어 저장 이력이 없으면 `LanguageSelectScreen` |
| 5 | `main.dart`, `viewmodels/profile_view_model.dart`, `repositories/profile_repository.dart` | `_StartScreen.build()` → `ProfileViewModel.load()` → `ProfileRepository.load()` | 처음 watch할 때 ProfileViewModel이 만들어진다 → `ensureSignedIn()`(익명 로그인) → `CloudCallService.getUserDoc` → `UserProfile.fromJson` |
| 6 | `main.dart` | `_StartScreen.build()` | `loadFailed` → `_LoadErrorView` / profile 없음 → `RoleSelectScreen` / 담당자 → `StaffWaitingScreen` / 그 외 → `HomeScreen` |

화살표 요약: `main()` → `Firebase.initializeApp` → Repository 선택 → `runApp(MultiProvider)` → `LocaleProvider.load()` → `notifyListeners()` → `_StartScreen.build()` 재실행 → `ProfileViewModel.load()` → `notifyListeners()` → 첫 화면 결정(화면 이동이 아니라 상태 분기)

#### 4-2. 언어선택 `[흐름:언어선택 N]`

| 단계 | 파일 | 함수 | 하는 일 |
|---|---|---|---|
| 1 | `screens/language_select_screen.dart`, `screens/home_screen.dart` | `_LanguageSelectScreenState.build()`의 onTap, `_SettingsTab`, `_LocaleSwitcher` | 언어 탭 → `setState(() => _selected = ...)` |
| 2 | 같은 파일 | `_LanguageSelectScreenState._onConfirm()`, `_LocaleSwitcher._showPicker()` | `context.read<LocaleProvider>().setLocale(code)` |
| 3 | `viewmodels/locale_provider.dart` | `LocaleProvider.setLocale()` | `_locale`, `_hasSelected` 변경 → `notifyListeners()` → `SharedPreferences.setString` 저장 |
| 4 | 모든 화면 | `context.watch<LocaleProvider>()` | 재빌드 → `AppStrings(locale)` 문구 교체. `_StartScreen`은 다음 화면으로 분기 |

화살표 요약: 언어 탭 → `setLocale()` → `notifyListeners()` → watch 위젯 재빌드 → `AppStrings(locale)`로 문구 교체 (화면 이동 없음)

#### 4-3. 가입 `[흐름:가입 N]`

| 단계 | 파일 | 함수 | 하는 일 |
|---|---|---|---|
| 1 | `screens/role_select_screen.dart` | `RoleSelectScreen.build()` → `_RoleCard` onTap | `Navigator.push<bool>(SignUpScreen / StaffSetupScreen)` |
| 2 | `screens/sign_up_screen.dart`, `screens/staff_setup_screen.dart` | `_SignUpScreenState._submit()`, `_StaffSetupScreenState._submit()` (`_loadContacts()`로 부서 목록) | `_formKey.currentState!.validate()` → `UserProfile` 생성 |
| 3 | `viewmodels/profile_view_model.dart` | `ProfileViewModel.save()` | `_isLoading = true` → `notifyListeners()` → `await _repository.save` |
| 4 | `repositories/profile_repository.dart`, `services/cloud_call_service.dart` | `ProfileRepository.save()` → `CloudCallService.setUserDoc()` | `users/{uid}`에 `profile.toJson()` set |
| 5 | 화면 + `main.dart` | `Navigator.pop(context, true)` → `_StartScreen.build()` | `_profile`이 바뀌어 `_StartScreen`이 `HomeScreen` / `StaffWaitingScreen`으로 바뀐다 |

화살표 요약: `_RoleCard` onTap → `push<bool>` → `_submit()` → `validate()` → `ProfileViewModel.save()` → `ProfileRepository.save()` → `setUserDoc()` → `notifyListeners()` → `pop(context, true)` → `_StartScreen` 재빌드

#### 4-4. 서비스안내 `[흐름:서비스안내 N]`

| 단계 | 파일 | 함수 | 하는 일 |
|---|---|---|---|
| 1 | `screens/home_screen.dart`, `viewmodels/home_view_model.dart` | `_HomeScreenState.build()`(`HomeViewModel..loadFeatured()`), `_HomeTab.build()`, `_HomeTab._openDetail()` | 주요 서비스 4개 표시. 카테고리·전체 보기 → `ServiceListScreen`, 카드 → `ServiceDetailScreen(serviceId)` |
| 2 | `screens/service_list_screen.dart` | `_ServiceListScreenState._load()`, `_openDetail()` | `ServiceRepository`에서 목록 → `setState` → `await Navigator.push<String>(ServiceDetailScreen)` |
| 3 | `screens/service_detail_screen.dart` | `_ServiceDetailScreenState._load()`, `_goToPreVisit()` | 상세 표시 → `PreVisitScreen(serviceId)`. 위치 버튼은 `openServiceLocation()` → `BuildingLocationScreen` |
| 4 | `screens/pre_visit_screen.dart` | `_PreVisitScreenState._goToSteps()` | 준비물 체크(`setState _checks`) → `GuideStepScreen(serviceId, stepIndex: 0)` |
| 5 | `screens/guide_step_screen.dart`, `viewmodels/guide_view_model.dart` | `GuideStepScreen.build()`, `GuideViewModel.load()/next()/prev()` | 단계별 안내, `StepRouteMap`(지도·도보 경로), `FloorPlanGuide`(배치도) |
| 6 | `screens/guide_step_screen.dart`, `screens/completion_screen.dart` | `_GuideStepViewState._complete()` | `CompletionScreen`이 `pop 'again'` → `GuideViewModel.restart()` / `pop 'home'` → 위로 `'home'` 전달 |

화살표 요약: `HomeScreen` → `ServiceListScreen` → `ServiceDetailScreen` → `PreVisitScreen` → `GuideStepScreen`(`GuideViewModel.next()`) → `CompletionScreen` → `pop('again')`이면 `restart()`, `pop('home')`이면 `PreVisitScreen` → `ServiceDetailScreen` → `ServiceListScreen` 순서로 `pop('home')`을 연쇄 전달

#### 4-5. 서비스검색 `[흐름:서비스검색 N]`

| 단계 | 파일 | 함수 | 하는 일 |
|---|---|---|---|
| 1 | `screens/home_screen.dart` | `_HomeTab.build()` / `_SearchTab.build()`의 `TextField onChanged` | `context.read<HomeViewModel>().search(v, locale)` |
| 2 | `viewmodels/home_view_model.dart`, `repositories/local_service_repository.dart` | `HomeViewModel.search()`, `LocalServiceRepository.search()` | 제목·요약에 검색어 포함 여부 → `_searchResults` → `notifyListeners()` (지우기 버튼은 `clearSearch()`) |
| 3 | `screens/home_screen.dart` | `Consumer<HomeViewModel>` | 결과 목록 재빌드 → 결과 탭 → `ServiceDetailScreen` |

화살표 요약: `onChanged` → `HomeViewModel.search()` → `ServiceRepository.search()` → `notifyListeners()` → `Consumer<HomeViewModel>` 재빌드

#### 4-6. AI도우미 `[흐름:AI도우미 N]`

| 단계 | 파일 | 함수 | 하는 일 |
|---|---|---|---|
| 1 | `screens/home_screen.dart`, `screens/guide_step_screen.dart` | `_AiAssistantCard`, `_GuideStepViewState._openAssistant()` | `Navigator.push(AssistantScreen())` / `await Navigator.push<String>(AssistantScreen(serviceId, stepId))` |
| 2 | `screens/assistant_screen.dart` | `AssistantScreen.build()` | `ChangeNotifierProvider(create: AssistantViewModel(repository: context.read<ChatRepository>()))` |
| 3 | 같은 파일 | `_AssistantViewState._submit()` | `_formKey.currentState!.validate()`(빈 값·300자 초과 차단) → `vm.send(text, locale)` |
| 4 | `viewmodels/assistant_view_model.dart` | `AssistantViewModel.send()` | 질문 `ChatMessage` 추가, `_isSending = true`, `notifyListeners()` → `await _repository.ask(...)` |
| 5 | `repositories/*chat*`, `services/chat_api_service.dart` | `ChatRepository.ask()` → `ApiChatRepository.ask()` → `ChatApiService.postChat()` / `DemoChatRepository.ask()` | `http.post('$baseUrl/api/v1/chat')`, 30초 timeout, `statusCode != 200`이면 `ChatApiException` → `jsonDecode` → `ChatAnswer.fromJson`. Demo는 `DemoChatScripts.match` → `_findService` |
| 6 | `viewmodels/assistant_view_model.dart`, `screens/assistant_screen.dart` | `AssistantViewModel.send()`의 catch/finally | 답 추가 또는 오류 문구(`TimeoutException`→`aiTimeout`, 409→`aiVersionMismatch`, 429→`aiRateLimited`, 그 외→`aiUnavailable`) → `_isSending = false` → `notifyListeners()` → `LinearProgressIndicator`·`_MessageBubble` 재빌드 |
| 7 | `screens/assistant_screen.dart`, `screens/guide_step_screen.dart` | `_MessageBubble` 출처 탭 → `Navigator.pop<String>(context, id)` → `_GuideStepViewState._openAssistant()` | `GuideViewModel.serviceTitle()` → SnackBar. 단계 index는 유지 |

화살표 요약: 전송 버튼 `IconButton.filled(onPressed: _submit)` → `validate()` → `AssistantViewModel.send()` → `notifyListeners()`(로딩 표시) → `ChatRepository.ask()` → `ChatApiService.postChat()` → `await` 응답 → `ChatAnswer.fromJson` → `notifyListeners()` → `context.watch<AssistantViewModel>()` 재빌드

#### 4-7. 장학금문의 `[흐름:장학금문의 N]`

| 단계 | 파일 | 함수 | 하는 일 |
|---|---|---|---|
| 1 | `screens/home_screen.dart` | `_ScholarshipCallCard` onTap | `Navigator.push(ScholarshipInquiryScreen)` |
| 2 | `screens/scholarship_inquiry_screen.dart` | `ScholarshipInquiryScreen.build()`, `_InquiryBodyState._lookup()` | `ChangeNotifierProvider(ScholarshipInquiryViewModel)` → `vm.lookup(url, locale)` |
| 3 | `viewmodels/scholarship_inquiry_view_model.dart` | `ScholarshipInquiryViewModel.lookup()` | `ScholarshipRepository.findByUrl` → `ContactRepository.getById` → `notifyListeners()` → `_ResultCard` 표시 |
| 4 | 같은 파일 | `ScholarshipInquiryViewModel.startCall()` | `CallRepository.createCall`(calls에 `status: 'calling'`, `turn: 'student'`) → `FormRepository.initFromProfile`(가입 정보로 신청서 시작) |
| 5 | `screens/scholarship_inquiry_screen.dart` | `_InquiryBodyState._startCall()` | `callId`를 받아 `await Navigator.push<String>(CallScreen(callId: callId, role: 'student'))` → `'home'`이면 `pop 'home'` |

화살표 요약: 링크 입력 → `lookup()` → `findByUrl()` → `getById()` → `notifyListeners()` → [통화 요청] → `startCall()` → `createCall()` → `push(CallScreen(role: 'student'))`

#### 4-8. 통역통화 `[흐름:통역통화 N]` (앱의 핵심 기능)

| 단계 | 파일 | 함수 | 하는 일 |
|---|---|---|---|
| 1 | `screens/staff_waiting_screen.dart`, `viewmodels/staff_waiting_view_model.dart` | `StaffWaitingViewModel.start()` | `CallRepository.watchIncoming(departmentId)`(where 2개 + `snapshots()`) `listen` → `_requests` → `notifyListeners()` |
| 2 | 같은 파일 | `_WaitingBody._accept()` → `StaffWaitingViewModel.accept()` | `CallRepository.accept`(`status: 'talking'`, `staffUid`) → `Navigator.push(CallScreen(role: 'staff'))` |
| 3 | `screens/call_screen.dart`, `viewmodels/call_view_model.dart` | `CallScreen.build()`, `CallViewModel.start()`, `_CallBodyState.initState()` | `watchCall`, `watchMessages`(학생은 `watchForm`도) `listen`. 화면은 `addListener(_onVmChanged)` |
| 4 | `viewmodels/call_view_model.dart` | `_onRoom()` → `_startClock()`, `_playIntro()` | `status == 'talking'`이 되면 통화 시간 `Timer.periodic` 시작, 안내 음성(`VoiceRepository.speak`) → `waitingOther` → `_checkMyTurn()` |
| 5 | 같은 파일 | `_checkMyTurn()` → `_startListening()` → `_onText()` / `_onStatus()` / `_onNoSpeech()` | 내 차례면 `SpeechService.prepare()`를 기다린 뒤 음소거·대기 상태(`waitingOther`)·`turn == role`을 다시 확인하고 `start`(기다리는 사이 바뀌었으면 듣지 않음 → 조건이 다시 맞으면 `_checkMyTurn()`이 다시 부름). 새 단어마다 `_currentText` 갱신 + 5초 침묵 타이머(`_resetTimer(_silence, _finishTurn)`). 10초 무응답이면 다시 말해 달라는 안내 |
| 6 | 같은 파일 | `_finishTurn()` | `translating` → `_speech.stop()` → `TranslationRepository.translate`(AI) → `CallRepository.sendMessage`(messages add) → `waitingOther`, `_myTurnUsed = true` |
| 7 | 같은 파일(상대 폰) | `_onMessages()` → `_drainQueue()` → `_speak()` | 새 메시지를 `_queue`에 넣음 → `playing` → `VoiceRepository.speak(번역문)` → 재생이 끝나면 `CallRepository.setTurn(callId, role)` → `_checkMyTurn()`. 음성을 받는 중에 `stop()`(종료 등)되면 `VoiceService`가 세대 번호로 알아채고 재생하지 않는다 |
| 8 | `viewmodels/call_view_model.dart`, `screens/call_screen.dart` | `CallViewModel.end()` → `_onRoom()` → `_endLocal()` → `_CallBodyState._onVmChanged()` | `status: 'ended'` → 양쪽 폰이 snapshots로 받음 → 학생은 `_openSummary()`, 담당자는 `_returnToWaiting()` |

화살표 요약: (학생 폰) 내 차례 → `_startListening()` → `_onText()` → 5초 침묵 → `_finishTurn()` → `translate()`(AI) → `sendMessage()`(Firestore add) → (담당자 폰) `watchMessages` snapshots → `_onMessages()` → `_drainQueue()` → `speak()` → `setTurn('staff')` → (담당자 폰) `_checkMyTurn()` → `_startListening()` … 반복 → `end()` → `status 'ended'` → 양쪽 `_onRoom()` → `_endLocal()`

- 차례 규칙: `calls.turn` 하나만 기준이다. turn을 바꾸는 곳은 `_drainQueue()` 안의 `setTurn` 하나뿐이다(상대 음성 재생을 마친 폰이 turn을 자기로 바꿈).
- 상태(`CallState`): `connecting` → `playing`(안내) → `waitingOther` ↔ `listening` → `translating` → `waitingOther` … → `ended`
- 언어: 학생은 영어(`en_US`)로 말하고 한국어로 번역된다. 담당자는 한국어(`ko_KR`)로 말하고 영어로 번역된다(`_myLang`, `_otherLang`, `_myLocaleId`).

#### 4-9. 통화요약 `[흐름:통화요약 N]`

| 단계 | 파일 | 함수 | 하는 일 |
|---|---|---|---|
| 1 | `screens/call_screen.dart` | `_CallBodyState._openSummary()` | `await Navigator.push<String>(CallSummaryScreen(callId: ...))` |
| 2 | `screens/call_summary_screen.dart` | `_CallSummaryScreenState.initState()` → `_load()` | `CallRepository.getMessages` → `TranslationRepository.summarize(messages, lang: locale)` |
| 3 | `repositories/api_translation_repository.dart` | `ApiTranslationRepository.summarize()` → `_decodeObject()` | 5개 키(eligibility, documents, formLocation, submitMethod, deadline) JSON만 답하라는 프롬프트 → `AiTextService.ask(maxOutputTokens: 600)` → ``` 표시 제거 → `jsonDecode` → `CallSummary.fromJson`. Demo는 `DemoTranslationRepository.summarize` |
| 4 | `screens/call_summary_screen.dart` | `_load()`의 `setState`, `_aiError()`, `_retry()` | 성공 → `_SummaryRow` 5줄 / 실패 → 오류 문구 + [다시 시도] |
| 5 | 같은 파일 | `_openFormWork()` | `await Navigator.push<String>(FormWorkScreen(callId: ...))`. [홈으로] → `Navigator.pop(context, 'home')` |

화살표 요약: `_onVmChanged()` → `_openSummary()` → `CallSummaryScreen` → `_load()` → `getMessages()` → `summarize()` → `AiTextService.ask()` → `_decodeObject()` → `CallSummary.fromJson` → `setState` → `_SummaryRow`

#### 4-10. 신청서작성 `[흐름:신청서작성 N]`

| 단계 | 파일 | 함수 | 하는 일 |
|---|---|---|---|
| 1 | `viewmodels/call_view_model.dart`, `repositories/demo_form_repository.dart`, `widgets/form_live_panel.dart` | `CallViewModel._updateForm()` → `FormRepository.updateFromMessage()` | 통화 중 발화의 키워드로 칸 채움(`'fields.xxx'` 점 표기 update, `source: 'call'`) → `watchForm` 스트림 → `FormLivePanel`이 새 칸을 2초 강조(`didUpdateWidget`) |
| 2 | `screens/form_work_screen.dart`, `viewmodels/application_view_model.dart` | `FormWorkScreen.build()` → `ApplicationViewModel.start()` | `watchForm` listen, `watchCall(callId).first`로 장학금 찾기, `FormRepository.findForm`(async* 단계 진행 3단계) |
| 3 | `viewmodels/application_view_model.dart` | `startReview()` → `_ask()` → `_startListening()` → `_onText()` / `_onStatus()` → `_finishListening()` | 신청 사유 질문 음성 → 듣기(5초 침묵 종료, 10초 무응답이면 `_onNoSpeech()` → 다시 질문) |
| 4 | 같은 파일 | `_polish()`, `retryPolish()`, `retell()` | `TranslationRepository.polishReason`(AI: 학생이 말한 내용만으로 한국어 정리 + 영어 역번역 JSON) → `ReasonDraft` → `preview` |
| 5 | `screens/form_work_screen.dart`, `viewmodels/application_view_model.dart` | `_FormWorkBodyState._confirm()` → `ApplicationViewModel.confirm()` → `_openReview()` | 빈 칸 `validate()` → `FormRepository.saveStudentAnswers`(`source: 'student'`, `status: 'drafted'`) → `await Navigator.push<String>(FormReviewScreen)` |
| 6 | `screens/form_review_screen.dart`, `services/form_fill_service.dart` | `_FormReviewScreenState._load()` → `FormRepository.buildFile()` → `FormFillService.fillBytes()/saveFile()` | 원본 PDF 양식에 값 채움 → 파일 저장 → `status: 'ready'` → `setState` 미리보기 |
| 7 | `screens/form_review_screen.dart`, `screens/form_edit_screen.dart` | `_FormReviewScreenState._edit()`, `_FormEditScreenState._save()` | `await Navigator.push<Map<String, String>>(FormEditScreen(values: _values))` → `Navigator.pop<Map<String, String>>(context, changed)` → `saveStudentAnswers` → `_load()`로 PDF 다시 생성 |
| 8 | `screens/form_review_screen.dart` | `_share()`, `_openSummary()` | `SharePlus` 공유 시트. [통화 요약]에서 `'home'`을 돌려받으면 `pop 'home'` |

화살표 요약: 통화 중 `_updateForm()` → `updateFromMessage()` → Firestore update → `watchForm` → `FormLivePanel` / 요약 후 `FormWorkScreen` → `start()` → `startReview()` → 음성 → `_polish()`(AI) → `confirm()` → `saveStudentAnswers()` → `FormReviewScreen._load()` → `buildFile()`(PDF) → `_edit()`(push/pop Map 왕복) → `_share()`

### 5. 화면 구성과 이동 [화면이동]

#### 화면 목록

| 화면(파일) | 클래스 | 받는 값(생성자) | 돌려주는 값(pop) | 상태관리 |
|---|---|---|---|---|
| `main.dart` | `_StartScreen` | 없음 | 없음 (상태로 첫 화면 결정) | `watch<LocaleProvider>`, `watch<ProfileViewModel>` |
| `language_select_screen.dart` (S01) | `LanguageSelectScreen` | 없음 | 없음 (`setLocale`로 상태만 바꿈) | `setState` + `LocaleProvider` |
| `home_screen.dart` (S02, S10 설정 탭) | `HomeScreen` | 없음 | - | `setState(_currentTab)` + `HomeViewModel` |
| `service_list_screen.dart` (S03) | `ServiceListScreen` | `categoryId`(선택) | `'home'` 전달 | `setState` |
| `service_detail_screen.dart` (S04) | `ServiceDetailScreen` | `serviceId` | `'home'` 전달 | `setState` |
| `pre_visit_screen.dart` (S05 준비) | `PreVisitScreen` | `serviceId` | `'home'` 전달 | `setState` |
| `guide_step_screen.dart` (S05 단계) | `GuideStepScreen` | `serviceId`, `stepIndex` | `'home'` 전달 | `GuideViewModel` |
| `building_location_screen.dart` | `BuildingLocationScreen` | `building`, `locationText` | 없음 | 없음 |
| `assistant_screen.dart` (S09) | `AssistantScreen` | `serviceId`, `stepId`(선택) | 추천 서비스 `serviceId`(String) | `AssistantViewModel` |
| `completion_screen.dart` (S11) | `CompletionScreen` | `serviceId` | `'home'` / `'again'` | `setState` |
| `role_select_screen.dart` | `RoleSelectScreen` | 없음 | - | `watch<LocaleProvider>` |
| `sign_up_screen.dart` | `SignUpScreen` | 없음 | `true`(저장 성공) | `ProfileViewModel` + Form |
| `staff_setup_screen.dart` | `StaffSetupScreen` | 없음 | `true`(저장 성공) | `setState` + `ProfileViewModel` |
| `scholarship_inquiry_screen.dart` | `ScholarshipInquiryScreen` | 없음 | `'home'` 전달 | `ScholarshipInquiryViewModel` |
| `staff_waiting_screen.dart` | `StaffWaitingScreen` | `departmentId` | - (담당자 첫 화면) | `StaffWaitingViewModel` |
| `call_screen.dart` | `CallScreen` | `callId`, `role` | 학생: `'home'` 전달 / 담당자: 값 없이 pop | `CallViewModel` + `addListener` |
| `call_summary_screen.dart` | `CallSummaryScreen` | `callId` | `'home'` | `setState` |
| `form_work_screen.dart` | `FormWorkScreen` | `callId` | `'home'` 전달 | `ApplicationViewModel` |
| `form_review_screen.dart` | `FormReviewScreen` | `callId` | `'home'` 전달 | `setState` |
| `form_edit_screen.dart` | `FormEditScreen` | `values`(Map) | 바뀐 값 `Map<String, String>` | `setState` + Form |
| `campus_screen.dart`, `directory_screen.dart`, `online_screen.dart` | `CampusScreen`, `DirectoryScreen`, `OnlineScreen` | - | - | 코드에는 있지만 **현재 이 화면들을 여는 코드가 없다** |

#### 이동 경로 다이어그램

```mermaid
flowchart TD
  START["_StartScreen (main.dart)"] -->|"상태 분기"| LANG["LanguageSelectScreen"]
  START -->|"상태 분기"| ROLE["RoleSelectScreen"]
  START -->|"상태 분기"| HOME["HomeScreen"]
  START -->|"상태 분기"| WAIT["StaffWaitingScreen"]
  ROLE -->|"push&lt;bool&gt;"| SIGN["SignUpScreen"]
  ROLE -->|"push&lt;bool&gt;"| STAFF["StaffSetupScreen"]
  HOME -->|"push"| LIST["ServiceListScreen"]
  HOME -->|"push"| DETAIL["ServiceDetailScreen"]
  LIST -->|"push&lt;String&gt;"| DETAIL
  DETAIL -->|"push&lt;String&gt;"| PRE["PreVisitScreen"]
  PRE -->|"push&lt;String&gt;"| GUIDE["GuideStepScreen"]
  GUIDE -->|"push&lt;String&gt;"| DONE["CompletionScreen"]
  GUIDE -->|"push&lt;String&gt;"| AI["AssistantScreen"]
  HOME -->|"push"| AI
  DETAIL -->|"openServiceLocation"| LOC["BuildingLocationScreen"]
  PRE -->|"openServiceLocation"| LOC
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

- `_StartScreen` →(상태 분기, push 아님) `LanguageSelectScreen` / `RoleSelectScreen` / `HomeScreen` / `StaffWaitingScreen`
- `RoleSelectScreen` → `push<bool>` → `SignUpScreen` 또는 `StaffSetupScreen` → `pop(context, true)`
- `HomeScreen` → `ServiceListScreen` → `ServiceDetailScreen` → `PreVisitScreen` → `GuideStepScreen` → `CompletionScreen` → `pop('again')` 또는 `pop('home')`
- `GuideStepScreen` → `push<String>` → `AssistantScreen` → `pop<String>(serviceId)`
- `ServiceDetailScreen`·`PreVisitScreen` → `openServiceLocation()` → `BuildingLocationScreen`
- `HomeScreen` → `ScholarshipInquiryScreen` → `push<String>` → `CallScreen(role: 'student')`
- `StaffWaitingScreen` → `push` → `CallScreen(role: 'staff')` → 종료 2초 뒤 `pop` (`_returnToWaiting()`)
- `CallScreen`(학생) → `CallSummaryScreen` → `FormWorkScreen` → `FormReviewScreen` → `push<Map<String, String>>` → `FormEditScreen` → `pop<Map<String, String>>(changed)`
- 어느 화면에서든 [홈으로] → `pop(context, 'home')` → 부모 화면이 `if (result == 'home') Navigator.pop(context, 'home');`로 위로 전달 → 홈까지 돌아감

#### 화면 간 데이터 전달 방식

1. **생성자 인자**: `MaterialPageRoute(builder: (_) => CallScreen(callId: callId, role: 'student'))`처럼 필요한 값만 넘긴다. 예: `serviceId`, `stepIndex`, `callId`, `role`, `values`
2. **pop 반환값**: `final result = await Navigator.push<String>(...)` → 자식이 `Navigator.pop(context, 'home')`. 예: `'home'`/`'again'`(S11), `true`(가입 저장), `serviceId`(AI 추천), `Map<String, String>`(신청서 수정)
3. **Provider 공유**: Repository는 `main.dart`에서 `Provider<T>.value`로 등록하고 화면은 `context.read<T>()`로 꺼낸다. 언어(`LocaleProvider`)와 가입 정보(`ProfileViewModel`)는 앱 전체에서 `context.watch`로 읽는다.
4. **Firestore 공유(두 폰 사이)**: 학생 폰과 담당자 폰은 화면 전달이 아니라 `calls/{callId}` 문서와 `snapshots()`로 데이터를 주고받는다.
5. **금지된 방식**: `pushNamed`, `onGenerateRoute` 같은 이름 기반 라우트는 쓰지 않는다(`CLAUDE.md` 규칙). `MaterialApp`은 `home:` 하나다.

### 6. 상태관리 [상태관리]

#### 어떤 상태를 어디서 들고 있나

| 상태 변수 | 보유 클래스(파일) | 바꾸는 함수 | 반응하는 위젯 |
|---|---|---|---|
| `_locale`, `_isLoaded`, `_hasSelected` | `LocaleProvider` (`viewmodels/locale_provider.dart`) | `load()`, `setLocale()` | `_StartScreen`, `context.watch<LocaleProvider>()`를 쓰는 모든 화면 |
| `_profile`, `_isLoading`, `_isLoaded`, `_loadFailed`, `_errorMessage` | `ProfileViewModel` | `load()`, `save()` | `_StartScreen`, `SignUpScreen`, `StaffSetupScreen` |
| `_featured`, `_searchResults`, `_searchQuery`, `_isLoading` | `HomeViewModel` | `loadFeatured()`, `search()`, `clearSearch()` | `_HomeTab`, `_SearchTab` (`Consumer<HomeViewModel>`) |
| `_service`, `_building`, `_currentIndex`, `_hasError` | `GuideViewModel` | `load()`, `next()`, `prev()`, `restart()` | `_GuideStepViewState.build()` |
| `_messages`, `_isSending`, `_errorMessage` | `AssistantViewModel` | `send()` | `_AssistantViewState.build()` |
| `_scholarship`, `_contact`, `_isLoading`, `_isStarting` | `ScholarshipInquiryViewModel` | `lookup()`, `startCall()` | `_InquiryBodyState.build()` |
| `_requests`, `_department`, `_isAccepting` | `StaffWaitingViewModel` | `start()`(listen 콜백), `accept()` | `_WaitingBody.build()` |
| `_state`(`CallState`), `_room`, `_messages`, `_currentText`, `_error`, `_seconds`, `_muted`, `_form` | `CallViewModel` | `_onRoom()`, `_onMessages()`, `_startListening()`, `_onText()`, `_finishTurn()`, `_drainQueue()`, `toggleMute()`, `end()` | `_CallBodyState.build()`, `_onVmChanged()`(addListener) |
| `_form`, `_stepsDone`, `_reviewState`(`ReviewState`), `_draft`, `_currentText`, `_reviewError` | `ApplicationViewModel` | `start()`, `startReview()`, `_polish()`, `confirm()` 등 | `_FormWorkBodyState.build()` |
| `_currentTab` | `_HomeScreenState` | `setState` (BottomNavigationBar onTap) | `IndexedStack` |
| `_services`, `_service`, `_isLoading`, `_hasError` | `_ServiceListScreenState`, `_ServiceDetailScreenState`, `_PreVisitScreenState`, `_CompletionScreenState` | `_load()` 안의 `setState` | 각 화면 `build()` |
| `_checks` | `_PreVisitScreenState` | `setState` (체크박스) | 준비물 목록 |
| `_summary`, `_isLoading`, `_errorMessage` | `_CallSummaryScreenState` | `_load()`, `_retry()` | 요약 화면 |
| `_path`, `_values`, `_version`, `_isLoading` | `_FormReviewScreenState` | `_load()`, `_edit()` | PDF 미리보기 |
| `_highlighted` | `_FormLivePanelState` | `didUpdateWidget()` + `Timer` 안의 `setState` | 신청서 패널 강조 |

#### setState와 Provider를 각각 어디서 왜 썼나

- **setState**: 한 화면 안에서만 쓰는 단순한 상태에 썼다. 예: 목록·상세·준비·완료 화면의 한 번 로드(`_load()`), 체크박스(`_checks`), 탭 번호(`_currentTab`), 통화 요약·PDF 검토 화면의 로드. 다른 화면과 나눌 필요가 없어서 StatefulWidget 안에 둔다.
- **ChangeNotifier + Provider**: 상태가 복잡하거나, 비동기·스트림·타이머가 얽히거나, 여러 위젯이 같이 봐야 할 때 썼다. 예: 통역 통화(`CallViewModel`), AI 도우미(`AssistantViewModel`), 단계 안내(`GuideViewModel`), 앱 전체 언어(`LocaleProvider`). 로직을 위젯 밖으로 빼서 화면은 그리기만 한다(MVVM).
- **수명**: 화면용 ViewModel은 그 화면 `build()`의 `ChangeNotifierProvider(create: ...)`로 만든다 → 화면이 닫히면 `dispose()`가 불려 `_disposed = true`, 구독·타이머 취소. `LocaleProvider`와 `ProfileViewModel`만 `main.dart`에서 만들어 앱 전체에서 산다.
- **watch와 read**: `build()` 안에서는 `context.watch<T>()`(바뀌면 다시 그림), 버튼 콜백·`initState`에서는 `context.read<T>()`(한 번 읽기만, 재빌드 구독 없음).

#### 상태 변경 → build() 재실행 주기

1. 사용자 이벤트 또는 비동기 결과(await 응답, Stream `listen` 콜백, `Timer`)가 온다.
2. ViewModel이 private 상태 변수를 바꾸고 `notifyListeners()`를 부른다. (setState 화면은 `setState(() { ... })`)
3. Provider가 `context.watch<T>()`로 구독 중인 위젯(또는 `Consumer<T>`)을 dirty로 표시한다.
4. 다음 프레임에 그 위젯의 `build()`가 다시 실행된다. 새 getter 값(`vm.state`, `vm.isSending` 등)으로 화면이 바뀐다.
5. await 뒤에는 `if (!mounted) return;`(화면)과 `if (_disposed) return;`(ViewModel)로 이미 닫힌 화면을 건드리지 않는다.

- 예외: 화면 이동은 ViewModel이 할 수 없으므로, `CallScreen`은 `initState`에서 `_vm.addListener(_onVmChanged)`로 상태를 듣다가 `CallState.ended`가 되면 한 번만 `Navigator.push`한다.

### 7. AI 기능 동작 방식 [AI]

AI는 세 경로로 쓰인다. 모든 경로에서 키나 서버 주소가 없으면 Demo 구현이 같은 계약으로 정해진 답을 돌려준다.

| 기능 | 화면 → 상태 | Repository | Service(HTTP) |
|---|---|---|---|
| AI 도우미 챗봇 | `AssistantScreen` → `AssistantViewModel.send()` | `ApiChatRepository.ask()` / `DemoChatRepository.ask()` | `ChatApiService.postChat()` → `POST $baseUrl/api/v1/chat` |
| 통역·요약·신청 사유 정리 | `CallViewModel._finishTurn()`, `_CallSummaryScreenState._load()`, `ApplicationViewModel._polish()` | `ApiTranslationRepository.translate/summarize/polishReason` / `DemoTranslationRepository` | `AiTextService.ask()` → Gemini `generateContent`(gemini-2.5-flash) |
| AI 음성 [강의 밖] | `CallViewModel._speak()`, `_playIntro()`, `ApplicationViewModel._ask()` | `ApiVoiceRepository.speak()` / `DemoVoiceRepository.speak()` | `VoiceService.speak()` → Gemini `generateContent`(TTS, base64 PCM → WAV) → `audioplayers` |

#### 순서

1. **요청 구성**
   - 챗봇: `ChatApiService.postChat()`가 `jsonEncode({'question', 'locale', 'contentVersion', 'context': {'serviceId', 'stepId'}})`로 body를 만든다. 단계 화면에서 열면 `serviceId`·`stepId`가 함께 간다.
   - 번역: `ApiTranslationRepository.translate()` 프롬프트는 "다음 영어 문장을 한국어로 번역만 해. 답변·설명·추가 문장 금지."다. AI가 대신 답하지 않게 막는다.
   - 요약: `ApiTranslationRepository.summarize()`가 대화 전체를 `학생: 원문 (번역: …)` 줄로 이어 붙인다. 5개 키 JSON만 답하고, 대화에 없는 항목은 빈 문자열로 두라고 지시한다.
   - 신청 사유: `ApiTranslationRepository.polishReason()`은 "학생이 말하지 않은 사실은 쓰지 마"라고 지시한다. `{korean, backTranslation}` JSON으로 받는다.
2. **호출**: `AiTextService.ask(prompt, {maxOutputTokens = 300})` → `http.post('https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent', headers: x-goog-api-key 키, body: jsonEncode({contents, generationConfig: {maxOutputTokens, thinkingConfig}}))` → `.timeout(20초)`. 키는 `String.fromEnvironment('GEMINI_API_KEY')`로 실행 때 주입되고, 저장소에는 없다.
3. **응답 파싱**: `statusCode != 200`이면 `geminiError(response)`로 `AiApiException`을 던진다. Gemini는 잘못된 키를 400(`API_KEY_INVALID`)·403으로 돌려주므로 `geminiError()`가 401로 바꿔 기존 오류 분기(401 키 오류 / 429 사용량 초과)를 그대로 쓴다. 성공하면 `jsonDecode(utf8.decode(response.bodyBytes))` → `data['candidates'][0]['content']['parts'][0]['text']`. 요약·사유는 `_decodeObject()`가 ``` 코드 블록 표시를 지우고 `jsonDecode` → `CallSummary.fromJson` / `ReasonDraft.fromJson`(빠진 키는 `?? ''`). 챗봇은 `ChatAnswer.fromJson`.
   - AI 음성 [강의 밖]: `VoiceService.speak()`가 같은 `generateContent`에 `responseModalities: ['AUDIO']`로 요청한다. 응답의 `candidates[0].content.parts[0].inlineData.data`(base64 PCM)를 `base64Decode` → `_pcmToWav()`로 WAV 머리말을 붙여 `audioplayers`로 재생하고, 재생이 끝나거나 `stop()`되면 `Completer`가 완료된다. `speak()`는 시작할 때 세대 번호(`_generation`)를 기억하고 `stop()`은 번호를 올린다. 음성을 받는(http) 동안 `stop()`이 불려 번호가 바뀌었으면 재생하지 않고 끝낸다(종료 뒤 늦게 온 음성이 재생되지 않게).
4. **화면 반영**: ViewModel이 결과를 상태에 넣고 `notifyListeners()`(또는 화면의 `setState`)를 부른다. 챗봇은 `_messages`에 답이 추가되고, 통역은 `sendMessage`로 상대 폰에 가고, 요약은 `_SummaryRow`, 사유는 `ReasonDraft` 미리보기로 나온다.
5. **로딩·에러 처리**
   - 로딩: `_isSending`(챗봇 `LinearProgressIndicator`), `CallState.translating`, `ReviewState.polishing`, `_isLoading`(요약)
   - 에러: `AssistantViewModel.send()`는 `TimeoutException` / `ChatApiException` 409·429 / 기타로 나눈다. `CallViewModel._aiError()`와 `ApplicationViewModel._aiError()`, `_CallSummaryScreenState._aiError()`는 `TimeoutException` / `AiApiException` 401(키 오류)·429(사용량 초과) / 기타로 나눈다. 문구는 모두 `app_strings.dart`의 `AppStrings`에 4개 언어로 있다(`aiTimeout`, `aiRateLimited`, `aiBusy`, `aiKeyInvalid` 등).
   - 실패해도 흐름은 이어진다: 통역 번역에 실패하면 내 차례를 유지해 다시 말하게 하고(`_myTurnUsed` false), 음성 재생에 실패하면 자막은 남긴다(`_speak()`). 요약·사유 정리에 실패하면 [다시 시도]가 나온다.

화살표 요약: 버튼/침묵 감지 → ViewModel(로딩 상태 + `notifyListeners()`) → Repository(프롬프트 구성) → `AiTextService.ask()` / `ChatApiService.postChat()`(`http.post`) → `await` 응답 → `statusCode` 확인 → `jsonDecode` → `fromJson` → ViewModel 상태 갱신 → `notifyListeners()` → `build()` 재실행

### 8. 예상 문제 & 모범답안 (서술형)

#### Q1. 앱 전체 구조를 설명하시오

🔎 `[구조]` `[수업:7장 Provider MVVM]`

**한 줄 결론**: Cain은 View(screens) → ViewModel(ChangeNotifier) → Repository(abstract + 구현) → Service(외부 호출) → Model의 MVVM 계층 구조다. `main.dart`의 `MultiProvider`가 계층을 연결한다.

**본문**: 앱은 `cain/lib` 아래 `models`, `services`, `repositories`, `viewmodels`, `screens`, `widgets` 폴더로 계층을 나눈다. `screens/`의 화면은 그리기와 사용자 입력만 맡고, 상태와 로직은 `viewmodels/`의 `ChangeNotifier` 클래스(예: `CallViewModel`, `AssistantViewModel`)가 맡는다. ViewModel은 데이터를 직접 가져오지 않고 `repositories/`의 abstract 계약(예: `TranslationRepository`, `ChatRepository`)에 요청한다. 실제 외부 호출은 `services/`가 한다. `AiTextService`는 Gemini HTTP 요청, `CloudCallService`는 Firestore, `SpeechService`는 음성 인식을 맡는다. Repository는 Service가 돌려준 Map을 `models/`의 `fromJson`으로 객체로 바꾼다. `main.dart`의 `main()`은 `String.fromEnvironment('GEMINI_API_KEY')`가 비었는지 보고 `DemoTranslationRepository`와 `ApiTranslationRepository` 중 하나를 고른다. 고른 Repository는 `MultiProvider`에 `Provider<T>.value`로 등록하고, 화면은 `context.read<T>()`로만 꺼낸다. 그래서 키가 없어도 화면 코드를 바꾸지 않고 전체 흐름을 시연할 수 있다. 앱 전체 상태인 언어(`LocaleProvider`)와 가입 정보(`ProfileViewModel`)도 `MultiProvider`에 `ChangeNotifierProvider`로 등록한다. `_StartScreen`은 이 두 상태를 보고 첫 화면을 고른다.

**단계 요약**: `screens` → `viewmodels`(ChangeNotifier) → `repositories`(abstract/Demo/Api) → `services`(http·Firestore·음성) → 외부 / 결과는 `models.fromJson` → `notifyListeners()` → 화면

**수업 개념 연결**: 7장 Provider MVVM(계층 분리, ChangeNotifier, Provider로 의존성 공유)

**빠뜨리기 쉬운 포인트**: ① Demo/Api 구현 교체가 `main.dart` 한 곳에서 일어난다는 것 ② 목록·상세 화면은 일부러 ViewModel 없이 `setState`를 쓴다는 것

#### Q2. 대표 기능 하나의 실행 흐름을 처음부터 끝까지 설명하시오 (AI 통역 통화)

🔎 `[흐름:통역통화 1]` ~ `[흐름:통역통화 8]` `[수업:8장 실시간통신]`

**한 줄 결론**: 통역 통화는 Firestore `calls/{callId}` 문서의 `turn` 하나를 기준으로 두 폰이 무전기처럼 번갈아 말한다. 말한 사람 폰이 듣기 → AI 번역 → 메시지 저장을 하고, 상대 폰이 snapshots로 받아 AI 음성으로 재생한 뒤 turn을 넘긴다.

**본문**: 학생이 `ScholarshipInquiryScreen`에서 [통화 요청]을 누르면 `ScholarshipInquiryViewModel.startCall()`이 `CallRepository.createCall()`로 `status: 'calling'`, `turn: 'student'`인 통화방을 만든다. 그다음 `CallScreen(role: 'student')`으로 이동한다. 담당자 폰의 `StaffWaitingViewModel.start()`는 `watchIncoming()` 스트림으로 이 요청을 실시간으로 받는다. [받기]를 누르면 `accept()`가 `status`를 `'talking'`으로 바꾸고 `CallScreen(role: 'staff')`을 연다. 양쪽 `CallViewModel.start()`는 `watchCall`과 `watchMessages`를 `listen`한다. `_onRoom()`이 `'talking'`을 받으면 `_startClock()`과 안내 음성 `_playIntro()`를 실행한다. 내 차례면 `_checkMyTurn()` → `_startListening()`이 `SpeechService.start()`로 음성 인식을 시작한다. `_onText()`는 새 단어가 올 때마다 `_currentText`를 바꾸고 5초 침묵 타이머를 다시 건다. 5초 동안 말이 없으면 `_finishTurn()`이 실행된다. 상태를 `translating`으로 바꾸고, `TranslationRepository.translate()`로 AI 번역을 받은 뒤 `CallRepository.sendMessage()`로 Firestore에 저장한다. 상대 폰은 `_onMessages()`에서 새 메시지를 `_queue`에 넣고, `_drainQueue()`가 `VoiceRepository.speak()`로 번역문을 재생한다. 재생이 끝나면 `setTurn(callId, role)`으로 차례를 자기로 가져오고 듣기를 시작한다. [종료]를 누르면 `end()`가 `status: 'ended'`를 저장한다. 양쪽 `_onRoom()`이 `_endLocal()`로 마이크·음성·타이머를 멈추고, `CallScreen`의 `_onVmChanged()`가 학생은 `CallSummaryScreen`으로, 담당자는 대기 화면으로 보낸다.

**단계 요약**: `startCall()` → `watchIncoming` → `accept()` → `CallViewModel.start()` → `_onRoom()` → `_startListening()` → `_onText()` → `_finishTurn()`(translate → sendMessage) → 상대 `_onMessages()` → `_drainQueue()`(speak → setTurn) → 반복 → `end()` → `_endLocal()` → `_onVmChanged()`

**수업 개념 연결**: 8장 실시간통신(Firestore snapshots Stream, 음성 인식), 5장 생성형AI(번역), 7장 ChangeNotifier

**빠뜨리기 쉬운 포인트**: ① turn을 바꾸는 곳은 `_drainQueue()`의 `setTurn` 하나뿐이다(재생을 마친 폰이 가져감) ② `_finishTurn()`은 상태를 먼저 `translating`으로 바꾼 뒤 `_speech.stop()`을 부른다. 그래야 `_onStatus()`가 다시 듣기를 시작하지 않는다.

#### Q3. 화면 구성과 화면 이동, 데이터 전달 방식을 설명하시오

🔎 `[화면이동]` `[수업:4장 상태관리]`

**한 줄 결론**: `MaterialApp`은 `home: _StartScreen` 하나이고, 첫 화면은 상태로 정한다. 그 뒤 모든 이동은 `Navigator.push<T>(MaterialPageRoute)` + 생성자 인자로 값을 넘기고, `pop<T>` 반환값으로 결과를 받는다.

**본문**: `main.dart`의 `CainApp`은 `MaterialApp(home: const _StartScreen())`만 가진다. `_StartScreen.build()`는 `LocaleProvider`와 `ProfileViewModel`을 `watch`해서 `LanguageSelectScreen`, `RoleSelectScreen`, `StaffWaitingScreen`, `HomeScreen` 중 하나를 그린다. 언어 선택이나 가입이 끝나도 push하지 않는다. 상태가 바뀌면 이 위젯이 다시 그려지면서 화면이 바뀐다. 그 밖의 이동은 모두 `Navigator.push`다. 예를 들어 `_InquiryBodyState._startCall()`은 `Navigator.push<String>(context, MaterialPageRoute(builder: (_) => CallScreen(callId: callId, role: 'student')))`처럼 필요한 값을 생성자로 넘긴다. 결과가 필요할 때는 `await`로 pop 값을 받는다. 완료 화면 `CompletionScreen`은 `Navigator.pop(context, 'again')` 또는 `'home'`을 돌려준다. `_GuideStepViewState._complete()`는 `'again'`이면 `GuideViewModel.restart()`를 부르고, `'home'`이면 자기도 `pop(context, 'home')`해서 홈까지 연쇄로 돌아간다. 신청서 수정은 `_FormReviewScreenState._edit()`가 `Navigator.push<Map<String, String>>(FormEditScreen(values: _values))`로 현재 값을 넘긴다. `FormEditScreen`이 `pop<Map<String, String>>(context, changed)`로 바뀐 칸만 돌려주는 데이터 왕복이다. Repository처럼 여러 화면이 쓰는 객체는 생성자로 넘기지 않고 `context.read<T>()`로 Provider에서 꺼낸다.

**단계 요약**: `_StartScreen`(상태 분기) → `Navigator.push<T>(MaterialPageRoute(builder: (_) => Xxx(값)))` → 자식 `Navigator.pop(context, 결과)` → 부모 `await`로 결과 받기 → `if (!mounted) return;` → 처리

**수업 개념 연결**: 4장 상태관리(Navigator 데이터 왕복 push<T>/pop<T>), 7장 Provider(공유 객체)

**빠뜨리기 쉬운 포인트**: ① `pushNamed` 같은 이름 라우트를 쓰지 않는다 ② await 뒤에는 반드시 `mounted`를 확인한다

#### Q4. 상태관리 방식과 상태 변화가 화면에 반영되는 과정을 설명하시오

🔎 `[상태관리]` `[수업:4장 상태관리]` `[수업:7장 Provider MVVM]`

**한 줄 결론**: 화면 안의 단순한 상태는 `setState`로, 복잡하거나 공유되는 상태는 `ChangeNotifier` ViewModel + `Provider`로 관리한다. `notifyListeners()` → `context.watch`한 위젯의 `build()` 재실행으로 화면에 반영된다.

**본문**: ViewModel은 모두 `extends ChangeNotifier`다. 상태를 private 변수(예: `CallViewModel`의 `_state`, `_currentText`)로 두고, 밖에는 getter(`state`, `currentText`)만 공개한다. 상태를 바꾸는 함수는 값을 바꾼 뒤 `notifyListeners()`를 부른다. 예를 들어 `AssistantViewModel.send()`는 질문을 `_messages`에 넣고 `_isSending = true`로 만든 뒤 `notifyListeners()`를 부른다. 그러면 `_AssistantViewState.build()`의 `context.watch<AssistantViewModel>()`이 재빌드되고 `LinearProgressIndicator`가 나타난다. 응답이 오면 `finally`에서 `_isSending = false`로 바꾸고 다시 `notifyListeners()`를 불러 로딩을 끈다. 화면용 ViewModel은 `ChangeNotifierProvider(create: ...)`로 그 화면에서 만들어서, 화면이 닫히면 `dispose()`가 불린다. 이때 `_disposed = true`로 바꾸고 스트림 구독과 타이머를 취소하며, 비동기 콜백은 `if (_disposed) return;`으로 막는다. 앱 전체 상태인 `LocaleProvider`는 `main.dart`에서 `LocaleProvider()..load()`로 등록한다. `setLocale()`이 `notifyListeners()`를 부르면 모든 화면이 `AppStrings(locale)`로 다시 그려진다. 반면 `ServiceDetailScreen` 같은 단순 화면은 `_load()`에서 `await` 뒤 `if (!mounted) return; setState(() => _service = service);`로 직접 갱신한다. `build()` 안에서는 `watch`, 콜백에서는 `read`를 쓴다.

**단계 요약**: 이벤트/await 결과 → ViewModel 상태 변경 → `notifyListeners()` → Provider가 `watch` 위젯에 알림 → `build()` 재실행 → 새 getter 값으로 화면 갱신 (setState 화면: `setState()` → 그 State의 `build()` 재실행)

**수업 개념 연결**: 4장 StatefulWidget·setState·생명주기, 7장 ChangeNotifier·Provider

**빠뜨리기 쉬운 포인트**: ① `watch`(재빌드 구독)와 `read`(한 번 읽기)의 차이 ② `_disposed`와 `mounted`로 닫힌 화면 갱신을 막는 이유

#### Q5. AI 기능이 어떻게 동작하는지 설명하시오

🔎 `[AI]` `[수업:5장 생성형AI]` `[수업:6장 비동기HTTP]`

**한 줄 결론**: ViewModel이 Repository에 요청하면 Repository가 프롬프트를 만들어 `AiTextService.ask()`로 Gemini에 `http.post`를 보내고, 응답 JSON에서 텍스트를 꺼내 모델로 바꾼다. 키가 없으면 Demo 구현이 같은 계약으로 대신 답한다.

**본문**: 통역 통화에서 학생이 말을 마치면 `CallViewModel._finishTurn()`이 상태를 `translating`으로 바꾸고 `notifyListeners()`로 "번역 중"을 표시한 뒤 `TranslationRepository.translate()`를 `await`한다. 키가 있으면 `ApiTranslationRepository.translate()`가 "다음 영어 문장을 한국어로 번역만 해. 답변·설명·추가 문장 금지."라는 프롬프트를 만든다. 그다음 `AiTextService.ask()`가 `http.post`로 Gemini `generateContent`에 `jsonEncode`한 body와 `x-goog-api-key` 헤더를 보내고, 20초 `timeout`을 건다. `statusCode`가 200이 아니면 `geminiError()`로 `AiApiException`을 던지고, 성공하면 `jsonDecode` 뒤 `data['candidates'][0]['content']['parts'][0]['text']`를 돌려준다. 통화 요약은 `ApiTranslationRepository.summarize()`가 대화 전체와 5개 키 JSON 형식을 지시한다. 응답은 `_decodeObject()`로 ``` 표시를 지우고 `jsonDecode`한 뒤 `CallSummary.fromJson`으로 바꾼다. 신청 사유는 `polishReason()`이 "학생이 말하지 않은 사실은 쓰지 마"라고 지시해 지어내기를 막는다. 오류는 `CallViewModel._aiError()`가 `TimeoutException`, 401, 429를 나눠 `AppStrings` 문구로 보여준다(Gemini의 400 `API_KEY_INVALID`·403은 `geminiError()`가 401로 맞춘다). 번역문은 상대 폰에서 `VoiceService.speak()`가 같은 Gemini `generateContent`에 음성(`responseModalities: ['AUDIO']`)으로 요청해 받은 base64 PCM을 WAV로 감싸 `audioplayers`로 재생한다. 음성을 받는 동안 통화가 끝나 `stop()`이 불리면 세대 번호가 바뀐 것을 보고 재생하지 않는다. AI 도우미 챗봇은 별도 경로다. `AssistantViewModel.send()` → `ApiChatRepository.ask()` → `ChatApiService.postChat()`이 팀 서버 `/api/v1/chat`에 질문과 `serviceId`·`stepId` 맥락을 보내고, `ChatAnswer.fromJson`으로 받는다. `main.dart`가 `GEMINI_API_KEY`나 `CAIN_API_BASE`가 비면 `DemoTranslationRepository`·`DemoChatRepository`를 넣기 때문에, 키 없이도 같은 화면 흐름이 동작한다.

**단계 요약**: 이벤트 → ViewModel(로딩 상태 + `notifyListeners()`) → Repository(프롬프트 구성) → `AiTextService.ask()`(`http.post` + timeout) → `statusCode` 확인(`geminiError`) → `jsonDecode` → `candidates[0].content.parts[0].text` → (`_decodeObject` → `fromJson`) → ViewModel 상태 → `notifyListeners()` → 화면

**수업 개념 연결**: 5장 생성형AI(API 호출·프롬프트·로딩/에러), 6장 비동기HTTP(async/await, statusCode, jsonDecode)

**빠뜨리기 쉬운 포인트**: ① API 키(`GEMINI_API_KEY`)는 `String.fromEnvironment`로 실행 때 주입하고 저장소에 없다 ② 프롬프트로 AI가 "대신 답하지 않기"와 "말하지 않은 사실 쓰지 않기"를 막는다 ③ Gemini는 키 오류를 400·403으로 주므로 `geminiError()`가 401로 바꾼다

#### Q6. AI 도우미(챗봇) 기능의 흐름과 입력 검증을 설명하시오

🔎 `[흐름:AI도우미 3]` `[입력검증]` `[수업:4장 상태관리]`

**한 줄 결론**: `Form` + `validator`로 빈 값과 300자 초과를 막은 뒤 `AssistantViewModel.send()`가 Repository에 질문을 보낸다. 응답이나 오류를 상태에 넣으면 화면이 다시 그려진다.

**본문**: `assistant_screen.dart`의 `_AssistantViewState`는 `GlobalKey<FormState>`인 `_formKey`와 `TextEditingController`를 가진다. 입력칸의 `validator`가 빈 값과 `_kMaxQuestionLength`(300자) 초과를 막는다. 전송 버튼은 `IconButton.filled`이고, `vm.isSending`이면 `onPressed`가 null이라 중복 전송이 안 된다. `_submit()`은 `_formKey.currentState!.validate()`를 확인하고 입력칸을 비운 뒤 `vm.send(text, locale)`를 부른다. `AssistantViewModel.send()`는 맨 앞에서 `if (_isSending || _disposed) return;`으로 중복 요청을 막는다. 질문 `ChatMessage`를 추가하고 `notifyListeners()`를 부른 뒤 `await _repository.ask()`를 실행한다. `ApiChatRepository`는 `ChatApiService.postChat()`의 Map을 `ChatAnswer.fromJson`으로 바꾼다. `DemoChatRepository`는 `DemoChatScripts.match()` 대본이나 서비스 이름 검색(`_findService`)으로 답한다. 오류는 `TimeoutException`, `ChatApiException`의 409·429, 기타로 나눠 `AppStrings`의 문구로 보여준다. `TextEditingController`는 `dispose()`에서 정리한다.

**단계 요약**: 입력 → `validator` → `_submit()` → `validate()` → `send()` → `notifyListeners()` → `ask()` → `postChat()` → `ChatAnswer.fromJson` → `notifyListeners()` → `_MessageBubble`

**수업 개념 연결**: 4장 Form·validator, 5장 생성형AI 로딩/에러, 7장 ChangeNotifier

**빠뜨리기 쉬운 포인트**: 버튼 비활성화(`isSending ? null : _submit`)와 ViewModel 안의 중복 차단이 이중으로 걸려 있다

#### Q7. 비동기 처리와 에러 처리를 어떻게 했는지 설명하시오

🔎 `[비동기]` `[수업:6장 비동기HTTP]`

**한 줄 결론**: 모든 비동기 로드는 `async/await` + `try/catch/finally` 형태다. await 뒤에는 `mounted`(화면) 또는 `_disposed`(ViewModel)를 확인하고, 로딩 해제는 `finally`에서 한다.

**본문**: 화면의 한 번 로드는 `try { … if (!mounted) return; setState } catch { 오류 문구 } finally { if (mounted) 로딩 해제 }` 형태다. 예를 들어 `_CallSummaryScreenState._load()`는 `getMessages()`와 `summarize()`를 await한다. 성공하면 `setState(() => _summary = summary)`, 실패하면 `_aiError()` 문구를 넣고, `finally`에서 `_isLoading`을 끈다. ViewModel도 같은 모양이다. `ProfileViewModel.load()`는 `_isLoading` 중복 차단 → `notifyListeners()` → `try { await _repository.load() } catch { _loadFailed = true } finally { if (!_disposed) notifyListeners(); }` 순서다. 네트워크 쪽은 `ChatApiService.postChat()`(30초)과 `AiTextService.ask()`(20초)에 `.timeout`을 걸어 무한 대기를 막는다. 상태 코드가 200이 아니면 `ChatApiException`/`AiApiException`을 던져 ViewModel이 코드별 문구를 고르게 한다. 실시간 데이터는 `Stream`을 `listen`하고(`CallViewModel.start()`), `onError` 콜백으로 `callLoadFailed` 문구를 띄운다. 구독은 `dispose()`에서 `cancel()`한다. 신청서 패널 갱신(`_updateForm()`)처럼 부가 기능의 실패는 `catch`에서 무시해서 핵심 통역 흐름을 막지 않는다.

**단계 요약**: 중복 차단 → 로딩 true + `notifyListeners()` → `try { await … }` → `catch`(오류 문구) → `finally`(로딩 false + `notifyListeners()`/`setState`) → `mounted`/`_disposed` 확인

**수업 개념 연결**: 6장 Future/async/await·http 상태 코드, 4장 State 생명주기(mounted), 8장 Stream

**빠뜨리기 쉬운 포인트**: `.then` 대신 async/await를 쓴다는 것과, dispose 뒤 `notifyListeners()`를 부르지 않으려고 `_disposed` 플래그를 둔다는 것

#### Q8. 실시간 통신(Firestore Stream)을 어디서 어떻게 썼는지 설명하시오

🔎 `[통신]` `[수업:8장 실시간통신]` `[흐름:통역통화 1]` `[흐름:통역통화 3]`

**한 줄 결론**: `CloudCallService`가 Firestore `snapshots()` Stream을 만들고, Repository가 `map`으로 모델 Stream으로 바꾼다. ViewModel이 `listen`해서 상태를 갱신한다.

**본문**: `services/cloud_call_service.dart`는 Firebase 호출을 한 클래스에 모은다. `callSnapshots()`는 `calls/{callId}` 문서를, `messageSnapshots()`는 `messages`를 `orderBy('createdAt')` 순서로, `incomingSnapshots()`는 `where('staffDepartmentId')`와 `where('status', isEqualTo: 'calling')` 조건으로 계속 받는 Stream이다. `FirebaseCallRepository.watchCall()`은 `.where((snap) => snap.exists).map((snap) => CallRoom.fromDoc(...))`로 Stream을 모델로 바꾼다. `CallViewModel.start()`는 `watchCall(callId).listen(_onRoom)`과 `watchMessages(callId).listen(_onMessages)`로 구독하고, `StreamSubscription`을 필드에 저장했다가 `dispose()`에서 `cancel()`한다. 한 폰이 `sendMessage()`(add)나 `setTurn()`(update)으로 문서를 바꾸면 다른 폰의 콜백이 자동으로 불린다. 그래서 별도 소켓 서버 없이 두 폰이 동기화된다. `_onMessages()`는 처음 받은 목록을 `_seeded` 플래그로 "이미 재생한 것"으로 표시해서, 입장 전 메시지를 다시 재생하지 않는다. `StaffWaitingViewModel.start()`도 `watchIncoming()`을 listen해서 새 통화 요청을 실시간으로 목록에 보여준다.

**단계 요약**: `CloudCallService.xxxSnapshots()` → `FirebaseCallRepository.watchXxx()`(`map` → `fromDoc`) → ViewModel `listen` → 상태 갱신 + `notifyListeners()` → 화면 / `dispose()`에서 `cancel()`

**수업 개념 연결**: 8장 실시간통신(Stream, listen), 7장 MVVM 계층 분리

**빠뜨리기 쉬운 포인트**: `serverTimestamp`는 내 폰의 첫 snapshot에서 null일 수 있어 모델(`CallMessage.fromDoc`)에서 null을 처리한다

#### Q9. 왜 abstract Repository + Demo/Api 구현 구조를 택했는지 설명하시오

🔎 `[구조]` `[수업:7장 Provider MVVM]` `[흐름:앱시작 1]`

**한 줄 결론**: 화면·ViewModel이 계약(abstract)에만 의존하게 해서, API 키나 서버가 없을 때 Demo로 바꿔도 다른 코드를 고치지 않기 위해서다.

**본문**: `repositories/translation_repository.dart`의 `abstract class TranslationRepository`는 `translate`, `summarize`, `polishReason` 세 함수의 모양만 정한다. `ApiTranslationRepository`는 `AiTextService`로 실제 AI를 부르고, `DemoTranslationRepository`는 시연 대사 키워드로 정해진 번역과 요약을 돌려준다. `main.dart`의 `main()`은 `const geminiKey = String.fromEnvironment('GEMINI_API_KEY');`가 비었는지에 따라 둘 중 하나를 `TranslationRepository` 타입 변수에 넣고, `Provider<TranslationRepository>.value`로 등록한다. `CallViewModel`은 생성자에서 `TranslationRepository`만 받으므로 어떤 구현이 들어왔는지 모른다. 같은 방식이 `ChatRepository`(`CAIN_API_BASE`), `VoiceRepository`에도 쓰였다. 덕분에 키 없이도 통화 → 요약 → 신청서 전체 흐름을 시험하고 시연할 수 있다. 계층 규칙(Repository는 BuildContext 금지, 화면은 `XxxRepository()` 직접 생성 금지)도 지켜진다. `CallRepository`는 Demo 없이 `FirebaseCallRepository`만 쓴다.

**단계 요약**: abstract 계약 → Api/Demo 구현 → `main()`에서 `String.fromEnvironment`로 선택 → `Provider<T>.value` 등록 → ViewModel은 계약 타입으로 받음

**수업 개념 연결**: 7장 MVVM·Repository 패턴, 2장 Dart 클래스·abstract

**빠뜨리기 쉬운 포인트**: 화면이 `context.read<TranslationRepository>()`로 꺼내 ViewModel 생성자에 넘긴다는 연결 지점

#### Q10. 신청서 작성 기능의 흐름을 설명하시오

🔎 `[흐름:신청서작성 1]` ~ `[흐름:신청서작성 8]`

**한 줄 결론**: 통화 중 발화로 신청서 칸이 실시간으로 채워지고, 통화 후 부족한 신청 사유를 음성으로 받아 AI가 정리한다. 마지막으로 원본 PDF 양식에 채워 미리보기·수정·공유한다.

**본문**: 통화 시작 때 `ScholarshipInquiryViewModel.startCall()`이 `FormRepository.initFromProfile()`로 가입 정보를 `calls/{callId}/form/current`에 넣는다. 통화 중에는 `CallViewModel._updateForm()`이 발화마다 `FormRepository.updateFromMessage()`를 부른다. `DemoFormRepository`가 '신청 대상', '12월', '이메일' 같은 키워드를 찾아 `'fields.deadline'` 같은 점 표기 update로 칸 하나씩 채운다. 학생 폰의 `FormLivePanel`은 `watchForm()` 스트림 값을 받아 새로 채워진 칸을 2초 강조한다. 통화 요약 뒤 `FormWorkScreen`의 `ApplicationViewModel.start()`는 `findForm()`의 `async*` 단계를 보여준다. [정보 확인]을 누르면 `startReview()` → `_ask()`가 신청 사유 질문을 음성으로 재생하고 `_startListening()`으로 답을 듣는다. `_polish()`는 `TranslationRepository.polishReason()`으로 한국어 정리본과 영어 역번역(`ReasonDraft`)을 받는다. [맞아요]를 누르면 `_FormWorkBodyState._confirm()` → `confirm()`이 `saveStudentAnswers()`로 `source: 'student'`와 `status: 'drafted'`를 저장하고 `FormReviewScreen`으로 간다. `_FormReviewScreenState._load()`는 `buildFile()` → `FormFillService.fillBytes()`/`saveFile()`로 원본 PDF에 값을 채워 미리보기를 보여준다. `_edit()`는 `FormEditScreen`과 `Map<String, String>`을 주고받아 수정 후 PDF를 다시 만든다. `_share()`는 `SharePlus`로 파일을 공유한다.

**단계 요약**: `initFromProfile()` → `_updateForm()` → `updateFromMessage()` → `watchForm` → `FormLivePanel` → `ApplicationViewModel.start()` → `startReview()` → `_polish()`(AI) → `confirm()` → `buildFile()`(PDF) → `_edit()` → `_share()`

**수업 개념 연결**: 8장 Stream(watchForm), 5장 생성형AI(polishReason), 4장 Navigator 데이터 왕복(push/pop Map)

**빠뜨리기 쉬운 포인트**: 칸마다 `FormFieldValue.source`(`'call'`/`'student'`)와 `messageId`로 값의 출처를 남긴다(임의 작성 금지의 근거)

#### Q11. 통화 요약 기능의 흐름을 설명하시오

🔎 `[흐름:통화요약 1]` ~ `[흐름:통화요약 5]`

**한 줄 결론**: 통화가 끝나면 `CallSummaryScreen`이 Firestore에서 대화 전체를 읽고, AI에 5개 키 JSON으로 요약하게 해서 표로 보여준다.

**본문**: `CallViewModel`의 상태가 `ended`가 되면 `_CallBodyState._onVmChanged()`가 학생 폰에서 `_openSummary()`를 불러 `Navigator.push<String>(CallSummaryScreen(callId: ...))`을 실행한다. `_CallSummaryScreenState.initState()`는 `_load()`를 부른다. `_load()`는 `context.read<CallRepository>().getMessages()`로 대화를 한 번 읽는다. 그다음 `TranslationRepository.summarize(messages, lang: locale)`를 await해서 학생의 앱 언어로 요약을 받는다. `ApiTranslationRepository.summarize()`는 `학생:`/`담당자:` 줄로 대화를 만들고, eligibility, documents, formLocation, submitMethod, deadline 5개 키 JSON만 답하라고 지시하며 `maxOutputTokens: 600`으로 호출한다. 응답은 `_decodeObject()`에서 `jsonDecode`한 뒤 `CallSummary.fromJson`이 빠진 키를 빈 문자열로 처리한다. 성공하면 `setState(() => _summary = summary)`로 `_SummaryRow`를 그리고, 실패하면 `_aiError()` 문구와 [다시 시도](`_retry()`)를 보여준다. [신청서 작성]은 `_openFormWork()`로 `FormWorkScreen`을 연다. 돌아온 값이 `'home'`이면 `Navigator.pop(context, 'home')`으로 위로 전달한다.

**단계 요약**: `_onVmChanged()` → `_openSummary()` → `initState()` → `_load()` → `getMessages()` → `summarize()` → `AiTextService.ask()` → `_decodeObject()` → `CallSummary.fromJson` → `setState` → `_SummaryRow`

**수업 개념 연결**: 4장 setState 비동기 로드, 5장 생성형AI 프롬프트, 6장 JSON 파싱

**빠뜨리기 쉬운 포인트**: 이 화면은 ViewModel 없이 `setState` + `context.read`로 구현했다

#### Q12. 앱이 시작되어 첫 화면이 결정되는 과정을 설명하시오

🔎 `[흐름:앱시작 1]` ~ `[흐름:앱시작 6]`

**한 줄 결론**: `main()`이 Firebase를 초기화하고 Provider를 등록한다. 그 뒤 `_StartScreen`이 `LocaleProvider`와 `ProfileViewModel` 상태를 보고 첫 화면을 고른다.

**본문**: `main()`은 `WidgetsFlutterBinding.ensureInitialized()` 뒤 `await Firebase.initializeApp(options: firebaseOptions)`로 Firebase를 runApp 전에 초기화한다. 그다음 키 유무로 Repository 구현을 고르고 `runApp(MultiProvider(...))`을 실행한다. `LocaleProvider`는 `create: (_) => LocaleProvider()..load()`로 등록되고, main에서 await하지 않는다. 그래서 처음에는 `_StartScreen.build()`가 `isLoaded`가 false인 것을 보고 `CircularProgressIndicator`를 그린다. `load()`가 SharedPreferences를 읽고 `notifyListeners()`를 부르면 `_StartScreen`이 다시 그려진다. 저장된 언어가 없으면 `LanguageSelectScreen`을 보여준다. 언어가 있으면 `context.watch<ProfileViewModel>()`을 처음 읽는데, 이때 `ProfileViewModel..load()`가 실행되어 `ProfileRepository.load()`가 익명 로그인(`ensureSignedIn()`)과 `users/{uid}` 문서 읽기를 한다. 결과에 따라 실패면 `_LoadErrorView`, 문서가 없으면 `RoleSelectScreen`, 담당자면 `StaffWaitingScreen(departmentId: ...)`, 학생이면 `HomeScreen`을 그린다. 이 과정은 모두 push가 아니라 상태 분기다.

**단계 요약**: `ensureInitialized()` → `Firebase.initializeApp` → Repository 선택 → `runApp(MultiProvider)` → `LocaleProvider.load()` → `_StartScreen` → `ProfileViewModel.load()` → 첫 화면

**수업 개념 연결**: 7장 Provider, 4장 위젯 재빌드, 6장 async/await

**빠뜨리기 쉬운 포인트**: `ProfileViewModel`은 언어 선택 뒤 `_StartScreen`이 처음 읽을 때 만들어진다(지연 생성). 그래서 오류 문구가 선택한 언어로 나온다.

#### Q13. 서비스 안내 화면들의 이동과 'home'/'again' 결과 전달을 설명하시오

🔎 `[흐름:서비스안내 6]` `[화면이동]`

**한 줄 결론**: 안내 화면들은 `await Navigator.push<String>`으로 연결된다. 완료 화면이 돌려준 `'again'`은 단계 처음으로, `'home'`은 각 화면이 다시 pop해서 홈까지 전달한다.

**본문**: `ServiceListScreen`의 `_openDetail()`, `ServiceDetailScreen`의 `_goToPreVisit()`, `PreVisitScreen`의 `_goToSteps()`는 모두 `final result = await Navigator.push<String>(...)` 뒤 `if (!mounted) return; if (result == 'home') Navigator.pop(context, 'home');` 모양이다. `GuideStepScreen`의 마지막 단계에서 `_GuideStepViewState._complete()`가 `CompletionScreen(serviceId: ...)`을 연다. `CompletionScreen`은 [다시 보기](`viewAgain`)에 `Navigator.pop(context, 'again')`, [홈으로](`goHome`)에 `Navigator.pop(context, 'home')`을 둔다. `_complete()`는 `'again'`이면 `context.read<GuideViewModel>().restart()`로 `_currentIndex`를 0으로 돌리고 `notifyListeners()`한다. `'home'`이면 자기도 `pop(context, 'home')`한다. 이렇게 `'home'`이 `PreVisitScreen` → `ServiceDetailScreen` → `ServiceListScreen`으로 연쇄 전달되어 홈 화면이 나온다. 각 화면은 생성자로 `serviceId`만 받고, 데이터는 `context.read<ServiceRepository>().getById()`로 다시 불러온다.

**단계 요약**: `push<String>` 연쇄 → `CompletionScreen.pop('again'|'home')` → `_complete()` → `restart()` 또는 `pop('home')` → 부모들이 `pop('home')` 연쇄

**수업 개념 연결**: 4장 Navigator 데이터 왕복, 7장 ChangeNotifier(`restart()`)

**빠뜨리기 쉬운 포인트**: 홈 탭에서 연 화면은 결과를 await하지 않는다. 그러나 홈이 루트라서 결과적으로 홈에 도착한다.

#### Q14. "통역 통화에 새 언어(예: 중국어 학생)를 추가하려면" 어느 파일을 바꾸나

🔎 `[흐름:통역통화 5]` `[흐름:통역통화 6]` `[구조]`

**한 줄 결론**: 언어 결정은 `CallViewModel`의 getter와 Repository 프롬프트에 모여 있다. 그래서 주로 `viewmodels/call_view_model.dart`, `repositories/api_translation_repository.dart`, `repositories/firebase_call_repository.dart`를 바꾼다.

**본문**: 지금 통화 언어는 `CallViewModel`의 `_myLang`(학생 `'en'`, 담당자 `'ko'`), `_otherLang`, `_myLocaleId`(`'en_US'`/`'ko_KR'`)로 고정되어 있다. 음성 인식 언어는 `_startListening()`에서 `SpeechService.start(localeId: _myLocaleId)`로, 번역 방향은 `_finishTurn()`에서 `translate(original, from: _myLang, to: _otherLang)`으로, 음성 언어는 `_speak(m.translated, _myLang)`으로 넘어간다. 따라서 학생 언어를 가입 정보나 통화방 값에서 읽도록 이 getter들을 바꿔야 한다. 통화방을 만드는 `FirebaseCallRepository.createCall()`은 `'studentLang': 'en'`을 저장하므로 이 값도 바꿔야 한다. `ApiTranslationRepository`의 `_names` 표에는 `'zh': '중국어'`가 이미 있어서 프롬프트는 그대로 쓸 수 있다. 신청 사유 단계도 `ApplicationViewModel`의 `_studentLang`, `_studentLocaleId`가 `'en'`, `'en_US'`로 고정되어 있어 함께 바꿔야 한다. Demo로 시연하려면 `DemoTranslationRepository`의 정해진 대사도 추가해야 한다. 화면 문구는 `app_strings.dart`가 이미 4개 언어를 지원한다.

**단계 요약**: `CallViewModel._myLang/_otherLang/_myLocaleId` → `FirebaseCallRepository.createCall()`의 `studentLang` → `ApplicationViewModel._studentLang` → (Demo) `DemoTranslationRepository`

**수업 개념 연결**: 7장 MVVM(로직이 ViewModel·Repository에 모여 있어 화면은 수정 불필요)

**빠뜨리기 쉬운 포인트**: 화면(`call_screen.dart`)은 바꿀 필요가 없다는 점이 MVVM 분리의 장점이다

#### Q15. "AI 도우미를 실제 서버 대신 다른 AI로 바꾸려면" 어느 파일을 바꾸나

🔎 `[흐름:AI도우미 5]` `[수업:7장 Provider MVVM]`

**한 줄 결론**: `ChatRepository` 계약을 구현하는 새 클래스를 `repositories/`에 만들고, `main.dart`의 선택 코드만 바꾸면 된다. 화면과 `AssistantViewModel`은 그대로 둔다.

**본문**: `AssistantViewModel`은 생성자에서 `ChatRepository`를 받아 `ask(question:, locale:, serviceId:, stepId:)`만 부르고, 결과로 `ChatAnswer`(`status`, `answer`, `references`)를 기대한다. 지금은 `main.dart`에서 `CAIN_API_BASE`가 비면 `DemoChatRepository`, 아니면 `ApiChatRepository(service: ChatApiService(baseUrl: apiBase))`를 쓴다. 다른 AI를 쓰려면 `services/`에 HTTP 호출 클래스를 만든다. 그다음 `repositories/`에 `implements ChatRepository`인 구현을 만들어 응답을 `ChatAnswer`로 바꾸고, `main.dart`의 `chatRepository` 선택식에 넣으면 된다. 409·429 같은 오류 문구 분기는 `AssistantViewModel.send()`에 있으므로, 새 Service도 비정상 상태 코드에서 `ChatApiException`을 던지면 문구가 그대로 동작한다. 새 문구가 필요하면 `app_strings.dart`의 `AppStrings`에 4개 언어로 추가한다.

**단계 요약**: 새 Service(http) → 새 `XxxChatRepository implements ChatRepository` → `main.dart` 선택식 → (선택) `AppStrings` 문구

**수업 개념 연결**: 7장 Repository 교체, 6장 http

**빠뜨리기 쉬운 포인트**: `AssistantScreen`은 `context.read<ChatRepository>()`로 꺼내므로 화면 코드 변경이 0이다

#### Q16. `CallViewModel`의 역할과 `CallState`를 설명하시오

🔎 `[상태관리]` `[흐름:통역통화 4]` ~ `[흐름:통역통화 8]`

**한 줄 결론**: `CallViewModel`은 통역 통화의 모든 상태(차례, 듣기, 번역, 재생, 종료)와 타이머·스트림을 관리하는 ChangeNotifier다. `CallState` enum으로 지금 무엇을 하는지 나타낸다.

**본문**: `enum CallState { connecting, listening, translating, waitingOther, playing, ended }`는 통화 화면에 보이는 상태다. `CallViewModel`은 `CallRepository`, `TranslationRepository`, `VoiceRepository`, `FormRepository`를 생성자로 받고, `SpeechService`는 직접 가진다. 상태 변수는 `_state`, `_room`, `_messages`, `_currentText`, `_seconds`, `_muted` 등이다. 타이머 두 개(`_timer`: 5초 침묵·10초 무응답, `_clock`: 통화 시간 `Timer.periodic`)와 구독 세 개(`_callSub`, `_msgSub`, `_formSub`)를 가진다. 상태 전이 규칙도 있다. `_finishTurn()`, `toggleMute()`, `_endLocal()`은 상태를 먼저 바꾸고 `_speech.stop()`을 부른다. 안드로이드가 스스로 듣기를 끝내면 `_onStatus()`가 다시 듣기를 시작하는데, 이렇게 해야 다시 시작하지 않는다. 재생 대기열 `_queue`와 `_draining` 플래그는 음성이 겹치지 않게 하나씩 재생한다. `_myTurnUsed`는 같은 차례에 두 번 듣지 않게 막는다. 화면을 나가면 `dispose()`가 구독·타이머를 취소한다. 통화가 아직 끝나지 않았으면 `_endSilently()`로 `status: 'ended'`를 저장한다. 화면(`_CallBodyState.build()`)은 `vm.state`에 따라 문구와 버튼만 바꾼다.

**단계 요약**: `connecting` → (`talking` 수신) `playing`(안내) → `waitingOther` → (내 차례) `listening` → (5초 침묵) `translating` → `waitingOther` → (상대 메시지) `playing` → `setTurn` → … → `ended`

**수업 개념 연결**: 7장 ChangeNotifier, 8장 Stream·Timer, 6장 async/await

**빠뜨리기 쉬운 포인트**: ViewModel은 Navigator를 쓰지 않는다. 종료 시 이동은 화면이 `addListener(_onVmChanged)`로 처리한다.

#### Q17. 가입 기능과 Form 검증을 설명하시오

🔎 `[흐름:가입 1]` ~ `[흐름:가입 5]` `[입력검증]`

**한 줄 결론**: 역할 선택 뒤 `Form` + `validator`로 입력을 검사하고, `ProfileViewModel.save()`가 Firebase 익명 로그인 uid의 `users/{uid}` 문서에 저장한다. 그러면 `_StartScreen`이 다음 화면으로 바뀐다.

**본문**: `RoleSelectScreen`의 `_RoleCard`는 학생이면 `SignUpScreen`, 담당자면 `StaffSetupScreen`을 `Navigator.push<bool>`로 연다. `SignUpScreen`은 `GlobalKey<FormState>`와 `TextEditingController`들을 두고, `validator`로 빈 값, 학번 숫자 10자리, 이메일 `@` 포함을 검사한다. `StaffSetupScreen`은 `initState`에서 `_loadContacts()`로 부서 목록(`ContactRepository.getAll()`)을 불러와 선택하게 하고, 미선택을 `validator`로 막는다. `_submit()`은 `validate()`가 통과하면 `UserProfile`을 만들어 `context.read<ProfileViewModel>().save(profile, locale)`를 await한다. `ProfileViewModel.save()`는 `_isLoading` 상태로 버튼을 막고 `ProfileRepository.save()`를 부른다. 이 함수는 `ensureSignedIn()`으로 uid를 확보한 뒤 `CloudCallService.setUserDoc(uid, profile.toJson())`으로 저장한다. 성공하면 `_profile`이 바뀌고 `notifyListeners()`가 불린다. 화면은 `if (!mounted) return;` 뒤 `Navigator.pop(context, true)`로 닫힌다. 아래에 있던 `_StartScreen`이 새 `profile`을 보고 `HomeScreen`이나 `StaffWaitingScreen`을 그린다.

**단계 요약**: `_RoleCard` → `push<bool>` → `validator` → `_submit()` → `ProfileViewModel.save()` → `ProfileRepository.save()` → `setUserDoc()` → `notifyListeners()` → `pop(true)` → `_StartScreen` 재빌드

**수업 개념 연결**: 4장 Form·validator·TextEditingController, 7장 ChangeNotifier, 6장 async

**빠뜨리기 쉬운 포인트**: 홈 전환은 pop 결과(`true`)가 아니라 `ProfileViewModel` 상태 변화로 일어난다(`RoleSelectScreen`은 결과를 await하지 않음)

### 9. 참고 (코드에서 확인한 사실)

- `campus_screen.dart`, `directory_screen.dart`, `online_screen.dart`는 코드에 있지만 현재 어느 화면에서도 열리지 않는다.
- 비밀 값(API 키, Firebase 설정)은 저장소에 없다. `cain/env.json`, `cain/lib/config/firebase_config.dart`, `cain/lib/firebase_options.dart`, `android/app/google-services.json`은 `.gitignore`에 있다.
- 테스트: `test/demo_chat_scripts_test.dart`는 `DemoChatScripts.match()`가 시연 대본 질문에 맞는 답을 돌려주는지 검사한다.
