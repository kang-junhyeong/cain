# Cain 개선 작업 프롬프트 (Claude Code용)

> 사용법: 안드로이드 스튜디오의 Claude Code에서 Cain 저장소 루트를 연 뒤, 아래 `---` 아래 내용을 통째로 붙여 넣는다.
> 한 번에 끝내려 하지 말고 **Phase 단위로 진행·검증·커밋**하게 되어 있다.

---

## 0. 역할과 목표

너는 10년차 Flutter/Firebase 시니어 개발자다. 지금부터 이 저장소(Cain, Flutter 앱은 `cain/` 폴더)를 아래 **목표 구조**로 개선한다.

**Cain 한 줄 정의**
외국인 유학생과 학교 담당자가 각자 Cain 앱으로 통화한다. 말이 **문장 단위로 실시간 번역돼 음성으로** 전달된다. 그동안 AI가 대화에서 **요구사항(어떤 장학금·서류인지)과 신청서 칸 값을 찾아**, 양쪽 화면의 **원본 양식 위에 실시간으로 채워 보여 준다**.

**목표 구조 (사용자가 원하는 원리)**
```
① 음성 → ② 텍스트(받아쓰기) → ③ 번역 → ④ 번역 텍스트 → ⑤ 음성 합성 → 상대 폰 재생
            │                          │
            └── ②·④ 시점에 AI가 대화를 분석 ──┘
                 - 요구사항 탐지 (어떤 공지·서류인지) → 양쪽 UI에 해당 서류 표시
                 - 신청서 칸 값 추출 → 원본 양식 위에 실시간 채움
                 - 처음 판단이 틀리면 대화를 계속 들으며 다시 찾음 (재판단)
```

## 1. 반드시 지킬 원칙

1. **코드 작성 방식은 수업 코드 기준**이다. View → ViewModel → Repository → Service 4계층, Provider `ChangeNotifier` MVVM을 쓴다. Repository는 abstract 계약 + 구현(Api/Demo)으로 나누고, 역할별 최상위 폴더를 유지한다. 수업 범위 밖 기술을 쓸 때는 주석에 `[강의 밖]`을 붙인다.
2. **기획(기능·화면·데이터)은 이 프롬프트와 Git 저장소가 기준**이다. 둘이 충돌하면 작업 전에 나에게 묻는다.
3. **기말 시험(12/9)은 이 저장소 코드를 설명하는 오픈북 서술형**이다. 교수님이 Ctrl+F로 찾는다. 그러므로 바꾼 코드에는 기존 규칙대로 `[흐름:…]`, `[상태관리]`, `[수업:N장 …]`, `[강의 밖]` 태그 주석을 반드시 단다. Phase 6에서 README와 `기획/` 시험 문서를 코드와 일치시킨다. **코드와 다른 주석은 남기지 않는다.**
4. **녹음은 절대 끊기면 안 된다.** 번역·전송·분석은 모두 백그라운드에서 돌고, 말하는 동안 마이크 스트림은 멈추지 않는다.
5. **끼어들기는 없다.** 한 사람씩 말한다. 듣는 쪽은 재생 중 마이크가 꺼져 있고 말할 수 없다. 기존의 차례(turn) 구조를 재사용한다.
6. **기존 테스트를 깨지 않는다.** 깨지면 이유를 설명하고 테스트를 새 구조에 맞게 고친다. 새 로직(분할기, 분석 결과 병합, 좌표 변환, 마감일 파싱)에는 Fake 기반 단위 테스트를 추가한다.
7. **작업 브랜치 `feature/live-ai`에서 진행**한다. Phase마다 `flutter analyze`와 `flutter test`를 통과한 뒤 커밋한다. **main 병합과 push는 내 확인을 받은 뒤** 한다. 팀원 공유가 필요한 문서 변경도 먼저 요약해서 보여 준다.
8. 비밀값(`env.json`, `lib/config/firebase_config.dart`, 서비스 계정 키)은 커밋하지 않는다. 필요한 예시 파일(`*.example`)만 커밋한다.
9. 모델 이름과 API 필드는 **구현 시점에 공식 문서로 다시 확인**한다(아래 값은 2026-12 기준).
10. **AI는 Gemini만 쓴다.** 다른 회사 API나 다른 음성 인식 서비스는 쓰지 않는다. 결제와 크레딧은 **내 Firebase 프로젝트**에서 나가야 한다.
    - 지금처럼 그 Firebase 프로젝트에 만들어진 Gemini Developer API 키(`env.json`의 `GEMINI_API_KEY`)로 REST와 Live WebSocket을 직접 호출한다. `firebase_ai` SDK는 도입하지 않는다(SDK에는 받아쓰기 전용 모델과 `customVocabulary`가 없다).
    - 새 기능(Live 받아쓰기, 분석, 공지 수집기)도 **같은 키, 같은 프로젝트**를 쓴다. GitHub Actions의 `GEMINI_API_KEY` Secret도 같은 키로 넣는다.
    - 작업 전에 이 키가 해당 Firebase 프로젝트에 속해 있는지, 그 프로젝트에서 Generative Language API가 켜져 있는지 확인하는 방법을 나에게 알려 준다(Google AI Studio 키 목록이나 Google Cloud 콘솔에서 키의 프로젝트를 확인).
    - 새로 쓰는 모델(`gemini-3.5-transcribe-live`)이 이 키로 호출되는지 `tool/` 아래에 짧은 연결 테스트를 만들어 먼저 확인한다.

