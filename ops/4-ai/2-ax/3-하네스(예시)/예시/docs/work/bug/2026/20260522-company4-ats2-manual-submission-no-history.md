# company4 수동 제출 후 ats2로 이력이 반환되지 않음

company4(ats2-demo)의 운영 환경에서 대상 지원자의 면접 결과를 수동으로 제출해 app0상으로는 「제출 완료」가 됐으나, ats2 쪽에는 이력이 반환되지 않는 현상이 발생했다. 「이전에는 수동 제출 시 이력이 반환됐다」는 인식과의 차이가 보고됐다.

- **발견일**: 2026-05-22
- **대상 기업**: company4 (`company4`) / 운영 환경 운용(ats2-demo)
- **환경**: production
- **재현 URL**: 제시되지 않음(외부 연동 처리가 대상이라 특정 URL은 보고에 포함되지 않음)
- **URL 공유일**: 해당 없음
- **발생 일시**: 2026-05-19T15:57:00+09:00(app0상에서 「제출 완료」가 된 시각)
- **대상 사용자**: CMP4 담당자C(지원자명) / user_id·session_id는 제시되지 않음
- **디바이스**: 제시되지 않음(수동 제출에 사용한 단말·브라우저 정보 제시 없음)
- **표시 오류/증상**: app0 쪽은 「제출 완료」 표시로 정상 종료. 반면 ats2 쪽에는 대응하는 이력이 반환되지 않았다.

---

## 1. 문의 내용(원문)

> 수동으로 제출해서 app0상으로는 「제출 완료」가 됐는데, ats2에는 이력이 반환되지 않는 상태였습니다. 이전에는 수동으로 제출할 때 이력이 반환됐던 것으로 알고 있는데 확인해 주실 수 있을까요.
>
> 〇대상 지원자
> CMP4 담당자C
> 2026/05/19 15:57에 제출 완료로 되어 있습니다

(관련된 기존 제약·합의 사항으로 보고에 첨부된 정보)

- 「CMP4」는 company4(companyCode=`company4` / ats2-demo)를 가리킨다(사용자 확인으로 확정)
- `prisma/seeds/production/oauth-client-data.ts`에 `{ clientId: '613e00273c406191', companyCode: 'company4' }` 항목이 존재한다
- `docs/work/research/2026/20260204-jobs-verification.md`에 운영 company4의 `613e00273c406191`에 관한 메모가 존재한다
- 「이전에는 수동 제출 시 이력이 반환됐던 인식」이라고 보고됐으나, 정상이었던 시기의 특정은 모호하다(사용자 쪽에 짚이는 관련 PR 없음)

---

## 2. 전제 정리

### 2.1 관계자·시도 결과

| 입장 | 시도 단말·회선 | 결과 |
|---|---|---|
| company4(고객 기업·운용 담당) | 제시되지 않음 | 수동 제출 조작 → app0상에서는 「제출 완료」 표시 ✅ / ats2 쪽에 이력이 반환되지 않음 ❌ |

### 2.2 성공/실패의 차이

보고 원문에서는 「이전에는 수동 제출 시 이력이 반환됐던 인식」이라고 하지만 정상이었던 시기는 모호하다(사용자 쪽에 짚이는 관련 PR 없음). 동일 기업·동일 흐름 안에서의 시계열 차이만 언급되어 있고, 단말·네트워크·다른 기업과의 횡적 비교 차이는 보고에 포함되어 있지 않다.

| | 성공 케이스(과거·시기 불명) | 실패 케이스(2026-05-19) |
|---|---|---|
| 대상 기업 | company4 | company4 |
| 흐름 | 수동 제출 | 수동 제출 |
| app0 쪽 | 「제출 완료」 표시(추정) | 「제출 완료」 표시 |
| ats2 쪽 | 이력이 반환됐음(보고자의 인식) | 이력이 반환되지 않음 |
| 시기 | 불명(모호) | 2026-05-19T15:57+09:00 |

---

## 3. 타임라인(log-collector 출력)

### 3.1 참조한 로그 소스

- **증상 카테고리**: 외부 연동(ats2)의 이력 반환 실패 + 관리 화면/API 경유의 「수동 제출」 조작 → 해당하는 1차 소스는 Cloud Run의 `api`(Backend API) / `web`(지원자·운용 프런트, Next.js API Route 포함) / `web`(관리 화면) / `api-videos`(녹화 결합) / HTTP Load Balancer
- **수집 카테고리**: `network` / `api` / `web` / `web` / `api-videos` / `developers-api` / `job:auto-submission-entry-interview-production`
- **환경**: `app2-entry-prod`(project: `app2-entry-interview-prod`)

### 3.2 사용한 쿼리

```bash
# 1. 각 카테고리의 광범위 수집(15:50~16:10 JST)
.claude/skills/log-collection/scripts/fetch_logs.sh network app2-entry-prod \
  "2026-05-19T15:50:00+09:00" "2026-05-19T16:10:00+09:00"
.claude/skills/log-collection/scripts/fetch_logs.sh api app2-entry-prod \
  "2026-05-19T15:50:00+09:00" "2026-05-19T16:10:00+09:00"
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-05-19T15:50:00+09:00" "2026-05-19T16:10:00+09:00"
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-05-19T15:50:00+09:00" "2026-05-19T16:10:00+09:00"
.claude/skills/log-collection/scripts/fetch_logs.sh api-videos app2-entry-prod \
  "2026-05-19T15:50:00+09:00" "2026-05-19T16:10:00+09:00"
.claude/skills/log-collection/scripts/fetch_logs.sh developers-api app2-entry-prod \
  "2026-05-19T15:50:00+09:00" "2026-05-19T16:10:00+09:00"
.claude/skills/log-collection/scripts/fetch_logs.sh \
  job:auto-submission-entry-interview-production app2-entry-prod \
  "2026-05-19T15:50:00+09:00" "2026-05-19T16:20:00+09:00"

# 2. limit=1000에 걸린 network / api / web의 부족 구간을 company4 관련 ID로 좁혀 추가 수집
.claude/skills/log-collection/scripts/fetch_logs.sh network app2-entry-prod \
  "2026-05-19T15:55:00+09:00" "2026-05-19T16:00:00+09:00" \
  'httpRequest.requestUrl=~"company4"'
.claude/skills/log-collection/scripts/fetch_logs.sh api app2-entry-prod \
  "2026-05-19T15:55:00+09:00" "2026-05-19T16:10:00+09:00" \
  '(textPayload=~"a89757fd" OR textPayload=~"413f016e" OR jsonPayload.message=~"a89757fd" OR jsonPayload.message=~"413f016e" OR textPayload=~"613e00273c406191" OR jsonPayload.message=~"613e00273c406191")'
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-05-19T15:55:00+09:00" "2026-05-19T16:10:00+09:00" \
  '(httpRequest.requestUrl=~"company4" OR httpRequest.requestUrl=~"413f016e" OR httpRequest.requestUrl=~"a89757fd" OR httpRequest.requestUrl=~"19bb944f" OR httpRequest.requestUrl=~"ba644f77")'

# 3. ats2 연동의 송신 로그를 api 로그에서 탐색(키워드 히트 없음)
.claude/skills/log-collection/scripts/fetch_logs.sh api app2-entry-prod \
  "2026-05-19T15:55:00+09:00" "2026-05-19T16:10:00+09:00" \
  '(textPayload=~"ats2" OR textPayload=~"ats2" OR textPayload=~"ats2" OR textPayload=~"webhook" OR textPayload=~"history" OR textPayload=~"manual_submit" OR textPayload=~"manual" OR jsonPayload.message=~"ats2" OR jsonPayload.message=~"ats2" OR jsonPayload.message=~"webhook")'
.claude/skills/log-collection/scripts/fetch_logs.sh api app2-entry-prod \
  "2026-05-19T16:04:00+09:00" "2026-05-19T16:15:00+09:00" \
  '(textPayload=~"413f016e" OR jsonPayload.message=~"413f016e" OR textPayload=~"submission" OR jsonPayload.message=~"submission" OR textPayload=~"submit" OR jsonPayload.message=~"submit")'

# 4. 인시던트 시간 범위의 4xx/5xx 확인
.claude/skills/log-collection/scripts/fetch_logs.sh network app2-entry-prod \
  "2026-05-19T15:50:00+09:00" "2026-05-19T16:15:00+09:00" \
  '(httpRequest.status>=400)'
```

### 3.3 원시 로그 파일(무가공)

신규 수집(캐시 재사용: 없음). `.claude/logs/` 하위에 저장(`.gitignore`로 제외 완료).

| 경로 | 건수 | 비고 |
|---|---|---|
| `20260522100801_app2-entry-prod_network.json` | 1000 | LB 전체(15:50~15:53:36에서 limit 도달) |
| `20260522100811_app2-entry-prod_api.json` | 1000 | Backend API 전체(15:50~15:58:56에서 limit 도달) |
| `20260522100817_app2-entry-prod_web.json` | 94 | 관리 화면(KTD watcher 프로세스 로그 + 16:08:43의 콜드 스타트 요청 1건) |
| `20260522100841_app2-entry-prod_network.json` | 8 | LB / `company4` URL로 좁힘(15:55~16:00) |
| `20260522100847_app2-entry-prod_api.json` | 0 | api / `company4`OR`613e00273c406191`로 좁힘(괄호 없는 버전, 필터 오류) |
| `20260522100901_app2-entry-prod_api.json` | 0 | 위와 같음(괄호 포함 버전) — company4 코드는 API 내부 로그에는 나타나지 않는다 |
| `20260522100920_app2-entry-prod_api.json` | 89 | api / job_code/session_id/user_id/clientId로 좁힘(15:55~16:05) |
| `20260522101005_app2-entry-prod_api.json` | 47 | api / ats2·webhook·history·manual 키워드로 좁힘 — 전부 LLM의 `history_messages`에 대한 오매치. **ats2 연동의 흔적은 0** |
| `20260522101040_app2-entry-prod_web.json` | 1000 | web 전체(15:50~15:52:24에서 limit 도달) |
| `20260522101046_app2-entry-prod_developers-api.json` | 0 | developers-api는 해당 시각에 접근 없음 |
| `20260522101051_app2-entry-prod_api-videos.json` | 240 | 녹화 결합(f0509039와 413f016e의 2개 세션분) |
| `20260522101123_app2-entry-prod_web.json` | 103 | web / company4 관련 ID로 좁힘(15:55~16:10) |
| `20260522101150_app2-entry-prod_api.json` | 32 | api / 413f016e·submission으로 좁힘 — feedback report 생성만 있고 ats2 송신 로그 없음 |
| `20260522101217_app2-entry-prod_job_auto-submission-entry-interview-production.json` | 0 | auto-submission Job은 해당 시각에 기동 없음 |
| `20260522101248_app2-entry-prod_network.json` | 103 | LB / `httpRequest.status>=400`으로 좁힘(15:50~16:15) — company4 관련 ID를 포함한 4xx/5xx는 **0건** |

다른 관점에서 다시 추출할 때는 원시 로그를 다시 참조할 것(재수집 불필요).

### 3.4 추출 타임라인(이 인시던트 관련 항목만)

**추출 기준**:

- `company_code=company4` / `job_code=company4-fd1238d8-addf-4346-a17f-482beedf4eff` / `job_id=9fbb7d40-b14b-4470-a6d2-4a4ebcf46bf7` / `user_id=46f4ee09-abf6-4ecf-a33b-226d29f9f801` / `session_id=174fc689-d0d2-4edf-a4c7-3e50f0e86bdf`(및 같은 사용자의 1번째 세션 `f24748bb-5d54-473c-a8fc-0c4129a2ef59`) 중 하나에 일치하는 항목
- 시간 범위: 2026-05-19 15:50:00 ~ 16:10:00 JST(= 06:50:00Z ~ 07:10:00Z)
- 제외: favicon 404, 무관한 사용자의 인증 401, `POST /api/confirm-forgot-password 400`, 헬스 체크 계열의 KTD watcher 프로세스 로그, 면접 대화 중 동일 패턴 반복(`POST /api/redis/.../interviewHistory` 47건 → 발췌해 4건만 게재)

**건수**: 원시 로그 합계 약 3700건 → 추출 21건(시각은 표기 간략화를 위해 JST = UTC+9로 환산)

