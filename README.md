[정대윤 시험용 문서 목차](기획/정대윤/00_목차.md)

# CAIN 프로젝트 소개

> **🎯 기말 시험은 [`시험_정리.md`](시험_정리.md) 하나만 보면 된다.** 문제 Q01~Q48 → 파일(`lib/`부터):줄 찾기표, 구조·흐름·상태관리·AI 설명. 코드에서는 Ctrl+F로 `[시험:Qnn]`을 찾는다. (문제·모범 답안 전문: [`기획/기말_예상문제.md`](기획/기말_예상문제.md))

> **📌 기말 시험 자료 바로가기** (기준: 이 저장소 main 코드)
> 1. [앱 구조·실행 흐름·화면·상태관리·AI + 서술형 모범답안 Q1~Q11](cain/README.md#-기말-시험용-정리-ctrlf-가이드) — 태그(`[흐름:통역통화 5]` 등)를 Ctrl+F로 찾고, 같은 태그로 코드 파일 안에서 다시 찾는다
> 2. [코드 이해·기말 대비 정리 PDF (14쪽)](기획/Cain_코드이해_기말대비.pdf) — 구조 그림, 두 폰 통화 순서표, 실제 vs 목업, 강의 쪽 대응 · [굿노트용 (41쪽, 메모 칸 + 핵심 코드 5개 부록)](기획/Cain_기말대비_굿노트.pdf)
> 3. [단답형 암기표](기획/기말시험_대비.md) — 상수·메서드 이름·enum·시간 값
> 4. [코드 ↔ 강의 장·쪽 대응표](기획/코드_강의_대응표.md)
> 5. 핵심 코드 4개: [main.dart](cain/lib/main.dart) · [call_view_model.dart](cain/lib/viewmodels/call_view_model.dart) · [api_translation_repository.dart](cain/lib/repositories/api_translation_repository.dart) · [ai_text_service.dart](cain/lib/services/ai_text_service.dart)
>
> 모든 Dart 파일 첫머리에 `// ===== [구조] 파일명 =====` 블록(역할·계층·누가 쓰나·관련 흐름·수업 개념)이 있다.

CAIN은 **한국어 전화 한 통이 어려운 외국인 유학생이 장학금 담당 부서와 AI 통역 통화를 하고, 그 대화로 신청서까지 준비하도록 돕는 Flutter 앱**이다. 이 저장소는 시연 시나리오 하나(장학금 문의 → 통역 통화 → 요약 → 신청서)만 남긴 버전이다.

## 개발 배경과 목표

유학생이 장학금을 신청하려면 한국어 공지를 이해하고, 담당 부서를 찾고, 한국어로 전화해 자격·서류·마감을 묻고, 한국어 신청서를 채워야 한다. 마지막 두 단계가 특히 어렵다. CAIN은 학생이 영어로 말하면 담당자에게 한국어 음성으로, 담당자가 한국어로 답하면 학생에게 영어 음성으로 전달하고, 통화에서 나온 정보를 신청서 칸으로 옮긴다.

## 주요 기능

| 기능 | 제공하는 도움 |
| --- | --- |
| 장학금 문의 | 공지 링크로 장학금과 담당 부서(학생지원팀)를 확인하고 통화를 요청한다. |
| AI 통역 통화 | 학생 폰(영어)과 담당자 폰(한국어)이 버튼 방식으로 번갈아 말한다. [말하기 시작] → [전송](Live 3초·device 5초 침묵이면 자동 전송) → AI 번역 → 상대 폰에서 번역 음성 재생 → 재생이 끝나면 상대 차례. |
| 신청서 실시간 패널 | 통화 중 담당자 답변(제출 서류, 마감, 제출 방법 등)이 신청서 칸에 채워지고 강조된다. (기본값 `CAIN_FORM=api`: Gemini AI 대화 분석. `CAIN_FORM=demo`: 키워드 규칙) |
| 통화 요약 | 신청 대상, 제출 서류, 양식 위치, 제출 방법, 마감 5항목을 AI가 요약한다. |
| 신청 사유 | 학생이 영어로 말한 사유를 AI가 한국어로 정리하고 영어 역번역으로 확인시킨다. |
| 신청서 PDF | 원본 양식에 값을 채워 미리보기·수정·공유한다. |

## 실행 방법

역할은 화면이 아니라 실행 옵션으로 정한다 (`cain` 폴더에서).

```
flutter run --dart-define-from-file=env.json                              # 학생 폰 (영어)
flutter run --dart-define-from-file=env.json --dart-define=CAIN_ROLE=staff # 담당자 폰 (한국어)
```

비밀 파일(`env.json`, `lib/config/firebase_config.dart`) 준비, 실행 스위치 표(`CAIN_STT`·`CAIN_FORM`·`CAIN_NOTICE`·`CAIN_SCRIPT`), Demo 모드는 [앱 README](cain/README.md)를 본다.
시연 영상 촬영(기본 B `CAIN_SCRIPT=true` 대본 매칭 / A 실제 기능 / C `CAIN_SCRIPT=auto` 보험용: 자동 진행, 실제 발화 아님)은 [`기획/촬영_준비물.md`](기획/촬영_준비물.md)를 본다.

## 기술 구성

- **Flutter·Dart·Provider**: MVVM(screens → viewmodels → repositories → services), abstract Repository + Api/Demo 구현 교체
- **Firebase Authentication(익명)·Cloud Firestore**: 통화방, 발화, 차례, 신청서 상태를 두 폰이 실시간으로 공유 (받기·발화·재생 확인은 트랜잭션)
- **음성 인식(STT)**: 기본값(`CAIN_STT=live`) Gemini Live 연속 스트림. `CAIN_STT=device`이면 `speech_to_text`(학생 `en_US`, 담당자 `ko_KR`). Live 연결 실패 시 `FallbackSttRepository`로 device 전환
- **Google Gemini API**: 번역·요약·신청 사유 정리(`gemini-3.5-flash-lite`), 번역 음성(`gemini-3.8-flash-tts`). 번역 결과 언어를 검사해 실패하면 한 번 재시도
- **Syncfusion PDF**: 학교 교내 장학금 신청서 원본(입력 칸 없는 PDF)의 칸 좌표에 값을 그려 미리보기·공유

## 현재 구현 범위

- 통역·요약·사유 정리·음성은 실제 Gemini API를 쓴다. `CAIN_DEMO=true`로 실행하면 정해진 응답으로 바뀐다.
- 신청서 칸 채우기는 기본(`CAIN_FORM=api`)이 Gemini 대화 분석이고, AI가 실패하면 키워드 규칙으로 대신 채운다(화면에 한 줄 표시). 대본 모드(`CAIN_SCRIPT=true`·`auto`)에서는 대본에 적힌 값이다(AI 아님).
- 양식 찾기 3단계는 정해진 진행이다(시연용 Demo).
- 장학금·담당 부서·신청서 양식은 시연용 데이터다.
- 홈 화면의 서비스 카드·검색·설정 탭은 모양만 남았고, 장학금 문의 카드만 동작한다.
- 실제 운영 전에는 담당자 자격 검증과 Firestore 접근 권한 제한이 필요하다.

## 관련 문서

- [작업 인수인계 (지금 상태·남은 일)](기획/작업_인수인계.md)
- [앱 실행·구조·기말 시험용 정리](cain/README.md)
- [장학금 통역통화 기획서](기획/장학금_통역통화_기획서.md)
- [시연 촬영 시나리오](기획/시연_체크리스트.md)
- [발표 대본과 예상 질문](기획/발표_대본_및_예상QA.md)
- [코드와 강의 대응표](기획/코드_강의_대응표.md)
- [두 폰 시연 점검](cain/docs/two_phone_demo.md)