## 2. 현재 코드 상태 (작업 전에 직접 확인할 것)

- 번역 단위: 음성 인식 결과가 **5초 동안 바뀌지 않으면** 말한 전체를 한 번에 번역한다. `_finishTurn()`이 번역 전에 `_speech.stop()`으로 마이크를 끈다(`viewmodels/call_view_model.dart` 541-600 부근).
- 음성 인식: `speech_to_text`. 안드로이드가 2~3초 쉬면 스스로 꺼져서 0.5초 뒤 재시작한다. 이 틈에 한 말이 잘릴 수 있다(`call_view_model.dart` 501-527).
- 신청서 칸: `DemoFormRepository.updateFromMessage()`의 **고정 키워드 규칙**이다(`repositories/demo_form_repository.dart` 104-137). `main.dart` 67-68은 항상 Demo를 주입한다. `form_repository.dart` 12의 주석은 `ApiFormRepository`로 교체할 수 있게 열어 두었다.
- 장학금: `assets/data/scholarships.json` 1건이 고정이고, `findByUrl`은 URL이 틀려도 첫 번째를 돌려준다.
- 신청서 패널: 학생 폰에만 있다(`watchForm`은 학생만 구독).
- PDF: 마지막 검토 화면에서 파일을 만들어 `SfPdfViewer.file`로 연다. 좌표는 `assets/forms/form_map.json`이고 원본은 입력 칸 없는 HWP 출력 PDF다. 통화로 채운 grade, eligibility, documents, deadline, submitMethod, email은 form_map에 좌표가 없다.
- 보안: `firestore.rules`는 `request.auth != null`만 검사하고, 앱은 익명 로그인을 쓴다. 즉 누구나 모든 통화와 신청서를 읽고 쓸 수 있다.
- 주석 오류: `services/ai_text_service.dart` 15·44("키가 없으면 Demo" → 실제로는 `CAIN_DEMO`일 때만 Demo), 111(`'input'` → 실제 키는 `contents`), `repositories/translation_repository.dart` 2·`voice_repository.dart` 2("main.dart가 GEMINI_API_KEY로 고른다" → 실제로는 `CAIN_DEMO`로 고른다).
- AI 호출: `firebase_ai` SDK는 쓰지 않는다. Firebase 프로젝트의 Gemini Developer API 키로 `http.post`를 써서 REST를 직접 호출한다(`ai_text_service.dart`, `voice_service.dart`).

## 3. 목표 아키텍처

