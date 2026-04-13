#!/usr/bin/env bash
# git_helpers.sh — collab용 git 작업 헬퍼
#
# 사용:
#   git_helpers.sh current-branch                  # 현재 브랜치명
#   git_helpers.sh has-changes                     # uncommitted 변경사항 존재 여부 (exit 0 = 있음)
#   git_helpers.sh stash-if-needed <message>       # 변경사항이 있으면 stash, ref 출력 (없으면 빈 줄)
#   git_helpers.sh ensure-branch <name> <base>     # 브랜치 없으면 base에서 생성, checkout
#   git_helpers.sh fast-forward-merge <branch>     # 가능하면 fast-forward 머지
#   git_helpers.sh detect-contract-changes <files...>  # 지정 파일들이 base 대비 변경되었는지 (exit 0 = 변경됨)

set -euo pipefail

cmd="${1:-}"
[ -n "$cmd" ] || { echo "Usage: $0 <current-branch|has-changes|stash-if-needed|ensure-branch|fast-forward-merge|detect-contract-changes>" >&2; exit 1; }
shift

case "$cmd" in

current-branch)
    git rev-parse --abbrev-ref HEAD
    ;;

has-changes)
    # staged + unstaged 변경사항 + untracked 모두 체크
    if [ -z "$(git status --porcelain)" ]; then
        exit 1   # 변경사항 없음
    else
        exit 0   # 변경사항 있음
    fi
    ;;

stash-if-needed)
    MSG="${1:-collab: auto-stash before mode change}"
    if [ -n "$(git status --porcelain)" ]; then
        git stash push -u -m "$MSG" >/dev/null
        # 가장 최근 stash ref 출력
        git rev-parse stash@{0}
    else
        echo ""
    fi
    ;;

ensure-branch)
    NAME="${1:-}"
    BASE="${2:-}"
    [ -n "$NAME" ] && [ -n "$BASE" ] || { echo "❌ ensure-branch <name> <base>" >&2; exit 1; }
    if git show-ref --verify --quiet "refs/heads/$NAME"; then
        git checkout "$NAME" >/dev/null 2>&1
    else
        git checkout -b "$NAME" "$BASE" >/dev/null 2>&1
    fi
    ;;

fast-forward-merge)
    BRANCH="${1:-}"
    [ -n "$BRANCH" ] || { echo "❌ branch 인자 필요" >&2; exit 1; }
    git merge --ff-only "$BRANCH"
    ;;

detect-contract-changes)
    # base 브랜치 대비 contract 파일들이 변경되었는지 확인
    # 호출: git_helpers.sh detect-contract-changes <base_branch> <file1> [file2 ...]
    BASE="${1:-}"
    [ -n "$BASE" ] || { echo "❌ base branch 필요" >&2; exit 1; }
    shift
    [ "$#" -gt 0 ] || { echo "❌ 파일 인자 필요" >&2; exit 1; }

    git fetch origin "$BASE" >/dev/null 2>&1 || true
    REF="origin/$BASE"
    git rev-parse --verify "$REF" >/dev/null 2>&1 || REF="$BASE"

    if git diff --quiet "$REF" -- "$@"; then
        exit 1   # 변경 없음
    else
        exit 0   # 변경됨
    fi
    ;;

*)
    echo "❌ 알 수 없는 명령: $cmd" >&2
    exit 1
    ;;
esac
