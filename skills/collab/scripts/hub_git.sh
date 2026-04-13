#!/usr/bin/env bash
# hub_git.sh — Git Docs Hub 어댑터
#
# GitHub Issue 대신 git repo의 docs/ 디렉토리에 markdown 파일로 상태를 기록한다.
# gh CLI 불필요, 모든 git 호스팅(GitHub/GitLab/Bitbucket/사내 git)에서 동작.
#
# 디렉토리 구조 (collab session당):
#   docs/collab/{session_id}/
#     ├── STATUS.md     ← Issue body 역할 (체크박스, summary)
#     ├── EVENTS.md     ← 코멘트 누적 (append-only)
#     └── ARCHIVED      ← (close 후 생성) 종료 표시
#
# 상태 동기화: git pull / git push 기반.
#
# 사용 (hub_github.sh와 동일한 인터페이스):
#   hub_git.sh create <session_dir> <title> <body_file>            # STATUS.md 생성 + commit + push
#   hub_git.sh view <session_dir>                                  # STATUS.md 출력 (git pull 선행)
#   hub_git.sh comments <session_dir>                              # EVENTS.md 출력
#   hub_git.sh comment <session_dir> <body_file>                   # EVENTS.md에 append + commit + push
#   hub_git.sh edit-body <session_dir> <body_file>                 # STATUS.md 덮어쓰기 + commit + push
#   hub_git.sh check-task <session_dir> <task_title>               # STATUS.md 체크박스 → [x]
#   hub_git.sh close <session_dir> [comment_file]                  # ARCHIVED 생성 + 종료 코멘트
#
# 환경변수:
#   COLLAB_GIT_AUTOPULL=1   # 모든 read 명령 전에 git pull (default: 1)
#   COLLAB_GIT_AUTOPUSH=1   # 모든 write 명령 후에 git push (default: 1)

set -euo pipefail

AUTOPULL="${COLLAB_GIT_AUTOPULL:-1}"
AUTOPUSH="${COLLAB_GIT_AUTOPUSH:-1}"

cmd="${1:-}"
[ -n "$cmd" ] || { echo "Usage: $0 <create|view|comments|comment|edit-body|check-task|close> [args]" >&2; exit 1; }
shift

# ─── 헬퍼 ───
require_args() {
    local n="$1"; shift
    [ "$#" -ge "$n" ] || { echo "❌ 인자가 부족합니다 (필요: $n개)" >&2; exit 1; }
}

git_pull_if_enabled() {
    [ "$AUTOPULL" = "1" ] || return 0
    local current_branch
    current_branch=$(git rev-parse --abbrev-ref HEAD 2>/dev/null) || return 0
    git pull --ff-only --quiet origin "$current_branch" 2>/dev/null || true
}

git_commit_push() {
    local file="$1"
    local msg="$2"
    git add "$file" >/dev/null 2>&1
    if git diff --cached --quiet; then
        return 0  # 변경 없음
    fi
    git commit -m "$msg" --quiet
    if [ "$AUTOPUSH" = "1" ]; then
        local current_branch
        current_branch=$(git rev-parse --abbrev-ref HEAD)
        git push --quiet origin "$current_branch" 2>/dev/null || {
            echo "⚠️ git push 실패 — 변경은 로컬 커밋됨. 수동 push 필요." >&2
        }
    fi
}

ensure_session_dir() {
    local dir="$1"
    [ -d "$dir" ] || mkdir -p "$dir"
}

timestamp() {
    date -u +"%Y-%m-%dT%H:%M:%SZ"
}

# ─── 명령어 ───
case "$cmd" in

create)
    require_args 3 "$@"
    SESSION_DIR="$1"; TITLE="$2"; BODY_FILE="$3"
    [ -f "$BODY_FILE" ] || { echo "❌ body 파일 없음: $BODY_FILE" >&2; exit 1; }

    ensure_session_dir "$SESSION_DIR"

    # STATUS.md: title을 첫 줄에 추가
    {
        echo "# $TITLE"
        echo
        cat "$BODY_FILE"
    } > "$SESSION_DIR/STATUS.md"

    # EVENTS.md: 빈 로그 시작
    cat > "$SESSION_DIR/EVENTS.md" <<EOF
# Events Log

> 이 파일은 collab 진행 중 발생한 이벤트(태스크 완료, 참여 등)를 시간순으로 기록합니다.
> 모든 이벤트는 git commit으로 동기화됩니다.

---

## $(timestamp) — Session created
EOF

    git_commit_push "$SESSION_DIR" "collab: create session $(basename "$SESSION_DIR")"

    # session_id 출력 (= 디렉토리 이름)
    basename "$SESSION_DIR"
    ;;

