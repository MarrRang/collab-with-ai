# /collab sync

상대방의 변경사항을 내 환경으로 가져온다.
**git fetch + base 변경사항 통합 + 의존성 해소 알림**.

## 인자

```
/collab sync [--rebase | --merge] [--cherry-pick <task_id>]
```

| 인자 | 설명 |
|------|------|
| `--rebase` | base 브랜치 변경사항을 내 브랜치에 rebase (기본) |
| `--merge` | merge commit으로 base 변경사항 통합 |
| `--cherry-pick <task_id>` | 상대방 브랜치의 특정 태스크 커밋만 가져오기 (advanced) |

## 사전 검증

- [x] 활성 세션 존재
- [x] uncommitted 변경사항 없음 (있으면 stash 또는 commit 안내)

## 실행 단계

### 1. 세션 정보 로드

```bash
BASE=$(skills/collab/scripts/session.sh get '.baseBranch')
CONTRACTS=$(skills/collab/scripts/session.sh get '.contracts | join(" ")')
COLLAB_BRANCHES=$(skills/collab/scripts/session.sh get '[.collaborators[].branch] | join(" ")')
```

### 2. uncommitted 변경 확인

```bash
if [ -n "$(git status --porcelain)" ]; then
    echo "⚠️ uncommitted 변경사항이 있습니다."
    echo "다음 중 하나를 선택하세요:"
    echo "  1. /collab done <id> 로 커밋"
    echo "  2. git stash로 임시 보관"
    echo "  3. git commit --amend 등으로 처리"
    exit 1
fi
```

### 3. Fetch

```bash
git fetch --all --prune
```

### 4. Contract 변경 감지

```bash
if skills/collab/scripts/git_helpers.sh detect-contract-changes "$BASE" $CONTRACTS; then
    echo "⚠️ Contract 파일이 base에서 변경되었습니다:"
    git diff "origin/$BASE" -- $CONTRACTS | head -50
    echo
    read -p "계속하시겠습니까? [y/N] " yn
    [[ "$yn" =~ ^[Yy]$ ]] || exit 0
fi
```

contract 변경은 양쪽이 영향받으므로 **반드시 사용자 확인**.

### 5. Base 브랜치 변경사항 통합

```bash
MY_BRANCH=$(git rev-parse --abbrev-ref HEAD)

if $REBASE; then
    if ! git rebase "origin/$BASE"; then
        echo "❌ Rebase 충돌 발생. 다음 단계:"
        echo "  1. 충돌 파일 수정"
        echo "  2. git add <file>"
        echo "  3. git rebase --continue"
        echo "  4. /collab sync 다시 실행"
        exit 1
    fi
elif $MERGE; then
    if ! git merge "origin/$BASE"; then
        echo "❌ Merge 충돌 발생. 해결 후 git commit"
        exit 1
    fi
fi
```

### 6. (선택) 상대방 브랜치 cherry-pick

`--cherry-pick <task_id>` 사용 시:

```bash
TARGET_BRANCH="origin/feat/collab-dev-{other_id}"
COMMITS=$(git log "$TARGET_BRANCH" --grep "$TASK_ID" --format=%H)

for commit in $COMMITS; do
    git cherry-pick "$commit" || {
        echo "❌ Cherry-pick 충돌. 해결 후 git cherry-pick --continue"
        exit 1
    }
done
```

> ⚠️ Cherry-pick은 신중하게. 일반적으로는 contract만 잘 정의되어 있으면 cherry-pick 없이도 진행 가능.

### 7. Hub에서 상대방 진행 상태 갱신

```bash
BODY=$(skills/collab/scripts/hub.sh view)
```

Issue body 파싱하여 `collaboratorTasks` 상태 갱신:

```bash
# python으로 파싱 → session.sh set으로 갱신
skills/collab/scripts/session.sh set '
    .collaboratorTasks |= map(
        # task title이 hub에서 [x]로 표시되었으면 status="done"
        if (HUB_DONE | index(.id)) then .status = "done" else . end
    )
'
```

### 8. 새로 unblocked 된 태스크 알림

내 태스크 중 `blockedBy`가 이제 done인 것을 찾아서 알림:

```
⚡ 다음 태스크의 블로킹이 해소되었습니다:
  - A-3: ...
    → 이제 작업 시작 가능합니다.
```

### 9. 결과 출력

```
🔄 Sync 완료!

git: feat/collab-dev-a — rebase onto origin/main
  + 3 commits from base (contracts unchanged)
  + 0 conflicts

상대방 진행:
  [B] jay: 1/4 → 2/4 (B-2 완료 감지됨)

⚡ 새로 unblocked: B-3 (이전엔 A-2 대기, 지금 해소)
```

## 에러 처리

| 상황 | 메시지 / 동작 |
|------|--------------|
| Rebase/Merge 충돌 | 충돌 파일 표시 + 해결 가이드 |
| uncommitted 변경 | "커밋 또는 stash 후 재시도" |
| network 실패 | "git fetch 실패. 네트워크 확인" |
| contract 변경 + 사용자 거부 | "취소됨. base 변경 미반영" |
| cherry-pick 실패 | "충돌 발생. git cherry-pick --abort 가능" |

## 권장 사용 시점

- `/collab status`에서 "⚡ unblocked" 알림이 떴을 때
- 작업 중 contract 변경 코멘트가 hub에 올라왔을 때
- 하루를 시작하면서 (상대 진행 따라잡기)
- `/collab end` 직전 (충돌 미리 해소)
