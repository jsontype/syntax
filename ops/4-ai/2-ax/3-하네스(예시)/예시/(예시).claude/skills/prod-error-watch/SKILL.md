---
name: prod-error-watch
description: 운영(app2-entry-prod) 에러를 약 3시간 간격으로 집계·분석해 Slack #app2_alert_prod 에 게시하는 상주 루프 운영 스킬. 「운영 에러 감시」「에러 집계 루프」 등으로 발동. /loop 와 조합해 사용한다.
---

# prod-error-watch

운영 에러 정기 집계 → 기존/신규 분류 → Slack 게시를 수행하는 상주 루프의 절차서.
**이 SKILL.md 와 state.json 만으로 루프를 재개할 수 있도록**, 절차는 자기 완결적으로 작성한다.

## 기본 정보

| 항목 | 값 |
|---|---|
| 대상 환경 | `app2-entry-prod`(app2-entry-interview-prod) |
| 대상 서비스 | `web` + `api`(log-collection 스킬의 카테고리) |
| 집계 간격 | 3시간(wakeup 은 1시간마다, 3h 경과 시에만 실행) |
| Slack 채널 | `#app2_alert_prod`(ID: `C0000000002`) |
| 리포트 링크 | `https://company.entry-interview.app0-ai.example/company-report/{session_id}` |
| 상태 파일 | `.claude/logs/prod-error-watch/state.json` |
| 기존 패턴 | `.claude/skills/prod-error-watch/known-errors.yaml` |
| 집계 스크립트 | `.claude/skills/prod-error-watch/scripts/aggregate_errors.py` |

### state.json 스키마

```json
{
  "last_window_end": "2026-06-11T15:00:00+09:00",
  "last_post_ts": "2026-06-11T15:05:12+09:00",
  "pending_summary": null,
  "cycle_count": 12
}
```

`pending_summary`: Slack 게시에 실패한 사이클의 요약 문자열(다음 사이클에서 함께 게시).

## 사상 → CS 조작 매핑(진행 불가 스레드용)

blocking 확정 세션의 「① 사내 CS 대응」에 낼 권장 조작. web 면접 로그 상세 드로어 >「···」 메뉴의 조작에 대응.

| 사상 카테고리(대표 패턴 id) | 권장 CS 조작 | 효과·주의 |
|---|---|---|
| 면접 진행 불가(interview-response-5xx / -5xx-api / dialogue-request-error / interview-response-valueerror-empty-max / -empty-content / synthesize-speech-5xx / -5xx-api / tts-* / llm-chain-invoke-fail-competency) | **면접 횟수 리셋** | 세션 삭제 + 횟수 리셋 + 리포트 비표시·**취소 불가**. 사전에 리포트 확인. → 재응시 가능 |
| 지원자용 리포트 생성 오류(feedback-report-5xx / feedback-report-generate-500-api) | **지원자용 리포트 재분석** | 지원자용 리포트 재생성 |
| 기업용 리포트 생성 오류(interview-summary-5xx / interview-summary-update-500-api) | **기업용 리포트 재분석** | 기업용 요약 재생성 |
| 제출 완료를 되돌리는 운용 판단 시(자동 검지하지 않음) | **반려** | 제출 완료→제출 예정 |

- config.yaml 누락(feedback-report-config-not-found / interview-summary-config-not-found)이 직접 원인인 생성 실패는 **CS 재분석으로는 고쳐지지 않는다**. 서브에이전트는 「dev 대응: 대상 기업의 config.yaml 배치」로 안내한다(CS 조작 권장은 붙이지 않음)
- 리셋은 되돌릴 수 없다. 서브에이전트가 「진행 불가·미회복」이라고 확증을 가진 경우에만 권장한다
- 매핑은 이 표를 데이터로 참조한다(처리는 범용으로 유지)

## 사이클 절차

### 0. 기동 판정과 인증 확인

