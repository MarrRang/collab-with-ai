# Internal Operations

`/collab` 스킬의 모든 internal op을 한 파일에 통합. SKILL.md가 op 결정 후 이 파일의 해당 섹션을 읽고 수행.

토큰 절약을 위해 각 op은 핵심만 짧게.

---

## 공통 사전 검증

모든 op는 다음을 먼저 확인:

```bash
git rev-parse --git-dir > /dev/null 2>&1 || die "git 저장소 아님"
for cmd in jq python3; do command -v $cmd > /dev/null || die "$cmd 필요"; done
```

`hub.type=github` 사용 시 추가:
```bash
gh auth status > /dev/null 2>&1 || die "gh auth login 필요"
```

세션 요구사항:
| op | 활성 세션 |
|----|-----------|
| `plan`     | 없어야 |
| `join`     | 없어야 |
| 그 외      | 있어야 |

---

## op: `plan`

### 트리거
"X랑 같이 Y 만들거야" / 명시: 사용자가 분담을 LLM에게 맡김

### 인자
- `spec`: spec 파일 경로 또는 자연어 설명
- `collaborators`: 협업자 ID/이름 목록
- `hub`: `git` (default) | `github`
- `repo`: hub=github 시 필수

### 동작

1. **현재 상태 stash**
   ```bash
   STASH_REF=$(scripts/git_helpers.sh stash-if-needed "collab: auto-stash before plan")
   ```

2. **Spec 분석 → 분담 초안**
   - LLM이 spec 읽고 도메인 분해
   - 인터페이스 후보 식별 (단, 코드는 아직 생성 X)
   - 각 협업자에게 작업 영역 분배 초안 작성
   - 의존성 있으면 표시

3. **사용자에게 초안 검토 요청**
   ```
   분담 초안:
     • A (you): User 도메인
     • B (jay): Order 도메인 + API
   인터페이스 후보:
     • UserService.kt (A 정의 → B 사용)
     • OrderService.kt (B 정의)
   
   이대로 hub에 게시할까요? [Y/수정/취소]
   ```

4. **사용자가 수정 요청**: 대화로 다듬음

5. **확정되면 hub에 plan 게시**
   - STATUS.md 또는 GitHub Issue body 형식: 
     `references/STATUS_TEMPLATE.md` 참조
   - 상태: `DRAFT — awaiting approval`
   - 본인은 자동 approve

6. **session.json 생성**
   - 스키마: `references/SESSION_SCHEMA.md`
   - `me.approval = "approved"`
   - `collaborators[].approval = "pending"`

7. **본인 브랜치 생성 + checkout**
   ```bash
   scripts/git_helpers.sh ensure-branch "feat/collab-{me}-{slug}" "$BASE"
   ```

8. **완료 메시지** + 협업자에게 전달할 join 명령

### Idempotency
이미 활성 세션 있으면 "기존 세션 종료 후 재시도" 안내.

---

## op: `join`

### 트리거
"참여할게 {ID}" / 명시: `/collab join` 의도

### 인자
- `ref`: session_id (git hub) 또는 issue_number (github hub)
- `as`: 내 ID (B, C, ...) — 미지정 시 hub에서 빈 슬롯 자동 추정
- `name`: 내 이름 (default: `git config user.name`)
- `hub`: `git` (default) | `github`
- `repo`: hub=github 시 필수

### 동작

1. **현재 상태 stash**

2. **Hub에서 세션 정보 읽기**
   ```bash
   BODY=$(scripts/hub.sh view)   # session.json 없을 땐 hub 인자를 직접 사용
   ```
   git hub: `docs/collab/{ref}/STATUS.md`
   github hub: gh issue view

3. **사용자 확인**
   ```
   세션: collab-20260413-order
   참여자: A (wade)
   당신 역할: B (자동 배정)
   당신 브랜치: feat/collab-b-order
   
   참여하시겠습니까? [Y/n]
   ```

4. **session.json 생성** (위 plan 참조)

5. **본인 브랜치 checkout** (없으면 base에서 생성)

6. **Hub 갱신**
   - body의 collaborators 슬롯에 내 이름 추가
   - 코멘트: "👋 jay joined as Developer B"
   - plan이 DRAFT 상태면 "내 approval pending" 표시

7. **plan이 DRAFT면**: "plan 검토하시겠습니까? 의견 있으면 자연어로 말씀하세요"

### Plan이 DRAFT인 상태에서 join한 경우

→ join 후 자동으로 plan 검토 모드 진입:
- 사용자가 "동의" → `approve` op
- 사용자가 의견 → `propose` op

