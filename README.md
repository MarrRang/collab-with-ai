# collab-with-ai

> 2명 이상의 개발자가 각자의 Claude Code(또는 Gemini)로 **하나의 기능을 병렬 분담 개발**할 수 있게 해주는 스킬.

GitHub Issue를 coordination hub로 사용하여 **git pull 없이 진행 상황을 공유**하고,
**Contract First** 방식으로 의존성 대기를 최소화합니다.
collab 종료 시 git stash처럼 **원래 작업 상태로 매끄럽게 복귀**합니다.

---

## ✨ 핵심 가치

| 기존 협업의 문제 | collab-with-ai의 해결 |
|------------------|---------------------|
| 각 AI 인스턴스가 컨텍스트 격리됨 | GitHub Issue를 공유 대시보드로 사용 |
| 의존성 있는 태스크 대기 | 인터페이스를 먼저 합의/커밋 (Contract First) |
| 상대 진행 확인하려면 git pull | Issue 본문 읽기로 끝 |
| collab 종료 시 원복 번거로움 | mode toggle — 한 명령으로 복귀 |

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

### 사용 (개발자 A — 세션 시작)

```bash
cd ~/myproject

# 기본: git docs hub (가장 가벼움, gh CLI 불필요)
/collab start --spec ./docs/feature-spec.md --developers 2

# 또는: GitHub Issue hub
/collab start --spec ./docs/feature-spec.md --developers 2 --hub github --repo myorg/myrepo
```

→ contracts 코드 자동 생성 + Hub(STATUS.md 또는 Issue) 생성 + `feat/collab-dev-a` 브랜치 분기

### 사용 (개발자 B — 참여)

```bash
cd ~/myproject

# git hub의 경우 — session_id로 참여
/collab join collab-20260413-103045-order --as B

# GitHub Issue hub의 경우 — 이슈 번호로 참여
/collab join 42 --hub github --repo myorg/myrepo --as B
```

→ Hub 읽고 `feat/collab-dev-b` 브랜치 자동 세팅

### 작업 중

```bash
/collab status        # 진행 확인 (git pull 불필요)
/collab done A-2      # 태스크 완료 → Issue 자동 갱신
/collab sync          # 상대 코드 가져오기
```

### 종료

```bash
/collab end           # collab 모드 해제 (브랜치는 그대로 유지)
```

종료 후에도 작업 브랜치는 남아있습니다. 평소처럼 자유롭게 작업하고, PR 생성/머지는 별도로 진행합니다.

---

## 📋 명령어

| 명령 | 설명 |
|------|------|
| `/collab help` | 도움말 |
| `/collab start --spec <path> --developers <N> [--hub git\|github] [--repo <owner/repo>]` | 새 세션 시작 |
| `/collab join <session_id_or_issue> --as <id> [--hub git\|github] [--repo <owner/repo>]` | 기존 세션 참여 |
| `/collab status` | 진행 상황 |
| `/collab done <task_id>` | 태스크 완료 보고 |
| `/collab sync` | 상대방 변경사항 가져오기 |
| `/collab end` | collab 모드 해제 (브랜치 그대로 유지) |

## 🪐 Hub 종류

| Hub | 의존성 | 동작 환경 | 추천 상황 |
|-----|--------|-----------|----------|
| **git** (default) | git만 | GitHub/GitLab/Bitbucket/사내 git | 의존성 최소, 가벼운 시작 |
| **github** | git + gh CLI | GitHub | Issue로 외부 가시성 확보 |

---

## 🛠 요구사항

| 도구 | 필수 | 용도 |
|------|------|------|
| `bash` 4+ | ✅ | 스크립트 실행 |
| `git` | ✅ | 브랜치/커밋 관리 |
| `jq` | ✅ | settings.json / session.json 처리 |
| `python3` | ✅ | session.json 파싱 |
| [`gh` CLI](https://cli.github.com/) | (hub=github 시) | GitHub Issue 조작 (`gh auth login` 필요) |
| Claude Code | ✅ | (또는 호환 AI 코딩 도구) |

설치 상태 확인:
```bash
./doctor.sh
```

---

## 📚 문서

- [USAGE.md](docs/USAGE.md) — 명령어 상세 사용법
- [EXAMPLES.md](docs/EXAMPLES.md) — 시나리오별 예시
- [TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md) — 문제 해결
- [DESIGN_SPEC.md](skills/collab/references/DESIGN_SPEC.md) — 아키텍처 설계
- [DISTRIBUTION_SPEC.md](skills/collab/references/DISTRIBUTION_SPEC.md) — 배포 방식

---

## 🗺 로드맵

- ✅ **v0.1.0** Phase 1 — GitHub Issue hub
- ⬜ **v0.2.0** Phase 2 — Telegram hub
- ⬜ **v0.3.0** Phase 3 — KakaoWork hub
- ⬜ **v0.4.0** Phase 4 — IntelliJ Code With Me 연동 가이드

---

## 🔧 제거

```bash
./uninstall.sh
```

Hook 등록 해제 + 스킬 파일 제거. 백업이 있으면 복원 가능.

---

## 📜 라이선스

[MIT](LICENSE)