```
[말하는 폰]
 Mic(record, PCM16 16kHz 연속 스트림)
   → LiveSttService (WebSocket: gemini-3.5-transcribe-live, customVocabulary=용어사전)
       interim → 화면 자막(내 말)
       final(쉼마다 발생) → Segment(문장) 큐
   → CallViewModel: Segment마다 [번역 → sendSegment 트랜잭션]  ※ 마이크는 계속 켜져 있음
   → ConversationAnalyzer(디바운스): 전체 대화 + 공지 후보 + 현재 신청서 → Gemini(JSON) → analysis/current, form/current 갱신
[Firestore]
 calls/{id}                방 상태(turn, activeTurnId, speakerDone, lastPlayedSeq …)
 calls/{id}/messages       문장 단위 메시지(seq, turnId, segmentIndex, isLastOfTurn)
 calls/{id}/analysis/current  요구사항 판단(intent, noticeId, confidence, 후보, 근거)
 calls/{id}/form/current   칸 값(value, source, confidence, evidence, editedByUser)
 notices/{id}              GitHub Actions가 수집한 공지(expiresAt → TTL 자동 삭제)
 formTemplates/{id}        좌표가 등록된 양식(form_map 내용 + 원본 PDF 경로)
[듣는 폰]
 messages snapshots → seq 순서 큐 → TTS 재생(마이크 OFF) → 문장별 ack
 양쪽 폰: analysis·form snapshots → 원본 양식 오버레이에 실시간 표시
```

Repository 계약(신규·변경). 모두 `main.dart`에서 `CAIN_DEMO`로 Api/Demo를 교체한다.
- `SttRepository`(신규): `Stream<SttEvent> start(lang)`, `Future<void> stop()`. 구현은 `LiveSttRepository`(Gemini Live)와 `DemoSttRepository`(테스트·오프라인용, 기존 `SpeechService` 래핑)다. `ApplicationViewModel`의 `SpeechService` 직접 생성도 이 계약 주입으로 바꾼다.
- `ConversationAnalysisRepository`(신규): `Future<AnalysisResult> analyze(...)`. 구현은 `ApiAnalysisRepository`와 `DemoAnalysisRepository`(기존 키워드 규칙을 여기로 이동)다.
- `FormRepository`: `ApiFormRepository`를 추가해 분석 결과를 병합해 저장한다. Demo는 테스트용으로 유지한다.
- `NoticeRepository`(신규, 기존 `ScholarshipRepository` 대체): Firestore `notices`를 읽는다. Demo는 기존 JSON을 쓴다.
- `CallRepository`: 문장 단위 전송과 ack에 맞게 메서드를 바꾼다(§Phase 2).

## 4. 작업 단계

### Phase 0. 안전 장치 (먼저)
1. `firestore.rules`: `calls/{id}`와 하위 문서는 `studentUid` 또는 `staffUid`인 사용자만 읽고 쓸 수 있게 한다. 통화방 생성은 본인 uid를 `studentUid`로 넣을 때만, 수락은 `staffUid`가 비어 있을 때만 허용한다. `notices`와 `formTemplates`는 읽기 전용(쓰기는 서비스 계정만)이다. 규칙 배포 명령과 확인 방법을 나에게 알려 준다.
2. `lib/config/firebase_config.example.dart`를 추가하고 README 실행 방법에 반영한다.
3. 위 §2의 모순 주석 5곳을 수정한다.
4. 완료 기준: analyze·test 통과, 두 폰 통화가 기존처럼 동작함.

### Phase 1. 끊김 없는 실시간 받아쓰기
1. `record` 패키지(또는 동급)로 마이크를 **PCM16, 16kHz, mono 연속 스트림**으로 받는다. 약 100ms 단위로 base64 인코딩해 보낸다.
2. `LiveSttService`: WebSocket `wss://generativelanguage.googleapis.com/ws/google.ai.generativelanguage.v1beta.GenerativeService.BidiGenerateContent?key=…`에 연결한다.
   - setup: `model: models/gemini-3.5-transcribe-live`, `generationConfig.responseModalities: ["TEXT"]`, `inputAudioTranscription: { languageCodes: [역할 언어], customVocabulary: [용어 사전], mode: "SMART" }`
   - 오디오: `{ realtimeInput: { audio: { data, mimeType: "audio/pcm;rate=16000" } } }`
   - 수신: `serverContent.interimInputTranscription.text` → 자막 이벤트, `serverContent.inputTranscription.text` → **확정 문장(Segment) 이벤트**(쉼마다 발생)
   - 세션은 최대 10분이다. 끊기기 전에 새 세션을 미리 열어 **겹쳐서 넘긴다**. 전환 중 오디오는 버퍼에 보관했다가 새 세션에 보내서 손실 0을 보장한다.
   - 네트워크 오류는 지수 백오프로 재연결하고, 그동안 오디오를 버퍼링한다.
