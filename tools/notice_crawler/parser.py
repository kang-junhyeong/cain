"""장학 공지 HTML 파싱과 날짜 추출.

네트워크를 쓰지 않는 순수 함수만 둔다. 그래서 samples/ 의 HTML로 바로 테스트할 수 있다.
가져온 HTML은 신뢰하지 않는 데이터로만 다룬다(문자열을 꺼내기만 하고 실행하지 않는다).
"""

from __future__ import annotations

import re
from datetime import datetime, time, timedelta
from urllib.parse import parse_qs, urljoin, urlparse
from zoneinfo import ZoneInfo

from bs4 import BeautifulSoup

KST = ZoneInfo("Asia/Seoul")
DEFAULT_BASE = "https://www.koreatech.ac.kr"


# ---------------------------------------------------------------------------
# 목록 / 상세 파싱
# ---------------------------------------------------------------------------

def _clean(text: str | None) -> str:
    """연속 공백과 줄바꿈을 한 칸으로 줄인다."""
    if not text:
        return ""
    return re.sub(r"\s+", " ", text.replace("\xa0", " ")).strip()


def _parse_ymd(text: str) -> datetime | None:
    """'2026-12-03' 같은 게시일을 KST 자정 datetime으로 바꾼다."""
    m = re.search(r"(\d{4})[.\-/]\s*(\d{1,2})[.\-/]\s*(\d{1,2})", text or "")
    if not m:
        return None
    try:
        return datetime(int(m.group(1)), int(m.group(2)), int(m.group(3)), tzinfo=KST)
    except ValueError:
        return None


def parse_list(html: str, base_url: str = DEFAULT_BASE) -> list[dict]:
    """장학공지 목록 HTML에서 글 목록을 뽑는다.

    반환: [{post_id, title, url, posted_at, department, pinned}]
    - pinned: 상단 고정 공지(<i class="icon_notice">) 여부. 고정 글은 모든 쪽에 다시 나오므로
      호출하는 쪽에서 post_id로 중복을 없앤다.
    """
    soup = BeautifulSoup(html, "html.parser")
    rows = soup.select("div.board-list table tbody tr") or soup.select("table tbody tr")
    items: list[dict] = []
    for tr in rows:
        title_td = tr.select_one('td[aria-label="제목"]')
        link = title_td.select_one("a[href]") if title_td else None
        if link is None:
            continue
        href = link.get("href", "")
        qs = parse_qs(urlparse(href).query)
        post_id = (qs.get("post_seq") or [""])[0]
        if not post_id.isdigit():
            continue
        pinned = link.select_one("i.icon_notice") is not None
        for icon in link.select("i"):
            icon.decompose()  # '공지' 아이콘 글자는 제목에서 뺀다
        date_td = tr.select_one('td[aria-label="등록일"]')
        writer_td = tr.select_one('td[aria-label="작성자"]')
        items.append(
            {
                "post_id": post_id,
                "title": _clean(link.get_text(" ")),
                "url": urljoin(base_url, href),
                "posted_at": _parse_ymd(date_td.get_text() if date_td else ""),
                "department": _clean(writer_td.get_text()) if writer_td else None,
                "pinned": pinned,
            }
        )
    return items


def parse_detail(html: str, base_url: str = DEFAULT_BASE) -> dict:
    """상세 글 HTML에서 본문 텍스트와 첨부 링크를 뽑는다.

    반환: {body_text, attachments:[{name,url}], title, department, posted_at}
    첨부는 링크만 모은다. 파일은 내려받지 않는다.
    """
    soup = BeautifulSoup(html, "html.parser")
    view = soup.select_one("article.board_view") or soup

    contents = view.select_one("div.contents")
    body_text = ""
    if contents is not None:
        lines = [_clean(s) for s in contents.get_text("\n").split("\n")]
        body_text = "\n".join(s for s in lines if s)

    attachments: list[dict] = []
    seen: set[str] = set()
    for li in view.select("div.file ul.list li"):
        # 첫 번째 링크가 파일 이름 링크다. '다운로드'/'미리보기' 버튼(btn_line)은 건너뛴다.
        for a in li.select("a[href]"):
            if "btn_line" in (a.get("class") or []):
                continue
            name = _clean(a.get_text(" "))
            url = urljoin(base_url, a["href"])
            if name and url not in seen:
                seen.add(url)
                attachments.append({"name": name, "url": url})
            break

    title_el = view.select_one("h2.title")
    department = None
    posted_at = None
    for li in view.select("ul.info li"):
        label = _clean(li.strong.get_text()) if li.strong else ""
        value = _clean(li.span.get_text()) if li.span else ""
        if label == "작성자":
            department = value or None
        elif label == "등록일":
            posted_at = _parse_ymd(value)

    return {
        "body_text": body_text,
        "attachments": attachments,
        "title": _clean(title_el.get_text(" ")) if title_el else "",
        "department": department,
        "posted_at": posted_at,
    }


# ---------------------------------------------------------------------------
# 날짜(마감일/시작일) 추출
# ---------------------------------------------------------------------------

