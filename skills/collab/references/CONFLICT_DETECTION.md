# Conflict Detection

`work` / `check` op 호출 시 LLM이 수행하는 충돌 감지 알고리즘.

## 입력
- `intent`: 자연어 작업 의도
- `files` (선택): 사용자가 명시한 영향 파일

## 출력
- risk 점수: 🟢 LOW / 🟡 MED / 🔴 HIGH
- 충돌 상대 worker 목록
- 충돌 사유
- 추천 액션

## 단계

### 1. 영향 파일 추정 (LLM 책임)

사용자가 `files`를 명시하지 않은 경우:

1. **Intent 키워드 추출**
   - 도메인 명사 (User, Order, Payment 등)
   - 작업 동사 (추가, 수정, 리팩토링 등)

2. **코드베이스 탐색**
   ```bash
   # 도메인 키워드로 grep
   Grep tool로 키워드 검색 → 후보 파일 목록
   
   # 또는 graphify 활용 (있으면)
   /graphify query "{intent}"  → 관련 노드들의 파일
   ```

3. **사용자 확인**
   ```
   영향 예상 파일:
     • src/domain/model/User.kt
     • src/api/UserController.kt
   
   맞나요? [Y / 추가 / 제거]
   ```

### 2. Hub의 다른 active worker와 비교

```bash
scripts/conflict_check.sh files <file1> <file2> ...
```

이 스크립트는 LLM 호출 없이 처리:
- session.json의 `others_activity[].current_work.files`와 교집합
- 또는 hub의 STATUS.md / Issue body의 Active Workers 섹션 파싱

출력 (json):
```json
{
  "overlaps": [
    {
      "file": "src/.../UserService.kt",
      "other_worker": "jay",
      "other_intent": "환불 로직 추가"
    }
  ]
}
```

### 3. 의미적 분석 (LLM 책임)

`overlaps`이 비어있어도 다음을 LLM이 분석:

- **인터페이스 변경 영향**: 내가 만지는 파일이 contracts에 있다면 → 다른 사람 영향 추정
- **도메인 키워드 공유**: 다른 사람 intent에 같은 키워드 → 잠재 충돌
- **assignment 위반**: plan에 assignments가 있고, 내가 다른 사람 영역 침범 → 경고

### 4. Risk 점수 결정

| 점수 | 조건 |
|------|------|
| 🟢 LOW | overlaps 없음, 도메인 다름, assignments 위반 X |
| 🟡 MED | 도메인 같음, 또는 같은 모듈 다른 파일 |
| 🔴 HIGH | 같은 파일 동시 작업, 또는 contracts 변경, 또는 assignments 위반 |

### 5. 추천 액션

| risk | 추천 |
|------|------|
| 🟢 LOW | 그냥 진행 (조용히 work 등록) |
| 🟡 MED | 진행 + 알림 ("주의: jay와 같은 모듈입니다") |
| 🔴 HIGH | 옵션 메뉴 제시 (페어 / 대기 / 분리 / 진행) |

## 옵션 메뉴 (HIGH 시)

```
⚠️ 🔴 HIGH 충돌 위험:
  파일: {file}
  당신: {your_intent}
  jay: {their_intent} (started 5분 전)

옵션:
  1. jay에게 페어 요청 (hub 코멘트 자동 게시)
  2. jay 끝날 때까지 대기 (예상: ~30분)
  3. 변경분을 별도 파일/메서드로 분리
  4. 그냥 진행 (rebase로 해결)

선택 [추천: 1]:
```

선택에 따라:
- 1: hub에 페어 요청 코멘트 + session.json에 "waiting for pair" 표시
- 2: hub에 대기 표시 + jay finish 알림 시 LLM이 사용자에게 통지
- 3: 사용자가 분리 방법을 LLM과 상의
- 4: work 등록하고 진행 (위험 인지된 상태로)

## LLM 책임 / 스크립트 책임 분리

| 작업 | 담당 |
|------|------|
| Intent 분석, 키워드 추출 | LLM |
| 영향 파일 추정 | LLM (Grep/Glob 도구 사용) |
| Hub의 다른 worker 조회 | `conflict_check.sh` |
| 파일 교집합 계산 | `conflict_check.sh` |
| 의미적 충돌 (인터페이스 영향 등) | LLM |
| Risk 점수 산정 | LLM |
| 추천 액션 | LLM |
| 옵션 실행 (코멘트 게시 등) | LLM이 `hub.sh` 호출 |

스크립트는 단순 비교/조회만, 의미적 판단은 LLM. 토큰 절약 + 정확도.

## 토큰 절약 팁

- intent → 영향 파일 추정은 보통 2-3개 Grep으로 충분
- graphify 결과가 있으면 활용 (대규모 grep 회피)
- 영향 파일이 5개 이상이면 사용자에게 보여주고 좁히기
- conflict_check.sh 결과가 비어있으면 더 이상 LLM 분석 안 함 (LOW 결정)

## False Positive 방지

- "User"라는 키워드가 wade의 'UserController' 의도와 jay의 'OrderUser 사용' 의도 모두에 있어도, 실제 파일이 다르면 LOW
- contracts에 있는 파일도 read-only 사용이면 의미적 충돌 X (LLM 판단)
- 사용자가 "그냥 진행" 선택했으면 다음에 같은 충돌 다시 알리지 않음 (suppress)

## False Negative 방지

- 코드베이스 탐색이 부정확하면 의미적 분석으로 보완
- "이 의도가 다른 사람 작업과 겹칠 수 있나요?" 자체 검토 단계 추가 (LLM 자체 verify)

## 출력 예시

### LOW
```
✅ 충돌 없음. 진행하세요.
영향 파일: src/domain/model/User.kt
다른 worker: 없음
```

### MED
```
⚠️ 주의: 같은 모듈 작업
영향 파일: src/domain/service/UserService.kt
다른 worker: jay (UserController 작업 중, 다른 파일)
추천: 진행하되, sync로 자주 동기화
```

### HIGH
```
🔴 충돌 위험: 같은 파일
영향 파일: src/domain/service/UserService.kt
다른 worker: jay
  - 의도: "환불 로직"
  - 시작: 5분 전
  - 사용 예정: refund_count 증가

당신:
  - 의도: "User 검색 API"
  - 사용 예정: searchByEmail 메서드 추가

옵션:
  1. jay에게 페어 요청
  2. jay 끝날 때까지 대기
  3. 변경 분리
  4. 그냥 진행
```
