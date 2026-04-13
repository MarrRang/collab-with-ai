#!/usr/bin/env bash
# detect_session.sh — collab 세션 자동 감지
#
# SessionStart hook으로 등록되어 Claude Code 세션 시작 시 실행된다.
# 현재 디렉토리(또는 상위)에 .collab/session.json이 있으면 collab 모드로
# 진입했음을 사용자에게 알리고 작업 규칙을 표시한다.

set -uo pipefail

# 현재 디렉토리부터 위로 올라가며 .collab/session.json 탐색
find_session_file() {
    local dir="$PWD"
    while [ "$dir" != "/" ]; do
        if [ -f "$dir/.collab/session.json" ]; then
            echo "$dir/.collab/session.json"
            return 0
        fi
        dir="$(dirname "$dir")"
    done
    return 1
}

SESSION_FILE=$(find_session_file) || exit 0

# 의존성 확인 (없으면 조용히 종료)
command -v python3 >/dev/null 2>&1 || exit 0

# session.json 파싱 (실패하면 조용히 종료)
PARSE_OUTPUT=$(python3 - "$SESSION_FILE" <<'EOF' 2>/dev/null
import json, sys
try:
    with open(sys.argv[1]) as f:
        d = json.load(f)
    sid     = d.get("sessionId", "?")
    me_id   = d.get("me", {}).get("id", "?")
    me_name = d.get("me", {}).get("name", "?")
    branch  = d.get("me", {}).get("branch", "?")
    hub_type = d.get("hub", {}).get("type", "?")
    if hub_type == "github":
        gh = d.get("hub", {}).get("github", {})
        hub_url = f"https://github.com/{gh.get('repo','?')}/issues/{gh.get('issueNumber','?')}"
    else:
        hub_url = f"({hub_type})"
    tasks = d.get("tasks", [])
    done  = sum(1 for t in tasks if t.get("status") == "done")
    total = len(tasks)
    print(f"{sid}|{me_id}|{me_name}|{branch}|{hub_url}|{done}|{total}")
except Exception:
    sys.exit(1)
EOF
) || exit 0

IFS='|' read -r SID MY_ID MY_NAME MY_BRANCH HUB_URL DONE TOTAL <<< "$PARSE_OUTPUT"

# 출력
cat <<EOF

🤝 [COLLAB MODE ACTIVE]
Session : $SID
Role    : Developer $MY_ID ($MY_NAME)
Branch  : $MY_BRANCH
Hub     : $HUB_URL
Progress: $DONE/$TOTAL tasks done

Commands: /collab status | /collab done <id> | /collab sync | /collab end

RULES:
- 자기 담당 태스크(Developer $MY_ID)만 작업하세요.
- contracts/ 파일은 합의 없이 단독 수정하지 마세요.
- 상대방 담당 파일을 직접 수정하지 마세요.
- 태스크 완료 시 /collab done <id>를 실행하세요.

EOF
