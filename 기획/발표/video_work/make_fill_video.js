// 시연 영상 뒷부분: "양식 내려받기"로 끝나는 녹화(video_down.mp4) 뒤에
// Cain이 내려받은 교내 장학금 신청서 칸을 하나씩 채우는 장면을 이어 붙인다. [강의 밖]
//
// 순서
//  1. 앱 코드(FormFillService)로 학교 양식을 채운다: cain/test/form_fill_test.dart (CAIN_FILL_OUT)
//  2. 채운 PDF를 녹화 속 PDF 뷰어와 같은 배율로 PNG로 바꾼다: render_pdf.py (pymupdf 필요)
//  3. 녹화 마지막 화면(빈 양식이 열린 뷰어)을 배경으로, 칸 영역만 채운 PNG에서 잘라 차례로 나타나게 한다
//  4. 위쪽 진행 카드·아래쪽 출처 카드는 HTML을 Edge로 찍은 투명 PNG
//  5. 원본 녹화 + 이어 붙인 장면 → out/Cain_시연영상_전체.mp4
//
// 실행: node make_fill_video.js   (기획/video_work 폴더에서)
// 환경 변수(선택): SRC_VIDEO(원본 녹화), OUT(출력 폴더), FFMPEG, PYMUPDF_PATH(pymupdf를 --target으로 설치한 폴더)
// 녹화를 새로 찍어 뷰어 속 양식 위치가 바뀌면 PAGE_X·PAGE_Y·SCALE을 다시 잰다.
const fs = require('fs');
const path = require('path');
const { execFileSync, execSync } = require('child_process');

const HERE = __dirname;
const APP = path.resolve(HERE, '../../cain');
const SRC_VIDEO = process.env.SRC_VIDEO || path.resolve(HERE, '../video_down.mp4');
const OUT = process.env.OUT || path.join(HERE, 'out');
const WORK = path.join(OUT, 'fill_work');
const FF = process.env.FFMPEG || (() => {
  const p = 'C:/Users/USER/AppData/Local/Microsoft/WinGet/Packages/Gyan.FFmpeg_Microsoft.Winget.Source_8wekyb3d8bbwe/ffmpeg-9.0.2-full_build/bin/ffmpeg.exe';
  return fs.existsSync(p) ? p : 'ffmpeg';
})();
const EDGE = fs.existsSync('C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe')
  ? 'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe'
  : 'C:/Program Files/Microsoft/Edge/Application/msedge.exe';

// ===== 녹화 속 PDF 뷰어에서 양식(1쪽)이 놓인 자리 (video_down.mp4 마지막 화면 기준, 864x1920) =====
const PAGE_X = 16;   // 양식 왼쪽 끝 px
const PAGE_Y = 405;  // 양식 위쪽 끝 px
const SCALE = 1.4;   // PDF 1pt → 화면 px
const FPS = 30;

// ===== 장면 시간표 (초) =====
const HOLD_START = 0.8; // 녹화 마지막 화면을 그대로 보여 주는 시간
const FIRST = 1.6;      // 첫 칸 시작
const STEP = 1.3;       // 칸 하나에 쓰는 시간 (신청 사유는 dur로 따로)
const HOLD_END = 3.5;   // 다 채운 뒤 보여 주는 시간

const map = JSON.parse(fs.readFileSync(path.join(APP, 'assets/forms/form_map.json'), 'utf8'));
function pick(key, nth = 0) {
  const found = map.fields.filter((f) => f.key === key);
  if (!found[nth]) throw new Error(`form_map.json에 ${key}[${nth}] 없음`);
  return found[nth];
}
const all = (key) => map.fields.filter((f) => f.key === key);

// 채우는 순서와 화면 문구. cropH: 밑줄이 칸 안에 있는 줄(학년도·날짜·신청자)은 밑줄 위까지만 잘라 쓴다(pt)
const GROUPS = [
  { ko: '학부/과', en: 'Department', src: 'Profile', items: [pick('department')] },
  { ko: '학번', en: 'Student ID', src: 'Profile', items: [pick('studentId')] },
  { ko: '성명', en: 'Name', src: 'Profile', items: [pick('name', 0)] },
  { ko: '신청 사유', en: 'Reason', src: 'Your words → Korean (AI)', items: [pick('reason')], dur: 2.6, lines: true },
  { ko: '연락처', en: 'Phone', src: 'Profile', items: all('phone') },
  { ko: '학년도 · 학기', en: 'Year · Semester', src: 'Scholarship', items: [pick('applyYear'), pick('applySemester')], cropH: 12.2 },
  { ko: '신청일', en: 'Date', src: 'Today', items: all('today'), cropH: 12.2 },
  { ko: '신청자', en: 'Applicant', src: 'Profile', items: [pick('name', 1)], cropH: 12.2 },
];

let t = FIRST;
for (const g of GROUPS) {
  g.start = t;
  g.dur = g.dur || STEP;
  t += g.dur;
}
const DONE = t;
const TOTAL = +(DONE + HOLD_END).toFixed(2);

function run(file, args, opts = {}) {
  execFileSync(file, args, { stdio: 'inherit', ...opts });
}
const px = (pt) => Math.round(pt * SCALE);

