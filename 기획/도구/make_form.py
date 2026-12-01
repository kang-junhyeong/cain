"""시연용 장학금 신청서 PDF 생성 스크립트 (P9, 앱 코드 아님)

만드는 파일: cain/assets/forms/장학금신청서_2026_시연용.pdf
  - A4 1장, 칸 키 11개 + signature를 AcroForm 텍스트 필드로 (필드 이름 = 칸 키)
  - 제목·라벨은 Noto Sans KR(SIL OFL 1.1) Regular/Medium을 부분 임베드

준비: pip install reportlab fonttools
실행(저장소 최상위에서):
  python 기획/도구/make_form.py "cain/assets/forms/장학금신청서_2026_시연용.pdf"

폰트: Windows의 NotoSansKR-VF.ttf(가변 폰트)에서 Regular(400)·Medium(500) 고정 굵기를 뽑아 쓴다.
가변 폰트를 그대로 쓰면 기본 인스턴스(Thin)가 들어가 글자가 너무 가늘어진다.
앱의 cain/assets/fonts/NotoSansKR-Regular.ttf도 같은 방법(wght=400)으로 만든 파일이다.
"""
import os, sys, tempfile
from fontTools.ttLib import TTFont as FtFont
from fontTools.varLib.instancer import instantiateVariableFont
from reportlab.lib.pagesizes import A4
from reportlab.pdfgen import canvas
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont

out = sys.argv[1]
os.makedirs(os.path.dirname(out) or '.', exist_ok=True)

VF_PATH = os.path.join(os.environ.get('WINDIR', r'C:\Windows'), 'Fonts', 'NotoSansKR-VF.ttf')
FONT_DIR = tempfile.mkdtemp()
for weight, suffix in [(400, 'Regular'), (500, 'Medium')]:
    instantiateVariableFont(FtFont(VF_PATH), {'wght': weight}, updateFontNames=True).save(
        os.path.join(FONT_DIR, f'NotoSansKR-{suffix}.ttf'))
pdfmetrics.registerFont(TTFont('NotoSansKR', os.path.join(FONT_DIR, 'NotoSansKR-Regular.ttf')))
pdfmetrics.registerFont(TTFont('NotoSansKR-Medium', os.path.join(FONT_DIR, 'NotoSansKR-Medium.ttf')))
FONT = 'NotoSansKR'
FONT_B = 'NotoSansKR-Medium'

W, H = A4  # 595.27 x 841.89
M = 50     # 좌우 여백
LABEL_W = 110
TABLE_W = W - 2 * M

c = canvas.Canvas(out, pagesize=A4)
c.setTitle('2026 외국인 유학생 학업장려장학금 신청서 (시연용)')
c.setAuthor('Cain 시연용')
c.setSubject('시연용 양식 - 실제 학교 양식이 아님')

# 제목
c.setFont(FONT_B, 17)
c.drawCentredString(W / 2, H - 70, '2026 외국인 유학생 학업장려장학금 신청서 (시연용)')
c.setFont(FONT, 8.5)
c.setFillGray(0.4)
c.drawCentredString(W / 2, H - 88, '※ 앱 시연을 위해 만든 양식이며 실제 학교 양식이 아닙니다.')
c.setFillGray(0)

form = c.acroForm
y = H - 115

def section(title):
    global y
    y -= 8
    c.setFont(FONT_B, 11)
    c.drawString(M, y - 12, title)
    y -= 20

def row(key, label, height=26, multiline=False):
    """표 한 줄: 왼쪽 라벨 칸(회색) + 오른쪽 입력 칸(AcroForm 필드 이름 = 칸 키)"""
    global y
    top = y
    c.setFillGray(0.93)
    c.rect(M, top - height, LABEL_W, height, stroke=0, fill=1)
    c.setFillGray(0)
    c.setLineWidth(0.8)
    c.rect(M, top - height, TABLE_W, height, stroke=1, fill=0)
    c.line(M + LABEL_W, top, M + LABEL_W, top - height)
    c.setFont(FONT, 10)
    c.drawString(M + 8, top - height / 2 - 3.5, label)
    form.textfield(
        name=key,
        tooltip=label,
        x=M + LABEL_W + 3,
        y=top - height + 3,
        width=TABLE_W - LABEL_W - 6,
        height=height - 6,
        borderWidth=0,
        fillColor=None,
        borderColor=None,
        fontName='Helvetica',
        fontSize=10,
        fieldFlags='multiline' if multiline else '',
        value='',
    )
    y = top - height

section('1. 인적 사항')
for key, label in [('name', '이름'), ('studentId', '학번'), ('department', '학과'),
                   ('grade', '학년'), ('phone', '연락처'), ('email', '이메일')]:
    row(key, label)

section('2. 신청 정보')
row('eligibility', '신청 대상', height=34, multiline=True)
row('documents', '준비 서류', height=34, multiline=True)
row('deadline', '마감')
row('submitMethod', '제출 방법')

section('3. 신청 사유')
row('reason', '신청 사유', height=150, multiline=True)

# 서명란
y -= 30
c.setFont(FONT, 10)
c.drawCentredString(W / 2, y, '위와 같이 장학금을 신청합니다.')
y -= 30
c.drawCentredString(W / 2, y, '2026년      월      일')
y -= 40
sig_w, sig_h = 150, 30
sig_x = W - M - sig_w
c.drawRightString(sig_x - 10, y + 10, '신청인 서명')
c.setLineWidth(0.8)
c.rect(sig_x, y, sig_w, sig_h, stroke=1, fill=0)
form.textfield(name='signature', tooltip='신청인 서명', x=sig_x + 3, y=y + 3, width=sig_w - 6, height=sig_h - 6,
               borderWidth=0, fillColor=None, borderColor=None, fontName='Helvetica', fontSize=12, value='')

c.showPage()
c.save()
print('written', out)
