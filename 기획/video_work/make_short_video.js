// 시연 영상 짧은 편집본 (1분 30초 이내) [강의 밖]
//
// 재료
//  - ../video_down.mp4 : 학생 폰 녹화 (홈 → 장학금 문의 → 통역 통화 → 통화 요약 → 양식 찾기)
//  - ../video_2.mp4    : 학교 포털에서 공지 열기 → 첨부파일 내려받기 → 양식 열기 (video_down의 검은 화면 구간 대신)
//  - out/fill_part.mp4 : 양식 칸 채우기 장면 (make_fill_video.js가 만든 것)
//
// 하는 일
//  1. SEGS 표대로 구간을 잘라 배속하고 이어 붙인다. 대기 구간은 빨리 감고, 말소리 구간은 소리를 살린다(atempo).
//  2. 통화 요약·신청서 패널에서 비어 있던 칸(-, Empty)을 그 화면과 같은 글꼴·색으로 덮어 채운다 [시연 고정].
//  3. video_2의 상태 표시줄 시계(9:41)를 video_down과 같은 시각(8:37/8:38)으로 덮는다.
//
// 실행: node make_short_video.js          → out/Cain_시연영상_1분.mp4 (기본, 발표용)
//       LEN=90 node make_short_video.js   → out/Cain_시연영상_1분30초.mp4
// (기획/video_work 폴더에서)
const fs = require('fs');
const path = require('path');
const { execFileSync } = require('child_process');

const HERE = __dirname;
const DOWN = path.resolve(HERE, '../video_down.mp4');
const V2 = path.resolve(HERE, '../video_2.mp4');
const OUT = path.join(HERE, 'out');
const FILL = path.join(OUT, 'fill_part.mp4');
const WORK = path.join(OUT, 'short_work');
const FF = process.env.FFMPEG || (() => {
  const p = 'C:/Users/USER/AppData/Local/Microsoft/WinGet/Packages/Gyan.FFmpeg_Microsoft.Winget.Source_8wekyb3d8bbwe/ffmpeg-9.0.2-full_build/bin/ffmpeg.exe';
  return fs.existsSync(p) ? p : 'ffmpeg';
})();
const EDGE = fs.existsSync('C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe')
  ? 'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe'
  : 'C:/Program Files/Microsoft/Edge/Application/msedge.exe';
const ROBOTO = process.env.ROBOTO || 'C:/dev/flutter/bin/cache/artifacts/material_fonts/roboto-regular.ttf';
const W = 864;
const H = 1920;
const FPS = 30;

