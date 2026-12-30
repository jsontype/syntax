# company3 면접 중 화면이 암전되고 촬영(녹화)을 할 수 없게 됨

면접 도중 화면이 어두워져 촬영(녹화)을 할 수 없게 되었다는 문의가 company3(company3) 앞으로 들어왔다. 같은 지원자의 1번째 실시는 정상이었으나, 이번에 문제가 일어난 것은 아마 2번째 이후의 실시다.

- **발견일**: 2026-07-15
- **대상 기업**: company3(company3)(관리 화면 URL의 job_code에서 `company_code=company3`로 추정) / 운용 스테이지 불명(Phase 2에서 확인)
- **환경**: production(entry 계열 관리 화면 `company.entry-interview.app0-ai.example`. 실제 런타임은 `app2-entry-interview-prod` / `api-entry-interview-production` 계통일 가능성이 높지만, 확정은 Phase 2의 로그 수집 에이전트에 맡긴다)
- **재현 URL**: 관리 화면(면접 로그 검색 결과. 구인·지원자 검색 키·sessionId·userId 등을 포함하는 개인정보이므로 이 문서에는 싣지 않음)
  ※면접 자체의 재현 URL(지원자 쪽 `/interview/...`)은 이번 보고에 포함되어 있지 않다
- **URL 공유일**: 해당 없음(관리 화면 URL이므로)
- **발생 일시**: 불명·Phase 2에서 특정(`interview_sessions` 테이블이나 면접 로그에서 특정)
- **대상 사용자**:
  - sessionId: `<SESSION_B_ID>`(조사 대상)
  - userId: `<USER_ID>`
  - job: `<JOB_CODE>`
  - 문의원: company3(고객사) 경유
- **디바이스**: 불명·Phase 2에서 특정(LB 로그의 User-Agent 등에서 특정)
- **표시 오류/증상**: 면접 도중 화면이 어두워져 촬영(녹화)을 할 수 없게 됨

---

## 1. 문의 내용(원문)

> 면접 도중에 화면이 어두워져 버려서 촬영을 할 수 없게 됐다

보충 사항(보고에 포함되어 있던 내용):

> 1번째 실시는 정상이었다(이번에 문제가 일어난 것은 아마 2번째 이후의 실시)

> 크래시(브라우저/탭의 크래시) 가능성이 의심되고 있다

**주기**: 위의 「크래시 가능성」은 문의 쪽의 추측이며 확정 사실이 아니다. 원인 분석·가설 수립은 이 파일의 대상 밖으로 하고 후속 단계에 맡긴다.

---

## 2. 전제 정리

### 2.1 관계자·시도 결과

| 입장 | 시도 단말·회선 | 결과 |
|---|---|---|
| 지원자(userId=`<USER_ID>`) 1번째 실시 | 불명·Phase 2에서 특정 | ✅ 정상적으로 실시할 수 있었음 |
| 동일 지원자, 2번째 이후 실시(추정·이번에 문제가 일어난 회차) | 불명·Phase 2에서 특정 | ❌ 면접 도중 화면이 암전되고 촬영(녹화)을 할 수 없게 됨 |

### 2.2 성공/실패의 차이(해당하는 경우)

동일 지원자의 1번째(성공)와 2번째 이후(실패) 실시라는 관계만 보고에 포함되어 있다. 단말·네트워크 등의 구체적인 차이는 보고에 없어 현시점에서는 특정할 수 없다.

| | 성공 케이스(1번째) | 실패 케이스(2번째 이후·추정) |
|---|---|---|
| 단말 | 불명·Phase 2에서 특정 | 불명·Phase 2에서 특정 |
| 네트워크 | 불명·Phase 2에서 특정 | 불명·Phase 2에서 특정 |
| 기타 | 실시 회차: 1번째 | 실시 회차: 2번째 이후(추정) / 증상: 면접 도중 화면 암전·촬영 불가 / 문의 쪽은 크래시를 의심(미확정) |

---

## 3. 타임라인(Phase 2: 로그 수집 결과)

### 3.0 중요한 확정 사실(요약)

- Cloud Logging(`web-entry-interview-production`의 `run.googleapis.com/requests` 액세스 로그와 `component=action-log` 구조화 로그)을 대상 `userId=<USER_ID>` / `job_code=<JOB_CODE>`로 **연초부터 현재까지** 횡단 검색한 결과, **2026-07-13 하루에만** 이 사용자의 활동이 발견되었다(그 밖의 날짜에는 해당 로그 없음).
- 이날 동일 사용자·동일 단말(iPhone / iOS 26.5.0 / Chrome(CriOS) 150.0.7871.113, 화면 393x852)로 **2회의 면접 세션**이 실시되었다:
  - **세션 A** `<SESSION_A_ID>`(시작 06:49:05 UTC / 15:49:05 JST)
  - **세션 B** `<SESSION_B_ID>`(시작 07:41:38 UTC / 16:41:38 JST) ※머리말에서 지정된 조사 대상 sessionId
- **세션 A·세션 B 모두 Cloud Logging상으로는 「완료」까지 도달했다**(`PATCH interview-sessions` → `interview_summary` / `feedback_report/generate` / `concatenate_videos` / `quality-monitor`가 실행되고, `interview-results` 페이지 로드와 report-status 폴링까지 확인할 수 있었다). severity=ERROR 로그는 두 서비스(web/api)·대상 시간대를 통틀어 **0건**.
- 한편 **세션 B(<SESSION_B_ID_SHORT>)에서는 07:45:04 UTC 이후 동영상 청크의 업로드 크기가 약 90% 감소**(chunk당 약 1.27~1.31MB → 약 5.6만~15만 바이트)했고, 세션 종료(07:46:35 UTC)까지 작은 크기가 지속됐다. 이 변화의 직전(07:45:01.540 / 07:45:04.051 UTC)에 action-log상에 `audio_route_change` / `audio_ctx_state_change` 이벤트가 기록되어 있다. 청크 업로드 자체(HTTP 상태)는 이 사이에도 전부 200으로 계속됐으며, **업로드가 끊긴 것이 아니라 청크의 내용(크기)이 변화했음**을 확인할 수 있다.
- 세션 A(<SESSION_A_ID_SHORT>)에서는 이러한 청크 크기의 급감이 보이지 않고, 시작부터 종료까지 대체로 일정(약 1.27~1.32MB/chunk)했다.
- 위는 사실의 기록이며 원인의 특정·해석은 하지 않았다(후속 단계의 책무).

