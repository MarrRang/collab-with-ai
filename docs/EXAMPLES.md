# Examples

실전 시나리오별 collab 사용 예시.

---

## 시나리오 1: plan 함께 세우기

### Step 1: A가 시작

```
A: "jay랑 같이 Order 기능 만들거야. spec은 docs/order-spec.md야"

Claude:
[spec 읽음]
[코드베이스 탐색]
[분담 초안 작성]

분담 초안:
  • A (you): User 도메인 (entity, repository, service)
  • B (jay): Order 도메인 (entity, repository, service, API)

공유 인터페이스:
  • UserService.kt (A 정의 → B 사용)
  • OrderService.kt (B 정의)

이대로 hub에 게시할까요? [Y/수정/취소]
```

A: `Y`

```
Claude:
[hub에 plan 게시 — docs/collab/collab-20260413-order/STATUS.md]
[브랜치 분기: feat/collab-a-order, feat/collab-b-order]
[A의 내 브랜치로 checkout]
[A는 자동 approve]

✅ Plan 게시 완료.
jay에게 전달: '/collab join collab-20260413-order'
```

### Step 2: B가 join + 의견 제시

```
B: "참여할게 collab-20260413-order"

Claude:
[hub 읽음]
[B의 브랜치 checkout]
[hub에 join 코멘트]

세션 참여 완료. plan 검토 중...

분담:
  • A (wade): User 도메인
  • B (you): Order 도메인 + API

OK? 의견 있으면 자유롭게 말씀하세요.
```

B: "OrderService는 wade와 페어로 하면 어때?"

```
Claude:
[propose: hub에 코멘트]

의견 전달했어요. wade가 응답할 거예요.
```

### Step 3: A가 응답

```
[A의 Claude — 자동으로 hub 변경 감지]
참고: jay가 plan 수정 의견 보냈어요.
"OrderService는 페어로 하자"

A: "좋아"

Claude:
[plan 수정: OrderService를 shared로]
[hub 갱신]

수정했어요. 양쪽 다 approve 됐으면 자동으로 launch 됩니다.
```

[B쪽도 자동으로 알림 받고 approve → 자동 launch]

```
Claude (양쪽):
🚀 Plan ACTIVE.
이제 work를 시작할 수 있어요.
```

---

## 시나리오 2: 자유 작업 (plan 없이)

### A: 가볍게 시작

```
A: "jay랑 같이 작업할 거 있어. plan은 필요 없고 그냥 충돌만 막고 싶어"

Claude:
"plan 없이 자유 모드로 시작할게요. 분담 X, conflict 감지만.

세션 ID: collab-20260413-free
jay에게: '/collab join collab-20260413-free'"
```

### 작업 중

```
A: "User 검색 API 추가할게"

Claude:
[work 자동 등록]
[hub 조회 → 다른 worker 없음]
"등록했어요. 충돌 없음. 시작하세요."

[A는 코드 작성]

A: "끝났어, 커밋했어"

Claude:
[hub에 finish 표시]
"✅ User 검색 API 완료 표시했어요."
```

### B가 같은 시간에

```
B: "Order 결제 로직 만들거야"

Claude:
[work 자동 등록]
[hub 조회: A가 User 검색 API 작업 중 — 다른 영역, 안전]
"등록했어요. wade와 다른 영역이라 충돌 없음."
```

---

## 시나리오 3: Conflict 감지 + 페어 합의

### A는 User 검색 작업 중

```
A: /collab status

Claude:
Active Workers:
  • A (you): "User 검색 API 추가" (10분 전)
    Files: src/api/UserController.kt, src/service/UserService.kt
  • B (jay): "Order 환불" (5분 전)
    Files: src/service/OrderService.kt

Active Conflicts: 0
```

### B가 OrderService에 환불 추가하다 충돌 감지

