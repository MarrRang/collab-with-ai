# Collab Skill Design Specification

**Version**: 0.1.0
**Date**: 2026-04-13
**Author**: wade + Claude

---

## 1. Architecture Overview

### 1.1 Problem Statement

2명 이상의 개발자가 각자의 Claude Code (또는 Gemini) 인스턴스를 사용하여 병렬 개발할 때:
- 각 AI 인스턴스는 서로의 컨텍스트를 공유하지 않음
- 상대방의 진행 상황을 git pull 없이 확인할 수 없음
- 의존성이 있는 태스크 간 대기 시간이 발생
- collab 작업 후 일반 작업으로의 전환이 번거로움

### 1.2 Solution: Contract-First Parallel Development

```
                    ┌─────────────────────┐
                    │  GitHub Issue Hub    │
                    │  (Coordination)      │
                    └──────┬──────────────┘
                           │
              ┌────────────┼────────────┐
              ▼            │            ▼
     ┌────────────┐        │     ┌────────────┐
     │ Dev A      │        │     │ Dev B      │
     │ Claude A   │        │     │ Claude B   │
     │            │        │     │            │
     │ .collab/   │        │     │ .collab/   │
     │ session    │        │     │ session    │
     │ .json      │        │     │ .json      │
     └─────┬──────┘        │     └─────┬──────┘
           │               │           │
           ▼               ▼           ▼
     feat/dev-a        contracts    feat/dev-b
     (branch)          (shared)     (branch)
```

### 1.3 핵심 원칙

1. **Contract First**: 인터페이스를 먼저 합의하고 커밋 → 구현은 각자 독립적으로
2. **Hub as Dashboard**: GitHub Issue = 실시간 상태판 (git pull 불필요)
3. **Clean Mode Toggle**: collab 모드 진입/복귀가 git stash처럼 깔끔
4. **Minimal Lock-in**: collab을 안 쓰는 동료도 평소처럼 작업 가능

### 1.4 Component Diagram

```
~/.claude/
├── skills/collab/
│   ├── SKILL.md                 # 메인 스킬 (서브커맨드 라우팅)
│   ├── references/
│   │   ├── DESIGN_SPEC.md       # 이 문서
│   │   ├── issue-template.md    # GitHub Issue 본문 템플릿
│   │   └── context-template.md  # DEV-X-CONTEXT.md 템플릿
│   └── scripts/
│       └── detect_session.sh    # Hook: 세션 감지
│
{project-root}/
├── .collab/                     # collab 세션 활성 시에만 존재
│   ├── session.json             # 로컬 세션 상태 (gitignored)
│   ├── WORKPLAN.md              # 전체 계획 (committed)
│   └── DEV-{id}-CONTEXT.md     # 개발자별 컨텍스트 (committed)
└── src/
    └── ...contracts...          # 실제 소스 트리 내 인터페이스
```

---

## 2. Session State Schema

### 2.1 .collab/ 디렉토리

프로젝트 루트에 생성. collab 세션이 종료되면 session.json만 삭제되고, 
WORKPLAN.md 등 공유 파일은 git에 남아 히스토리로 보존.

### 2.2 session.json (로컬 전용, gitignored)

