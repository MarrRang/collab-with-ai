# Session Schema (`.collab/session.json`)

**Schema version**: `collab-session-v1`
**Location**: `{project-root}/.collab/session.json`
**Visibility**: 로컬 전용 (`.collab/.gitignore`로 커밋 차단)

## 전체 스키마

```jsonc
{
  "$schema": "collab-session-v1",
  "sessionId": "string",                    // 고유 식별자, 예: "collab-20260413-order-feature"
  "created": "ISO-8601 datetime",           // 예: "2026-04-13T10:00:00+09:00"
  "spec": "string",                         // spec 파일 경로 또는 URL
  "baseBranch": "string",                   // collab 분기의 base 브랜치 (예: "main")

  "hub": {
    "type": "git",                          // "git" (default) | "github"

    // type=git 일 때
    "git": {
      "directory": "docs/collab/{session_id}"   // STATUS.md/EVENTS.md가 있는 경로 (repo 내)
    },

    // type=github 일 때
    "github": {
      "repo": "owner/repo",
      "issueNumber": 42
    }
  },

  "me": {
    "id": "A",                              // 단일 글자 또는 짧은 식별자
    "name": "wade",                         // 사람 이름 (mention/표시용)
    "branch": "feat/collab-dev-a"
  },

  "collaborators": [
    { "id": "B", "name": "jay", "branch": "feat/collab-dev-b" }
  ],

  "stash": {
    "ref": "stash@{0}"                      // start 시 자동 stash가 있으면 ref. 없으면 null
                                            // (end 시 자동 pop하지 않음 — 사용자에게 안내만)
  },

  "contracts": [
    "src/domain/service/UserService.kt",
    "src/domain/service/OrderService.kt"
  ],

  "tasks": [
    {
      "id": "A-1",
      "title": "User entity 구현",
      "status": "pending",                  // "pending" | "in-progress" | "done"
      "files": ["src/domain/model/User.kt"],
      "blockedBy": null
    }
  ],

  "collaboratorTasks": [
    {
      "id": "B-3",
      "title": "Order API endpoint",
      "status": "pending",
      "assignee": "B",
      "blockedBy": "A-2"
    }
  ]
}
```

## 필드 설명

### 최상위

| 필드 | 타입 | 필수 | 설명 |
|------|------|------|------|
| `$schema` | string | ✅ | 스키마 버전 식별자 |
| `sessionId` | string | ✅ | 세션 고유 ID |
| `created` | string | ✅ | ISO-8601 형식 생성 시각 |
| `spec` | string | ✅ | spec 파일 경로 또는 외부 URL |
| `baseBranch` | string | ✅ | collab 분기의 base 브랜치 |

### `hub`

| 필드 | 타입 | 필수 | 설명 |
|------|------|------|------|
| `type` | enum | ✅ | `"git"` (default) \| `"github"` |
| `git.directory` | string | (type=git 시) | repo 내 STATUS/EVENTS 디렉토리 |
| `github.repo` | string | (type=github 시) | `owner/repo` |
| `github.issueNumber` | number | (type=github 시) | Issue 번호 |

### `me`, `collaborators`

| 필드 | 타입 | 필수 | 설명 |
|------|------|------|------|
| `id` | string | ✅ | 짧은 식별자 (A, B, C 등) |
| `name` | string | ✅ | 표시 이름 |
| `branch` | string | ✅ | 작업 브랜치명 |

### `stash`

`/collab start` 시 uncommitted 변경사항이 있었다면 자동 stash한다. 그 정보를 기록.

| 필드 | 타입 | 필수 | 설명 |
|------|------|------|------|
| `ref` | string\|null | ✅ | stash ref (예: `stash@{0}`) 또는 `null` |

> **중요**: `/collab end` 시 자동 pop하지 **않는다**. 사용자에게 안내만 출력.
> 종료 후 일반 모드로 돌아가서 사용자가 직접 `git stash pop`을 실행해야 한다.

### `tasks` / `collaboratorTasks`

| 필드 | 타입 | 필수 | 설명 |
|------|------|------|------|
| `id` | string | ✅ | 태스크 ID (예: `"A-1"`) |
| `title` | string | ✅ | 태스크 제목 |
| `status` | enum | ✅ | `"pending"` \| `"in-progress"` \| `"done"` |
| `files` | string[] | (tasks만) | 작업할 파일 경로 |
| `blockedBy` | string\|null | ✅ | 의존하는 task ID 또는 null |
| `assignee` | string | (collaboratorTasks만) | 담당 개발자 ID |

## Hub 비교

| 특성 | `git` (default) | `github` |
|------|----------------|----------|
| 의존성 | git만 | git + gh CLI 인증 |
| 동작 플랫폼 | GitHub/GitLab/Bitbucket/사내 git | GitHub만 |
| 상태 저장 | `docs/collab/{sid}/STATUS.md` | GitHub Issue body |
| 코멘트 저장 | `docs/collab/{sid}/EVENTS.md` | Issue comments |
| 동기화 방식 | git pull / git push | gh API |
| 실시간성 | git pull 시점 | gh API 호출 시점 (즉시) |
| 노이즈 | commit 히스토리에 collab 커밋 누적 | (없음) |

추천:
- **회사/사내**: `git` (의존성 적고 모든 git 호스팅 동작)
- **OSS/공개 레포**: `github` (Issue 이력 보존, 외부 가시성)

## 불변 규칙

1. `me.id`는 세션 시작 후 절대 변경하지 않는다.
2. `tasks[].id`는 세션 내 유일해야 한다.
3. `contracts` 목록은 hub와 일치해야 한다 (변경 시 합의 + 양쪽 update 필요).
4. `baseBranch`는 세션 종료까지 유지된다.

## 종료 정책

`/collab end`는 **원래 브랜치로 돌아가지 않는다.** 단순히 collab 모드를 해제할 뿐이다.

- session.json 삭제
- 현재 브랜치 유지
- stash가 있으면 안내만 출력 (자동 pop 안 함)
- 사용자가 알아서 다음 작업으로 이동

자세한 동작은 `SUBCMD_END.md` 참조.
