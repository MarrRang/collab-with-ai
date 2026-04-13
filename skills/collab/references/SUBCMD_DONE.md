# /collab done

내가 담당한 태스크 하나의 완료를 보고한다.
**로컬 status 갱신 + git commit/push + hub 업데이트**를 한 번에 수행.

## 인자

```
/collab done <task_id> [--message <commit_msg>] [--no-commit]
```

| 인자 | 필수 | 설명 |
|------|------|------|
| `<task_id>` | ✅ | 내 태스크 ID (예: `A-2`) |
| `--message <msg>` | ❌ | 커밋 메시지. 없으면 LLM이 작성 |
| `--no-commit` | ❌ | git commit 생략 (이미 커밋된 경우) |

## 사전 검증

- [x] 활성 세션 존재
- [x] task_id가 내 tasks 목록에 있음
- [x] task의 현재 status가 `"done"`이 아님

## 실행 단계

### 1. 태스크 정보 조회

```bash
TASK_JSON=$(skills/collab/scripts/session.sh get \
    '.tasks[] | select(.id == "'$TASK_ID'")')

TASK_TITLE=$(echo "$TASK_JSON" | jq -r '.title')
TASK_FILES=$(echo "$TASK_JSON" | jq -r '.files | join(" ")')
```

### 2. 변경사항 확인

```bash
if ! $NO_COMMIT; then
    if [ -z "$(git status --porcelain)" ]; then
        echo "⚠️ 커밋할 변경사항이 없습니다."
        read -p "그래도 done으로 표시하시겠습니까? [y/N] " yn
        [[ "$yn" =~ ^[Yy]$ ]] || exit 0
    fi
fi
```

### 3. (선택) 테스트 실행

프로젝트에 표준 테스트 명령이 있으면 실행. 없으면 생략.

설정된 명령 우선순위:
1. `.collab/test_command.txt` (사용자가 지정)
2. `package.json`의 `test` 스크립트
3. `pytest`, `cargo test`, `gradlew test` 등 자동 감지

테스트 실패 시 사용자에게 진행 여부 확인.

### 4. Git 작업

```bash
if ! $NO_COMMIT; then
    git add -A   # 또는 $TASK_FILES 만

    if [ -z "$COMMIT_MSG" ]; then
        # LLM이 git diff --staged를 보고 생성
        COMMIT_MSG="feat({domain}): {what} ({task_id})"
    fi

    git commit -m "$COMMIT_MSG"
fi

git push origin "$(git rev-parse --abbrev-ref HEAD)"
```

### 5. 로컬 session.json 갱신

```bash
skills/collab/scripts/session.sh task-done "$TASK_ID"
```

### 6. 의존성 해소 분석

내 task가 완료되면서 상대방의 어떤 태스크가 unblock되는지 확인:

```bash
UNBLOCKED=$(skills/collab/scripts/session.sh get \
    '[.collaboratorTasks[] | select(.blockedBy == "'$TASK_ID'") | {id, title, assignee}]')
```

### 7. Hub 업데이트

#### 7-1. body에서 체크박스 체크

```bash
skills/collab/scripts/hub.sh check-task "$TASK_TITLE"
```

#### 7-2. Summary 섹션 갱신

Hub body를 가져와서:
- A_done, A_total, B_done, B_total 재계산
- progress bar 갱신
- "마지막 업데이트" 시각 갱신

```bash
BODY=$(skills/collab/scripts/hub.sh view)
# python으로 Summary 섹션만 교체
NEW_BODY=$(python3 update_summary.py <<< "$BODY")
echo "$NEW_BODY" > /tmp/updated_body.md
skills/collab/scripts/hub.sh edit-body /tmp/updated_body.md
```

> 참고: hub=git의 경우 check-task와 edit-body가 각각 git commit을 만든다.
> 한 번에 묶고 싶다면 hub_git.sh에 atomic 옵션 추가 가능 (Phase 2).

#### 7-3. 코멘트 추가

```markdown
✅ **{my_name}** completed `{task_id}`: {task_title}

🔓 This unblocks:
- `B-3` (Order API endpoint) — @{B_name}

📍 Branch `{my_branch}` pushed at {timestamp}
```

unblocks가 없으면 그 줄 생략.

```bash
skills/collab/scripts/hub.sh comment /tmp/comment.md
```

### 8. 완료 메시지

```
✅ A-2 완료!

  Title: UserRepository 구현
  Files: src/domain/repository/UserRepository.kt
  Commit: feat(user): implement UserRepository (A-2)
  Push:  feat/collab-dev-a → origin

🔓 다음 태스크가 unblock 되었습니다:
  - B-3 (Order API endpoint) → jay에게 알림 전송됨

📊 진행률:
  [A] wade (me)  ████░░░░ 2/4
  [B] jay        ██░░░░░░ 1/4

다음 추천:
  - 다음 태스크: A-3 시작
  - /collab status 로 전체 상황 보기
```

## 에러 처리

| 상황 | 메시지 |
|------|--------|
| task_id가 내 것이 아님 | "{task_id}는 Developer {other_id}의 태스크입니다" |
| task가 이미 done | "{task_id}는 이미 완료 처리되었습니다" |
| git push 실패 | "Push 실패: {error}. /collab sync 후 재시도하세요" |
| Hub 갱신 실패 | "Hub 업데이트 실패. 로컬 상태는 갱신됨. /collab sync로 재시도" |
| 테스트 실패 | "테스트 실패. 그래도 진행하시겠습니까? [y/N]" |

## Idempotency

같은 `task_id`로 두 번 호출되면:
- 1번째: 정상 처리
- 2번째: "이미 완료됨" 메시지 + exit 0 (no-op)

이렇게 해서 hub 갱신이 중간에 실패해도 재실행 가능.
