// 영상용 배경·자막 프레임(1920x1080 PNG)을 HTML로 만들고 Edge로 캡처한다.
// 실행: node gen_frames.js  → frames/ 에 PNG 생성 (frames/는 gitignore)
//
// 시나리오: 장학금 AI 통역 통화 → 신청서 준비
//   1부 call: 한 폰씩 번갈아(학생 / 담당자) + 오른쪽 자막. 장면마다 학생용·담당자용 이미지 2장
//   2부 form: 학생 폰 1대 + 오른쪽 자막
//     양식 찾기 장면(find): 학생 폰 + 오른쪽에 '양식 찾기 재현' 녹화(브라우저)를 넣을 빈 칸
// TODO(촬영 후): 자막 문구는 초안이다. 실제 촬영 장면에 맞게 scenes를 고치고,
//   장면을 바꾸면 build_videos.sh의 CUTS에 적는 이미지 이름도 맞춘다.
const fs = require('fs');
const path = require('path');
const { execFileSync } = require('child_process');

const EDGE = fs.existsSync('C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe')
  ? 'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe'
  : 'C:/Program Files/Microsoft/Edge/Application/msedge.exe';
const OUT = path.join(__dirname, 'frames');
fs.mkdirSync(OUT, { recursive: true });

// 폰 화면 위치(build_videos.sh의 overlay 좌표와 반드시 같게 유지)
//   (two 배치는 예전 나란히 보기용, 지금은 안 씀)
//   1대: 학생 화면 (346, 56)
// 화면 크기는 모두 476x960, 테두리(bezel)는 화면보다 16px 크다.
const css = `
* { margin:0; padding:0; box-sizing:border-box; }
html,body { width:1920px; height:1080px; overflow:hidden; }
body { font-family:'Noto Sans KR','Malgun Gothic',sans-serif; color:#fff; word-break:keep-all;
  background: radial-gradient(circle at 80% 20%, #1E88E5 0%, #1565C0 40%, #0D47A1 100%); }
.bezel { position:absolute; top:40px; width:508px; height:992px; border-radius:58px; background:#0B1220;
  box-shadow: 0 30px 80px rgba(0,0,0,.35); }
.screen { position:absolute; top:56px; width:476px; height:960px; background:#000; }
.who { position:absolute; top:1040px; width:508px; text-align:center; font-size:24px; font-weight:700; opacity:.9; }
.brand { position:absolute; top:84px; font-size:44px; font-weight:900; letter-spacing:-1px; }
.brand small { font-size:22px; font-weight:500; opacity:.75; margin-left:16px; letter-spacing:0; }
.text { position:absolute; top:330px; }
.label { display:inline-block; font-size:28px; font-weight:800; color:#0D47A1; background:#FFB74D; padding:8px 26px; border-radius:40px; }
.title { font-size:72px; font-weight:800; line-height:1.25; margin-top:30px; letter-spacing:-1.5px; }
.sub { font-size:34px; font-weight:400; line-height:1.5; margin-top:26px; opacity:.88; }
.dots { position:absolute; bottom:96px; display:flex; gap:14px; }
.dots i { width:14px; height:14px; border-radius:50%; background:rgba(255,255,255,.3); }
.dots i.on { background:#FFB74D; width:44px; border-radius:8px; }
/* 폰 2대일 때: 자막 영역이 좁아서 글자를 줄인다 */
.two .title { font-size:58px; }
.two .sub { font-size:30px; }
/* 양식 찾기 장면: 오른쪽 녹화 칸 (build_videos.sh의 BOX_* 값과 반드시 같게) */
.find .text { top:150px; }
.find .title { font-size:52px; margin-top:20px; }
.find .box { position:absolute; left:960px; top:330px; width:860px; height:484px; background:#000;
  border-radius:16px; box-shadow:0 20px 60px rgba(0,0,0,.35); }
.find .boxnote { position:absolute; left:960px; top:834px; width:860px; font-size:26px; line-height:1.45; opacity:.9; }
.find .boxnote b { color:#FFB74D; }
/* 카드 */
.card { position:absolute; inset:0; display:flex; flex-direction:column; justify-content:center; padding-left:180px; }
.card .eyebrow { font-size:34px; font-weight:800; color:#FFB74D; }
.card .big { font-size:96px; font-weight:900; line-height:1.2; margin-top:20px; letter-spacing:-2px; }
.card .csub { font-size:40px; font-weight:400; margin-top:30px; opacity:.9; }
.card .logo { font-size:160px; font-weight:900; letter-spacing:-4px; line-height:1; }
.card .note { position:absolute; left:180px; bottom:80px; font-size:24px; opacity:.7; }
`;

// 폰 배치: two = 학생·담당자 2대, one = 학생 1대
const LAYOUT = {
  two: {
    phones: [{ x: 96, who: '학생 · English' }, { x: 652, who: '담당자 · 한국어' }],
    textX: 1240, textW: 600,
  },
  one: {
    phones: [{ x: 330, who: '' }],
    textX: 960, textW: 860,
  },
  // 1부는 한 폰씩 번갈아 보여 준다: 같은 자막을 학생용·담당자용으로 하나씩 만든다
  student: {
    phones: [{ x: 330, who: '학생 · English' }],
    textX: 960, textW: 860,
  },
  staff: {
    phones: [{ x: 330, who: '담당자 · 한국어' }],
    textX: 960, textW: 860,
  },
};