fs.mkdirSync(WORK, { recursive: true });

// 1. 앱 코드로 학교 양식 채우기 → WORK/filled.pdf
console.log('1/5 FormFillService로 양식 채우기');
execSync(`flutter test --no-pub test/form_fill_test.dart --dart-define=CAIN_FILL_OUT="${WORK}"`, { cwd: APP, stdio: 'inherit' });

// 2. 채운 PDF → PNG (뷰어와 같은 배율)
console.log('2/5 PDF → PNG');
run('py', ['-I', path.join(HERE, 'render_pdf.py'), process.env.PYMUPDF_PATH || '-',
  path.join(WORK, 'filled.pdf'), path.join(WORK, 'filled.png'), String(SCALE)]);

// 3. 녹화 마지막 화면
console.log('3/5 녹화 마지막 화면');
run(FF, ['-y', '-v', 'error', '-sseof', '-1', '-i', SRC_VIDEO, '-update', '1', path.join(WORK, 'last.png')]);
const head = fs.readFileSync(path.join(WORK, 'last.png'));
const W = head.readUInt32BE(16);
const H = head.readUInt32BE(20);

// 4. 카드 PNG (투명 배경, 화면 전체 크기)
console.log('4/5 안내 카드');
const CSS = `
* { margin:0; padding:0; box-sizing:border-box; }
html, body { width:${W}px; height:${H}px; background:transparent; overflow:hidden;
  font-family:'Noto Sans KR','Malgun Gothic',sans-serif; color:#1A1A2E; word-break:keep-all; }
.card { position:absolute; left:24px; right:24px; background:#fff; border-radius:28px;
  box-shadow:0 8px 28px rgba(21,101,192,.22); padding:26px 32px; }
.top { top:192px; height:200px; }
.brand { display:flex; align-items:center; gap:14px; font-size:26px; color:#6B7280; }
.logo { width:48px; height:48px; border-radius:14px; background:#1565C0; color:#fff; font-weight:800;
  font-size:28px; display:flex; align-items:center; justify-content:center; }
.brand b { color:#1565C0; font-size:30px; font-weight:800; }
.title { font-size:34px; font-weight:700; margin-top:14px; }
.bar { position:relative; height:12px; border-radius:6px; background:#E5E7EB; margin-top:22px; }
.bar i { position:absolute; left:0; top:0; bottom:0; border-radius:6px; background:#1976D2; }
.count { position:absolute; right:32px; top:30px; font-size:26px; color:#1565C0; font-weight:700; }
.bottom { top:1606px; height:184px; display:flex; flex-direction:column; justify-content:center; }
.field { font-size:40px; font-weight:800; }
.field span { color:#6B7280; font-weight:500; font-size:30px; margin-left:12px; }
.src { margin-top:14px; font-size:28px; color:#6B7280; }
.chip { display:inline-block; background:#FFF3E0; color:#E65100; font-weight:700; border-radius:20px;
  padding:4px 18px; margin-left:8px; }
.hl { position:absolute; border:4px solid #1976D2; border-radius:8px; background:rgba(25,118,210,.10); }
.done .field { color:#16A34A; }
`;
function shot(name, body) {
  const html = path.join(WORK, `${name}.html`);
  const png = path.join(WORK, `${name}.png`);
  fs.writeFileSync(html, `<!doctype html><html><head><meta charset="utf-8"><style>${CSS}</style></head><body>${body}</body></html>`);
  execFileSync(EDGE, ['--headless=new', '--disable-gpu', '--hide-scrollbars', `--window-size=${W},${H}`,
    '--default-background-color=00000000', `--screenshot=${png}`, 'file:///' + html.replace(/\\/g, '/')], { stdio: 'ignore' });
  return png;
}
function topCard(k, title) {
  const n = GROUPS.length;
  return `<div class="card top"><div class="brand"><div class="logo">C</div><b>Cain</b> Filling in the application (AI at work)</div>
    <div class="count">${k} / ${n}</div><div class="title">${title}</div>
    <div class="bar"><i style="width:${(100 * k) / n}%"></i></div></div>`;
}
const pngs = [];
pngs.push({ png: shot('top0', topCard(0, 'Downloaded form · 교내장학금신청서.pdf')), from: HOLD_START, to: GROUPS[0].start, fadeIn: true });
GROUPS.forEach((g, i) => {
  const boxes = g.items.map((f) => {
    const [x, y, w, h] = f.rect;
    return `<div class="hl" style="left:${PAGE_X + px(x) - 6}px;top:${PAGE_Y + px(y) - 4}px;width:${px(w) + 12}px;height:${px(g.cropH || h) + 8}px"></div>`;
  }).join('');
  pngs.push({ png: shot(`top${i + 1}`, topCard(i + 1, 'Filling in the downloaded form')), from: g.start, to: i + 1 < GROUPS.length ? GROUPS[i + 1].start : DONE });
  pngs.push({
    png: shot(`field${i}`, `${boxes}<div class="card bottom"><div class="field">${g.ko}<span>${g.en}</span></div>
      <div class="src">from <span class="chip">${g.src}</span></div></div>`),
    from: g.start, to: g.start + g.dur, fadeIn: true, fadeOut: true,
  });
});
pngs.push({ png: shot('topdone', topCard(GROUPS.length, 'Application ready · 교내 장학금 신청서')), from: DONE, to: TOTAL });
pngs.push({
  png: shot('done', `<div class="card bottom done"><div class="field">✓ Ready to review<span>작성 완료</span></div>
    <div class="src">Check each field, then sign and submit.<br>지도교수 추천·서명은 학생이 직접 받습니다</div></div>`),
  from: DONE, to: TOTAL, fadeIn: true,
});

