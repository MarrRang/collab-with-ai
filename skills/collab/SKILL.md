---
name: collab
description: 2명 이상의 개발자가 각자의 Claude Code(또는 Gemini)로 하나의 기능을 병렬 분담 개발할 수 있게 해주는 스킬. GitHub Issue를 coordination hub로 사용하여 git pull 없이 진행 상황을 공유하고, contract-first 방식으로 의존성 대기를 최소화한다. 모드 토글 방식으로 collab 종료 시 원래 작업 상태로 매끄럽게 복귀한다.
trigger: /collab
allowed-tools: [Read, Write, Edit, Bash, Glob, Grep]
---

# /collab — 다중 개발자 병렬 협업

여러 명의 개발자가 각자의 Claude Code(또는 Gemini)로 **하나의 기능을 병렬 분담 개발**할 수 있게 한다.

## 핵심 가치

1. **Contract First** — 인터페이스를 먼저 합의하고 커밋. 구현은 각자 독립적으로.
2. **GitHub Issue Hub** — 진행 상황을 git pull 없이 실시간 확인.
3. **Mode Toggle** — collab 모드 OFF로 전환 (브랜치/파일은 그대로 유지, 자유 작업 가능).

## Usage

```
/collab help                                                              # 도움말
/collab start --spec <path> --developers <N> [--hub git|github] [--repo <owner/repo>]
                                                                          # 세션 시작
/collab join <session_id_or_issue_number> --as <id> [--hub git|github] [--repo <owner/repo>]
                                                                          # 세션 참여
/collab status                                                            # 진행 상황 확인
/collab done <task_id> [--message <commit_msg>]                           # 태스크 완료 보고
/collab sync                                                              # 상대방 변경사항 가져오기
/collab end                                                               # collab 모드 해제 (브랜치는 그대로 유지)
```

## Hub 종류

| Hub | 의존성 | 동작 환경 | 용도 |
|-----|--------|-----------|------|
| `git` (default) | git만 | GitHub/GitLab/Bitbucket/사내 git | 가벼운 시작, 의존성 최소 |
| `github` | git + gh CLI | GitHub | Issue로 외부 가시성 확보 |

## When to Use

- 2명 이상이 같은 기능을 분담 개발할 때
- 페어 코딩 없이도 병렬 진행하고 싶을 때
- 진행 상황을 메신저/회의 없이 비동기로 공유하고 싶을 때

## What You Must Do When Invoked

호출될 때 다음 순서를 따른다.

### Step 1 — 인자 파싱

사용자 입력에서 **첫 번째 단어를 subcommand**로 추출한다.

```
/collab                       → subcommand = "help"
/collab help                  → subcommand = "help"
/collab start --spec ...      → subcommand = "start", args = "--spec ..."
/collab join collab-...       → subcommand = "join", args = "collab-..."
/collab status                → subcommand = "status"
/collab done A-2              → subcommand = "done", args = "A-2"
/collab sync                  → subcommand = "sync"
/collab end                   → subcommand = "end"
```

알 수 없는 subcommand면 help를 출력하고 종료.

### Step 2 — 사전 검증

모든 subcommand 공통:

```bash
# git repo 확인
git rev-parse --git-dir > /dev/null 2>&1 || {
    echo "❌ git 저장소가 아닙니다."
    exit 1
}

# 의존성 확인
for cmd in gh jq python3; do
    command -v $cmd > /dev/null || {
        echo "❌ $cmd가 설치되어 있지 않습니다."
        exit 1
    }
done
```

`--hub github`을 지정한 경우에만 gh 인증 확인:

```bash
if [ "$HUB_TYPE" = "github" ]; then
    gh auth status > /dev/null 2>&1 || {
        echo "❌ --hub github 사용 시 gh CLI 인증이 필요합니다. 'gh auth login' 실행하세요."
        exit 1
    }
fi
```

기본값(`--hub git`)은 gh CLI가 필요 없다.

### Step 3 — 세션 상태 검증

