# KOREATECH 장학공지 크롤러

한국기술교육대학교 홈페이지 **장학공지** 게시판의 최근 글을 하루 한 번 모아서
Firestore `notices/{id}`(id = `koreatech_{post_seq}`)에 넣고, 마감이 지났거나 게시판에서 사라진 글은 지운다.

> 게시판 주소는 `config.py`의 `BOARD_URL` 등에만 있다. 현재 **승인 대기** 상태다.
> 승인 전에는 실제 Firestore 실행과 GitHub Actions 활성화를 하지 않는다.

## 파일

| 파일 | 역할 |
|---|---|
| `config.py` | 게시판 주소, User-Agent, 요청 간격, Gemini 모델 등 설정 |
| `parser.py` | 목록/상세 HTML 파싱, 마감일·시작일 추출, 만료일 계산, 서류 키워드 추출 (네트워크 없음) |
| `gemini.py` | (선택) Gemini 폴백: 마감일, 한국어 요약, 서류, 영어 제목 |
| `crawler.py` | CLI. 수집 → 레코드 생성 → Firestore upsert/삭제 |
| `tests/test_parser.py` | unittest. `samples/`의 실제 HTML과 문자열 사례로 검사 |
| `samples/` | 2026-12-07에 받은 목록 1쪽 + 상세 2건(테스트용) |

## 설치

저장소 루트에서:

```bash
py -m pip install -r tools/notice_crawler/requirements.txt
```

(GitHub Actions와 맞추려면 Python 3.12 권장. 가상환경을 쓰면 더 깔끔하다.)

## 테스트

```bash
py -m unittest discover -s tools/notice_crawler/tests -v
```

## 실행

미리 보기(Firestore를 건드리지 않고 JSON만 출력):

```bash
py tools/notice_crawler/crawler.py --pages 1 --dry-run --no-ai
```

Firestore를 한 번 채우기(로컬):

1. Firebase 콘솔 → 프로젝트 설정 → 서비스 계정 → **새 비공개 키 생성**으로 JSON을 받는다.
2. 그 파일은 **저장소 밖**(예: `C:\Users\<나>\keys\cain-firebase.json`)에 둔다. 절대 커밋하지 않는다.
   (`tools/notice_crawler/.gitignore`가 `serviceAccount*.json` 등을 막지만, 저장소 밖이 가장 안전하다.)
3. 실행:

```bash
py tools/notice_crawler/crawler.py --pages 2 --credentials "C:/Users/<나>/keys/cain-firebase.json"
```

AI 요약·영어 제목까지 넣으려면 같은 셸에서 `GEMINI_API_KEY` 환경 변수를 설정한 뒤 실행한다
(키가 없거나 `--no-ai`면 정규식 결과와 본문 앞부분 요약만 쓴다).

인증 정보 우선순위: `--credentials` → `FIREBASE_SERVICE_ACCOUNT`(JSON 문자열) → `GOOGLE_APPLICATION_CREDENTIALS`.

## 저장 필드

`title`, `titleEn`, `summary`, `documents`, `deadline`, `applyStart`, `url`, `attachments`([{name,url}], 링크만 저장하고 파일은 받지 않음),
`department`(작성자 부서), `postedAt`, `collectedAt`(서버 시각), `expiresAt`, `source`(`koreatech`).

- `deadline`: 정규식으로 먼저 찾고(`~`, `까지`, 범위 끝, '신청기간' 같은 단어 근처 날짜), 못 찾으면 Gemini 결과를 쓴다.
- `expiresAt`: 마감 + 7일, 마감이 없으면 게시일 + 60일.

## 삭제 규칙

실행할 때마다 `source == 'koreatech'`인 문서 중

- `deadline`이나 `expiresAt`이 지난 문서
- 이번에 훑은 범위(고정 글을 뺀 일반 글 중 가장 오래된 게시일 이후)에 있었는데 게시판에서 사라진 문서

를 지운다. 목록을 끝까지 못 읽은 날은 '사라짐' 삭제를 하지 않는다.

## GitHub Actions

`.github/workflows/notice-crawler.yml` — 매일 06:10(KST) + 수동 실행(workflow_dispatch). 단위 테스트 → 크롤러 순서로 돈다.

저장소 Settings → Secrets and variables → Actions에 다음을 등록한다.

| Secret | 내용 |
|---|---|
| `FIREBASE_SERVICE_ACCOUNT` | 서비스 계정 키 JSON 파일 **내용 전체** |
| `GEMINI_API_KEY` | Gemini API 키 (없으면 AI 없이 동작) |

## Firestore TTL 정책 (권장)

크롤러가 못 돌아도 오래된 공지가 남지 않도록 `expiresAt`에 TTL을 건다.

- 콘솔: Firestore → **TTL** → 정책 만들기 → 컬렉션 그룹 `notices`, 필드 `expiresAt`
- 또는 gcloud:

```bash
gcloud firestore fields ttls update expiresAt --collection-group=notices --enable-ttl --project=<PROJECT_ID>
```

TTL 삭제는 만료 후 **최대 약 24시간** 늦게 일어날 수 있다. 그래서 크롤러도 직접 지운다(이중 안전장치).
앱에서도 `expiresAt`/`deadline`이 지난 문서는 화면에 보이지 않게 거르는 것이 안전하다.

## 양식 자동 채우기 안내 (템플릿 등록)

앱의 자동 채우기는 앱 `form_map`에 **좌표가 등록된 양식**에서만 동작한다.
크롤러가 새로 가져온 공지의 첨부 양식은 자동으로 등록되지 않으며, 앱에서는 **원문 보기** 링크로만 연결된다.
새 양식을 자동 채우기에 쓰려면 팀이 양식 좌표를 따로 등록해야 한다.

## 수집 예절

- User-Agent `CainNoticeCrawler/0.1 (student project)`, 요청 사이 1.5초 대기, 최근 2쪽만 읽는다.
- 2026-12-07 기준 `www.koreatech.ac.kr/robots.txt`는 `Googlebot`만 전체 차단하고(`Disallow: /`),
  일반 크롤러(`*`)에 대한 규칙은 없다. 정책이 바뀔 수 있으니 주기적으로 확인한다.
- 학교 홈페이지 하단의 '무단수집거부'(이메일 주소 수집 금지) 고지를 지킨다: 본문 전체를 저장하지 않고 요약과 원문 링크만 쓴다.
