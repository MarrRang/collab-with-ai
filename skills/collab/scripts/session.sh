#!/usr/bin/env bash
# session.sh — collab 세션 상태(.collab/session.json) CRUD 헬퍼
#
# 사용:
#   session.sh init <json>          # 새 session.json 생성 (json은 stdin 또는 인자)
#   session.sh exists               # 활성 세션 존재 여부 (exit 0 = 있음)
#   session.sh get <jq_expr>        # session.json에서 jq 표현식 평가
#   session.sh set <jq_expr>        # session.json을 jq 표현식으로 변환 (in-place)
#   session.sh task-done <task_id>  # 특정 태스크 status를 "done"으로
#   session.sh remove               # session.json 삭제 (모드 종료)
#   session.sh ensure-gitignore     # .collab/.gitignore 보장

set -euo pipefail

SESSION_DIR=".collab"
SESSION_FILE="$SESSION_DIR/session.json"
GITIGNORE_FILE="$SESSION_DIR/.gitignore"

cmd="${1:-}"
[ -n "$cmd" ] || { echo "Usage: $0 <init|exists|get|set|task-done|remove|ensure-gitignore> [args]" >&2; exit 1; }
shift

case "$cmd" in

init)
    mkdir -p "$SESSION_DIR"
    if [ -n "${1:-}" ]; then
        echo "$1" > "$SESSION_FILE"
    else
        cat > "$SESSION_FILE"
    fi
    # 형식 검증
    jq empty "$SESSION_FILE" || { echo "❌ 유효하지 않은 JSON" >&2; exit 1; }
    ;;

exists)
    [ -f "$SESSION_FILE" ]
    ;;

get)
    [ -f "$SESSION_FILE" ] || { echo "❌ 세션 없음" >&2; exit 1; }
    jq -r "${1:-.}" "$SESSION_FILE"
    ;;

set)
    [ -f "$SESSION_FILE" ] || { echo "❌ 세션 없음" >&2; exit 1; }
    [ -n "${1:-}" ] || { echo "❌ jq 표현식 필요" >&2; exit 1; }
    TMP=$(mktemp)
    jq "$1" "$SESSION_FILE" > "$TMP"
    mv "$TMP" "$SESSION_FILE"
    ;;

task-done)
    [ -f "$SESSION_FILE" ] || { echo "❌ 세션 없음" >&2; exit 1; }
    TASK_ID="${1:-}"
    [ -n "$TASK_ID" ] || { echo "❌ task_id 필요" >&2; exit 1; }
    TMP=$(mktemp)
    jq --arg id "$TASK_ID" '
        .tasks |= map(if .id == $id then .status = "done" else . end)
    ' "$SESSION_FILE" > "$TMP"
    mv "$TMP" "$SESSION_FILE"
    ;;

remove)
    rm -f "$SESSION_FILE"
    ;;

ensure-gitignore)
    mkdir -p "$SESSION_DIR"
    if ! grep -q "^session.json$" "$GITIGNORE_FILE" 2>/dev/null; then
        cat >> "$GITIGNORE_FILE" <<'EOF'
# collab-with-ai 로컬 전용 파일 (커밋 금지)
session.json
EOF
    fi
    ;;

*)
    echo "❌ 알 수 없는 명령: $cmd" >&2
    exit 1
    ;;
esac