```jsonc
{
  "$schema": "collab-session-v1",
  
  // 세션 식별
  "sessionId": "collab-20260413-order-feature",
  "created": "2026-04-13T10:00:00+09:00",
  "spec": "./docs/feature-spec.md",
  
  // Hub 정보
  "hub": {
    "type": "github",                    // "github" | "telegram" | "kakaowork"
    "github": {
      "repo": "myorg/myrepo",
      "issueNumber": 42
    }
  },
  
  // 내 정보
  "me": {
    "id": "A",
    "name": "wade",
    "branch": "feat/collab-dev-a"
  },
  
  // 협업자 정보
  "collaborators": [
    {
      "id": "B",
      "name": "jay",
      "branch": "feat/collab-dev-b"
    }
  ],
  
  // 모드 복귀용 상태 저장
  "restore": {
    "branch": "feature/my-other-work",
    "stashRef": "stash@{0}",            // null if no uncommitted changes
    "workingDir": "/Users/wade/projects/myapp"
  },
  
  // 인터페이스 계약 파일 목록 (소스 트리 내 경로)
  "contracts": [
    "src/domain/service/UserService.kt",
    "src/domain/service/OrderService.kt"
  ],
  
  // 내 태스크 목록
  "tasks": [
    {
      "id": "A-1",
      "title": "User entity 구현",
      "status": "done",                  // "pending" | "in-progress" | "done"
      "files": ["src/domain/model/User.kt"],
      "blockedBy": null
    },
    {
      "id": "A-2",
      "title": "UserRepository 구현",
      "status": "in-progress",
      "files": ["src/domain/repository/UserRepository.kt"],
      "blockedBy": null
    },
    {
      "id": "A-3",
      "title": "User API endpoint",
      "status": "pending",
      "files": ["src/api/UserController.kt"],
      "blockedBy": null
    }
  ],
  
  // 상대방 태스크 (참고용, status는 hub에서 동기화)
  "collaboratorTasks": [
    {
      "id": "B-1",
      "title": "Order entity 구현",
      "status": "done",
      "assignee": "B",
      "blockedBy": null
    },
    {
      "id": "B-3",
      "title": "Order API endpoint",
      "status": "pending",
      "assignee": "B",
      "blockedBy": "A-2"               // 의존성
    }
  ]
}
```

### 2.3 .collab/.gitignore

```gitignore
# 로컬 전용 - 커밋하지 않음
session.json
```

### 2.4 WORKPLAN.md (공유, committed)

```markdown
# Collab Workplan: [Feature Name]

## Spec
[원본 스펙 요약 또는 링크]

## Contracts
| File | Owner | Description |
|------|-------|-------------|
| src/domain/service/UserService.kt | shared | User 조회/생성 인터페이스 |
| src/domain/service/OrderService.kt | shared | 주문 처리 인터페이스 |

## Task Assignment

### Developer A
| ID | Task | Depends On | Files |
|----|------|-----------|-------|
| A-1 | User entity 구현 | - | src/domain/model/User.kt |
| A-2 | UserRepository 구현 | - | src/domain/repository/UserRepository.kt |
| A-3 | User API endpoint | - | src/api/UserController.kt |

### Developer B
| ID | Task | Depends On | Files |
|----|------|-----------|-------|
| B-1 | Order entity 구현 | - | src/domain/model/Order.kt |
| B-2 | OrderRepository 구현 | - | src/domain/repository/OrderRepository.kt |
| B-3 | Order API endpoint | A-2 | src/api/OrderController.kt |

## Dependency Graph
B-3 → A-2: OrderService.placeOrder에서 UserService.findById 호출 필요
```

### 2.5 DEV-{id}-CONTEXT.md (공유, committed)

```markdown
# Developer A Context

## 내 담당
- A-1: User entity 구현
- A-2: UserRepository 구현
- A-3: User API endpoint

## 작업 규칙
- contracts에 정의된 인터페이스를 구현
- contracts 파일을 단독 수정하지 않음 (합의 필요)
- 상대방 담당 파일(B-* files)을 직접 수정하지 않음

## 상대방 담당 (참고)
- B-1~B-3: Order 도메인 (jay 담당)

## 의존성
- 🟢 A-1, A-2, A-3: 독립 작업 가능
- 🟡 B-3이 A-2에 의존: A-2 완료 시 hub에 알림 필요

## Interface Contracts
- UserService.kt: findById, create
- OrderService.kt: placeOrder (B가 구현, A의 UserService 사용)
```

---

## 3. GitHub Issue Hub Adapter

### 3.1 Issue Lifecycle

```
/collab start → Issue 생성 (open)
                 ↓
              작업 진행 → 체크박스 업데이트 + 코멘트
                 ↓
/collab end  → Issue close
```

### 3.2 Issue 생성 (collab start)

**gh CLI 명령**:
```bash
gh issue create \
  --repo {repo} \
  --title "🤝 Collab: {feature_name}" \
  --label "collab-session" \
  --body "$(cat <<'EOF'
{issue_body}
EOF
)"
```