`state.json` 의 `last_window_end` 에서 3시간이 지나지 않았으면, 아무것도 하지 않고 ScheduleWakeup(3600s) 후 종료.
3시간 이상 지났으면 집계를 실행한다. 집계 윈도우는 `last_window_end` ~ 현재 시각.
(윈도우가 6시간을 넘는 경우=세션 정지에서 복귀했을 때도, 그대로 전 범위를 1회에 집계해도 된다.
다만 fetch 의 limit 1000 건에 걸리면 시간을 분할한다)

집계 실행 전에 `gcloud auth print-access-token --quiet > /dev/null` 로 인증을 확인한다. 만료됐으면:

1. PushNotification 으로 「prod-error-watch: gcloud 인증 만료. `! gcloud auth login` 을 실행해 주세요」라고 알림
2. Slack alert 채널에 「⚠️ 수집 건너뜀(gcloud 인증 만료)」을 게시(Slack 은 gcloud 와 독립적으로 동작한다)
3. state.json 은 **갱신하지 않고** ScheduleWakeup(3600s). 재인증 후 다음 사이클에서 미집계 윈도우를 한꺼번에 회수한다
4. 인증 만료 알림은 연속 사이클에서 중복시키지 않는다(state.json 에 `auth_notified: true` 를 세우고, 복구 시 지운다)

### 자동 허가의 전제(개인 설정)

`.claude/settings.local.json` 에 아래 내용이 설정돼 있을 것(설정하지 않으면 각 단계에서 확인 프롬프트가 뜬다):

- PreToolUse 훅 `~/.claude/hooks/slack-channel-allow.sh` — C0000000002 대상의
  `slack_send_message` 만 자동 허가
- permissions.allow — `fetch_logs.sh` / `aggregate_errors.py` / `gcloud auth print-access-token` /
  state.json 쓰기 / known-errors.yaml 편집

### 1. 로그 수집

```bash
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "<last_window_end>" "<now>" 'severity>=ERROR'
.claude/skills/log-collection/scripts/fetch_logs.sh api app2-entry-prod \
  "<last_window_end>" "<now>" 'severity>=ERROR'
```

- 실패(인증 만료 등)하면 1회 재시도. 다시 실패하면 Slack 에
  「⚠️ prod-error-watch: 로그 수집 실패(gcloud 인증 만료 가능성. `! gcloud auth login` 을 실행해 주세요)」
  를 게시하고, state.json 은 **갱신하지 않고**(다음 사이클에서 같은 윈도우를 재시도), ScheduleWakeup 후 종료.

### 2. 기계 집계

```bash
python3 .claude/skills/prod-error-watch/scripts/aggregate_errors.py \
  --known .claude/skills/prod-error-watch/known-errors.yaml \
  --window-start "<last_window_end>" --window-end "<now>" \
  .claude/logs/<수집한 web 파일>.json .claude/logs/<수집한 api 파일>.json
```

출력: `by_pattern`(기존 패턴별 건수·blocking 의 session 목록) / `new_candidates`(미분류) /
`by_category` / `timeline`(1h 단위 JST).

### 3. 서브에이전트 분석

메인 세션에서 원본 로그를 읽지 말 것. 집계 JSON 을 서브에이전트(general-purpose)에 넘기고,
아래를 의뢰한다:

- `new_candidates` 의 각 패턴 해석(버그인지·환경 기인인지·중요도·blocking 해당 여부).
  필요하면 `.claude/logs/` 의 원본 로그 해당 항목을 읽어 근거를 확인한다
- backend-5xx 가 많으면, 같은 윈도우의 api 로그에서 대응하는 에러·지연의 근거를 추출
- 판단 기준은 `interview-bug-investigation` 스킬의 정상치 기준
  (interview_response 1-3초 / synthesize_speech 0.2-0.8초)을 참조
