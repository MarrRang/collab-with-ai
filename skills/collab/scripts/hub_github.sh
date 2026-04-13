#!/usr/bin/env bash
# hub_github.sh — GitHub Issue Hub 어댑터
#
# gh CLI를 통해 collab 세션의 coordination hub인 GitHub Issue를 조작한다.
#
# 사용:
#   hub_github.sh create <repo> <title> <body_file>            # Issue 생성, 번호 출력
#   hub_github.sh view <repo> <issue_number>                   # Issue body 출력
#   hub_github.sh comments <repo> <issue_number>               # 코멘트 목록 출력 (json)
#   hub_github.sh comment <repo> <issue_number> <body_file>    # 코멘트 추가
#   hub_github.sh edit-body <repo> <issue_number> <body_file>  # Issue body 갱신
#   hub_github.sh check-task <repo> <issue_number> <task_title>  # 체크박스 체크 (✅로)
#   hub_github.sh close <repo> <issue_number> [comment_file]   # Issue close (선택적 종료 코멘트)
#
# 모든 명령은 gh CLI 인증이 필요하다.

set -euo pipefail

cmd="${1:-}"
[ -n "$cmd" ] || { echo "Usage: $0 <create|view|comments|comment|edit-body|check-task|close> [args]" >&2; exit 1; }
shift

require_args() {
    local n="$1"; shift
    [ "$#" -ge "$n" ] || { echo "❌ 인자가 부족합니다 (필요: $n개)" >&2; exit 1; }
}

case "$cmd" in

create)
    require_args 3 "$@"
    REPO="$1"; TITLE="$2"; BODY_FILE="$3"
    [ -f "$BODY_FILE" ] || { echo "❌ body 파일 없음: $BODY_FILE" >&2; exit 1; }
    URL=$(gh issue create --repo "$REPO" --title "$TITLE" --body-file "$BODY_FILE" \
        --label "collab-session" 2>/dev/null \
        || gh issue create --repo "$REPO" --title "$TITLE" --body-file "$BODY_FILE")
    # URL 형식: https://github.com/owner/repo/issues/N → 마지막 숫자 추출
    echo "${URL##*/}"
    ;;

view)
    require_args 2 "$@"
    REPO="$1"; ISSUE="$2"
    gh issue view "$ISSUE" --repo "$REPO" --json body -q '.body'
    ;;

comments)
    require_args 2 "$@"
    REPO="$1"; ISSUE="$2"
    gh issue view "$ISSUE" --repo "$REPO" --json comments
    ;;

comment)
    require_args 3 "$@"
    REPO="$1"; ISSUE="$2"; BODY_FILE="$3"
    [ -f "$BODY_FILE" ] || { echo "❌ body 파일 없음: $BODY_FILE" >&2; exit 1; }
    gh issue comment "$ISSUE" --repo "$REPO" --body-file "$BODY_FILE" >/dev/null
    ;;

edit-body)
    require_args 3 "$@"
    REPO="$1"; ISSUE="$2"; BODY_FILE="$3"
    [ -f "$BODY_FILE" ] || { echo "❌ body 파일 없음: $BODY_FILE" >&2; exit 1; }
    gh issue edit "$ISSUE" --repo "$REPO" --body-file "$BODY_FILE" >/dev/null
    ;;

check-task)
    # Issue body에서 "- [ ] {task_title}"를 "- [x] {task_title}"로 변환
    require_args 3 "$@"
    REPO="$1"; ISSUE="$2"; TASK_TITLE="$3"
    BODY=$(gh issue view "$ISSUE" --repo "$REPO" --json body -q '.body')
    # python으로 안전하게 치환 (특수문자 escape 회피)
    NEW_BODY=$(python3 - "$TASK_TITLE" <<'PY'
import sys, re
title = sys.argv[1]
body = sys.stdin.read()
# - [ ] task_title  →  - [x] task_title
pattern = re.compile(r'^- \[ \] (.*' + re.escape(title) + r'.*)$', re.MULTILINE)
new = pattern.sub(r'- [x] \1', body, count=1)
sys.stdout.write(new)
PY
<<< "$BODY")
    TMP=$(mktemp)
    printf "%s" "$NEW_BODY" > "$TMP"
    gh issue edit "$ISSUE" --repo "$REPO" --body-file "$TMP" >/dev/null
    rm -f "$TMP"
    ;;

close)
    require_args 2 "$@"
    REPO="$1"; ISSUE="$2"
    if [ -n "${3:-}" ] && [ -f "$3" ]; then
        gh issue comment "$ISSUE" --repo "$REPO" --body-file "$3" >/dev/null
    fi
    gh issue close "$ISSUE" --repo "$REPO" >/dev/null
    ;;

*)
    echo "❌ 알 수 없는 명령: $cmd" >&2
    exit 1
    ;;
esac
