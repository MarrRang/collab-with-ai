#!/usr/bin/env bash
# conflict_check.sh — 충돌 감지 헬퍼
#
# LLM 호출 없이 단순 비교/조회만 처리한다.
# 의미적 분석/판단은 LLM 책임.
#
# 사용:
#   conflict_check.sh files <file1> [file2 ...]
#       → 다른 active worker 중 같은 파일 만지는 사람을 json으로 출력
#
#   conflict_check.sh assignments <file1> [file2 ...]
#       → plan.assignments와 비교하여 다른 사람 영역 침범 여부

set -euo pipefail

SESSION_FILE=".collab/session.json"
[ -f "$SESSION_FILE" ] || { echo '{"error": "no active session"}' >&2; exit 1; }

cmd="${1:-}"
[ -n "$cmd" ] || { echo "Usage: $0 <files|assignments> <file...>" >&2; exit 1; }
shift

case "$cmd" in

files)
    [ "$#" -gt 0 ] || { echo "❌ 파일 인자 필요" >&2; exit 1; }

    # 입력 파일을 JSON 배열로
    INPUT_FILES_JSON=$(printf '%s\n' "$@" | jq -R . | jq -s .)

    # session.json의 others_activity[].current_work.files와 교집합
    jq --argjson myfiles "$INPUT_FILES_JSON" '
        {
            overlaps: [
                .others_activity[]?
                | . as $o
                | ($o.current_work.files? // [])
                | map(select(. as $f | $myfiles | index($f)))
                | map({
                    file: .,
                    other_worker: $o.developer,
                    other_intent: $o.current_work.intent,
                    other_started: $o.current_work.started
                  })
                | .[]
            ]
        }
    ' "$SESSION_FILE"
    ;;

assignments)
    [ "$#" -gt 0 ] || { echo "❌ 파일 인자 필요" >&2; exit 1; }

    INPUT_FILES_JSON=$(printf '%s\n' "$@" | jq -R . | jq -s .)
    MY_ID=$(jq -r '.me.id' "$SESSION_FILE")

    # plan.assignments가 있으면 다른 사람 영역 침범 체크
    # files_pattern은 단순 glob을 정규식으로 변환하여 비교
    jq --argjson myfiles "$INPUT_FILES_JSON" --arg me "$MY_ID" '
        if (.plan.assignments // []) | length == 0 then
            { violations: [], note: "no assignments — free mode" }
        else
            {
                violations: [
                    .plan.assignments[]
                    | select(.developer != $me)
                    | . as $a
                    | ($a.files_pattern | gsub("\\*\\*"; ".*") | gsub("\\*"; "[^/]*")) as $rx
                    | $myfiles[]
                    | select(test($rx))
                    | { file: ., assigned_to: $a.developer, domain: $a.domain }
                ]
            }
        end
    ' "$SESSION_FILE"
    ;;

*)
    echo "❌ 알 수 없는 명령: $cmd" >&2
    exit 1
    ;;
esac
