# CAIN 기말 오픈북 - 정대윤

> 기존 4페이지 PDF의 Markdown 변환본입니다. 원본 기준 커밋은 `1f2916e`이며, 최신 코드 검증 문서와 구분합니다. PDF의 표는 Markdown 표로, 도형 안의 내용은 목록으로 옮겼습니다. A번호와 Q번호는 원본의 자체 색인입니다.

[원본 PDF](CAIN_기말오픈북_정대윤_4페이지.pdf)


## 1쪽. 강의 전체를 CAIN 코드로 읽는 법

강의 PDF 11개 · 총 435쪽 검토  |  ① 개념 → ② 파일 색인 → ③ 흐름 → ④ 답안 연습  |  p.는 강의 PDF 쪽수


### 01  환경 구축 · 프로필 앱  [29쪽 / p.21, 25, 27-28]

**lib/**는 Dart 소스, **pubspec.yaml**은 패키지·assets 선언, test/는 테스트, android/·ios/는 플랫폼 설정이다. **Hot reload**는 기존 State를 보존하며 변경 코드를 반영하고, restart는 앱 상태를 다시 시작한다. Inspector는 위젯 트리·제약·배치를 확인한다. CAIN의 Flutter 실행 폴더는 **cain/**이며 GitHub 루트와 다르다.


### 02  Dart · 주문 할인 앱  [62쪽 / p.4, 11-19, 25-49]

**var**는 타입 추론, **final**은 한 번 대입, **const**는 컴파일 시점 상수다. final List도 내부 원소는 바꿀 수 있다. **_이름**은 클래스가 아닌 **라이브러리 범위 비공개**. List는 순서 있는 값, Map은 key→value이며 모델 클래스는 관련 값을 묶는다. **T?**는 null 허용, **?.**는 null이면 접근 생략, **??**는 대체값, **!**는 non-null 단언(검증 아님). **required**는 인자 전달 필수이며 입력값 검증은 아니다. **onPressed: f**는 함수 전달, **f()**는 즉시 실행, **() => f(x)**는 인자 있는 콜백. main→runApp→build, 이벤트→상태 변경→build→UI 순서.


### 03  UI · 캠퍼스 대시보드  [41쪽 / p.17-36]

**부모가 constraints 전달 → 자식이 size 결정 → 부모가 위치 결정.** Row·Column은 주축/교차축으로 배치, Expanded는 남은 공간을 분배한다. 긴 글은 maxLines·overflow로 별도 처리한다. SafeArea는 시스템 영역, Padding은 여백. Wrap은 줄바꿈, Stack·Positioned는 겹침·좌표 배치, ClipRRect는 둥근 영역 자르기다. ListView.builder는 필요 항목을 생성한다. CAIN은 Stack으로 PDF 위에 값을 겹치고, 홈은 **IndexedStack**으로 탭 자식을 유지한다.


### 04  상태관리 · TODO 앱  [65쪽 / p.9-19, 31-36, 46-59]

**UI = f(state)**. StatefulWidget 자체는 불변 설정, State가 변경값을 가진다. setState는 변경 후 재빌드를 예약한다. StatelessWidget도 부모 변경으로 다시 build될 수 있다. context는 트리에서의 위치다. **Form + GlobalKey&lt;FormState&gt;**로 검증하고 validator는 성공 null / 실패 문구를 반환한다. Form이 입력값을 자동 저장하지는 않는다. Controller.text를 읽고 dispose한다. **Navigator.push&lt;T&gt;**는 결과 Future&lt;T?&gt;를 돌려주고 pop(result)로 반환한다. T는 목적 화면 타입이 아닌 **반환값 타입**, 뒤로 취소하면 null이다.


### 05  생성형 AI · 명언 도우미  [37쪽 / p.7-28, 36]

API는 URL·인증 헤더·요청 JSON·응답 경로가 서비스마다 다르다. **Future&lt;T&gt;**는 나중에 얻는 결과, await는 현재 함수의 후속 작업을 기다리며 UI 전체를 멈추지 않는다. **jsonEncode**는 Dart→JSON 문자열, **jsonDecode**는 JSON 문자열→Dart 값. 프롬프트에는 역할·자료·출력 형식을 명시한다. try/catch/finally로 오류와 로딩 해제를 처리하고 await 뒤 **mounted**를 확인한다. 로딩 중 onPressed:null로 중복 요청을 막는다. CAIN은 수업 OpenAI 예제와 달리 **Gemini REST**를 사용한다. dart-define은 키 주입 방법이며 비밀 보관소는 아니다.


### 06  비동기 · HTTP/JSON · 레시피  [17쪽 / p.5-15]

**await 완료 ≠ HTTP 성공**: statusCode 확인이 필요하다. 응답 Map/List→**factory fromJson**→모델 목록(map·toList) 순서다. fromJson은 직접 작성한 생성 로직이며 **as**는 변환이 아니라 타입 단언이다. 로딩·오류·빈 결과·정상 UI를 구분하고 요청은 initState/재시도 이벤트에서 시작한다. **Future.timeout**은 p.15 수업 내용이다. 제한 시간 뒤 Future가 실패해도 원 요청이 자동 취소되는 것은 아니다.


### 07  Provider · MVVM · 센서 앱  [31쪽 / p.9-29]

**View**는 입력·표시, **ViewModel**은 상태·실행 조정, **Repository**는 데이터 계약/구현, **Service**는 외부 접근을 맡는다. 파일 분리만으로 MVVM이 되지는 않는다. VM은 ChangeNotifier 상속, private 필드 + getter, 변경 뒤 **notifyListeners()**. **watch**는 구독·재빌드, **read**는 구독 없는 조회/명령, Consumer는 builder 영역을 갱신한다. ChangeNotifierProvider(create)는 기본적으로 첫 요청 때 생성하고 소유한 VM을 dispose한다. **..load()**의 cascade는 호출 후 원 객체를 반환한다. abstract 계약 + implements 구현으로 API/Demo를 교체한다. 로딩/폐기 플래그로 중복·늦은 응답을 막는다.


### 08  실시간 통신 · 센서 대시보드  [47쪽 / p.5-19, 22-40]

**Future**는 한 번의 완료, **Stream**은 0개 이상의 데이터·오류·종료 이벤트다. async*/yield로 스트림을 만들고 **listen**은 즉시 StreamSubscription을 반환한다. onError·onDone을 처리하며 cancel로 구독을 정리한다. Timer.periodic은 정확한 시계가 아니고 async 콜백 완료를 기다리지 않는다. cancel은 이미 시작한 요청까지 취소하지 않는다. 수업의 **WebSocketChannel.connect / stream / sink.add / sink.close**와 달리 CAIN은 **dart:io의 WebSocket.connect / listen / add / close**다. Stream.map은 이벤트마다 변환한다. CAIN UI는 StreamBuilder 대신 **listen→VM→Provider**로 갱신한다. 소유한 socket·timer·subscription은 각각 정리해야 한다.


