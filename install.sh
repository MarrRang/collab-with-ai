#!/usr/bin/env bash
# install.sh — collab-with-ai 설치 스크립트
#
# 사용:
#   ./install.sh                            # 기본 설치
#   ./install.sh --target ~/.claude         # 설치 대상 변경
#   ./install.sh --method symlink           # 심볼릭 링크 방식
#   ./install.sh --no-hook                  # SessionStart hook 등록 생략
#   ./install.sh --force                    # 기존 설치 덮어쓰기
#   ./install.sh --dry-run                  # 시뮬레이션
#
# 환경변수:
#   TARGET=...                              # 설치 대상 (default: ~/.claude)

set -euo pipefail

# ─── 상수/색상 ─────────────────────────────────────────────────
RED=$'\033[0;31m'
GREEN=$'\033[0;32m'
YELLOW=$'\033[0;33m'
BLUE=$'\033[0;34m'
BOLD=$'\033[1m'
NC=$'\033[0m'

ok()    { printf "%s✅%s %s\n" "$GREEN" "$NC" "$1"; }
info()  { printf "%sℹ️%s  %s\n" "$BLUE" "$NC" "$1"; }
warn()  { printf "%s⚠️%s  %s\n" "$YELLOW" "$NC" "$1"; }
err()   { printf "%s❌%s %s\n" "$RED" "$NC" "$1" >&2; }
die()   { err "$1"; exit 1; }

# ─── 기본값 ───────────────────────────────────────────────────
TARGET="${TARGET:-$HOME/.claude}"
METHOD="copy"
INSTALL_HOOK=true
FORCE=false
DRY_RUN=false
REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# 원격 install (curl | bash) 인지 확인. REPO_DIR이 없으면 git clone 필요.
if [ ! -f "$REPO_DIR/VERSION" ]; then
    err "VERSION 파일을 찾을 수 없습니다."
    err "이 스크립트는 collab-with-ai 저장소 루트에서 실행해야 합니다."
    err ""
    err "원격에서 실행하셨다면 먼저 클론하세요:"
    err "  git clone https://github.com/MarrRang/collab-with-ai.git"
    err "  cd collab-with-ai && ./install.sh"
    exit 1
fi

VERSION=$(cat "$REPO_DIR/VERSION")

# ─── 도움말 ───────────────────────────────────────────────────
print_help() {
    cat <<EOF
${BOLD}collab-with-ai installer v$VERSION${NC}

Usage:
  $0 [options]

Options:
  --target <path>       설치 대상 디렉토리 (default: $HOME/.claude)
  --method <copy|symlink>  파일 복사 vs 심볼릭 링크 (default: copy)
  --no-hook             SessionStart hook 등록 생략
  --force               기존 설치 확인 없이 덮어쓰기
  --dry-run             실제 변경 없이 시뮬레이션
  -h, --help            이 도움말 출력
EOF
}

# ─── 인자 파싱 ────────────────────────────────────────────────
while [[ $# -gt 0 ]]; do
    case "$1" in
        --target)   TARGET="$2"; shift 2 ;;
        --method)   METHOD="$2"; shift 2 ;;
        --no-hook)  INSTALL_HOOK=false; shift ;;
        --force)    FORCE=true; shift ;;
        --dry-run)  DRY_RUN=true; shift ;;
        -h|--help)  print_help; exit 0 ;;
        *)          err "알 수 없는 옵션: $1"; print_help; exit 1 ;;
    esac
done

if [[ "$METHOD" != "copy" && "$METHOD" != "symlink" ]]; then
    die "--method는 'copy' 또는 'symlink'여야 합니다."
fi

# ─── 1. 환경 검증 ─────────────────────────────────────────────
echo
info "${BOLD}[1/6]${NC} 환경 검증"

check_command() {
    local name="$1"
    local cmd="$2"
    local hint="${3:-}"
    if command -v "$cmd" >/dev/null 2>&1; then
        ok "$name 설치됨: $(command -v "$cmd")"
    else
        err "$name 미설치"
        [ -n "$hint" ] && err "  설치 안내: $hint"
        return 1
    fi
}

MISSING=0
check_command "bash"    "bash"    || MISSING=1
check_command "git"     "git"     || MISSING=1
check_command "gh CLI"  "gh"      "brew install gh   (또는 https://cli.github.com/)" || MISSING=1
check_command "jq"      "jq"      "brew install jq" || MISSING=1
check_command "python3" "python3" || MISSING=1