function sceneHtml(s, idx, total, part, layoutName) {
  if (s.find) return findHtml(s, idx, total, part);
  const L = LAYOUT[layoutName];
  const phones = L.phones.map((p) => `<div class="bezel" style="left:${p.x}px"></div>`
    + `<div class="screen" style="left:${p.x + 16}px"></div>`
    + (p.who ? `<div class="who" style="left:${p.x}px">${p.who}</div>` : '')).join('');
  const dots = Array.from({ length: total }, (_, i) => `<i class="${i === idx ? 'on' : ''}"></i>`).join('');
  return `<div class="${layoutName}">${phones}
<div class="brand" style="left:${L.textX}px">Cain<small>${part}</small></div>
<div class="text" style="left:${L.textX}px;width:${L.textW}px"><span class="label">${s.label}</span><div class="title">${s.title}</div><div class="sub">${s.sub}</div></div>
<div class="dots" style="left:${L.textX}px">${dots}</div></div>`;
}

// 양식 찾기 장면: 앱 화면(3단계 ✅)과 함께, 오른쪽 칸에 사람이 브라우저로 공지를 열고
// 첨부파일을 내려받는 녹화를 넣는다. 실제 앱은 이 과정을 진행 표시로만 보여 주므로 '재현'이라고 밝힌다.
function findHtml(s, idx, total, part) {
  const L = LAYOUT.one;
  const p = L.phones[0];
  const dots = Array.from({ length: total }, (_, i) => `<i class="${i === idx ? 'on' : ''}"></i>`).join('');
  return `<div class="find"><div class="bezel" style="left:${p.x}px"></div><div class="screen" style="left:${p.x + 16}px"></div>
<div class="brand" style="left:${L.textX}px">Cain<small>${part}</small></div>
<div class="text" style="left:${L.textX}px;width:${L.textW}px"><span class="label">${s.label}</span><div class="title">${s.title}</div></div>
<div class="box"></div>
<div class="boxnote"><b>AI 작업 개념 재현</b> · ${s.sub}</div>
<div class="dots" style="left:${L.textX}px">${dots}</div></div>`;
}

// TODO(촬영 후): 아래 문구는 모두 초안
const intro = `<div class="card"><div class="eyebrow">SCENARIO</div><div class="big">장학금 문의부터<br>신청서까지</div><div class="csub">AI 통역 통화로 담당 부서와 직접 이야기합니다</div></div>`;

const parts = {
  call: {
    layouts: ['student', 'staff'], // call_s0_student.png, call_s0_staff.png …
    part: '1부 · AI 통역 통화',
    scenes: [
      { label: '장학금 문의', title: '공지에서<br>담당 부서를 찾고', sub: '장학금 · 담당 부서 · 연락처 출처 확인' },
      { label: '연결', title: '담당자 폰으로<br>통역 통화 연결', sub: '받기를 누르면 양쪽에 안내 음성' },
      { label: '학생 차례', title: '학생은<br>영어로 말하고', sub: '담당자 폰에는 한국어 번역 음성과 자막' },
      { label: '담당자 차례', title: '담당자는<br>한국어로 답하면', sub: '학생 폰에는 영어 번역 음성과 자막' },
      { label: '신청서 패널', title: '통화 내용이<br>신청서 칸으로', sub: '칸마다 출처(프로필 · 통화) 표시' },
    ],
  },
  form: {
    layout: 'one',
    part: '2부 · 신청서 준비',
    scenes: [
      { label: '통화 요약', title: '통화가 끝나면<br>다섯 항목으로 요약', sub: '신청 대상 · 서류 · 신청서 위치 · 제출 방법 · 마감' },
      // find: 오른쪽 칸에 브라우저 녹화가 들어가는 장면 (build_videos.sh의 formfind 구간)
      { find: true, label: '양식 찾기', title: '공지에서 양식을 찾아 내려받고', sub: '시연용 녹화입니다. 앱에서는 진행 단계로 표시됩니다' },
      { label: '신청 사유', title: '비어 있는 칸은<br>말로 채우고', sub: '한국어 정리본 + 영어 역번역으로 뜻 확인' },
      { label: '원본 양식', title: '원본 양식에 채운<br>PDF 완성', sub: '미리보기 · 수정 · 공유' },
    ],
  },
};

const outroNote = '※ 시연 버전 — 장학금 · 담당 부서 · 신청서 양식은 시연용 데이터입니다.';
const outro = `<div class="card"><div class="logo">Cain</div><div class="csub" style="font-size:52px;font-weight:700;opacity:1;margin-top:40px">한국어 전화 한 통이 어려운 유학생을 위해</div><div class="csub">AI 통역 통화 · 장학금 신청서 준비 · 한국기술교육대학교</div><div class="note">${outroNote}</div></div>`;

function render(name, body) {
  const htmlPath = path.join(OUT, `${name}.html`);
  fs.writeFileSync(htmlPath, `<!doctype html><html lang="ko"><head><meta charset="utf-8"><style>${css}</style></head><body>${body}</body></html>`);
  const png = path.join(OUT, `${name}.png`);
  execFileSync(EDGE, ['--headless=new', '--disable-gpu', '--hide-scrollbars', '--window-size=1920,1080',
    `--screenshot=${png}`, 'file:///' + htmlPath.replace(/\\/g, '/')], { stdio: 'ignore' });
  fs.unlinkSync(htmlPath);
}

// 만드는 파일: intro, call_s0.., form_s0.., outro
render('intro', intro);
for (const [key, p] of Object.entries(parts)) {
  p.scenes.forEach((s, i) => {
    if (p.layouts) {
      for (const l of p.layouts) render(`${key}_s${i}_${l}`, sceneHtml(s, i, p.scenes.length, p.part, l));
    } else {
      render(`${key}_s${i}`, sceneHtml(s, i, p.scenes.length, p.part, p.layout));
    }
  });
}
render('outro', outro);
console.log(fs.readdirSync(OUT).join('\n'));
