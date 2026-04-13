# /collab start

새 collab 세션을 시작한다. **1명이 실행**하고, 다른 사람들은 `/collab join`으로 참여한다.

## 인자

```
/collab start --spec <path> --developers <N> [--hub git|github] [--repo <owner/repo>] [--base <branch>] [--name <name>]
```

| 인자 | 필수 | 설명 |
|------|------|------|
| `--spec <path>` | ✅ | spec 파일 경로 또는 URL |
| `--developers <N>` | ✅ | 참여 인원 수 (2 이상) |
| `--hub <type>` | ❌ | `git` (default) \| `github` |
| `--repo <owner/repo>` | (hub=github 시 필수) | GitHub repo |
| `--base <branch>` | ❌ | 기준 브랜치 (default: 현재 브랜치) |
| `--name <name>` | ❌ | 내 이름 (default: `git config user.name`) |

### Hub 선택 가이드

| 상황 | 추천 |
|------|------|
| GitHub repo + 외부 가시성 원함 | `--hub github` |
| 사내 git / GitLab / Bitbucket | `--hub git` (default) |
| gh CLI 인증이 안 된 환경 | `--hub git` |
| commit 히스토리에 collab 노이즈 싫음 | `--hub github` |

기본은 `git` — 의존성이 적고 모든 git 호스팅에서 동작.

## 사전 검증

- [x] git repo 내에서 실행
- [x] `--hub github` 시 gh CLI 인증됨
- [x] `.collab/session.json`이 **없어야** 함
- [x] spec 파일이 존재함
- [x] 현재 브랜치가 base와 동일하거나 base에서 fast-forward 가능

## 실행 단계

### 1. 사용자 확인 (Interactive)

```
Spec   : ./docs/feature-spec.md
Hub    : git (docs/collab/{session_id}/)
Base   : main
Devs   : 2명 (A, B)
You    : Developer A (wade)

이대로 진행하시겠습니까? [Y/n]
```

`--hub github`이면:
```
Hub    : github (myorg/myrepo Issue)
```

### 2. 세션 ID 생성 + stash

```bash
SESSION_ID="collab-$(date +%Y%m%d-%H%M%S)-{slug}"
STASH_REF=$(skills/collab/scripts/git_helpers.sh stash-if-needed "collab: auto-stash before start ($SESSION_ID)")
# STASH_REF는 변경사항이 없으면 빈 문자열, 있으면 "stash@{0}" 같은 형태
```

> 자동 stash는 사용자에게 안내하고, `/collab end` 시 자동 복원하지 않음 (수동).

### 3. Spec 분석 → 계획 생성

LLM(나)이 spec을 읽고:

1. **핵심 기능 도메인 식별** (예: User, Order)
2. **인터페이스 경계 식별** → contracts 후보 도출
3. **각 도메인을 개발자에게 분배** (가능한 한 독립적으로)
4. **의존성 그래프 작성**

결과를 사용자에게 검토받은 뒤 다음을 생성.

#### 3-1. Interface Contracts

각 contract는 **실제 소스 트리 내**의 인터페이스 파일이다 (e.g. `src/domain/service/UserService.kt`).
파일을 생성하고 base 브랜치에 커밋할 준비.

#### 3-2. WORKPLAN.md (`.collab/WORKPLAN.md`)

```markdown
# Collab Workplan: {feature_name}

## Spec
{spec_summary_or_link}

## Contracts
| File | Purpose |
|------|---------|
| {path} | {description} |

## Task Assignment

### Developer A
| ID | Task | Files | Depends On |
|----|------|-------|------------|
| A-1 | {title} | {files} | - |

### Developer B
...

## Dependency Graph
- B-3 → A-2: ...
```

#### 3-3. DEV-{id}-CONTEXT.md

각 개발자별로 `.collab/DEV-A-CONTEXT.md`, `.collab/DEV-B-CONTEXT.md` 생성.

### 4. Git 셋업

