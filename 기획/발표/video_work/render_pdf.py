# 채운 신청서 PDF 1쪽을 PNG로 바꾼다 (make_fill_video.js가 부름).
# 사용: py -I render_pdf.py <pymupdf 경로 또는 -> <입력.pdf> <출력.png> <배율>
# 준비: py -m pip install pymupdf   (또는 --target 폴더에 설치하고 첫 인자로 그 폴더)
import sys
import warnings

warnings.filterwarnings('ignore')
if sys.argv[1] != '-':
    sys.path.insert(0, sys.argv[1])
import pymupdf  # noqa: E402

doc = pymupdf.open(sys.argv[2])
scale = float(sys.argv[4])
pix = doc[0].get_pixmap(matrix=pymupdf.Matrix(scale, scale))
pix.save(sys.argv[3])
print(pix.width, pix.height)
