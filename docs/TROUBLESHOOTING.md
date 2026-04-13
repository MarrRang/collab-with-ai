# Troubleshooting

자주 발생하는 문제와 해결 방법.

---

## 설치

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
```

### settings.json hook 등록 안 됨

```bash
./install.sh --force      # 재설치
```

또는 수동:
```bash
jq '.hooks.SessionStart += [{"hooks":[{"type":"command","command":"~/.claude/hooks/collab/detect_session.sh","timeout":5}]}]' ~/.claude/settings.json > /tmp/s.json
mv /tmp/s.json ~/.claude/settings.json
```

---

## 세션

### "이미 활성 세션이 있습니다"

```bash
/collab end           # 정상 종료
# 또는 강제
rm .collab/session.json
```

### "세션을 찾을 수 없습니다 (git hub)"

```bash
git fetch
git checkout main && git pull
ls docs/collab/      # 세션 디렉토리 확인
```

### "Issue를 찾을 수 없습니다 (github hub)"

```bash
gh repo view <owner/repo>     # 권한 확인
gh auth status                 # 인증 상태
```

### "이미 누군가 ID를 사용 중"

```
"참여할게 {ID} as C"   # 다른 ID 명시
```

---

## 작업 중

### LLM이 자연어를 잘못 매핑

```
A: "User 작업 끝났어"
Claude: [finish인지 보고 인지 모호 → 사용자 확인]
```

확인 단계가 매번 나오면 NL_TRIGGERS.md의 매핑 표 참고하여 더 명확하게 표현.

### 자동 work 등록이 안 됨

LLM이 Edit/Write를 호출하기 전에 conflict 체크를 안 했다면 수동으로:

```
"이거 충돌 안 나?"     # check op
"X 작업 시작"          # work op
```

### conflict_check.sh 결과가 이상함

```bash
# session.json의 others_activity가 비어있나?
cat .collab/session.json | jq '.others_activity'

# 비어있으면 sync 필요
"최신화"   # 또는 /collab status로 hub 갱신
```

### git push 실패 (rejected)

상대방이 base에 push했을 가능성:
```
"최신화"   # sync op
# 충돌 해결 후 다시 시도
```

### contract 파일이 자꾸 충돌

contract는 단독 수정 금지 원칙. 누군가 무단 수정 시:
```bash
# base 브랜치의 contract로 강제 복원
git checkout main -- src/.../UserService.kt
git commit -m "collab: revert unauthorized contract change"
```

---

## 종료/모드 전환

### `/collab end` 후에도 collab 모드 알림이 뜸

상위 디렉토리에 다른 .collab이 있을 수 있음:

```bash
find . .. ../.. -maxdepth 2 -name ".collab" -type d 2>/dev/null
rm -rf <wrong_path>/.collab
```

### `git stash pop` 실패

```bash
git stash list
git stash show -p stash@{N}    # 내용 확인
# 충돌 해결 후 git stash pop
```

### 시작 시 stash한 변경사항 어디 있나요?

```bash
git stash list   # "collab: auto-stash before start" 찾기
git stash pop stash@{N}
```

---

## Hub

### git hub: commit이 너무 많이 쌓임

`/collab work` `/collab finish`마다 hub 갱신 commit 발생. 해결:

1. `--hub github`로 변경 (commit 0)
2. 수동 squash:
   ```bash
   git rebase -i HEAD~10
   # collab 관련 commit들을 squash
   ```
3. `COLLAB_GIT_AUTOPUSH=0`로 push 지연

### git hub: status가 느림

매번 git pull 함:
```bash
COLLAB_GIT_AUTOPULL=0 /collab status
```

### github hub: rate limit

GitHub API 호출 제한. 잠시 대기 또는 토큰 갱신:
```bash
gh auth refresh
```

---

## 진단

```bash
~/PycharmProjects/collab-with-ai/doctor.sh
```

확인 항목:
- 의존성 (bash, git, gh, jq, python3)
- gh 인증 상태
- 설치 상태
- Hook 등록
- 활성 세션
- 백업 목록

---

## 비상 복구

세션이 망가진 경우:

```bash
# 1. 강제 종료
rm .collab/session.json

# 2. 변경사항 확인
git status
git stash list

# 3. 백업
cp -r .collab /tmp/collab-backup-$(date +%s)

# 4. stash 복원
git stash pop

# 5. 다시 join (필요시)
"참여할게 <session_id>"
```

---

## 그래도 안 되면

GitHub Issues로 보고:
https://github.com/MarrRang/collab-with-ai/issues

함께 첨부:
- `./doctor.sh` 출력
- `cat .collab/session.json` (있다면)
- `git log --oneline -10`
- 실행한 명령과 에러 메시지