// ===== 구간표 (초, 원본 기준) =====
// sp: 배속, audio: 소리 살림(배속은 atempo), layers: 빈 칸 덮기, clock: 시계 덮기('white' 브라우저 / 'gray' 문서 뷰어)
// 소리 구간(audio: true)은 녹화의 실제 소리 크기(0.5초 단위 RMS > -35dB)로 잡은 범위다
//   안내 12.5–23 / 학생#1 30.5–39 / 담당자 한국어#2 60.5–69.5 / 번역 음성#2 77.5–89.5 / 학생#3 92.5–94
//   번역#4 114–117.5 / 학생#7 168.5–170 / 번역#8 192–195.5 / 학생#9 199.5–201 / 번역#10 211.5–212.5
const SEGS_90 = [
  { src: 'down', a: 0, b: 6, sp: 2, note: '홈 → 장학금 문의 → 통화 시작' },
  { src: 'down', a: 6, b: 12.3, sp: 6, note: '연결' },
  { src: 'down', a: 12.3, b: 16.3, sp: 1, audio: true, note: '안내 음성 앞부분' },
  { src: 'down', a: 16.3, b: 29.8, sp: 8, note: '안내 음성 나머지' },
  { src: 'down', a: 29.8, b: 39.8, sp: 1.4, audio: true, note: '학생 #1 서류 질문 (영어)' },
  { src: 'down', a: 39.8, b: 60.2, sp: 8, note: '번역 → 상대 폰 재생' },
  { src: 'down', a: 60.2, b: 63.7, sp: 1, audio: true, note: '담당자 #2 한국어로 답하는 소리' },
  { src: 'down', a: 63.7, b: 77.2, sp: 8, note: '담당자 답변 → 번역' },
  { src: 'down', a: 77.2, b: 90.0, sp: 1.5, audio: true, note: '담당자 #2 번역 음성 (제출 서류)' },
  { src: 'down', a: 90.0, b: 92.2, sp: 3, note: '' },
  { src: 'down', a: 92.2, b: 94.2, sp: 1.2, audio: true, note: '학생 #3 양식 위치 질문' },
  { src: 'down', a: 94.2, b: 113.7, sp: 10, note: '대기' },
  { src: 'down', a: 113.7, b: 118.0, sp: 1.2, audio: true, note: '담당자 #4 번역 음성 (해남 공지 첨부파일)' },
  { src: 'down', a: 118.0, b: 167.8, sp: 14, note: '#5·#6 빨리 감기' },
  { src: 'down', a: 167.8, b: 170.5, sp: 1.2, audio: true, note: '학생 #7 제출처 질문' },
  { src: 'down', a: 170.5, b: 191.7, sp: 10, note: '대기' },
  { src: 'down', a: 191.7, b: 196.0, sp: 1.2, audio: true, note: '담당자 #8 번역 음성 (학과 사무실)' },
  { src: 'down', a: 196.0, b: 199.2, sp: 4, note: '' },
  { src: 'down', a: 199.2, b: 201.5, sp: 1.2, audio: true, note: '학생 #9 감사 인사' },
  { src: 'down', a: 201.5, b: 211.3, sp: 8, note: '대기' },
  { src: 'down', a: 211.3, b: 213.2, sp: 1, audio: true, note: '담당자 #10 Thank you' },
  { src: 'down', a: 217.7, b: 221.2, sp: 1, layers: ['summary'], note: '통화 요약' },
  { src: 'down', a: 222.4, b: 226.75, sp: 2, layers: ['L1', 'L2', 'L3'], note: '양식 찾기 진행' },
  { src: 'down', a: 226.76, b: 229.3, sp: 1, layers: ['L4'], note: '양식 찾기 완료' },
  { src: 'v2', a: 2.9, b: 5.8, sp: 3, clock: 'white', note: '포털' },
  { src: 'v2', a: 10.7, b: 16.9, sp: 3, clock: 'white', note: '장학공지 목록' },
  { src: 'v2', a: 16.9, b: 19.0, sp: 1.2, clock: 'white', note: '공지 제목' },
  { src: 'v2', a: 19.0, b: 22.0, sp: 3, clock: 'white', note: '첨부파일까지 내리기' },
  { src: 'v2', a: 22.0, b: 24.8, sp: 1.5, clock: 'white', note: '내려받기' },
  { src: 'v2', a: 24.8, b: 27.6, sp: 2, note: '연결 프로그램' },
  { src: 'v2', a: 31.1, b: 32.1, sp: 1, clock: 'gray', note: '양식 열림' },
  { src: 'fill', a: 0, b: 16.8, sp: 1.5, note: '칸 채우기' },
];