| 시각 (JST) | 소스 | 이벤트 | 비고 |
|---|---|---|---|
| 15:50:00.880 | LB | GET 200 `/interview-setup/speaker-check?company_code=company4&job_code=company4-a89757fd-...` | 1번째 세션 시작 흐름(CMP4 담당자C, Windows Chrome, IP 203.0.113.29) |
| 15:50:19 ~ 15:50:25 | LB | `select-interviewer` → `/interview/trial` → `check-job-state` → 세션 목록 조회 → `/interview/trial/f24748bb-5d54-473c-a8fc-0c4129a2ef59` | 1번째 세션 `f0509039-...` 시작 |
| 15:51:34 | LB | GET 200 `/interview/result/f24748bb-5d54-473c-a8fc-0c4129a2ef59?...` | 1번째 세션 결과 화면 도달(완료) |
| 15:51:34.997 | BE (api-videos) | `POST /api/concatenate_videos/...` chunk-movie 하위 7개 청크 결합 → mp4 저장(f0509039) / DB에 video_url 저장 | 1번째 세션의 녹화 결합은 정상 완료 |
| 15:56:14.317 | BE (web) | GET 200 `/interview-setup/camera-check?company_code=company4&job_code=...` | **2번째 세션의 셋업 시작**(동일 사용자) |
| 15:56:14.758 | BE (web) | GET 200 `/api/redis/company4-...:company4:interviewSetupUrl` | Redis에서 면접 셋업 URL 조회 |
| 15:57:14 ~ 15:57:25 | BE (web) | `mic-check` → `speaker-check` → `select-interviewer` | 셋업 각 단계 |
| 15:57:28.060 | BE (web) | GET 200 `/interview/trial?company_code=company4&job_code=...` | 면접 화면으로 이동 |
| 15:57:29.139 | BE (web) | GET 200 `/interview/trial/check-job-state?company_code=company4&...` | 잡 상태 확인 |
| 15:57:29.209 | BE (web) | GET 200 `/api/users/19bb944f-.../jobs/ba644f77-.../interview-sessions` | 세션 목록(기존 세션 확인) |
| 15:57:29.236 | BE (web) | GET 200 `/interview/trial/174fc689-d0d2-4edf-a4c7-3e50f0e86bdf?...` | **2번째 세션 `413f016e-...` 화면 이동 = 면접 시작** |
| 15:57:29.398 | BE (web) | POST 200 `/api/redis/session:413f016e-...:user` | 세션 정보를 Redis에 저장 |
| 15:57:31.858 | BE (web) | POST 200 `/api/redis/session:413f016e-...:interviewHistory`(… 46회 반복) | 면접 대화의 각 턴마다 대화 이력을 Redis에 저장(~ 16:04:11) |
| 15:57:32.266 | BE (api) | GCS 저장: `transcriptions/.../413f016e-...-dialogue_text_log.json` | 면접 대화의 전사를 GCS에 배치 저장(~ 16:04:11, 여러 번) |
| 16:04:11.752 | BE (web) | POST 200 `/api/redis/session:413f016e-...:interviewHistory`(마지막) | 면접 대화 종료 |
| 16:04:24.991 | BE (web) | **PATCH 200 `/api/interview-sessions/174fc689-d0d2-4edf-a4c7-3e50f0e86bdf`** | **세션 종료 등록** |
| 16:04:25.001 | BE (web) | **POST 200 `/api/jobs/ba644f77-.../sessions/413f016e-.../interview-reports/submission-state`** | **「submission-state」의 최초 등록(POST)** |
| 16:04:25.432 | BE (api) | `[PERFORMANCE] API Starting feedback report generation - user_id: 19bb944f-..., session_id: 413f016e-...` | feedback report 생성·interview summary·quality analysis를 동시에 기동 |
| 16:04:25.462 | BE (api-videos) | `Listing blobs with prefix: chunk-movie/.../413f016e-...` → 42개 청크 다운로드 | 2번째 세션의 녹화 결합 시작 |
| 16:04:43.050 | BE (api) | `Interview report already exists for session_id: 413f016e-..., using existing report with ID: 12754` | **report_id 12754 재사용**(기존 리포트 있음) |
| 16:04:43.062 | BE (api) | `[PERFORMANCE] Interview summary completed - session_id: 413f016e-..., report_id: 12754, DB: 0.02 sec, Total: 17.62 sec` | interview_summary 완료(DB 저장 0.02초) |
| 16:04:49.218 | BE (api-videos) | GCS 저장: `videos/.../413f016e-...-video.mp4` / DB에 video_url 저장 | 녹화 결합 완료 |
| 16:04:30.015 | BE (web) | GET 200 `/interview/result/413f016e-...?company_code=company4&...` | 결과 화면 이동 |
| 16:04:30 ~ 16:05:13 | BE (web) | GET 200 `/api/feedback/413f016e-.../report-status`를 약 0.5초~2초 간격으로 약 25회 polling | 피드백 리포트 생성 완료 대기 |
| 16:05:11.627 | BE (api) | `[PERFORMANCE] API Response time of feedback_report/generate session_id 413f016e-...: 46.19 seconds` | feedback report 생성 완료(합계 46초) |
| 16:05:13.122 | BE (web) | GET 200 `/api/jobs/ba644f77-.../sessions/413f016e-.../interview-reports/submission-state` | 제출 상태 확인 |
| 16:05:41.326 | BE (web) | GET 200 `/feedback-history?company_code=company4&job_code=...` | 피드백 이력 화면 |
| 16:05:41.444 | BE (web) | GET 200 `/api/feedback/413f016e-.../report-status` | 상태 확인 |
| 16:05:41.500 | BE (web) | GET 200 `/api/jobs/ba644f77-.../sessions/413f016e-.../interview-reports/submission-state` | 제출 상태 확인 |
| **16:06:34.086** | BE (web) | **PUT 200 `/api/jobs/ba644f77-.../sessions/413f016e-.../interview-reports/submission-state`** | **제출 상태를 갱신하는 쓰기 API(PUT) ★ 「수동 제출」 조작에 해당할 가능성이 높음** |
| 16:06:34.157 | BE (web) | GET 200 `/api/feedback-reports/users/19bb944f-.../jobs/ba644f77-...` | 피드백 리포트 목록 재조회 |
| 16:06:34.259 | BE (web) | GET 200 `/api/jobs/ba644f77-.../sessions/413f016e-.../interview-reports/submission-state` | 제출 상태 확인 |
| 16:06:59.008 | BE (web) | GET 200 `/feedback-report/413f016e-...?company_code=company4&...` | 피드백 리포트 화면 표시 |
| 16:06:59 ~ 16:07:46 | BE (web) | `/api/feedback/413f016e-.../messages`, `/session-evaluation-states`, `/session-evaluation?state=학창 시절 주력 활동에 대해/강점에 대해/좌절에 대해` | 피드백 상세 데이터 조회 |
| 16:07:46.450 | BE (web) | GET 200 `/api/jobs/ba644f77-.../sessions/413f016e-.../interview-reports/submission-state` | 제출 상태 최종 확인 |

### 3.5 로그에서 읽을 수 있는 사실(log-collector의 사실 기록만)

- 대상 지원자(user_id=`46f4ee09-abf6-4ecf-a33b-226d29f9f801`)는 **당일 company4의 동일한 job(job_id=`9fbb7d40-b14b-4470-a6d2-4a4ebcf46bf7` / job_code=`company4-fd1238d8-addf-4346-a17f-482beedf4eff`)으로 2회** 면접을 실시했다.
  - 1번째: session `f24748bb-5d54-473c-a8fc-0c4129a2ef59`, 15:50:00 ~ 15:51:34(녹화 결합·GCS 저장까지 정상 완료)
  - 2번째: session `174fc689-d0d2-4edf-a4c7-3e50f0e86bdf`, 15:57:28 ~ 16:05:11(녹화 결합·feedback report 생성까지 정상 완료)
- 사용자가 보고한 「2026/05/19 15:57에 제출 완료」와 로그상의 `submission-state` 조작 시각(POST 16:04:25.001 / **PUT 16:06:34.086**) 사이에는 **약 7~9분의 차이**가 있다. 15:57은 로그상 2번째 세션의 **면접 시작(`/interview/trial/413f016e-...`로의 이동)** 시각과 일치한다.
- **`POST .../submission-state`**(16:04:25.001)는 면접 종료 직후 web에서 발화했으며, 면접 종료에 따른 **자동 상태 등록**으로 읽힌다(PATCH `/api/interview-sessions/...` 직후 0.01초 뒤).
- **`PUT .../submission-state`**(16:06:34.086)는 결과 화면·피드백 이력 화면·피드백 리포트 화면 표시 사이에 **단발로 발화**했으며, 운용 담당자 또는 지원자의 능동적인 「제출」 조작에 해당할 가능성이 높지만, 로그만으로는 POST와 PUT의 의미상 역할을 확정할 수 없다(코드 독해의 영역).
- 2번째 세션의 report 생성에서는 `Interview report already exists for session_id: 413f016e-..., using existing report with ID: 12754`가 출력되어 **기존 report_id 12754를 재사용**하고 있다. 「기존」이 어디에서 유래한 것인지는 로그로는 알 수 없다.
- **ats2 쪽으로의 송신 로그·외부 API 호출 로그·송신 실패 오류·타임아웃·retry의 흔적은, 수집한 모든 카테고리(`network` / `api` / `web` / `web` / `api-videos` / `developers-api` / `job:auto-submission-...`)의** 인시던트 시간 범위 로그에서 **0건**.
  - `network`(LB)에는 원래 외부로 나가는 송신 로그가 남지 않는다(수신만)
  - `api`(Python Backend)의 텍스트 페이로드에 `ats2` / `ats2` / `webhook` / `history`(hit는 LLM의 `history_messages` 오매치뿐) / `manual` / `submission` 등의 키워드 일치 없음
  - `web`(Next.js Cloud Run)의 요청 로그에는 ats2 연동의 URL 경로·하위 경로에 대한 접근이 보이지 않는다
  - `web`(관리 화면 Cloud Run)은 인시던트 시각(15:57~16:06)에 해당 인스턴스가 **가동 중이 아니었고**(16:08:43에 콜드 스타트, 그 이전의 요청 로그 없음), 「관리 화면 경유로 수동 제출 조작이 이루어진」 경우의 web 요청은 이 로그에는 나타나지 않는다
  - `developers-api`는 해당 시각 접근 0건
  - `auto-submission` Cloud Run Job은 해당 시각 기동 0건
- 인시던트 시간 범위(15:50:00 ~ 16:15:00)의 LB 로그 전체에서 company4 관련 ID(company4 / 413f016e / a89757fd / 19bb944f / ba644f77)를 포함한 **4xx/5xx는 0건**. 이 인시던트와 관련된 HTTP 오류는 LB 레벨에서는 관측되지 않는다.
- company4의 OAuth Client ID(`613e00273c406191`)를 포함한 API 로그·LB 로그는 **0건**(추가 수집 `20260522100920_app2-entry-prod_api.json`의 필터에 포함했으나 해당 없음). 인시던트 시간 범위에서는 ats2 쪽의 OAuth 인증·연동 접근이 관측되지 않는다.

### 3.6 시퀀스 다이어그램(2번째 세션의 라이프사이클)

```mermaid
sequenceDiagram
    participant U as User (CMP4 담당자C)
    participant W as web (Next.js Cloud Run)
    participant A as api (Python Backend)
    participant V as api-videos
    participant R as Redis
    participant G as GCS
    participant I as ats2 (외부)

    Note over U,I: 2026-05-19 (JST)
    U->>W: 15:57:28 GET /interview/trial?company_code=company4&...
    U->>W: 15:57:29 GET /interview/trial/413f016e-...
    W->>R: 15:57:29 POST session:413f016e:user
    Note over U,W: 15:57:31~16:04:11 면접 대화(POST interviewHistory ×47)
    U->>W: 16:04:24 PATCH /api/interview-sessions/413f016e-...
    U->>W: 16:04:25 POST .../submission-state(자동)
    W->>A: 16:04:25 feedback_report/generate + interview_summary + quality_analysis
    W->>V: 16:04:25 녹화 결합 시작
    V->>G: 16:04:49 video.mp4 저장
    A-->>W: 16:05:11 feedback_report 완료(46.19s)
    Note over A: report_id=12754(기존 것을 재사용)
    U->>W: 16:04:30~16:05:13 /report-status를 ~25회 polling
    U->>W: 16:05:41 /feedback-history 이동
    rect rgb(255,235,200)
      U->>W: 16:06:34 PUT .../submission-state ★ 수동 제출?
    end
    U->>W: 16:06:59 /feedback-report/413f016e-... 표시
    Note over W,I: ※ 수집한 전체 로그 범위에서<br/>ats2로의 송신 흔적은 0건
```

---

## 4. 미확정 사항(다음 단계로 인계)

로그 수집의 사실 기록은 여기까지다. 아래는 로그만으로는 판정할 수 없어 Phase 3(코드 독해) 또는 추가 정보 확보가 필요한 사항으로 남긴다.

- 사용자가 보고한 「2026/05/19 15:57 제출 완료」가 로그상의 어느 이벤트(면접 시작 15:57:29 / POST submission-state 16:04:25 / PUT submission-state 16:06:34 중 하나)에 대응하는 화면 표시인지 — `app0상에서는 「제출 완료」 표시`의 화면 쪽 표시 원본 데이터(DB의 `report_state` 등)를 확인해야 한다.
- `POST`와 `PUT`의 `submission-state` 엔드포인트의 의미상 역할(자동 등록 vs 수동 제출 vs 재제출) 구분 — 코드 독해가 필요하다.
- `Interview report already exists for session_id: 413f016e-..., using existing report with ID: 12754`의 「기존」 리포트가 언제/무엇에서 만들어졌는지 — report_id 12754의 생성 타이밍(1번째 세션과의 연결 포함) 확인이 필요하다.
- ats2로의 이력 반환 처리의 구현 위치(어느 서비스/어느 코드 경로에서 외부 API를 호출하는지)와, 그 처리가 인시던트 시간 범위에서 로그를 남기지 않는 이유(구현상 로그를 출력하지 않음 / 애초에 호출되지 않음 / 다른 환경에서 동작) — 코드 독해가 필요하다.
- 「이전에는 수동 제출 시 이력이 반환됐던 인식」의 정상 시기 특정(사용자 쪽에 짚이는 바 없음, 과거 로그와의 차분 비교 불가).
- company4(OAuth Client `613e00273c406191`)의 ats2 쪽에서의 이력 조회 접근이 인시던트 당일(또는 이후)에 발생했는지 — 수집한 시간 범위(15:50~16:15) 밖까지 확인해야 한다면 추가 수집이 필요하다.