**Issue Body Template**:
```markdown
## 🤝 Collab Session

| Key | Value |
|-----|-------|
| **Spec** | {spec_path_or_link} |
| **Base** | `{base_branch}` |
| **Created** | {timestamp} |
| **Session ID** | `{session_id}` |

---

### 📋 Interface Contracts

{contracts_summary}

---

### 👤 Developer A — `{branch_a}`

- [ ] {task_A-1}
- [ ] {task_A-2}
- [ ] {task_A-3}

### 👤 Developer B — `{branch_b}`

- [ ] {task_B-1}
- [ ] {task_B-2}
- [ ] {task_B-3}

---

### 🔗 Dependencies

{dependency_list}

---

### 📊 Summary
- A: 0/{total_a} (0%)
- B: 0/{total_b} (0%)
- Blocked: {blocked_count}

---
_이 Issue는 `/collab` 스킬에 의해 자동 관리됩니다._
_마지막 업데이트: {timestamp}_
```

### 3.3 상태 조회 (collab status)

**gh CLI 명령**:
```bash
gh issue view {issue_number} --repo {repo} --json body,comments
```

**파싱 로직**:
1. Issue body에서 `- [x]`와 `- [ ]` 카운트
2. 각 Developer 섹션에서 진행률 계산
3. Dependencies 섹션에서 블로킹 상태 확인
4. 최근 코멘트에서 이벤트 히스토리 확인

### 3.4 태스크 완료 업데이트 (collab done)

**2단계 업데이트**:

Step 1 — Issue body 편집 (체크박스 체크):
```bash
# 현재 body를 가져와서 해당 태스크 체크박스를 [x]로 변경
gh issue view {issue_number} --repo {repo} --json body -q '.body' \
  | sed 's/- \[ \] {task_title}/- [x] {task_title}/' \
  | gh issue edit {issue_number} --repo {repo} --body-file -
```

Step 2 — 코멘트 추가 (이벤트 로그):
```bash
gh issue comment {issue_number} --repo {repo} --body "$(cat <<'EOF'
✅ **{dev_name}** completed `{task_id}`: {task_title}

{unblock_message}

📍 Branch `{branch}` pushed at {timestamp}
EOF
)"
```

**unblock_message 예시** (의존성 해소 시):
```
🔓 This unblocks:
- `{blocked_task_id}`: {blocked_task_title} (@{blocked_dev_name})
```

### 3.5 Summary 자동 업데이트

`collab done` 실행 시 Issue body의 Summary 섹션도 갱신:

```markdown
### 📊 Summary
- A: 2/4 (50%) ████░░░░
- B: 1/4 (25%) ██░░░░░░
- Blocked: 0
```

### 3.6 Issue 종료 (collab end)

```bash
gh issue comment {issue_number} --repo {repo} --body "$(cat <<'EOF'
🏁 **Collab session completed**

### Final Status
- A ({dev_a_name}): {a_done}/{a_total} tasks
- B ({dev_b_name}): {b_done}/{b_total} tasks

### Branches
- `{branch_a}` → merged to `{target_branch}`
- `{branch_b}` → merged to `{target_branch}`
EOF
)"

gh issue close {issue_number} --repo {repo}
```

---

## 4. Command Specifications

### 4.1 /collab (라우터)

사용자가 `/collab {subcommand} {args}` 입력 시 SKILL.md가 서브커맨드를 파싱하여 해당 로직 실행.

```
/collab start   → 4.2
/collab join    → 4.3
/collab status  → 4.4
/collab done    → 4.5
/collab sync    → 4.6
/collab end     → 4.7
/collab (없음)  → help 출력
```

### 4.2 /collab start

**입력**: `--spec <path> --developers <N> --repo <owner/repo> [--base <branch>]`

**전제조건**:
- git repo 내에서 실행
- `.collab/session.json`이 이미 존재하면 에러 ("이미 활성 세션이 있습니다")
- `gh` CLI 인증 확인