### 09  모바일 장치 연결  [40쪽 / p.6-33]

Plugin은 플랫폼 기능과 연결한다. 패키지 추가 외에 Android/iOS 설정과 실행 중 권한 처리가 필요하다. 수업은 ImagePicker·Geolocator·**SpeechToText**를 다루며 CAIN은 음성 인식을 적용했다. **initialize()**로 준비 상태를 확인한 뒤 **listen(onResult: ...)**에서 recognizedWords·finalResult를 받는다. await listen의 반환값이 인식 문장은 아니다. partialResults는 중간 결과를 포함하므로 Controller에 단순 누적하면 중복될 수 있다. stop 직후 늦은 콜백이 올 수 있어 수업 sessionId처럼 CAIN은 **SpeechService._generation**과 종료 상태를 확인한다. View→VM→장치 Service로 역할을 나눈다. 카메라·GPS 기능은 현재 CAIN에 없다.


### 10  Firebase · 지금 날씨 보여줘  [38쪽 / p.6, 14, 23, 28-32]

**Auth**는 사용자 UID, **Firestore**는 문서 데이터, **Storage**는 파일 저장소다. ensureInitialized→await Firebase.initializeApp→runApp 순서로 준비한다. signInAnonymously도 UID를 얻는다. collection/doc는 **참조**이며 그 자체로 조회하지 않는다. **add**는 자동 ID, **set**은 지정 ID에 생성/덮어쓰기(merge 옵션 주의), **update**는 필드 변경, delete는 삭제다. **get()**은 일회 Future, **snapshots()**는 실시간 Stream. 문서 snapshot의 exists/data()를 확인한다. 로그인 여부와 접근 허용 Rules는 별개다. CAIN의 **runTransaction** 차례 동기화는 수업 CRUD/구독을 확장한 구현이며 Firebase Storage 업로드는 없다.