// 1분 버전: 안내 음성·학생 #3·#5~#7·#9는 빨리 감고, 질문 1개와 답변 3개(서류·양식 위치·제출처)만 소리를 살린다
const SEGS_60 = [
  { src: 'down', a: 0, b: 6, sp: 3, note: '홈 → 장학금 문의 → 통화 시작' },
  { src: 'down', a: 6, b: 29.8, sp: 12, note: '연결 · 안내 음성' },
  { src: 'down', a: 29.8, b: 39.8, sp: 1.6, audio: true, note: '학생 #1 서류 질문 (영어)' },
  { src: 'down', a: 39.8, b: 60.2, sp: 12, note: '번역 → 상대 폰 재생' },
  { src: 'down', a: 60.2, b: 62.7, sp: 1, audio: true, note: '담당자 #2 한국어로 답하는 소리' },
  { src: 'down', a: 62.7, b: 77.2, sp: 10, note: '담당자 답변 → 번역' },
  { src: 'down', a: 77.2, b: 90.0, sp: 1.7, audio: true, note: '담당자 #2 번역 음성 (제출 서류)' },
  { src: 'down', a: 90.0, b: 113.7, sp: 12, note: '학생 #3 · 대기' },
  { src: 'down', a: 113.7, b: 118.0, sp: 1.3, audio: true, note: '담당자 #4 번역 음성 (해남 공지 첨부파일)' },
  { src: 'down', a: 118.0, b: 191.7, sp: 20, note: '#5~#7 빨리 감기' },
  { src: 'down', a: 191.7, b: 196.0, sp: 1.4, audio: true, note: '담당자 #8 번역 음성 (학과 사무실)' },
  { src: 'down', a: 196.0, b: 213.2, sp: 16, note: '#9·#10 · 통화 종료' },
  { src: 'down', a: 217.7, b: 220.7, sp: 1, layers: ['summary'], note: '통화 요약' },
  { src: 'down', a: 222.4, b: 226.75, sp: 3, layers: ['L1', 'L2', 'L3'], note: '양식 찾기 진행' },
  { src: 'down', a: 226.76, b: 228.8, sp: 1, layers: ['L4'], note: '양식 찾기 완료' },
  { src: 'v2', a: 2.9, b: 5.8, sp: 4, clock: 'white', note: '포털' },
  { src: 'v2', a: 10.7, b: 16.9, sp: 5, clock: 'white', note: '장학공지 목록' },
  { src: 'v2', a: 16.9, b: 19.0, sp: 1.5, clock: 'white', note: '공지 제목' },
  { src: 'v2', a: 19.0, b: 22.0, sp: 5, clock: 'white', note: '첨부파일까지 내리기' },
  { src: 'v2', a: 22.0, b: 24.8, sp: 2, clock: 'white', note: '내려받기' },
  { src: 'v2', a: 24.8, b: 27.6, sp: 3, note: '연결 프로그램' },
  { src: 'v2', a: 31.1, b: 31.9, sp: 1, clock: 'gray', note: '양식 열림' },
  { src: 'fill', a: 0, b: 16.8, sp: 1.8, note: '칸 채우기' },
];
const LEN = process.env.LEN === '90' ? '90' : '60';
const SEGS = LEN === '90' ? SEGS_90 : SEGS_60;

// ===== 빈 칸 덮기 =====
// 신청서 패널: 레이아웃마다 'Year' 줄의 세로 중심(px). 다른 줄은 Year 기준 같은 간격
// 녹화가 정지 화면에서 프레임을 건너뛰므로(가변 프레임) from/to는 실제 프레임 시각에서 잰 값
const LAYOUT = {
  L1: { from: 222.4, to: 223.75, year: 1133 },
  L2: { from: 223.75, to: 225.22, year: 1237 },
  L3: { from: 225.22, to: 226.75, year: 1273 },
  L4: { from: 226.76, to: 229.3, year: 1399 },
};
const ROW = { name: -216, year: 0, eligibility: 217, documents: 291, deadline: 403, submitMethod: 477 };
const PANEL_BOTTOM = 1812; // 이 아래는 내비게이션 바
// 담당자 발화 시각(통화 타이머)은 녹화 속 해당 말풍선 시각
const PANEL_VALUES = [
  { row: 'year', value: '2학년', src: '' }, // 출처 '👤 Profile'은 같은 화면 Name 줄에서 복사
  { row: 'eligibility', value: '외국인 유학생', src: '💬 Call 01:04' },
  { row: 'documents', value: '신청서, 추천서,<br>활동 증빙, 팀원 확인서', src: '💬 Call 01:04' },
  { row: 'deadline', value: '12/11 17:00', src: '💬 Call 02:21' },
  { row: 'submitMethod', value: '학부·과 사무실', src: '💬 Call 02:59' },
];
// 통화 요약: '-'였던 두 칸
const SUMMARY_VALUES = [
  { y: 356, value: 'Enrolled international students' },
  { y: 1013, value: 'Dec 11, 17:00' },
];

const CSS = `
@font-face { font-family:'RobotoApp'; src:url('file:///${ROBOTO}'); }
* { margin:0; padding:0; box-sizing:border-box; }
html, body { width:${W}px; height:${H}px; background:transparent; overflow:hidden;
  font-family:'RobotoApp','Noto Sans KR',sans-serif; color:#1A1A2E; }
.p { position:absolute; background:#fff; }
.v { position:absolute; left:281px; font-size:31px; line-height:44px; white-space:nowrap; }
.s { position:absolute; right:75px; font-size:26.4px; line-height:44px; color:#6B7280;
  font-family:'RobotoApp','Segoe UI Emoji',sans-serif; }
.sv { position:absolute; left:84px; font-size:36px; line-height:54px; white-space:nowrap; }
`;

