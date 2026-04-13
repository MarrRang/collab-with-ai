# /collab status

현재 세션의 진행 상황을 확인한다. **추가 git pull 없이** hub만 읽어서 양쪽 진행 상황을 표시.

(Hub=git의 경우 hub.sh가 자동으로 git pull을 한 번 실행한다. 이건 일반적인 git pull과 다름 — 상태 동기화용.)

## 인자

```
/collab status [--verbose]
```

| 인자 | 설명 |
|------|------|
| `--verbose` | 코멘트 히스토리, 마지막 push 시각 등 상세 정보 |

## 사전 검증

- [x] `.collab/session.json` 존재

## 실행 단계

### 1. 로컬 세션 정보

```bash
SESSION_ID=$(skills/collab/scripts/session.sh get '.sessionId')
MY_ID=$(skills/collab/scripts/session.sh get '.me.id')
MY_NAME=$(skills/collab/scripts/session.sh get '.me.name')
HUB_TYPE=$(skills/collab/scripts/session.sh get '.hub.type')
```

### 2. Hub body 가져오기

```bash
BODY=$(skills/collab/scripts/hub.sh view)
```

`hub.sh`가 알아서 적절한 어댑터(github/git)로 라우팅. git의 경우 자동 git pull 후 STATUS.md 읽기.

### 3. 양쪽 진행률 파싱

각 Developer 섹션에서:
- 총 체크박스 개수: `^- \[`
- 완료 체크박스 개수: `^- \[x\]`

```python
import re
sections = re.split(r'^### 👤 Developer ', body, flags=re.MULTILINE)
for sec in sections[1:]:
    dev_id = sec[0]
    name_match = re.search(r'\((.*?)\)', sec.split('\n')[0])
    name = name_match.group(1) if name_match else 'unassigned'
    branch_match = re.search(r'`([^`]+)`', sec.split('\n')[0])
    branch = branch_match.group(1) if branch_match else '?'
    body_until_next = sec.split('\n---', 1)[0]
    total = len(re.findall(r'^- \[', body_until_next, flags=re.MULTILINE))
    done  = len(re.findall(r'^- \[x\]', body_until_next, flags=re.MULTILINE))
    tasks = re.findall(r'^- \[([ x])\] (.+)$', body_until_next, flags=re.MULTILINE)
```

### 4. 의존성/블로킹 분석

`### 🔗 Dependencies` 섹션 파싱:
- 각 의존성에 대해 "blocking task가 done인지" 확인
- done이면 → "⚡ unblocked!" 표시

### 5. 출력

```
┌─────────────────────────────────────────────────────┐
│  Collab: {session_id}                                │
│  Hub: {hub_type} ({hub_ref})                        │
├─────────────────────────────────────────────────────┤
│  [A] wade (me)         ████░░░░ 2/4                 │
│    ✅ A-1 User entity 구현                            │
│    ✅ A-2 UserRepository 구현                         │
│    🔄 A-3 User API endpoint                          │
│    ⬚  A-4 User 단위 테스트                            │
├─────────────────────────────────────────────────────┤
│  [B] jay              ██░░░░░░ 1/4                  │
│    ✅ B-1 Order entity 구현                           │
│    ⬚  B-2 OrderRepository                            │
│    ⬚  B-3 Order API endpoint ⚡ unblocked!           │
│    ⬚  B-4 Order 단위 테스트                           │
├─────────────────────────────────────────────────────┤
│  🔗 Dependencies: 0 blocked, 1 newly unblocked      │
│  📍 Last hub update: 2분 전                          │
│                                                     │
│  💡 B-3 블로킹 해소됨 (A-2 완료) — /collab sync 추천   │
└─────────────────────────────────────────────────────┘
```

체크박스 아이콘:
- `✅` (status: done — `[x]`)
- `🔄` (status: in-progress — title이 EVENTS/comments에서 in-progress 언급된 경우)
- `⬚` (status: pending — `[ ]`)

진행률 바:
```python
filled = round(done / total * 8)
bar = "█" * filled + "░" * (8 - filled)
```

### 6. --verbose 시 추가 정보

```bash
EVENTS=$(skills/collab/scripts/hub.sh comments)
# git hub: EVENTS.md
# github hub: Issue comments JSON
```

최근 5개 이벤트만 표시:
```
최근 활동:
  • [A] wade — A-2 완료 (2분 전)
  • [B] jay  — B-1 완료 (5분 전)
  • [B] jay joined (10분 전)
  • Session created (15분 전)
```

브랜치 push 상태도 표시:
```
브랜치 push 상태:
  • feat/collab-dev-a: ahead 2 commits (last push: 2분 전)
  • feat/collab-dev-b: ahead 1 commit (last push: 5분 전)
```

## 로컬 / 원격 불일치 감지

로컬 session.json의 task status와 hub body의 체크박스가 불일치하면 경고:

```
⚠️ 로컬 상태와 hub가 다릅니다:
  - A-2: hub=done, local=pending
  → /collab sync 실행을 추천합니다.
```
