# /collab end

**collab 모드를 해제한다.**

이건 "원래 브랜치로 돌아간다"가 아니다. 단순히 collab 환경에서 빠져나와서, 이제부터는 **다른 사람의 작업을 고려하지 않고 자유롭게 작업할 수 있는 상태**로 만든다.

> "이제 collab 환경이 아니니 평소처럼 작업하면 됩니다."

## 인자

```
/collab end
```

기본 동작은 단순하다:
1. session.json 삭제 → collab 모드 해제
2. (있으면) 시작 시 자동 stash한 변경사항 안내
3. 현재 브랜치/디렉토리는 그대로 유지

브랜치 머지나 정리는 사용자가 직접 한다 (또는 별도 명령으로).

## 사전 검증

- [x] 활성 세션 존재 (`.collab/session.json`)

## 실행 단계

### 1. 세션 정보 출력 (요약)

```bash
SESSION_ID=$(skills/collab/scripts/session.sh get '.sessionId')
MY_ID=$(skills/collab/scripts/session.sh get '.me.id')
MY_BRANCH=$(skills/collab/scripts/session.sh get '.me.branch')
TOTAL=$(skills/collab/scripts/session.sh get '.tasks | length')
DONE=$(skills/collab/scripts/session.sh get '[.tasks[] | select(.status == "done")] | length')
STASH_REF=$(skills/collab/scripts/session.sh get '.stash.ref // empty')
HUB_TYPE=$(skills/collab/scripts/session.sh get '.hub.type')
```

미완료 태스크가 있으면 안내 (강제 중단은 X):

```
ℹ️ collab 종료 전 확인:
  • 완료한 태스크: 2/4
  • 미완료: A-3, A-4

미완료 태스크가 있어도 종료할 수 있습니다. 종료 후에도 브랜치는 유지됩니다.
나중에 다시 참여하려면: /collab join {hub_ref} ...

종료하시겠습니까? [Y/n]
```

(미완료가 0이면 확인 없이 진행)

### 2. (선택) Hub에 종료 알림

이건 선택 사항. 사용자가 명시적으로 알리고 싶을 때만:

```
hub에 종료를 알리시겠습니까? [y/N]
```

알리기로 했다면:

```bash
cat > /tmp/end_comment.md <<EOF
👋 **{my_name}** ended collab mode (Developer {my_id}).

Status: {done}/{total} tasks completed.
Branch \`{my_branch}\` 유지됨.
EOF

skills/collab/scripts/hub.sh comment /tmp/end_comment.md
```

### 3. session.json 삭제 (모드 해제)

```bash
skills/collab/scripts/session.sh remove
```

이 시점부터 collab 모드는 해제됨. SessionStart hook도 더 이상 알림을 띄우지 않음.

> ⚠️ `.collab/WORKPLAN.md`, `DEV-{id}-CONTEXT.md`, `docs/collab/{sid}/`는 **삭제하지 않는다.**
> 이들은 git 히스토리/공유 자산이므로 보존.

### 4. 완료 메시지

```
✅ collab 모드 해제 완료.

이제 자유롭게 작업할 수 있습니다:
  • 현재 브랜치: feat/collab-dev-a (그대로 유지됨)
  • contracts 파일 수정 가능
  • 상대방 영역도 자유롭게 수정 가능

다음에 할 수 있는 것:
  • 계속 같은 브랜치에서 작업
  • git checkout main → 다른 브랜치로 이동
  • PR 생성: gh pr create
  • 다시 collab 참여: /collab join {hub_ref} --repo ... --as {id}

{stash_notice if any}
```

`{stash_notice}`: stash가 있으면 표시:

```
💡 시작 시 stash한 변경사항이 있습니다:
   {stash_ref}: "collab: auto-stash before start"

   복원하려면:
     git stash list           # 확인
     git stash pop {stash_ref}  # 적용
```

stash가 없으면 이 부분 생략.

---

## 주의: end는 다음을 하지 않는다

- ❌ 다른 브랜치로 checkout 하지 않음
- ❌ stash를 자동 pop 하지 않음
- ❌ 현재 변경사항을 commit/push 하지 않음
- ❌ 머지 작업을 하지 않음
- ❌ Issue/STATUS.md를 close하지 않음 (전원 종료 시에만 close 권장 — 별도 결정)

전부 사용자가 명시적으로 한다.

## 머지/정리는 별도

작업이 완전히 끝나서 머지까지 하고 싶다면:

```bash
/collab end                    # 먼저 collab 모드 해제
git checkout main              # base 브랜치로 이동
git pull
git merge feat/collab-dev-a    # 또는 PR 생성
```

또는 PR 기반 워크플로우:
```bash
/collab end
gh pr create --base main --head feat/collab-dev-a
```

## Idempotency

`/collab end`를 두 번 호출하면:
- 1번째: 정상 종료
- 2번째: "활성 세션 없음" 메시지 + exit 0

---

## 그래서 collab end는 무엇인가?

> **모드 토글 OFF 버튼이다.**

```
[일반 모드]
   ↓ /collab start (또는 join)
[COLLAB MODE]
  - SessionStart hook이 알림 표시
  - "내 태스크만 작업" 규칙 적용
  - /collab status / done / sync 사용 가능
   ↓ /collab end
[일반 모드]
  - 알림 없음
  - 평소대로 자유롭게 작업
  - 브랜치/파일/스테이지는 그대로 유지
```

이게 전부다. start와 end는 대칭이지만, end는 환경 정리만 하지 작업 상태는 건드리지 않는다.