---

## 5. 코드 독해(Phase 3)

### 5.1 submission-state API의 POST / PUT 역할

**구현 위치**: `src/app/api/jobs/[jobId]/sessions/[sessionId]/interview-reports/submission-state/route.ts`

| 메서드 | 역할 | DB 조작 | 인증 | 외부 연동 |
|---|---|---|---|---|
| GET | 제출 상태 조회 | `interview_reports.findUnique({ where: { sessionId } })` | 불필요 | 없음 |
| POST | **최초 등록**(리포트가 없으면 create / 있으면 update). 같은 모집 안에 기존 submitted가 있으면 `declined`, 없으면 `planned`를 자동 부여 | `interview_reports.create / update` + 같은 모집 안의 다른 report를 `declined`로 일괄 갱신 | NextAuth 세션 필수 | **없음**(ats2 연동 호출 없음) |
| PUT | **명시적인 상태 갱신**(요청 바디 `reportSubmissionState`의 값으로 갱신). `'planned' \| 'submitted' \| 'declined'` 중 하나. 기존 submitted가 있으면 400으로 거부 | `interview_reports.update` + (planned/submitted인 경우만) 다른 report를 `declined`로 일괄 갱신 | NextAuth 세션 필수 | **없음**(ats2 연동 호출 없음) |

**확정 사실**: **submission-state route 자체는 DB의 `report_submission_state` 컬럼을 갱신할 뿐이며 ats2 webhook 송신 로직을 갖고 있지 않다**. POST와 PUT 어느 분기에도 `Ats2WebhookService` / `fetch(atsWebhookUrl)` / 작업 큐 투입 / 이벤트 발화 중 어느 것도 구현되어 있지 않다.

로그상의 대응:
- **16:04:25.001 POST**: 면접 종료 직후 `useAutoUpdateSubmissionStates` hook(`src/components/contents/interview-screen/hooks/use-auto-update-submission-states.hook.ts`)에서 `body: { reportSubmissionState: 'planned' }`로 발화되는 자동 초기화. `process.env.NEXT_PUBLIC_SERVICE_TYPE === 'entry'`인 경우에만 동작.
- **16:06:34.086 PUT**: company4용 result 컴포넌트(`src/components/contents/custom-result/company4/result.tsx` line 196)의 `handleSubmit`에서 `saveReportSubmissionState(selectedSessionId, 'submitted', jobId)`를 거쳐 발화되는 「수동 제출」 조작의 DB 상태 덮어쓰기. `use-report-submission-state.hook.ts`(같은 계층의 `hooks/`)가 `fetchWithCsrf(PUT, body: { reportSubmissionState: 'submitted' })`를 보낸다.

### 5.2 ats2 이력 반환 처리의 구현 위치와 발화 조건

**구현 위치**: `src/services/ats/ats2/webhook.ts`의 `Ats2WebhookService.sendInterviewCompletedWebhook(sessionId, isCustom, version)`.

**호출 경로**: 전수 조사 결과, 이 저장소에서 `sendInterviewCompletedWebhook`을 호출하는 곳은 아래 **2곳뿐**이다.

1. **`src/app/api/ats/ats2/webhook/route.ts`**(HTTP 트리거·수동 제출 흐름) — `POST /api/ats/ats2/webhook { sessionId, isCustom, version }`을 받아 service를 호출한다.
2. **`src/services/batch/auto-submission.ts`** line 419-425(배치 작업·자동 제출 흐름) — `processAts2Integration(session, atsInfo)`를 거쳐 같은 service를 호출한다.

이 중 수동 제출 경로는 `src/components/contents/custom-result/company4/result.tsx` line 198의 `await sendInterviewSummaryResult(selectedSessionId, true, company)`에서 `src/components/contents/custom-result/hooks/use-ats-integration.hook.ts`의 `sendInterviewSummaryResult`를 거쳐, `atsType`에 따라 `/api/ats/ats2/webhook`·`/api/ats/ats1/webhook`·`/api/ats/ats3/webhook` 중 하나를 호출한다(`atsType`이 null이면 `/api/ats/ats1/webhook`으로 fallback).

**`atsType`의 조회 원본**: `useEffect` 안에서 `fetch('/api/interview-sessions/${sessionId}')`를 호출하고 응답의 `atsIntegration` 필드를 `setAtsType(data.atsIntegration || null)`한다(hook line 25-28). 즉 **`interview_sessions.ats_integration` 컬럼**을 본다(companies.ats_integration이 아니다).

**ats2 webhook 송신의 최종 발화 조건**(`Ats2WebhookService.sendInterviewCompletedWebhook` 내부):

| 단계 | 조건 | 불일치 시 동작 |
|---|---|---|
| 1 | `interview_sessions.id = sessionId`가 존재함 | `console.warn` + `return true`(로그 레벨 WARNING) |
| 2 | **`session.atsIntegration === 'ats2'`** | `console.debug` + `return true`(로그 레벨 DEBUG) |
| 3 | **`session.atsId != null`**(ats2 쪽의 `client_entry_id`) | `console.debug` + `return true`(로그 레벨 DEBUG) |
| 4 | **`session.job.company.atsWebhookUrl != null`** | `console.warn` + `return false`(로그 레벨 WARNING) |
| 5 | `process.env.NEXT_PUBLIC_FRONTEND_BASE_URL != null` | `console.warn` + `return false`(로그 레벨 WARNING) |
| 6 | webhook URL로 `POST { event: 'interview_completed', client_entry_id, completed_at, report_url }` 송신, 200/201이면 `interview_reports.ats_sync_status = 'success'` / 그 외에는 `'failed'` | 재시도 3회까지(`ATS2_CONSTANTS.MAX_RETRIES`, `RETRY_DELAY * attempt`). 최종 실패 시 `console.error` |

**중요**: 단계 2·3의 불일치는 **`console.debug`**로 출력된다. Cloud Run의 기본 로그 레벨 설정 및 `fetch_logs.sh`의 기본 쿼리로는 수집되지 않을 가능성이 있다(INFO 이상만 수집하는 경우). Phase 2에서 `ats2 / ats2 / webhook` 키워드의 히트가 0이었던 사실과 이는 일치한다. 한편 frontend에는 항상 `{ success: true }`가 반환되므로 UI상으로는 「정상 종료」가 된다.

### 5.3 company4 기업의 company-level 설정(DB seed)

`prisma/seeds/production/data/companies.json` line 170-176:

```json
{
  "code": "company4",
  "name": "주식회사 company4",
  "description": "",
  "atsIntegration": "ats2",
  "atsWebhookUrl": "https://stg111.ats2.example/tenant0/applicant/app0/app0ai-complete"
}
```

**확정 사실**: company 테이블 쪽에서는 company4에 `atsIntegration: "ats2"`·`atsWebhookUrl: <stg111.ats2.example의 URL>`이 설정되어 있다. company 설정 때문에 webhook이 누락되는 경로는 아니다(단계 4·5는 통과 가능).

### 5.4 interview_sessions.ats_integration의 쓰기 경로

스키마: `prisma/postgresql/schema.prisma` line 212-240의 `InterviewSession`. `atsIntegration String? @map("ats_integration") @db.VarChar(50)`과 `atsId String? @map("ats_id") @db.VarChar(255)`를 가진다(둘 다 nullable).

**이 저장소 안에서 `interview_sessions.atsIntegration`에 값을 쓰는 처리는 보이지 않는다**(`prisma.interviewSession.create`에 `atsIntegration`을 전달하는 곳은 src 하위에 없다. `prisma.interviewSession.update`도 finishType 갱신뿐).

세션 생성은 **Python Backend(`api` Cloud Run, 별도 저장소)**에서 이루어지는 것으로 추측된다. frontend에서 AI-Backend로 대화 API를 요청할 때 `atsIntegration: session?.user?.ats_integration`·`atsId: session?.user?.ats_id`를 전달하고 있다(`src/components/features/v2/engine1-viewer/hooks/use-get-dialogue-request.hook.ts` line 120-121).

**`session.user.ats_integration`이 세션에 실리는 경로**: `src/app/api/auth/[...nextauth]/route.ts`
- jwt callback line 332-365: `temporary_ats_sessions` 테이블에서 `compoundId`와 `atsIntegration`을 가져와 `token.atsId / token.atsIntegration`에 설정하고, **조회 직후 temporary_ats_sessions를 DELETE**(line 354-356)하며 Cookie도 삭제(line 359)
- session callback line 510-511: `token.atsIntegration`을 `session.user.ats_integration`에 실음

즉 ats2 연동의 연결 고리는 다음과 같다.

```
ats2 쪽 기업 시스템
   ↓ POST /ats2?company_code=company4&job_code=... { client_entry_id }
src/app/(ats)/ats2/route.ts
   ↓ saveTempAtsSession({ compoundId, atsIntegration: 'ats2', companyCode, jobCode }) + Cookie 'temp_session_id_company4_company4-...'
temporary_ats_sessions 테이블 (atsIntegration='ats2')
   ↓ NextAuth signin에서 Cookie 경유
NextAuth jwt callback에서 레코드 조회 → token.atsIntegration='ats2' / token.atsId=client_entry_id
   ↓ temporary_ats_sessions DELETE(1회 한정) / Cookie 삭제
NextAuth session callback에서 session.user.ats_integration='ats2' / session.user.ats_id=client_entry_id
   ↓ frontend에서 AI-Backend(Python) 대화 API를 요청할 때마다 atsIntegration / atsId 전달
Python Backend가 interview_sessions에 기록(추정·이 저장소 밖)
   ↓
interview_sessions.ats_integration='ats2' / interview_sessions.ats_id=client_entry_id
```

**이 연결 고리 어딘가에서 `ats_integration='ats2'` 또는 `ats_id`가 `interview_sessions` 테이블에 올바르게 기록되지 않으면**, 이후 수동 제출 때 `Ats2WebhookService.sendInterviewCompletedWebhook`이 단계 2나 3에서 `console.debug` + `return true`하고 로그를 남기지 않은 채 종료한다. frontend에는 `{ success: true }`가 반환되므로 UI는 「제출 완료」 상태로 남는다.

### 5.5 report_id 12754의 생성 경로(Python Backend 쪽)

`api` Cloud Run의 로그 `Interview report already exists for session_id: 413f016e-..., using existing report with ID: 12754`는 **Python Backend 쪽의 `feedback_report/generate` 경로에서 `interview_reports` 테이블의 기존 레코드를 재사용**했다는 메시지다(이 저장소 밖).

이 저장소 쪽에서는 `submission-state` POST/PUT이 `interview_reports.create / update`를 수행하므로, **16:04:25.001의 POST 시점에 report_id 12754가 생성됐을** 가능성이 높다(이 타이밍에 `reportSubmissionState='planned'`인 신규 레코드가 만들어진다). Python Backend의 feedback_report 생성은 16:04:25.432부터 시작되므로, Python 쪽이 이미 존재하는 12754를 「기존」으로 판정해 재사용한 것과 일치한다.

ats2 연동의 발화 조건은 `interview_reports` 테이블이 아니라 **`interview_sessions` 테이블**의 `ats_integration` / `ats_id`를 보므로, report_id 12754의 생성 경로는 **ats2 연동의 발화 여부와 직접 관계가 없다**.

### 5.6 PUT submission-state(16:06:34)가 ats2 연동을 발화시키지 않은 이유(코드상 후보)

PUT route 안에는 ats2 호출이 없으므로 PUT 자체는 ats2 연동을 발화하지 않는다. ats2 연동을 발화시키는 것은 **PUT 뒤에 같은 `handleSubmit` 안에서 이어서 호출되는 `sendInterviewSummaryResult`**(result.tsx line 198)이다. 이것이 `/api/ats/ats2/webhook` route를 거쳐 `Ats2WebhookService.sendInterviewCompletedWebhook`을 호출한다.

**로그에서 읽을 수 있는 것**:
- 16:06:34.086 PUT 200(submission-state 갱신 성공)
- 16:06:34.157 GET `/api/feedback-reports/users/.../jobs/...`(handleSubmit line 206의 `fetchHistory` / line 208의 `fetchSessions` 중 하나에 대응)
- 16:06:34.259 GET `/api/jobs/.../submission-state`(마찬가지로 후속 상태 확인)
- 16:06:59.008 GET `/feedback-report/413f016e-...`(피드백 리포트 화면 표시, 명시적인 사용자 액션)

