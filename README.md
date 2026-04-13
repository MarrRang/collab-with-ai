# collab-with-ai

> 여러 명의 개발자가 각자의 Claude Code/Gemini로 같은 프로젝트에서 협업할 때,
> **작업 진행 상황을 자동으로 공유**하고 **충돌 가능성을 LLM이 감지/알림**하는 스킬.

사용자는 자연어로 의도를 표현하면 LLM이 알아서 처리. **외울 명령은 3개뿐.**

---

## ✨ 핵심 가치

| 기존 협업의 문제 | 해결 |
|------------------|------|
| 각 AI 인스턴스가 컨텍스트 격리 | hub(docs 또는 GitHub Issue)로 자동 공유 |
| 같은 파일 동시 수정 conflict | 작업 시작 시 LLM이 자동 감지 + 알림 |
| 분담 합의 무거움 | plan 단계는 선택. 자유 작업 모드도 지원 |
| 명령어 외우기 부담 | 3개만. 나머지는 자연어 |

---

## 🚀 빠른 시작

### 설치

```bash
# 한 줄 설치
curl -fsSL https://raw.githubusercontent.com/MarrRang/collab-with-ai/main/install.sh | bash

# 또는 검토 후 설치 (권장)
git clone https://github.com/MarrRang/collab-with-ai.git
cd collab-with-ai
less install.sh    # 내용 검토
./install.sh
```

### 사용법

**외울 명령은 3개뿐:**

```
/collab           # 만능 — 컨텍스트 보고 다음 단계 안내
/collab status    # 누가 뭐 하고 있나
/collab end       # 협업 모드 해제
```

**나머지는 자연어로:**

```
"jay랑 같이 Order 기능 만들거야"   → LLM이 plan 시작 + hub 게시
"이제 User entity 작업할게"         → LLM이 work 등록 + 충돌 체크
"끝났어"                            → LLM이 finish 처리
"다른 사람 뭐 하고 있어?"           → LLM이 status 확인
```

---

## 📖 사용 시나리오

### 1. 협업 시작 (개발자 A)

```
A: "jay랑 같이 Order 기능 만들거야. spec은 docs/order-spec.md야"

Claude: 
[spec 분석 + 분담 초안 작성]
"분담 초안:
  • A (you): User 도메인
  • B (jay): Order 도메인
이대로 hub에 게시할까요? [Y/수정/취소]"

A: Y

Claude:
"plan을 hub에 게시했습니다.
jay에게 전달: '/collab join collab-20260413-order'"
```

### 2. 다른 사람 참여 (개발자 B)

```
B: "참여할게 collab-20260413-order"

Claude:
[hub 읽음, plan 검토 모드 진입]
"plan 확인했습니다. 동의하시면 'OK', 의견 있으면 자유롭게 말씀하세요"

B: "OrderService는 페어로 하자고 제안할래"

Claude:
[hub에 propose 코멘트 게시]
"의견 전달했어요. wade가 보고 응답할 거예요."
```

### 3. 작업 중 자동 충돌 감지

```
B: "이제 OrderService에 환불 메서드 추가할게"

Claude:
[영향 파일: OrderService.kt + UserService.kt 추정]
[hub 조회: wade가 UserService 작업 중!]
"⚠️ 충돌 위험 감지:
   wade가 'User 검색 API' 작업 중인데, 환불 로직도 UserService 쓸 거 같아요.
   
   옵션:
   1. wade에게 페어 요청
   2. wade 끝날 때까지 대기
   3. 그냥 진행 (rebase로 해결)
   
   추천: 1번"

B: "1"

Claude:
[hub에 페어 요청 코멘트]
"wade에게 알림 갔어요. 응답 기다리는 동안 다른 작업 하시겠어요?"
```

### 4. 종료

```
A: "끝낼게"

Claude:
[현재 작업 finish]
[session.json 삭제 → collab 모드 해제]
"✅ 모드 해제 완료. 브랜치는 그대로 유지됩니다.
이제 자유롭게 작업하세요."
```

---

## 🛠 요구사항

| 도구 | 필수 | 용도 |
|------|------|------|
| `bash` 4+ | ✅ | 스크립트 실행 |
| `git` | ✅ | 브랜치/커밋 관리 |
| `jq` | ✅ | session.json / settings.json 처리 |
| `python3` | ✅ | session.json 파싱 |
| [`gh` CLI](https://cli.github.com/) | (hub=github 시) | GitHub Issue 조작 |
| Claude Code | ✅ | (또는 호환 AI 코딩 도구) |

---

## 🪐 Hub 종류

| Hub | 의존성 | 동작 환경 | 추천 |
|-----|--------|-----------|------|
| **git** (default) | git만 | GitHub/GitLab/Bitbucket/사내 git | 가벼운 시작, 의존성 최소 |
| **github** | git + gh CLI | GitHub | Issue로 외부 가시성 확보 |

---

## 📚 문서

- [USAGE.md](docs/USAGE.md) — 자연어 트리거 + 명령 사용법
- [EXAMPLES.md](docs/EXAMPLES.md) — 시나리오별 예시
- [TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md) — 문제 해결
- [DESIGN_SPEC.md](skills/collab/references/DESIGN_SPEC.md) — 아키텍처
- [INTERNAL_OPS.md](skills/collab/references/INTERNAL_OPS.md) — 내부 op 명세
- [NL_TRIGGERS.md](skills/collab/references/NL_TRIGGERS.md) — 자연어 매핑 표
- [CONFLICT_DETECTION.md](skills/collab/references/CONFLICT_DETECTION.md) — 충돌 감지

---

## 🗺 로드맵

- ✅ **v0.1.0** Phase 1 — Git docs hub + GitHub Issue hub
- ⬜ **v0.2.0** Phase 2 — 자동 work 등록 (Edit/Write hook)
- ⬜ **v0.3.0** Phase 3 — Telegram hub
- ⬜ **v0.4.0** Phase 4 — IntelliJ Code With Me 연동 가이드

---

## 🔧 제거

```bash
./uninstall.sh
```

---

## 📜 라이선스

[MIT](LICENSE)
