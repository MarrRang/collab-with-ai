# /collab join

기존 collab 세션에 **참여**한다. `/collab start`가 만든 세션의 식별자를 받아 자기 환경을 세팅.

## 인자

```
# Hub=git (default)
/collab join <session_id> --as <id> [--name <name>] [--hub-dir <path>]

# Hub=github
/collab join <issue_number> --repo <owner/repo> --as <id> [--name <name>] --hub github
```

| 인자 | 필수 | 설명 |
|------|------|------|
| `<session_id>` 또는 `<issue_number>` | ✅ | session ID (git) 또는 Issue 번호 (github) |
| `--as <id>` | ✅ | 내 역할 ID (B, C 등) |
| `--name <name>` | ❌ | 내 이름 (default: `git config user.name`) |
| `--hub <type>` | ❌ | `git` (default) \| `github` |
| `--repo <owner/repo>` | (hub=github 시 필수) | GitHub repo |
| `--hub-dir <path>` | ❌ | 비표준 경로일 때 직접 지정 (default: `docs/collab/{session_id}`) |

## 사전 검증

- [x] git repo 내 실행
- [x] `.collab/session.json`이 **없어야** 함
- [x] (hub=github) gh CLI 인증됨

## 실행 단계

### 1. Hub에서 세션 정보 읽기

#### Git hub의 경우

```bash
git fetch --all --quiet
git checkout {기본 브랜치 또는 base 추정}
git pull --ff-only

HUB_DIR="${HUB_DIR_OPT:-docs/collab/$SESSION_ID}"
[ -f "$HUB_DIR/STATUS.md" ] || die "STATUS.md를 찾을 수 없습니다: $HUB_DIR"
[ -f "$HUB_DIR/ARCHIVED" ] && die "이미 종료된 세션입니다."

BODY=$(cat "$HUB_DIR/STATUS.md")
```

#### GitHub Issue hub의 경우

```bash
BODY=$(skills/collab/scripts/hub_github.sh view "$REPO" "$ISSUE")
```

### 2. STATUS/Issue body에서 세션 정보 파싱

다음 항목을 본문에서 추출:

- `Spec`
- `Base` 브랜치
- `Session ID`
- `Contracts` 목록
- 각 Developer 섹션의 태스크 목록
- 내 ID에 해당하는 브랜치명
- Dependencies

### 3. 사용자 확인

```
Session: collab-20260413-order
Hub    : git (docs/collab/collab-20260413-order/)
Base   : main
Spec   : ./docs/feature-spec.md
Your role: Developer B (jay)
Branch : feat/collab-dev-b

Your tasks:
  ⬚ B-1: Order entity 구현
  ⬚ B-2: OrderRepository 구현
  ⬚ B-3: Order API endpoint (⚠️ blocked by A-2)

이대로 참여하시겠습니까? [Y/n]
```

### 4. 현재 상태 stash

```bash
STASH_REF=$(skills/collab/scripts/git_helpers.sh stash-if-needed "collab: auto-stash before join ($SESSION_ID)")
```

### 5. Git 셋업

```bash
# base 브랜치 이미 최신화됨 (Step 1)

# 내 브랜치 checkout (있으면 track, 없으면 생성)
MY_BRANCH="feat/collab-dev-{my_id}"
if git show-ref --verify --quiet "refs/remotes/origin/$MY_BRANCH"; then
    git checkout -t "origin/$MY_BRANCH"
elif git show-ref --verify --quiet "refs/heads/$MY_BRANCH"; then
    git checkout "$MY_BRANCH"
else
    git checkout -b "$MY_BRANCH" "$BASE_BRANCH"
    git push -u origin "$MY_BRANCH"
fi
```

### 6. session.json 생성

`SUBCMD_START.md`와 동일한 스키마. 단:
- `me.id`는 사용자가 지정한 ID
- `tasks`, `collaboratorTasks`는 본문에서 파싱
- `stash.ref`는 Step 4의 결과
- `hub.type` 등은 사용한 hub에 맞게

```bash
skills/collab/scripts/session.sh init "$(cat /tmp/collab-session.json)"
```

### 7. Hub 갱신 (참여 알림)

#### 7-1. STATUS/Issue body의 내 슬롯에 이름 추가

본문에서:
```
- 변경 전: ### 👤 Developer B — `feat/collab-dev-b` (unassigned)
- 변경 후: ### 👤 Developer B — `feat/collab-dev-b` (jay)
```

```bash
# 갱신된 body를 임시 파일에 저장 후
skills/collab/scripts/hub.sh edit-body /tmp/updated_body.md
```

#### 7-2. 참여 코멘트 추가

```bash
cat > /tmp/comment.md <<EOF
👋 **{my_name}** joined as Developer **{my_id}**.

Branch \`{my_branch}\` is ready.
EOF

skills/collab/scripts/hub.sh comment /tmp/comment.md
```

### 8. 완료 메시지

```
✅ Joined collab session!

Session ID: collab-20260413-order
Hub       : git (docs/collab/collab-20260413-order/)
Branch    : feat/collab-dev-b (current)

📋 Your tasks:
  ⬚ B-1: Order entity 구현
  ⬚ B-2: OrderRepository 구현
  ⬚ B-3: Order API endpoint ⚠️ blocked by A-2

다음 단계:
  - 독립 태스크부터 시작 (B-1, B-2)
  - /collab status 로 진행 확인
  - 의존성 해소되면 /collab sync로 코드 가져오기

{stash_notice if any}
```

## 에러 처리

| 상황 | 메시지 |
|------|--------|
| 활성 세션 존재 | "이미 활성 세션이 있습니다. /collab end 먼저 실행" |
| Session/Issue 미존재 | "세션을 찾을 수 없습니다: {ref}" |
| 이미 종료됨 | "ARCHIVED 마커 발견 — 종료된 세션입니다" / "Issue가 closed 상태입니다" |
| `--as` ID가 이미 배정됨 | "Developer X는 이미 {name}이 맡고 있습니다" |
| repo 권한 없음 | "Repo 접근 권한이 없습니다" |