즉 handleSubmit의 try 블록이 **끝까지 실행된**(catch 블록에는 들어가지 않은) 것으로 추정된다. 끝까지 실행됐다면 PUT 직후에 `sendInterviewSummaryResult`가 호출되어 `fetchWithCsrf(POST /api/ats/ats2/webhook, ...)`가 실행되고, `/api/ats/ats2/webhook` route가 호출되어 `Ats2WebhookService.sendInterviewCompletedWebhook`이 실행되어야 한다.

**그런데**:
- Phase 2에서 수집한 `web` Cloud Run 로그(company4 관련 ID로 좁힌 103건)에는 `/api/ats/ats2/webhook`의 흔적이 없다 — **다만 이 필터는 URL에 session_id / user_id / job_id / job_code / company_code를 포함한 것을 대상으로 하므로, URL에 sessionId가 없는 `/api/ats/ats2/webhook` POST는 이론상 히트하지 않는다**(path에 sessionId가 나오지 않고 body에만 들어간다). 따라서 이 로그로는 「webhook이 호출되지 않았다」고 **단정할 수 없다**.
- `web` Cloud Run 로그 전체(15:50~15:52:24에서 limit 도달)는 16:06:34 주변을 포함하지 않는다.
- `network`(LB) 로그 전체(15:50~15:53:36에서 limit 도달)도 16:06:34 주변을 포함하지 않는다.
- LB 로그의 4xx/5xx 필터에서도 `/api/ats/ats2/webhook`은 나오지 않는다(200으로 성공했다면 당연히 나오지 않는다).
- `api` Cloud Run 로그의 ats2/webhook 키워드 필터는 0건이지만, **`console.debug` 출력은 INFO 레벨 필터에서 제외될 가능성**이 있어 단정할 수 없다.

**코드상 가장 유력한 후보**(로그만으로는 확정할 수 없고, DB 확인으로 결판남):

1. **`interview_sessions.ats_integration`이 `'ats2'`가 아님 / null**
   - 결과: `Ats2WebhookService` 단계 2에서 `console.debug('Session ${sessionId} is not using ats2 ATS integration, skipping webhook')` + `return true`
   - frontend에는 `{ success: true }`, UI는 「제출 완료」 그대로, 외부 webhook 송신 없음, `atsSyncStatus` 갱신 없음
   - 원인 경로: temporary_ats_sessions → token → session.user → AI-Backend → interview_sessions 체인의 어딘가에서 `ats_integration`이 누락됨
2. **`interview_sessions.ats_id`가 null**
   - 결과: `Ats2WebhookService` 단계 3에서 `console.debug('No client_entry_id found for session: ${sessionId}')` + `return true`
   - 위와 같이 frontend에는 `{ success: true }`
   - 원인 경로: 위와 같은 체인에서 `ats_id`가 누락됨
3. **`session.atsIntegration === 'ats2'` AND `session.atsId` 있음 AND webhook URL 있음**이지만, 외부 ats2 쪽에서 200 이외를 반환함
   - 결과: 단계 6에서 `console.warn / console.error` + `interview_reports.ats_sync_status = 'failed'`, 재시도 3회 후 실패
   - **WARN 레벨**은 `api` 로그의 키워드 필터에서 히트해야 하지만 Phase 2에서 0건 → 이 경로일 가능성은 낮음
4. **frontend의 `sendInterviewSummaryResult` 호출 자체가 실행되지 않음**
   - 예: handleSubmit이 PUT 성공 직후 네트워크 중단·브라우저 크래시 등으로 JS 실행이 중단됨
   - 다만 PUT 직후(같은 트레이스 안)에 GET `/api/feedback-reports/...`·GET `/api/jobs/.../submission-state`·`/feedback-report/...` 화면 이동 등 후속 처리가 동작한 사실로 보아 JS는 계속 실행되고 있었음 → 이 가능성은 낮음

**현시점에서 가장 유력**: 후보 1 또는 2(`interview_sessions.ats_integration` 또는 `ats_id`가 누락됨). 이는 DB를 직접 조회하면 바로 결판난다.

### 5.7 최근의 관련 코드 변경(git log 조사)

`src/services/ats/ats2/`·`src/app/api/ats/ats2/`·`src/app/api/jobs/[jobId]/sessions/[sessionId]/interview-reports/`·`src/components/contents/custom-result/company4/`·`src/components/contents/custom-result/hooks/use-ats-integration.hook.ts`를 대상으로 2025-12~2026-05-22의 commit을 확인했다.

- `ca2b15158 2026-02-15 feat: ats2 ATS webhook 서비스·API 라우트·hook 신규 추가` — ats2 연동 구현의 최초 커밋
- `5f0187f01 2026-02-15 refactor: ats-type 전용 API를 삭제하고 기존 세션 API를 이용하도록 변경` — `atsType` 조회처를 전용 API에서 `/api/interview-sessions/${sessionId}`로 통합
- `a13e913ef 2026-02-15 feat: company4 전용 커스텀 결과 화면 추가` — 이 인시던트의 handleSubmit을 포함한 company4/result.tsx의 최초 추가
- `91ce6c56f 2026-03-07 fix: VAddy 취약점 진단의 지적 사항 수정(CSRF 대책 + 보안 헤더)` / `0d9e0b906 2026-03-10 Revert` / `b853765ea 2026-03-10 Revert "Revert"` — CSRF 대책이 한 번 Revert된 뒤 다시 apply됐다. `fetchWithCsrf`의 동작에 영향을 주지만 적용 후의 동작은 같다
- `56461f44d 2026-05-12 feat(ats): ATS3 ATS 연동의 왕로 진입점·귀로 Webhook 구현` — `use-ats-integration.hook.ts`에 ats3 분기를 추가했으나 ats2 경로 변경은 **없다**(PDF upload 건너뛰기 조건이 `atsType === 'ats2'`에서 `atsType === 'ats2' || atsType === 'ats3'`로 확장된 것뿐)
- `f22cf4d67 2026-05-13 Service2: company/job 계열을 null로 보내 interview_sessions의 FK 위반 회피` — Service2 loginless 경로의 SessionTokenPayload에서 `companyCode/jobCode/jobId`를 nullable로 변경. entry 경로(ats2 포함)의 동작에는 영향 없음

**「이전에는 수동 제출 시 이력이 반환됐던 인식」을 뒷받침할 만한 『webhook 경로를 깨뜨리는 변경』은 인시던트 전 반년 사이에 보이지 않는다**. ats2 연동 구현 자체는 2026-02-15에 추가된 이후 구조적인 변경이 없다.

### 5.8 확정하지 못한 것(로그·DB 양면에서 추가 확인 필요)

A. **`interview_sessions.ats_integration`과 `ats_id`의 실제 값**(report_id 12754에 대응하는 session_id `174fc689-d0d2-4edf-a4c7-3e50f0e86bdf`, 1번째 세션 `f24748bb-5d54-473c-a8fc-0c4129a2ef59`, 대상 user_id `46f4ee09-abf6-4ecf-a33b-226d29f9f801`의 다른 sessions도 포함) — 후보 1·2 검증에 필수.
B. **`api` Cloud Run의 `console.debug` 출력 레벨 설정**과 해당 시간 범위의 DEBUG 레벨 로그 수집 — 「`Session is not using ats2 ATS integration, skipping webhook`」 또는 「`No client_entry_id found for session`」이 출력됐는지 직접 확인.
C. **`interview_reports.atsSyncStatus`·`atsSyncedAt`의 실제 값**(report_id 12754) — `'success'` / `'failed'` / `null` 중 어느 것인지로 과거의 webhook 발화 흔적을 알 수 있다.
D. **해당 user의 `temporary_ats_sessions` 조회 타이밍**과, NextAuth signin / 기존 session 재사용의 구분 — 보고 사용자가 당일 ats2 경로로 다시 로그인했는지, 과거 세션을 재활용했는지에 따라 `token.atsIntegration` 값이 달라질 가능성.

---

## 6. 잠정 판정과 다음 액션

### 6.1 잠정 판정(코드 독해 시점)

submission-state PUT API는 **DB 상태 갱신만** 하며 ats2 연동을 호출하지 않음을 확정. ats2 연동을 발화시키는 경로는 `company4/result.tsx`의 `handleSubmit` 안 line 198의 `sendInterviewSummaryResult` → `/api/ats/ats2/webhook` → `Ats2WebhookService.sendInterviewCompletedWebhook` 체인이며, 그 끝에서 **`interview_sessions.ats_integration === 'ats2'` AND `interview_sessions.ats_id != null`**을 충족하지 않으면 `console.debug` + 조기 `return true`로 묻혀 버리는 구조임을 확정.

최근 반년 사이에 「webhook 경로를 깨뜨리는」 코드 변경은 이 저장소에서 보이지 않는다. `interview_sessions`에 `ats_integration` / `ats_id`를 쓰는 작업은 Python Backend 쪽에서 이루어지고 있어 이 저장소에서는 추적할 수 없다.

### 6.2 다음 액션

로그 부족이 아니라 **DB 상태 확인**으로 원인이 결정되는 국면이다. log-planter로 로그를 추가로 심는 것이 아니라 아래 순서로 진행하는 것이 타당하다.

1. **DB 직접 확인**(즉시):
   - 대상 user(`19bb944f-...`)의 모든 `interview_sessions` 레코드의 `ats_integration`·`ats_id`·`created_at` 확인
   - 대상 session(`413f016e-...` / `f0509039-...`)의 `interview_reports`의 `ats_sync_status`·`ats_synced_at` 확인
   - company4의 다른 지원자 중 `interview_sessions.ats_integration='ats2'`로 기록된 레코드가 있는지 횡적 확인(쓰기 경로가 완전히 깨진 것인지, 해당 사용자 고유의 문제인지 원인 구분)
2. **Python Backend(api) 로그를 DEBUG 레벨 포함해 재수집**:
   - `severity>=DEFAULT` 또는 `severity>=DEBUG`로 해당 시간 범위에서 `Session ${sessionId} is not using ats2 ATS integration` / `No client_entry_id found for session` 키워드 검색
3. **(2)에서 `console.debug` 로그가 히트하면 후보 1 / 2가 확정**. 히트하지 않고 DB 값도 정상이면 새로운 가설(후보 3의 외부 ats2 쪽 오류, 또는 재시도가 모두 실패했는데 `console.error`를 없앤 변경이 섞여 들어갔다 등)로 이행
4. 사용자 리뷰 ②에서 최종 판정 → fix-implementer에게 인계

---

## 7. DB 확인 쿼리(사용자 리뷰 ② 이후의 수동 실행용)

사용자 리뷰 ②에서 「DB 확인 쿼리를 제시해 주기 바람(사용자가 수동 실행)」, 「우선 원인 확정까지만 하고 수정은 그 후에 판단」으로 방침 확정. 운영 AlloyDB(PostgreSQL)에 대한 읽기 쿼리를 아래에 제시한다. 실행은 사용자 쪽에서 하고, 결과를 이 파일에 추가 기록해 원인 확정의 판단 자료로 삼는다.

### 7.1 대상 ID(재게재)

| 항목 | 값 |
|---|---|
| user_id | `46f4ee09-abf6-4ecf-a33b-226d29f9f801` |
| job_id | `9fbb7d40-b14b-4470-a6d2-4a4ebcf46bf7` |
| job_code | `company4-fd1238d8-addf-4346-a17f-482beedf4eff` |
| company_code | `company4` |
| session_id(1번째) | `f24748bb-5d54-473c-a8fc-0c4129a2ef59` |
| session_id(2번째 / 제출 대상) | `174fc689-d0d2-4edf-a4c7-3e50f0e86bdf` |
| report_id(기존 것 재사용) | `12754` |

### 7.2 쿼리 A: 해당 사용자의 interview_sessions 전체

후보 1(`ats_integration` ≠ `'ats2'` / null)·후보 2(`ats_id` null)에 해당하는지 직접 확인한다.

```sql
SELECT
  id                    AS session_id,
  user_id,
  job_id,
  ats_integration,
  ats_id,
  is_finished,
  finish_type,
  interview_type,
  session_date,
  created_at,
  updated_at,
  deleted
FROM interview_sessions
WHERE user_id = '46f4ee09-abf6-4ecf-a33b-226d29f9f801'
ORDER BY session_date DESC;
```

**판정 기준**:
- `ats_integration`이 `'ats2'` 이외 / null → 후보 1 확정(`Ats2WebhookService` 단계 2에서 조기 return)
- `ats_integration='ats2'`지만 `ats_id`가 null → 후보 2 확정(단계 3에서 조기 return)
- 둘 다 채워져 있음 → 후보 1 / 2 기각, 후보 3 / 4로

### 7.3 쿼리 B: 대상 report(12754)의 ats2 동기화 상태

`interview_reports` 쪽의 `ats_*` 필드(report 쪽에도 독립적으로 갖고 있다)도 확인한다.