_WEEKDAY = r"(?:\s*\(\s*[월화수목금토일]\s*\))?"
_TIME = (
    r"(?:\s*(?P<ampm>오전|오후)?\s*(?P<hh>\d{1,2})\s*"
    r"(?::\s*(?P<mi>\d{2})|시(?:\s*(?P<mi2>\d{1,2})\s*분)?))?"
)
# 연도가 있는 날짜: 2026. 12. 11. / 2026-12-11 / 2026년 12월 11일 / 26.11.24.(두 자리 연도는 끝 점 필수)
_FULL = (
    r"(?:(?P<y>(?:19|20)\d{2})\s*(?:[./\-]|년)\s*(?P<m>\d{1,2})\s*(?:[./\-]|월)\s*(?P<d>\d{1,2})(?!\d)\s*(?:\.|일)?"
    r"|(?P<y2>\d{2})\.\s*(?P<m3>\d{1,2})\.\s*(?P<d4>\d{1,2})\.)"
)
# 연도가 없는 날짜: 12월 11일 / 12.11. / 12/13
_MD = r"(?P<m2>\d{1,2})\s*(?:월\s*(?P<d2>\d{1,2})\s*일|[./]\s*(?P<d3>\d{1,2})(?!\d)\.?)"
_DATE_RE = re.compile(r"(?<![\d.])(?:" + _FULL + "|" + _MD + ")" + _WEEKDAY + _TIME + r"(?!\d)")

_RANGE_SEP_RE = re.compile(r"^\s*(?:[~∼～〜]|[-–])\s*$")
_TILDE_BEFORE_RE = re.compile(r"[~∼～〜]\s*$")
_UNTIL_AFTER_RE = re.compile(r"^\s*(?:까지|마감)")
_FROM_AFTER_RE = re.compile(r"^\s*부터")
_DEADLINE_KEYWORDS = (
    "신청기간", "신청 기간", "접수기간", "접수 기간", "모집기간", "모집 기간",
    "제출기한", "제출 기한", "신청기한", "신청 기한", "마감", "기한", "기간",
)


def _token_parts(m: re.Match) -> dict:
    """정규식 일치 결과를 연/월/일/시/분 숫자로 바꾼다(없는 값은 None)."""
    g = m.groupdict()
    year = None
    if g["y"]:
        year, month, day = int(g["y"]), int(g["m"]), int(g["d"])
    elif g["y2"]:
        year, month, day = 2000 + int(g["y2"]), int(g["m3"]), int(g["d4"])
    else:
        month, day = int(g["m2"]), int(g["d2"] or g["d3"])
    hour = minute = None
    if g["hh"] is not None:
        hour = int(g["hh"])
        minute = int(g["mi"] or g["mi2"] or 0)
        if g["ampm"] == "오후" and hour < 12:
            hour += 12
    return {"year": year, "month": month, "day": day, "hour": hour, "minute": minute}


def _valid(parts: dict) -> bool:
    if not (1 <= parts["month"] <= 12 and 1 <= parts["day"] <= 31):
        return False
    if parts["hour"] is not None and not (0 <= parts["hour"] <= 24 and 0 <= parts["minute"] <= 59):
        return False
    return True


def _build(parts: dict, year: int, end_of_day: bool) -> datetime | None:
    """연도를 정해 KST datetime을 만든다. 시간이 없으면 마감은 23:59:59, 시작은 00:00."""
    try:
        if parts["hour"] is None:
            t = time(23, 59, 59) if end_of_day else time(0, 0)
        elif parts["hour"] == 24:
            t = time(23, 59, 59)
        else:
            t = time(parts["hour"], parts["minute"])
        return datetime.combine(datetime(year, parts["month"], parts["day"]).date(), t, tzinfo=KST)
    except ValueError:
        return None


def _resolve(parts: dict, ref: datetime, end_of_day: bool) -> datetime | None:
    """연도가 없으면 기준일(ref) 연도로 두고, 기준일보다 앞서면 다음 해로 넘긴다."""
    if parts["year"] is not None:
        return _build(parts, parts["year"], end_of_day)
    dt = _build(parts, ref.year, end_of_day)
    if dt is not None and dt.date() < ref.date():
        dt = _build(parts, ref.year + 1, end_of_day)
    return dt