### 11  생성형 AI 확장 · 날씨 앱  [28쪽 / p.5, 11-20, 24]

수업은 Firebase AI Logic, 직접 호출, 멀티모달 입력, 구조화 출력, 함수 호출을 비교한다. 외부 데이터로 **근거를 제공**하고 입력이 바뀌면 이전 AI 결과가 여전히 유효한지 판단한다. **responseMimeType + responseSchema**는 출력 형태를 제한하지만 사실 정확성까지 보장하지 않는다. CAIN의 ApiAnalysisRepository는 REST용 Map 스키마로 JSON을 요청하고 **공지 ID·근거 발화 ID·허용 칸·확신도**를 다시 검사한다. 함수 호출은 모델이 실행 요청을 제안하면 앱이 인자를 검사하고 실행·결과를 돌려주는 방식이다. CAIN은 **function calling·FirebaseAI·사진 분석을 구현하지 않았다**. 번역/요약/사유는 프롬프트 기반, 신청서 분석은 스키마 기반이다.


### Dart·JSON을 실제 코드에서 확인하기

**A30 LocalServiceRepository.getAll()**: rootBundle.loadString → jsonDecode(raw) as List&lt;dynamic&gt; → map((e) => ServiceModel.fromJson(...)).toList(). **_cache**가 null이면 읽고, 있으면 재사용한다. 이는 네트워크 요청이 아닌 assets 읽기다. **A09**의 _ctrls는 칸 이름을 key로 하는 Map이며, 수정된 값만 changed에 모아 이전 화면으로 반환한다.


### 시험에 바로 연결되는 구분

**같은 개념**과 **같은 API 이름**은 다르다. 답안에는 CAIN의 실제 선언·호출 이름을 쓴다. timeout은 **6장 p.15**, 구조화 출력 개념은 **11장 p.15-16**에 있다.



## 2쪽. 강의 개념 → 실제 파일 → Ctrl+F 검색어

GitHub: kang-junhyeong / cain → cain/ → lib/  |  아래 A번호는 종이 색인용. 답안에는 lib/ 경로를 그대로 쓴다.