```sql
SELECT
  id                       AS report_id,
  session_id,
  user_id,
  report_submission_state,
  ats_integration,
  ats_id,
  ats_sync_status,
  ats_synced_at,
  ats_file_sync_status,
  ats_file_synced_at,
  generated_at,
  created_at,
  updated_at,
  deleted
FROM interview_reports
WHERE id = 12754
   OR session_id IN (
     '174fc689-d0d2-4edf-a4c7-3e50f0e86bdf',
     'f24748bb-5d54-473c-a8fc-0c4129a2ef59'
   )
ORDER BY id;
```

**판정 기준**:
- `report_submission_state` = `submitted` / `planned` / `declined` 중 어느 것인지(PUT 16:06:34가 `submitted`를 기록했는지)
- `ats_sync_status`가 `success` 이외 / null → ats2 연동이 완료되지 않음
- `ats_synced_at`이 null → 연동 처리 자체가 실행되지 않았거나 완료되지 않음
- `interview_reports.session_id`가 어느 세션을 가리키는지(report_id 12754가 1번째 / 2번째 / 다른 유래 중 어느 것인지 확정)

### 7.4 쿼리 C: company4의 다른 지원자 중 정상적으로 ats2 연동이 된 세션과의 횡적 비교

쓰기 경로가 company4 전체에서 깨진 것인지, 해당 사용자 고유의 문제인지 원인을 구분한다.

```sql
SELECT
  COUNT(*)                                                                 AS total_company4_sessions,
  COUNT(*) FILTER (WHERE s.ats_integration = 'ats2')                       AS with_ats2_integration,
  COUNT(*) FILTER (WHERE s.ats_integration = 'ats2' AND s.ats_id IS NOT NULL) AS with_ats2_and_ats_id,
  COUNT(*) FILTER (WHERE s.ats_integration IS NULL)                         AS ats_integration_null,
  MIN(s.created_at)                                                        AS earliest_session,
  MAX(s.created_at)                                                        AS latest_session
FROM interview_sessions s
JOIN jobs j ON j.id = s.job_id
WHERE j.company_code = 'company4'
  AND s.deleted = false
  AND s.created_at >= NOW() - INTERVAL '60 days';
```

최근 60일간 company4의 전체 세션에 대한 `ats_integration='ats2'`·`ats_id IS NOT NULL`의 충족률을 본다.

**판정 기준**:
- `with_ats2_and_ats_id`가 `total_company4_sessions` 대비 **거의 100%** → 해당 사용자 고유의 현상(개별 데이터 조사)
- `with_ats2_and_ats_id`가 낮음 → company4 전체에서 쓰기 경로가 깨짐(Python Backend 쪽의 구조적 버그)
- `ats_integration_null`이 대부분 → 연동 설정 자체가 Python Backend에 전달되지 않음

### 7.5 쿼리 D: 최근 company4 세션의 샘플(10건)

쿼리 C의 결과가 들쭉날쭉(중간값)한 경우, 언제부터 쓰기가 누락됐는지 시계열로 확인한다.

```sql
SELECT
  s.id                AS session_id,
  s.user_id,
  s.ats_integration,
  s.ats_id,
  s.created_at,
  s.is_finished,
  ir.id               AS report_id,
  ir.report_submission_state,
  ir.ats_sync_status,
  ir.ats_synced_at
FROM interview_sessions s
JOIN jobs j ON j.id = s.job_id
LEFT JOIN interview_reports ir ON ir.session_id = s.id AND ir.deleted = false
WHERE j.company_code = 'company4'
  AND s.deleted = false
ORDER BY s.created_at DESC
LIMIT 30;
```

최근 30건의 company4 세션에 대해 `ats_integration` / `ats_id`가 채워지는 양상의 시계열 추이와, 대응하는 `interview_reports`의 동기화 상태를 목록으로 확인한다.

### 7.6 실행 절차

1. 위의 쿼리 A·B·C·D를 운영 AlloyDB(read-only 롤)에서 실행
2. 결과를 이 파일의 §7.7로 추가 기록(개인정보에 주의해 마스킹이 필요하면 user_id·session_id의 prefix만 적어도 됨)
3. 결과를 바탕으로 bug-analyst에게 Phase 3의 후속(원인의 최종 판정)을 의뢰

### 7.7 실행 결과

사용자가 Prisma Studio에서 실행한 결과를 `.claude/logs/studio_results_20260522_1111*.json`에 저장.

#### 쿼리 A: 해당 사용자의 interview_sessions

| session_id | job_id | ats_integration | ats_id | finish_type | session_date |
|---|---|---|---|---|---|
| `bcef8312-...` | `5cb95df7-...` | `ats2` | `CMP4600059_20000_0_1_57_0_d403e919eefd0808353028d7cf_...` | completed | 2026-05-21 |
| `413f016e-...`(2번째) | `ba644f77-...` | `ats2` | `20000_0_0_13_0_d403e919ee03080835342cd7cf_...` | **completed** | 2026-05-19 15:57 |
| `f0509039-...`(1번째) | `ba644f77-...` | `ats2` | `20000_0_0_13_0_d403e919ee03080835342cd7cf_...` | **manual** | 2026-05-19 15:50 |

**사실**:

- 1번째·2번째 세션 모두 `ats_integration='ats2'`·`ats_id` 비null → **후보 1·2(Ats2WebhookService 조기 return)는 기각**
- 1번째와 2번째는 **같은 ats_id를 공유**(동일 지원자의 2회 시도)
- 1번째는 `finish_type='manual'`(수동 종료) / 2번째는 `finish_type='completed'`(정상 완료)

#### 쿼리 B: interview_reports의 ats 동기화 상태

| report_id | session_id | report_submission_state | ats_integration | ats_id | ats_sync_status | ats_synced_at |
|---|---|---|---|---|---|---|
| `12752` | `f0509039-...`(1번째) | **declined** | 빈 문자열 | 빈 문자열 | 빈 문자열 | 빈 문자열 |
| `12754` | `413f016e-...`(2번째) | **submitted** | 빈 문자열 | 빈 문자열 | 빈 문자열 | 빈 문자열 |

**사실**:

- 해당 report(12754)는 `report_submission_state='submitted'`까지 진행됐다(PUT 16:06:34에서 기록됨)
- **`interview_reports` 쪽의 `ats_integration` / `ats_id` / `ats_sync_status` / `ats_synced_at`은 모두 빈 문자열**
- 1번째 report(12752)는 declined(수동 종료에 따른 것)

#### 쿼리 C: company4 전체의 충족률(최근 60일)

| 항목 | 값 |
|---|---|
| total_company4_sessions | 27 |
| with_ats2_integration | **27（100%）** |
| with_ats2_and_ats_id | **27（100%）** |
| ats_integration_null | 0 |
| earliest_session | 2026-05-01 |
| latest_session | 2026-05-19 |

**사실**: `interview_sessions` 쪽의 쓰기 경로는 company4 전체에서 정상 동작하고 있다(구조적인 쓰기 누락이 아니다).

#### 쿼리 D: 최근 company4 세션의 ats_sync_status 시계열

| created_at | session_id | report_id | report_submission_state | ats_sync_status | ats_synced_at |
|---|---|---|---|---|---|
| 2026-05-19 06:57 | `413f016e-...` | 12754 | **submitted** | **비어 있음** | **비어 있음** |
| 2026-05-19 06:50 | `f0509039-...` | 12752 | declined | 비어 있음 | 비어 있음 |
| 2026-05-18 10:44 | `2e8e58ec-...` | 12723 | planned | 비어 있음 | 비어 있음 |
| 2026-05-18 09:50 | `95619c3e-...` | 12719 | **submitted** | **비어 있음** | **비어 있음** |
| 2026-05-18 09:45 | `8409db08-...` | 12715 | declined | 비어 있음 | 비어 있음 |
| 2026-05-18 09:38 | `3293fdb0-...` | 12711 | **submitted** | **비어 있음** | **비어 있음** |
| 2026-05-18 09:37 | `1c998032-...` | 12710 | declined | 비어 있음 | 비어 있음 |
| 2026-05-18 09:31 | `eceb67b0-...` | 12709 | **submitted** | **비어 있음** | **비어 있음** |
| 2026-05-18 09:25 | `47a841a2-...` | 12707 | declined | 비어 있음 | 비어 있음 |
| 2026-05-18 09:20 | `96e94c20-...` | 12704 | **submitted** | **비어 있음** | **비어 있음** |
| 2026-05-18 09:11 | `3ead21d4-...` | 12703 | **submitted** | **비어 있음** | **비어 있음** |
| 2026-05-18 09:10 | `e7c78db1-...` | 12702 | declined | 비어 있음 | 비어 있음 |
| 2026-05-13 10:17 | `53bbc983-...` | 12439 | declined | 비어 있음 | 비어 있음 |
| **2026-05-13 08:14** | `716a9738-...` | 12422 | **submitted** | **success** | **2026-05-13T08:16:07.415Z** |
| **2026-05-11 08:08** | `42d9d8b1-...` | 12340 | **submitted** | **success** | **2026-05-11T08:10:08.573Z** |
| 2026-05-08 09:14 | `cc371b57-...` | 12231 | declined | 비어 있음 | 비어 있음 |
| 2026-05-08 09:13 | `bdd1edcd-...` | 12230 | declined | 비어 있음 | 비어 있음 |
| 2026-05-08 08:15 | `035d3c6a-...` | 12229 | declined | 비어 있음 | 비어 있음 |
| **2026-05-08 06:04** | `f8006d91-...` | 12224 | **submitted** | **success** | **2026-05-08T06:14:36.352Z** |
| 2026-05-08 05:38 | `1f5fa8fd-...` | 12222 | declined | 비어 있음 | 비어 있음 |
| 2026-05-08 05:20 | `5aae489b-...` | 12220 | declined | 비어 있음 | 비어 있음 |
| **2026-05-08 05:08** | `20cdcfaf-...` | 12219 | **submitted** | **success** | **2026-05-08T05:33:22.024Z** |
| 2026-05-07 10:02 | `d72ae5b7-...` | 12203 | declined | 비어 있음 | 비어 있음 |
| **2026-05-01 08:02** | `4095d673-...` | 12134 | **submitted** | **success** | **2026-05-01T08:04:14.111Z** |
| 2026-05-01 06:56 | `c4d553f8-...` | 12131 | declined | 비어 있음 | 비어 있음 |
| **2026-05-01 06:53** | `27c46759-...` | 12130 | **submitted** | **success** | **2026-05-01T06:55:06.197Z** |
| 2026-05-01 06:51 | `25901828-...` | 12128 | declined | 비어 있음 | 비어 있음 |
| **2026-03-12 08:29** | `022aab63-...` | 5041 | **submitted** | **success** | **2026-03-12T08:41:03.957Z** |
| **2026-03-12 08:16** | `fe803c8a-...` | 5040 | **submitted** | **success** | **2026-03-12T08:26:47.905Z** |
| **2026-03-09 06:43** | `09980c8d-...` | 4911 | declined | **success** | **2026-03-09T06:52:26.618Z** |

### 7.8 로그로 결정된 것(사실)

1. **후보 1·2(`interview_sessions.ats_integration` / `ats_id` 누락)는 기각**: company4 전체·이번 세션 모두 정상적으로 기록되어 있다.
2. **`interview_reports` 쪽의 `ats_integration` / `ats_id` / `ats_sync_status` / `ats_synced_at`은 모두 빈 문자열**: session 쪽에 값이 있어도 report 쪽에는 **옮겨 적히지 않는다**(과거 성공 사례 12422/12340/12224/12219/12134/12130/5041/5040/4911에서도 `interview_reports.ats_integration` / `ats_id`는 비어 있고 `ats_sync_status='success'`·`ats_synced_at=비null`만 채워진다). 즉 `ats_sync_status`·`ats_synced_at`만이 ats2 연동의 실행 결과를 나타내는 쓰기 필드다.
3. **2026-05-13을 경계로 submitted 세션의 `ats_sync_status`가 `success`에서 빈 값으로 바뀌었다**:

   | 날짜 | `submitted` 건수 | `ats_sync_status='success'` 건수 |
   |---|---|---|
   | ~ 2026-05-13 08:14 | 6건(3/9, 3/12×2, 5/1×2, 5/8×2, 5/11, 5/13) | **6건(100%)** |
   | 2026-05-18 09:11 ~ 2026-05-19 06:57 | 7건 | **0건** |

4. **정상이었던 시기는 「2026-05-13 08:14까지」**(5/13 08:14의 `report_id=12422`가 마지막 성공). 사용자가 「이전에는 수동 제출 시 이력이 반환됐다」고 말한 시기감의 정체다.
5. **이번 건은 해당 지원자 고유의 문제가 아니라, company4 전체(=다른 기업도 연쇄됐을 가능성)에서 5/13~5/18 사이에 ats2 연동 기능이 정지한 구조적 현상이다**.
6. **report 쪽에 동기화 실패 로그가 남지 않는 설계**(`ats_sync_status`가 빈 채로 남음 → 재시도·실패 처리가 아니라, 애초에 연동 처리가 호출되지 않았을 가능성이 농후).

### 7.9 확정된 원인의 방향성