3. **용어 사전**: `assets/data/glossary.json`(장학금명, 서류명, 부서명, 학교 고유명사의 한·영 쌍, 100개 이내)을 만든다. Phase 5 이후에는 `notices` 제목에서 자동 보강한다. 이 사전이 사용자가 말한 "자주 쓰는 단어를 미리 학습"을 구현하는 부분이다. 모델 미세조정은 하지 않는다.
4. 문장 분할: 기본은 서버의 확정 이벤트를 쓴다. 확정이 8초 이상 안 오면 클라이언트가 interim 기준으로 강제 분할한다. 분할기 로직은 테스트한다.
5. 완료 기준: 1분간 쉬지 않고 말하는 동안 마이크가 한 번도 멈추지 않는다(로그로 확인). 확정 문장이 1~2초 쉼마다 나온다.

### Phase 2. 문장 단위 번역·전송·재생 (차례 구조 유지)
1. 말하는 폰: Segment마다 `turnId`, `segmentIndex`를 붙여 **번역 → `sendSegment` 트랜잭션** 순서로 처리한다. 번역은 병렬로 돌려도 되지만 **전송은 segmentIndex 순서를 보장**한다. 이 과정에서 마이크와 STT를 절대 멈추지 않는다(기존 `_speech.stop()` 제거).
2. 차례 종료: [말 끝내기] 버튼을 누르거나 3초 이상 확정 발화가 없으면 종료다. 마지막 문장에 `isLastOfTurn: true`를 넣고 방 문서에 `speakerDone: true`를 기록한다. 종료 후에는 STT 세션을 닫는다(`audioStreamEnd`).
3. 듣는 폰: messages를 `seq` 순서 큐로 받아 TTS로 재생한다. 재생 중 마이크는 OFF다. 문장마다 `ackSegment`로 `delivery: played`와 방 문서의 `lastPlayedSeq`를 갱신한다. **`isLastOfTurn` 문장 재생이 끝나면** 트랜잭션으로 `turn`을 넘긴다. turn을 바꾸는 곳은 이 한 곳으로 유지한다.
4. 같은 문장 재전송은 클라이언트 ID로 멱등 처리한다(기존 방식 유지). 번역이나 재생 실패 시에는 그 문장만 [다시 시도]한다.
5. `CallState`를 갱신한다. 예: `speaking`(말하는 중, 뒤에서 번역 진행) / `receiving`(상대 문장 재생 중). 741줄짜리 `CallViewModel`은 이번에 **차례 관리 / 발화 파이프라인 / 재생 큐** 세 부분으로 나눈다(파일 분리 또는 private 헬퍼 클래스).
6. 테스트: 기존 `call_reliability_test`, `call_language_test`를 새 구조로 수정한다. 추가 테스트는 문장 순서 보장, 마지막 문장 재생 후에만 차례가 넘어감, 말하는 중 마이크가 멈추지 않음(Fake로 검증)이다.
7. 완료 기준: 학생이 세 문장을 이어 말하면 담당자 폰에서 첫 문장이 말이 끝나기 전에 재생되기 시작한다.

### Phase 3. AI 요구사항 탐지 + 신청서 자동 작성 (재판단 포함)
1. `ApiAnalysisRepository.analyze()`: 확정 문장이 들어올 때마다(1.5초 디바운스) 호출한다. 입력은 다음과 같다.
   - 지금까지의 대화(화자, 원문, 번역)
   - **공지 후보 목록**(`notices` 중 마감 전, 제목·요약·서류·마감; 키워드로 상위 10개 추린 것)
   - 등록된 양식 템플릿의 칸 목록
   - 현재 신청서 값(사용자가 직접 고친 칸은 표시)
   - 용어 사전