---

## op: `propose`

### 트리거
plan DRAFT 단계에서 사용자가 변경 제안

### 인자
- `change`: 자연어 변경 제안

### 동작

1. **변경 내용을 hub 코멘트로 게시**
   ```markdown
   💬 **{my_name}** proposes change:
   {change_text}
   
   감사 부탁드립니다.
   ```

2. **session.json: 내 approval = "pending" 유지**
   (다른 사람들 approval도 reset되어야 할 수도. 정책 결정: 일단 reset 안 함, 상대가 다시 보고 결정)

3. **다른 worker들에게 알림** (hub 코멘트가 알림 역할)

---

## op: `approve`

### 트리거
plan DRAFT 단계에서 사용자가 동의 표명

### 동작

1. **session.json: 내 approval = "approved"**

2. **Hub 갱신**: collaborators 섹션의 내 approval 마크
   ```
   ### 👤 Developer B — feat/collab-b-order (jay) ✅ approved
   ```

3. **모두 approve 확인**
   ```bash
   ALL_APPROVED=$(scripts/hub.sh view | grep -c "✅ approved")
   TOTAL=$(scripts/hub.sh view | grep -c "👤 Developer")
   ```

4. **모두 approve 됐으면 자동 launch**:
   - DRAFT 마커 제거 → "ACTIVE"로 변경
   - contracts 코드 생성 (LLM이 plan 기반으로)
   - base 브랜치에 commit + push
   - 사용자들에게 "본격 시작!" 알림

5. **일부만 approve면**: "X명 중 Y명 동의. 나머지 대기 중" 표시

---

## op: `work`

### 트리거
"X 작업 시작" / Edit/Write 첫 호출 자동 / 명시: `/collab work`

### 인자
- `intent`: 자연어 작업 의도

### 동작

1. **영향 파일 추정**
   - LLM이 intent 분석 → 키워드 추출 → grep/glob
   - 사용자에게 확인: "예상 파일: a.kt, b.kt — 맞나요?"
   - 사용자가 추가/제거 가능

2. **conflict 체크**
   ```bash
   scripts/conflict_check.sh files <file1> <file2> ...
   ```
   → 다른 active worker 중 같은 파일 만지는 사람 출력 (json)

3. **의미적 conflict 분석** (LLM)
   - 단순 파일 일치만이 아닌, 인터페이스 변경 영향 등 추정

4. **risk 점수**
   - 🟢 LOW: 다른 영역
   - 🟡 MED: 같은 모듈 다른 클래스
   - 🔴 HIGH: 같은 파일 또는 인터페이스 충돌

5. **결과 보고**
   - LOW: 조용히 hub에 work 등록 + 진행
   - MED/HIGH: 사용자에게 옵션 제시 + 결정 받음

6. **hub에 work 등록**
   - STATUS.md의 active workers 섹션에 추가:
     ```
     - **{me}** ({timestamp}): {intent}
       Files: {files}
       Status: in-progress
     ```

7. **session.json 갱신**
   - `current_work` 필드에 추가

### MED/HIGH 옵션 메뉴

```
⚠️ {risk_level} 충돌 위험:
  {detail}

옵션:
  1. {other}에게 페어 요청 (hub 코멘트로 알림)
  2. {other} 끝날 때까지 대기
  3. 별도 파일/메서드로 분리
  4. 그냥 진행 (rebase로 해결)

선택: [추천: {N}]
```

선택에 따라 session.json + hub 갱신.

---

## op: `finish`

### 트리거
"끝났어" / `git commit` 후 자동 제안 / 명시: `/collab finish`

### 인자
- `work_id` (선택): 끝낼 작업 ID. 미지정 시 current_work

### 동작

1. **변경사항 확인**
   ```bash
   if [ -n "$(git status --porcelain)" ]; then
       # 사용자에게 commit 권유 또는 자동 commit 제안
   fi
   ```

2. **(자동 모드) commit + push**
   - LLM이 변경 파일 보고 commit 메시지 생성
   - 사용자 확인 한 번만

3. **session.json 갱신**
   - `current_work` → `finished_work`로 이동
   - `current_work = null`

4. **hub 갱신**
   - active workers 섹션에서 내 work 제거
   - finished section에 추가:
     ```
     - **{me}** ({timestamp}): {intent} ✅
       Files: {files}
     ```
   - 코멘트: 
     ```
     ✅ {my_name} finished {intent}
     Branch {branch} pushed.
     ```

5. **의존성 해소 알림**
   - 다른 worker가 내 변경에 영향받는다면 알림
   - "jay가 OrderService 작업 중이고, 당신이 변경한 UserService에 영향이 있을 수 있어요"

