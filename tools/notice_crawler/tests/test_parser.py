"""parser.py 단위 테스트 (unittest, 네트워크 없음).

실행(저장소 루트에서): py -m unittest discover -s tools/notice_crawler/tests -v
"""

import os
import sys
import unittest
from datetime import datetime, timedelta

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, ROOT)

import crawler  # noqa: E402
import parser as p  # noqa: E402

KST = p.KST
SAMPLES = os.path.join(ROOT, "samples")


def _read(name):
    with open(os.path.join(SAMPLES, name), encoding="utf-8") as f:
        return f.read()


def kst(*args):
    return datetime(*args, tzinfo=KST)


class ParseListTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.items = p.parse_list(_read("list.html"))

    def test_row_count_and_fields(self):
        self.assertEqual(len(self.items), 20)
        first = self.items[0]
        self.assertEqual(first["post_id"], "2425")
        self.assertTrue(first["title"].startswith("2026학년도 2학기 국가장학금"))
        self.assertNotIn("공지", first["title"][:2])  # '공지' 아이콘 글자는 빠져야 한다
        self.assertEqual(first["posted_at"], kst(2026, 12, 3))
        self.assertEqual(first["department"], "교외장학")
        self.assertIn("post_seq=2425", first["url"])
        self.assertTrue(first["url"].startswith("https://www.koreatech.ac.kr/notice/view.es"))

    def test_pinned_flag(self):
        pinned = [it for it in self.items if it["pinned"]]
        normal = [it for it in self.items if not it["pinned"]]
        self.assertGreater(len(pinned), 0)
        self.assertGreater(len(normal), 0)
        self.assertEqual(normal[0]["post_id"], "2426")

    def test_all_dates_parsed(self):
        for it in self.items:
            self.assertIsNotNone(it["posted_at"], it["post_id"])
            self.assertEqual(it["posted_at"].tzinfo, KST)


class ParseDetailTest(unittest.TestCase):
    def test_detail_1(self):
        d = p.parse_detail(_read("detail_1.html"))
        self.assertIn("국가장학금", d["body_text"])
        self.assertEqual(d["department"], "교외장학")
        self.assertEqual(d["posted_at"], kst(2026, 12, 3))
        self.assertEqual(len(d["attachments"]), 1)
        att = d["attachments"][0]
        self.assertTrue(att["name"].endswith(".hwp"))
        self.assertTrue(att["url"].startswith("https://portal.koreatech.ac.kr/"))
        # '다운로드', '미리보기' 버튼은 첨부로 잡히면 안 된다
        self.assertNotIn("다운로드", att["name"])

    def test_detail_2_deadline_from_body(self):
        d = p.parse_detail(_read("detail_2.html"))
        text = d["title"] + "\n" + d["body_text"]
        self.assertEqual(p.parse_deadline(text, d["posted_at"]), kst(2027, 1, 7, 18, 0))
        self.assertEqual(p.parse_apply_start(text, d["posted_at"]), kst(2026, 11, 24, 9, 0))

    def test_detail_1_deadline(self):
        d = p.parse_detail(_read("detail_1.html"))
        text = d["title"] + "\n" + d["body_text"]
        self.assertEqual(p.parse_deadline(text, d["posted_at"]), kst(2026, 12, 13, 23, 59, 59))


