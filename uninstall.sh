#!/usr/bin/env bash
# uninstall.sh — collab-with-ai 제거 스크립트
#
# 사용:
#   ./uninstall.sh                  # 대화형 제거
#   ./uninstall.sh --yes            # 확인 없이 제거
#   ./uninstall.sh --restore        # 가장 최근 백업으로 복원

set -euo pipefail

RED=$'\033[0;31m'
GREEN=$'\033[0;32m'
YELLOW=$'\033[0;33m'
BLUE=$'\033[0;34m'
BOLD=$'\033[1m'
NC=$'\033[0m'

ok()   { printf "%s✅%s %s\n" "$GREEN" "$NC" "$1"; }
info() { printf "%sℹ️%s  %s\n" "$BLUE" "$NC" "$1"; }
warn() { printf "%s⚠️%s  %s\n" "$YELLOW" "$NC" "$1"; }
err()  { printf "%s❌%s %s\n" "$RED" "$NC" "$1" >&2; }
die()  { err "$1"; exit 1; }

TARGET="${TARGET:-$HOME/.claude}"
ASSUME_YES=false
RESTORE=false

while [[ $# -gt 0 ]]; do
    case "$1" in
        --yes|-y) ASSUME_YES=true; shift ;;
        --restore) RESTORE=true; shift ;;
        --target) TARGET="$2"; shift 2 ;;
        -h|--help)
            cat <<EOF
collab-with-ai uninstaller

Usage:
  $0                    대화형 제거
  $0 --yes              확인 없이 제거
  $0 --restore          가장 최근 백업으로 복원
  $0 --target <path>    제거 대상 (default: $HOME/.claude)
EOF
            exit 0
            ;;
        *) die "알 수 없는 옵션: $1" ;;
    esac
done

echo "${BOLD}collab-with-ai 제거${NC}"
echo "Target: $TARGET"
echo

# ─── 복원 모드 ────────────────────────────────────────────────
if $RESTORE; then
    BACKUP_ROOT="$TARGET/.collab-backup"
    [ -d "$BACKUP_ROOT" ] || die "백업 디렉토리가 없습니다: $BACKUP_ROOT"

    LATEST=$(ls -1 "$BACKUP_ROOT" 2>/dev/null | sort -r | head -1)
    [ -n "$LATEST" ] || die "복원할 백업이 없습니다."

    info "복원할 백업: $BACKUP_ROOT/$LATEST"
    if ! $ASSUME_YES; then
        read -p "정말 복원하시겠습니까? [y/N] " yn
        [[ "$yn" =~ ^[Yy]$ ]] || { info "취소"; exit 0; }
    fi

    rm -rf "$TARGET/skills/collab" "$TARGET/hooks/collab"
    [ -d "$BACKUP_ROOT/$LATEST/skills-collab" ] && cp -r "$BACKUP_ROOT/$LATEST/skills-collab" "$TARGET/skills/collab"
    [ -d "$BACKUP_ROOT/$LATEST/hooks-collab"  ] && cp -r "$BACKUP_ROOT/$LATEST/hooks-collab"  "$TARGET/hooks/collab"
    [ -f "$BACKUP_ROOT/$LATEST/settings.json" ] && cp    "$BACKUP_ROOT/$LATEST/settings.json" "$TARGET/settings.json"
    ok "복원 완료"
    exit 0
fi

# ─── 일반 제거 ────────────────────────────────────────────────
ITEMS_TO_REMOVE=()
[ -e "$TARGET/skills/collab" ] && ITEMS_TO_REMOVE+=("$TARGET/skills/collab")
[ -e "$TARGET/hooks/collab" ]  && ITEMS_TO_REMOVE+=("$TARGET/hooks/collab")

if [ "${#ITEMS_TO_REMOVE[@]}" -eq 0 ] && \
   ! grep -qE "collab/(detect_session|pretool_check)\.sh" "$TARGET/settings.json" 2>/dev/null; then
    info "제거할 항목이 없습니다."
    exit 0
fi

echo "다음 항목을 제거합니다:"
for item in "${ITEMS_TO_REMOVE[@]}"; do
    echo "  - $item"
done
if [ -f "$TARGET/settings.json" ] && grep -qE "collab/(detect_session|pretool_check)\.sh" "$TARGET/settings.json"; then
    echo "  - $TARGET/settings.json 의 SessionStart + PreToolUse hook 등록 해제"
fi
echo

if ! $ASSUME_YES; then
    read -p "계속하시겠습니까? [y/N] " yn
    [[ "$yn" =~ ^[Yy]$ ]] || { info "취소"; exit 0; }
fi

# settings.json에서 hook 제거 (SessionStart + PreToolUse 둘 다)
if [ -f "$TARGET/settings.json" ]; then
    cp "$TARGET/settings.json" "$TARGET/settings.json.before-uninstall"
    TMP=$(mktemp)
    jq '
        if .hooks.SessionStart then
            .hooks.SessionStart |= map(
                .hooks |= map(select(.command | contains("collab/detect_session.sh") | not))
            ) |
            .hooks.SessionStart |= map(select(.hooks | length > 0))
        else . end
        |
        if .hooks.PreToolUse then
            .hooks.PreToolUse |= map(
                .hooks |= map(select(.command | contains("collab/pretool_check.sh") | not))
            ) |
            .hooks.PreToolUse |= map(select(.hooks | length > 0))
        else . end
    ' "$TARGET/settings.json" > "$TMP"
    mv "$TMP" "$TARGET/settings.json"
    ok "settings.json에서 hook 제거 (SessionStart + PreToolUse)"
fi

# 파일/링크 제거
for item in "${ITEMS_TO_REMOVE[@]}"; do
    rm -rf "$item"
    ok "제거: $item"
done

echo
ok "${BOLD}collab-with-ai 제거 완료${NC}"
echo
info "백업이 있다면 다음 명령으로 복원할 수 있습니다:"
echo "  $0 --restore"