if [ "$MISSING" -eq 1 ]; then
    die "필수 의존성이 누락되어 설치를 중단합니다."
fi

# gh 인증은 경고만 (설치 자체는 인증 없이도 가능)
if ! gh auth status >/dev/null 2>&1; then
    warn "gh CLI가 인증되지 않았습니다. 사용 전 'gh auth login' 실행 필요."
fi

# 대상 디렉토리 쓰기 권한
mkdir -p "$TARGET" 2>/dev/null || die "$TARGET 디렉토리에 쓰기 권한이 없습니다."

# ─── 2. 버전 확인 ─────────────────────────────────────────────
echo
info "${BOLD}[2/6]${NC} 버전 확인"

EXISTING_VERSION=""
if [ -f "$TARGET/skills/collab/VERSION" ]; then
    EXISTING_VERSION=$(cat "$TARGET/skills/collab/VERSION")
fi

if [ -n "$EXISTING_VERSION" ]; then
    if [ "$EXISTING_VERSION" = "$VERSION" ] && ! $FORCE; then
        warn "동일 버전(v$VERSION)이 이미 설치되어 있습니다."
        read -p "다시 설치하시겠습니까? [y/N] " yn
        [[ "$yn" =~ ^[Yy]$ ]] || { info "설치 취소"; exit 0; }
    elif ! $FORCE; then
        info "기존 설치: v$EXISTING_VERSION → 새 버전: v$VERSION"
        read -p "업그레이드하시겠습니까? [Y/n] " yn
        [[ "$yn" =~ ^[Nn]$ ]] && { info "설치 취소"; exit 0; }
    fi
else
    ok "신규 설치"
fi

# ─── 3. 백업 ───────────────────────────────────────────────────
echo
info "${BOLD}[3/6]${NC} 백업"

BACKUP_DIR=""
if [ -d "$TARGET/skills/collab" ] || [ -d "$TARGET/hooks/collab" ]; then
    BACKUP_DIR="$TARGET/.collab-backup/$(date +%Y%m%d-%H%M%S)"
    if $DRY_RUN; then
        info "[DRY-RUN] 백업 위치: $BACKUP_DIR"
    else
        mkdir -p "$BACKUP_DIR"
        [ -d "$TARGET/skills/collab" ] && cp -r "$TARGET/skills/collab" "$BACKUP_DIR/skills-collab"
        [ -d "$TARGET/hooks/collab" ]  && cp -r "$TARGET/hooks/collab"  "$BACKUP_DIR/hooks-collab"
        [ -f "$TARGET/settings.json" ] && cp    "$TARGET/settings.json" "$BACKUP_DIR/settings.json"
        ok "백업 완료: $BACKUP_DIR"
    fi
else
    info "기존 collab 설치 없음 (백업 생략)"
fi

# ─── 4. 파일 배치 ─────────────────────────────────────────────
echo
info "${BOLD}[4/6]${NC} 파일 배치 ($METHOD)"

mkdir -p "$TARGET/skills" "$TARGET/hooks"

if $DRY_RUN; then
    info "[DRY-RUN] $REPO_DIR/skills/collab → $TARGET/skills/collab"
    info "[DRY-RUN] $REPO_DIR/hooks/collab  → $TARGET/hooks/collab"
else
    rm -rf "$TARGET/skills/collab" "$TARGET/hooks/collab"
    if [ "$METHOD" = "symlink" ]; then
        ln -sf "$REPO_DIR/skills/collab" "$TARGET/skills/collab"
        ln -sf "$REPO_DIR/hooks/collab"  "$TARGET/hooks/collab"
        ok "심볼릭 링크 생성"
    else
        cp -r "$REPO_DIR/skills/collab" "$TARGET/skills/collab"
        cp -r "$REPO_DIR/hooks/collab"  "$TARGET/hooks/collab"
        cp    "$REPO_DIR/VERSION"       "$TARGET/skills/collab/VERSION"
        ok "파일 복사 완료"
    fi

    chmod +x "$TARGET/hooks/collab/"*.sh
    chmod +x "$TARGET/skills/collab/scripts/"*.sh 2>/dev/null || true
fi

# ─── 5. settings.json 패치 ────────────────────────────────────
echo
info "${BOLD}[5/6]${NC} settings.json 패치"

if ! $INSTALL_HOOK; then
    warn "--no-hook 지정됨. SessionStart hook 등록 생략."
elif $DRY_RUN; then
    info "[DRY-RUN] $TARGET/settings.json에 SessionStart hook 추가"