class ParseDeadlineTest(unittest.TestCase):
    posted = kst(2026, 12, 1)

    def check(self, text, expected, posted=None):
        self.assertEqual(p.parse_deadline(text, posted or self.posted), expected, text)

    def test_full_with_weekday_time(self):
        self.check("신청기한: 2026. 12. 11.(목) 17:00", kst(2026, 12, 11, 17, 0))

    def test_iso_date(self):
        self.check("접수 기간 2026-12-11", kst(2026, 12, 11, 23, 59, 59))

    def test_korean_month_day_hour(self):
        self.check("12월 11일(목) 17시까지 제출", kst(2026, 12, 11, 17, 0))

    def test_tilde_month_day(self):
        self.check("신청 ~ 12.11.", kst(2026, 12, 11, 23, 59, 59))

    def test_range_takes_end(self):
        self.check("기간: 2026.12.01 ~ 2026.12.11", kst(2026, 12, 11, 23, 59, 59))

    def test_range_end_without_year_uses_start_year(self):
        self.check("2026. 12. 20.(일) ~ 1. 5.(화) 18:00", kst(2027, 1, 5, 18, 0))

    def test_year_missing_rolls_to_next_year(self):
        # 12월에 올라온 글의 '1월 7일까지'는 다음 해다.
        self.check("※ ~1. 7.", kst(2027, 1, 7, 23, 59, 59))

    def test_two_digit_year_range(self):
        self.check("※ 26.11.24. ~ 27.1. 7.", kst(2027, 1, 7, 23, 59, 59), posted=kst(2026, 11, 18))

    def test_slash_title(self):
        self.check("신청 안내(~12/13까지)", kst(2026, 12, 13, 23, 59, 59))

    def test_pm_hour(self):
        self.check("12월 11일 오후 5시까지", kst(2026, 12, 11, 17, 0))

    def test_none_when_no_signal(self):
        self.check("2026학년도 2학기 장학 제도 안내", None)
        self.check("행사일 2026. 12. 20.", None)  # 마감 신호(~, 까지, 기간 등)가 없는 날짜

    def test_strong_signal_beats_keyword_only(self):
        self.check("모집 기간 안내\n결과 발표 2026. 12. 30.\n신청은 12월 15일까지", kst(2026, 12, 15, 23, 59, 59))

    def test_timezone_aware(self):
        dl = p.parse_deadline("~ 12.11.", self.posted)
        self.assertIsNotNone(dl.tzinfo)
        self.assertEqual(dl.utcoffset(), timedelta(hours=9))


class ExpiryTest(unittest.TestCase):
    def test_deadline_plus_7(self):
        dl = kst(2026, 12, 11, 17, 0)
        self.assertEqual(p.compute_expires_at(dl, kst(2026, 12, 1)), kst(2026, 12, 18, 17, 0))

    def test_posted_plus_60(self):
        self.assertEqual(p.compute_expires_at(None, kst(2026, 12, 1)), kst(2027, 1, 30))


class DocumentsTest(unittest.TestCase):
    def test_keywords(self):
        text = "제출서류: 장학금 신청서 1부, 재학 증명서, 성적증명서, 통장 사본, 외국인등록증 사본, 소득분위 확인서"
        self.assertEqual(
            p.extract_documents(text),
            ["신청서", "재학증명서", "성적증명서", "통장사본", "외국인등록증", "소득분위 확인서"],
        )

    def test_empty(self):
        self.assertEqual(p.extract_documents("안내드립니다."), [])

    def test_summary_limit(self):
        s = p.make_summary("가" * 500)
        self.assertLessEqual(len(s), 200)


class BuildRecordTest(unittest.TestCase):
    def test_record_fields_exact(self):
        item = p.parse_list(_read("list.html"))[0]
        detail = p.parse_detail(_read("detail_1.html"))
        rec = crawler.build_record(item, detail, no_ai=True)
        self.assertEqual(
            set(rec),
            {"title", "titleEn", "summary", "documents", "deadline", "applyStart", "url",
             "attachments", "department", "postedAt", "expiresAt", "source"},
        )
        self.assertEqual(rec["source"], "koreatech")
        self.assertIsNone(rec["titleEn"])
        self.assertEqual(rec["deadline"], kst(2026, 12, 13, 23, 59, 59))
        self.assertEqual(rec["expiresAt"], kst(2026, 12, 20, 23, 59, 59))
        self.assertTrue(rec["url"].endswith("post_seq=2425"))


if __name__ == "__main__":
    unittest.main()