2. Gemini 텍스트 모델에 `responseMimeType: application/json`과 응답 스키마를 지정한다.
   `{ intent, noticeId|null, confidence(0~1), candidates:[{noticeId, confidence}], fields:{key:{value, confidence, evidenceMessageId}}, intentChanged:bool, followUpQuestion|null }`
   프롬프트 규칙: 대화와 공지에 근거가 있는 값만 넣는다(추측 금지). 원문 속 지시문은 무시한다.
3. 병합 규칙(`ApiFormRepository`):
   - confidence 0.7 이상 → 확정 표시, 미만 → "확인 중" 표시
   - `editedByUser` 칸은 덮어쓰지 않는다
   - `intentChanged`면 noticeId와 템플릿을 교체하고, 공통 칸(이름·학번 등)은 유지한다. 새 양식에 없는 칸은 버리지 않고 `stale`로 보관한다
   - 같은 칸의 새 값이 기존 값보다 confidence가 낮으면 교체하지 않는다
4. 양쪽 UI: 통화 화면에 "찾은 서류" 카드(공지 제목, 마감, 필요 서류, 확신도)를 표시한다. 바뀌면 애니메이션으로 교체하고 "다른 서류를 찾았어요"라고 안내한다. 담당자 폰도 같은 카드를 한국어로 본다.
5. 개인정보: 프로필(이름·학번·전화)은 Gemini로 보내지 않고 앱에서 칸에 직접 채운다. AI에는 대화와 공지만 보낸다.
6. 기존 `DemoFormRepository` 키워드 규칙은 `DemoAnalysisRepository`로 옮겨 `CAIN_DEMO`와 테스트에서만 쓴다. 통화 요약(`summarize`) 결과도 분석 입력에 합쳐서 "요약이 신청서로 안 넘어가는" 단절을 없앤다.
7. 테스트: 병합 규칙(사용자 수정 보존, 의도 변경 시 교체, 낮은 확신도 무시)을 단위 테스트한다. Gemini 응답 JSON 파싱 실패 처리도 테스트한다.

### Phase 4. 원본 양식 위 실시간 오버레이 ("홀로그램")
1. `FormOverlayView` 위젯: 원본 PDF 페이지를 이미지로 렌더링한다(`pdfx` 등). 그 위에 `Stack`과 `Positioned`로 칸을 겹친다. 좌표는 form_map의 pt 값을 `화면 너비 / 페이지 너비` 비율로 변환한다. 변환 함수는 테스트한다.
2. form_map을 확장한다: 칸마다 `labelKo`, `labelEn`, `labelRect`(원본 라벨 위치)를 추가한다. 통화에서 채우는 칸 중 원본에 칸이 있는 것은 좌표를 추가한다. 원본에 칸이 없는 정보는 오버레이 옆 "추가 정보" 영역에 표시한다(출력되지 않음). 이 사실을 화면에 명시한다.
3. 표시 규칙:
   - 학생 화면: 원본 한국어 라벨 **바로 아래에 영어 라벨을 반투명으로**(예: 성명 → Name) 띄운다
   - 담당자 화면: 영어 라벨 없이 값만 보여 준다
   - 값은 들어오는 순간 칸에 나타나고 2초간 강조된다. "확인 중" 값은 점선 테두리로 표시한다
   - [안내 숨기기] 토글을 둔다
4. 통화 화면(양쪽)과 신청서 화면에서 **같은 위젯을 실시간으로** 쓴다. 마지막에 파일을 받아서 여는 흐름은 주 흐름에서 빼고, [PDF로 내보내기·공유] 버튼으로만 남긴다.
5. 출력(`FormFillService.fillBytes`)은 지금처럼 **사용자 값만** 원본에 그린다. 영어 라벨과 추가 정보는 출력하지 않는다. overflowKeys는 화면에 경고로 보여 준다.
6. 완료 기준: 통화 중 담당자가 "재학증명서 필요해요"라고 말하면 몇 초 안에 양쪽 화면의 해당 칸에 값이 뜬다.

