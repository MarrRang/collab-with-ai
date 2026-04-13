# Collab Skill — Distribution & Installation Spec

**Goal**: 다른 사람이 `git clone` + `./install.sh` 한 번으로 collab 스킬을 자기 Claude Code에 설치할 수 있게 한다.

---

## 1. 배포 모델 비교

| 모델 | 장점 | 단점 |
|------|------|------|
| **Shell-based (제안)** | 의존성 적음 (bash + jq), 빠름, 투명함 | 크로스플랫폼 한계 (macOS/Linux) |
| Node.js (BMAD 방식) | 풍부한 인터랙션, 크로스플랫폼 | Node 런타임 필요, 무거움 |
| Python | jq 없이 JSON 처리 가능 | Python 환경 필요 |

**선택**: Shell-based — collab은 macOS/Linux 사용자(개발자)가 타겟이고, 가볍고 audit 쉬운 설치를 우선시.

---

## 2. GitHub Repo 구조

```
collab-claude/                          # 배포 repo (예: github.com/wadema/collab-claude)
├── README.md                           # 사용법, 빠른 시작
├── LICENSE                             # MIT
├── CHANGELOG.md                        # 버전 히스토리
├── VERSION                             # "0.1.0" (단순 텍스트)
│
├── install.sh                          # ★ 메인 설치 스크립트
├── uninstall.sh                        # 제거 스크립트
├── update.sh                           # 업데이트 스크립트 (git pull + install)
├── doctor.sh                           # 환경 진단 스크립트
│
├── skills/
│   └── collab/
│       ├── SKILL.md                    # 메인 스킬 정의
│       ├── references/
│       │   ├── DESIGN_SPEC.md          # 전체 설계 문서
│       │   ├── ISSUE_TEMPLATE.md       # GitHub Issue 본문 템플릿
│       │   ├── WORKPLAN_TEMPLATE.md    # WORKPLAN.md 템플릿
│       │   └── CONTEXT_TEMPLATE.md     # DEV-X-CONTEXT.md 템플릿
│       └── scripts/
│           ├── session.sh              # 세션 CRUD 헬퍼
│           ├── hub_github.sh           # GitHub Issue 어댑터
│           └── git_helpers.sh          # git 작업 헬퍼
│
├── hooks/
│   └── collab/
│       └── detect_session.sh           # SessionStart hook
│
├── docs/
│   ├── INSTALL.md                      # 상세 설치 가이드
│   ├── USAGE.md                        # 명령어 사용법
│   ├── EXAMPLES.md                     # 시나리오별 예시
│   └── TROUBLESHOOTING.md              # 트러블슈팅
│
└── tests/
    ├── test_install.sh                 # 설치 검증
    └── test_hub_github.sh              # hub 어댑터 테스트
```

---

## 3. 설치 방식 (사용자 관점)

### 3.1 One-liner (가장 간편)

```bash
curl -fsSL https://raw.githubusercontent.com/wadema/collab-claude/main/install.sh | bash
```

### 3.2 Git Clone (검토 후 설치)

```bash
git clone https://github.com/wadema/collab-claude.git
cd collab-claude
./install.sh
```

### 3.3 특정 버전 설치

```bash
git clone --branch v0.1.0 https://github.com/wadema/collab-claude.git
cd collab-claude
./install.sh
```

### 3.4 Dry-run (시뮬레이션)

```bash
./install.sh --dry-run
```

### 3.5 옵션

```bash
./install.sh \
  --target ~/.claude \              # 설치 대상 디렉토리 (default: ~/.claude)
  --method copy \                    # copy | symlink (default: copy)
  --no-hook \                        # SessionStart hook 등록 건너뛰기
  --force                            # 기존 설치 덮어쓰기
```

---

## 4. install.sh 명세

### 4.1 책임

1. **환경 검증**: bash, git, gh CLI, jq, python3 존재 확인
2. **버전 확인**: 기존 설치 감지, 업그레이드/덮어쓰기 결정
3. **백업**: 기존 collab 스킬이 있으면 timestamp 백업
4. **파일 배치**: skills/collab → ~/.claude/skills/collab
5. **Hook 설치**: hooks/collab → ~/.claude/hooks/collab
6. **Settings 패치**: ~/.claude/settings.json에 SessionStart hook 등록
7. **검증**: 설치 후 doctor 스크립트 자동 실행

### 4.2 의존성 검증 로직