```
B: "이제 환불 메서드 추가할게. UserService.refund_count도 증가시켜야 해"

Claude:
[영향 파일 추정: OrderService.kt + UserService.kt]
[hub 조회: A가 UserService 작업 중!]

⚠️ 🔴 HIGH 충돌:
  파일: src/service/UserService.kt
  당신: "환불 시 refund_count 증가"
  wade: "User 검색 API" (사용 예정: searchByEmail)

같은 파일, 다른 메서드 추가지만 wade가 인터페이스 변경할 수도 있어요.

옵션:
  1. wade에게 페어 요청
  2. wade 끝날 때까지 대기 (예상 30분)
  3. 변경 분리 (UserService 변경 부분만 별도 PR)
  4. 그냥 진행 (rebase로 해결)

추천: 1번
```

B: "1"

```
Claude:
[hub에 페어 요청 코멘트]

wade에게 알림 갔어요.
"환불 로직 때문에 UserService 같이 작업하자" 메시지로.

응답 기다리는 동안 OrderService 부분만 먼저 진행하시겠어요?
```

### A쪽 자동 알림

```
[A의 Claude — 다음 응답에 자동 포함]

⚡ jay가 페어 요청 보냈어요:
"환불 로직에서 UserService.refund_count 사용 필요. 같이 작업할 수 있어?"

A: "좋아, 5분만 기다려달라고 해줘"

Claude:
[hub 코멘트로 응답]
"전달했어요."
```

### 양쪽 합의 후 진행

```
A: "User 검색 끝났어"

Claude:
[finish 처리]
"완료. jay에게 알림 갔어요."

[B의 Claude — 자동 알림]
✅ wade가 User 검색 API 완료. UserService에 searchByEmail 추가됨.
이제 환불 로직 진행 가능. /collab sync로 코드 가져올까요?

B: "응"

Claude:
[git fetch + rebase]
[hub에서 wade의 변경 반영]
"동기화 완료. 환불 로직 진행하세요."
```

---

## 시나리오 4: GitHub Issue hub로 외부 가시성

오픈소스 프로젝트:

```
A: "jay랑 같이 Auth 모듈 리팩토링할거야. GitHub Issue에 게시해서 다른 사람도 볼 수 있게"

Claude:
[--hub github --repo myorg/awesome 추정]
"GitHub Issue로 진행할게요. repo는 myorg/awesome 맞나요? [Y/n]"

A: Y

Claude:
[gh issue create]
[plan 게시]

✅ Issue #42 생성됨.
https://github.com/myorg/awesome/issues/42

jay에게: '/collab join 42'
```

이후는 시나리오 1과 동일하지만 모든 hub 작업이 GitHub Issue 본문/코멘트로 진행.

---

## 시나리오 5: 잠시 다른 작업으로 이동

collab 중에 hotfix:

```
A: "잠깐 hotfix 해야 해. collab은 어떻게 하지?"

Claude:
"옵션:
  1. /collab end (모드 해제, 브랜치 유지) — 나중에 다시 join
  2. 그대로 두고 git stash로 임시 보관

추천: 2번. collab 모드 유지하면 hotfix 끝나고 자연스럽게 복귀."

A: "응"

Claude:
[git stash + 다른 브랜치로 안내]
"git stash 했어요. 'git checkout main'으로 hotfix 시작하세요.
collab 세션은 그대로 유지됩니다."

[hotfix 후]
A: "다시 collab 작업으로 돌아갈게"

Claude:
[git checkout feat/collab-... + git stash pop]
"복귀 완료. 진행 중이던 작업: User entity 추가
계속하시겠어요?"
```

---

## 시나리오 6: 종료

```
A: "내 작업 다 끝났어"

Claude:
[현재 작업 finish 자동 처리]
[hub 갱신]

"완료한 작업: User entity, UserRepository, UserService
모두 commit + push 완료.

이제 collab 모드를 종료할까요? [Y/계속/일부 작업 더]"

A: "Y"

Claude:
[session.json 삭제]

✅ collab 모드 해제 완료.
브랜치 feat/collab-a-order는 그대로 유지됩니다.

다음:
  • PR 생성: gh pr create
  • git checkout main → 다른 작업
  • 다시 참여: '참여할게 collab-20260413-order'
```