**실행 순서**:

```
1. PRE-FLIGHT CHECKS
   ├── git repo 확인
   ├── gh auth status 확인
   ├── 기존 세션 없음 확인
   └── uncommitted changes 확인 → stash

2. ANALYZE SPEC
   ├── spec 파일 읽기
   ├── 기능 단위로 분해
   ├── 인터페이스 경계 식별
   └── 의존성 분석

3. GENERATE PLAN
   ├── 인터페이스 계약 코드 생성 (실제 소스 파일)
   ├── N명에게 태스크 분배
   ├── WORKPLAN.md 생성
   ├── DEV-{id}-CONTEXT.md 생성
   └── 의존성 그래프 포함

4. SETUP GIT
   ├── contracts 파일 커밋 (main/base 브랜치에)
   ├── 각 개발자 브랜치 생성
   ├── .collab/ 디렉토리 생성
   ├── .collab/.gitignore 생성
   └── WORKPLAN.md, CONTEXT.md 커밋

5. CREATE HUB
   ├── GitHub Issue 생성 (body = 계획 + 체크리스트)
   └── Issue 번호 기록

6. SETUP LOCAL SESSION
   ├── session.json 생성 (내 역할 = A)
   ├── 내 브랜치로 checkout
   └── 출력: "상대방에게 전달: /collab join {issue_number}"

7. PUSH
   ├── base 브랜치 push (contracts)
   ├── 내 브랜치 push
   └── .collab/ 공유 파일 push
```

**출력 예시**:
```
✅ Collab session created!

📋 Plan: .collab/WORKPLAN.md
🔗 Hub: https://github.com/myorg/myrepo/issues/42
🌿 Your branch: feat/collab-dev-a

상대방에게 전달:
  /collab join 42 --repo myorg/myrepo --as B
```

### 4.3 /collab join

**입력**: `<issue_number> --repo <owner/repo> --as <dev_id> [--name <name>]`

**실행 순서**:

```
1. PRE-FLIGHT CHECKS
   ├── git repo 확인
   ├── 기존 세션 없음 확인
   └── uncommitted changes → stash

2. READ HUB
   ├── GitHub Issue 읽기
   ├── 계획, 태스크 분배, 의존성 파싱
   └── 내 역할(B) 확인

3. SETUP GIT
   ├── git fetch
   ├── base 브랜치 pull (contracts 포함)
   ├── 내 브랜치 checkout (이미 있으면 track)
   └── .collab/ 파일 가져오기

4. SETUP LOCAL SESSION
   ├── session.json 생성 (내 역할 = B)
   ├── Issue에 코멘트: "{name}이 Developer B로 참여"
   ├── Issue body에 Developer B 이름 업데이트
   └── 출력: 내 태스크 목록 + 시작 안내

5. UPDATE HUB
   └── Issue에 참여 알림 코멘트 추가
```

**출력 예시**:
```
✅ Joined collab session #42!

📋 Your tasks:
  ⬚ B-1: Order entity 구현
  ⬚ B-2: OrderRepository 구현
  ⬚ B-3: Order API endpoint (⚠️ blocked by A-2)

🔗 Hub: https://github.com/myorg/myrepo/issues/42
🌿 Your branch: feat/collab-dev-b
```

### 4.4 /collab status

**입력**: (없음)

**전제조건**: 활성 세션 존재 (.collab/session.json)

**실행 순서**:

```
1. READ LOCAL
   └── session.json 읽기

2. READ HUB
   ├── GitHub Issue body 읽기 (체크박스 파싱)
   ├── 최근 코멘트 확인 (이벤트 로그)
   └── 상대방 진행 상황 추출

3. COMPARE & REPORT
   ├── 내 로컬 상태와 hub 상태 비교
   ├── 블로킹 해소 여부 확인
   ├── 진행률 계산
   └── 표 형식으로 출력
```

