// 굿노트용 기말 대비 PDF 만들기
// 실행: node 기획/make_goodnotes_pdf.js   (저장소 루트에서, Windows + Microsoft Edge 필요)
// 결과: 기획/Cain_기말대비_굿노트.pdf
//   - 본문: 기획/기말대비_정리.html 내용 + 쪽마다 오른쪽 메모 칸
//   - 부록: 핵심 코드 5개(주석 포함, 줄 번호)를 지금 cain/lib 파일에서 그대로 읽어 붙인다
//     → 코드가 바뀌면 이 스크립트를 다시 돌리면 된다
const fs = require('fs');
const path = require('path');
const { execFileSync } = require('child_process');

const ROOT = path.resolve(__dirname, '..');
const SRC_HTML = path.join(__dirname, '기말대비_정리.html');
const TMP_HTML = path.join(__dirname, '_goodnotes_tmp.html');
const OUT_PDF = path.join(__dirname, 'Cain_기말대비_굿노트.pdf');
const EDGE = 'C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe';

const CODE_FILES = [
  ['A', 'cain/lib/main.dart', '앱 시작 · 구현 교체 · MultiProvider · 첫 화면 분기'],
  ['B', 'cain/lib/viewmodels/call_view_model.dart', '통역 통화 상태 기계 (가장 중요)'],
  ['C', 'cain/lib/services/cloud_call_service.dart', 'Firestore · 익명 로그인 · 트랜잭션'],
  ['D', 'cain/lib/repositories/api_translation_repository.dart', '번역 · 요약 · 신청 사유 프롬프트'],
  ['E', 'cain/lib/services/ai_text_service.dart', 'Gemini HTTP 호출 · 오류 종류'],
];

const esc = (t) => t.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');

// 한 줄에서 문자열 밖의 // 위치를 찾는다 (없으면 -1)
function commentStart(line) {
  let q = null;
  for (let i = 0; i < line.length; i++) {
    const c = line[i];
    if (q) {
      if (c === String.fromCharCode(92)) { i++; continue; }
      if (c === q) q = null;
      continue;
    }
    if (c === "'" || c === '"') { q = c; continue; }
    if (c === '/' && line[i + 1] === '/') return i;
  }
  return -1;
}

function codeHtml(file) {
  const lines = fs.readFileSync(path.join(ROOT, file), 'utf8').replace(/\r/g, '').split('\n');
  if (lines[lines.length - 1] === '') lines.pop();
  return lines.map((line, i) => {
    const k = commentStart(line);
    let body;
    if (k < 0) body = esc(line);
    else body = esc(line.slice(0, k)) + '<span class="cm">' + esc(line.slice(k)) + '</span>';
    return '<div class="ln"><span class="no">' + (i + 1) + '</span><span class="tx">' + (body || ' ') + '</span></div>';
  }).join('\n');
}

const EXTRA_CSS = `
<style>
  @page { size: A4; margin: 9mm 8mm 9mm 9mm; }
  html, body { -webkit-print-color-adjust: exact; print-color-adjust: exact; }
  body { margin-right: 33mm; }
  .memo { position: fixed; top: 0; bottom: 0; right: 0; width: 29mm;
          border-left: 1.2px solid #b9c7da;
          background: repeating-linear-gradient(to bottom, transparent 0, transparent 7.4mm, #e3e9f2 7.4mm, #e3e9f2 7.6mm); }
  .memo b { display: block; font-size: 7.5pt; color: #8a9bb3; letter-spacing: 2px; padding: 1mm 0 0 2mm; background: #fff; }
  .code-title { font-size: 12pt; }
  .code { font-family: Consolas, "D2Coding", monospace; font-size: 7.3pt; line-height: 1.32;
          border: 1px solid #d6dee8; border-left: 3px solid #1f4f8a; background: #fbfcfe; padding: 3px 0; }
  .ln { display: flex; page-break-inside: avoid; }
  .no { flex: 0 0 9mm; text-align: right; padding-right: 2.2mm; color: #9aa7b8; user-select: none; }
  .tx { flex: 1; white-space: pre-wrap; word-break: break-all; padding-right: 2mm; }
  .cm { color: #1b7a3a; }
  .appx-note { font-size: 8.6pt; color: #4a5668; margin: 0 0 5px; }
</style>`;

let html = fs.readFileSync(SRC_HTML, 'utf8');
html = html.replace('<title>Cain 코드 이해 · 기말 대비 정리</title>', '<title>Cain 기말 대비 (굿노트용)</title>');
html = html.replace('</head>', EXTRA_CSS + '\n</head>');
html = html.replace('<body>', '<body>\n<div class="memo"><b>MEMO</b></div>');
html = html.replace('<li>함정 · 교수님 질문 대비</li>', '<li>함정 · 교수님 질문 대비</li>\n        <li>부록 A~E: 핵심 코드 5개</li>');

const appendix = CODE_FILES.map(([letter, file, desc]) => `
<section class="page">
  <h2 class="code-title">부록 ${letter}. ${path.basename(file)} — ${desc}</h2>
  <p class="appx-note"><code>${file}</code> · 초록색 = 주석. 주석의 <code>[흐름:…]</code> 태그는 README의 흐름 표와 같은 번호다.</p>
  <div class="code">
${codeHtml(file)}
  </div>
</section>`).join('\n');
html = html.replace('</body>', appendix + '\n</body>');

fs.writeFileSync(TMP_HTML, html);
execFileSync(EDGE, ['--headless=new', '--disable-gpu', '--no-pdf-header-footer',
  '--print-to-pdf=' + OUT_PDF, 'file:///' + TMP_HTML.replace(/\\/g, '/')], { stdio: 'inherit' });
fs.unlinkSync(TMP_HTML);
console.log('완료:', OUT_PDF);