- 반환 형식:
  - 신규 후보별 {해석, 권장 중요도, known-errors.yaml 추기안}, api 쪽 소견
  - **`confirmed_blocking_sessions`**: blocking 확정(미회복)으로 판정한 세션 배열. 각 요소:
    `{ session_id, user_id(없으면 null), ts_jst, event_plain(사상의 평이한 표현. 발화/응답 본문·기술 스택은 포함하지 않음),
       recommended_op（reset | reanalyze_applicant | reanalyze_company | dev_config | revert）,
       company_name(referer/job_code에서 추출, 불명이면 null), job_code(추출 가능하면, 없으면 null)}`
  - blocking 패턴이 계상되어 있어도 **회복 완료(System B 일시적 현상 등)**면 confirmed_blocking_sessions에 넣지 않는다(@here/스레드를 내지 않기 위해)
  - recommended_op는 「사상 → CS 조작 매핑」 표에 따라 하나를 고른다. config 누락이 직접 원인이면 dev_config
  - **`should_at_here`**: confirmed_blocking_sessions가 1건 이상이거나 대응 필요로 판정한 신규가 있으면 true

### 4. Slack 게시

`mcp__claude_ai_Slack__slack_send_message` 로 channel `C0000000002` 에 게시. 포맷:

```
<!here>                        ← 🚨진행 불가 계상 또는 「대응 필요로 판정된 신규」가 있는 회차에만 부여(후술하는 발화 조건)
📊 운영 에러 집계 6/11 12:00~15:00 JST(총 42건 / 직전 대비 +8)

🚨 진행 불가 가능성(기존 포함·N건)   ← blocking 패턴 계상이 있을 때만(가장 중요·맨 앞에 낸다)
• <cause> × <건수>
  → <session_id 링크(최대 10건, 초과는 「외 N 건」)>

⚠️ 신규 패턴(N건)        ← new_candidates 가 있을 때만
• `<메시지>` × <건수> — <서브에이전트의 해석 1줄>
  user_id: xxx / session_id: yyy
  → https://company.entry-interview.app0-ai.example/company-report/yyy

✅ 기존 노이즈(N건)
<카테고리>      ████████ <건수>     ← 바는 건수 비율로 스케일

시계열(1h 단위)
12:00 █████ 14
13:00 ████████ 19
```

- **`@here` 멘션**: 「사람을 불러야 할 사상」이 있는 회차**에만**, 메시지 맨 앞에 `<!here>`(표시는 `@here`)를 붙인다.
  발화 조건은 다음 중 하나:
  1. 🚨진행 불가 가능성(blocking=true 패턴 계상)이 1건이라도 있다
  2. ⚠️신규 패턴 중, **서브에이전트가 blocking 또는 대응 필요로 판정한** 것이 있다
  - 붙이지 않는 경우: 평상시(신규 없음·blocking 없음) / 신규가 있어도 **전부 비blocking 의 기존 계열 변종**
    (품질 모니터링·리포트 생성·LLM 쿼터 수반 등, 서브에이전트가 「지속 감시만」으로 판정한 것).
    이 경우는 ⚠️신규 섹션은 내되 `@here` 는 붙이지 않고, 일반 게시에 그친다
  - 판단은 단계 3 서브에이전트 분석의 「종합 판정(@here 를 해야 하는지)」을 따른다
  - confirmed_blocking_sessions가 있으면 본 게시 후 단계 4.5에서 스레드 답글을 단다(@here는 본 게시물에만)
- 평상시(신규 없음·blocking 없음)에도 짧은 글로 게시한다(헤더 + 기존 노이즈 + 시계열만)
- 게시 실패 시에는 1회 재시도. 다시 실패하면 state.json 의 `pending_summary` 에 본문을 저장하고,
  다음 사이클에서 2회분을 한꺼번에 게시한다

### 4.5 진행 불가 스레드 답글(confirmed_blocking_sessions가 있을 때만)

단계 3 서브에이전트의 `confirmed_blocking_sessions`가 1건 이상이면, 본 요약 게시의 반환값
`message_ts`를 부모로 **세션마다 스레드 답글 1개**를 게시한다(`slack_send_message`의 `thread_ts`에
본 게시물의 `message_ts`를 지정). `@here`는 본 게시물에만·스레드에는 붙이지 않는다.

