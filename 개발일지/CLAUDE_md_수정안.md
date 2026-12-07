# CLAUDE.md 수정안 (2026-12-07 사용자 승인, 직접 적용 필요)

Claude Code는 권한 규칙 때문에 CLAUDE.md를 직접 고칠 수 없다. 아래 4곳을 그대로 바꾸면 된다.

## 1. `## 패키지` 줄 끝

바꾸기 전:

```
syncfusion_flutter_pdf·syncfusion_flutter_pdfviewer **[강의 밖]**. 이 목록 밖은 금지.
```

바꾼 뒤:

```
syncfusion_flutter_pdf·syncfusion_flutter_pdfviewer **[강의 밖]**, record **[강의 밖]**(실시간 받아쓰기 마이크), pdfx **[강의 밖]**(원본 양식 페이지 이미지). 이 목록 밖은 금지.
```

## 2. `공용 위젯:` 줄

```
공용 위젯: `widgets/form_live_panel.dart`(통화·신청서 화면, CAIN_FORM=demo), `widgets/form_overlay_view.dart`(통화·신청서 화면, CAIN_FORM=api: 원본 양식 위 실시간 값), `widgets/service_card.dart`(홈 탭·검색 탭).
```

## 3. `## 구현 교체`의 "FormRepository(…), ScholarshipRepository: 항상 Demo." 줄을 아래로 교체

```
- 새 기능 스위치 3개 (`app_strings.dart`). 앞 값이 기본이고, 뒤 값은 이전과 100% 같게 동작한다.
  - `CAIN_STT=live|device`: live면 SttRepository(LiveSttRepository, Gemini Live)로 문장 단위 전송, device면 기존 SpeechService.
  - `CAIN_FORM=api|demo`: api면 FormRepository가 ApiFormRepository(AI 대화 분석 + 병합), demo면 DemoFormRepository(키워드 규칙).
  - `CAIN_NOTICE=firestore|demo`: firestore면 FirestoreNoticeRepository(크롤러가 채운 notices), demo면 DemoNoticeRepository(notices_demo.json 3건). **[시연 고정] 리허설·시연은 demo**(수집 공지에는 양식 templateId가 없다).
- ConversationAnalysisRepository: CAIN_DEMO면 Demo, 아니면 Api(Gemini 구조화 출력). GlossaryRepository: Local(glossary.json)만.
- ScholarshipRepository: 항상 Demo. FormRepository의 양식 찾기·신청서 칸 초기화는 Demo 구현을 그대로 쓴다.
```

## 4. 코드 규칙 7

```
7. 통역 통화(CAIN_STT=live): 문장 단위 전송 + [말 끝내기] 버튼 + 3초 침묵 시 차례 종료. 말하는 동안 마이크는 계속 켜져 있고, 차례는 상대 폰이 마지막 문장 재생을 마치고 `ackSegment` 트랜잭션을 저장해야 넘어간다. (CAIN_STT=device: 이전과 같이 [말하기 시작] → [전송], 5초 침묵이면 자동 전송, `acknowledge`로 차례 넘김)
```