| **색인** | **답안용 파일 경로 / 파일 안에서 찾을 검색어** | **적용한 강의 개념과 CAIN에서 맡은 일** |
| --- | --- | --- |
| **A01** | lib/main.dart<br/>**main · CainApp · _StartScreen** | 1·4·7·10장: 초기화, 구현 선택, MultiProvider, 첫 화면 분기 |
| **A02** | lib/screens/home_screen.dart<br/>**_currentTab · _ScholarshipCallCard** | 3·4·7장: IndexedStack, 탭 setState, 문의 카드 onTap |
| **A03** | lib/screens/scholarship_inquiry_screen.dart<br/>**_InquiryBodyState · _lookup · _startCall** | 4장: Form/Controller, 부서 조회, 통화 화면 push&lt;String&gt; |
| **A04** | lib/screens/staff_waiting_screen.dart<br/>**_WaitingBody · _accept** | 4·7장: 요청 목록 watch, 수락 성공 후 CallScreen |
| **A05** | lib/screens/call_screen.dart<br/>**_CallBodyState · _onVmChanged · onPressed** | 4·7장: VM 생성/구독, 상태별 버튼, 종료 후 역할별 이동 |
| **A06** | lib/screens/call_summary_screen.dart<br/>**_CallSummaryScreenState · _load · _summary** | 4·5·6장: 대화 조회→AI 요약, setState, 오류/재시도 |
| **A07** | lib/screens/form_work_screen.dart<br/>**_FormWorkBodyState · _confirm** | 4·7장: 추가 칸 검증, 사유 확인, PDF 검토 화면 열기 |
| **A08** | lib/screens/form_review_screen.dart<br/>**_FormReviewScreenState · _load · _edit · _share** | 4·6장 + 확장: PDF 생성/미리보기, 수정 결과 받기, 공유 |
| **A09** | lib/screens/form_edit_screen.dart<br/>**_FormEditScreenState · _ctrls · _save** | 2·4장: Map&lt;String, TextEditingController&gt;, 검증, pop(changed) |
| **A10** | lib/viewmodels/profile_view_model.dart<br/>**ProfileViewModel · load** | 7장: 익명 로그인/프로필 로딩 상태→시작 화면 갱신 |
| **A11** | lib/viewmodels/scholarship_inquiry_view_model.dart<br/>**ScholarshipInquiryViewModel · lookup · startCall** | 5·7장: await 조회, createCall 후 initFromProfile |
| **A12** | lib/viewmodels/staff_waiting_view_model.dart<br/>**StaffWaitingViewModel · start · accept** | 7·8·10장: watchIncoming.listen, 요청 목록·수락 상태 |
| **A13** | lib/viewmodels/call_view_model.dart<br/>**CallViewModel · _pumpSegments · _runAnalysis** | 7·8장: 통화 상태·구독·번역/재생 순서·분석·dispose |
| **A14** | lib/viewmodels/application_view_model.dart<br/>**ApplicationViewModel · _polish · confirm** | 7·9장: ReviewState, 사유 음성 입력→AI 정리→확인 저장 |
| **A15** | lib/repositories/api_translation_repository.dart<br/>**ApiTranslationRepository · translate · summarize · polishReason** | 5·6·11장: 프롬프트, 번역 검사, 요약/사유 JSON 해석 |
| **A16** | lib/services/ai_text_service.dart<br/>**AiTextService · ask · apiKey · geminiError** | 5·6·11장: http.post, jsonEncode, timeout(20초), schema 옵션 |
| **A17** | lib/services/gemini_response.dart<br/>**requestGemini · geminiParts · geminiText · geminiAudio** | 5·6장 + 확장: 응답 jsonDecode, 텍스트/음성 추출, 재시도 |
| **A18** | lib/services/speech_service.dart<br/>**SpeechService · prepare · start · _generation** | 9장: SpeechToText.initialize/listen, 중간 결과·늦은 콜백 차단 |
| **A19** | lib/services/live_stt_service.dart<br/>**LiveSttService · _LiveSession · WebSocket.connect** | 8·9장 확장: record PCM 스트림→Gemini Live→받아쓰기 |
| **A20** | lib/services/voice_service.dart<br/>**VoiceService · speak · onPlayerComplete** | 5·9장 확장: TTS 요청→base64 PCM→WAV→재생 완료 대기 |
| **A21** | lib/services/cloud_call_service.dart<br/>**CloudCallService · sendSegment · finishTurn · ackSegment** | 10장 + 확장: Auth, Firestore CRUD/snapshots, 트랜잭션 |
| **A22** | lib/repositories/firebase_call_repository.dart<br/>**FirebaseCallRepository · watchMessages · watchIncoming** | 6·7·8·10장: 문서 Stream→CallMessage.fromDoc→모델 |
| **A23** | lib/repositories/api_form_repository.dart<br/>**ApiFormRepository · analyzeConversation · mergeAnalysis** | 7·11장 확장: 분석 결과 병합, 수정값 보호, ruleFallback |
| **A24** | lib/repositories/api_analysis_repository.dart<br/>**ApiAnalysisRepository · analyze · responseSchema · parse** | 6·11장: 근거 포함 프롬프트, JSON 스키마, ID/칸 검증 |
| **A25** | lib/repositories/demo_form_repository.dart<br/>**DemoFormRepository · initFromProfile · buildFile** | 7·8장 확장: 프로필 6칸, 준비 Stream, PDF 생성(상속 재사용) |
| **A26** | lib/models/application_form.dart<br/>**ApplicationForm · FormFieldValue · ReasonDraft** | 2·6장: Map/모델, kProfileFieldKeys·kCallFieldKeys·kFormFieldKeys |
| **A27** | lib/services/form_fill_service.dart<br/>**FormFillService · fillBytes · saveFile** | 프로젝트 확장: 좌표 drawString, 한글 폰트, 기기 문서 폴더 저장 |
| **A28** | lib/widgets/form_overlay_view.dart<br/>**FormOverlayView · overlayRect · Positioned** | 3장 확장: PDF 이미지 위 Stack/Positioned, 좌표 변환 |
| **A29** | lib/app_strings.dart<br/>**kAppRole · kFormMode · kSttMode · kNoticeMode · kScriptMode** | 2장: String.fromEnvironment, 역할·언어·실행 모드 상수 |
| **A30** | lib/repositories/local_service_repository.dart<br/>**LocalServiceRepository · rootBundle · jsonDecode** | 1·6·7장: assets JSON 읽기→모델, Repository 구현 |
| **A31** | lib/repositories/profile_repository.dart<br/>**ProfileRepository · load · kDemoStudent** | 7·10장: 실제 익명 UID + 시연용 고정 프로필 조합 |
| **A32** | lib/viewmodels/home_view_model.dart<br/>**HomeViewModel · loadFeatured** | 7장: 서비스 카드 데이터 로딩→notifyListeners→Consumer |