```bash
SESSION_FILE=".collab/session.json"
SESSION_ACTIVE=false
[ -f "$SESSION_FILE" ] && SESSION_ACTIVE=true
```

| Subcommand | 세션 요구사항 |
|------------|---------------|
| `help` | 무관 |
| `start` | 세션이 **없어야** 함 (있으면 에러) |
| `join`  | 세션이 **없어야** 함 (있으면 에러) |
| `status` | 세션이 **있어야** 함 |
| `done`   | 세션이 **있어야** 함 |
| `sync`   | 세션이 **있어야** 함 |
| `end`    | 세션이 **있어야** 함 |

조건이 맞지 않으면 명확한 에러 메시지 출력.

### Step 4 — Subcommand 실행

각 subcommand의 상세 동작은 references/ 폴더의 해당 파일에 있다.
**해당 파일을 Read 한 뒤** 명세대로 수행한다.

| Subcommand | Reference 파일 |
|------------|----------------|
| `help`   | (이 SKILL.md의 마지막 섹션) |
| `start`  | `references/SUBCMD_START.md` |
| `join`   | `references/SUBCMD_JOIN.md` |
| `status` | `references/SUBCMD_STATUS.md` |
| `done`   | `references/SUBCMD_DONE.md` |
| `sync`   | `references/SUBCMD_SYNC.md` |
| `end`    | `references/SUBCMD_END.md` |

reference 파일의 의사코드/스크립트는 그대로 따라 실행한다. 자체 판단으로 단계를 건너뛰지 않는다.

---

## Architecture (요약)

```
[Spec/기획서]
      │
      ▼ /collab start --hub git (기본) 또는 --hub github
┌─────────────────────────┐         ┌──────────────────────────────┐
│ contracts 코드           │ ──push──┤ Hub:                          │
│ WORKPLAN.md             │         │  git → docs/collab/{sid}/STATUS.md │
│ 태스크 분배              │         │  github → Issue #42              │
└─────────────────────────┘         └────────────┬─────────────────┘
      │                                          │
      ▼ git push base + branches                 │ /collab join {ref}
   feat/dev-a                                    │ (다른 사람)
   feat/dev-b  ◄────────────── 다른 사람 ──────┘
      │
      ▼ 각자 작업
   /collab done <id> ──update──► Hub의 체크박스
   /collab status   ◄──read──── Hub body
   /collab sync     ──fetch──► 상대방 코드
      │
      ▼
   /collab end ─────► collab 모드 해제 (브랜치 그대로, 자유 작업 가능)
```

세부 설계는 `references/DESIGN_SPEC.md` 참조.

---

## Session State

```
{project-root}/
└── .collab/
    ├── session.json           # 로컬 전용 (gitignored)
    ├── WORKPLAN.md            # 공유 (committed)
    └── DEV-{id}-CONTEXT.md    # 공유 (committed)
```

`session.json` 스키마는 `references/SESSION_SCHEMA.md` 참조.

---

## Help Text

`/collab help` 또는 `/collab` (인자 없음)일 때 다음을 출력한다:

```
collab — 다중 개발자 병렬 협업 (v0.1.0)

사용법:
  /collab start --spec <path> --developers <N> [--hub git|github] [--repo <owner/repo>]
                    새 collab 세션 시작 (1명이 실행)

  /collab join <session_id_or_issue_number> --as <dev_id> [--hub git|github] [--repo <owner/repo>]
                    기존 세션 참여 (다른 사람이 실행)

  /collab status    진행 상황 확인 (git pull 불필요)
  /collab done <task_id> [--message <msg>]
                    태스크 완료 → Issue 자동 갱신
  /collab sync      상대방 변경사항 가져오기
  /collab end       collab 모드 해제 (브랜치는 그대로 유지, 자유 작업 가능)
  /collab help      이 도움말

핵심 원칙:
  1. Contract First — 인터페이스를 먼저 합의하고 커밋
  2. GitHub Issue Hub — git pull 없이 진행 상황 공유
  3. Mode Toggle — collab 모드 OFF (브랜치는 그대로 유지)

문서:
  https://github.com/MarrRang/collab-with-ai
```
