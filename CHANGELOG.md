# Changelog

All notable changes to **collab-with-ai** will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added (Phase 2 — 자동 work 등록)
- **PreToolUse hook** (`hooks/collab/pretool_check.sh`)
  - Edit/Write/MultiEdit 호출 직전 자동 발동
  - 활성 collab 세션이 있으면 영향 파일을 자동으로 conflict 체크
  - 충돌 감지 시 stderr로 LLM에게 알림 (차단 X — 사용자 자율성 보장)
  - debounce: `auto_registered_files`로 같은 파일 반복 알림 방지
  - macOS의 /tmp ↔ /private/tmp 심링크 정규화 (python3 realpath)
- `install.sh`: PreToolUse hook 자동 등록 (matcher: `Edit|Write|MultiEdit`)
- `uninstall.sh`: PreToolUse hook 등록 해제
- `doctor.sh`: PreToolUse hook 등록 여부 진단
- session.json schema에 `auto_registered_files` 필드 추가

### Changed (대규모 패러다임 전환)
- **외부 명령 6개 → 3개로 축소** (`/collab`, `/collab status`, `/collab end`)
- **자연어 트리거 중심** — 사용자가 "X 작업 시작" 같은 자연어로 의도 표현하면 LLM이 매핑
- **자동 conflict 감지** — Edit/Write 시 LLM이 영향 파일 추정 + 다른 worker 비교 자동 수행
- **`/collab end` 의미 변경** — 원복이 아닌 단순 모드 OFF (브랜치/파일 그대로 유지)
- **Plan 단계 선택화** — 분담 합의는 옵션, 자유 모드도 지원
- **active worker 모델** — tasks 중심에서 current_work + others_activity 중심으로 스키마 변경

### Added
- `git` hub adapter (default) — `docs/collab/{sid}/STATUS.md` + EVENTS.md 사용, gh CLI 불필요
- `hub.sh` 라우터 (어댑터 dispatcher)
- `conflict_check.sh` — 충돌 감지 헬퍼 (LLM 호출 없이 처리)
- `INTERNAL_OPS.md` — 모든 내부 op 통합 명세 (plan/join/work/finish/sync/check/end/propose/approve)
- `NL_TRIGGERS.md` — 자연어 → 내부 op 매핑 표
- `STATUS_TEMPLATE.md` — Hub body 형식 (active workers 중심)
- `CONFLICT_DETECTION.md` — 충돌 감지 알고리즘 명세

### Removed
- KakaoWork hub 계획 (로드맵에서 제외)
- 기존 SUBCMD_*.md 6개 (INTERNAL_OPS.md 1개로 통합 — 토큰 절약)
- ISSUE_TEMPLATE.md (STATUS_TEMPLATE.md로 통합)

## [0.1.0] - 2026-04-13

### Added
- First public scaffold. Awareness-First 협업 모델 + Git docs hub + GitHub Issue hub.