**더 찾기:** 중복 방지 = **lib/viewmodels/segment_guard.dart** (accept·isEcho), **lib/viewmodels/playback_queue.dart** (isPlayed·complete). 모델 ID = **lib/services/gemini_models.dart**. 코드의 **[시험:Q01]~[시험:Q48]**, **[흐름:…]**, **[상태관리]**도 Ctrl+F로 찾을 수 있다.



## 3쪽. 앱 구조 · 화면 이동 · 통화와 신청서 흐름

A번호는 2쪽의 정확한 lib/ 경로와 연결된다.  |  기본 실제 모드: CAIN_SCRIPT=off, CAIN_FORM=api, CAIN_STT=live


### 1  실행 시작과 의존성 구성

1. **A01 main()** → ensureInitialized → await Firebase.initializeApp
2. **A01 MultiProvider** → Repository 구현 주입 → runApp → CainApp
3. **A01 _StartScreen** → 첫 watch가 VM 생성 유도 → 로딩·오류 상태 표시
4. **A10 ProfileViewModel** → load → notifyListeners → 완료 후 역할별 화면 분기


### 2  화면 8개와 이동 | 최초 역할 분기는 위젯 반환, 이후 이동은 Navigator

학생: HomeScreen → ScholarshipInquiryScreen → CallScreen → CallSummaryScreen → FormWorkScreen → FormReviewScreen ↔ FormEditScreen. 담당자: StaffWaitingScreen → CallScreen → 종료 후 대기 화면.

- **A02 HomeScreen** — 학생 홈·문의 카드
- **A03 ScholarshipInquiryScreen** — 부서 조회 → 통화 요청
- **A05 CallScreen** — 양쪽 역할의 통역 통화
- **A06 CallSummaryScreen** — 학생: 종료 후 5항목 요약
- **A04 StaffWaitingScreen** — 담당자: 요청 구독·수락
- **A09 FormEditScreen** — 수정값 Map 반환
- **A08 FormReviewScreen** — PDF 미리보기·공유
- **A07 FormWorkScreen** — 신청 사유 확인·추가 입력
수락 → CallScreen / 담당자 종료 → 2초 뒤 pop

**이동 데이터:** callId·role은 생성자 인자. A08 _edit()의 push&lt;Map<String, String&gt;> → A09 _save()의 pop(context, changed) → saveStudentAnswers → _load()로 PDF 재생성. 홈 복귀 결과는 문자열 'home'.


### 3  기본 실시간 통화: 말하는 폰 → Firestore → 듣는 폰 → 재생 확인

원본 도식의 화살표 순서: ① → ② → ③ → ④ → ⑤ → ⑥. 아래 목록은 원본 도형 배치 순서입니다.

- **① A13 startSpeaking()** — A19 마이크 PCM → WebSocket — _onLiveEvent(segment)
- **② A13 _pumpSegments()** — SegmentGuard.accept → 큐 — A15 translate → A16 ask
- **③ A21 sendSegment()** — 원문·번역·순번 저장 — calls/{callId}/messages
- **⑥ A21 ackSegment()** — 마지막 문장 + speakerDone 확인 — transaction에서 turn 변경
- **⑤ A13 _drainQueue()** — A20 speak → TTS/WAV 재생 — 재생 완료 후 ackSegment
- **④ A22 watchMessages()** — snapshots → 모델 → _onMessages — PlaybackQueue에 순서대로
**발화 종료:** A13 _endLiveTurn → finishTurn은 speakerDone·마지막 메시지 ID를 기록한다. **turn 변경은 듣는 폰의 ackSegment**가 한다. 중복은 SegmentGuard / PlaybackQueue / 동일 messageId 저장 검사로 막는다. device 모드는 A18 SpeechService→A13 _onText→5초 침묵→_sendCurrent→sendMessage, 재생 후 acknowledge→acknowledgeTurn이다.


### 4  대화 → AI 분석 → 신청서: 통화와 병행, 학생 폰에서 분석

1. **A13 _updateForm** → _runAnalysis → 전체 _messages 전달
2. **A23 → A24 analyze** → 대화·공지·현재 칸·용어 → schema JSON 요청/검사
3. **A23 mergeAnalysis** → 사용자 수정값 보호 → 근거 없는 값 제외
4. **A21 updateForm** → 양쪽 watchForm → A28 PDF 위 칸 표시

