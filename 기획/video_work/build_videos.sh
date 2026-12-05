#!/bin/bash
# 시연 영상 합성: 장학금 AI 통역 통화 → 신청서 준비
#   시작 카드 → 1부(한 폰씩 번갈아: 학생 / 담당자) → 2부(학생 폰) → 마지막 타이틀
#   소리는 각 구간에서 보여 주는 폰의 녹화 소리(내부 소리 + 마이크)를 쓴다.
# 순서: node gen_frames.js 로 frames/ 를 만든 뒤 bash build_videos.sh
#
# 촬영: 두 폰 모두 통화 처음부터 끝까지 계속 녹화하고, 녹화 시작 직후 박수를 한 번 친다.
# TODO(촬영 후) 아래 '촬영본에 맞게 고칠 값'만 채우면 된다.
#   - 원본 녹화를 raw/ 에 넣는다 (파일 이름은 RAW_* 값)
#   - 각 녹화에서 박수 소리가 나는 초를 STUDENT_CLAP, STAFF_CLAP 에 적는다
#   - CUTS 에 "어느 폰 / 시작 / 끝 / 자막 이미지 [/ 소리를 가져올 폰]"을 순서대로 적는다
set -e
FF_DIR="/c/Users/USER/AppData/Local/Microsoft/WinGet/Packages/Gyan.FFmpeg_Microsoft.Winget.Source_8wekyb3d8bbwe/ffmpeg-9.0.2-full_build/bin"
FF="$FF_DIR/ffmpeg.exe"
cd "$(dirname "$0")"
F=frames
SRC="${SRC:-raw}"
OUT="${OUT:-../submission}"
mkdir -p "$OUT"

# ===== 촬영본에 맞게 고칠 값 (지금은 자리표시 값) =====
RAW_STUDENT=student_call.mp4   # 학생 폰(1번 폰) 녹화
RAW_STAFF=staff_call.mp4       # 담당자 폰(2번 폰) 녹화
RAW_FORM=student_form.mp4      # 학생 폰 통화 뒤 신청서 녹화 (학생 녹화 하나로 찍었으면 RAW_STUDENT와 같은 이름)

STUDENT_CLAP=0   # 학생 녹화에서 박수 친 초
STAFF_CLAP=0     # 담당자 녹화에서 박수 친 초

# 한 줄 = 한 구간: "폰 시작 끝 자막이미지 [소리폰]"
#   폰: student | staff  → 시간은 박수 기준(박수 = 0초), 구간끼리 겹치지 않게 순서대로
#       form            → 시간은 RAW_FORM 파일 기준(초)
#   자막이미지: frames/ 안 이름 (gen_frames.js가 만든 call_s0_student 등)
#   소리폰: 생략하면 화면과 같은 폰. 말하는 폰의 녹화에 목소리가 안 담겼으면 상대 폰(student|staff)을 적는다
CUTS=(
  "staff   0  10 call_s0_staff"        # 1. 담당자 대기 → 받기, 한국어 연결 안내
  "student 10 20 call_s1_student"      # 2. 학생 영어 연결 안내 + 문의 말하기
  "staff   20 30 call_s2_staff"        # 3. 담당자 폰 한국어 번역 음성 + 답변 말하기
  "student 30 40 call_s3_student"      # 4. 학생 폰 영어 번역 음성
  "form    0  15 form_s0"              # 요약 → 신청서 작성
  "form    15 30 form_s1"              # 신청 사유
  "form    30 45 form_s2"              # PDF 검토·공유
)

INTRO_LEN=2.5
OUTRO_LEN=3.5

# 상태바(위 88px)·내비게이션 바(아래 136px) 잘라내고 폰 화면 크기(476x960)로
# 1080x2400 녹화 기준. 두 폰의 해상도가 다르면 각각 고친다.
PHONE_STUDENT="fps=30,crop=1080:2176:0:88,scale=476:960,setsar=1"
PHONE_STAFF="fps=30,crop=1080:2176:0:88,scale=476:960,setsar=1"
# ===== 여기까지 =====

CARD="fps=30,format=yuv420p,setsar=1"
AUD="aresample=48000,aformat=sample_fmts=fltp:channel_layouts=stereo"

# 입력: 0 학생, 1 담당자, 2 신청서, 3 모서리, 4 시작카드, 5 마지막카드, 6·7 카드용 무음, 8~ 구간별 자막 이미지
INPUTS=(-i "$SRC/$RAW_STUDENT" -i "$SRC/$RAW_STAFF" -i "$SRC/$RAW_FORM"
  -loop 1 -i corners.png
  -loop 1 -t "$INTRO_LEN" -i "$F/intro.png"
  -loop 1 -t "$OUTRO_LEN" -i "$F/outro.png"
  -f lavfi -t "$INTRO_LEN" -i anullsrc=r=48000:cl=stereo
  -f lavfi -t "$OUTRO_LEN" -i anullsrc=r=48000:cl=stereo)
