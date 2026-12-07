"""KOREATECH 장학공지 크롤러 (하루 1회 실행).

사용법 (저장소 루트에서):
    py tools/notice_crawler/crawler.py [--pages 2] [--dry-run] [--no-ai] [--credentials PATH]

흐름: 목록 N쪽 → 상세 글 → 날짜/서류 추출(정규식, 필요 시 Gemini) → Firestore notices/{id} upsert
      → 마감 지난 글, 게시판에서 사라진 글 삭제.
"""

from __future__ import annotations

import argparse
import json
import os
import sys
import time
from datetime import datetime, timedelta

import requests

# 이 파일이 있는 폴더를 import 경로에 넣어 어디서 실행해도 config/parser를 찾게 한다.
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import config  # noqa: E402
import gemini  # noqa: E402
import parser as notice_parser  # noqa: E402

KST = notice_parser.KST


# ---------------------------------------------------------------------------
# 네트워크
# ---------------------------------------------------------------------------

class PoliteFetcher:
    """요청 사이에 최소 REQUEST_DELAY_SEC 를 쉬는 단순한 GET 도우미."""

    def __init__(self) -> None:
        self.session = requests.Session()
        self.session.headers["User-Agent"] = config.USER_AGENT
        self._last = 0.0

    def get(self, url: str) -> str:
        wait = config.REQUEST_DELAY_SEC - (time.monotonic() - self._last)
        if wait > 0:
            time.sleep(wait)
        try:
            res = self.session.get(url, timeout=config.REQUEST_TIMEOUT_SEC)
        finally:
            self._last = time.monotonic()
        res.raise_for_status()
        res.encoding = res.encoding or "utf-8"
        if res.encoding.lower() in ("iso-8859-1", "ascii"):
            res.encoding = "utf-8"
        return res.text


def is_scholarship(title: str) -> bool:
    return config.SCHOLARSHIP_ONLY_BOARD or "장학" in title


# ---------------------------------------------------------------------------
# 레코드 만들기
# ---------------------------------------------------------------------------

def _parse_iso(value: str | None) -> datetime | None:
    if not value:
        return None
    try:
        dt = datetime.fromisoformat(value.replace("Z", "+00:00"))
    except ValueError:
        return None
    return dt if dt.tzinfo else dt.replace(tzinfo=KST)


def build_record(item: dict, detail: dict, no_ai: bool = True) -> dict:
    """목록 항목 + 상세 파싱 결과로 Firestore에 넣을 필드를 만든다(collectedAt 제외)."""
    title = item["title"] or detail.get("title") or ""
    posted_at = item.get("posted_at") or detail.get("posted_at") or datetime.now(KST)
    body = detail.get("body_text", "")
    text = title + "\n" + body

    deadline = notice_parser.parse_deadline(text, posted_at)
    apply_start = notice_parser.parse_apply_start(text, posted_at)
    documents = notice_parser.extract_documents(body)
    summary = notice_parser.make_summary(body)
    title_en = None

    ai = gemini.analyze_notice(title, body, posted_at.isoformat(), no_ai=no_ai)
    if ai:
        if deadline is None:
            deadline = _parse_iso(ai.get("deadline"))  # 정규식이 우선, AI는 폴백
        if ai.get("summary"):
            summary = ai["summary"]
        if ai.get("documents"):
            documents = ai["documents"]
        title_en = ai.get("titleEn")

    return {
        "title": title,
        "titleEn": title_en,
        "summary": summary,
        "documents": documents,
        "deadline": deadline,
        "applyStart": apply_start,
        "url": config.DETAIL_URL.format(post_id=item["post_id"]),
        "attachments": detail.get("attachments", []),
        "department": item.get("department") or detail.get("department"),
        "postedAt": posted_at,
        "expiresAt": notice_parser.compute_expires_at(deadline, posted_at),
        "source": config.SOURCE,
    }


def is_expired(record: dict, now: datetime) -> bool:
    dl = record.get("deadline")
    exp = record.get("expiresAt")
    return (dl is not None and dl < now) or (exp is not None and exp < now)


# ---------------------------------------------------------------------------
# Firestore
# ---------------------------------------------------------------------------

def init_firestore(credentials_path: str | None):
    """firebase-admin 초기화. 키 내용은 절대 출력하지 않는다.

    우선순위: --credentials 경로 → FIREBASE_SERVICE_ACCOUNT(JSON 문자열) → GOOGLE_APPLICATION_CREDENTIALS
    """
    import firebase_admin
    from firebase_admin import credentials, firestore

    if credentials_path:
        cred = credentials.Certificate(credentials_path)
    elif os.environ.get("FIREBASE_SERVICE_ACCOUNT", "").strip():
        cred = credentials.Certificate(json.loads(os.environ["FIREBASE_SERVICE_ACCOUNT"]))
    elif os.environ.get("GOOGLE_APPLICATION_CREDENTIALS"):
        cred = credentials.ApplicationDefault()
    else:
        raise SystemExit(
            "Firestore 인증 정보가 없습니다. --credentials 경로, FIREBASE_SERVICE_ACCOUNT, "
            "GOOGLE_APPLICATION_CREDENTIALS 중 하나를 지정하세요. (미리 보기는 --dry-run)"
        )
    if not firebase_admin._apps:
        firebase_admin.initialize_app(cred)
    return firestore.client()