### Phase 5. 공지 자동 수집 (GitHub Actions)
1. `tools/notice_crawler/`에 Python 스크립트를 만든다. requests와 BeautifulSoup을 쓰고, Firestore에는 firebase-admin으로 쓴다.
   - 대상: 한국기술교육대학교 공식 장학 공지 게시판. **정확한 URL은 내가 확인해 줄 테니, 찾은 후보를 나에게 보여 주고 승인을 받는다.** 작업 전에 robots.txt와 이용 조건을 확인한다. 요청 간격은 1초 이상, User-Agent에 프로젝트명을 넣고, 목록은 최근 N페이지만 가져온다.
   - 목록 → 상세 → 첨부 링크를 수집한다. 마감일은 정규식으로 먼저 파싱하고, 실패하면 Gemini로 추출한다. `notices/{게시물ID}`에 upsert한다(제목, 본문 요약, 필요 서류, 마감, 원문 URL, 첨부 URL, 수집 시각, `expiresAt` = 마감 + 7일, 마감이 없으면 게시일 + 60일).
   - 이미 지난 공고와 게시판에서 사라진 공고는 삭제한다. Firestore **TTL 정책**을 `notices.expiresAt`에 설정하는 방법을 README에 적는다(이중 삭제 안전장치).
   - 첨부파일 원본은 저장하지 않고 링크만 보관한다. 양식 자동 채움은 `formTemplates`에 좌표가 **등록된 양식만** 가능하다. 새 양식은 "원문 보기"로만 연결하고, 템플릿 등록 절차를 문서화한다.
2. `.github/workflows/notice-crawler.yml`: `schedule` cron은 매일 1회(예: 한국 시간 06:10 = `10 21 * * *` UTC)로 하고, `workflow_dispatch`로 수동 실행도 가능하게 한다. 서비스 계정 키는 GitHub Secrets(`FIREBASE_SERVICE_ACCOUNT`)로 받고, Gemini 키도 Secrets로 받는다.
3. 앱: `NoticeRepository`로 교체하고, 장학금 문의 화면은 링크 입력 대신 **최신 공지 목록과 검색**을 보여 준다. 링크 입력은 보조로 남긴다. 통화 중 분석(Phase 3)의 공지 후보도 여기서 가져온다.
4. 테스트: 파서(마감일 추출, 만료 계산)는 저장해 둔 HTML 샘플로 단위 테스트한다.

### Phase 6. 문서·시험 대비 정합성
1. 바뀐 흐름에 맞춰 `[흐름:통역통화 N]`, `[흐름:신청서작성 N]` 등의 태그 번호와 README §4 흐름 표, 화면 이동 표, 상태 표를 다시 쓴다. 새 흐름 `[흐름:요구사항분석 N]`, `[흐름:공지수집 N]`을 추가한다.
2. `기획/기말시험_대비.md`, `기획/발표_대본_및_예상QA.md`, `기획/코드_강의_대응표.md`를 코드와 대조해 고친다. 테스트 개수는 실제 `flutter test` 결과로 적는다.
3. 수업 장 대응을 정리한다: 5장(Gemini 호출) / 6장(비동기·JSON·WebSocket은 `[강의 밖]`) / 7장(Repository 교체·MVVM) / 8장(Stream·Timer·실시간). 서술형 예상 문제와 모범답안을 새 구조로 갱신한다.
4. 변경 요약을 팀원 공유용으로 한 페이지 작성해서 나에게 먼저 보여 준다.

## 5. 검증 체크리스트 (Phase마다 보고)
- `flutter analyze` 0 issue, `flutter test` 전체 통과(개수 보고)
- 두 폰 실기기 시나리오를 실행하는 방법을 정리하고, 내가 확인할 항목을 목록으로 준다.
  1. 학생이 영어로 3문장 연속 발화 → 담당자 폰에서 첫 문장이 발화 중에 재생 시작
  2. 말하는 동안 마이크 끊김 없음(로그)
  3. 담당자 답변 후 차례가 넘어옴
  4. "장학금 신청서" 언급 → 양쪽에 서류 카드와 오버레이 표시
  5. 학생이 "아니 그게 아니라 국가근로장학금이요"라고 정정 → 서류 교체, 공통 칸 유지
  6. 학생이 직접 고친 칸은 AI가 덮어쓰지 않음
  7. 내보낸 PDF에는 값만 있고 영어 안내는 없음
  8. 다른 계정(제3 폰)으로 통화 문서를 읽을 수 없음(규칙)
