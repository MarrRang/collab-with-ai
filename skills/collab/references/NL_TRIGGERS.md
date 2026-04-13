# Natural Language Triggers

사용자가 협업 관련 의도를 **자연어**로 표현했을 때, LLM이 어떤 internal op으로 매핑할지 가이드.

## 매핑 표

| 사용자 표현 (예) | Internal Op | 추출할 인자 |
|------------------|-------------|-------------|
| "X랑 같이 Y 만들거야" / "Y 기능 협업하자" | `plan` | spec=Y, 협업자=X |
| "참여할게 {ID}" / "join할게" / "{ID} 참여" | `join` | session_id 또는 issue_number |
| "이제 X 시작" / "X 작업할게" / "X 만들거야" | `work` | intent=X |
| "끝났어" / "다 했어" / "완료" | `finish` | (현재 작업) |
| "{X}한테 의견 보낼게" + 변경 제안 | `propose` | 제안 내용 |
| "동의해" / "OK" / "approve" (plan 단계) | `approve` | (현재 plan) |
| "이거 충돌 안 나?" / "다른 사람이랑 안 겹쳐?" | `check` | (현재 의도) |
| "최신화" / "동기화" / "받아오자" | `sync` | - |
| "지금 누가 뭐 해?" / "상황 알려줘" | `status` | - |
| "끝낼게" / "나갈게" / "협업 종료" | `end` | - |

## 매핑 원칙

1. **모호하면 묻기** — "이게 work 시작인가요? finish인가요?" 식으로 1번만 확인
2. **인자 자동 추출** — 사용자가 명시 안 해도 컨텍스트에서 추론
3. **확인은 짧게** — "[Y/n]" 한 번, 부담 최소
4. **잘못 해석하면 즉시 취소 가능** — "취소" / "아니" 한 마디로

## 자동 트리거 (사용자 명령 없이)

LLM이 다음 상황에서 op을 **사용자에게 제안**하거나 **자동 수행**:

| 상황 | LLM 동작 | 사용자 확인 필요? |
|------|---------|------------------|
| 활성 세션 + Edit/Write 첫 호출 | `check` 자동 실행 → 안전하면 `work` 자동 등록 | 위험 시에만 알림 |
| 활성 세션 + `git commit` 실행 | "완료된 거 같은데, finish 처리할까요?" | Y/n 한 번 |
| 활성 세션 + hub 변경 감지 | 다음 응답에 자연스럽게 알림 ("jay가 …") | 알림만, 확인 불요 |
| 다른 worker가 내 작업 영역 침범 알림 | 즉시 사용자에게 노출 + 옵션 제시 | Y/선택 |

## 토큰 절약 가이드

- 자연어 매핑은 SKILL.md에서도 짧게 언급 (전체 표는 이 파일)
- 매핑 결과는 사용자에게 **한 줄로** 보고: "→ work 등록했습니다"
- INTERNAL_OPS.md는 op 호출 시에만 lazy load

## 예시 시나리오

### 시나리오 1: 협업 시작

```
User: "jay랑 같이 Order 기능 만들거야. spec은 docs/order.md야"

LLM 매핑: plan
인자: spec=docs/order.md, collaborators=[jay], me=A

LLM 동작:
1. INTERNAL_OPS.md의 'plan' 섹션 읽기
2. 명세대로 spec 분석 + 분담 초안
3. hub에 plan 게시
4. 사용자에게 결과 보고: "plan 초안 만들어서 hub에 게시했어요. jay에게 '/collab join {sid}'  전달하세요."
```

### 시나리오 2: 작업 등록 (자동 conflict 체크)

```
User: "User entity 만들기 시작할게"

LLM 매핑: work
인자: intent="User entity 만들기"

LLM 동작:
1. INTERNAL_OPS.md의 'work' 섹션 읽기
2. 영향 파일 추정 (User entity → src/domain/model/User.kt)
3. conflict_check.sh 호출
4. 안전 → hub에 work 등록
5. 보고: "User entity 작업 시작했어요. 충돌 없음. 진행하세요."

또는 위험 시:
   "⚠️ jay가 User 도메인 작업 중이에요. 의도: 'User CRUD 기본'.
    당신 의도와 겹쳐요. 어떻게 할까요?
    1. jay에게 의도 공유하고 페어로
    2. jay 끝날 때까지 대기
    3. 그냥 진행 (rebase로 해결)
    [Y=1 / 2 / 3]"
```

### 시나리오 3: 자동 감지 (사용자 명령 X)

```
[활성 세션 중. 사용자가 work 등록 안 한 상태에서 갑자기 코드 작성 시작]

User: "src/api/UserController.kt 파일에 검색 endpoint 추가해줘"

LLM:
[Edit 도구 호출 직전 — 자동 감지 트리거]
[영향 파일: UserController.kt]
[hub 조회 → 다른 worker 없음]
[자동으로 'work' op 수행]
"잠깐, work 등록부터 할게요. → '검색 endpoint 추가' 등록 완료. 충돌 없음.
이제 코드 추가하겠습니다."
[Edit 실행]
```

### 시나리오 4: 모호한 표현

```
User: "이거 OrderService 끝났어"

LLM: 
[모호: finish인지 일반적 보고인지 불확실]
"OrderService 작업을 finish 처리할까요? (hub의 진행 상태가 'done'으로 표시됩니다)
[Y/n]"
```

## SKILL.md와의 분리

- **SKILL.md**: "자연어 트리거 우선" 정도만 언급. 매핑 표는 여기.
- **이 파일**: LLM이 매핑이 모호할 때만 lazy load.
- **INTERNAL_OPS.md**: 매핑 결정 후 해당 op 명세를 lazy load.

→ 토큰 절약 (필요한 파일만 읽음).