else
    SETTINGS="$TARGET/settings.json"
    if [ ! -f "$SETTINGS" ]; then
        echo '{}' > "$SETTINGS"
    fi

    SESSION_HOOK_PATH="$TARGET/hooks/collab/detect_session.sh"
    SESSION_HOOK_DISPLAY="${SESSION_HOOK_PATH/#$HOME/~}"
    PRETOOL_HOOK_PATH="$TARGET/hooks/collab/pretool_check.sh"
    PRETOOL_HOOK_DISPLAY="${PRETOOL_HOOK_PATH/#$HOME/~}"

    # SessionStart hook
    HAS_SESSION=$(jq --arg p "collab/detect_session.sh" \
        '[.hooks.SessionStart[]?.hooks[]? | select(.command | contains($p))] | length' \
        "$SETTINGS" 2>/dev/null || echo 0)

    if [ "$HAS_SESSION" -gt 0 ]; then
        info "SessionStart hook 이미 등록됨 (재등록 생략)"
    else
        TMP=$(mktemp)
        jq --arg cmd "$SESSION_HOOK_DISPLAY" '
            .hooks //= {} |
            .hooks.SessionStart //= [] |
            .hooks.SessionStart += [{
                "hooks": [{
                    "type": "command",
                    "command": $cmd,
                    "timeout": 5
                }]
            }]
        ' "$SETTINGS" > "$TMP"
        mv "$TMP" "$SETTINGS"
        ok "SessionStart hook 등록: $SESSION_HOOK_DISPLAY"
    fi

    # PreToolUse hook (자동 work 등록 + conflict 감지)
    HAS_PRETOOL=$(jq --arg p "collab/pretool_check.sh" \
        '[.hooks.PreToolUse[]?.hooks[]? | select(.command | contains($p))] | length' \
        "$SETTINGS" 2>/dev/null || echo 0)

    if [ "$HAS_PRETOOL" -gt 0 ]; then
        info "PreToolUse hook 이미 등록됨 (재등록 생략)"
    else
        TMP=$(mktemp)
        jq --arg cmd "$PRETOOL_HOOK_DISPLAY" '
            .hooks //= {} |
            .hooks.PreToolUse //= [] |
            .hooks.PreToolUse += [{
                "matcher": "Edit|Write|MultiEdit",
                "hooks": [{
                    "type": "command",
                    "command": $cmd,
                    "timeout": 5
                }]
            }]
        ' "$SETTINGS" > "$TMP"
        mv "$TMP" "$SETTINGS"
        ok "PreToolUse hook 등록: $PRETOOL_HOOK_DISPLAY (matcher: Edit|Write|MultiEdit)"
    fi
fi

# ─── 6. 검증 ─────────────────────────────────────────────────
echo
info "${BOLD}[6/6]${NC} 설치 검증"

if $DRY_RUN; then
    info "[DRY-RUN] 검증 생략"
else
    [ -f "$TARGET/skills/collab/SKILL.md" ]            && ok "SKILL.md"            || die "SKILL.md 누락"
    [ -f "$TARGET/hooks/collab/detect_session.sh" ]    && ok "detect_session.sh"   || die "detect_session.sh 누락"
    [ -x "$TARGET/hooks/collab/detect_session.sh" ]    && ok "session hook 실행권한"  || die "session hook 권한 없음"
    [ -f "$TARGET/hooks/collab/pretool_check.sh" ]     && ok "pretool_check.sh"    || die "pretool_check.sh 누락"
    [ -x "$TARGET/hooks/collab/pretool_check.sh" ]     && ok "pretool hook 실행권한"  || die "pretool hook 권한 없음"
fi

# ─── 완료 메시지 ─────────────────────────────────────────────
echo
echo "${GREEN}${BOLD}🎉 collab-with-ai v$VERSION 설치 완료!${NC}"
echo
echo "다음 명령으로 시작하세요:"
echo "  ${BOLD}/collab${NC}            # 컨텍스트 보고 안내"
echo "  ${BOLD}/collab status${NC}     # 진행 상황"
echo "  ${BOLD}/collab end${NC}        # 모드 해제"
echo
echo "또는 자연어로:"
echo "  '${BOLD}X와 같이 Y 만들거야${NC}'   → 협업 시작"
echo "  '${BOLD}참여할게 {ID}${NC}'           → 기존 세션 참여"
echo
echo "문서: $REPO_DIR/docs/USAGE.md"
[ -n "$BACKUP_DIR" ] && echo "백업: $BACKUP_DIR"
