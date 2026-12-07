#!/usr/bin/env bash
# [강의 밖] [자체 테스트 전용] 실제 폰 두 대 자동 시연 (Git Bash, cain 폴더에서)
#   bash tool/selftest/run_selftest.sh build [staff|student]  ← 역할을 주면 그 APK만. 없으면 담당자 APK 빌드 → 복사·설치 → 학생 APK 빌드 → 복사·설치 (한 번에 하나씩)
#   bash tool/selftest/run_selftest.sh run     ← 담당자 앱 시작 → 대기 화면 확인 → 학생 앱 시작 → 끝날 때까지 캡처·로그 수집
# 결과: selftest_runs/<시각>/ (git 제외): staff.log·student.log(logcat flutter), <장면>.png(adb screencap)
# 에뮬레이터는 쓰지 않는다. 두 APK를 같은 build 폴더에서 동시에 만들지 않는다 (이전에 APK가 깨짐)
set -u
ADB="${LOCALAPPDATA//\\//}/Android/Sdk/platform-tools/adb.exe"
STAFF=R5CT22109EX
STUDENT=R5CT221071T
PKG=com.example.cain
DEFINES="--dart-define-from-file=env.json --dart-define=CAIN_SCRIPT=true --dart-define=CAIN_MIC=file"
RUN="${SELFTEST_RUN:-selftest_runs/$(date +%Y%m%d_%H%M%S)}"
mkdir -p "$RUN"

build_one() { # $1 기기 $2 역할 $3 테스트 파일 $4 추가 define
  echo "== 빌드: $2 ($3)"
  flutter build apk --debug -t "$3" $DEFINES $4 || exit 1
  cp build/app/outputs/flutter-apk/app-debug.apk "$RUN/$2.apk"
  echo "== 설치: $2 → $1"
  "$ADB" -s "$1" install -r "$RUN/$2.apk" || exit 1
  "$ADB" -s "$1" shell pm grant $PKG android.permission.RECORD_AUDIO   # 마이크 권한 창이 뜨지 않게 미리 허용
}

watch_phone() { # $1 기기 $2 역할: logcat 저장 + SHOT 표시마다 화면 캡처
  "$ADB" -s "$1" logcat -c
  "$ADB" -s "$1" logcat -v time -s flutter:I > "$RUN/$2.log" 2>/dev/null &
  (tail -n +1 -F "$RUN/$2.log" 2>/dev/null | while IFS= read -r line; do
    case "$line" in
      *"[SELFTEST] SHOT "*)
        name="${line##*\[SELFTEST\] SHOT }"; name="${name%%[[:space:]]*}"
        "$ADB" -s "$1" exec-out screencap -p > "$RUN/$name.png";;
    esac
  done) >/dev/null 2>&1 &
}

wait_for() { # $1 로그 파일 $2 글자 $3 초
  for _ in $(seq 1 "$3"); do grep -q "$2" "$1" 2>/dev/null && return 0; sleep 1; done
  return 1
}

case "${1:-run}" in
  build)
    [ "${2:-all}" != student ] && build_one "$STAFF" staff integration_test/staff_selftest_test.dart "--dart-define=CAIN_ROLE=staff"
    [ "${2:-all}" != staff ] && build_one "$STUDENT" student integration_test/student_selftest_test.dart ""
    echo "빌드·설치 완료: $RUN";;
  run)
    for d in $STAFF $STUDENT; do
      "$ADB" -s "$d" shell svc power stayon usb       # 시험 중 화면 꺼짐 방지 (끝나면 되돌림)
      "$ADB" -s "$d" shell input keyevent KEYCODE_WAKEUP  # 잠금 화면이면 앱이 안 보인다: 깨우고
      "$ADB" -s "$d" shell wm dismiss-keyguard          # 밀어서 잠금 해제 (보안 잠금 없음)
      "$ADB" -s "$d" shell input keyevent KEYCODE_WAKEUP
      "$ADB" -s "$d" shell am force-stop $PKG
    done
    watch_phone "$STAFF" staff
    watch_phone "$STUDENT" student
    "$ADB" -s "$STAFF" shell am start -n $PKG/.MainActivity >/dev/null
    wait_for "$RUN/staff.log" "STAFF_WAITING" 90 || echo "담당자 대기 화면 확인 실패"
    "$ADB" -s "$STUDENT" shell am start -n $PKG/.MainActivity >/dev/null
    # 끝: 양쪽 DONE 또는 테스트 결과 줄. 두 폰 로그가 5분 동안 한 줄도 늘지 않으면 시간 초과 → 두 폰 캡처 + 마지막 로그
    last=0; still=0
    for _ in $(seq 1 1800); do
      s=0
      grep -qE "DONE staff|tests passed|Some tests failed" "$RUN/staff.log" && s=$((s+1))
      grep -qE "DONE student|tests passed|Some tests failed" "$RUN/student.log" && s=$((s+1))
      [ $s -eq 2 ] && break
      now=$(cat "$RUN/staff.log" "$RUN/student.log" | wc -l)
      if [ "$now" -eq "$last" ]; then still=$((still+1)); else still=0; last=$now; fi
      if [ $still -ge 300 ]; then
        echo "시간 초과: 5분 동안 진행 없음" | tee "$RUN/TIMEOUT.txt"
        "$ADB" -s "$STAFF" exec-out screencap -p > "$RUN/timeout_staff.png"
        "$ADB" -s "$STUDENT" exec-out screencap -p > "$RUN/timeout_student.png"
        { echo "== staff"; tail -n 30 "$RUN/staff.log"; echo "== student"; tail -n 30 "$RUN/student.log"; } >> "$RUN/TIMEOUT.txt"
        break
      fi
      sleep 1
    done
    sleep 3
    for d in $STAFF $STUDENT; do "$ADB" -s "$d" shell svc power stayon false; done
    kill $(jobs -p) 2>/dev/null
    # 남은 logcat·tail 정리 (Git Bash: 백그라운드 파이프의 자식이 남을 수 있다)
    ps -ef | grep -E "tail -n .1 -F|logcat -v time" | grep -v grep | awk '{print $2}' | xargs -r kill 2>/dev/null
    echo "끝: $RUN"; ls "$RUN" | grep -c png;;
esac