def _candidates(text: str, posted_at: datetime | None) -> list[dict]:
    """본문에서 마감일 후보를 모은다. 점수가 높을수록 마감일일 가능성이 크다."""
    ref = posted_at or datetime.now(KST)
    if ref.tzinfo is None:
        ref = ref.replace(tzinfo=KST)
    tokens = []
    for m in _DATE_RE.finditer(text or ""):
        parts = _token_parts(m)
        if _valid(parts):
            tokens.append((m, parts))

    result = []
    for i, (m, parts) in enumerate(tokens):
        before = text[max(0, m.start() - 40): m.start()]
        before_line = before.split("\n")[-1]
        after = text[m.end(): m.end() + 8]

        # 다음 토큰과 '~'로 이어지면 이 토큰은 범위의 시작이다(마감 후보 아님).
        if i + 1 < len(tokens) and _RANGE_SEP_RE.match(text[m.end(): tokens[i + 1][0].start()]):
            continue
        if _FROM_AFTER_RE.match(after):
            continue

        start_dt = None
        is_range_end = False
        if i > 0:
            pm, pparts = tokens[i - 1]
            if _RANGE_SEP_RE.match(text[pm.end(): m.start()]):
                is_range_end = True
                start_dt = _resolve(pparts, ref, end_of_day=False)
                before_line = text[max(0, pm.start() - 40): pm.start()].split("\n")[-1]

        if is_range_end and parts["year"] is None and start_dt is not None:
            # 범위 끝에 연도가 없으면 시작 날짜의 연도를 따른다.
            end_dt = _build(parts, start_dt.year, end_of_day=True)
            if end_dt is not None and end_dt < start_dt:
                end_dt = _build(parts, start_dt.year + 1, end_of_day=True)
        else:
            end_dt = _resolve(parts, ref, end_of_day=True)
        if end_dt is None:
            continue

        strong = is_range_end or bool(_TILDE_BEFORE_RE.search(before)) or bool(_UNTIL_AFTER_RE.match(after))
        keyword = any(k in before_line for k in _DEADLINE_KEYWORDS)
        score = (2 if strong else 0) + (1 if keyword else 0)
        if score == 0:
            continue
        result.append({"deadline": end_dt, "start": start_dt, "score": score, "pos": m.start()})
    return result


def _best(text: str, posted_at: datetime | None) -> dict | None:
    cands = _candidates(text, posted_at)
    if not cands:
        return None
    return sorted(cands, key=lambda c: (-c["score"], c["pos"]))[0]


def parse_deadline(text: str, posted_at: datetime | None) -> datetime | None:
    """공지 문장에서 신청 마감 일시를 찾는다(정규식). 못 찾으면 None.

    처리 예: '2026. 12. 11.(목) 17:00', '2026-12-11', '12월 11일(목) 17시까지', '~ 12.11.',
    '2026.12.01 ~ 2026.12.11'(범위면 끝 날짜). 연도가 없으면 게시일 연도로 두고,
    게시일보다 앞서면 다음 해로 본다.
    """
    best = _best(text, posted_at)
    return best["deadline"] if best else None


def parse_apply_start(text: str, posted_at: datetime | None) -> datetime | None:
    """신청 시작 일시를 찾는다. 마감 범위의 시작 날짜, 없으면 '부터' 앞 날짜. 못 찾으면 None."""
    best = _best(text, posted_at)
    if best and best["start"] is not None:
        return best["start"]
    ref = posted_at or datetime.now(KST)
    for m in _DATE_RE.finditer(text or ""):
        if _FROM_AFTER_RE.match(text[m.end(): m.end() + 8]):
            parts = _token_parts(m)
            if _valid(parts):
                return _resolve(parts, ref, end_of_day=False)
    return None


def compute_expires_at(deadline: datetime | None, posted_at: datetime) -> datetime:
    """만료 시각: 마감 + 7일, 마감이 없으면 게시일 + 60일."""
    if deadline is not None:
        return deadline + timedelta(days=7)
    return posted_at + timedelta(days=60)


# ---------------------------------------------------------------------------
# 제출 서류 / 요약 (AI가 없을 때 쓰는 폴백)
# ---------------------------------------------------------------------------

# (표시 이름, 찾을 패턴) — 공백이 끼어 있어도 찾도록 \s* 를 넣었다.
_DOCUMENT_KEYWORDS: list[tuple[str, str]] = [
    ("신청서", r"신청서"),
    ("재학증명서", r"재학\s*증명서"),
    ("성적증명서", r"성적\s*증명서"),
    ("통장사본", r"통장\s*사본"),
    ("가족관계증명서", r"가족\s*관계\s*증명서"),
    ("주민등록등본", r"주민\s*등록\s*등본"),
    ("외국인등록증", r"외국인\s*등록증"),
    ("소득분위 확인서", r"소득\s*분위"),
    ("자기소개서", r"자기\s*소개서"),
    ("추천서", r"추천서"),
    ("학업계획서", r"학업\s*계획서"),
    ("개인정보 수집·이용 동의서", r"개인\s*정보[^\n]{0,10}동의서"),
    ("장애인증명서", r"장애인\s*증명서"),
    ("기초생활수급자 증명서", r"수급자\s*증명서"),
    ("차상위계층 확인서", r"차상위[^\n]{0,6}확인서"),
]


def extract_documents(text: str) -> list[str]:
    """본문에 나오는 제출 서류 이름을 키워드로 찾는다(순서 유지, 중복 없음)."""
    found = []
    for label, pattern in _DOCUMENT_KEYWORDS:
        if re.search(pattern, text or "") and label not in found:
            found.append(label)
    return found


def make_summary(text: str, limit: int = 200) -> str:
    """AI 요약이 없을 때 본문 앞부분을 잘라 요약 대신 쓴다."""
    flat = _clean(text)
    if len(flat) <= limit:
        return flat
    return flat[: limit - 1].rstrip() + "…"
