# GitHub Issue Body Template

GitHub Issue가 collab 세션의 **공유 대시보드**다. 양쪽 Claude가 이걸 읽고 쓰며 진행 상황을 동기화한다.

## 초기 본문 (collab start 시 생성)

`{...}`는 실제 값으로 치환.

```markdown
## 🤝 Collab Session

| Key | Value |
|-----|-------|
| **Spec** | {spec_path_or_link} |
| **Base** | `{base_branch}` |
| **Created** | {iso8601_timestamp} |
| **Session ID** | `{session_id}` |

---

### 📋 Interface Contracts

{contracts_list_markdown}

> ⚠️ 위 파일들은 **단독 수정 금지**. 변경이 필요하면 hub 코멘트로 합의하세요.

---

### 👤 Developer A — `{branch_a}` ({name_a or "unassigned"})

- [ ] {A-1_title}
- [ ] {A-2_title}
- [ ] {A-3_title}

### 👤 Developer B — `{branch_b}` ({name_b or "unassigned"})

- [ ] {B-1_title}
- [ ] {B-2_title}
- [ ] {B-3_title}

---

### 🔗 Dependencies

{dependency_list}

예시:
- `B-3` → `A-2`: OrderService에서 UserService.findById 호출 필요

---

### 📊 Summary
- A: 0/{total_a} (0%) ░░░░░░░░
- B: 0/{total_b} (0%) ░░░░░░░░
- Blocked: {blocked_count}

---
_이 Issue는 [collab-with-ai](https://github.com/MarrRang/collab-with-ai) 스킬에 의해 자동 관리됩니다._
_마지막 업데이트: {iso8601_timestamp}_
```

## 태스크 완료 코멘트 템플릿 (`/collab done`)

```markdown
✅ **{dev_name}** completed `{task_id}`: {task_title}

{unblock_message_optional}

📍 Branch `{branch}` pushed at {timestamp}
```

`{unblock_message_optional}`은 의존성 해소 시에만:

```markdown
🔓 This unblocks:
- `{blocked_task_id}` ({blocked_task_title}) — @{blocked_dev_name}
```

## 참여 코멘트 (`/collab join`)

```markdown
👋 **{dev_name}** joined as Developer **{dev_id}**.

Branch `{branch}` is ready.
```

## 종료 코멘트 (`/collab end`)

전원 완료 시 (Issue close):

```markdown
🏁 **Collab session completed**

### Final Status
- A ({name_a}): {a_done}/{a_total} tasks
- B ({name_b}): {b_done}/{b_total} tasks

### Branches
- `{branch_a}` → ready for merge
- `{branch_b}` → ready for merge
```

일부 이탈 시 (Issue 유지):

```markdown
⚠️ **{dev_name}** left the session ({reason}).

Remaining members can continue with their tasks.
```

## Summary 섹션 자동 갱신 규칙

`/collab done` 호출 시 Issue body의 `### 📊 Summary` 섹션을 다음 로직으로 갱신:

```
A_done = (Developer A 섹션의 [x] 개수)
A_total = (Developer A 섹션의 체크박스 총 개수)
A_pct = A_done / A_total * 100
A_bar = "█" * round(A_done / A_total * 8) + "░" * (8 - round(...))
```

마지막 라인의 `_마지막 업데이트:_`도 갱신.