| 도구 | 필수 | 용도 | 미설치 시 |
|------|------|------|-----------|
| bash 4+ | ✅ | 스크립트 실행 | 에러 종료 |
| git | ✅ | 브랜치/커밋 관리 | 에러 종료 |
| gh CLI | ✅ | GitHub Issue 조작 | 에러 + 설치 안내 |
| jq | ✅ | settings.json 패치 | 에러 + 설치 안내 |
| python3 | ✅ | session.json 파싱 | 에러 종료 |

설치 안내 (gh CLI 예):
```
gh CLI가 설치되어 있지 않습니다.
설치: brew install gh   (macOS)
      apt install gh    (Ubuntu)
인증: gh auth login
```

### 4.3 Settings.json 패치 전략

기존 settings.json을 jq로 안전하게 수정:

```bash
# 1. 백업
cp ~/.claude/settings.json ~/.claude/settings.json.bak.$(date +%Y%m%d-%H%M%S)

# 2. SessionStart hook이 이미 있는지 확인
EXISTING=$(jq '.hooks.SessionStart // []' ~/.claude/settings.json)

# 3. collab hook이 이미 등록되어 있는지 확인
HAS_COLLAB=$(echo "$EXISTING" | jq '[.[] | .hooks[]? | select(.command | contains("collab/detect_session.sh"))] | length')

# 4. 없으면 추가
if [ "$HAS_COLLAB" = "0" ]; then
    jq '.hooks.SessionStart += [{
      "hooks": [{
        "type": "command",
        "command": "~/.claude/hooks/collab/detect_session.sh",
        "timeout": 5
      }]
    }]' ~/.claude/settings.json > ~/.claude/settings.json.tmp
    mv ~/.claude/settings.json.tmp ~/.claude/settings.json
fi
```

### 4.4 백업 정책

기존 파일이 있으면 timestamp 디렉토리에 백업:

```
~/.claude/.collab-backup/20260413-103045/
├── skills-collab/                     # 기존 ~/.claude/skills/collab/ 내용
├── hooks-collab/                      # 기존 ~/.claude/hooks/collab/ 내용
└── settings.json                      # 기존 settings.json 사본
```

`uninstall.sh` 실행 시 가장 최근 백업으로 복원할지 선택 가능.

### 4.5 install.sh 의사코드

```bash
#!/usr/bin/env bash
set -euo pipefail

# === 설정 ===
TARGET="${TARGET:-$HOME/.claude}"
METHOD="${METHOD:-copy}"          # copy | symlink
INSTALL_HOOK=true
FORCE=false
DRY_RUN=false
REPO_DIR="$(cd "$(dirname "$0")" && pwd)"
VERSION=$(cat "$REPO_DIR/VERSION")

# === 인자 파싱 ===
while [[ $# -gt 0 ]]; do
    case "$1" in
        --target) TARGET="$2"; shift 2 ;;
        --method) METHOD="$2"; shift 2 ;;
        --no-hook) INSTALL_HOOK=false; shift ;;
        --force) FORCE=true; shift ;;
        --dry-run) DRY_RUN=true; shift ;;
        --help) print_help; exit 0 ;;
        *) echo "알 수 없는 옵션: $1"; exit 1 ;;
    esac
done

# === 1. 환경 검증 ===
check_dependencies        # bash, git, gh, jq, python3
check_target_writable     # $TARGET 쓰기 권한

# === 2. 버전 확인 ===
EXISTING_VERSION=""
if [ -f "$TARGET/skills/collab/VERSION" ]; then
    EXISTING_VERSION=$(cat "$TARGET/skills/collab/VERSION")
fi

if [ -n "$EXISTING_VERSION" ] && ! $FORCE; then
    echo "기존 설치 감지: v$EXISTING_VERSION → v$VERSION"
    read -p "덮어쓰시겠습니까? [y/N] " yn
    [[ "$yn" =~ ^[Yy]$ ]] || exit 0
fi

# === 3. 백업 ===
if [ -d "$TARGET/skills/collab" ]; then
    backup_dir="$TARGET/.collab-backup/$(date +%Y%m%d-%H%M%S)"
    mkdir -p "$backup_dir"
    cp -r "$TARGET/skills/collab" "$backup_dir/skills-collab"
    [ -d "$TARGET/hooks/collab" ] && cp -r "$TARGET/hooks/collab" "$backup_dir/hooks-collab"
    [ -f "$TARGET/settings.json" ] && cp "$TARGET/settings.json" "$backup_dir/settings.json"
    echo "✅ 백업 완료: $backup_dir"
fi

# === 4. 파일 배치 ===
mkdir -p "$TARGET/skills" "$TARGET/hooks"

if [ "$METHOD" = "symlink" ]; then
    rm -rf "$TARGET/skills/collab" "$TARGET/hooks/collab"
    ln -sf "$REPO_DIR/skills/collab" "$TARGET/skills/collab"
    ln -sf "$REPO_DIR/hooks/collab" "$TARGET/hooks/collab"
    echo "✅ 심볼릭 링크 생성"
else
    rm -rf "$TARGET/skills/collab" "$TARGET/hooks/collab"
    cp -r "$REPO_DIR/skills/collab" "$TARGET/skills/collab"
    cp -r "$REPO_DIR/hooks/collab" "$TARGET/hooks/collab"
    cp "$REPO_DIR/VERSION" "$TARGET/skills/collab/VERSION"
    echo "✅ 파일 복사 완료"
fi

chmod +x "$TARGET/hooks/collab/detect_session.sh"
chmod +x "$TARGET/skills/collab/scripts/"*.sh

# === 5. Settings.json 패치 ===
if $INSTALL_HOOK; then
    patch_settings_json
    echo "✅ SessionStart hook 등록"
fi

# === 6. 검증 ===
"$REPO_DIR/doctor.sh"

# === 7. 완료 메시지 ===
cat <<EOF

🎉 Collab Skill v$VERSION 설치 완료!

다음 명령으로 시작하세요:
  /collab help              # 도움말
  /collab start --spec ...  # 새 세션 시작

문서: $REPO_DIR/docs/USAGE.md
EOF
```

