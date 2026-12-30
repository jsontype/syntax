# 운영 에러 정기 감시 루프(prod-error-watch) 설계·구현 계획

작성일: 2026-06-11
상태: 설계 승인 완료·구현 중

## 목적

운영(app2-entry-prod)에서 발생하는 에러를 약 3시간 간격으로 집계·분석해,
Slack `#app2_alert_prod`(C0000000002)에 게시하는 상주 루프를 구축한다.

- 중요도의 축은 「**후보자가 면접을 진행할 수 없게 되었는가(blocking)**」
- 기지 패턴과의 차이로 **신규 에러를 검출**한다
- blocking / 신규 에러에는 user_id / session_id와
  `https://company.entry-interview.app0-ai.example/company-report/{session_id}`의 리포트 링크를 부여

## 결정 사항(브레인스토밍 결과)

| 논점 | 결정 |
| --- | --- |
| 실행 기반 | `/loop`로 세션 상주(ScheduleWakeup 상한이 1h이므로, 1h마다 기상→3h 경과 시에만 집계 실행) |
| 집계 대상 | `web` + `api`를 매번 둘 다(app2-entry-prod, severity>=ERROR) |
| 기지 패턴 관리 | 리포지토리 내 `known-errors.yaml`(git 관리·팀 리뷰 가능) |
| 시각화 | 코드 블록의 바 차트(카테고리별·시계열) |
| ID/링크 부여 | 요주의·신규만 개별 표시. **기지라도 blocking이면 개별 표시** |
| 처리 구성 | jq 집계 스크립트(결정적 처리) + 서브에이전트(분석) + 메인(Slack 게시만) |

## 구성

```
.claude/skills/prod-error-watch/
├── SKILL.md               # 루프의 운용 절차(컨텍스트 압축 후에도 복귀할 수 있는 자기 완결적 기술)
├── known-errors.yaml      # 기지 패턴 정의(초기 데이터는 20260607 집계에서 이식)
└── scripts/
    └── aggregate_errors.sh  # 원시 로그 JSON → 집계 JSON(jq, 결정적 처리)

.claude/logs/prod-error-watch/
└── state.json             # 직전 집계 윈도 종단 시각 등(gitignore 영역)
```

로그 취득은 기존 `log-collection` 스킬의 `fetch_logs.sh`를 이용.
해석 관점(정상값의 기준·이상 패턴)은 `interview-bug-investigation` 스킬을 참조.

## known-errors.yaml 스키마

```yaml
patterns:
  - id: dialogue-request-504          # 고유한 slug
    match: 'interview_response.*504'  # 정규 표현식(jq의 test()로 평가)
    layer: client | server | http     # ①stdout ②HTTP 5xx ③클라이언트 action-log 중 하나
    category: backend-5xx             # 집계 카테고리
    cause: ai-backend 의 처리 지연       # 추정 원인
    blocking: true                    # 면접 진행 불능이 될 수 있는지
    since: 2026-06-07                 # 최초 관측일
    note: 관련 PR 등의 비고
```

초기 패턴(6/7 집계 `docs/work/bug/2026/20260607-web-prod-error-aggregation.md`에서):

- **server 계층**: NotAuthorizedException(non-blocking) / PasswordResetRequiredException /
  Failed to find Server Action / window is not defined
- **http 계층**: synthesize_speech 500/503(blocking) / interview_response 504/500(blocking) /
  quality-monitor 500 / feedback_report 504/500 / interview_summary 504 /
  report-status 500 / upload-video-chunk 500
- **client 계층**: Requested device not found(blocking) / Could not start video source(blocking) /
  Timeout starting video source(blocking) / Permission denied 계열(blocking) /
  Device in use(blocking) / React #419 / MediaPipe WASM 3종(#4262에서 지혈 완료·관찰 필요) /
  createImageBitmap / Failed to fetch / Loading chunk failed /
  dialogue-request-error(blocking)

## 사이클 흐름

1. **기상 판정**: state.json의 `last_window_end`에서 3h 미경과면 바로 ScheduleWakeup(3600s) 하고 종료
2. **로그 취득**: `fetch_logs.sh web app2-entry-prod <last_end> <now>`와 동일하게 `api`
3. **기계 집계**: `aggregate_errors.sh`가 아래를 출력(컴팩트한 JSON)
   - 패턴별 매치 건수(카테고리·blocking·계층 포함)
   - 미매치 엔트리(= 신규 후보)의 원시 메시지·건수
   - blocking 패턴의 user_id / session_id 목록
   - 1시간 단위의 시계열 건수
