# Troubleshooting

자주 발생하는 문제와 해결 방법.

---

## 설치 관련

### `❌ jq 미설치` / `❌ gh CLI 미설치`

```bash
# macOS
brew install jq gh

# Ubuntu/Debian
sudo apt install jq
# gh: https://github.com/cli/cli/blob/trunk/docs/install_linux.md
```

### `❌ gh auth login 필요`

`--hub github` 사용 시에만 필요. `--hub git`(기본)이면 불필요.

```bash
gh auth login
# → GitHub.com 선택
# → HTTPS 또는 SSH
# → 브라우저로 인증
```

### `settings.json hook 등록 안 됨`

수동 등록:
```bash
jq '.hooks.SessionStart += [{"hooks":[{"type":"command","command":"~/.claude/hooks/collab/detect_session.sh","timeout":5}]}]' ~/.claude/settings.json > /tmp/s.json
mv /tmp/s.json ~/.claude/settings.json
```

또는 재설치: `./install.sh --force`

### 이미 다른 collab이 설치됨 (충돌)

```bash
./uninstall.sh        # 기존 제거 (백업됨)
./install.sh          # 새로 설치
./uninstall.sh --restore  # 백업 복원이 필요하면
```

---

## 세션 시작/참여 관련

### `❌ 이미 활성 세션이 있습니다`

```bash
# 기존 세션 정리
/collab end

# 또는 강제 정리 (위험: 변경사항 유실 가능)
rm .collab/session.json
```

### `❌ 세션을 찾을 수 없습니다 (git hub)`

session_id가 정확한지, base 브랜치를 받았는지 확인:
```bash
git fetch
git checkout main && git pull
ls docs/collab/   # session 디렉토리 있는지 확인
```

### `❌ Issue를 찾을 수 없습니다 (github hub)`

- repo 권한 확인: `gh repo view <owner/repo>`
- 이슈 번호 정확한지 확인
- private repo면 `gh auth refresh -h github.com -s repo` 시도

### `Developer X는 이미 누군가 맡고 있습니다`

이미 다른 사람이 해당 ID로 join함. 다른 ID(C, D 등) 사용:
```bash
/collab join <ref> --as C
```

---

## 작업 중 문제

### git push 실패 (rejected — non-fast-forward)

상대방이 base에 무언가 push했을 가능성:
```bash
/collab sync           # base 변경사항 통합
# 충돌 해결
git push
```

### contract 파일이 자꾸 충돌함

contract는 단독 수정 금지가 원칙. 누군가 무단 수정한 경우:
```bash
# base 브랜치의 contract로 강제 복원
git checkout main -- src/domain/service/UserService.kt
git commit -m "collab: revert unauthorized contract change"
```

### `❌ Rebase 충돌 발생`

```bash
# 1. 충돌 파일 확인
git status

# 2. 수동 해결 (편집기로)
vim <conflicted_file>

# 3. 표시
git add <file>

# 4. 계속
git rebase --continue

# 또는 포기하고 merge 방식 시도
git rebase --abort
/collab sync --merge
```

### Hub 갱신 실패 (githubub)

network 문제 또는 rate limit:
```bash
# 잠시 후 다시
/collab status         # 현재 상태 확인
/collab done <id>      # 다시 시도

# 또는 수동으로 Issue 갱신
gh issue view 42 --repo ... --json body -q .body > /tmp/body.md
# 편집 후
gh issue edit 42 --repo ... --body-file /tmp/body.md
```

### Hub 갱신 실패 (git hub)

```bash
# git push가 안 되면
git pull --rebase
# 충돌 해결 후
git push
```

---

## 모드 전환 문제

### `/collab end` 후에도 collab 모드 알림이 뜸

hook이 상위 디렉토리의 다른 .collab을 발견했을 가능성:
```bash
# 상위 디렉토리에 .collab/이 있는지 확인
find . .. ../.. -maxdepth 2 -name ".collab" -type d 2>/dev/null

# 잘못된 위치의 .collab 정리
rm -rf <wrong_path>/.collab
```

### `git stash pop` 실패

```bash
# stash 목록 확인
git stash list

# 충돌 발생 시
git stash show -p stash@{N}   # 내용 확인
git stash drop stash@{N}      # 버리기
# 또는 충돌 해결 후 git stash pop
```

### 시작 시 stash한 변경사항 어디 있나요?

```bash
git stash list   # 모든 stash 목록
# "collab: auto-stash before start" 같은 메시지 찾기
git stash show -p stash@{N}   # 내용 보기
git stash pop stash@{N}        # 적용
```

---

## 성능

### git hub가 너무 많은 commit을 만든다

`/collab done` 한 번에 보통 2-3개 commit이 추가됨 (check-task, edit-body, comment).

해결 방안:
1. `--hub github`로 변경 (commit 0개)
2. 수동으로 squash:
   ```bash
   git rebase -i HEAD~10
   # collab 관련 commit들을 squash
   ```
3. 추후 atomic commit 옵션 (Phase 2 예정)

### `/collab status`가 느리다

git hub의 경우 매번 git pull 함. 끄려면:
```bash
COLLAB_GIT_AUTOPULL=0 /collab status
```

---

## 진단

문제가 생기면 먼저 진단 스크립트 실행:

```bash
~/PycharmProjects/collab-with-ai/doctor.sh
# 또는 설치한 위치에서
```

출력 항목:
- 의존성 (bash, git, gh, jq, python3)
- gh 인증 상태
- 설치 상태 (SKILL.md, hook, 권한)
- Hook 등록 여부
- 활성 세션 정보
- 백업 목록

---

## 비상 복구

세션이 완전히 망가진 경우:

```bash
# 1. 강제 모드 종료
rm .collab/session.json

# 2. 변경사항 확인
git status
git stash list

# 3. 필요한 데이터 백업
cp -r .collab /tmp/collab-backup

# 4. 정리
git stash pop  # stash 복원이 필요하면

# 5. 새로 시작 (필요시)
/collab start ... 
# 또는 기존 세션 다시 join
/collab join <ref> --as <id>
```

---

## 그래도 안 되면

GitHub Issues로 보고:
https://github.com/MarrRang/collab-with-ai/issues

다음 정보를 함께:
- `./doctor.sh` 출력
- `cat .collab/session.json` (있다면)
- `git log --oneline -10`
- 실행한 명령과 에러 메시지