**자료 위치:** calls/{callId} = 통화 상태·turn / messages = 원문·번역 / form/current = 칸·출처 / analysis/current = 분석. **중간 자막**은 _preview→previewFromSpeech로 규칙 기반 ‘확인 중’ 값을 표시한다. 확정 대화 분석 실패는 ruleFallback(source: 'rule'). 공지 ID + 확신도 ≥ 0.7이면 revealed가 켜진다.


### 5  종료 후 사유 확인 → PDF 완성

1. **A06 _load()** → getMessages → summarize → CallSummary 5항목
2. **A14 _polish()** → polishReason → ReasonDraft → 한국어 + 역번역 확인
3. **A07 _confirm()** → A14 confirm → 저장 → ReviewState.drafted
4. **A08 _load()** → A25 buildFile → A27 fillBytes → PDF 보기·수정·공유

**상태와 수명:** 이벤트→VM 필드 변경→notifyListeners→watch/Consumer→build. 홈 탭·요약·PDF 로딩은 로컬 State를 쓴다. dispose에서 Timer·StreamSubscription·Controller를 정리하고 음성 입력/재생을 멈춘다. await 이후 mounted 또는 _disposed로 늦은 결과를 차단한다.


### 6  상태가 저장되는 위치와 화면을 다시 그리는 계기

| **소유 객체 / 위치** | **실제 상태 변수와 변경 계기** | **화면 반영·수명** |
| --- | --- | --- |
| **로컬 State [A02·06]** | _HomeScreenState._currentTab: 탭 onTap<br/>_CallSummaryScreenState._summary: _load 완료 | setState → build. 홈/검색/설정 탭은 IndexedStack으로 자식을 유지한다. |
| **ViewModel [A13·14]** | CallViewModel._state·_currentText·_messages<br/>ApplicationViewModel._reviewState·_draft | 이벤트/비동기 결과 → notifyListeners → watch/Consumer. 화면별 Provider가 VM을 소유한다. |
| **공유 데이터 [A21·26]** | calls 문서의 status·turn / form/current<br/>FormFieldValue의 value·source·messageId | Firestore snapshots → Repository 모델 → VM. source·근거·stale로 칸의 출처와 유효성을 구분한다. |

**중복·늦은 작업:** A13 _analysisRunning 중 새 요청은 _analysisAgain으로 합쳐 뒤에 처리한다. A14 confirm은 draft·preview·_disposed를 검사한다. 폼 Controller는 State.dispose, 통화 구독·Timer는 CallViewModel.dispose에서 해제한다.



## 4쪽. 시험 답안 연습 · 상태관리 · AI 동작 핵심

실제 시험 문제는 미공개. 아래 Q번호는 저장소의 [시험:Qnn] 연습 태그이며, 파일 경로는 2쪽 A번호에서 찾는다.