- **5/13 08:14 ~ 5/18 09:11 사이(약 5일간)에 투입된 변경**으로 ats2 webhook 연동(`ats_sync_status`를 기록하는 경로) 기능이 정지했다
- 해당 변경은 이 저장소 안에 있을 가능성이 높다(`/api/ats/ats2/webhook` / `Ats2WebhookService` / `company4/result.tsx` / `submission-state` route / `sendInterviewSummaryResult` / `use-ats-integration.hook.ts` 주변)
- Phase 3의 git log 조사에서는 「파괴적 변경 없음」으로 판정했으나, 이는 「2026-02-15 이후의 구조 변경을 보지 않았던」 것일 뿐이며 **5/13~5/18의 차분은 재조사가 필요하다**

### 7.10 다음 액션(Phase 3 재위임)

bug-analyst → code-researcher에게 재위임해 다음을 특정한다.

1. `git log --since='2026-05-13' --until='2026-05-19'`로 `src/services/ats/ats2/`·`src/app/api/ats/`·`src/components/contents/custom-result/`·`submission-state` route·`use-ats-integration.hook.ts`·`interview-reports` 관련 차분을 모두 열거
2. 각 차분이 「`ats_sync_status` 쓰기 경로를 깨뜨릴」 가능성을 순차적으로 평가
3. `ats_sync_status`를 쓰는 구현 위치 특정(이 저장소 안인지 Python Backend 쪽인지)
4. 깨뜨린 변경의 PR / 커밋을 특정 → 근본 원인과 수정 방침 확정

---

## 8. Phase 3 재위임: 5/13~5/18 차분의 망라 조사 결과

### 8.1 `ats_sync_status`를 쓰는 구현 위치(재확인)

```
$ grep -rn -E 'ats_sync_status|atsSyncStatus' src/ prisma/
prisma/postgresql/schema.prisma:383:  atsSyncStatus  String?  @map("ats_sync_status") @db.VarChar(20)
src/services/ats/ats3/webhook.ts:121:              atsSyncStatus: 'success',
src/services/ats/ats3/webhook.ts:132:              atsSyncStatus: 'failed',
src/services/ats/ats2/webhook.ts:121:              atsSyncStatus: 'success',
src/services/ats/ats2/webhook.ts:132:              atsSyncStatus: 'failed',
prisma/schema.prisma:384:  atsSyncStatus  String?  @map("ats_sync_status") @db.VarChar(20)
```

**확정 사실**: `ats_sync_status`를 쓰는 운영 로직은 **이 저장소 안의 `src/services/ats/ats2/webhook.ts` `Ats2WebhookService.sendInterviewCompletedWebhook`뿐**이다(ats3는 다른 ATS). Python Backend 쪽이 아니다. 즉 ats2의 `ats_sync_status='success'`가 기록되지 않은 것은 「`sendInterviewCompletedWebhook`이 애초에 실행되지 않았거나」 또는 「실행됐지만 ats2 접속 전에 조기 return했거나」 중 하나다.

### 8.2 `release/20260518` 릴리스 시각과 실패 발생 타이밍의 상관관계

`docs/work/20260518-stt1-rollback-queries.md` 말미의 Cloud Build 이력 기록에 따르면 다음과 같다.