idx=8

src_index() { case $1 in student) echo 0;; staff) echo 1;; form) echo 2;; *) echo "알 수 없는 폰: $1" >&2; exit 1;; esac; }
src_clap() { case $1 in student) echo $STUDENT_CLAP;; staff) echo $STAFF_CLAP;; *) echo 0;; esac; }
src_phone() { case $1 in staff) echo "$PHONE_STAFF";; *) echo "$PHONE_STUDENT";; esac; }

FILTER="[3:v]format=rgba,split=${#CUTS[@]}$(for i in "${!CUTS[@]}"; do printf '[k%d]' $i; done);"
FILTER+="[4:v]$CARD,fade=t=in:st=0:d=0.4,fade=t=out:st=$(awk -v a=$INTRO_LEN 'BEGIN {print a-0.4}'):d=0.4[vin];[6:a]$AUD[ain];"
FILTER+="[5:v]$CARD,fade=t=in:st=0:d=0.4,fade=t=out:st=$(awk -v a=$OUTRO_LEN 'BEGIN {print a-0.4}'):d=0.4[vout];[7:a]$AUD[aout];"
CONCAT="[vin][ain]"
PREV_END=-1
TOTAL=$(awk -v a=$INTRO_LEN -v b=$OUTRO_LEN 'BEGIN {print a+b}')

for i in "${!CUTS[@]}"; do
  read -r phone start end frame audio _ <<< "${CUTS[$i]%%#*}"
  audio=${audio:-$phone}
  [ -f "$F/$frame.png" ] || { echo "자막 이미지 없음: $F/$frame.png" >&2; exit 1; }
  len=$(awk -v s="$start" -v e="$end" 'BEGIN {if (e<=s) exit 1; printf "%.3f", e-s}') \
    || { echo "$((i + 1))번째 구간: 끝($end)이 시작($start)보다 커야 한다" >&2; exit 1; }
  if [ "$phone" != form ]; then
    awk -v s="$start" -v p="$PREV_END" 'BEGIN {exit !(s>=p)}' \
      || { echo "$((i + 1))번째 구간이 앞 구간과 겹친다 (시작 $start < 앞 끝 $PREV_END)" >&2; exit 1; }
    PREV_END=$end
  fi
  vs=$(src_index "$phone"); as=$(src_index "$audio")
  vstart=$(awk -v c="$(src_clap "$phone")" -v s="$start" 'BEGIN {printf "%.3f", c+s}')
  astart=$(awk -v c="$(src_clap "$audio")" -v s="$start" 'BEGIN {printf "%.3f", c+s}')
  [ "$audio" = form ] && [ "$phone" != form ] && { echo "$((i + 1))번째 구간: 1부 구간의 소리는 student|staff 중에서" >&2; exit 1; }

  INPUTS+=(-loop 1 -t "$len" -i "$F/$frame.png")
  FILTER+="[$vs:v]trim=start=$vstart:duration=$len,setpts=PTS-STARTPTS,$(src_phone "$phone")[p$i];"
  FILTER+="[$idx:v]$CARD[b$i];[b$i][p$i]overlay=346:56:shortest=1[x$i];[x$i][k$i]overlay=346:56:shortest=1[v$i];"
  FILTER+="[$as:a]atrim=start=$astart:duration=$len,asetpts=PTS-STARTPTS,$AUD,apad=whole_dur=$len[a$i];"
  CONCAT+="[v$i][a$i]"
  TOTAL=$(awk -v t="$TOTAL" -v l="$len" 'BEGIN {print t+l}')
  idx=$((idx + 1))
done
CONCAT+="[vout][aout]"
FILTER+="${CONCAT}concat=n=$(( ${#CUTS[@]} + 2 )):v=1:a=1[v0out][a0out];[v0out]format=yuv420p[v]"

echo "구간 ${#CUTS[@]}개, 전체 약 ${TOTAL}초"
"$FF" -y -v error "${INPUTS[@]}" -filter_complex "$FILTER" \
  -map "[v]" -map "[a0out]" -c:v libx264 -preset slow -crf 20 -r 30 -c:a aac -b:a 128k -movflags +faststart \
  "$OUT/Cain_시연영상.mp4"
echo "완료: $OUT/Cain_시연영상.mp4"
