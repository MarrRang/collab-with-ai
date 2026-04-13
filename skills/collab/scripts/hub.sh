#!/usr/bin/env bash
# hub.sh — Hub 라우터 (어댑터 dispatcher)
#
# session.json의 hub.type에 따라 적절한 어댑터로 위임한다.
# 같은 인터페이스로 hub_github.sh / hub_git.sh 등을 호출할 수 있게 한다.
#
# 사용:
#   hub.sh create <title> <body_file>                   # 세션 생성 (session.json은 아직 없음 → 인자로 hub 정보 받음)
#   hub.sh view                                         # STATUS / Issue body 출력
#   hub.sh comments                                     # 코멘트/이벤트 출력
#   hub.sh comment <body_file>                          # 코멘트 추가
#   hub.sh edit-body <body_file>                        # body 갱신
#   hub.sh check-task <task_title>                      # 체크박스 체크
#   hub.sh close [comment_file]                         # 세션 종료
#
# create는 세션 시작 전 호출되므로 hub 정보를 환경변수로 전달:
#   COLLAB_HUB_TYPE=git|github
#   COLLAB_HUB_GITHUB_REPO=owner/repo                   # github일 때
#   COLLAB_HUB_GIT_DIR=docs/collab/{session_id}         # git일 때
#
# 그 외 명령은 .collab/session.json 의 hub 정보를 읽음.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SESSION_FILE=".collab/session.json"

cmd="${1:-}"
[ -n "$cmd" ] || { echo "Usage: $0 <create|view|comments|comment|edit-body|check-task|close> [args]" >&2; exit 1; }
shift

# ─── hub 정보 결정 ───
HUB_TYPE=""
HUB_REPO=""        # github type
HUB_GIT_DIR=""     # git type
HUB_REF=""         # github type: issue number / git type: dir basename

if [ "$cmd" = "create" ]; then
    # create는 환경변수에서 읽음
    HUB_TYPE="${COLLAB_HUB_TYPE:-git}"
    case "$HUB_TYPE" in
        github)
            HUB_REPO="${COLLAB_HUB_GITHUB_REPO:?COLLAB_HUB_GITHUB_REPO 필요}"
            ;;
        git)
            HUB_GIT_DIR="${COLLAB_HUB_GIT_DIR:?COLLAB_HUB_GIT_DIR 필요}"
            ;;
        *)
            echo "❌ 알 수 없는 hub type: $HUB_TYPE" >&2
            exit 1
            ;;
    esac
else
    # 그 외 명령은 session.json에서 읽음
    [ -f "$SESSION_FILE" ] || { echo "❌ 활성 세션 없음" >&2; exit 1; }
    HUB_TYPE=$(jq -r '.hub.type' "$SESSION_FILE")
    case "$HUB_TYPE" in
        github)
            HUB_REPO=$(jq -r '.hub.github.repo' "$SESSION_FILE")
            HUB_REF=$(jq -r '.hub.github.issueNumber' "$SESSION_FILE")
            ;;
        git)
            HUB_GIT_DIR=$(jq -r '.hub.git.directory' "$SESSION_FILE")
            HUB_REF="$HUB_GIT_DIR"
            ;;
        *)
            echo "❌ session.json의 hub.type이 알 수 없습니다: $HUB_TYPE" >&2
            exit 1
            ;;
    esac
fi

# ─── 어댑터 호출 ───
case "$HUB_TYPE" in

github)
    case "$cmd" in
        create)         "$SCRIPT_DIR/hub_github.sh" create     "$HUB_REPO" "$@" ;;
        view)           "$SCRIPT_DIR/hub_github.sh" view       "$HUB_REPO" "$HUB_REF" ;;
        comments)       "$SCRIPT_DIR/hub_github.sh" comments   "$HUB_REPO" "$HUB_REF" ;;
        comment)        "$SCRIPT_DIR/hub_github.sh" comment    "$HUB_REPO" "$HUB_REF" "$@" ;;
        edit-body)      "$SCRIPT_DIR/hub_github.sh" edit-body  "$HUB_REPO" "$HUB_REF" "$@" ;;
        check-task)     "$SCRIPT_DIR/hub_github.sh" check-task "$HUB_REPO" "$HUB_REF" "$@" ;;
        close)          "$SCRIPT_DIR/hub_github.sh" close      "$HUB_REPO" "$HUB_REF" "$@" ;;
        *)              echo "❌ 알 수 없는 명령: $cmd" >&2; exit 1 ;;
    esac
    ;;

git)
    case "$cmd" in
        create)         "$SCRIPT_DIR/hub_git.sh" create     "$HUB_GIT_DIR" "$@" ;;
        view)           "$SCRIPT_DIR/hub_git.sh" view       "$HUB_GIT_DIR" ;;
        comments)       "$SCRIPT_DIR/hub_git.sh" comments   "$HUB_GIT_DIR" ;;
        comment)        "$SCRIPT_DIR/hub_git.sh" comment    "$HUB_GIT_DIR" "$@" ;;
        edit-body)      "$SCRIPT_DIR/hub_git.sh" edit-body  "$HUB_GIT_DIR" "$@" ;;
        check-task)     "$SCRIPT_DIR/hub_git.sh" check-task "$HUB_GIT_DIR" "$@" ;;
        close)          "$SCRIPT_DIR/hub_git.sh" close      "$HUB_GIT_DIR" "$@" ;;
        *)              echo "❌ 알 수 없는 명령: $cmd" >&2; exit 1 ;;
    esac
    ;;

esac
