# Usage

`/collab` 스킬의 명령별 상세 사용법.

## 명령 일람

| 명령 | 모드 변화 | 핵심 동작 |
|------|-----------|----------|
| `/collab help` | - | 도움말 출력 |
| `/collab start` | 일반 → collab | 세션 생성, 계획 수립, hub 생성 |
| `/collab join` | 일반 → collab | 기존 세션 참여 |
| `/collab status` | - | 진행 상황 확인 |
| `/collab done <id>` | - | 태스크 완료 보고 |
| `/collab sync` | - | 상대방 변경사항 가져오기 |
| `/collab end` | collab → 일반 | collab 모드 해제 (브랜치 그대로) |

---

## /collab start

새 세션을 시작한다. **1명만 실행**.

```bash
# 가장 일반적: git docs hub
/collab start --spec ./docs/order-spec.md --developers 2

# GitHub Issue 사용
/collab start --spec ./docs/order-spec.md --developers 2 --hub github --repo myorg/myrepo

# 3명 협업
/collab start --spec ./SPEC.md --developers 3 --base develop
```

수행되는 일:
1. spec 파일 분석 → 도메인 분해 → 인터페이스 추출
2. 인터페이스 코드를 base 브랜치에 커밋
3. 각 개발자별 브랜치 생성 (`feat/collab-dev-a`, `feat/collab-dev-b`, ...)
4. Hub 초기화 (STATUS.md 또는 GitHub Issue 생성)
5. `.collab/session.json`으로 collab 모드 진입
6. 내 브랜치로 checkout

완료 후 다른 사람에게 전달할 명령을 출력해준다:
```
상대방에게 전달:
  /collab join collab-20260413-103045-order --as B
```

## /collab join

기존 세션에 참여한다. `start`가 출력한 식별자를 그대로 사용.

```bash
# git hub
/collab join collab-20260413-103045-order --as B

# GitHub Issue hub
/collab join 42 --hub github --repo myorg/myrepo --as B

# 이름 명시
/collab join collab-20260413-... --as B --name "jay kim"
```

수행되는 일:
1. Hub에서 세션 정보 읽기 (git pull 또는 gh API)
2. 내 역할 확인 + 사용자 컨펌
3. 내 브랜치 checkout (없으면 생성)
4. `.collab/session.json` 생성
5. Hub에 참여 알림

## /collab status

현재 진행 상황을 확인. **추가 git pull 명령을 실행할 필요 없음** — hub만 읽는다.

```bash
/collab status

# 상세 (이벤트 로그 + push 상태 포함)
/collab status --verbose
```

출력 예시:
```
┌─────────────────────────────────────┐
│  Collab: collab-20260413-order       │
│  Hub: git (docs/collab/.../STATUS)  │
├─────────────────────────────────────┤
│  [A] wade (me)     ████░░░░ 2/4     │
│    ✅ A-1 User entity               │
│    ✅ A-2 UserRepository            │
│    🔄 A-3 User API endpoint        │
│    ⬚  A-4 User 단위 테스트          │
├─────────────────────────────────────┤
│  [B] jay          ██░░░░░░ 1/4     │
│    ✅ B-1 Order entity              │
│    ⬚  B-2 OrderRepository          │
│    ⬚  B-3 Order API ⚡ unblocked!  │
│    ⬚  B-4 Order 단위 테스트         │
└─────────────────────────────────────┘
```

## /collab done

내 태스크 완료를 보고. 다음을 한 번에 처리:
1. (옵션) 테스트 실행
2. git commit + push
3. session.json status → done
4. Hub의 체크박스 체크 + 진행률 갱신
5. 의존성 해소 시 상대방에게 알림 코멘트

```bash
# 기본 (커밋 메시지 자동 생성)
/collab done A-2

# 커밋 메시지 지정
/collab done A-2 --message "feat(user): implement UserRepository with reactive support"

# 이미 commit 했고 hub 갱신만 필요
/collab done A-2 --no-commit
```

## /collab sync

상대방 변경사항 + base 브랜치 변경사항을 내 환경으로 가져온다.

```bash
# 기본 (rebase)
/collab sync

# merge 방식
/collab sync --merge

# 상대방의 특정 태스크만 cherry-pick
/collab sync --cherry-pick A-2
```

권장 사용 시점:
- `/collab status`에서 "⚡ unblocked" 알림이 떴을 때
- contracts 변경 코멘트가 hub에 올라왔을 때
- 작업 시작 시 (상대 진행 따라잡기)

## /collab end

**collab 모드를 해제**한다. 원래 브랜치로 돌아가지 **않는다**.

```bash
/collab end
```

수행되는 일:
1. 미완료 태스크 안내 (강제 중단은 X)
2. (옵션) hub에 종료 알림 코멘트
3. `.collab/session.json` 삭제 → 모드 해제
4. (있으면) 시작 시 자동 stash한 변경사항 안내

종료 후 상태:
- 현재 브랜치: 그대로 (예: `feat/collab-dev-a`)
- 작업 파일: 그대로
- contracts: 자유롭게 수정 가능
- 다른 사람 영역: 자유롭게 수정 가능
- SessionStart hook: 알림 안 함

이후 작업:
```bash
# 계속 같은 브랜치에서 작업
git status

# 다른 브랜치로 이동
git checkout main

# PR 생성
gh pr create --base main --head feat/collab-dev-a

# 다시 collab 참여
/collab join <session_id> --as A
```

---

## Hub 비교

### git hub (default)

- 상태 파일: `docs/collab/{session_id}/STATUS.md`
- 이벤트 로그: `docs/collab/{session_id}/EVENTS.md`
- 동기화: 매 update 시 git commit + push
- 조회: hub 명령이 자동으로 git pull 수행

장점:
- gh CLI 불필요
- GitHub 외 모든 git 호스팅에서 동작
- repo 히스토리에 진행 기록 보존

단점:
- collab 관련 commit이 히스토리에 누적 (한 세션당 보통 10~30개)
- 실시간성 약간 떨어짐 (git pull 시점)

### github hub

- 상태: GitHub Issue body
- 이벤트 로그: Issue comments
- 동기화: gh API 호출
- 조회: gh API로 즉시

장점:
- 외부에 노출되는 진행 상황
- Issue 기반 워크플로우와 자연스러운 통합
- commit 히스토리 깔끔

단점:
- gh CLI 인증 필요
- GitHub 전용
- private repo의 Issue는 외부 공유 불가

---

## 환경변수

| 변수 | 기본값 | 설명 |
|------|--------|------|
| `COLLAB_GIT_AUTOPULL` | `1` | git hub 사용 시 read 전 자동 pull |
| `COLLAB_GIT_AUTOPUSH` | `1` | git hub 사용 시 write 후 자동 push |

예시:
```bash
# offline 작업 (push/pull 비활성화)
COLLAB_GIT_AUTOPULL=0 COLLAB_GIT_AUTOPUSH=0 /collab status
```
