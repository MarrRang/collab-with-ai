---
name: collab
description: 여러 명의 개발자가 각자의 Claude Code/Gemini로 같은 프로젝트에서 협업할 때, 작업 진행 상황을 자동으로 공유하고 충돌 가능성을 감지/알림하는 스킬. 사용자는 자연어로 의도를 표현하면 LLM이 알아서 hub(docs 또는 GitHub Issue)를 갱신하고 conflict를 체크한다. 명시적 명령은 /collab, /collab status, /collab end 3개뿐.
trigger: /collab
allowed-tools: [Read, Write, Edit, Bash, Glob, Grep]
---

# /collab — 협업 충돌 감지 도우미

여러 명이 같은 프로젝트에서 각자의 AI로 작업할 때 발생하는 **충돌**을 자동으로 감지/알림한다.

## 핵심 원칙

1. **편함 우선** — 사용자가 외울 명령은 3개뿐
2. **자연어 트리거** — "X 작업 시작할게" 한 마디면 LLM이 hub 갱신 + conflict 체크
3. **자동 감지** — Edit/Write 시작 시 LLM이 알아서 영향 파일 추정 + 다른 worker 비교
4. **충돌만 막기** — 사람을 막지 않음. 위험 알림 + 추천만, 결정은 사람

## 외부 명령 (사용자가 외울 것)

```
/collab           # 만능 — 컨텍스트 보고 다음 단계 안내
/collab status    # 누가 뭐 하고 있나
/collab end       # 협업 모드 해제
```

나머지는 **자연어로**:
- "jay랑 같이 Order 기능 만들거야" → LLM이 plan 시작
- "이거 작업 시작" → LLM이 work 등록 + conflict 체크
- "끝났어" → LLM이 finish 처리

자세한 자연어 매핑: `references/NL_TRIGGERS.md`

## 내부 동작

사용자가 외울 필요 없는 내부 operations:

| op | 트리거 (자연어 / 명시) | 상세 |
|----|----------------------|------|
| `plan`     | "같이 만들자" / 첫 시작 | INTERNAL_OPS.md |
| `join`     | "참여할게 {ID}" | INTERNAL_OPS.md |
| `work`     | "X 작업 시작" / Edit 첫 호출 자동 | INTERNAL_OPS.md |
| `finish`   | "끝났어" / commit 후 자동 | INTERNAL_OPS.md |
| `propose`  | plan 단계 의견 | INTERNAL_OPS.md |
| `approve`  | plan 동의 | INTERNAL_OPS.md |
| `check`    | "이거 충돌 없어?" / work 시 자동 | INTERNAL_OPS.md |
| `sync`     | "최신화" / conflict 후 | INTERNAL_OPS.md |

각 op의 동작은 `references/INTERNAL_OPS.md` 한 파일에 통합. 호출 시 그 파일을 읽고 명세대로 수행.

## What You Must Do When Invoked

### Case A — 명시적 명령 (3가지)

```
/collab               → 컨텍스트 분석:
                          - 활성 세션 없음 → 첫 사용 안내 또는 plan/join 권유
                          - 활성 세션 있음 → status 출력 + 다음 추천 액션
/collab status        → INTERNAL_OPS.md의 'status' op 수행
/collab end           → INTERNAL_OPS.md의 'end' op 수행
```

### Case B — 자연어 트리거

대화 중 사용자가 협업 관련 의도를 표현하면:

1. **NL_TRIGGERS.md 참조** → 어떤 internal op으로 매핑되는지 결정
2. **INTERNAL_OPS.md의 해당 섹션** 읽고 명세대로 수행
3. **사용자에게 짧게 확인** (Y/n) — 부담 최소화

예시:
```
User: "이제 User entity 만들기 시작할게"
Claude: [내부적으로 'work' op 수행 예정 인지]
        [hub 자동 등록 + conflict 체크]
        [결과 보고]
        "User entity 작업 시작했어요. 충돌 없음.
         시작할게요. (필요시 /collab status로 확인 가능)"
```

### Case C — 자동 감지 (사용자 명령 없음)

세션이 활성일 때, LLM이 다음 상황을 자동 감지:

| 트리거 | 자동 동작 |
|--------|----------|
| Edit/Write 첫 호출 | 영향 파일 추정 → conflict_check.sh 호출 → 위험하면 알림 |
| `git commit` 실행 후 | "이거 work 완료한 거 같은데, finish 처리할까요?" |
| 다른 사람 hub 변경 감지 | 다음 응답에 자연스럽게 알림 ("jay가 OrderService에 …") |

자동 동작은 사용자 부담을 최소화하기 위함. 매번 확인 묻지 말고, 위험할 때만 알림.

## 사전 검증 (모든 op 공통)

```bash
# git repo
git rev-parse --git-dir > /dev/null 2>&1 || die "git 저장소 아님"

# 의존성
for cmd in jq python3; do command -v $cmd > /dev/null || die "$cmd 필요"; done

# 활성 세션 (op마다 다름)
[ -f .collab/session.json ] && SESSION_ACTIVE=true || SESSION_ACTIVE=false
```

`--hub github` 사용 시에만 `gh auth status` 추가 검증.

## Hub 종류

| Hub | 의존성 | 추천 |
|-----|--------|------|
| `git` (default) | git만 | 일반적인 사내/회사 환경 |
| `github` | git + gh CLI | OSS, 외부 가시성 필요 |

자세히: `references/SESSION_SCHEMA.md`의 hub 섹션.

## Architecture

```
[사용자가 자연어로 의도 표현]
         │
         ▼
[Claude가 NL_TRIGGERS.md 참조 → op 결정]
         │
         ▼
[INTERNAL_OPS.md 명세대로 op 수행]
         │
         ├─ session.json 갱신 (scripts/session.sh)
         ├─ hub 갱신 (scripts/hub.sh → git/github)
         └─ conflict 체크 (scripts/conflict_check.sh)
         │
         ▼
[결과를 사용자에게 짧게 보고]
```

세부 설계: `references/DESIGN_SPEC.md`
배포: `references/DISTRIBUTION_SPEC.md`
충돌 감지: `references/CONFLICT_DETECTION.md`

## Help Text

`/collab` (인자 없음) + 세션 없을 때 출력:

```
collab — 협업 충돌 감지 도우미

사용자가 외울 명령은 3개:
  /collab         이 도움말 / 컨텍스트 안내
  /collab status  누가 뭐 하고 있나
  /collab end     협업 모드 종료

나머지는 자연어로 말하세요:
  "X와 같이 Y 만들거야"  → 협업 시작 + 분담 초안
  "참여할게 {세션ID}"     → 기존 세션에 참여
  "이거 작업 시작"        → 작업 등록 + 충돌 체크
  "끝났어"                → 작업 완료 처리

세션 시작:
  방법 1: 자연어로 "X와 같이 Y 만들거야"
  방법 2: 자연어로 "참여할게 {세션ID}" (다른 사람이 시작한 세션)

도움말: https://github.com/MarrRang/collab-with-ai
```
