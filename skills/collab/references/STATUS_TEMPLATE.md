# Hub STATUS Template

Hub의 본문 (git hub: STATUS.md / github hub: Issue body) 형식.

`{}` 자리는 실제 값으로 치환.

---

## 전체 템플릿

```markdown
# 🤝 Collab: {feature_name}

| Key | Value |
|-----|-------|
| **Session ID** | `{session_id}` |
| **Created** | {timestamp} |
| **Base** | `{base_branch}` |
| **Spec** | {spec_path_or_link} |
| **Hub** | {git \| github} |

---

## 👥 Participants

- **A** ({name_a}) — `{branch_a}` {approval_a}
- **B** ({name_b}) — `{branch_b}` {approval_b}

{approval_a}: ✅ approved | ⏳ pending

---

## 📋 Plan

**Status**: {draft | active | n/a}

{plan_content_if_any}

### Contracts (있으면)
- `src/domain/service/UserService.kt`
- `src/domain/service/OrderService.kt`

### Assignments (있으면)
| Developer | Domain | Files Pattern |
|-----------|--------|---------------|
| A | User | `src/.../user/**` |
| B | Order | `src/.../order/**` |

> ⚠️ Contracts 파일은 **단독 수정 금지**. 변경 필요 시 hub에 propose.

---

## 🔥 Active Workers (지금 작업 중)

- **wade** (started 14:00) — "User entity 추가"
  - Files: `src/domain/model/User.kt`
  - Status: in-progress

- **jay** (started 14:05) — "환불 로직 추가"
  - Files: `src/domain/service/OrderService.kt`, `src/domain/service/UserService.kt`
  - Status: in-progress
  - ⚠️ Conflict with wade on UserService.kt

---

## ✅ Finished (오늘)

- **wade** (13:30) — User domain CRUD 기본 (commit `abc1234`)
- **jay** (13:45) — Order entity 정의 (commit `def5678`)

---

## ⚠️ Active Conflicts

### 🔴 src/domain/service/UserService.kt
- **wade**: User entity (searchByEmail 추가 예정)
- **jay**: 환불 로직 (refund_count 증가 사용 예정)
- **상태**: jay가 wade에게 페어 요청 (14:05)

---

## 📊 Summary

- Active workers: 2
- Finished today: 2
- Active conflicts: 1
- Plan status: active

---

_이 문서는 [collab-with-ai](https://github.com/MarrRang/collab-with-ai) 스킬에 의해 자동 관리됩니다._
_Last updated: {timestamp}_
```

---

## 섹션별 사용 시점

| 섹션 | 언제 갱신 |
|------|----------|
| Header (메타) | `plan` 시 작성, 이후 거의 불변 |
| Participants | `plan` / `join` 시 추가 |
| Plan | `plan` 시 작성, `propose` / `approve` 시 갱신 |
| Active Workers | `work` 시 추가, `finish` 시 제거 |
| Finished | `finish` 시 추가 (누적) |
| Active Conflicts | `work` 시 conflict 감지 또는 해소 시 갱신 |
| Summary | 모든 갱신 시 자동 재계산 |

## 최소 형식 (plan 없는 경우)

`plan`이 없거나 작은 협업이면 다음만 있어도 됨:

```markdown
# 🤝 Collab: {feature_name}

**Session**: {session_id}
**Hub**: git/github
**Base**: main

## 👥 Participants
- **A** ({name_a}) — `{branch_a}`
- **B** ({name_b}) — `{branch_b}`

## 🔥 Active Workers
(현재 비어있음)

## ✅ Finished
(아직 없음)

---

_Last updated: {timestamp}_
```

`plan`이 없으면 Plan / Conflicts 섹션은 생략 가능.

## 코멘트 (이벤트) 템플릿

EVENTS.md (git hub) 또는 Issue comments (github hub)에 추가될 메시지.

### Join

```markdown
👋 **{name}** joined as Developer **{id}**.
Branch `{branch}` is ready.
```

### Work 시작

```markdown
🔨 **{name}** started: {intent}
Files: {files_list}
```

### Work 완료 (finish)

```markdown
✅ **{name}** finished: {intent}
Files: {files_list}
Commit: `{commit_sha}`

{unblock_message_optional}
```

### Conflict 알림

```markdown
⚠️ Conflict detected on `{file}`
- **{worker_a}**: {intent_a}
- **{worker_b}**: {intent_b}
- Decision: {pair | wait | split | proceed}
```

### Plan propose

```markdown
💬 **{name}** proposes change to plan:
{change_text}

기존 plan 검토 후 의견 부탁드립니다.
```

### Plan approve

```markdown
✅ **{name}** approved the plan.
({n}/{total} approvals)
```

### Plan launch (전원 approve 후 자동)

```markdown
🚀 **Plan ACTIVE** — All {n} developers approved.

Contracts created in base branch:
{contracts_list}

Branches ready:
{branches_list}

이제 work를 시작할 수 있습니다.
```

### End

```markdown
👋 **{name}** ended collab mode (Developer {id}).
Branch `{branch}` 유지됨.
Status: {finished_count}/{total} works completed.
```

## Summary 자동 계산

`work` / `finish` 등 갱신 시 Summary 섹션을 다음 로직으로 재계산:

```python
active_workers = Active Workers 섹션의 항목 수
finished_today = Finished 섹션에서 오늘 날짜 항목 수
active_conflicts = Active Conflicts 섹션의 ### 항목 수
plan_status = Plan 섹션의 Status 값
```
