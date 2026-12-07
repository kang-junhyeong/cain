# AGENTS.md (Codex 등 AI 코딩 에이전트용)

이 저장소에서 작업하는 AI 에이전트는 **작업을 시작하기 전에 아래 파일을 먼저 읽는다.**

1. `CLAUDE.md` — 팀 작업 규칙 (Claude Code용이지만 모든 에이전트에 똑같이 적용)

## 꼭 지킬 규칙 (요약, 전체는 CLAUDE.md)

- 앱 범위는 시연 시나리오(`기획/시연_체크리스트.md`)뿐이다. 시연에 쓰지 않는 코드·화면·패키지는 넣지 않는다.
- Flutter 앱은 `cain/`. 실행은 `cain` 폴더에서 `flutter run --dart-define-from-file=env.json` (담당자 폰은 `--dart-define=CAIN_ROLE=staff` 추가).
- `cain/env.json`, `cain/lib/config/firebase_config.dart`, API 키는 커밋하지 않는다.
- 커밋 메시지는 한국어 `feat:`/`fix:`/`refactor:`/`docs:`. 커밋 전 `flutter analyze` 오류 0, 구조·기능 변경 뒤 `flutter build apk --debug` 성공.
- push 전 `git pull --rebase origin main`. 충돌이 나면 추측해서 풀지 말고 멈추고 보고한다. force push·히스토리 수정 금지.
- 강의 밖 코드는 `[강의 밖]`, 시연 때문에 고정한 값은 `[시연 고정]`으로 주석·커밋에 표시한다.