view)
    require_args 1 "$@"
    SESSION_DIR="$1"
    git_pull_if_enabled
    [ -f "$SESSION_DIR/STATUS.md" ] || { echo "❌ STATUS.md 없음: $SESSION_DIR" >&2; exit 1; }
    cat "$SESSION_DIR/STATUS.md"
    ;;

comments)
    require_args 1 "$@"
    SESSION_DIR="$1"
    git_pull_if_enabled
    if [ -f "$SESSION_DIR/EVENTS.md" ]; then
        cat "$SESSION_DIR/EVENTS.md"
    else
        echo "(no events)"
    fi
    ;;

comment)
    require_args 2 "$@"
    SESSION_DIR="$1"; BODY_FILE="$2"
    [ -f "$BODY_FILE" ] || { echo "❌ body 파일 없음: $BODY_FILE" >&2; exit 1; }
    [ -f "$SESSION_DIR/EVENTS.md" ] || { echo "❌ EVENTS.md 없음: $SESSION_DIR" >&2; exit 1; }

    git_pull_if_enabled

    # EVENTS.md에 append (timestamp + 본문)
    {
        echo
        echo "---"
        echo
        echo "## $(timestamp)"
        echo
        cat "$BODY_FILE"
    } >> "$SESSION_DIR/EVENTS.md"

    git_commit_push "$SESSION_DIR/EVENTS.md" "collab: add event to $(basename "$SESSION_DIR")"
    ;;

edit-body)
    require_args 2 "$@"
    SESSION_DIR="$1"; BODY_FILE="$2"
    [ -f "$BODY_FILE" ] || { echo "❌ body 파일 없음: $BODY_FILE" >&2; exit 1; }
    [ -f "$SESSION_DIR/STATUS.md" ] || { echo "❌ STATUS.md 없음: $SESSION_DIR" >&2; exit 1; }

    git_pull_if_enabled

    # 첫 줄(# 제목)은 보존, 나머지는 새 body로 교체
    TITLE_LINE=$(head -n 1 "$SESSION_DIR/STATUS.md")
    {
        echo "$TITLE_LINE"
        echo
        cat "$BODY_FILE"
    } > "$SESSION_DIR/STATUS.md"

    git_commit_push "$SESSION_DIR/STATUS.md" "collab: update STATUS for $(basename "$SESSION_DIR")"
    ;;

check-task)
    require_args 2 "$@"
    SESSION_DIR="$1"; TASK_TITLE="$2"
    [ -f "$SESSION_DIR/STATUS.md" ] || { echo "❌ STATUS.md 없음: $SESSION_DIR" >&2; exit 1; }

    git_pull_if_enabled

    # python으로 안전하게 체크박스 갱신
    NEW_BODY=$(python3 - "$TASK_TITLE" "$SESSION_DIR/STATUS.md" <<'PY'
import sys, re
title = sys.argv[1]
path = sys.argv[2]
with open(path) as f:
    body = f.read()
pattern = re.compile(r'^- \[ \] (.*' + re.escape(title) + r'.*)$', re.MULTILINE)
new = pattern.sub(r'- [x] \1', body, count=1)
sys.stdout.write(new)
PY
)
    printf "%s" "$NEW_BODY" > "$SESSION_DIR/STATUS.md"

    git_commit_push "$SESSION_DIR/STATUS.md" "collab: check task in $(basename "$SESSION_DIR")"
    ;;

close)
    require_args 1 "$@"
    SESSION_DIR="$1"
    [ -d "$SESSION_DIR" ] || { echo "❌ session 디렉토리 없음: $SESSION_DIR" >&2; exit 1; }

    git_pull_if_enabled

    # 종료 코멘트 (있으면)
    if [ -n "${2:-}" ] && [ -f "$2" ]; then
        {
            echo
            echo "---"
            echo
            echo "## $(timestamp) — SESSION CLOSED"
            echo
            cat "$2"
        } >> "$SESSION_DIR/EVENTS.md"
    fi

    # ARCHIVED 마커 생성
    cat > "$SESSION_DIR/ARCHIVED" <<EOF
Closed at: $(timestamp)
EOF

    git add "$SESSION_DIR" >/dev/null 2>&1
    git commit -m "collab: close session $(basename "$SESSION_DIR")" --quiet
    if [ "$AUTOPUSH" = "1" ]; then
        local_branch=$(git rev-parse --abbrev-ref HEAD)
        git push --quiet origin "$local_branch" 2>/dev/null || true
    fi
    ;;

*)
    echo "❌ 알 수 없는 명령: $cmd" >&2
    exit 1
    ;;
esac