| **예상 항목 / 검색 태그** | **코드 그대로 쓰는 답안 · 한 줄 설명** |
| --- | --- |
| Q01·02 첫 화면 [A01] | **_StartScreen, lib/main.dart**. ProfileViewModel을 watch하여 로딩·오류·학생 HomeScreen·담당자 StaffWaitingScreen을 선택한다. |
| Q08·09 문의 버튼 [A03·11] | **_InquiryBodyState._lookup()** → lookup → findByUrl/getById. 통화 버튼은 **_InquiryBodyState._startCall()** → startCall → createCall + initFromProfile. |
| Q14 VM 생성 [A05] | **CallScreen.build()**의 ChangeNotifierProvider(create: … CallViewModel(…)**..start()**). 화면의 VM 생명주기를 Provider가 관리한다. |
| Q15 CallState [A13] | **connecting, ready, listening, translating, waitingOther, playing, ended**. 방의 turn은 공통 발화 차례, CallState는 내 기기의 처리 상태다. |
| Q16 말하기 onPressed [A05] | **_CallBodyState의 FilledButton.icon onPressed**: ready + online + !muted면 vm.startSpeaking. listening + (liveStt \|\| currentText.isNotEmpty)면 vm.finishSpeaking, 그 외 null. |
| Q17·18 화면 데이터 [A13] | **CallViewModel._currentText** (getter currentText) = 현재 자막. **_messages** (List&lt;CallMessage&gt;, getter messages) = 대화 말풍선 목록. |
| Q22 침묵 타이머 [A13] | **_turnSilence** 3초 = live 차례 종료, **_silence** 5초 = device 발화 전송, **_noSpeech** 10초 = 처음부터 말이 없는 경우. |
| Q24 실시간 구독 [A13] | **start()**에서 watchCall·watchMessages·watchForm·watchAnalysis(api일 때)를 listen. 구독을 필드에 보관하고 dispose에서 cancel. |
| Q25 입력 칸 11개 [A26] | **kProfileFieldKeys**: name, studentId, department, grade, phone, email. **kCallFieldKeys**: eligibility, documents, deadline, submitMethod. 학생 사유: **reason**. |
| Q26 초기값 출처 [A25·31] | **DemoFormRepository.initFromProfile()**, source: 'profile'. ApiFormRepository가 상속하여 사용한다. UID는 Firebase, 인적사항은 **kDemoStudent** 고정값이다. |
| Q31·32 사유 상태 [A14] | **ReviewState**: idle, asking, listening, polishing, preview, saving, drafted. **_polish()**→polishReason→ReasonDraft(korean, backTranslation)→preview. |
| Q33 확인·저장 [A07·14] | **_FormWorkBodyState._confirm(vm)**→ApplicationViewModel.confirm(extraValues)→saveStudentAnswers→ReviewState.drafted→PDF 검토 화면. |
| Q34·35 PDF [A27·08] | **FormFillService.fillBytes()**: form_map.json 좌표에 drawString. saveFile은 기기 문서 폴더. **SfPdfViewer.file**로 보고, **_share()**의 SharePlus.instance.share로 공유. |
| Q36 검증 [A03·07·09] | 문의 메모 300자, 추가 칸 100자, 수정 사유는 빈 값 금지·500자(그 외 100자). **URL 칸에는 validator 없음**. validate() 통과 후 실행한다. |
| Q37·41 HTTP [A16·17·20] | **AiTextService.ask()**·VoiceService.speak()가 Gemini REST에 http.post. apiKey는 **String.fromEnvironment('GEMINI_API_KEY')**, 헤더 **x-goog-api-key**. |
| Q38 모델 상수 [2쪽 하단] | **geminiTextModel** = gemini-3.5-flash-lite, **geminiTtsModel** = gemini-3.8-flash-tts, **geminiLiveSttModel** = gemini-3.5-transcribe-live (현재 코드 값). |
| Q43 Provider / 로컬 State | **MultiProvider + Provider&lt;T&gt;.value**로 Repository 공유, **ChangeNotifierProvider**로 VM 관리. watch/Consumer는 구독, read는 명령. 홈 탭 _currentTab은 setState. |
| Q48 자원 정리 [A13] | **dispose()**: _timer·_clock·_autoTimer·_listenRestart, _callSub·_msgSub·_formSub·_analysisSub cancel. _stopLive로 _sttSub 해제, _speech.stop·_voice.stop. 미종료면 _endSilently. |


### AI 요청·응답을 설명할 때 반드시 나눌 것

**공통 경로 [A15→A16→A17]:** 기능별 prompt → jsonEncode(contents, generationConfig) → HTTP generateContent → 상태 검사 → geminiParts가 **utf8.decode(bodyBytes)→jsonDecode** → candidates[0].content.parts → geminiText. 그 안의 **생성된 JSON 문자열**은 다시 Repository에서 해석한다. translate는 번역문 자체, summarize는 5항목 JSON, polishReason은 korean/backTranslation JSON이다. **responseSchema는 A24의 대화 분석에 적용**하며 요약·사유는 JSON 형식을 프롬프트로 요구한다.


### 2~4문장 서술형 연습

**상태관리와 계층을 왜 나누는가? [A01·05·13 / 7장]** 화면은 사용자 입력과 표시·Navigator 이동을 맡고 CallViewModel은 통화 상태와 작업 순서를 조정한다. Repository 계약 뒤의 API/Demo/Script 구현을 교체할 수 있으며, 결과를 필드에 반영하고 notifyListeners()를 호출하면 watch/Consumer가 화면을 다시 만든다.

**AI가 신청서를 어떻게 채우며 오류를 어떻게 줄이는가? [A23·24·26 / Q28·29]** 대화·공지 후보·현재 칸·용어를 AI에 보내 허용 칸과 근거 발화 ID가 있는 JSON을 받는다. parse와 mergeAnalysis에서 ID·키·확신도를 검사하고 사용자 수정값을 보호하며 근거 없는 값을 버린다. 분석 실패는 ruleFallback으로 대체하고 source: 'rule'로 구분한다.

