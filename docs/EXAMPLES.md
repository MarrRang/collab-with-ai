# Examples

실전 시나리오별 collab 사용 예시.

---

## 시나리오 1: 2명이 주문 기능 분담 (git hub)

### 상황
- wade와 jay가 함께 주문 기능을 만든다.
- 둘 다 사내 GitLab repo를 사용 (gh CLI 없음)
- spec은 `docs/order-spec.md`에 작성되어 있음

### Step 1: wade가 세션 시작

```bash
$ cd ~/projects/myapp
$ /collab start --spec ./docs/order-spec.md --developers 2
```

```
Spec   : ./docs/order-spec.md
Hub    : git (docs/collab/{session_id}/)
Base   : main
Devs   : 2명 (A, B)
You    : Developer A (wade)

이대로 진행하시겠습니까? [Y/n] y

[Claude가 spec 분석]
- 도메인 식별: User, Order
- 인터페이스 추출:
  - src/domain/service/UserService.kt
  - src/domain/service/OrderService.kt
- 분배 제안:
  - A: User 도메인 (4 tasks)
  - B: Order 도메인 (4 tasks)
- 의존성: B-3 (Order API) → A-2 (UserRepository)

이대로 진행할까요? [Y/n] y

[Git 작업]
✅ contracts/ 파일 생성
✅ .collab/WORKPLAN.md 생성
✅ .collab/DEV-A-CONTEXT.md, DEV-B-CONTEXT.md 생성
✅ docs/collab/collab-20260413-103045-order/ 생성
✅ feat/collab-dev-a, feat/collab-dev-b 브랜치 생성
✅ Push 완료

✅ Collab session created!

Session ID: collab-20260413-103045-order
Hub       : git (docs/collab/collab-20260413-103045-order/)
Branch    : feat/collab-dev-a (current)

상대방에게 전달:
  /collab join collab-20260413-103045-order --as B
```

### Step 2: jay가 참여

(jay는 자기 PC에서)
```bash
$ cd ~/projects/myapp
$ git pull   # 미리 받아두면 join이 빠름

$ /collab join collab-20260413-103045-order --as B
```

```
Session: collab-20260413-103045-order
Hub    : git (docs/collab/collab-20260413-103045-order/)
Base   : main
Spec   : ./docs/order-spec.md
Your role: Developer B (jay)
Branch : feat/collab-dev-b

Your tasks:
  ⬚ B-1: Order entity 구현
  ⬚ B-2: OrderRepository 구현
  ⬚ B-3: Order API endpoint (⚠️ blocked by A-2)
  ⬚ B-4: Order 단위 테스트

이대로 참여하시겠습니까? [Y/n] y

✅ Joined collab session!
🔗 Hub: docs/collab/collab-20260413-103045-order/STATUS.md
🌿 Branch: feat/collab-dev-b (current)
```

### Step 3: 양쪽 동시 작업

**wade 쪽:**
```bash
# A-1 작업: User entity
[Claude로 코드 작성]

$ /collab done A-1
✅ A-1 완료!
  Commit: feat(user): implement User entity (A-1)
  Push: feat/collab-dev-a → origin

# A-2 작업: UserRepository
[Claude로 코드 작성]

$ /collab done A-2
✅ A-2 완료!
🔓 다음 태스크가 unblock 되었습니다:
  - B-3 (Order API endpoint) → jay에게 알림 전송됨
```

**jay 쪽 (동시간):**
```bash
$ /collab status
[A] wade (me)     ⬚⬚⬚⬚ 0/4
[B] jay           ⬚⬚⬚⬚ 0/4

# B-1 작업
$ /collab done B-1
...

# B-2 작업
$ /collab done B-2

# 잠시 후 status 확인
$ /collab status
[A] wade        ████░░░░ 2/4   ← wade 쪽 완료된 것 보임
  ✅ A-1
  ✅ A-2
  ⬚  A-3
  ⬚  A-4
[B] jay (me)    ██░░░░░░ 2/4
  ✅ B-1
  ✅ B-2
  ⬚  B-3 ⚡ unblocked!
  ⬚  B-4

💡 B-3 블로킹 해소됨 — /collab sync 추천

# A-2 코드를 가져옴
$ /collab sync
🔄 Sync 완료!
  + 2 commits from base
⚡ 새로 unblocked: B-3

# B-3 작업 (UserService를 호출하는 코드)
[Claude로 작성]

$ /collab done B-3
```