6. **사용자에게 다음 추천**
   - 다음 작업 시작 / sync / status / end

---

## op: `check`

### 트리거
"이거 충돌 안 나?" / work 호출 시 자동 / 명시: `/collab check`

### 인자
- `intent` (선택): 확인할 의도. 미지정 시 current_work

### 동작

1. `work` op의 1~5단계와 동일. 단 hub 등록은 안 함.
2. 결과만 보고:
   ```
   체크 결과: 🟢 LOW
   영향 파일: a.kt, b.kt
   다른 worker와 겹침: 없음
   진행해도 안전합니다.
   ```

---

## op: `sync`

### 트리거
"최신화" / conflict 알림 후 / 명시: `/collab sync`

### 동작

1. **uncommitted 확인** → 있으면 안내 후 중단

2. **git fetch**
   ```bash
   git fetch --all --prune
   ```

3. **base 변경사항 통합**
   ```bash
   BASE=$(scripts/session.sh get '.baseBranch')
   git rebase "origin/$BASE" || die "충돌 발생, 수동 해결 필요"
   ```

4. **hub에서 다른 worker 진행 갱신**
   - active workers / finished workers 정보 session.json에 반영

5. **새로 unblock된 작업 알림**

6. **결과 출력**
   ```
   🔄 Sync 완료
     + 3 commits from base
     + jay가 finish: OrderEntity, OrderRepository
   ```

---

## op: `status`

### 트리거
명시: `/collab status` / "지금 누가 뭐 해?"

### 동작

1. **로컬 + hub 정보 종합**

2. **출력 형식**
   ```
   ┌─────────────────────────────────────┐
   │  Collab: {session_id}                │
   │  Hub: {hub_type}                    │
   ├─────────────────────────────────────┤
   │  Active Workers (지금 작업 중):       │
   │    • wade (you): "User entity 추가"  │
   │      Files: User.kt                  │
   │      Started: 14:00 (10분 전)        │
   │    • jay: "환불 로직"                │
   │      Files: OrderService.kt          │
   │      Started: 14:05 (5분 전)         │
   ├─────────────────────────────────────┤
   │  Finished (오늘):                    │
   │    ✅ wade — User domain CRUD       │
   │    ✅ jay  — Order entity            │
   ├─────────────────────────────────────┤
   │  ⚠️ Active Conflicts: 0              │
   │  📍 Last hub update: 2분 전           │
   └─────────────────────────────────────┘
   ```

3. **--verbose 시**: 최근 이벤트 + push 상태 추가

---

## op: `end`

### 트리거
"종료" / "나갈게" / 명시: `/collab end`

### 동작

1. **현재 작업 finish 안 했으면 안내**
   ```
   진행 중인 작업: User entity 추가
   먼저 finish하시겠습니까? [Y/n]
   ```

2. **(선택) hub에 종료 코멘트**

3. **session.json 삭제**
   ```bash
   scripts/session.sh remove
   ```

4. **stash가 있으면 안내** (자동 pop 안 함):
   ```
   💡 시작 시 stash한 변경사항: stash@{0}
      복원: git stash pop stash@{0}
   ```

5. **완료 메시지**
   ```
   ✅ collab 모드 해제 완료.
   브랜치는 그대로 유지됩니다 (feat/collab-...).
   이제 자유롭게 작업하세요.
   ```

### 종료가 의미하는 것
- 모드 해제만. 브랜치/파일 변경 X.
- 다른 사람을 신경 쓰지 않고 작업할 수 있는 상태.
- 다음에 다시 참여하려면 `join` 가능.

---

## 에러 정책 (공통)

| 상황 | 처리 |
|------|------|
| git push 실패 (rejected) | "/sync 후 재시도" 안내 |
| hub 갱신 실패 (network 등) | 로컬 session.json은 갱신, "나중에 재시도" 안내 |
| 사용자 거부 | "취소되었습니다" 출력, 변경 없음 |
| 모호한 자연어 | 사용자에게 1번 확인 |

---

## Idempotency

모든 op는 재실행 가능해야 함:
- `work` 두 번: 두 번째는 "이미 진행 중" 알림
- `finish` 두 번: 두 번째는 no-op
- `end` 두 번: "활성 세션 없음" no-op

---

## Hub Adapter 호출

모든 hub 작업은 `scripts/hub.sh`로 추상화:
- `view`, `comment`, `edit-body`, `check-task`, `close`
- 어댑터: `hub_git.sh` (default) / `hub_github.sh`