### 3.1 참조한 로그 소스

- **증상 카테고리**: 면접 중 녹화 이상·지원자 프런트엔드 동작(`log-collection` SKILL.md의 매핑상으로는 「녹화의 부정합」= `api-videos`+`api`에 가깝지만, 이 건은 세션 자체를 특정할 필요가 있었으므로, 먼저 `web`(지원자 프런트)의 액세스 로그·구조화 로그에서 시각과 세션을 특정하고, 그 후 `api`(Backend API)의 구조화 로그로 확인했다)
- **수집 카테고리**: `web`(`web-entry-interview-production`), `api`(`api-entry-interview-production`)
- **환경**: `app2-entry-prod`(project: `app2-entry-interview-prod`) ※머리말의 추정대로 실제 런타임은 app2-entry-interview-prod / api-entry-interview-production 계통임을 확인했다

#### DB 접근에 대해(미확정 사항)

- `interview_sessions` 테이블에 대한 직접 쿼리는 이 에이전트의 환경에서 실행할 수 없었다(로컬의 `psql localhost:5432`는 운영 AlloyDB가 아니라 개발자 개인의 로컬 DB에 접속되어 있으며, 운영 AlloyDB로 가는 경로(Cloud SQL Auth Proxy 등)가 이 환경에 준비되어 있지 않음을 확인했다).
- 따라서 DB 레코드(`interview_sessions.created_at`의 정확한 값, `deleted` 플래그 등)는 **미확정**. 대신 Cloud Logging에서 동등한 사실(세션 시작·완료 시각, company_code/job_code, user_id)을 수집했다.

### 3.2 사용한 쿼리

```bash
# 세션 ID의 시각 특정(referer에 세션 ID를 포함하는 web 액세스 로그를 연초부터 현재까지 횡단 검색)
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-01-01T00:00:00+09:00" "2026-07-15T23:59:59+09:00" \
  'httpRequest.referer=~"<SESSION_B_ID>"'

# 동일 사용자의 모든 액세스 횡단 검색(다른 세션 유무 확인)
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-01-01T00:00:00+09:00" "2026-07-15T23:59:59+09:00" \
  'httpRequest.requestUrl=~"<USER_ID>"'

# 다른 한쪽 세션 ID(<SESSION_A_ID_SHORT>)의 상세 조회
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-01-01T00:00:00+09:00" "2026-07-15T23:59:59+09:00" \
  'httpRequest.requestUrl=~"<SESSION_A_ID>" OR httpRequest.referer=~"<SESSION_A_ID>"'

# action-log(vh-dialogue-event / STT WS / 녹화 관련 이벤트)를 session_id로 추출
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-07-13T15:30:00+09:00" "2026-07-13T20:35:00+09:00" \
  'jsonPayload.metadata.session_id="<SESSION_B_ID>"'
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-07-13T15:30:00+09:00" "2026-07-13T20:35:00+09:00" \
  'jsonPayload.metadata.session_id="<SESSION_A_ID>"'

# Backend API(구조화 로그, textPayload에 session_id를 포함하는 행)
.claude/skills/log-collection/scripts/fetch_logs.sh api app2-entry-prod \
  "2026-07-13T15:30:00+09:00" "2026-07-13T20:35:00+09:00" \
  '(textPayload=~"<SESSION_B_ID>" OR textPayload=~"<SESSION_A_ID>")'

# 오류·경고 로그(web/api 양쪽, 대상 시간대 전체)
.claude/skills/log-collection/scripts/fetch_logs.sh api app2-entry-prod \
  "2026-07-13T15:30:00+09:00" "2026-07-13T20:35:00+09:00" 'severity>=WARNING'
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-07-13T15:30:00+09:00" "2026-07-13T20:35:00+09:00" 'severity>=WARNING'
.claude/skills/log-collection/scripts/fetch_logs.sh api app2-entry-prod \
  "2026-07-13T15:30:00+09:00" "2026-07-13T20:35:00+09:00" 'severity=ERROR'
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-07-13T15:30:00+09:00" "2026-07-13T20:35:00+09:00" 'severity=ERROR'
```

**보충(시도했으나 단서가 되지 않은 쿼리)**: `resource.type="http_load_balancer"`(`network` 카테고리)는 대상일을 포함한 여러 기간에서 0건이었다(Cloud Run 쪽 `run.googleapis.com/requests` 액세스 로그에는 같은 시간대에 평소대로 트래픽이 기록되어 있으므로, LB 로그의 결손 자체는 이번 조사의 스코프 밖 사실로 기록만 한다. 원인 분석은 하지 않는다).

### 3.3 원시 로그 파일(무가공)

전부 신규 수집(이 세션 조사에 관한 캐시는 사전에 존재하지 않았다).

| 파일 | 내용 | 건수 |
|---|---|---|
| `.claude/logs/20260715182107_app2-entry-prod_web.json` | web referer=~세션 B(<SESSION_B_ID_SHORT>) 연초~현재 | 219건 |
| `.claude/logs/20260715182312_app2-entry-prod_web.json` | web requestUrl=~userId 연초~현재 | 14건 |
| `.claude/logs/20260715182434_app2-entry-prod_web.json` | web 세션 A(<SESSION_A_ID_SHORT>) requestUrl/referer 연초~현재 | 553건 |
| `.claude/logs/20260715182711_app2-entry-prod_api.json` | api textPayload=~(세션 A or B) 07/13 15:30-20:35 JST | 226건 |
| `.claude/logs/20260715182721_app2-entry-prod_api.json` | api severity>=WARNING 07/13 15:30-20:35 JST | 199건 |
| `.claude/logs/20260715182725_app2-entry-prod_web.json` | web severity>=WARNING 07/13 15:30-20:35 JST | 404건 |
| `.claude/logs/20260715182737_app2-entry-prod_web.json` | web action-log session_id=세션 B 07/13 15:30-20:35 JST | 54건 |
| `.claude/logs/20260715182741_app2-entry-prod_web.json` | web action-log session_id=세션 A 07/13 15:30-20:35 JST | 119건 |
| `.claude/logs/20260715182826_app2-entry-prod_web.json` | web referer/url=~"company3_v2"(다른 지원자를 포함한 광역 노이즈, 1000건 상한에 도달했으므로 참고 정보) | 1000건(상한) |
| `.claude/logs/20260715183046_app2-entry-prod_web.json` | web severity=ERROR 07/13 15:30-20:35 JST | 0건 |
| `.claude/logs/20260715183051_app2-entry-prod_api.json` | api severity=ERROR 07/13 15:30-20:35 JST | 0건 |
| `.claude/logs/20260715181902_app2-entry-prod_network.json` 외 | network(LB) 카테고리, 여러 기간에서 시도 | 각 0건 |