def upsert_and_cleanup(db, records: dict[str, dict], seen_ids: set[str],
                       window_start: datetime | None, now: datetime) -> tuple[int, int]:
    """records를 set(merge)로 넣고, 마감 지남/사라진 글을 지운다. (upsert 수, 삭제 수) 반환."""
    from firebase_admin import firestore
    from google.cloud.firestore_v1.base_query import FieldFilter

    col = db.collection(config.COLLECTION)
    batch = db.batch()
    pending = 0
    for doc_id, rec in records.items():
        batch.set(col.document(doc_id), {**rec, "collectedAt": firestore.SERVER_TIMESTAMP}, merge=True)
        pending += 1
        if pending >= 400:
            batch.commit()
            batch, pending = db.batch(), 0
    if pending:
        batch.commit()

    deleted = 0
    for snap in col.where(filter=FieldFilter("source", "==", config.SOURCE)).stream():
        data = snap.to_dict() or {}
        posted = data.get("postedAt")
        expired = is_expired(data, now)
        vanished = (
            window_start is not None
            and snap.id not in seen_ids
            and posted is not None
            and posted >= window_start
        )
        if expired or vanished:
            snap.reference.delete()
            deleted += 1
    return len(records), deleted


# ---------------------------------------------------------------------------
# 실행
# ---------------------------------------------------------------------------

def _json_default(o):
    if isinstance(o, datetime):
        return o.isoformat()
    raise TypeError(type(o).__name__)


def run(pages: int, dry_run: bool, no_ai: bool, credentials_path: str | None) -> int:
    now = datetime.now(KST)
    fetcher = PoliteFetcher()

    # 1) 목록: 최근 N쪽만. 상단 고정 글은 쪽마다 반복되므로 post_id로 중복 제거.
    items: dict[str, dict] = {}
    list_ok = True
    for page in range(1, pages + 1):
        url = config.LIST_PAGE_URL.format(page=page)
        try:
            html = fetcher.get(url)
        except requests.RequestException as e:
            print(f"[목록] {page}쪽 실패: {type(e).__name__}")
            list_ok = False
            if page == 1:
                print("첫 쪽을 못 읽어 아무것도 바꾸지 않고 끝냅니다.")
                return 1
            break
        for it in notice_parser.parse_list(html):
            if is_scholarship(it["title"]):
                items.setdefault(it["post_id"], it)
    print(f"[목록] 글 {len(items)}개")

    # 사라짐 판정 범위: 이번에 훑은 일반 글(고정 글 제외) 중 가장 오래된 게시일 이후.
    # 목록을 끝까지 못 읽었으면 사라짐 삭제는 하지 않는다(만료 삭제만).
    normal = [it["posted_at"] for it in items.values() if not it["pinned"] and it["posted_at"]]
    window_start = min(normal) if (normal and list_ok) else None

    # 2) 상세 + 레코드
    records: dict[str, dict] = {}
    seen_ids: set[str] = set()
    for post_id, it in items.items():
        doc_id = config.DOC_ID_PREFIX + post_id
        seen_ids.add(doc_id)
        if it["posted_at"] and it["posted_at"] < now - timedelta(days=config.OLD_POST_SKIP_DAYS):
            continue  # 1년 넘은 고정 글은 상세를 읽지 않는다(요청 줄이기, 어차피 만료 대상)
        try:
            detail = notice_parser.parse_detail(fetcher.get(it["url"]))
        except requests.RequestException as e:
            print(f"[상세] {post_id} 실패: {type(e).__name__} — 건너뜀")
            continue
        rec = build_record(it, detail, no_ai=no_ai)
        if is_expired(rec, now):
            continue  # 이미 마감/만료된 글은 넣지 않는다(아래 정리 단계에서 지워진다)
        records[doc_id] = rec

    print(f"[레코드] 저장 대상 {len(records)}개 (window_start={window_start.isoformat() if window_start else None})")

    if dry_run:
        out = {doc_id: {**rec, "collectedAt": "SERVER_TIMESTAMP"} for doc_id, rec in records.items()}
        print(json.dumps(out, ensure_ascii=False, indent=2, default=_json_default))
        return 0

    db = init_firestore(credentials_path)
    upserted, deleted = upsert_and_cleanup(db, records, seen_ids, window_start, now)
    print(f"[Firestore] upsert {upserted}개, 삭제 {deleted}개")
    return 0


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description="KOREATECH 장학공지 → Firestore notices 크롤러")
    ap.add_argument("--pages", type=int, default=config.DEFAULT_PAGES, help="읽을 목록 쪽 수(기본 2)")
    ap.add_argument("--dry-run", action="store_true", help="Firestore 대신 JSON 출력")
    ap.add_argument("--no-ai", action="store_true", help="Gemini 폴백을 쓰지 않음")
    ap.add_argument("--credentials", help="서비스 계정 키 JSON 경로(저장소 밖에 두세요)")
    args = ap.parse_args(argv)
    if args.pages < 1:
        ap.error("--pages 는 1 이상")
    return run(args.pages, args.dry_run, args.no_ai, args.credentials)


if __name__ == "__main__":
    sys.exit(main())
