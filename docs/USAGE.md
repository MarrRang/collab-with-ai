# Usage

`/collab` 스킬의 사용법.

## 외울 명령은 3개

| 명령 | 역할 |
|------|------|
| `/collab` | 만능 — 컨텍스트 보고 다음 단계 안내 |
| `/collab status` | 누가 뭐 하고 있나 |
| `/collab end` | collab 모드 해제 (브랜치 유지) |

## 자연어 트리거

나머지는 자연어로. LLM이 매핑.

| 사용자 표현 | 내부 처리 |
|-----------|----------|
| "X랑 같이 Y 만들거야" | 협업 세션 시작 + plan 초안 |
| "참여할게 {ID}" | 기존 세션 join |
| "동의해" / "OK" | plan approve |
| "OrderService는 페어로 하자" (plan 단계) | propose 코멘트 게시 |
| "이제 X 작업 시작" | work 등록 + 자동 conflict 체크 |
| "끝났어" / "다 했어" | finish 처리 |
| "최신화" / "동기화" | sync (git fetch + 상태 갱신) |
| "이거 충돌 안 나?" | check (work 등록 없이 미리 보기) |

## 자동 동작 (사용자 명령 없음)

LLM이 알아서:

| 상황 | 자동 처리 |
|------|----------|
| 코드 작성 시작 (Edit/Write) | 영향 파일 추정 → conflict 체크 → 안전하면 work 자동 등록 |
| `git commit` 만든 후 | "이거 finish 처리할까요? [Y/n]" |
| 다른 사람 hub 갱신 감지 | 다음 응답에 자연스럽게 알림 |

## 세션 시작

방법 1: 자연어
```
"X랑 같이 Y 만들거야"
"X와 Y 협업 시작"
```

방법 2: 명령
```
/collab     ← 활성 세션 없으면 시작 안내
```

## 세션 참여

방법 1: 자연어
```
"참여할게 collab-20260413-order"
"42번 이슈 join할게"
```

방법 2: 명령
```
/collab     ← LLM이 join 안내
```

## 작업 등록

방법 1: 자연어
```
"이제 User entity 작업 시작"
"OrderService에 환불 메서드 추가할거야"
```

방법 2: 자동
```
사용자가 코드 작성 시작 → LLM이 자동으로 등록 (위험 시 알림)
```

## 작업 완료

방법 1: 자연어
```
"끝났어"
"User entity 다 했어"
```

방법 2: 자동
```
사용자가 git commit 만들면 LLM이 "finish 할까요?"
```

## 충돌 감지

LLM이 자동:
1. work 등록 시 영향 파일 추정
2. hub의 다른 active worker와 비교
3. risk 점수 (LOW/MED/HIGH)
4. 위험 시 옵션 메뉴 제시

옵션 메뉴 예:
```
⚠️ HIGH 충돌 위험:
  파일: src/service/UserService.kt
  당신: "User 검색 API" 의도
  jay: "환불 로직" (5분 전 시작)

옵션:
  1. jay에게 페어 요청
  2. jay 끝날 때까지 대기
  3. 변경 분리
  4. 그냥 진행

선택 [추천: 1]:
```

## Hub 선택

세션 시작 시 hub 종류 결정:

```
"X랑 같이 Y 만들거야 (--hub github --repo myorg/myrepo)"
```

또는 자연어:
```
"X랑 같이 Y 만들거야. GitHub Issue로 진행하자"
```

기본은 git docs hub (가장 가벼움).

## 종료

```
/collab end
또는
"끝낼게"
"나갈게"
```

종료 의미:
- session.json 삭제 (collab 모드 OFF)
- 브랜치/파일 그대로 유지
- 자유 작업 가능
- 다음에 다시 참여하려면 join

## 환경변수

| 변수 | 기본값 | 설명 |
|------|--------|------|
| `COLLAB_GIT_AUTOPULL` | `1` | git hub 사용 시 read 전 자동 pull |
| `COLLAB_GIT_AUTOPUSH` | `1` | git hub 사용 시 write 후 자동 push |

오프라인 작업:
```bash
COLLAB_GIT_AUTOPULL=0 COLLAB_GIT_AUTOPUSH=0 /collab status
```