function run(args) {
  execFileSync(FF, ['-y', '-v', 'error', ...args], { stdio: 'inherit' });
}
function shot(name, body) {
  const html = path.join(WORK, `${name}.html`);
  const png = path.join(WORK, `${name}.png`);
  fs.writeFileSync(html, `<!doctype html><html><head><meta charset="utf-8"><style>${CSS}</style></head><body>${body}</body></html>`);
  execFileSync(EDGE, ['--headless=new', '--disable-gpu', '--hide-scrollbars', `--window-size=${W},${H}`,
    '--default-background-color=00000000', `--screenshot=${png}`, 'file:///' + html.replace(/\\/g, '/')], { stdio: 'ignore' });
  return png;
}

fs.mkdirSync(WORK, { recursive: true });
for (const f of [DOWN, V2, FILL]) if (!fs.existsSync(f)) throw new Error(`없음: ${f}`);

// 1. 덮기 PNG
console.log('1/4 빈 칸 덮기 이미지');
const layerPng = {};
layerPng.summary = shot('summary', SUMMARY_VALUES.map((s) =>
  `<div class="p" style="left:78px;top:${s.y - 30}px;width:720px;height:60px"></div>` +
  `<div class="sv" style="top:${s.y - 27}px">${s.value}</div>`).join(''));
for (const [key, lay] of Object.entries(LAYOUT)) {
  const body = PANEL_VALUES.map((p) => {
    const y = lay.year + ROW[p.row];
    if (y - 30 >= PANEL_BOTTOM) return '';
    const lines = (p.value.match(/<br>/g) || []).length + 1;
    const h = Math.min(30 + 44 * lines, PANEL_BOTTOM - (y - 30));
    const w = p.src ? 540 : 370; // 출처가 없는 줄(Year)은 오른쪽 Profile 자리를 덮지 않는다
    return `<div class="p" style="left:266px;top:${y - 30}px;width:${w}px;height:${h}px"></div>` +
      `<div class="v" style="top:${y - 18}px">${p.value}</div>` +
      (p.src ? `<div class="s" style="top:${y - 21}px">${p.src}</div>` : "");
  }).join('');
  layerPng[key] = shot(key, body);
}

// 2. 시계 조각: 흰 바탕(앱 화면 8:37 → 브라우저 바탕색 f6에 맞춤), 회색 바탕(문서 뷰어 8:38)
console.log('2/4 시계 조각');
const CLOCK = { x: 48, y: 22, w: 82, wGray: 165, h: 52 };
const clockWhite = path.join(WORK, 'clock_white.png');
const clockGray = path.join(WORK, 'clock_gray.png');
run(['-ss', '218', '-i', DOWN, '-frames:v', '1', '-vf',
  `crop=${CLOCK.w}:${CLOCK.h}:${CLOCK.x}:${CLOCK.y},lutrgb=r='val*246/255':g='val*246/255':b='val*246/255'`, clockWhite]);
// 회색: 시계 옆 녹화 아이콘 2개까지 (칸 채우기 장면 배경과 똑같이)
run(['-ss', '266.4', '-i', DOWN, '-frames:v', '1', '-vf', `crop=${CLOCK.wGray}:${CLOCK.h}:${CLOCK.x}:${CLOCK.y}`, clockGray]);

