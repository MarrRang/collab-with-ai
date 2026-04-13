#!/usr/bin/env bash
# doctor.sh — collab-with-ai 환경 진단
#
# 의존성, 인증, 설치 상태, 활성 세션을 점검합니다.

set -o pipefail

GREEN=$'\033[0;32m'
RED=$'\033[0;31m'
YELLOW=$'\033[0;33m'
BLUE=$'\033[0;34m'
BOLD=$'\033[1m'
NC=$'\033[0m'

TARGET="${TARGET:-$HOME/.claude}"

ok()   { printf "%s✅%s %s\n" "$GREEN" "$NC" "$1"; }
warn() { printf "%s⚠️%s  %s\n" "$YELLOW" "$NC" "$1"; }
bad()  { printf "%s❌%s %s\n" "$RED"   "$NC" "$1"; }

echo "${BOLD}🩺 collab-with-ai 환경 진단${NC}"
echo "Target: $TARGET"
echo

# ─── 의존성 ──────────────────────────────────────────────────
echo "${BOLD}[의존성]${NC}"
for cmd in bash git gh jq python3; do
    if command -v "$cmd" >/dev/null 2>&1; then
        ok "$cmd: $(command -v $cmd)"
    else
        bad "$cmd: 미설치"
    fi
done

# ─── GitHub CLI 인증 ─────────────────────────────────────────
echo
echo "${BOLD}[GitHub CLI 인증]${NC}"
if gh auth status >/dev/null 2>&1; then
    gh auth status 2>&1 | sed 's/^/  /'
else
    bad "gh CLI 미인증 (gh auth login 실행 필요)"
fi

# ─── 설치 상태 ───────────────────────────────────────────────
echo
echo "${BOLD}[설치 상태]${NC}"

[ -f "$TARGET/skills/collab/SKILL.md" ]         && ok  "SKILL.md"                   || bad "SKILL.md 누락"
[ -f "$TARGET/skills/collab/VERSION" ]          && ok  "VERSION: $(cat $TARGET/skills/collab/VERSION 2>/dev/null)" || warn "VERSION 누락"
[ -d "$TARGET/skills/collab/references" ]       && ok  "references/ 존재"           || warn "references/ 없음"
[ -d "$TARGET/skills/collab/scripts" ]          && ok  "scripts/ 존재"              || warn "scripts/ 없음"
[ -f "$TARGET/hooks/collab/detect_session.sh" ] && ok  "detect_session.sh 존재"     || bad "detect_session.sh 누락"
[ -x "$TARGET/hooks/collab/detect_session.sh" ] && ok  "detect_session 실행권한"     || bad "detect_session 권한 없음"
[ -f "$TARGET/hooks/collab/pretool_check.sh" ]  && ok  "pretool_check.sh 존재"      || bad "pretool_check.sh 누락"
[ -x "$TARGET/hooks/collab/pretool_check.sh" ]  && ok  "pretool_check 실행권한"      || bad "pretool_check 권한 없음"

# ─── Hook 등록 ───────────────────────────────────────────────
echo
echo "${BOLD}[Hook 등록]${NC}"
if [ -f "$TARGET/settings.json" ]; then
    HAS_SESSION=$(jq -r '
        [.hooks.SessionStart[]?.hooks[]? | select(.command | contains("collab/detect_session"))] | length
    ' "$TARGET/settings.json" 2>/dev/null || echo 0)
    HAS_PRETOOL=$(jq -r '
        [.hooks.PreToolUse[]?.hooks[]? | select(.command | contains("collab/pretool_check"))] | length
    ' "$TARGET/settings.json" 2>/dev/null || echo 0)

    if [ "$HAS_SESSION" -gt 0 ]; then
        ok "SessionStart hook 등록됨"
    else
        bad "SessionStart hook 미등록"
    fi
    if [ "$HAS_PRETOOL" -gt 0 ]; then
        ok "PreToolUse hook 등록됨 (자동 conflict 감지)"
    else
        bad "PreToolUse hook 미등록 (./install.sh로 등록 가능)"
    fi
else
    bad "settings.json이 없습니다."
fi

# ─── 활성 세션 ───────────────────────────────────────────────
echo
echo "${BOLD}[활성 collab 세션]${NC}"
if [ -f .collab/session.json ]; then
    ok "현재 디렉토리에 활성 세션이 있습니다:"
    python3 -c "
import json, sys
try:
    d = json.load(open('.collab/session.json'))
    print(f\"  Session ID: {d.get('sessionId', '?')}\")
    print(f\"  Role: Developer {d['me']['id']} ({d['me']['name']})\")
    hub = d.get('hub', {})
    if hub.get('type') == 'github':
        gh = hub.get('github', {})
        print(f\"  Hub: https://github.com/{gh['repo']}/issues/{gh['issueNumber']}\")
    print(f\"  Branch: {d['me']['branch']}\")
    tasks = d.get('tasks', [])
    done = sum(1 for t in tasks if t.get('status') == 'done')
    print(f\"  Progress: {done}/{len(tasks)} tasks\")
except Exception as e:
    print(f'  ⚠️  파싱 실패: {e}', file=sys.stderr)
"
else
    warn "현재 디렉토리에 활성 세션 없음 (정상)"
fi

# ─── 백업 ───────────────────────────────────────────────────
echo
echo "${BOLD}[백업]${NC}"
BACKUP_ROOT="$TARGET/.collab-backup"
if [ -d "$BACKUP_ROOT" ]; then
    COUNT=$(ls -1 "$BACKUP_ROOT" 2>/dev/null | wc -l | tr -d ' ')
    LATEST=$(ls -1 "$BACKUP_ROOT" 2>/dev/null | sort -r | head -1)
    ok "${COUNT}개 백업 (최신: $LATEST)"
else
    warn "백업 없음 (정상 — 아직 업그레이드된 적 없음)"
fi

echo
echo "${BOLD}진단 완료${NC}"