※ `20260715182826_...`은 `httpRequest.referer=~"company3_v2" OR httpRequest.requestUrl=~"company3_v2"`라는 쿼리를 실행할 때 OR 연산자가 AND 조건 바깥으로 나가 버려, 시간 범위·특정 사용자 필터가 듣지 않아 다른 지원자를 포함한 광범위한 결과(1000건 상한 도달)가 된 것이다. 목적(대상 사용자 이외의 3번째 세션 유무 확인)에는 쓸 수 있었지만, 원시 로그로서는 노이즈가 많다는 점에 주의.

### 3.4 추출 타임라인(이 인시던트 관련 항목만)

**추출 기준**:
- `user_id=<USER_ID>`이고 `job_code=<JOB_CODE>`에 관련된 항목
- 2026-07-13 06:30~11:30 UTC(15:30~20:30 JST)
- 제외: 다른 지원자·다른 기업의 노이즈(company3_v2 광역 검색에서 걸린 다른 세션 ID 등)

**건수**: 원시 로그 합계 약 2,300건(중복을 포함한 여러 쿼리의 합산) → 추출 약 90건(아래 표)

모두 UTC 표기. JST는 UTC+9.

| 시각(UTC) | 소스 | 이벤트 | 비고 |
|---|---|---|---|
| 06:37:33.337 | BE(web) | POST /api/users/{userId} | 이날 해당 사용자의 최초 액세스 |
| 06:48:22.495 | BE(web) | GET .../jobs/{jobId}/interview-sessions | 세션 목록 확인 |
| 06:49:05.752 | BE(web) | POST .../jobs/{jobId}(신규 세션 시작) | |
| 06:49:05.857 | UA | GET /interview/mobile/custom/company3_v2/**<SESSION_A_ID_SHORT>**...(페이지 로드) | **세션 A 시작** |
| 06:49:06.272 | FE(action-log) | vtt_recorder_created(requested=audio/webm;codecs=opus, actual=왼쪽과 동일) | iPhone / CriOS 150 / 화면 393x852 |
| 06:49:06.420 | FE(action-log) | vtt_ws_open(mime=audio/webm;codecs=opus) | STT WebSocket 확립 |
| 06:49:14.861-14.977 | BE(api) | interview_response 200(인사 응답) | |
| 06:49:25.094 | BE(web) | POST /api/upload-video-chunk 200(size≈1,277,287B) | 이후 chunk는 약 10초 간격 |
| 06:49:14~07:02:44 | FE(action-log) | vh_speaking_start/end, mic_level_summary의 반복 | 대화가 정상 진행(상세는 원시 로그 참조) |
| 06:49:25~07:02:55 | BE(web) | upload-video-chunk 200 지속, 크기는 대체로 1.265M~1.32MB로 안정 | 이상한 감소 없음 |
| 07:03:11.078 | BE(web) | PATCH /api/interview-sessions/<SESSION_A_ID_SHORT> 200 | 세션 A 완료 처리 시작 |
| 07:03:11.081 | BE(web) | POST .../interview-reports/submission-state | |
| 07:03:11.964-12.005 | BE(web) | feedback_report/generate, interview_summary, concatenate_videos, quality-monitor 호출 200 | |
| 07:03:12.100 | BE(web) | 최종 upload-video-chunk 200(size≈711,230B, 마지막 자투리 청크) | |
| 07:03:16.087 | BE(web) | GET /interview-results/custom/company3_v2/<SESSION_A_ID_SHORT>(리포트 결과 페이지) | |
| 07:03:16.318 | FE(action-log) | vtt_ws_close(code=1005, reason 비어 있음) | 정상 페이지 전환에 의한 WS 절단 |
| 07:03:16-18 | BE(web) | report-status 폴링 200 | **세션 A 완료 확인** |
| 07:05:38 / 07:36:38 | BE(web) | GET /api/auth/session | 세션 유지 폴링(유휴) |
| 07:36:43.188 | BE(web) | GET /interview-setup/camera-check(company3 job) | 2번째 면접을 위한 준비 페이지 액세스 |
| 07:41:31.374 | BE(web) | GET .../interview-sessions(목록 재조회) | |
| 07:41:38.554 | BE(web) | POST .../jobs/{jobId}(신규 세션 시작) | |
| 07:41:38.754 | UA | GET /interview/mobile/custom/company3_v2/**<SESSION_B_ID_SHORT>**...(페이지 로드) | **세션 B 시작(조사 대상)** |
| 07:41:38.953 | FE(action-log) | vtt_recorder_created(동일 단말·동일 mimeType) | |
| 07:41:39.424 | FE(action-log) | vtt_ws_open | |
| 07:41:43.900-43.934 | BE(api) | interview_response 200(인사 응답) | |
| 07:41:44.445 | BE(api) | dialogue_text_log를 GCS에 저장(1턴째) | |
| 07:41:54.061 | BE(web) | upload-video-chunk 200(size≈1,268,391B) | 이후 10초 간격 |
| 07:41:44~07:44:56 | FE(action-log) | vh_speaking_start/end, mic_level_summary가 반복되며 정상 진행 | 07:41:54~07:44:54 사이 chunk 크기는 약 1.27M~1.31MB로 안정(19개 청크) |
| **07:45:01.540** | FE(action-log) | **audio_route_change** | |
| **07:45:04.051** | FE(action-log) | **audio_ctx_state_change**(07:45:01.545에도 1건) | |
| **07:45:04.122** | BE(web) | upload-video-chunk 200(**size≈952,827B, 직전 대비 ▲25%**) | 여기서부터 급감 시작 |
| **07:45:14.038** | BE(web) | upload-video-chunk 200(**size≈128,114B, 직전 대비 ▲86%**) | |
| 07:45:24~07:46:34 | BE(web) | upload-video-chunk 200 지속, 크기는 **약 56,659B~148,299B로 추이**(전부 HTTP 200) | 업로드는 지속, 크기만 대폭 감소 |
| 07:45:19~07:46:34 | BE(api) | dialogue_text_log 저장이 지속(대화는 계속) | LLM/대화 플로에 결손은 보이지 않음 |
| 07:46:34.288 | FE(action-log) | vh_speaking_start(최종 턴) | |
| 07:46:35.183 | BE(web) | PATCH /api/interview-sessions/<SESSION_B_ID_SHORT> 200 | 세션 B 완료 처리 시작 |
| 07:46:35.186 | BE(web) | POST .../interview-reports/submission-state | |
| 07:46:35.197 | BE(web) | **최종 upload-video-chunk 200(size≈21,543B)** | **클라이언트에서의 최종 청크 업로드(이 인시던트의 「최종 이벤트 시각」 후보 중 하나)** |
| 07:46:35.403-46 | BE(web) | interview_summary, feedback_report/generate, concatenate_videos, quality-monitor 호출 200 | |
| 07:46:35.461 | BE(api) | [PERFORMANCE] Starting interview summary for session_id=<SESSION_B_ID_SHORT> | |
| 07:46:35.525 | FE(action-log) | mic_level_summary(path=/interview-results/...) | 페이지 전환 완료 |
| 07:46:35.551 | FE(action-log) | vtt_ws_close(code=1005, reason 비어 있음) | 정상 페이지 전환에 의한 WS 절단 |
| 07:46:38.378-50.200 | BE(api) | LLM 처리·분석(analyzer.analyze 등) 완료, feedback_report/generate 응답 14.71초 | **세션 B 완료 확인** |
| 07:54:22.362 | BE(web) | PUT .../sessions/<SESSION_A_ID_SHORT>/interview-reports/submission-state 200 | 세션 A·B 양쪽의 리포트 제출 상태를 갱신하는 배치성 호출(상세한 발생원은 로그로는 미확정) |
| 07:54:22.542 | BE(web) | PUT .../sessions/<SESSION_B_ID_SHORT>/interview-reports/submission-state 200 | 위와 같음 |
| 11:28:35.610-723 | UA / BE(web) | action-log POST 1건 + report-status/세션 목록 등의 GET 여러 건(동일 iPhone, 동일 UA) | 세션 B 완료로부터 약 3시간 42분 후, 리포트 결과 페이지를 다시 연 것으로 보이는 단발 액세스. 이것이 수집할 수 있었던 **마지막 이벤트** |

### 3.5 청크 업로드의 크기 추이(세션 B, <SESSION_B_ID_SHORT>)

```mermaid
gantt
    title 세션 B(<SESSION_B_ID_SHORT>) 동영상 청크 업로드의 크기 추이(개산, 바이트)
    dateFormat HH:mm:ss
    axisFormat %H:%M:%S
    section 평상시(~1.27-1.31MB/chunk)
    07:41:54-07:44:54(19chunks, 각 약 1.27-1.31MB) : 07:41:54, 07:44:54
    section 크기 급감 후(~56K-152K/chunk)
    07:45:04-07:46:35(급감 시작~종료) : crit, 07:45:04, 07:46:35
```

### 3.6 STT / WebSocket 관련 로그

- 두 세션 모두 `vtt_recorder_created`(requested/actual mimeType = `audio/webm;codecs=opus`) → `vtt_ws_open` → (대화 중) → `vtt_ws_close`(**close code 1005, reason 빈 값**)라는 동일한 패턴.
- close code 1005는 두 세션 모두 「리포트 결과 페이지로 이동할 때」 기록됐고, 대화 도중의 비정상 끊김을 나타내는 `vtt_ws_error` 로그는 **두 세션 모두 0건**이었다.
- Backend 측(`api`)의 `speech_recognition_streaming` 관련 로그(`[STT-DEBUG]` 등)는 severity=INFO뿐이며, `severity>=WARNING` 추출 결과에도 STT 관련 에러는 없었다(해당 시간대의 WARNING은 모두 다른 사용자·다른 채용 공고의 노이즈, 또는 404/401 등 무관한 액세스 로그).

### 3.7 미확정 사항

- `interview_sessions` 테이블의 실제 레코드(`created_at`/`deleted`/`company_code`/`job_code`의 정식 값)는 운영 AlloyDB에 접속할 경로가 이 에이전트 실행 환경에 없어 미확인. Cloud Logging에서 간접적으로 추정한 값(company_code=company3, job_code=<JOB_CODE>, job_id=<JOB_ID>)으로 대신하고 있다.
- `07:54:22`에 세션 A·B 양쪽에 발생한 `submission-state` PUT 호출의 발생원(클라이언트 조작인지, 어떤 자동 처리인지)은 로그만으로는 확정할 수 없다.
- 지원자의 신고 「1회째는 정상, 2회째 이후에 문제」와, 이번 로그로 확인한 「세션 A·B 모두 완료 처리까지 도달했다」는 사실의 관계는 미정리(이번 로그 수집에서는 세션 B의 07:45:04~07:46:35 사이에 청크 크기가 급감하는 이상은 확인했지만, 이것이 신고 내용과 어떻게 대응하는지에 대한 평가·해석은 하지 않았다).
- 대상 사용자에 대해, 2026-07-13 이외의 날짜·해당 job 이외의 세션은 Cloud Logging(연초~현재) 검색 범위에서 찾지 못했다. 다만 Cloud Logging의 보존 기간(기본 30일 정도)보다 오래된 경우에는 로그 자체가 이미 없을 수 있으며, 「1회째」가 이 30일보다 전에 실시됐다면 이번 조사에서는 잡아내지 못했을 가능성이 있다.
- HTTP Load Balancer(`resource.type="http_load_balancer"`) 로그가 대상 프로젝트에서 여러 기간·여러 쿼리 모두 0건이었던 이유는 미확인(이번 조사의 범위 밖으로 했지만 사실로서 기록한다).

---

## 4. 코드 조사 결과(code-researcher)

대상 저장소는 **app1-frontend**(면접 중의 녹화·카메라 프리뷰는 이 저장소의 담당 영역). 세션 B의 URL 경로 `/interview/mobile/custom/company3_v2/<SESSION_B_ID_SHORT>-...`에서 실제로 렌더링된 페이지·컴포넌트를 특정한 뒤 조사했다.

### 4.1 라우팅(이 세션에서 실제로 사용된 코드)

- **페이지**: `src/app/interview/mobile/custom/[company]/[sessionId]/page.tsx:41` — `MobileInterviewScreen`(`sceneType="custom"`)을 렌더링
- **화면 본체**: `src/components/contents/interview-screen-mobile/interview-screen-mobile.tsx`
  - 녹화: `useUserVideoRecording` (`./hooks/use-user-video-recording.hook.ts:161`)
  - 업로드: `useUploadVideoChunk` (`./hooks/use-upload-video-chunk.hook.ts:162`)
  - 카메라 프리뷰: `InterviewVideoBoxWithoutVad`(`@/components/features/interview-video-box-without-vad`, `interview-screen-mobile.tsx:733`) → 내부에서 `VideoBoxWithoutVad`(`@/components/shared/video-box-without-vad/video-box-without-vad.tsx`)를 사용
- 이 훅들은 v0/v1/v2/v3·mobile/desktop·전 브랜드의 각 `contents/*` 디렉터리마다 같은 이름의 파일로 복제 배치돼 있다(README 「components의 3계층」의 hooks 배치 규칙대로). **company3 고유·iOS Chrome 고유의 코드 분기는 없다**(4.5에서 후술).

### 4.2 `audio_route_change` / `audio_ctx_state_change`의 발생 위치와 의미

- **상수 정의**: `src/types/vh-dialogue-log.ts:57`(`AUDIO_CTX_STATE_CHANGE`), `:62`(`AUDIO_ROUTE_CHANGE`), `:152`(`kind`는 `devicechange` / `track_mute` / `track_unmute` / `track_ended` 중 하나)
- **기록 함수**: `src/hooks/use-audio-diag-logger.hook.ts`
  - `logCtxStateChange()`(`:186-188`) — `AudioContext.state` 값(`running` / `suspended` / `interrupted`)을 그대로 기록
  - `logRouteChange()`(`:222-228`) — `kind`와 입출력 디바이스 수를 기록
- **발생원 (AudioContext.statechange)**: `src/app/providers/audio-context-provider.tsx:68-84` — 공유 `AudioContext`에 `statechange` 리스너를 상시 등록하고, 상태가 바뀔 때마다 `logCtxStateChange`를 호출한다. 이 컴포넌트의 주석(`:68`)에 명시돼 있듯이, 이는 「iOS의 interrupted / suspended 등」을 관측할 목적으로 추가한 것이다. 관련 조사 기록 `docs/work/bug/2026/20260706-mobile-speaker-noise-logging.md:79`에 「전화 수신·다른 앱의 소리·OS 사정 등으로 일시 정지(suspended)되거나 중단(iOS 고유의 interrupted)될 수 있다」고 명시돼 있다.
- **발생원 (track mute/unmute/ended)**: `src/app/providers/media-stream-provider.tsx:150-165` — `acquireStream()` 안에서, 획득한 **음성 트랙에만** `mute` / `unmute` / `ended`의 `addEventListener`를 등록하고, 발생하면 `logRouteChange({ kind: 'track_mute' | ... })`를 호출한다(`kind='devicechange'`는 별도로 `:172-197`의 `navigator.mediaDevices.devicechange` 리스너, 1초 디바운스).
- **이번 건 로그의 원본 내용(수집한 원본 로그에서 확인, 확정 사실)**:
  - `07:45:01.540Z` `event_type=audio_route_change, kind=track_mute`
  - `07:45:01.545Z` `event_type=audio_ctx_state_change, ctx_state=interrupted`
  - `07:45:04.051Z` `event_type=audio_ctx_state_change, ctx_state=running`(interrupted에서 running으로 약 2.5초 만에 복귀)
  - 이 3건은 모두 코드상 「**음성(마이크) 트랙 / AudioContext**의 상태 변화」를 나타내는 로그이며, **영상(카메라) 트랙의 상태는 직접 기록하지 않는다**(4.3 참조, 영상 트랙에는 mute/ended 리스너가 코드상 존재하지 않는다).

### 4.3 카메라/마이크 트랙이 mute / ended가 됐을 때의 동작(녹화 경로)

- **녹화 대상 트랙 선정**: `use-user-video-recording.hook.ts`의 `getCombinedStream()`(`:59-112`)은 `userStream.getVideoTracks()`(캔버스 스트림 미사용 시, mobile-ap 계열은 이쪽) 또는 `canvasStream.getVideoTracks()`를 `MediaRecorder`에 넘기는 `MediaStream`에 포함한다. **이 함수에도, `startRecording()`(`:117-154`)에도, 영상 트랙의 `mute` / `unmute` / `ended` 이벤트를 구독하는 처리는 없다**(같은 파일 전체를 확인, 해당 리스너 등록 없음).
- **`MediaRecorder`의 동작**: 트랙이 `mute`(iOS에서는 백그라운드 전환·OS 측 중단 시 `track.muted = true`가 되고 `mute` 이벤트가 발생하는 사양)가 돼도 `MediaRecorder`는 에러를 내지 않고 녹화를 계속한다. `mute` 중인 영상 트랙은 사양상 「검은 프레임을 계속 출력」하므로, `ondataavailable`(`:124-133`)은 크기가 작은(거의 정지·검은 화면의) webm 청크를 계속 생성한다.
- **인코딩 설정**: `src/utils/media-recorder.ts:33-37`의 `DEFAULT_VIDEO_RECORDER_PRESET`(모바일용, `videoBitsPerSecond: 1200000`)은 어디까지나 목표 비트레이트이며, VP8의 레이트 제어는 정지·저복잡도 영상(검은 프레임 포함)에 대해 실제 비트레이트를 크게 낮춘다. 이는 확정 사실(3.0절)의 「청크 크기가 약 90% 감소」와 모순되지 않는 동작이다.
- **업로드 측 검증 없음**: `use-upload-video-chunk.hook.ts:5-31`의 `upload()`는 `blob`의 크기나 내용을 전혀 검사하지 않고 그대로 `POST /api/upload-video-chunk`로 보낸다. 작은(검은 화면에 해당하는) blob도 일반 chunk와 똑같이 200으로 성공한다. 이는 확정 사실 「업로드 자체는 200으로 계속」과 부합한다.
- **복구 처리 유무**: 위의 음성 트랙용 리스너(`media-stream-provider.tsx:162-164`)는 진단 로그 전송만 하며, 스트림 재획득(`replaceStream`)이나 사용자 알림은 일절 트리거하지 않는다. 영상 트랙은 앞서 말한 대로 리스너 자체가 없으므로 복구 처리가 전혀 없다.

### 4.4 「화면이 어두워진다」의 표시 측

- 셀프 뷰(자신의 카메라 프리뷰)는 `src/components/shared/video-box-without-vad/video-box-without-vad.tsx`의 `<video ref={videoRef} autoPlay playsInline muted .../>`(`:419-425`)가 담당한다. `stream`을 `videoElement.srcObject`에 설정하고 `play()`를 호출하는 것은 최초 1회뿐이며(`:225-253`의 `useEffect`, 의존성 배열은 `[stream, sharedStream]`), **트랙의 `mute` / `ended`를 감시해 재획득하거나 경고를 표시하는 로직은 없다**.
- 사양상 영상 트랙이 `muted`가 되면 `<video>` 요소는 검은(또는 직전 마지막 프레임에서 멈춘) 영상을 계속 표시한다. 이는 코드상 「암전을 감지해 사용자에게 알리는 UI」가 구현돼 있지 않다는 것의 이면이며, 신고 내용 「화면이 어두워져서 촬영을 할 수 없게 됐다」와 부합하는 동작이다.
- 같은 패턴(트랙 `mute`/`ended`의 감시·복구 처리 없음)은 `src/components/shared/video-box/video-box.tsx`(VAD가 있는 일반판, 데스크톱 등에서 사용)에서도 보인다(`addEventListener` 사용처를 모두 확인했지만 `mute`/`ended`에 해당하는 리스너는 등록돼 있지 않다).

### 4.5 면접 진행이 멈추지 않은 이유(녹화 계통과 대화 계통의 독립성)

- 음성 인식(STT)은 `src/components/contents/interview-screen-mobile/hooks/use-speech-to-text.hook.ts`(`:37-80` 부근)가 독자적으로 `userStream`(`useMediaStream`)에서 음성 트랙을 꺼내, **녹화용 `MediaRecorder`(`use-user-video-recording.hook.ts`)와는 별개의** `MediaRecorder` / WebSocket 연결을 갖는다. 둘은 같은 `userStream`을 참조하지만 녹화 경로와 STT 경로는 구현상 완전히 분리돼 있어, 영상 트랙의 mute는 물론이고 음성 트랙의 일시적인 mute/interrupted(07:45:01~07:45:04의 약 2.5초간)도 다이얼로그 진행(VH 응답·STT)을 멈추게 만들어져 있지 않다(VAD/STT 측 에러 핸들링은 4.2의 이벤트와는 다른 로그 계통이며, 이번 조사 타임라인에서도 `vtt_ws_error`는 0건, `dialogue_text_log`는 계속됐다=확정 사실).
- 이 구조적 독립성이 「녹화(촬영)는 사실상 정지·열화됐는데도 대화·세션 완료 처리는 끝까지 정상 진행됐다」는 확정 사실(3.0절)을 코드 면에서 뒷받침한다.

### 4.6 영향 범위

- **호출원(해당 훅의 사용처)**:
  - `use-user-video-recording.hook.ts`에 해당하는 파일은 `interview-screen`(v1/v2 각 variant)·`interview-screen-mobile`·`tutorial-screen`·`presentation-screen`의 `hooks/` 아래에 같은 이름으로 복제돼 있다(`Bash` grep으로 확인). 모두 마찬가지로 영상 트랙 `mute`/`ended` 감시가 없다.
  - `VideoBoxWithoutVad`는 `features/interview-video-box-without-vad`를 거쳐 mobile 계열의 여러 화면에서, `VideoBox`(VAD판)는 `features/interview-video-box`를 거쳐 데스크톱 계열 화면에서 호출된다.
  - `MediaStreamProvider` / `AudioContextProvider`는 `src/app/providers/`에 있으며, v0~v3·mobile/desktop을 불문하고 면접 계열의 거의 모든 레이아웃(`layout.tsx`)에서 감싸고 있다(grep으로 30개 파일 이상 검색됨).
- **호출 대상**: `MediaRecorder`(브라우저 표준 API), `/api/upload-video-chunk`(`src/app/api/upload-video-chunk`, chunk 수신·저장 측. 내용 검증은 이번 프론트엔드 조사 범위 밖).
- **파급되는 기능**: 녹화 이상 자체에 더해, 같은 `userStream`(마이크 트랙)의 `mute`/`interrupted`는 이론상 VH 발화의 음소거 판정이나 `mic_level_summary`의 RMS 측정에도 영향을 줄 수 있지만, 이번 건에서는 대화 로그상 끊김이 확인되지 않았다(4.5).

---

## 5. 원인 분석(잠정·수정 방침 후보)

**주**: 아래는 확정 사실(3.0절)과 코드 조사 결과(4절)에서 도출할 수 있는 「설명 가능한 동작」을 제시한 것이며 단정이 아니다. DB·실제 단말에서의 재현 검증은 하지 않았다.

### 5.1 근본 원인 후보

**후보 A(확신도: 높음) — iOS의 OS 레벨 인터럽트에 의한 영상 트랙 mute가 녹화·프리뷰 모두 감지도 복구도 되지 않은 채 검은 화면을 계속 출력했다**

- 근거(확정 사실): 07:45:01~04 UTC에 `audio_route_change(kind=track_mute)` → `audio_ctx_state_change(interrupted→running)`가 발생했고, 그 직후부터 청크 크기가 약 90% 감소해 세션 종료까지 지속.
- 근거(코드): 음성 트랙의 mute/interrupted는 코드상 iOS 고유의 OS 인터럽트(전화 수신·Siri·Control Center 등, `docs/work/bug/2026/20260706-mobile-speaker-noise-logging.md:79`)로 발생하는 것으로 알려져 있다. 같은 OS 인터럽트는 일반적으로 영상 트랙의 `mute`도 동시에 일으킬 수 있지만, **영상 트랙에는 진단 로그 리스너 자체가 없으므로**(4.2/4.3) 영상 측 mute 발생을 로그로 직접 뒷받침할 수는 없다.
- 음성 측은 2.5초 만에 `running`으로 복귀했지만, 청크 크기는 남은 약 90초간(세션 종료까지) 낮은 상태 그대로 회복되지 않았다. 이는 「음성 측 중단은 해소됐지만 영상 트랙은 mute인 채로(또는 녹화 파이프라인이 기능 불능인 채로) 복귀하지 않았다」는 상태와 모순되지 않는다. 다만 직접적인 로그가 없으므로 이 지속의 원인(영상 트랙이 실제로 mute 상태였는지, 다른 요인인지)은 **미확인**.

**후보 B(확신도: 중간) — iOS Chrome 특유의 getUserMedia/MediaRecorder 백그라운드 전환 시 사양상의 제약**(화면 잠금·앱 전환·알림 배너 표시 등으로 영상 트랙이 일시 정지 또는 음소거되고, 포그라운드 복귀 후에도 자동으로 재개되지 않음)

- 근거: iOS Safari/WebKit 기반 브라우저(CriOS 포함)는 탭이 백그라운드로 가면 getUserMedia의 카메라 스트림을 일시 정지하는 알려진 사양이 있다. 사용자가 화면을 잠갔다가 해제하고 면접을 계속한 경우, 음성은 OS의 음성 인터럽트 메커니즘을 거쳐 복귀하더라도 영상 트랙은 같은 방식으로 자동 복귀하지 않을 수 있다.
- 코드상 이 복귀 처리(영상 트랙 재획득·재연결)는 없으므로(4.3/4.4), 설령 이 가설이 맞더라도 현재 코드로는 대응할 수 없다.

**후보 A·B 어느 쪽이든 코드상의 누락 지점은 공통**:
1. 영상 트랙의 `mute`/`ended`를 감시하는 리스너가 녹화 경로(`use-user-video-recording.hook.ts` 계열)에도 프리뷰 표시(`video-box-without-vad.tsx` / `video-box.tsx`)에도 없다
2. 감지할 수 없으니 당연히 「재획득(스트림 replaceStream에 해당)」이나 「사용자 알림(「카메라가 정지했습니다」 등)」도 구현돼 있지 않다
3. 업로드 전에 blob 크기·내용의 이상을 감지하는 장치가 없어(`use-upload-video-chunk.hook.ts`) 검은 화면 청크도 정상 업로드로 처리되며, 서버 측에도 클라이언트 측에도 이상이 드러나지 않는다

### 5.2 확신도와 미확인 사항

- 「영상 트랙이 실제로 mute/ended가 됐다」는 것 자체는 이번 로그 수집에서 프론트엔드 진단 로그로 기록돼 있지 않다(음성 트랙에만 리스너가 있기 때문). 청크 크기 급감이라는 간접 증거와 iOS의 음성 인터럽트 이벤트와의 시간적 일치에서 추측한 「설명 가능한 동작」이며 확정 사실이 아니다.
- 실제 단말(iOS 26.5.0 / CriOS 150)에서의 재현 검증, 또는 영상 트랙용 진단 로그를 추가한 뒤 재발 시의 관측이 이 가설을 확정하는 데 필요하다.
- 「1회째는 정상이었다」는 신고와, 로그상 「세션 A·B 모두 severity=ERROR 0건·완료 처리까지 도달」이라는 사실의 관계는 미정리(3.7절). 1회째(세션 A)에는 이런 종류의 `audio_route_change`/`audio_ctx_state_change` 이벤트 자체가 발생하지 않았다(원본 로그로 확인 가능)는 점도 후보 A/B의 정황 증거를 보강한다(세션 A에서는 인터럽트가 없었다=검은 화면도 없었다, 라는 대응 관계).

### 5.3 수정 방침 후보(구현하지 않음·방침 제시만)

1. **영상 트랙에도 `mute`/`unmute`/`ended` 진단 로그 리스너를 추가**(`media-stream-provider.tsx`의 음성 트랙용 리스너와 같은 패턴을 영상 트랙에도 적용). 우선은 사실 확인을 위한 관측점 정비.
2. **영상 트랙 mute 감지 시 복구**: mute가 일정 시간 지속되면 `replaceStream`에 해당하는 방식으로 스트림을 재획득하거나, 사용자에게 「카메라 영상을 가져오지 못하고 있습니다」라는 UI 알림을 띄운다.
3. **업로드 전의 간이 sanity check**: chunk 크기가 직전 평균에서 크게 벗어나면 진단 로그를 보낸다(현재는 완전히 무반응).
4. 위 항목은 모두 `use-user-video-recording.hook.ts` 계열(v0/v1/v2/v3·mobile/desktop에 복제 배치)과 `video-box*.tsx` 계열 양쪽에 횡단적인 변경이 필요해진다는 점에 유의(README에 기재된 3계층 구조상 hooks는 콘텐츠마다 복제돼 있으므로 공통화를 검토할 여지가 있다).

---

## 6. 청크 실데이터 검증·전사 대조(Phase 3 보강·2026-07-15)

§5의 후보 A/B를 검증하기 위해 GCS의 실제 청크를 다운로드해 내용을 분석했다. 아울러 사용자(조사 의뢰자)에게서 전사·녹화에 관한 새로운 사실을 제공받았다.

### 6.1 새로 제공된 사실(관리 화면에서)

- **전사**: 면접 시계 `00:03:10`의 지원자 발화(「네, 에— 점검과 에— 청구 업무…」)를 마지막으로, **`00:03:33` 이후의 지원자 발화는 모두 「...。」**(음성 인식 제로). VH는 「퇴직 이유」 섹션 이후 무응답에 대한 후속 질문을 반복하면서 마지막 섹션까지 진행해 완료했다.
- **면접 녹화(concat 후의 동영상)는 3분 17초(197초)밖에 없다**(세션 실제 시간은 약 5분).

### 6.2 GCS 청크 목록(확정 사실)

경로: `gs://app2-entry-interview-prod-datalake/chunk-movie/chunk-user-movie/{userId}/2026-07-13/<SESSION_B_ID_SHORT>-.../chunk-NNN.webm`(30개, 총 25.12MiB)

| 청크 | 업로드 시각(UTC) | 크기 | 상태 |
|---|---|---|---|
| 001~019 | 07:41:54~07:44:54 | 약 1.27~1.31MB | 정상 |
| 020 | 07:45:04 | 949,357B | **전환 청크**(도중까지 정상) |
| 021~030 | 07:45:14~07:46:35 | 18,074~144,829B | 열화 |

### 6.3 ffprobe / ffmpeg에 의한 내용 분석(확정 사실)

MediaRecorder의 후속 청크는 init segment를 갖지 않으므로 chunk-001과 결합해 분석했다(scratchpad `chunks/`에서 실시).

| 검체 | 영상 패킷 수 | 음성 패킷 수 | 음성 레벨 (mean/max) |
|---|---|---|---|
| chunk-001(정상기) | 240(≒24fps×10s) | 4,004 | -17.8dB / -3.4dB(실제 음성 있음) |
| chunk-019(정상기 말미) | 240 | 4,004 | -76.7dB / -63.5dB |
| chunk-021(열화기) | **0** | 4,004 | **-91.0dB / -91.0dB** |
| chunk-025(열화기) | **0** | 4,005 | **-91.0dB / -91.0dB** |

- **영상**: 열화기 청크에는 영상 패킷이 **하나도 없다**. 「검은 프레임을 계속 출력」(§4.3의 사양상 가정)이 아니라, **iOS CriOS 환경에서는 mute 이후 프레임 자체가 전혀 출력되지 않게 됐다**.
- **음성**: 패킷 수는 정상기와 동일(트랙은 살아 있음)하지만, 내용은 mean=max=-91.0dB의 **완전한 디지털 무음(제로 샘플)**. WebRTC의 muted audio track이 무음 샘플을 계속 내보내는 사양 그대로의 동작.
- 원본 로그 재확인: `track_unmute` 이벤트는 **세션 종료까지 한 번도 기록되지 않았다**(07:45:01.540의 `track_mute`가 마지막 트랙 이벤트).

### 6.4 타임라인 정합(모두 일치)

녹화 시작 ≈ 07:41:44 UTC(chunk-001 업로드 07:41:54의 10초 전)를 기준으로 하면:

| 사건 | 면접 시계 | 실제 시각 환산 | 대조 대상 |
|---|---|---|---|
| 녹화 동영상 길이 3:17(197s) | 00:03:17 | ≈07:45:01 | `track_mute` 07:45:01.540과 **초 단위로 일치** |
| 마지막으로 인식된 지원자 발화의 종료 | 00:03:10 | ≈07:44:54 | mute 직전 |
| 첫 번째 「...。」 | 00:03:33 | ≈07:45:17 | mute 후 첫 지원자 턴 |

### 6.5 원인 분석 갱신(§5의 확신도 상향)

**후보 A(OS 레벨 인터럽트에 의한 미디어 트랙 mute의 미감지·미복구)는 현상 수준에서는 확정**으로 볼 수 있다:

1. 07:45:01.540의 OS 인터럽트(`track_mute` + AudioContext `interrupted`)로 **마이크·카메라 두 트랙이 mute** 됐다
2. **어느 트랙도 복귀하지 않았다**(`track_unmute` 없음·영상 프레임 0·음성 디지털 무음이 세션 종료까지 지속). AudioContext만 2.5초 만에 `running`으로 복귀했지만, 이는 처리 그래프의 복귀이지 트랙의 복귀가 아니다
3. 그 결과 (a) 녹화는 영상 없음·무음인 청크를 계속 생성했고(=청크 크기 90% 감소·concat 동영상 3:17), (b) STT는 무음을 계속 받아 모든 턴이 「...。」, (c) 셀프 뷰는 검은 화면(=「화면이 어두워졌다」), (d) 대화 엔진은 무응답 후속 질문으로 진행해 완료
4. 코드에는 트랙 mute의 감지·복구·사용자 알림이 없어, 지원자는 복구 수단이 없는 채로 면접을 마쳤다

**남은 미확정 사항**:
- OS 인터럽트의 발생 원인(전화 수신·Siri·화면 잠금·다른 앱 등)은 단말 측 사건이라 로그로는 특정 불가능
- `track_unmute`가 발생하지 않은 이유가 「인터럽트 지속(예: 통화 중인 채로 면접 속행)」인지 「iOS/CriOS가 unmute를 발생시키지 않는 동작」인지는 실제 단말 재현으로만 확인 가능

**영향 재평가**: 이번 건의 실제 피해는 「녹화가 짧다」뿐 아니라, **mute 이후 지원자의 답변이 모두 유실되어 면접 평가·리포트가 전반부 정보만으로 생성됐다**는 점에 있다(지원자·기업 양쪽에 영향). 수정 방침은 §5.3에 더해, **mute 감지 시 면접을 일시 정지하고 지원자에게 복구를 안내하는 UI**(녹화·STT 두 계통의 보전)를 검토해야 한다.
