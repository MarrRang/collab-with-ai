#!/usr/bin/env bash
# pretool_check.sh — PreToolUse hook
#
# Edit/Write/MultiEdit 도구 호출 직전에 발동.
# .collab/session.json이 활성이면:
#   1. 도구 인자에서 file_path 추출
#   2. conflict_check.sh로 다른 worker와 충돌 여부 확인
#   3. 충돌 있으면 stderr로 LLM에게 알림 (exit 0 — 차단 X, 알림만)
#   4. 충돌 없으면 auto_registered_files에 추가 (debounce용)
#
# 정책:
#   - 차단(exit 2)은 사용하지 않음 (사용자 자율성 최대 보장)
#   - 첫 회만 알림 (이미 등록된 파일은 통과)
#   - LLM/사용자가 알림 보고 결정 (페어/대기/분리/진행)

set -uo pipefail

# stdin에서 JSON 읽기
INPUT=$(cat)

# 도구 이름과 file_path 추출
TOOL_NAME=$(echo "$INPUT" | jq -r '.tool_name // empty')
FILE_PATH=$(echo "$INPUT" | jq -r '.tool_input.file_path // empty')

# Edit/Write/MultiEdit만 처리
case "$TOOL_NAME" in
    Edit|Write|MultiEdit) ;;
    *) exit 0 ;;
esac

# file_path 없으면 통과 (안전)
[ -z "$FILE_PATH" ] && exit 0

# git repo 확인 + .collab/session.json 위치 찾기
GIT_ROOT=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
SESSION_FILE="$GIT_ROOT/.collab/session.json"
[ -f "$SESSION_FILE" ] || exit 0

# 의존성 (jq는 필수, 없으면 조용히 통과)
command -v jq >/dev/null 2>&1 || exit 0

# 절대경로 → 상대경로 (macOS의 /tmp ↔ /private/tmp 심링크 등을 정규화)
normalize_path() {
    python3 -c "import os,sys; print(os.path.realpath(sys.argv[1]))" "$1" 2>/dev/null || echo "$1"
}

NORM_FILE=$(normalize_path "$FILE_PATH")
NORM_ROOT=$(normalize_path "$GIT_ROOT")

case "$NORM_FILE" in
    "$NORM_ROOT"/*) REL_PATH="${NORM_FILE#$NORM_ROOT/}" ;;
    *)              REL_PATH="$FILE_PATH" ;;
esac

# 이미 자동 등록된 파일이면 통과 (debounce)
ALREADY=$(jq --arg f "$REL_PATH" '
    .auto_registered_files // [] | index($f)
' "$SESSION_FILE")

if [ "$ALREADY" != "null" ]; then
    exit 0
fi

# conflict 체크 (collab repo 내 conflict_check.sh 사용)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../skills/collab/scripts" 2>/dev/null && pwd)"

# 설치된 위치 (~/.claude/skills/collab/scripts) 찾기
if [ ! -x "$SCRIPT_DIR/conflict_check.sh" ]; then
    # ~/.claude/hooks/collab/pretool_check.sh 인 경우
    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../skills/collab/scripts" 2>/dev/null && pwd)"
fi

# fallback: 기본 위치 직접 시도
[ -x "$SCRIPT_DIR/conflict_check.sh" ] || SCRIPT_DIR="$HOME/.claude/skills/collab/scripts"
[ -x "$SCRIPT_DIR/conflict_check.sh" ] || exit 0

# repo 루트로 이동 후 체크
cd "$GIT_ROOT"
RESULT=$("$SCRIPT_DIR/conflict_check.sh" files "$REL_PATH" 2>/dev/null || echo '{"overlaps":[]}')

OVERLAPS_COUNT=$(echo "$RESULT" | jq '.overlaps | length' 2>/dev/null || echo "0")

if [ "$OVERLAPS_COUNT" -gt 0 ]; then
    # 충돌 알림 (stderr로 — exit 0이지만 첫 줄이 사용자에게 표시되거나 LLM context로)
    OTHER=$(echo "$RESULT" | jq -r '.overlaps[0].other_worker // "?"')
    INTENT=$(echo "$RESULT" | jq -r '.overlaps[0].other_intent // "(unknown)"')
    cat <<EOF >&2
⚠️ COLLAB CONFLICT on $REL_PATH
   Other worker: $OTHER
   Their intent: $INTENT
   사용자에게 알리고 옵션 제시 (페어/대기/분리/진행) 후 진행하세요.
EOF
    # 차단 X — 단순 알림. 사용자가 결정.
    # 이 알림은 한 번만 (auto_registered_files 등록 후 다음부터 안 뜸).
fi

# auto_registered_files에 추가 (debounce — 같은 파일 반복 알림 방지)
TMP=$(mktemp)
jq --arg f "$REL_PATH" '
    .auto_registered_files = ((.auto_registered_files // []) + [$f] | unique)
' "$SESSION_FILE" > "$TMP" 2>/dev/null && mv "$TMP" "$SESSION_FILE" || rm -f "$TMP"

exit 0