4. **서브에이전트 분석**: 집계 JSON + 신규 후보의 발췌를 넘겨,
   신규 패턴의 해석·중요도 판정·api 로그와의 대조 결과를 구조화 요약으로 수령
5. **Slack 게시**: 메인이 정형해 C0000000002에 게시
6. **갱신**: 신규 패턴을 known-errors.yaml에 추가 기록(커밋하지 않음), state.json 갱신
7. ScheduleWakeup(3600s)

## Slack 게시 포맷

```
📊 운영 에러 집계 6/11 12:00~15:00 JST(총 42건 / 직전 대비 +8)

🚨 신규 패턴(1건)
• `TypeError: ...`
  user_id: u_123 / session_id: s_456
  → https://company.entry-interview.app0-ai.example/company-report/s_456

⚠️ 진행 불능 가능성(기지 포함·8건)
• interview_response 504 × 3 → s_789, s_790, s_791(각 링크)
• 카메라 기동 실패 × 5 → ...

✅ 기지 노이즈(33건)
로그인 실패      ████████ 24
권한 거부         ███ 6

시계열(1h 단위)
12:00 █████ 14
13:00 ████████ 19
14:00 ███ 9
```

- 개별 링크는 최대 10건에서 잘라냄(초과분은 건수 표시)
- 평상시(기지 노이즈만)에도 짧은 글로 매번 게시
- session_id를 취득할 수 없는 에러는 ID 불명으로서 건수만

## 에러 내성

- gcloud 실패(인증 만료 등): 1회 재시도 → 실패하면 Slack에 「⚠️ 로그 수집 실패」를 게시하고 루프 계속
- Slack 게시 실패: 재시도 → 실패 시에는 요약을 로컬에 저장하고 다음 사이클에서 2회분 보고
- 컨텍스트 압축 후에도 SKILL.md + state.json에서 절차를 복원할 수 있게 한다

## TODO

- [x] Phase 1: 실제 로그 검증 — 캐시 로그로 구조 확인 완료
      (client 계층: `jsonPayload.metadata.session_id` / `jsonPayload.user_id`,
      server 계층: `jsonPayload.context` 안에 sessionId, http 계층: URL 내의 UUID.
      `action_type: error`의 메시지 필드만 실제 로그 미확인 → 최초 사이클에서 검증)
- [x] Phase 2: known-errors.yaml 작성(22개 패턴 이식, blocking 플래그 포함)
- [x] Phase 3: scripts/aggregate_errors.py 작성(jq가 아니라 Python+pyyaml로 변경. 결정적 처리는 동일)
      캐시의 ERROR 엔트리 2건으로 테스트 완료(분류·session_id 추출·신규 후보 그루핑 동작 확인)
- [x] Phase 4: SKILL.md 작성
- [x] Phase 5: 최초 집계 실행 완료(2026-06-12 15:16, 윈도 6/11 17:00~6/12 15:16의 160건)
      Slack 게시 완료: https://company1.slack.com/archives/C0000000002/p0000000000000000
      known-errors.yaml에 api-server 계층 중심의 11개 패턴을 추가(미분류 96→0건)
      요주의 검출: company35_v2 ValueError(400으로 진행 불능) / Azure TTS SSML BadRequest
- [ ] Phase 6: /loop 시작(1h wakeup / 3h 실행) — 포맷 확인 대기

state.json: `last_window_end = 2026-06-12T15:16:00+09:00` / cycle_count = 1

## v2 운용 설계(2026-06-12 추가)

- Slack 자동 허가: `~/.claude/hooks/slack-channel-allow.sh`(개인 영역)가 PreToolUse에서
  C0000000002 대상만 자동 허가. `.claude/settings.local.json`에 등록(개인 설정·커밋 대상 외)
- permissions.allow에 fetch_logs / aggregate_errors / gcloud token 체크 / state 쓰기를 추가
- 인증 만료 시: PushNotification + Slack 알림 + 윈도 이월(SKILL.md 참조).
  재인증은 사용자가 `! gcloud auth login`을 실행(며칠에 1회 상정)