// 5. 합성: 배경(last.png) 위에 칸 조각을 차례로 페이드 인 + 카드
console.log(`5/5 합성 (이어 붙이는 장면 ${TOTAL}초)`);
const inputs = ['-loop', '1', '-framerate', String(FPS), '-t', String(TOTAL), '-i', path.join(WORK, 'last.png'),
  '-loop', '1', '-framerate', String(FPS), '-t', String(TOTAL), '-i', path.join(WORK, 'filled.png')];
pngs.forEach((p) => inputs.push('-loop', '1', '-framerate', String(FPS), '-t', String(TOTAL), '-i', p.png));

const crops = [];
GROUPS.forEach((g) => {
  g.items.forEach((f, j) => {
    const [x, y, w, h] = f.rect;
    const hh = g.cropH || h;
    if (g.lines) {
      // 여러 줄 칸: 한 줄(약 14.6pt)씩 차례로
      const lineH = 14.6;
      const n = Math.ceil(hh / lineH);
      for (let k = 0; k < n; k++) {
        const y0 = y + k * lineH;
        const y1 = Math.min(y + hh, y0 + lineH);
        crops.push({ x: px(x), y: px(y0), w: px(w), h: Math.max(1, px(y1) - px(y0)), at: g.start + 0.35 + k * 0.55 });
      }
    } else {
      crops.push({ x: px(x), y: px(y), w: px(w), h: px(hh), at: g.start + 0.35 + j * 0.2 });
    }
  });
});

const f = [];
f.push(`[0:v]fps=${FPS},format=rgba[b0]`);
f.push(`[1:v]format=rgba,split=${crops.length}${crops.map((_, i) => `[s${i}]`).join('')}`);
let cur = 'b0';
crops.forEach((c, i) => {
  f.push(`[s${i}]crop=${c.w}:${c.h}:${c.x}:${c.y},fade=t=in:st=${c.at.toFixed(2)}:d=0.35:alpha=1[c${i}]`);
  f.push(`[${cur}][c${i}]overlay=${PAGE_X + c.x}:${PAGE_Y + c.y}[o${i}]`);
  cur = `o${i}`;
});
pngs.forEach((p, i) => {
  const idx = i + 2;
  let chain = `[${idx}:v]format=rgba`;
  if (p.fadeIn) chain += `,fade=t=in:st=${p.from.toFixed(2)}:d=0.25:alpha=1`;
  if (p.fadeOut) chain += `,fade=t=out:st=${(p.to - 0.25).toFixed(2)}:d=0.25:alpha=1`;
  f.push(`${chain}[p${i}]`);
  f.push(`[${cur}][p${i}]overlay=0:0:enable='between(t,${p.from.toFixed(2)},${(p.to - 0.001).toFixed(3)})'[q${i}]`);
  cur = `q${i}`;
});
f.push(`[${cur}]format=yuv420p[v]`);
const filterFile = path.join(WORK, 'filter.txt');
fs.writeFileSync(filterFile, f.join(';\n'));

const part = path.join(OUT, 'fill_part.mp4');
run(FF, ['-y', '-v', 'error', ...inputs, '-f', 'lavfi', '-t', String(TOTAL), '-i', 'anullsrc=r=44100:cl=stereo',
  '-/filter_complex', filterFile, '-map', '[v]', '-map', `${pngs.length + 2}:a`,
  '-c:v', 'libx264', '-crf', '18', '-preset', 'medium', '-r', String(FPS), '-c:a', 'aac', '-shortest', part]);

// 원본 녹화 + 이어 붙인 장면
const full = path.join(OUT, 'Cain_시연영상_전체.mp4');
run(FF, ['-y', '-v', 'error', '-i', SRC_VIDEO, '-i', part, '-filter_complex',
  `[0:v]scale=${W}:${H},setsar=1,fps=${FPS},format=yuv420p[v0];[1:v]setsar=1,fps=${FPS},format=yuv420p[v1];` +
  '[0:a]aresample=44100,aformat=channel_layouts=stereo[a0];[1:a]aresample=44100,aformat=channel_layouts=stereo[a1];' +
  '[v0][a0][v1][a1]concat=n=2:v=1:a=1[v][a]',
  '-map', '[v]', '-map', '[a]', '-c:v', 'libx264', '-crf', '18', '-preset', 'medium', '-c:a', 'aac', full]);
console.log(`완료\n  이어 붙인 장면: ${part}\n  전체 영상: ${full}`);