- 최대 5세션까지. 초과분은 마지막 스레드 답글 끝에 「그 외 N건(session_id 열거)」
- `recommended_op` → 조작명/안내문 대응:
  - `reset` → 「면접 횟수 리셋」(⚠ 세션 삭제 + 리포트 비표시 + 취소 불가. 사전에 리포트 확인)
  - `reanalyze_applicant` → 「지원자용 리포트 재분석」
  - `reanalyze_company` → 「기업용 리포트 재분석」
  - `revert` → 「반려」
  - `dev_config` → 「dev 대응: 대상 기업의 config.yaml 배치(CS 드롭다운 조작으로는 고쳐지지 않음)」
- `{기업명}`은 company_name, 없으면 「귀사」
- jobCode를 추출했으면 ①에 `/jobs/{job_code}/dashboard/interview-logs`를 병기, 없으면 절차만
- ②지원자용 문안은 **reset / reanalyze_applicant 일 때 송부**. reanalyze_company / dev_config / revert 는 기업·dev 측 대응이라 지원자 연락이 보통 불필요하므로 ②는 「(지원자 연락은 보통 불필요)」로 생략해도 된다
- 리포트 링크: `https://company.entry-interview.app0-ai.example/company-report/{session_id}`
- 개인정보: 스레드에도 지원자 발화·VH 응답 본문은 싣지 않는다. 플레이스홀더 `{지원자명}{면접URL}{문의처}`는 CS가 보완

**스레드 답글 포맷(1세션=1답글):**
```
🚨 대응 필요 세션({i}/{n})｜사상: {event_plain}
session_id: {session_id} / user_id: {user_id} / 발생: {ts_jst}
상세·리포트: https://company.entry-interview.app0-ai.example/company-report/{session_id}

①【사내 CS 대응】권장 조작: {조작명}
   web 면접 로그 상세 드로어 >「···」>「{조작명}」
   {jobCode 추출 시: /jobs/{job_code}/dashboard/interview-logs}
   {reset인 경우: ⚠ 세션 삭제 + 리포트 비표시 + 취소 불가. 사전에 리포트 확인}
   → 조작 완료 후 ②를 지원자에게 송부(필요한 경우)

②【지원자용 문안(복사·대응 완료 후 송부)】
   {지원자 이름}님
   AI 면접 도중에 문제가 발생하여 불편을 드려 죄송합니다.
   {reset 시: 응시 횟수를 리셋했사오니, 번거로우시겠지만 다시 응시해 주시기 바랍니다.}
   {reanalyze 시: 리포트를 다시 생성했습니다.}
   {면접 URL or 리포트 URL} / 문의: {창구}

③【고객 기업(HR)용 1차 통보】
   {기업명}의 지원자 1명이 AI 면접에서 {event_plain}을(를) 겪었습니다. {대응} 완료했습니다.
   대상: session_id {session_id}({ts_jst})
```

- 게시 실패 시에는 1회 재시도. 다시 실패하면 본체 요약은 이미 게시됐으므로 이중 게시는 하지 않고, 메인 응답에
  「스레드 게시 실패(session_id 열거)」를 기록하고 계속한다

### 5. 후처리

- 신규 패턴 중 재발이 예상되는 것은 known-errors.yaml 에 추기
  (id / match / layer / category / blocking / since / note 필수. **커밋은 하지 않는다**)
- state.json 을 갱신(`last_window_end` = 이번의 `<now>`, `cycle_count` 증가)
- ScheduleWakeup(3600s, prompt 는 /loop 의 원래 입력을 그대로)

## 주의 사항

- 메인 세션의 컨텍스트 절약을 위해, **원본 로그 JSON 을 메인에서 Read 하지 않는다**
  (집계는 스크립트, 심층 분석은 서브에이전트의 책무)
- 같은 조건의 로그는 다시 수집하지 않는다(`.claude/logs/` 의 기존 파일을 확인)
- known-errors.yaml 의 git 커밋은 사용자가 의뢰할 때만
- blocking 의 정의: 「후보자가 면접을 시작/지속할 수 없게 될 수 있음」. 신규 패턴의 blocking 판정이
  애매하면 true 쪽으로 기울여 개별 표시한다(놓치는 것보다 과잉 보고를 허용)
