"""크롤러 설정을 한곳에 모아 둔다.

게시판 주소를 바꿔야 하면 이 파일만 고친다.
"""

# 승인 대기: 아래 게시판 주소는 아직 팀(사용자) 승인 전이다.
# 한국기술교육대학교 홈페이지 > 대학생활 > 공지사항 > 장학공지 (board_id=15)
BOARD_BASE = "https://www.koreatech.ac.kr"  # 승인 대기
BOARD_URL = BOARD_BASE + "/notice/list.es?mid=a10604020000&board_id=15"  # 승인 대기
# 목록 N쪽 주소. {page}에 1, 2, ... 가 들어간다.
LIST_PAGE_URL = BOARD_URL + "&page={page}"  # 승인 대기
# 상세 글 정규 주소. Firestore url 필드에 저장한다.
DETAIL_URL = BOARD_BASE + "/notice/view.es?mid=a10604020000&board_id=15&post_seq={post_id}"  # 승인 대기

# 장학공지 게시판은 장학 글만 올라오는 전용 게시판이다.
# False로 바꾸면 제목에 '장학'이 들어간 글만 남긴다.
SCHOLARSHIP_ONLY_BOARD = True

SOURCE = "koreatech"
DOC_ID_PREFIX = "koreatech_"
COLLECTION = "notices"

USER_AGENT = "CainNoticeCrawler/0.1 (student project)"
REQUEST_DELAY_SEC = 1.5  # 요청 사이 최소 대기(1초 이상)
REQUEST_TIMEOUT_SEC = 20
DEFAULT_PAGES = 2

TIMEZONE = "Asia/Seoul"
DEADLINE_GRACE_DAYS = 7  # expiresAt = 마감 + 7일
NO_DEADLINE_KEEP_DAYS = 60  # 마감을 못 찾으면 expiresAt = 게시일 + 60일
OLD_POST_SKIP_DAYS = 365  # 이보다 오래된 상단 고정 글은 상세 요청을 생략한다

# Gemini 폴백 (키는 환경 변수 GEMINI_API_KEY 에서만 읽는다)
GEMINI_MODEL = "gemini-3.5-flash-lite"
GEMINI_ENDPOINT = (
    "https://generativelanguage.googleapis.com/v1beta/models/"
    + GEMINI_MODEL
    + ":generateContent"
)
GEMINI_TIMEOUT_SEC = 30
GEMINI_MAX_INPUT_CHARS = 8000