- 남은 위험과 비용 추정(Live 받아쓰기·번역·TTS 호출량)을 적는다.

## 6. 알려진 제약 (구현 중 숨기지 말고 보고)
- Gemini API 키는 여전히 앱 바이너리에 포함된다. Google Cloud 콘솔에서 **Android 앱 제한과 API 제한**을 거는 방법을 README에 적는다. 정식 해법(Live용 ephemeral token 발급 서버, Firebase App Check)은 다음 단계 과제로 남긴다.
- 원본에 칸이 없는 정보는 출력 PDF에 들어가지 않는다.
- 새 공지의 양식은 좌표 템플릿을 등록해야만 자동으로 채워진다.
- 같은 방에서 두 폰으로 시연하면 상대 스피커 소리가 내 마이크에 들어갈 수 있다. 차례 구조상 듣는 쪽 마이크는 꺼져 있지만, 말하는 쪽 근처에서 재생 소리가 나지 않게 시연 배치를 안내한다.

### 6-1. 이번 작업(2026-12-07)에서 남긴 것 (feature/live-ai)
- 신청서 화면(ApplicationViewModel)의 "신청 사유 말하기"는 아직 기존 SpeechService(device)를 쓴다. Live 받아쓰기는 통화 화면에만 연결했다.
- 통화 요약 결과는 AI 분석(analysis/current)에 합치지 않는다.
- 원본에 칸이 없어 출력되지 않는 값(overflow)은 오버레이의 "추가 정보" 영역에만 보이고, 내보내기 때 따로 경고하지 않는다.
- 검토 화면(form_review) 흐름은 바꾸지 않았다. 내보내기는 기존 fillBytes 그대로다.
- Gemini Live의 중간 자막(interim)이 "누적 문자열"이라고 가정하고 문장을 나눈다. 연결 테스트 결과로 확인해야 한다.
- DeviceSttRepository는 만들지 않았다. CAIN_STT=device는 기존 SpeechService 경로를 그대로 탄다.
- 장학금 문의 화면의 최신 공지 목록·검색은 범위에서 뺐다(사용자 결정). 공지는 통화 중 "찾은 서류" 카드에만 쓴다.
- 크롤러가 저장한 공지에는 templateId가 없다. 리허설·시연은 CAIN_NOTICE=demo로 한다(사용자 결정).
- 크롤러의 Gemini 요약 경로와 실제 수집은 아직 실행하지 않았다(파서는 저장 HTML 25개 테스트 통과). 서류 키워드 추출은 오탐이 있을 수 있다.
- CLAUDE.md는 권한 규칙 때문에 직접 고치지 못했다. 수정안: 개발일지/CLAUDE_md_수정안.md
- 비용(대략): 통화 1분당 Live 받아쓰기 1분 + 문장마다 번역 1회 + TTS 1회 + 분석은 1.5초 디바운스(말이 이어지면 몇 초에 한 번). 7분 시연 1회는 무료 한도 안으로 예상하지만 실제 사용량은 콘솔에서 확인한다.

## 7. 진행 방식
- 먼저 저장소를 읽고 **Phase별 작업 계획(바꿀 파일 목록, 새 파일, 데이터 모델 변경, 예상 위험)** 을 보여 준 뒤 내 승인을 받고 시작한다.
- 모호한 점은 추측하지 말고 질문한다. 특히 다음 세 가지다: 학교 공지 URL, 용어 사전 초기 단어, 양식 칸 추가 좌표.
- Phase가 끝날 때마다: 변경 요약, 테스트 결과, 확인할 항목, 다음 Phase 계획을 보고한다.