| 시각 (JST) | 사건 |
|---|---|
| 2026-05-13 17:14 | PR #3957(Service2 대량 변경) main merge |
| 2026-05-15 17:19 | PR #3977(ATS3 ATS 연동) main merge |
| **2026-05-13 08:14** | **마지막 `ats_sync_status='success'`(company4)** |
| 2026-05-18 07:23 | release/20260518 → main merge(PR #3927) |
| **2026-05-18 08:13** | **release/20260518 운영 반영 완료(Cloud Build)** |
| **2026-05-18 09:11** | **최초의 `ats_sync_status=빈 값`(company4 submitted)** |

5/18 08:13의 운영 반영부터 최초 실패까지 **약 58분**. 이는 「`release/20260518`에 포함된 변경이 원인」임을 시사하는 강한 시간적 상관관계다.

### 8.3 `release/20260518`에 포함된 ats2 연동 경로 관련 변경

PR #3927 (release/20260518)의 git stat 전체 219줄 중 ats2 연동 경로(`temporary_ats_sessions` → `token.atsIntegration` → `session.user.ats_integration` → `company4/result.tsx handleSubmit` → `sendInterviewSummaryResult` → `/api/ats/ats2/webhook` → `Ats2WebhookService`)와 **관련된 변경 파일**은 다음과 같다:

| commit | 날짜 | 내용 | 영향 범위 |
|---|---|---|---|
| `f22cf4d67` | 5/13 15:44 | Service2: company/job 계열을 null로 보내 interview_sessions의 FK 위반을 회피 | `src/app/api/auth/[...nextauth]/route.ts` line 252에서 `company_code/job_id/job_code`를 `?? undefined`로 정규화. `src/libs/session-token.ts`의 타입을 `string` → `string \| null`로 완화 |
| `56461f44d` | 5/12 14:17 | feat(ats): ATS3 ATS 연동의 진입 경로 entry·복귀 경로 Webhook을 구현 | `use-ats-integration.hook.ts` (line 78-79, 152-153)에 `ats3` 분기를 추가(ats2 분기는 유지) |
| `1f86bb4a1`~`580006673` | 5/13 | Service2 loginless 계열의 추가 PR 묶음 | ats2 경로의 `route.ts` · webhook 서비스는 변경 없음 |

**전체 commit의 diff를 확인한 뒤의 확정 사실**:

- `src/app/(ats)/ats2/route.ts`는 **2026-04-01 이후 변경 없음**
- `src/services/ats/ats2/`는 **2026-02-15 이후 변경 없음**
- `src/app/api/ats/ats2/webhook/route.ts`는 **2026-02-15 이후 변경 없음**
- `src/components/contents/custom-result/company4/result.tsx`는 `189763e97` (5/7 Revert)의 font 원복뿐이며 업무 로직 변경 없음
- `submission-state/route.ts`는 **2026-03-16 이후 변경 없음**(5/19 15:35의 cdcab38c1은 이번 건이 발생한 15:57보다 뒤이고 운영 반영 전)
- `use-ats-integration.hook.ts`는 5/12 ATS3 추가뿐이며 ats2 경로는 유지

### 8.4 NextAuth route의 `f22cf4d67` 상세

`release/20260518`에서 「ats2 token 전달 경로」를 건드린 유일한 commit:

```diff
// src/app/api/auth/[...nextauth]/route.ts line 249-256
-            company_code: payload.companyCode,
-            job_id: payload.jobId,
-            job_code: payload.jobCode,
+            company_code: payload.companyCode ?? undefined,
+            job_id: payload.jobId ?? undefined,
+            job_code: payload.jobCode ?? undefined,
             loginlessProviderAccountId: payload.providerAccountId,
             ats_id: payload.atsId ?? undefined,
             ats_integration: payload.atsIntegration ?? undefined,
```

- `ats_id` / `ats_integration` 줄은 변경되지 않았다(이미 `?? undefined`). **ats2 경로의 `token.atsIntegration` / `token.atsId` 쓰기 로직 자체는 바뀌지 않았다**.
- 타입 완화(`string` → `string \| null`)도 SessionTokenPayload뿐이며, `signIn` callback 내부의 로직 동작은 같다.
- 후보 1·2가 DB에서 기각된 사실(`interview_sessions.ats_integration='ats2'` · `ats_id` non-null)과도 정합한다: NextAuth → AI-Backend → `interview_sessions` 쓰기는 company4 전체 27건에서 정상 동작.

즉 **NextAuth route 변경은 ats2 연동을 깨뜨리는 작용이 없다**.

### 8.5 「이 리포지토리 안에 원인이 되는 코드 변경이 보이지 않는다」는 사실

§8.1~§8.4의 확인 결과:

- **`ats_sync_status` 쓰기 로직(`Ats2WebhookService`) 자체는 변경 없음**(2026-02-15 이후 불변)
- **`Ats2WebhookService`를 호출하는 frontend 경로(`company4/result.tsx` handleSubmit → `sendInterviewSummaryResult` → `/api/ats/ats2/webhook`)도 변경 없음**
- **`temporary_ats_sessions` → token → session → AI-Backend → `interview_sessions.ats_integration` 쓰기 경로도 §7.7의 DB 결과상 정상 동작(후보 1·2 기각)**

이 리포지토리의 코드 차분 중 ats2 연동 경로를 직접 깨뜨리는 변경은 **존재하지 않는다**.

다만 다음 가능성은 남는다:

A. **Python Backend(`app1-ai-backend`) 쪽 변경**으로 `interview_sessions.ats_integration` / `ats_id`를 쓰는 타이밍이나 방법이 바뀌었다(예: dialogue API 요청 시 전달되는 `atsIntegration/atsId`를 다른 컬럼에 쓰게 되었다, 쓰기를 중단했다 등). 다만 §7.7에서 session 쪽은 정상적으로 기록되어 있으므로 이는 기각된다.

B. **ats2 쪽에서 `/tenant0/applicant/app0/app0ai-complete` 엔드포인트가 변경되어 200 이외를 반환하고 있다**. 하지만 이 경우 `Ats2WebhookService.sendInterviewCompletedWebhook`은 `'failed'`를 기록하고 `console.error`로 로그를 남겨야 한다. Phase 2에서 `api` Cloud Run의 ats2/webhook 키워드 필터 결과 0건 → 기각 쪽.

C. **애초에 frontend에서 `/api/ats/ats2/webhook`이 호출되지 않았다**(또는 호출됐지만 Phase 2의 로그 수집 필터에서 빠졌다). Phase 2의 필터는 URL에 sessionId/userId/jobId/job_code/company_code가 포함된 것으로 좁혔기 때문에 **`/api/ats/ats2/webhook`의 POST는 경로에 ID가 없어 걸리지 않는다**. 즉 **「webhook이 호출되지 않았다」는 것은 Phase 2에서는 단정하지 못했다**.

D. **운영 환경 변수**(`NEXT_PUBLIC_FRONTEND_BASE_URL`, `ATS2_*` 계열) 변경으로 `Ats2WebhookService` 5단계가 early return하고 있다. `console.warn + return false`로 frontend에는 `success: false`가 반환되지만, `company4/result.tsx` line 198의 `sendInterviewSummaryResult` 반환값은 확인하지 않으므로 UI는 제출 완료 표시 그대로가 된다(result.tsx를 실제 코드로 확인해야 함).

E. **Python Backend 버전 업으로 `interview_reports` 기존 레코드(`report_id=12754`)의 생성 타이밍이 바뀌어, frontend의 `submission-state` POST 시 create가 무효화되고 report가 web 쪽에서는 「보이지 않는」 상태가 되었다**. 가능성은 낮지만, 로그에 「Interview report already exists for session_id... using existing report with ID: 12754」가 찍힌 사실로 보아 Python이 먼저 만들었을 가능성이 높다.

### 8.6 필요한 추가 조사

「망가뜨린 변경을 이 리포지토리 안에서 특정한다」는 Phase 3의 당초 목표는 **현시점에서는 달성 불가**. 차분 분석만으로는 후보 C·D·E로 좁힐 수 없다. 원인 확정에는 다음 중 하나가 필요하다:

1. **추가 로그 수집(log-collector 재위임)**: web Cloud Run 로그를 5/19 16:06:00~16:07:30 구간에서 `/api/ats/ats2/webhook` URL 경로로 다시 수집해 POST가 왔는지 확인한다. **아울러** 5/13 08:14 전후와 5/18 09:11 전후의 같은 경로 로그를 수집해 동작 차이를 본다(성공 시기와 실패 시기에 frontend에서 보내는 POST 자체에 차이가 있는지)
2. **추가 로그 수집(log-collector 재위임)**: api Cloud Run 로그를 `severity>=DEBUG`로 다시 수집해 `console.debug`의 early return 로그(`Session ${sessionId} is not using ats2 ATS integration` / `No client_entry_id found for session`)를 직접 찾아낸다
3. **코드 독해(이번 세션에서 계속)**: `company4/result.tsx`의 `handleSubmit` line 198 주변의 반환값 처리와 `sendInterviewSummaryResult`의 반환값 처리를 실제 코드로 확인해 후보 D(webhook 실패 시 조용히 삼켜 버리는 경로)의 유무를 확정한다
4. **`app1-ai-backend` 리포지토리 조사**: Python Backend 쪽의 릴리스 타이밍·변경 내용을 확인. 같은 시기의 릴리스에서 `feedback_report/generate` 경로가 `interview_reports`를 먼저 만들게 되었을 가능성을 점검

### 8.6.bis 3단계의 실제 코드 독해 결과

`company4/result.tsx` line 36-219 · `use-ats-integration.hook.ts` 전체를 독해했다. 발견:

**치명적인 fail-silent 설계(기존·이번 건의 원인은 아니지만 향후 재발 시 감지 불가)**:

- `company4/result.tsx` line 198 `await sendInterviewSummaryResult(selectedSessionId, true, company)`는 **반환값(`Promise<boolean>`)을 버린다**
- `sendInterviewSummaryResult` 내부의 `try/catch`(hook line 55-59)는 webhook 실패 시 `setWebhookError(errorMessage); return false`를 하지만 **throw하지 않으므로** 호출하는 쪽의 try/catch로는 전파되지 않는다
- 즉 **ats2 webhook이 실패해도 company4/result.tsx의 try 블록은 끝까지 실행되고 「리포트를 제출했습니다」 토스트가 뜬다**

**`atsType` 취득 경로의 동작**:

- `useAtsIntegration(sessionId)`(hook line 9-36)에서 `useEffect` 안의 `fetch('/api/interview-sessions/${sessionId}')` → `setAtsType(data.atsIntegration || null)`
- 취득에 실패하면 `console.debug`를 출력하고 `atsType`은 초기값 `null` 그대로
- `sendInterviewSummaryResult` 안(hook line 46-54)에서 `getWebhookEndpoint(null)` = `null`인 경우 **`/api/ats/ats1/webhook`으로 fallback**해서 webhook을 호출한다
- 이 fallback 대상인 ats1 webhook에서는 ats2용 `ats_sync_status` 쓰기가 일어나지 않는다

**확인할 수 없는 것(이 리포지토리의 코드 변경만으로는 특정 불가)**:

- `atsType` 취득이 5/18 이후 「null이 되기 쉬워지는」 변경은 이 리포지토리에 **존재하지 않는다**(interview-sessions API도 use-ats-integration.hook도 3월 이후 변경 없음)
- fail-silent 설계 자체는 2026-02-15부터 존재했으며, 5/13까지 동작했던 사실과 모순되지 않는다(fail-silent는 「실패를 숨길」 뿐이고 성공 시에는 정상적으로 webhook을 호출한다)

### 8.7 잠정 결론

### 8.7.bis 잠정 결론

**이 리포지토리에서 「5/13~5/18 사이에 투입된 변경 중 ats2 webhook 연동의 기능을 멈춘 코드」는 발견되지 않았다**. `release/20260518`(5/18 08:13 운영 반영)은 시간적 상관은 강하지만, 포함된 commit의 diff(Service2 loginless 계열·ATS3 ATS 추가·NextAuth 타입 완화·스키마에 EntryMovieStorage 추가 등)는 어느 것도 ats2 경로를 깨뜨릴 성질이 없다. `src/services/ats/ats2/` · `src/app/api/ats/ats2/` · `src/app/(ats)/ats2/route.ts`는 2026-02-15 이후, `submission-state` route는 2026-03-16 이후, `use-ats-integration.hook.ts`는 2026-05-12의 ATS3 추가(ats2 분기 유지) 이후, 모두 ats2 경로에 파괴적 변경이 없다.

후보 C(webhook이 호출되지 않았거나, 호출됐어도 Phase 2 필터에서 빠짐) / D(환경 변수) / E(report 생성 순서 변화) 중 하나가 원인으로 남는다. **Phase 3의 후속으로 위 §8.6 중 하나를 실시하지 않으면 근본 원인을 최종 확정할 수 없다**.

### 8.8 권장하는 다음 단계

1. **최우선**: log-collector에 재위임해 §8.6의 1단계와 2단계를 실시
   - 쿼리안 1: `httpRequest.requestUrl=~"/api/ats/ats2/webhook"`으로 web Cloud Run 로그를 5/13·5/18·5/19의 같은 시각 범위에서 비교
   - 쿼리안 2: `severity>=DEBUG AND (textPayload=~"not using ats2 ATS integration" OR textPayload=~"No client_entry_id found for session")`로 api Cloud Run 로그를 5/19 16:00-16:10에서 수집
2. **병행**: `company4/result.tsx`의 `handleSubmit` 주변 코드를 실제 코드로 읽고 `sendInterviewSummaryResult`의 반환값 처리를 확인
3. 1·2단계 결과에 따라 원인 확정 → 수정 방침 수립 → fix-implementer에게 인계
4. 만약 `app1-ai-backend` 쪽에 원인이 있다는 신호가 나오면 bug-analyst를 `app1-ai-backend` 리포지토리 조사에 재위임

**현시점에서는 수정 방침을 확정할 수 없다**. log-planter(기존 코드에 로그를 심고 재현을 기다리는 방식)가 아니라 **기존 로그의 추가 쿼리 수집**으로 결론을 낼 수 있다고 판정한다.

---

## 9. Phase 2 누락분 재수집(log-collector 재위임)

### 9.1 수집 목적

§8.6의 1단계(후보 C: `/api/ats/ats2/webhook` route 자체가 호출되지 않았는지)를 검증할 로그를 수집한다. Phase 2의 필터는 URL에 session_id 등이 포함된 것으로 좁혔기 때문에, 경로에 ID가 없는 `/api/ats/ats2/webhook` POST가 걸리지 않았을 가능성을 배제하기 위한 재수집.

### 9.2 사용한 쿼리

```bash
# 쿼리 1: 5/19 실패 쪽
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-05-19T15:55:00+09:00" "2026-05-19T16:15:00+09:00" \
  'httpRequest.requestUrl=~"/api/ats/ats2/webhook"'

# 쿼리 2: 5/13 가장 최근 성공 쪽
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-05-13T08:10:00+09:00" "2026-05-13T08:25:00+09:00" \
  'httpRequest.requestUrl=~"/api/ats/ats2/webhook"'

# 쿼리 3: 5/18 릴리스 직후 첫 실패
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-05-18T09:05:00+09:00" "2026-05-18T09:55:00+09:00" \
  'httpRequest.requestUrl=~"/api/ats/ats2/webhook"'

# 쿼리 4: 5/11~5/13 넓은 범위(쿼리 2가 0건이어서 확장)
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-05-11T00:00:00+09:00" "2026-05-13T23:59:59+09:00" \
  'httpRequest.requestUrl=~"/api/ats/ats2/webhook"'

# 쿼리 5: 5/19 ats1 fallback 경로
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-05-19T15:55:00+09:00" "2026-05-19T16:15:00+09:00" \
  'httpRequest.requestUrl=~"/api/ats/ats1/webhook"'

# 쿼리 6(추가·전체 /api/ats/ 경로 동작을 나란히 확인):
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-05-18T09:05:00+09:00" "2026-05-19T16:15:00+09:00" \
  'httpRequest.requestUrl=~"/api/ats/"'
```

### 9.3 원본 로그 파일

| 경로 | 건수 | 비고 |
|---|---|---|
| `20260522112709_app2-entry-prod_web.json` | **0** | 쿼리 1: 5/19 실패 시의 `/api/ats/ats2/webhook` |
| `20260522112725_app2-entry-prod_web.json` | **0** | 쿼리 2: 5/13 핀포인트 시각의 `/api/ats/ats2/webhook` |
| `20260522112742_app2-entry-prod_web.json` | **0** | 쿼리 3: 5/18 09:05~09:55의 `/api/ats/ats2/webhook` |
| `20260522112753_app2-entry-prod_web.json` | **2** | 쿼리 4: 5/11~5/13 범위 확장의 `/api/ats/ats2/webhook` |
| `20260522112822_app2-entry-prod_web.json` | **0** | 쿼리 5: 5/19 실패 시의 `/api/ats/ats1/webhook`(fallback) |
| `20260522112835_app2-entry-prod_web.json` | **32** | 쿼리 6: 5/18~5/19의 전체 `/api/ats/` 경로(나란히 확인) |

### 9.4 성공 시기의 `/api/ats/ats2/webhook` 도달(쿼리 4 발췌)

쿼리 4에서 걸린 2건(범위: 5/11~5/13):

| 시각 (UTC) | 메서드 | 상태 | URL |
|---|---|---|---|
| 2026-05-11T08:10:08.375Z | POST | **200** | https://app.entry-interview.app0.example/api/ats/ats2/webhook |
| 2026-05-13T08:16:07.155Z | POST | **200** | https://app.entry-interview.app0.example/api/ats/ats2/webhook |

**§7.7 쿼리 D와의 대조**:

| 시각 (UTC) | 쿼리 D의 `ats_synced_at` | webhook POST 도달 시각 (UTC) | 차이 |
|---|---|---|---|
| 5/11 | `2026-05-11T08:10:08.573Z` | `2026-05-11T08:10:08.375Z` | **+198ms 후에 DB 기록** |
| 5/13 | `2026-05-13T08:16:07.415Z` | `2026-05-13T08:16:07.155Z` | **+260ms 후에 DB 기록** |

→ webhook POST 200 수신 → `Ats2WebhookService`가 `interview_reports.ats_synced_at`에 기록, 이라는 시퀀스로 완전히 정합한다.

### 9.5 실패 시기의 `/api/ats/` 전체 경로 동작(쿼리 6 발췌)

5/18 09:05 ~ 5/19 16:15의 `/api/ats/` 전체 접근 32건의 내역:

| 횟수 | 메서드 | 상태 | 경로 |
|---|---|---|---|
| 10 | POST | 200 | `/api/ats/ats1/webhook` |
| 10 | POST | 200 | `/api/ats/ats1/pdf-upload` |
| 8 | POST | 200 | `/api/ats/ats1/loginless/session` |
| 4 | POST | 401 | `/api/ats/ats1/loginless/session` |
| **0** | — | — | **`/api/ats/ats2/webhook`** |
| **0** | — | — | **`/api/ats/ats2/*` (임의)** |
| **0** | — | — | **`/api/ats/ats3/*` (임의)** |

company4의 실패한 submitted 7건(5/18 09:11, 09:20, 09:31, 09:38, 09:50, 12:26, 13:18 중 하나 — 직접적인 DB 시각과의 완전 대조는 확인 필요) 전후로 **ats2 webhook도 ats1 webhook도 ats3 webhook도 호출되지 않았다**. ats1 webhook 10건은 다른 기업(ats1 고객)의 접근으로 추정된다(company4는 company 테이블상 ats2 설정).

### 9.6 확정 사실(성공 시기와 실패 시기의 경로 차이)

| 관점 | 성공 시기(5/11, 5/13까지) | 실패 시기(5/18 09:11 이후) |
|---|---|---|
| 수동 제출 조작(PUT submission-state) | 예상대로 실행 | 예상대로 실행(§3.4 타임라인에서 5/19 16:06:34 PUT 200 확인 완료) |
| `interview_reports.report_submission_state` | `submitted` 기록 완료 | `submitted` 기록 완료(§7.7 쿼리 B) |
| **`POST /api/ats/ats2/webhook` 도달**  | **있음(5/11 08:10:08, 5/13 08:16:07)** | **없음(5/18 09:05~5/19 16:15 전 범위에서 0건)** |
| **`POST /api/ats/ats1/webhook` fallback 도달** | (대상 아님) | **없음(company4 관련 시각에 0건)** |
| `interview_reports.ats_sync_status` | `success` 기록 | 비어 있음(webhook이 호출되지 않아 `Ats2WebhookService`의 DB 쓰기가 실행되지 않음) |
| `interview_reports.ats_synced_at` | webhook POST의 +200~300ms 후 | 비어 있음 |

**경로의 분기점**: PUT submission-state는 두 시기 모두 실행되었지만, 그 **직후에 이어져야 할 `POST /api/ats/ats2/webhook`이 실패 시기에는 한 번도 실행되지 않았다**. frontend 쪽에서 webhook 호출 이전 단계의 무언가가 바뀌었다.

### 9.7 §8.6 후보와의 대조(사실만·원인 분석은 별도 단계)

- **후보 C(`/api/ats/ats2/webhook` route 자체가 호출되지 않았다)**: **뒷받침 확보**. 5/18 09:05~5/19 16:15의 web Cloud Run 로그에 `/api/ats/ats2/webhook`으로의 POST는 0건.
- **후보 C 파생(ats1 fallback으로 흘렀다)**: **기각**. 5/19 15:55~16:15의 `/api/ats/ats1/webhook`도 0건.
- 후보 D(환경 변수로 인한 `Ats2WebhookService` 내부 early return): 이번 쿼리들은 webhook route 도달 자체를 보므로, route가 호출되지 않은 이상 `Ats2WebhookService` 내부 동작까지는 가지 않았다. 후보 D는 무관(route 도달 이후의 이야기이므로).
- 후보 E(report 생성 순서 변화): 이번 쿼리들과는 독립적. 이번 수집으로는 뒷받침도 기각도 할 수 없다.

### 9.8 미확정 사항(다음 Phase 3에서 밝혀야 할 점)

- frontend 쪽 어디에서 `POST /api/ats/ats2/webhook`이 실행되지 않게 되었는가
  - `company4/result.tsx`의 `handleSubmit` 안 `sendInterviewSummaryResult` 호출 자체에 도달하지 못했을 가능성
  - 도달은 했지만 `useAtsIntegration` hook의 `atsType`이 예상 밖의 값(예: `null`이 아니라 특수한 값)이 되어, `getWebhookEndpoint`가 `null`을 반환하고 webhook 호출이 건너뛰어졌을 가능성
  - `fetchWithCsrf`의 CSRF token 취득 실패로 전송 전에 에러(브라우저 콘솔 쪽에 남는 로그·예외를 확인해야 함)
- 어디서부터 경로가 갈라졌는가 — 위 중 어느 것인지는 frontend의 요청 흔적(브라우저 쪽에서 실행된 fetch의 모습)을 보완할 다른 소스가 필요하다. Cloud Run web 로그에는 당연히 「호출되지 않은 요청」은 남지 않는다.

---

## 10. 근본 원인 확정(PR #4025 발견)

### 10.1 결정적 발견: PR #4025 `fix/restore-company4-interview-end-url`

`git log --first-parent main --since='2026-05-18' --until='2026-05-19'`로 5/19 08:59에 머지된 **PR #4025**를 발견:

```
commit f17da7ca8709
Author: Dev2 <user1@example.com>
Date:   Tue May 19 08:56:59 2026 +0900

    fix: restore company4 API 연동 테스트 interviewEndUrl

    Admin panel bug overwrote interviewEndUrl with null on the
    company4-a89757fd... job entry. Restore the original value
    /interview-results/custom/company4 so the custom completion screen
    is reachable after the interview.

 prisma/seeds/production/data/jobs.json | 2 +-
```

**차분**:

```diff
- "interviewEndUrl": null,
+ "interviewEndUrl": "/interview-results/custom/company4",
```

**대상 job_code = `company4-fd1238d8-addf-4346-a17f-482beedf4eff`** ← **이번 CMP4 담당자C의 세션이 사용한 job과 완전히 일치**.

### 10.2 commit message로 확정되는 사실

- **관리 화면(Admin panel)의 버그로 `company4-a89757fd-...`의 `interviewEndUrl`이 `null`로 덮어써졌다**
- 그 결과 면접 종료 후의 커스텀 결과 화면 `/interview-results/custom/company4`(= `company4/result.tsx`)에 도달할 수 없게 되었다
- PR #4025는 jobs.json(seed) 쪽에서 값을 복원했지만, 이것만으로는 운영 DB에 즉시 반영되지 않는다(운영 DB는 별도로 운영 반영이 필요)

### 10.3 `interviewEndUrl`이 null이면 무슨 일이 일어나는가(`useInterviewEndUrl` hook)

`src/hooks/use-interview-end-url.ts:66-93`의 `determineInterviewEndUrl` 우선순위:

```
Priority 1: 쿼리 파라미터(jobConfig.allowQueryOverride가 true인 경우만)
Priority 2: jobConfig.interviewEndUrl(DB의 job 설정)
Priority 3: defaultUrl = process.env.NEXT_PUBLIC_INTERVIEW_END_URL || '/interview/result'
```

`company4-a89757fd-...`는 `allowQueryOverride: false` + `interviewEndUrl: null`이었기 때문에 **Priority 3의 기본값 `/interview/result`로 fallback**한다.

### 10.4 §3.4 타임라인과의 대조(결정적 뒷받침)

CMP4 담당자C의 타임라인(§3.4 발췌)에서:

| 시각 | 경로 | 의미 |
|---|---|---|
| 16:04:30.015 | **`GET /interview/result/413f016e-...?company_code=company4&...`** | **기본 URL(표준 화면)로 리다이렉트되었다** |
| 16:04:30~16:05:13 | `GET /api/feedback/.../report-status`를 약 25회 polling | 표준 result 화면의 처리 |
| 16:05:41.326 | `GET /feedback-history?company_code=company4&job_code=...` | 표준 피드백 이력 화면(company4 커스텀이 아님) |
| 16:06:34.086 | **`PUT /api/jobs/.../submission-state`** | **표준 화면의 제출 버튼이 눌렸다** |
| 16:06:34.157 | `GET /api/feedback-reports/users/.../jobs/...` | 표준 화면의 후속 처리 |

**`/interview-results/custom/company4` 경로에 대한 접근은 한 번도 없다**. 이는 `company4/result.tsx` 커스텀 화면이 표시되지 않았다는 뜻이다. **§10.1-10.3의 발견과 완전히 정합**.

### 10.5 완전한 인과 사슬(사실에서 도출)

```
관리 화면(Admin panel)의 버그로 company4-a89757fd...의 interview_end_url이 NULL로 덮어써짐
  ↓
2026-05-18 이후 company4-a89757fd... job의 면접 종료 후 리다이렉트 대상이
  /interview-results/custom/company4 → /interview/result/[sessionId]로 변화
  ↓
사용자는 표준 result 화면(/interview/result/[sessionId] / /feedback-history / /feedback-report/[sessionId])에서 조작
  ↓
표준 화면의 handleSubmit은 useAtsIntegration을 거치지 않음
  ↓
PUT /api/jobs/.../submission-state는 호출됨
  → interview_reports.report_submission_state = 'submitted'는 기록됨
  → app0상에서는 「제출 완료」 표시 ✅
  ↓
POST /api/ats/ats2/webhook은 호출되지 않음
  → Ats2WebhookService.sendInterviewCompletedWebhook이 실행되지 않음
  → interview_reports.ats_sync_status는 빈 채로 남음 ❌
  → ats2 외부 webhook 전송되지 않음 ❌
  → ats2 쪽에 이력이 반환되지 않음(이번 증상)
```

### 10.6 남은 미확정 사항

- **이번 건 발생 시각(2026-05-19 16:06)에 운영 DB의 `company4-a89757fd-...`의 `interview_end_url`이 null이었는가**(PR #4025 머지는 08:59지만, seed → 운영 DB 반영의 운영 타이밍은 확인 필요)
- **다른 company4 계열 job·다른 기업의 job에서 같은 버그가 발생하지 않았는가**(관리 화면의 같은 버그가 다른 job도 null로 만들지 않았는가)
- **관리 화면의 어떤 조작으로 `interview_end_url`이 null로 덮어써졌는가**(관리 화면 쪽 조사·재발 방지)
- 5/13 → 5/18 09:11 경계보다 앞선 `submitted` 실패도 이 원인인가(쿼리 D에서 5/13 이전의 모든 성공 건에 `ats_synced_at`이 채워져 있던 사실로 보아 그 이전은 문제없음)

### 10.7 수정 방침 후보

사실에서 도출되는 수정 방침:

1. **임시 대응**(최우선·즉시):
   - 운영 DB의 `jobs.interview_end_url`을 확인해 null이 된 레코드를 올바른 값으로 수정
   - CMP4 담당자C의 기존 report (12754)의 ats2 연동을 수동 재실행(운영 대응)

2. **재발 방지**(관리 화면 쪽):
   - 관리 화면에서 `interview_end_url`이 null로 덮어써지지 않도록 validation 강화
   - 이 리포지토리가 아니라 관리 화면 리포지토리(별도 리포지토리일 가능성)의 수정

3. **구조적 수정**(프런트엔드 쪽, 견고화):
   - **`/interview/result/[sessionId]` 표준 화면에서도 ats_integration이 설정된 기업이면 webhook을 호출한다**
   - 또는 `company4/result.tsx`의 fail-silent 설계(§8.6.bis) 수정: `await sendInterviewSummaryResult(...)`의 반환값(boolean)을 확인해 에러를 토스트로 알린다
   - 이렇게 하면 `interview_end_url` 설정 실수가 있어도 webhook 경로가 빠지지 않는다

### 10.8 다음 액션

사용자 리뷰 ②를 다시 실시해 다음 방침을 확인한다:

- **운영 DB의 `interview_end_url` 현재값 확인**(운영 대응의 전제)
- **관리 화면 리포지토리 쪽 수정 의뢰의 필요성**
- **이 리포지토리에 구조적 수정을 넣을지 여부**(fail-silent 수정·표준 화면의 webhook 호출 추가)

수정 범위가 이 리포지토리만으로 완결되지 않을 가능성이 있으므로, 수정 대상 확정이 먼저.

---

## 11. 발생 시각 특정과 복구 시각(운영 덤프 이력 + 시각 정정)

### 11.1 발생 시각: 2026-05-18 18:00~18:11 JST(hourly 운영 덤프로 확정)

운영 DB의 마스터는 `scripts/batch/hourly/dump-master-data.ts`가 hourly로 `prisma/seeds/production/data/jobs.json`에 덤프하고, `chore: sync master data from production database` 커밋으로 PR을 거쳐 main에 반영된다. dump는 파일 전체를 운영 DB 값으로 덮어쓰므로, **이 sync commit의 파일 내용 = 덤프 시각의 운영 DB 실제 값**.

company4-a89757fd의 `interviewEndUrl`을 hourly 덤프로 추적(PR [#4005](https://github.com/company1/app1-frontend/pull/4005) `chore/sync-master-data-production`, merged 2026-05-18T23:42:14Z):

| 운영 덤프 시각 (JST) | commit | interview_end_url |
|---|---|---|
| 5/18 17:00 | `04276b1ff` | `/interview-results/custom/company4` ✅ |
| 5/18 18:00 | `69f8410c2` | `/interview-results/custom/company4` ✅ |
| **5/18 19:00** | `8b3fa48f2` | **null** ❌(부모 18:00의 URL → null 변화를 diff로 확인) |

- 5/18 18:00 덤프는 정상값, 5/18 19:00 덤프에서 null.
- 첫 번째 ats2 연동 실패 submitted는 **5/18 18:11 JST**(§11.2의 시각 정정에 따름).
- ∴ **`interview_end_url`이 null로 덮어써진 것은 2026-05-18 18:00~18:11 JST**(관리 화면 버그에 의함. PR #4025의 commit message와도 정합).

### 11.2 ⚠️ §7.8 / §8.2의 시각에 오류 — query D의 created_at은 UTC

§7.7 쿼리 D의 `created_at`을 §7.8 / §8.2에서는 **JST로 취급**했지만 실제로는 **UTC**다. 인시던트 session `413f016e`의 query D 값 `2026-05-19 06:57`이 로그상 면접 시작 `15:57 JST`(= `06:57Z`)와 일치하는 것으로 확정. 모두 +9h 어긋나 있다.

| 해당 부분의 기재(UTC 그대로 잘못 표기) | 올바른 JST |
|---|---|
| 「5/13 08:14 마지막 성공」 | **5/13 17:14 JST** |
| 「5/18 09:11 첫 실패」 | **5/18 18:11 JST** |

이 정정으로 운영 덤프의 전이(5/18 18:00→19:00에 null화)와 첫 실패(5/18 18:11)가 완전히 정합한다. §8.2의 「release/20260518 운영 반영 약 58분 후」라는 상관은 시각을 잘못 본 데서 비롯됐고, **진짜 방아쇠는 관리 화면에서의 `interview_end_url` null 덮어쓰기**다(§10의 결론을 보강한다).

### 11.3 복구 시각은 이 덤프 이력만으로는 단정 불가

5/19~5/20의 덤프 값은 null↔URL로 **진동**하며, 안정적으로 URL로 돌아온 것은 **5/20 09:01 JST 이후**(5/20·5/21·5/25·5/26의 덤프는 모두 URL).

| 시각 (JST) | interview_end_url |
|---|---|
| 5/19 09:00 | null |
| 5/19 12:00 | URL ← 진동 |
| 5/19 16:00 | null ← 진동(incident 15:57은 null 상태와 정합) |
| 5/19 17:00 | null |
| 5/20 08:00 | null |
| 5/20 09:01~5/26 | URL(안정) |

진동의 이유(추정): sync 브랜치가 main(5/19 08:56의 seed 수정 PR #4025로 URL 반영)을 가져오면서 운영을 다시 덤프하기 때문에, 「seed의 URL」과 「운영의 실제 값(null)」이 번갈아 기록되었다. **∴ 덤프 이력은 복구 시각의 신뢰할 수 있는 소스가 아니다**.

또한 live 운영 DB를 직접 조회하면 해당 job의 `updated_at = 2026-05-27T00:40:56Z`(= 5/27 09:40 JST)이지만, `updated_at`은 **어떤 컬럼이 바뀌어도 갱신되는 행 단위 값**이므로 「`interview_end_url` 자체가 5/27에 복구되었다」는 증거는 되지 않는다.

### 11.4 복구 시각을 확정하려면(다음 액션)

`interview_end_url`의 **컬럼 단위 변경 이력**(타임스탬프 포함)이 필요하다. `live_production_entry_interview`(BigQuery Datastream CDC 레플리카)의 `jobs` 테이블을 job id `9fbb7d40-b14b-4470-a6d2-4a4ebcf46bf7`로 조회하면 null화 시각과 복구 시각을 유일하게 확정할 수 있을 것으로 보인다. CDC의 메타 컬럼 구성을 확인한 뒤 확정 쿼리를 작성한다.

### 11.5 현시점의 확정 사항 정리

| 항목 | 결론 | 확실도 |
|---|---|---|
| 근본 원인 | 관리 화면 버그로 `interview_end_url`이 null화 → 표준 화면으로 fallback → ats2 webhook 미실행 | 확정(§10) |
| 발생 시각 | 2026-05-18 18:00~18:11 JST | 확정(§11.1) |
| 복구 시각 | 5/20 09:01 JST 이후 안정(최종 확정은 CDC 대기) | 잠정(§11.3) |
| 남은 대응 | CMP4 담당자C report 12754의 ats2 이력은 미전송 상태 그대로 → 개별 운영 대응 필요 | 확정 |
