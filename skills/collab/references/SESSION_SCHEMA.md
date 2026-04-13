# Session Schema (`.collab/session.json`)

**Schema version**: `collab-session-v1`
**Location**: `{project-root}/.collab/session.json`
**Visibility**: 로컬 전용 (gitignored)

## 전체 스키마

```jsonc
{
  "$schema": "collab-session-v1",
  "sessionId": "string",                    // 예: "collab-20260413-order"
  "created": "ISO-8601",
  "baseBranch": "string",                   // 예: "main"

  "hub": {
    "type": "git",                          // "git" (default) | "github"
    "git":    { "directory": "docs/collab/{sid}" },
    "github": { "repo": "owner/repo", "issueNumber": 42 }
  },

  // plan 단계 (선택)
  "plan": {
    "spec": "./docs/spec.md",
    "status": "draft" | "active" | "n/a",   // n/a = plan 없이 시작
    "contracts": ["src/.../UserService.kt"], // 합의된 인터페이스 (있으면)
    "assignments": [                         // 분담 (있으면)
      { "developer": "A", "domain": "User", "files_pattern": "src/.../user/**" },
      { "developer": "B", "domain": "Order", "files_pattern": "src/.../order/**" }
    ]
  },

  "me": {
    "id": "A",                              // 짧은 식별자
    "name": "wade",
    "branch": "feat/collab-a-order",
    "approval": "approved" | "pending"      // plan 동의 여부
  },

  "collaborators": [
    {
      "id": "B",
      "name": "jay",
      "branch": "feat/collab-b-order",
      "approval": "pending"
    }
  ],

  // 현재 작업 중인 것 (사용자가 work op 호출 시 채워짐)
  "current_work": {
    "intent": "User entity 추가",
    "files": ["src/domain/model/User.kt"],
    "started": "2026-04-13T14:00:00Z",
    "status": "in-progress"
  },

  // 완료한 작업 목록
  "finished_work": [
    {
      "intent": "User entity 기본 정의",
      "files": ["src/domain/model/User.kt"],
      "finished": "2026-04-13T14:30:00Z",
      "commit": "abc1234"
    }
  ],

  // 다른 사람들의 활동 (hub에서 sync로 갱신)
  "others_activity": [
    {
      "developer": "B",
      "current_work": { "intent": "환불 로직", "files": [...] },
      "finished_work_count": 2,
      "last_seen": "2026-04-13T13:55:00Z"
    }
  ],

  // start 시 자동 stash 정보 (안내용, end 시 자동 pop X)
  "stash": { "ref": "stash@{0}" },

  // PreToolUse hook이 자동으로 conflict 체크한 파일 목록 (debounce용)
  // 같은 파일 반복 Edit 시 매번 알리지 않기 위함.
  // /collab work 또는 /collab finish 시 정리 가능.
  "auto_registered_files": ["src/.../UserService.kt"]
}
```

## 필드 설명

### 최상위
| 필드 | 필수 | 설명 |
|------|------|------|
| `$schema` | ✅ | `collab-session-v1` |
| `sessionId` | ✅ | 고유 ID, hub directory와 동일 |
| `created` | ✅ | ISO-8601 |
| `baseBranch` | ✅ | 분기 base 브랜치 |

### `hub`
| 필드 | 필수 | 설명 |
|------|------|------|
| `type` | ✅ | `git` (default) \| `github` |
| `git.directory` | (type=git) | repo 내 STATUS/EVENTS 폴더 |
| `github.repo` | (type=github) | owner/repo |
| `github.issueNumber` | (type=github) | Issue 번호 |

### `plan` (선택)
| 필드 | 설명 |
|------|------|
| `spec` | spec 파일 경로 |
| `status` | `draft` (검토 중) \| `active` (확정) \| `n/a` (plan 없음) |
| `contracts` | 합의된 인터페이스 파일 (있으면 변경 시 양쪽 합의 필요) |
| `assignments` | 도메인별 분담 (있으면 다른 영역 침범 시 경고) |

`plan`이 없거나 `n/a`면 자유로운 작업 (분담 없이 모두가 모든 영역 가능). 충돌은 work 등록 시 감지.

### `me`, `collaborators`
| 필드 | 설명 |
|------|------|
| `id` | 짧은 식별자 |
| `name` | 표시 이름 |
| `branch` | 작업 브랜치 |
| `approval` | plan 동의 상태 (`approved` / `pending`). plan이 없으면 무의미 |

### `current_work` (선택, 작업 중이면 채워짐)
| 필드 | 설명 |
|------|------|
| `intent` | 작업 의도 (자연어) |
| `files` | 영향 파일 목록 |
| `started` | 시작 시각 |
| `status` | `in-progress` |

`null`이면 현재 등록된 작업 없음 (work 호출하면 채워짐).

### `finished_work[]`
완료한 작업 누적 기록. status, sync 등에서 표시.

### `others_activity[]`
hub에서 sync로 가져온 다른 worker들의 상태. conflict 체크에 사용.

### `stash`
시작 시 자동 stash가 있으면 ref. **end 시 자동 pop 안 함** — 안내만.

### `auto_registered_files`
PreToolUse hook(`pretool_check.sh`)이 처리한 파일 목록.
- 같은 파일 반복 Edit/Write 시 매번 conflict 알림 띄우지 않기 위한 debounce
- LLM이 `work` op 호출 시 이 목록을 참고해서 "이미 등록된 파일들"로 work 정식 등록 가능
- `finish` 시 비울 수 있음

## 불변 규칙

1. `me.id`는 세션 시작 후 변경 불가
2. `sessionId`는 hub directory 이름과 동일
3. `baseBranch`는 세션 종료까지 유지
4. `current_work`는 동시에 1개만 (여러 작업 동시 진행 시 finish 후 새 work)

## Hub 비교

| 특성 | `git` (default) | `github` |
|------|----------------|----------|
| 의존성 | git만 | git + gh CLI |
| 동작 환경 | 모든 git 호스팅 | GitHub 전용 |
| 상태 저장 | `docs/collab/{sid}/STATUS.md` | Issue body |
| 이벤트 | `docs/collab/{sid}/EVENTS.md` | Issue comments |
| 동기화 | git pull/push (자동) | gh API (즉시) |

## 종료 정책

`/collab end`:
- session.json **삭제**만
- 브랜치/파일/디렉토리 그대로 유지
- stash가 있으면 안내 (자동 pop 안 함)
- 다음에 다시 참여하려면 `join` 가능