```bash
# .collab/ 디렉토리 + .gitignore
skills/collab/scripts/session.sh ensure-gitignore

# Hub가 git이면 docs/collab/{sid}/ 디렉토리도 준비
if [ "$HUB_TYPE" = "git" ]; then
    HUB_DIR="docs/collab/$SESSION_ID"
    mkdir -p "$HUB_DIR"
fi

# base 브랜치에 contracts + .collab/공유 파일 + (hub=git이면) docs/ 커밋
git checkout "$BASE_BRANCH"
git add {contract_files}
git add .collab/WORKPLAN.md .collab/DEV-*-CONTEXT.md .collab/.gitignore
[ "$HUB_TYPE" = "git" ] && git add "$HUB_DIR"
git commit -m "collab: add contracts + workplan for $SESSION_ID"

# 각 개발자 브랜치 생성
for dev in A B C ...; do
    git branch "feat/collab-dev-$dev"
done

# push
git push origin "$BASE_BRANCH" "feat/collab-dev-a" "feat/collab-dev-b"
```

### 5. Hub 초기화

`hub.sh` 라우터가 적절한 어댑터를 호출.

#### 5-1. Hub body 작성

`references/ISSUE_TEMPLATE.md`의 형식으로 body를 임시 파일에 저장.
(template은 GitHub Issue body와 STATUS.md 둘 다에 그대로 사용 가능)

#### 5-2. Hub 생성 (어댑터 호출)

```bash
# git hub의 경우
COLLAB_HUB_TYPE=git \
COLLAB_HUB_GIT_DIR="$HUB_DIR" \
    skills/collab/scripts/hub.sh create "🤝 Collab: {feature}" /tmp/collab-body.md
# → 출력: $SESSION_ID (git hub의 경우 디렉토리 이름)

# github hub의 경우
COLLAB_HUB_TYPE=github \
COLLAB_HUB_GITHUB_REPO="$REPO" \
    skills/collab/scripts/hub.sh create "🤝 Collab: {feature}" /tmp/collab-body.md
# → 출력: 42 (Issue 번호)
```

### 6. session.json 생성

```jsonc
{
  "$schema": "collab-session-v1",
  "sessionId": "$SESSION_ID",
  "created": "$(iso8601)",
  "spec": "$SPEC_PATH",
  "baseBranch": "$BASE_BRANCH",
  "hub": {
    "type": "git",                      // 또는 "github"
    "git": { "directory": "$HUB_DIR" }  // git일 때
    // "github": { "repo": "...", "issueNumber": 42 }  // github일 때
  },
  "me": { "id": "A", "name": "$NAME", "branch": "feat/collab-dev-a" },
  "collaborators": [{ "id": "B", "name": null, "branch": "feat/collab-dev-b" }],
  "stash": { "ref": "$STASH_REF or null" },
  "contracts": [...],
  "tasks": [...],
  "collaboratorTasks": [...]
}
```

```bash
skills/collab/scripts/session.sh init "$(cat /tmp/collab-session.json)"
git checkout "feat/collab-dev-a"
```

### 7. 완료 메시지

```
✅ Collab session created!

Session ID: collab-20260413-103045-order
Hub       : git (docs/collab/collab-20260413-103045-order/STATUS.md)
Branch    : feat/collab-dev-a (current)

상대방에게 전달:
  /collab join collab-20260413-103045-order --as B [--name 이름]

(GitHub Issue hub인 경우)
  /collab join 42 --repo myorg/myrepo --as B [--name 이름]

다음 단계:
  - 내 태스크: A-1, A-2, A-3
  - /collab status 로 진행 확인
  - 태스크 완료 시 /collab done <task_id>

{stash_notice}
```

`{stash_notice}`: stash가 있으면:
```
💡 시작 시 자동 stash됨: stash@{0}
   /collab end 후 git stash pop 으로 복원 가능
```

## 에러 처리

| 상황 | 메시지 | 동작 |
|------|--------|------|
| 활성 세션 존재 | "이미 활성 세션이 있습니다 (.collab/session.json)" | exit 1 |
| spec 파일 없음 | "--spec 경로를 확인하세요" | exit 1 |
| `--hub github` + gh 미인증 | "gh auth login 실행 필요" | exit 1 |
| Hub 생성 실패 | "Hub 생성 실패: {error}" | rollback (stash pop, 브랜치 정리), exit 1 |
| 사용자 거부 | "취소되었습니다" | exit 0, 변경 없음 |

## Rollback 정책

Step 4 이후 실패 시:
- 생성된 브랜치 삭제 (push 전이라면)
- session.json 삭제
- (Hub=github) Issue close 시도
- (Hub=git) docs/collab/{sid}/ 삭제
- stash가 있었다면 사용자에게 안내 (자동 pop은 안 함)