### Step 4: 종료

**wade가 자기 태스크 다 끝남:**
```bash
$ /collab status
[A] wade (me)  ████████ 4/4    ← 다 완료
[B] jay        ██████░░ 3/4

$ /collab end
ℹ️ collab 종료 전 확인:
  • 완료한 태스크: 4/4

종료하시겠습니까? [Y/n] y

✅ collab 모드 해제 완료.

이제 자유롭게 작업할 수 있습니다:
  • 현재 브랜치: feat/collab-dev-a (그대로 유지됨)
  • contracts 파일 수정 가능
  • 상대방 영역도 자유롭게 수정 가능

다음에 할 수 있는 것:
  • PR 생성: gh pr create
  • git checkout main → 다른 브랜치로 이동
```

이제 wade는 PR 만들거나 다른 작업 가능. jay는 아직 collab 모드에서 B-4 작업 중.

---

## 시나리오 2: GitHub Issue로 외부 가시성 확보

### 상황
- 오픈소스 프로젝트
- 진행 상황을 외부에서 볼 수 있어야 함
- gh CLI 인증되어 있음

### 시작

```bash
$ /collab start --spec ./SPEC.md --developers 2 --hub github --repo myorg/awesome-project
```

이후 GitHub Issue가 생성되어:
- 리포지토리 Issues 탭에서 모두가 진행 상황 볼 수 있음
- 외부 contributor도 댓글 가능
- 검색 가능
- 다른 PR/Issue와 링크 가능

조인 명령은 Issue 번호로:
```bash
$ /collab join 42 --hub github --repo myorg/awesome-project --as B
```

---

## 시나리오 3: 잠시 다른 작업으로 이동

collab 중에 갑자기 hotfix 처리해야 한다면:

```bash
# 1. 현재 상태 commit (아직 done 못 누를 정도면 WIP 커밋)
$ git add -A && git commit -m "WIP: A-3 in progress"
$ git push

# 2. collab end 대신 그냥 다른 브랜치로
$ git stash       # 또는 그대로 두고
$ git checkout main
$ git checkout -b hotfix/...

# ... hotfix 작업 ...
$ git checkout feat/collab-dev-a
$ git stash pop   # 필요시

# 3. collab 컨텍스트 다시 인지 (hook이 자동으로 알림)
# 자동으로 [COLLAB MODE ACTIVE] 알림이 다음 세션 시작 시 표시됨
```

세션은 그대로 유지되고, hook이 알아서 collab 모드를 인지한다.

---

## 시나리오 4: 한쪽만 먼저 끝났을 때

A는 모든 태스크 완료, B는 아직 진행 중:

```bash
# A 쪽
$ /collab end
[종료 — feat/collab-dev-a 브랜치 그대로 유지]

# A는 PR 생성하고 머지하거나 다른 일 함
$ gh pr create --base main --head feat/collab-dev-a

# B 쪽 (계속 작업)
$ /collab status
[A] wade        ████████ 4/4 (completed, exited)
[B] jay (me)    ██████░░ 3/4

# B가 A 작업을 자기 브랜치에 통합하고 싶으면
$ /collab sync   # base + A 변경사항 통합

# B도 끝나면
$ /collab done B-4
$ /collab end
```

---

## 시나리오 5: contract 변경이 필요할 때

작업 중 contract를 바꿔야 하면:

```bash
# 1. hub에 합의 요청
$ /collab status  # 현재 상태 확인

# 직접 hub 코멘트 작성 (현재는 수동, Phase 2에서 자동화 예정)
# git hub: docs/collab/{sid}/EVENTS.md에 추가 + commit + push
# github hub: gh issue comment

# 2. 양쪽 합의 후 base에서 변경
$ git checkout main
$ git pull
# contract 파일 수정
$ git add src/domain/service/UserService.kt
$ git commit -m "collab: update UserService contract — add findByEmail"
$ git push

# 3. 양쪽 모두 자기 브랜치에서
$ /collab sync
⚠️ Contract 파일이 base에서 변경되었습니다:
[diff 표시]
계속하시겠습니까? [y/N] y
```
