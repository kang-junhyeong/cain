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
| `cain/env.json` | `MAPS_API_KEY`, `TMAP_APP_KEY`, `OPENAI_API_KEY` | `cain/env.example.json`을 복사해 값 입력. `OPENAI_API_KEY`는 비워도 됨(Demo 모드) |
| `cain/lib/config/firebase_config.dart` | `firebaseOptions` (apiKey, appId, messagingSenderId, projectId, storageBucket) | 10장 lab10 형식. 팀원에게 받기 |

- 두 파일과 `flutterfire configure` 생성물(`lib/firebase_options.dart`, `android/app/google-services.json`, `firebase.json`)은 `.gitignore`에 있다. **커밋하지 않는다.**

### 2. 실행 명령 (`cain` 폴더에서)

```
flutter pub get
flutter run --dart-define-from-file=env.json
```

### 3. Demo / Api 모드

`OPENAI_API_KEY`가 비어 있으면 Demo, 값이 있으면 Api 구현을 쓴다 (`main.dart`에서 교체).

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