---

## 5. uninstall.sh 명세

```bash
#!/usr/bin/env bash
set -euo pipefail

TARGET="${TARGET:-$HOME/.claude}"

# 1. settings.json에서 collab hook 제거
if [ -f "$TARGET/settings.json" ]; then
    jq 'del(.hooks.SessionStart[]?.hooks[]? | select(.command | contains("collab/detect_session.sh")))' \
        "$TARGET/settings.json" > "$TARGET/settings.json.tmp"
    mv "$TARGET/settings.json.tmp" "$TARGET/settings.json"
fi

# 2. 파일 삭제
rm -rf "$TARGET/skills/collab"
rm -rf "$TARGET/hooks/collab"

# 3. 백업 복원 옵션
if [ -d "$TARGET/.collab-backup" ]; then
    LATEST=$(ls -1 "$TARGET/.collab-backup" | sort -r | head -1)
    read -p "백업($LATEST)을 복원하시겠습니까? [y/N] " yn
    if [[ "$yn" =~ ^[Yy]$ ]]; then
        cp -r "$TARGET/.collab-backup/$LATEST/skills-collab" "$TARGET/skills/collab"
        # ... 등
    fi
fi

echo "✅ Collab 스킬 제거 완료"
```

---

## 6. update.sh 명세

```bash
#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$REPO_DIR"

# 1. git pull
echo "📥 최신 버전 가져오는 중..."
git pull --ff-only

# 2. 새 버전 확인
NEW_VERSION=$(cat VERSION)
echo "버전: $NEW_VERSION"

# 3. install 재실행
./install.sh --force
```

---

## 7. doctor.sh 명세

환경 진단 + 설치 상태 검증:

```bash
#!/usr/bin/env bash
set -euo pipefail

echo "🩺 Collab Skill 환경 진단"
echo ""

# 의존성 체크
check() {
    local name="$1"
    local cmd="$2"
    if command -v "$cmd" >/dev/null 2>&1; then
        echo "✅ $name: $(command -v $cmd)"
    else
        echo "❌ $name: 미설치"
    fi
}

check "bash"    "bash"
check "git"     "git"
check "gh CLI"  "gh"
check "jq"      "jq"
check "python3" "python3"

# gh 인증 상태
echo ""
echo "🔐 GitHub CLI 인증 상태:"
gh auth status 2>&1 | head -5 || echo "❌ 미인증 (gh auth login 실행)"

# 설치 상태
echo ""
echo "📦 Collab 설치 상태:"
[ -f ~/.claude/skills/collab/SKILL.md ] && echo "✅ SKILL.md" || echo "❌ SKILL.md"
[ -f ~/.claude/hooks/collab/detect_session.sh ] && echo "✅ Hook" || echo "❌ Hook"

# Hook 등록 여부
HAS_HOOK=$(jq -r '[.hooks.SessionStart[]?.hooks[]? | select(.command | contains("collab"))] | length' \
    ~/.claude/settings.json 2>/dev/null || echo "0")
[ "$HAS_HOOK" -gt 0 ] && echo "✅ Hook 등록됨" || echo "❌ Hook 미등록"

# 활성 세션
echo ""
if [ -f .collab/session.json ]; then
    echo "🤝 활성 세션 발견:"
    jq -r '"  Session: " + .sessionId, "  Role: Developer " + .me.id, "  Hub: #" + (.hub.github.issueNumber|tostring)' .collab/session.json
fi
```