**출력 형식**:
```
┌─────────────────────────────────────┐
│  Collab #42: 주문 기능 구현           │
│  Hub: github.com/myorg/myrepo/42    │
├─────────────────────────────────────┤
│  [A] wade (me)     ████░░░░ 2/4     │
│    ✅ A-1 User entity               │
│    ✅ A-2 UserRepository            │
│    🔄 A-3 User API endpoint        │
│    ⬚  A-4 User 단위 테스트          │
├─────────────────────────────────────┤
│  [B] jay           ██░░░░░░ 1/4     │
│    ✅ B-1 Order entity              │
│    🔄 B-2 OrderRepository          │
│    ⬚  B-3 Order API ⚡ unblocked!  │
│    ⬚  B-4 Order 단위 테스트         │
├─────────────────────────────────────┤
│  🔗 Dependencies: 0 blocked        │
│  📍 Last hub update: 2분 전         │
└─────────────────────────────────────┘
```

### 4.5 /collab done

**입력**: `<task_id> [--message <commit_msg>]`

**실행 순서**:

```
1. VALIDATE
   ├── task_id가 내 태스크인지 확인
   ├── 해당 태스크 파일에 변경사항이 있는지 확인
   └── (선택) 테스트 실행

2. UPDATE LOCAL
   ├── session.json에서 태스크 status → "done"
   └── 의존성 해소 대상 확인

3. GIT
   ├── 변경 파일 stage + commit
   └── git push

4. UPDATE HUB
   ├── Issue body 체크박스 체크
   ├── Summary 섹션 갱신
   ├── 코멘트: "✅ {task_id} 완료"
   └── 블로킹 해소 시: "🔓 {blocked_task} unblocked" 코멘트
```

### 4.6 /collab sync

**입력**: (없음)

**실행 순서**:

```
1. READ HUB
   └── 상대방 진행 상태 확인

2. GIT SYNC
   ├── git fetch --all
   ├── contracts 파일 변경 여부 체크
   │   └── 변경됨 → ⚠️ 경고 + diff 표시
   ├── base 브랜치 변경사항 rebase
   └── (선택) 상대방 브랜치에서 특정 커밋 cherry-pick

3. UPDATE LOCAL
   ├── session.json의 collaboratorTasks 상태 갱신
   └── 새로 unblocked된 태스크 알림

4. REPORT
   └── 동기화 결과 출력
```

### 4.7 /collab end

**입력**: `[--merge | --keep | --abort]`

**--merge (기본)**: 
```
1. VALIDATE
   ├── 내 태스크 전체 완료 확인
   │   └── 미완료 있으면 경고 + 확인 요청
   └── 미커밋 변경사항 확인

2. MERGE
   ├── 최종 push
   ├── (선택) integration 브랜치로 머지
   └── 머지 충돌 시 가이드 제공

3. UPDATE HUB
   ├── 코멘트: "🏁 {dev_name} completed all tasks"
   ├── 모든 개발자 완료 시 → Issue close
   └── 일부만 완료 시 → 상태만 업데이트

4. RESTORE
   ├── session.json의 restore 정보 읽기
   ├── 이전 브랜치로 checkout
   ├── stash pop (있으면)
   └── session.json 삭제

5. CLEANUP
   └── "일반 모드로 복귀했습니다" 출력
```

**--keep**:
```
1. session.json만 삭제 (일반 모드 복귀)
2. collab 브랜치는 유지
3. .collab/ 공유 파일 유지
4. 이전 브랜치로 checkout + stash pop
```

**--abort**:
```
1. 진행 중인 작업 보존 (브랜치 유지)
2. hub에 코멘트: "⚠️ {dev_name} left the session"
3. session.json 삭제
4. 이전 브랜치로 checkout + stash pop
```

---

## 5. Mode Detection & Hook

### 5.1 Hook Script

`~/.claude/hooks/collab/detect_session.sh`:

```bash
#!/bin/bash
# Collab 세션 감지 hook
# SessionStart 시 실행되어 활성 세션이 있으면 알림

SESSION_FILE=".collab/session.json"

if [ -f "$SESSION_FILE" ]; then
    SESSION_ID=$(python3 -c "import json; d=json.load(open('$SESSION_FILE')); print(d.get('sessionId','?'))" 2>/dev/null)
    MY_ID=$(python3 -c "import json; d=json.load(open('$SESSION_FILE')); print(d['me']['id'])" 2>/dev/null)
    MY_NAME=$(python3 -c "import json; d=json.load(open('$SESSION_FILE')); print(d['me']['name'])" 2>/dev/null)
    ISSUE=$(python3 -c "import json; d=json.load(open('$SESSION_FILE')); print(d['hub']['github']['issueNumber'])" 2>/dev/null)
    REPO=$(python3 -c "import json; d=json.load(open('$SESSION_FILE')); print(d['hub']['github']['repo'])" 2>/dev/null)
    
    TASK_TOTAL=$(python3 -c "import json; d=json.load(open('$SESSION_FILE')); print(len(d['tasks']))" 2>/dev/null)
    TASK_DONE=$(python3 -c "import json; d=json.load(open('$SESSION_FILE')); print(len([t for t in d['tasks'] if t['status']=='done']))" 2>/dev/null)
    
    echo "[COLLAB MODE ACTIVE]"
    echo "Session: $SESSION_ID"
    echo "Role: Developer $MY_ID ($MY_NAME)"
    echo "Hub: https://github.com/$REPO/issues/$ISSUE"
    echo "Progress: $TASK_DONE/$TASK_TOTAL tasks done"
    echo ""
    echo "Commands: /collab status | /collab done <id> | /collab sync | /collab end"
    echo ""
    echo "RULES:"
    echo "- Only work on your assigned tasks (Developer $MY_ID)"
    echo "- Do not modify contract files without agreement"
    echo "- Do not modify files assigned to other developers"
    echo "- Run /collab done <id> when a task is complete"
fi
```

### 5.2 settings.json Hook 등록

```json
{
  "hooks": {
    "SessionStart": [
      {
        "hooks": [
          {
            "type": "command",
            "command": "~/.claude/hooks/collab/detect_session.sh",
            "timeout": 5
          }
        ]
      }
    ]
  }
}
```

### 5.3 CLAUDE.md 조건부 지시 (프로젝트 레벨)

`/collab start` 실행 시 프로젝트의 `.claude/CLAUDE.md`에 다음을 추가:

```markdown
## Collab Mode Rules

When `.collab/session.json` exists in the project root:

1. Read session.json at the start of each task to understand your role
2. Only modify files listed in your task assignments
3. Never modify files in contracts list without explicit agreement
4. Never modify files assigned to other developers
5. When completing a task, run `/collab done <task_id>`
6. When you need to check on collaborator progress, run `/collab status`
7. When you need the latest code from collaborators, run `/collab sync`
```

---

## 6. Git Workflow

### 6.1 Branch Strategy

```
main (or base branch)
  │
  ├── commit: "collab: add interface contracts for {feature}"
  │     └── contracts 파일 추가
  │
  ├── commit: "collab: add workplan and dev contexts"
  │     └── .collab/WORKPLAN.md, DEV-*.md
  │
  ├── feat/collab-dev-a (Developer A)
  │     ├── commit: "feat(user): implement User entity"
  │     ├── commit: "feat(user): implement UserRepository"
  │     └── commit: "feat(user): add User API endpoint"
  │
  └── feat/collab-dev-b (Developer B)
        ├── commit: "feat(order): implement Order entity"
        ├── commit: "feat(order): implement OrderRepository"
        └── commit: "feat(order): add Order API endpoint"
```

### 6.2 Contract Management

**계약 변경 프로토콜**:
1. 계약 변경이 필요하면 `/collab sync` 전에 상대방에게 알림
2. hub에 코멘트: "⚠️ Contract change proposed: {description}"
3. 양쪽 합의 후 base 브랜치에서 변경 + push
4. 양쪽 모두 `/collab sync`로 반영

### 6.3 Merge Strategy

**collab end --merge 시**:

```
Option A: Squash merge (기본, 깔끔한 히스토리)
  feat/collab-dev-a → main (squash)
  feat/collab-dev-b → main (squash)

Option B: Merge commit (상세 히스토리 보존)
  feat/collab-dev-a → main (merge)
  feat/collab-dev-b → main (merge)

Option C: Rebase (linear history)
  feat/collab-dev-a → rebase onto main → fast-forward
  feat/collab-dev-b → rebase onto main → fast-forward
```

### 6.4 Conflict Prevention

- **File Ownership**: WORKPLAN.md에 파일 소유권 명시 → 같은 파일 동시 수정 방지
- **Contract Freeze**: 계약 파일은 단독 수정 금지
- **Periodic Sync**: `/collab sync`로 base 변경사항 주기적 반영

---

## 7. Error Handling & Edge Cases

### 7.1 세션 시작 실패

| 상황 | 대응 |
|------|------|
| git repo가 아님 | 에러: "git 저장소에서 실행해주세요" |
| gh 미인증 | 에러: "gh auth login을 먼저 실행해주세요" |
| 이미 활성 세션 존재 | 에러: "/collab end로 기존 세션을 먼저 종료해주세요" |
| uncommitted changes | 자동 stash → restore에 stashRef 기록 |
| spec 파일 없음 | 에러: "--spec 경로를 확인해주세요" |

### 7.2 작업 중 문제

| 상황 | 대응 |
|------|------|
| 상대방 브랜치와 충돌 | `/collab sync` 시 conflict 가이드 제공 |
| 계약 파일이 변경됨 | `/collab sync` 시 경고 + diff 표시 |
| 상대방이 세션 이탈 | hub 코멘트로 알림, 남은 사람은 계속 작업 가능 |
| GitHub API 실패 | 로컬 session.json 기반으로 fallback |
| 잘못된 task_id | 에러: "유효한 태스크 ID가 아닙니다" |

### 7.3 종료 시 문제

| 상황 | 대응 |
|------|------|
| 미완료 태스크 있는데 end | 경고 + 확인 요청 ("정말 종료하시겠습니까?") |
| stash pop 충돌 | 경고 + 수동 해결 안내 |
| 이전 브랜치가 삭제됨 | main으로 checkout + 알림 |
| merge conflict | conflict 파일 목록 + 해결 가이드 |

### 7.4 비정상 복구

세션 상태가 꼬였을 때:
```bash
# 수동 복구
rm .collab/session.json          # 세션 강제 종료
git checkout {원래_브랜치}         # 브랜치 복귀
git stash pop                     # 작업 복원 (있으면)
```

---

## 8. Future Hub Extensions

### 8.1 Telegram Hub (Phase 2)

```jsonc
// session.json hub 설정
"hub": {
  "type": "telegram",
  "telegram": {
    "botToken": "${TELEGRAM_BOT_TOKEN}",  // 환경변수 참조
    "chatId": "-100123456",
    "pinnedMessageId": 12345
  }
}
```

**API 호출**: `curl` 기반 Telegram Bot API
- `sendMessage` → 초기 메시지 + pin
- `editMessageText` → 핀 메시지 업데이트 (상태)
- `sendMessage` (reply) → 이벤트 알림

### 8.2 KakaoWork Hub (Phase 3)

```jsonc
"hub": {
  "type": "kakaowork",
  "kakaowork": {
    "webhookUrl": "${KAKAOWORK_WEBHOOK_URL}",
    "channelId": "channel_id"
  }
}
```

**API 호출**: Webhook 기반
- POST webhook → 메시지 전송 (Block Kit 형식)
- 상태 조회는 로컬 session.json + hub 마지막 메시지 기반

---

## 9. Implementation Priority

| Phase | 구현 대상 | 의존성 |
|-------|----------|--------|
| 0 | SKILL.md + detect_session hook | - |
| 1 | /collab start (plan 생성 + GitHub Issue) | Phase 0 |
| 2 | /collab join | Phase 1 |
| 3 | /collab status + /collab done | Phase 2 |
| 4 | /collab sync | Phase 3 |
| 5 | /collab end (모드 복귀) | Phase 3 |
| 6 | Telegram hub | Phase 5 |
| 7 | KakaoWork hub | Phase 5 |