// 3. 구간마다 mp4 (864x1920, 30fps, AAC 44.1kHz 스테레오)
console.log('3/4 구간 자르기·배속');
const srcFile = { down: DOWN, v2: V2, fill: FILL };
const atempo = (sp) => {
  const parts = [];
  let r = sp;
  while (r > 2) { parts.push('atempo=2'); r /= 2; }
  parts.push(`atempo=${r.toFixed(4)}`);
  return parts.join(',');
};
const segFiles = [];
let total = 0;
SEGS.forEach((s, i) => {
  const dur = s.b - s.a;
  const outDur = +(dur / s.sp).toFixed(3);
  const inputs = ['-ss', String(s.a), '-t', String(dur), '-i', srcFile[s.src]];
  const f = [`[0:v]fps=${FPS},scale=${W}:${H},setsar=1,format=rgba[v0]`];
  let cur = 'v0';
  let n = 1;
  const addImage = (png) => { inputs.push('-loop', '1', '-t', String(dur), '-i', png); return n++; };
  if (s.clock) {
    const idx = addImage(s.clock === 'white' ? clockWhite : clockGray);
    f.push(`[${cur}][${idx}:v]overlay=${CLOCK.x}:${CLOCK.y}[c${i}]`);
    cur = `c${i}`;
  }
  (s.layers || []).forEach((key, k) => {
    const lay = key === 'summary' ? { from: s.a, to: s.b } : LAYOUT[key];
    const t0 = Math.max(0, lay.from - s.a).toFixed(3);
    const t1 = Math.min(dur, lay.to - s.a).toFixed(3);
    const en = `enable='between(t,${t0},${t1})'`;
    if (key !== 'summary') {
      // Year 줄: 같은 화면의 Name 줄 '👤 Profile'을 복사하고 값만 그린다
      f.push(`[${cur}]split[a${i}_${k}][b${i}_${k}]`);
      f.push(`[b${i}_${k}]crop=150:52:650:${lay.year + ROW.name - 26}[pf${i}_${k}]`);
      f.push(`[a${i}_${k}][pf${i}_${k}]overlay=650:${lay.year - 26}:${en}[y${i}_${k}]`);
      cur = `y${i}_${k}`;
    }
    const idx = addImage(layerPng[key]);
    f.push(`[${cur}][${idx}:v]overlay=0:0:${en}[l${i}_${k}]`);
    cur = `l${i}_${k}`;
  });
  f.push(`[${cur}]setpts=(PTS-STARTPTS)/${s.sp},fps=${FPS},format=yuv420p[v]`);
  let audioMap;
  if (s.audio) {
    const fade = Math.min(0.08, outDur / 4).toFixed(3);
    f.push(`[0:a]asetpts=PTS-STARTPTS,${atempo(s.sp)},aresample=44100,aformat=channel_layouts=stereo,` +
      `afade=t=in:d=${fade},afade=t=out:st=${(outDur - +fade).toFixed(3)}:d=${fade}[a]`);
    audioMap = '[a]';
  } else {
    inputs.push('-f', 'lavfi', '-t', String(outDur), '-i', 'anullsrc=r=44100:cl=stereo');
    audioMap = `${n}:a`;
  }
  const filterFile = path.join(WORK, `seg${i}.txt`);
  fs.writeFileSync(filterFile, f.join(';\n'));
  const out = path.join(WORK, `seg${String(i).padStart(2, '0')}.mp4`);
  run([...inputs, '-/filter_complex', filterFile, '-map', '[v]', '-map', audioMap, '-t', String(outDur),
    '-c:v', 'libx264', '-crf', '18', '-preset', 'medium', '-r', String(FPS), '-c:a', 'aac', '-ar', '44100', '-ac', '2', out]);
  segFiles.push(out);
  console.log(`  ${String(i).padStart(2)} ${s.src.padEnd(4)} ${s.a.toFixed(1)}–${s.b.toFixed(1)} ×${s.sp} → ${outDur}s  ${s.note}`);
  total += outDur;
});

// 4. 이어 붙이기
console.log(`4/4 이어 붙이기 (약 ${total.toFixed(1)}초)`);
const list = path.join(WORK, 'list.txt');
fs.writeFileSync(list, segFiles.map((f) => `file '${f.replace(/\\/g, '/')}'`).join('\n'));
const final = path.join(OUT, LEN === '90' ? 'Cain_시연영상_1분30초.mp4' : 'Cain_시연영상_1분.mp4');
run(['-f', 'concat', '-safe', '0', '-i', list, '-c:v', 'libx264', '-crf', '18', '-preset', 'medium',
  '-c:a', 'aac', '-ar', '44100', '-movflags', '+faststart', final]);
console.log(`완료: ${final}`);