**어떤 경우 오류가 보이는가? [A16·17·13 / Q44]** 키 누락·잘못된 키, 403 차단, 429 한도, 404 모델 오류, 네트워크/시간 초과 또는 번역 형식 검증 실패 등이 원인이다. requestGemini는 429와 일부 5xx를 최대 두 번 더 재시도하며, 통화에서는 _aiError→_fail이 _error와 재시도 동작을 저장한다. 신청서 분석의 규칙 대체와 통화 오류 표시는 서로 다른 처리다.

**실제 / 시연 [Q04·47]:** 기본은 CAIN_DEMO=false, SCRIPT=off, FORM=api, STT=live, NOTICE=demo. **CAIN_SCRIPT=true**는 실제 받아쓰기 + 매칭된 대본의 번역·칸·음성, auto는 마이크 없이 대본 진행이다. 공지·프로필·양식 준비 단계는 고정/모의 자료이므로 전부 AI 또는 웹 검색이라고 답하지 않는다.

**요약 키 [A15]:** eligibility, documents, **formLocation**, submitMethod, deadline. 신청서 통화 칸 4개와 다르다. **isTranslationValid**는 빈 값·원문 반복·한글 비율을 검사하며 의미의 정확성까지 보장하지 않는다.

**“없음” 답안 후보:** named route(직접 push/pop), StreamBuilder/FutureBuilder(listen+Provider 또는 setState 사용), 카메라·GPS, Firebase Storage 업로드, Firebase AI Logic SDK, function calling, 기관 자동 제출. **공유**는 사용자가 파일을 보내는 기능이다.<br/>**시험 사용법:** 기능 확인→2쪽 경로→GitHub에서 파일 열기→Ctrl+F 태그/함수명→그 철자 그대로 작성. **09시 최종 제출 커밋이 바뀌면 이 정리도 대조**한다. A4 2장 양면(총 4쪽)으로 인쇄한다.


## 코드 대조 보충 — 원본 PDF 본문과 구분

위 본문은 기존 PDF의 변환 내용이다. 아래는 친구가 공유한 정정 사항을 실제 코드와 대조해 추가한 시험용 보충이며, 원본 PDF 자체를 수정한 것은 아니다.

- Live 차례 변경: `CloudCallService.ackSegment()`는 `status == 'talking'`, `speakerDone == true`, `turnLastMessageId == messageId`, `turn != role` 네 조건을 모두 확인한다. 이보다 앞선 수신자 검증도 통과해야 한다. device는 `CloudCallService.acknowledgeTurn()`을 사용한다.
- `CAIN_SCRIPT=off`만으로 실제 AI 모드라고 판단하지 않는다. 기본 실제 조합은 `CAIN_SCRIPT=off`, `CAIN_DEMO=false`, `CAIN_FORM=api`다. `CAIN_DEMO=true`이면 Demo 구현이 선택될 수 있고 `CAIN_FORM=demo`이면 키워드 규칙 경로다.
- Script 모드의 칸 분석은 `CAIN_FORM=api`일 때 `ScriptAnalysisRepository`를 사용한다. 전체 조합은 [설정·권한 문서](13_설정_권한.md)의 옵션 조합표를 본다.
- `FormEditScreen`은 StatefulWidget + Controller + Form이며 직접 `setState()`를 호출하지 않는다.

## 코드 재대조 보충

아래는 원본 PDF 변환 본문과 구분한 현재 코드 기준 보충이다.

- 문의 메모 validator는 `_lookup()`에서 실행한다. `_startCall()`에는 validate 호출이 없으며 메모를 통화 요청에 넘기지도 않는다.
- 통화 Live 오류 후 DeviceSttRepository 대체는 `CAIN_STT=device` 경로와 다르다. 문장 전송·ackSegment를 유지한다. 신청 사유의 일반 인식은 SpeechService다([설정·권한](13_설정_권한.md)).
- `_pumpSegments()`는 `_fail()`을 거치지 않고 `_error`와 `_retryAction = _retrySegments`를 직접 설정한다.
- 통화 종료는 `end()`가 저장소에 종료를 요청한 뒤, `watchCall`의 `_onRoom()`이 ended 상태를 받아 `_endLocal()`을 호출하는 흐름이다.
- Script 요약·음성의 실패 시 대체 결과까지 구분한다([AI 상세](05_AI_상세.md)).