---

## 8. README.md 구조

```markdown
# Collab Claude

> 2명 이상의 개발자가 각자의 Claude Code로 병렬 협업할 수 있도록 돕는 스킬

## 빠른 시작

\```bash
# 설치
curl -fsSL https://raw.githubusercontent.com/wadema/collab-claude/main/install.sh | bash

# 사용 (개발자 A)
/collab start --spec ./docs/feature.md --developers 2 --repo myorg/myrepo

# 상대방에게 전달
"/collab join 42 --repo myorg/myrepo --as B"
\```

## 동작 원리
[다이어그램]

## 명령어
- `/collab start` - 세션 시작
- `/collab join` - 세션 참여
- `/collab status` - 진행 상황
- `/collab done <id>` - 태스크 완료
- `/collab sync` - 상대 코드 가져오기
- `/collab end` - 세션 종료

## 요구사항
- bash 4+, git, gh CLI, jq, python3
- Claude Code (또는 호환 AI 코딩 도구)
- GitHub repo에 Issue 권한

## 라이선스
MIT
```

---

## 9. 버전 관리

### 9.1 SemVer 적용

`VERSION` 파일에 `MAJOR.MINOR.PATCH`:
- MAJOR: 호환성 깨지는 변경 (session.json 스키마 변경 등)
- MINOR: 기능 추가 (새 hub 추가 등)
- PATCH: 버그 수정

### 9.2 호환성 체크

session.json에 schema 버전 명시:
```json
{
  "$schema": "collab-session-v1",
  ...
}
```

스킬이 호환되지 않는 세션을 만나면:
```
⚠️ 세션 스키마 v2이지만 설치된 스킬은 v1입니다.
업그레이드: cd <repo> && ./update.sh
```

### 9.3 GitHub Releases

각 버전마다 Release 생성:
- v0.1.0 (Phase 1): GitHub Issue hub만 지원
- v0.2.0 (Phase 2): Telegram hub 추가
- v0.3.0 (Phase 3): KakaoWork hub 추가

---

## 10. 보안 고려사항

### 10.1 curl | bash 위험성 완화

README에 명시:
```markdown
> ⚠️ `curl | bash`는 편리하지만 보안상 권장은 git clone 후 검토하는 것입니다:
> \```bash
> git clone https://github.com/wadema/collab-claude.git
> cd collab-claude
> less install.sh    # 내용 확인 후
> ./install.sh
> \```
```

### 10.2 토큰/인증 정보

- GitHub: `gh` CLI의 기존 인증 사용 (별도 토큰 저장 X)
- Telegram (Phase 2): 환경변수 `TELEGRAM_BOT_TOKEN` 사용
- KakaoWork (Phase 3): 환경변수 `KAKAOWORK_WEBHOOK_URL` 사용

session.json에 토큰 절대 저장 안 함.

### 10.3 권한 최소화

- install.sh는 sudo 요구하지 않음 (~/.claude/만 수정)
- gh CLI 권한은 사용자가 자신의 repo 범위로 설정

---

## 11. CI/CD (선택)

### 11.1 GitHub Actions

`.github/workflows/test.yml`:
```yaml
name: Test

on: [push, pull_request]

jobs:
  test-install:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - name: Install dependencies
        run: |
          sudo apt-get update
          sudo apt-get install -y jq gh python3
      - name: Run install
        run: ./install.sh --target /tmp/test-claude --no-hook
      - name: Run doctor
        run: TARGET=/tmp/test-claude ./doctor.sh
```

### 11.2 Release 자동화

`.github/workflows/release.yml`:
- VERSION 파일 변경 감지 → GitHub Release 자동 생성

---

## 12. 마이그레이션: 기존 사용자

기존 사용자가 v0.1.0에서 v0.2.0으로 업그레이드 시:

1. `cd collab-claude && git pull && ./install.sh --force`
2. 또는 `./update.sh` 한 번에
3. 기존 세션은 자동으로 새 스키마로 마이그레이션 (가능하면)
   - 불가능하면 안내: "기존 세션을 `/collab end --keep`으로 정리 후 업그레이드"
