# company4 계열 응시 후 ats2로 이력이 반환되지 않음(2026-05-27 보고)

ATS 사업자로부터, 지원자가 응시해 app0의 지원자 화면·관리 화면 모두 「제출 완료」가 되었는데 ats2 측에 이력이 반환되지 않는다는 재보고를 받았다. 보고일(2026-05-27)에는 별도로 `company4-demo2`(ats2-demo2)의 webhook URL 운영 갱신 작업이 이루어지고 있었고, 본 현상이 2026-05-22 보고(company4 / ats2-demo)의 재발인지, 당일 URL 갱신에 기인한 별개 현상인지는 미확정이다.

- **발견일**: 2026-05-27
- **대상 기업**: company4 계열(`company4`=ats2-demo / `company4-demo2`=ats2-demo2 중 어느 쪽인지는 미확정) / 운영 서비스
- **환경**: production (`app.entry-interview.app0.example`)
- **재현 URL**: 미제시(외부 연동 처리가 대상이므로 특정 URL은 보고에 포함되지 않음)
- **URL 공유일**: 해당 없음
- **발생 일시**: 2026-05-27(시각 미제시. 「조금 전에 응시해 봤는데」라는 기술로 보아 보고와 같은 날로 추정. 정확한 시각은 미확정)
- **대상 사용자**: 지원자 ID(ats2의 `client_entry_id` = `interview_sessions.ats_id`에 상당) = `CMP4000040_20000_0_1_57_0_d403e919ee030808353131d7cf_d403e91906ff070834342e04cf04` / user_id·session_id는 미제시
- **디바이스**: 미제시(응시 단말·브라우저 정보 제시 없음)
- **표시 에러/증상**: app0 측은 지원자 화면·관리 화면 모두 「제출 완료」 표시로 정상 종료. 반면 ats2 측에는 대응하는 이력이 반환되지 않았다.

---

## 1. 문의 내용(원문)

> ATS 사업자가 보낸 내용입니다.
> 조금 전에도 이 부근의 대응을 해서 일단 별 탈 없이 넘어갔는데, 다시 아래 문의를 받았습니다.
>
> 조금 전에 응시해 봤는데 ats2로 반환되지 않았습니다. 확인해 주실 수 있을까요.
> app0의 지원자 화면과 관리 화면에서는 제출 완료로 되어 있습니다
> ·지원자 ID
> CMP4000040_20000_0_1_57_0_d403e919ee030808353131d7cf_d403e91906ff070834342e04cf04

(관련된 기존 제약·합의 사항으로 보고에 덧붙여진 / 이 파일에서 참조해야 할 정보)

- 지원자 ID prefix `CMP4`는 company4 계열을 가리킨다.
- 「조금 전에도 이 부근의 대응을 해서 일단 별 탈 없이 넘어갔다」가 가리키는 대응의 후보로, 오늘 2026-05-27에 `company4-demo2`(ats2-demo2)의 `companies.ats_webhook_url`을 `https://stg103.company4.example/tenant1/applicant/app0/app0ai-complete`로 운영 DB에서 갱신한 작업 기록([`docs/work/plan/2026/20260527-ats2-demo2-webhook-url-production-update.md`](docs/work/plan/2026/20260527-ats2-demo2-webhook-url-production-update.md))이 있다.
- 본 현상과 흡사한 과거 조사로 [`docs/work/bug/2026/20260522-company4-ats2-manual-submission-no-history.md`](docs/work/bug/2026/20260522-company4-ats2-manual-submission-no-history.md)가 있다(기업 `company4`=ats2-demo / 지원자 CMP4 담당자C). 해당 조사에서는 ats2 연동의 발화 조건·코드 경로·DB 쿼리·근본 원인이 §5~§7에서 확정 완료.

---

## 2. 전제 정리

### 2.1 관계자·시도 결과

| 입장 | 시도 단말·회선 | 결과 |
|---|---|---|
| ATS 사업자(ats2 측·보고 경유) | 미제시 | 응시 → app0의 지원자 화면·관리 화면 모두 「제출 완료」 표시 ✅ / ats2 측에 이력이 반환되지 않음 ❌ |

보고는 ATS 사업자를 거친 「문의를 받았다」는 형식이며, 응시자(지원자 본인)가 누구인지·어떤 단말로 응시했는지는 원문에 포함되지 않는다.

### 2.2 성공/실패의 차이(해당하는 경우)

보고 원문에는 「조금 전에도 이 부근의 대응을 해서 일단 별 탈 없이 넘어갔다」고 되어 있어, 같은 종류의 현상이 직전에 한 번 발생·대응되었다는 점(시계열 차이)이 언급되어 있다. 다만 그 「대응」이 무엇이고 무엇이 성공 케이스였는지의 구체적 내용은 원문에 명시되어 있지 않다. 단말·네트워크·다른 기업과의 비교 차이는 보고에 포함되어 있지 않다.

| | 성공 케이스(「일단 별 탈 없이 넘어간」 직전 대응·상세 불명) | 실패 케이스(2026-05-27 보고분) |
|---|---|---|
| 대상 기업 | 불명(company4 계열·특정 기업은 미확정) | company4 계열(`company4` / `company4-demo2` 미확정) |
| 흐름 | 불명 | 응시 → 제출 |
| app0 측 | 불명 | 지원자 화면·관리 화면 모두 「제출 완료」 표시 |
| ats2 측 | 이력이 반환됨(「별 탈 없이 넘어감」) | 이력이 반환되지 않음 |
| 시기 | 2026-05-27 보고보다 전(「조금 전」) | 2026-05-27(「조금 전 응시」) |

### 2.3 ats_id 형식 대조(사실만·단정 없음)

보고된 지원자 ID(`ats_id` 상당) 값과, 과거 조사 [`20260522-company4-ats2-manual-submission-no-history.md`](docs/work/bug/2026/20260522-company4-ats2-manual-submission-no-history.md) §7.7 쿼리 A에 기록된 DB 실제 값을 나란히 놓는다. **어느 기업(`company4` / `company4-demo2`)에 대응하는지는 이 페이즈에서 단정하지 않고, Phase 2의 DB 조회로 확정한다.**

| 출처 | ats_id |
|---|---|
| 이번 보고(2026-05-27) | `CMP4000040_20000_0_1_57_0_d403e919ee030808353131d7cf_d403e91906ff070834342e04cf04` |
| 지난번 §7.7 세션 `bcef8312-...`(user=CMP4 담당자C, 2026-05-21) | `CMP4600059_20000_0_1_57_0_d403e919eefd0808353028d7cf_...`(끝부분 이후는 지난번 파일에서 생략) |
| 지난번 §7.7 세션 `413f016e-...` / `f0509039-...`(user=CMP4 담당자C, 2026-05-19) | `20000_0_0_13_0_d403e919ee03080835342cd7cf_...`(`CMP4` 프리픽스 없음) |

관측할 수 있는 사실(해석·원인 분석이 아님):

- 이번 `CMP4000040_20000_0_1_57_0_...`은 지난번 `bcef8312` 세션 값 `CMP4600059_20000_0_1_57_0_...`과 **`_20000_0_1_57_0_` 중간 세그먼트 구조가 일치**하며, `CMP4` 직후의 숫자(`000040` vs `600059`)가 다르다.
- 지난번 `413f016e` / `f0509039` 세션 값은 `CMP4` 프리픽스가 없고 중간 세그먼트도 `20000_0_0_13_0_`으로, 이번 값과는 구조가 다르다.
- 끝의 `d403e919...cf` 계열 토큰은 이번·지난번 모두 존재하지만, 값 자체는 일치하지 않는다.

(지난번 조사 §7.7에서 `company4`(ats2-demo)는 최근 60일 27개 세션 모두 `ats_integration='ats2'` · `ats_id` 비null이었다는 DB 사실이 기록 완료. 이번 지원자 ID가 `company4`와 `company4-demo2` 중 어느 쪽에 연결되는지, 그리고 `interview_sessions` / `interview_reports` / `jobs` / `companies`의 어느 레코드에 해당하는지는 Phase 2에서 확정한다.)

---

## 3. 타임라인(Phase 2: 사실 정리 / log-collector 출력)

> ⚠️ **본 섹션은 사실 기록만**. 가설 수립·원인 분석·코드 독해는 하지 않았다(Phase 3의 영역). 지난번 조사([20260522](docs/work/bug/2026/20260522-company4-ats2-manual-submission-no-history.md))의 근본 원인(관리 화면 버그로 `jobs.interview_end_url`이 null화 → 표준 화면 fallback → ats2 webhook 미발화)이 이번에도 해당하는지는 여기서 단정하지 않고 DB 확인(§3.8)에 맡긴다.

### 3.1 참조한 로그 소스

- **증상 카테고리**: 외부 연동(ats2)의 이력 반환 실패(응시는 정상 완료되고 app0에서 「제출 완료」) → 1차 소스는 Cloud Run의 `web`(지원자 프런트·Next.js API Route) / `api`(Python Backend) / HTTP Load Balancer(LB)
- **취득 카테고리**: `network`(LB) / `web` / `api`
- **환경**: `app2-entry-prod`(project: `app2-entry-interview-prod`)
- **gcloud account**: `dev1@company1.jp`(read 실행만)

### 3.2 사용한 쿼리

```bash
# 1. 오늘 company4 관련 광역 취득(web / network)
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-05-27T00:00:00+09:00" "2026-05-27T18:00:00+09:00" 'httpRequest.requestUrl=~"company4"'
.claude/skills/log-collection/scripts/fetch_logs.sh network app2-entry-prod \
  "2026-05-27T00:00:00+09:00" "2026-05-27T18:00:00+09:00" 'httpRequest.requestUrl=~"company4"'

# 2. ats2 webhook route의 발화 여부(결정적 쿼리)와 /api/ats/ 전체 경로 비교
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-05-27T13:00:00+09:00" "2026-05-27T15:00:00+09:00" 'httpRequest.requestUrl=~"/api/ats/ats2/webhook"'
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-05-27T13:00:00+09:00" "2026-05-27T15:00:00+09:00" 'httpRequest.requestUrl=~"/api/ats/"'

# 3. submission-state(「제출 완료」의 뒷받침)
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-05-27T13:00:00+09:00" "2026-05-27T15:00:00+09:00" 'httpRequest.requestUrl=~"submission-state"'

# 4. 면접 후 이동처(커스텀 결과 화면에 도달했는지)
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-05-27T13:00:00+09:00" "2026-05-27T15:00:00+09:00" 'httpRequest.requestUrl=~"interview-results"'
.claude/skills/log-collection/scripts/fetch_logs.sh network app2-entry-prod \
  "2026-05-27T13:00:00+09:00" "2026-05-27T15:00:00+09:00" 'httpRequest.requestUrl=~"interview-results"'

# 5. api Backend에 ats2 / webhook / ats_id 조각 / session_id의 흔적이 있는지
.claude/skills/log-collection/scripts/fetch_logs.sh api app2-entry-prod \
  "2026-05-27T13:00:00+09:00" "2026-05-27T15:00:00+09:00" \
  '(textPayload=~"43130c6c" OR jsonPayload.message=~"43130c6c" OR textPayload=~"d403e919" OR jsonPayload.message=~"d403e919" OR textPayload=~"CMP4000040" OR jsonPayload.message=~"CMP4000040" OR textPayload=~"ats2" OR jsonPayload.message=~"ats2" OR textPayload=~"webhook" OR jsonPayload.message=~"webhook")'
```

> 주: 처음에 `04:20:00+09:00 ~ 06:00:00+09:00`(= 전날 19:20Z~21:00Z)라는 잘못된 JST 범위로 `/api/ats/` 계열을 조회해 0건이 나왔으나, 실제 이벤트는 04:23Z~05:11Z(= 13:23~14:11 JST)에 존재하므로 `13:00:00+09:00 ~ 15:00:00+09:00`으로 다시 취득해 확정했다. 본 표의 쿼리는 올바른 범위로 정정 완료.

### 3.3 원본 로그 파일(무가공 / `.claude/logs/` 하위·`.gitignore`로 제외 완료)

| 경로 | 건수 | 비고 |
|---|---|---|
| `20260527150556_app2-entry-prod_web.json` | 20 | web / `company4` URL 필터(오늘 00:00~18:00 JST) |
| `20260527150607_app2-entry-prod_network.json` | 48 | LB / `company4` URL 필터(위와 동일) — 응시 흐름 + 관리 화면 접근 |
| `20260527150953_app2-entry-prod_web.json` | **0** | web / `/api/ats/` 전체 경로(13:00~15:00 JST) — **ats2도 ats1도 ats3도 0건** |
| `20260527150957_app2-entry-prod_web.json` | **0** | web / `/api/ats/ats2/webhook`(13:00~15:00 JST) — **발화 없음** |
| `20260527150959_app2-entry-prod_web.json` | 23 | web / `submission-state`(13:00~15:00 JST) — 해당 세션 + 타사 세션 혼재 |
| `20260527163320_app2-entry-prod_web.json` | 9 | web / `interview-results`(13:00~15:00 JST) — **전 건 타사**(company39 / company32 / company3) |
| `20260527163323_app2-entry-prod_network.json` | 9 | LB / `interview-results`(위와 동일) — 위와 동일 |
| `20260527164731_app2-entry-prod_api.json` | 62 | api / session_id·ats_id·ats2·webhook 필터 — **전 건이 session_id `43130c6c`의 feedback report 생성 계열뿐. ats2/webhook/ats_id 히트 0** |

### 3.4 특정된 식별자

| 항목 | 값 | 특정 근거(로그) |
|---|---|---|
| 기업 | **`company4-demo2`**(ats2-demo2) | LB/web의 모든 요청 URL의 `company_code=company4-demo2` |
| job_code | `company4-demo2-ea470f21-fd35-4a5a-aeaa-b222aec011e8` | 위와 동일 |
| job_id | **`197544cf-46e0-4d9d-acc3-bc5a155d4eb9`** | submission-state API 경로 `/api/jobs/e5b968e1-.../sessions/43130c6c-.../...` |
| session_id | **`f679574f-3cca-471c-a765-b4018de1b995`** | `/interview/trial/43130c6c-...` →`/interview/result/43130c6c-...` |
| user_id | **`121b25c9-d1bb-45f5-ac88-202eea56a781`** | api PERFORMANCE 로그 + 관리 화면 `/users/79cc7779-...` |
| report_id | **`14432`**(기존 것 재사용) | api `Interview report already exists ... using existing report with ID: 14432` |
| 응시 단말 | Windows / Chrome 148 / IP `203.0.113.29` | LB의 userAgent / remoteIp(지난번 CMP4 담당자C의 응시 IP와 동일) |

> 보고된 지원자 ID(`ats_id`=`CMP4000040_..._d403e919ee030808353131d7cf_...`)의 문자열 조각(`d403e919` / `CMP4000040`)은 오늘 범위의 web·network 요청 URL에도 api 텍스트 페이로드에도 **전혀 나타나지 않았다**(ats_id는 URL/로그에는 실리지 않고 DB에만 있음). session_id와 ats_id의 DB상 연결은 §3.8 쿼리 A에서 확정한다.

### 3.5 추출 타임라인(본 인시던트 관련 엔트리만)

**추출 기준**:
- `company_code=company4-demo2` / `job_code=company4-demo2-86c2ad01-...` / `job_id=e5b968e1-...` / `session_id=43130c6c-...` / `user_id=79cc7779-...` 중 하나에 일치하는 엔트리
- 시각 범위: 2026-05-27 04:23Z~05:12Z(= 13:23~14:12 JST)
- 제외: 타사 세션(company39 / company32 / company3의 submission-state·interview-results), 관리 화면(company.entry-interview)의 연속된 dashboard 열람 반복(발췌 게재), `company4-demo2-4f562272-...`(다른 job의 관리 화면 열람. 응시 흐름과 무관)

**건수**: 원본 로그 합계 약 160건 → 16건 추출(시각은 JST = UTC+9로 환산)

| 시각 (JST) | 소스 | 이벤트 | 비고 |
|---|---|---|---|
| 13:23:21.938 | LB / web | **POST 303 `/ats2?company_code=company4-demo2&job_code=company4-demo2-86c2ad01-...`** | **ats2 연동의 진입 방향 엔트리**(Windows Chrome 148, IP 203.0.113.29) |
| 13:23:22.040 | LB | GET 200 `/?company_code=company4-demo2&job_code=...` | 엔트리 후 톱 화면으로 이동 |
| 13:23:22 ~ 13:24:20 | LB / web | `/sign-in` → `/verify-email/sent` → `/sign-in` → `/forgot-password` | 로그인 관련(ats2 경유 로그인) |
| 13:25:12.799 | LB / web | GET 200 `/interview-setup/enter-name?company_code=company4-demo2&...` | 셋업 시작 |
| 13:25:15.882 | LB | GET 200 `/api/redis/company4-demo2-...:company4-demo2:interviewSetupUrl` | Redis에서 면접 셋업 URL 취득 |
| 13:25:15 ~ 13:25:28 | LB | `config-check` → `browser-check` → `camera-check` → `select-interviewer` | 셋업 각 단계 |
| 13:25:30.237 | LB | GET 200 `/interview/trial?company_code=company4-demo2&...` | 면접 화면으로 이동 |
| 13:25:31.053 | LB | GET 200 `/interview/trial/check-job-state?...` | job 상태 확인 |
| 13:25:34.531 | LB / web | **GET 200 `/interview/trial/43130c6c-...`** | **면접 시작**(session `43130c6c-...`) |
| 13:35:21.250 | LB / web | **GET 200 `/interview/result/43130c6c-...?company_code=company4-demo2&...`** | **면접 종료 후 리다이렉트처 = 표준 결과 화면**(커스텀 화면이 아님) |
| 13:35:21.253 | web | **POST 200 `/api/jobs/e5b968e1-.../sessions/43130c6c-.../interview-reports/submission-state`** | submission-state의 자동 초기 등록(result 화면 도달과 같은 시각) |
| 13:35:21.518 | api | `[PERFORMANCE] API Starting feedback report generation - user_id: 79cc7779-..., session_id: 43130c6c-...` | feedback report·summary·quality analysis 동시 시작 |
| 13:35:25.969 | api | `Interview report already exists for session_id: 43130c6c-..., using existing report with ID: 14432` | **report_id 14432 재사용** |
| 13:35:53.620 | api | `[PERFORMANCE] API Response time of feedback_report/generate session_id 43130c6c-...: 32.10 seconds` | feedback report 생성 완료(32초) |
| 13:58:04.946 | LB / web | GET 200 `/feedback-history?company_code=company4-demo2&...` | 표준 피드백 이력 화면(company4 커스텀이 아님) |
| **13:58:09.373** | web | **PUT 200 `/api/jobs/e5b968e1-.../sessions/43130c6c-.../interview-reports/submission-state`** | **「제출」 조작에 해당하는 DB 상태 갱신(PUT)** |
| 13:58:09.554 | web | GET 200 `.../submission-state` | 제출 후 상태 확인 |
| 14:01:16.571 | LB / web | GET 200 `/feedback-history?company_code=company4-demo2&...` | 이력 화면 다시 표시 |

### 3.6 로그에서 읽어낼 수 있는 사실(사실 기록만·원인 단정 없음)

1. **기업은 `company4-demo2`(ats2-demo2)로 확정**. 오늘 범위의 응시 흐름 전 요청 URL의 `company_code`가 `company4-demo2`이고, job은 `company4-demo2-ea470f21-fd35-4a5a-aeaa-b222aec011e8`(job_id `197544cf-46e0-4d9d-acc3-bc5a155d4eb9`). `company4`(ats2-demo) 측의 응시 활동은 오늘 범위에는 나타나지 않는다.
2. **ats2 연동의 진입 방향 엔트리(POST `/ats2?company_code=company4-demo2&job_code=...`)는 13:23:21 JST에 발화**했다(303 리다이렉트). 즉 ats2 경유 응시로 시작되었다.
3. **면접 종료 후 리다이렉트처는 표준 결과 화면 `/interview/result/43130c6c-...`**(13:35:21 JST). **커스텀 결과 화면 `/interview-results/custom/company4`(또는 `/interview-results/custom/company4-demo2`)로의 이동은 오늘 범위의 web·LB 로그에 1건도 없다**.
   - 대조: 같은 날 `company3`(다른 기업)은 `/interview-results/custom/company3/[sessionId]`에 정상 도달했으며(13:48·14:51·14:56 JST), 커스텀 결과 화면 도달 로그는 남는 형식이다. company4-demo2에는 그것이 없다.
4. **`POST /api/ats/ats2/webhook`은 발화하지 않았다**(13:00~15:00 JST web 로그에서 0건). `/api/ats/` 하위의 전체 경로(ats1 / ats3 포함)도 0건 → **ats1 fallback으로도 흐르지 않았다**.
5. **`submission-state`는 발화했다**:
   - **POST 200 @ 13:35:21.253**(result 화면 도달과 같은 시각 = 면접 종료에 따른 자동 초기 등록)
   - **PUT 200 @ 13:58:09.373**(「제출」 조작에 해당하는 DB 상태 갱신)
   → app0 측 「제출 완료」 표시의 뒷받침(`interview_reports.report_submission_state` 갱신)은 이 2개 이벤트로 설명할 수 있다. POST/PUT의 의미상 역할 확정은 코드 독해(Phase 3)의 영역.
6. **api Backend(Python)에 ats2 연동의 흔적은 없다**. session_id `43130c6c`로 히트한 62건은 모두 feedback report 생성·interview summary·quality analysis의 PERFORMANCE 로그이며, `ats2` / `webhook` / `ats_id 조각(d403e919)` 히트는 **0건**. report_id는 **14432**를 「기존」 것으로 재사용(기존 것의 유래는 로그에서 알 수 없음).
7. **응시 단말은 Windows / Chrome 148 / IP `203.0.113.29`**. 이 IP는 지난번 조사([20260522](docs/work/bug/2026/20260522-company4-ats2-manual-submission-no-history.md) §3.4)의 CMP4 담당자C 응시 IP와 동일하며, ATS 사업자 측 테스터로 추정된다(단정은 불가).
8. **4xx/5xx 이상은 본 인시던트 관련 ID에서는 관측되지 않는다**(응시 흐름의 LB/web 상태는 모두 2xx/3xx).

### 3.7 시퀀스 다이어그램(응시 세션 43130c6c의 라이프사이클)

```mermaid
sequenceDiagram
    participant U as User (ATS 사업자 테스터)
    participant L as LB / web (Next.js Cloud Run)
    participant A as api (Python Backend)
    participant R as Redis
    participant I as ats2 (외부)

    Note over U,I: 2026-05-27 (JST) / company=company4-demo2
    U->>L: 13:23:21 POST /ats2?company_code=company4-demo2&job_code=...(ats2 진입 방향 엔트리 303)
    U->>L: 13:23~13:24 /sign-in → /verify-email/sent → /forgot-password
    U->>L: 13:25:12 /interview-setup/enter-name ...
    L->>R: 13:25:15 GET interviewSetupUrl
    U->>L: 13:25:34 GET /interview/trial/43130c6c-...(면접 시작)
    Note over U,L: 13:25~13:35 면접 진행(약 10분)
    rect rgb(255,225,225)
      U->>L: 13:35:21 GET /interview/result/43130c6c-... ★ 표준 결과 화면(커스텀 화면이 아님)
    end
    U->>L: 13:35:21 POST .../submission-state(자동 초기 등록)
    L->>A: 13:35:21 feedback_report/generate + summary + quality_analysis
    Note over A: 13:35:25 report_id=14432(기존 것 재사용)
    A-->>L: 13:35:53 feedback_report 완료(32.10s)
    U->>L: 13:58:04 /feedback-history(표준 이력 화면)
    rect rgb(255,235,200)
      U->>L: 13:58:09 PUT .../submission-state(「제출」 조작)
    end
    U->>L: 14:01:16 /feedback-history 다시 표시
    Note over L,I: ※ 취득한 전체 로그 범위에서<br/>POST /api/ats/ats2/webhook은 0건<br/>/interview-results/custom/company4로의 이동도 0건
```

### 3.8 DB 확인이 필요한 사실(사용자 수동 실행용 쿼리)

로그만으로는 session_id ↔ ats_id의 연결, `jobs.interview_end_url`의 현재 값, `interview_reports.ats_sync_status`를 확정할 수 없다(운영 AlloyDB는 Prisma Studio 등으로 사용자가 수동 실행하는 운용). 지난번 §7 형식으로 다음을 제시한다. **「로그로 확정한 것」(§3.6)과 「DB 확인이 필요한 것」(본 절)을 구분해 다룰 것.**

#### 대상 ID(재게재)

| 항목 | 값 |
|---|---|
| company_code | `company4-demo2` |
| job_code | `company4-demo2-ea470f21-fd35-4a5a-aeaa-b222aec011e8` |
| job_id | `197544cf-46e0-4d9d-acc3-bc5a155d4eb9` |
| session_id | `f679574f-3cca-471c-a765-b4018de1b995` |
| user_id | `121b25c9-d1bb-45f5-ac88-202eea56a781` |
| report_id | `14432` |
| 보고 ats_id | `CMP4000040_20000_0_1_57_0_d403e919ee030808353131d7cf_d403e91906ff070834342e04cf04` |

#### 쿼리 A: 해당 세션의 ats_integration / ats_id(보고 ats_id와의 일치 확인)

```sql
SELECT
  id            AS session_id,
  user_id,
  job_id,
  ats_integration,
  ats_id,
  is_finished,
  finish_type,
  session_date,
  created_at
FROM interview_sessions
WHERE id = 'f679574f-3cca-471c-a765-b4018de1b995'
   OR user_id = '121b25c9-d1bb-45f5-ac88-202eea56a781'
ORDER BY session_date DESC;
```

**확인하고 싶은 것**: `ats_integration='ats2'`인지, `ats_id`가 보고 값 `CMP4000040_..._d403e919ee030808353131d7cf_...`와 일치하는지(session 측에 ats2 연동 정보가 실려 있는지).

#### 쿼리 B: ★ 대상 job의 interview_end_url 현재 값(지난번 근본 원인의 재발 판정에 필수)

```sql
SELECT
  id            AS job_id,
  job_code,
  company_code,
  interview_end_url,
  allow_query_override,
  updated_at
FROM jobs
WHERE id = '197544cf-46e0-4d9d-acc3-bc5a155d4eb9'
   OR job_code = 'company4-demo2-ea470f21-fd35-4a5a-aeaa-b222aec011e8';
```

**확인하고 싶은 것**: `interview_end_url`이 `null`(또는 빈 값)인지, `/interview-results/custom/company4` 계열의 올바른 값인지.
- `null` / 빈 값 → 지난번([20260522](docs/work/bug/2026/20260522-company4-ats2-manual-submission-no-history.md) §10)의 근본 원인과 동형(표준 화면으로 fallback → ats2 webhook 미발화)일 가능성. §3.6-3의 「커스텀 화면으로 이동하지 않았다」는 로그 사실과 정합한다.
- 올바른 커스텀 URL이 들어 있음 → 다른 경로의 현상. 지난번과 다른 원인 가설(Phase 3)로.

> 보충: `company4-demo2`의 커스텀 결과 화면 경로가 `/interview-results/custom/company4`인지 `/interview-results/custom/company4-demo2`인지(company 세그먼트의 값)는 운영 seed/DB의 `jobs.interview_end_url` 실제 값으로 확인한다. company3은 `/interview-results/custom/company3/[sessionId]` 형식으로 도달했다.

#### 쿼리 C: 대상 report(14432)의 ats2 동기화 상태

```sql
SELECT
  id                       AS report_id,
  session_id,
  user_id,
  report_submission_state,
  ats_sync_status,
  ats_synced_at,
  generated_at,
  created_at,
  updated_at
FROM interview_reports
WHERE id = 14432
   OR session_id = 'f679574f-3cca-471c-a765-b4018de1b995';
```

**확인하고 싶은 것**: `report_submission_state='submitted'`(PUT 13:58:09의 기록)인지, `ats_sync_status`가 빈 값 / null(ats2 연동이 실행되지 않았다는 뒷받침)인지.

#### 쿼리 D: companies 테이블의 company4-demo2 연동 설정(오늘 webhook URL 갱신 반영 확인)

```sql
SELECT
  code,
  name,
  ats_integration,
  ats_webhook_url,
  updated_at
FROM companies
WHERE code IN ('company4-demo2', 'company4');
```

**확인하고 싶은 것**: `company4-demo2`의 `ats_webhook_url`이 오늘 갱신한 `https://stg103.company4.example/tenant1/applicant/app0/app0ai-complete`([work/20260527](docs/work/plan/2026/20260527-ats2-demo2-webhook-url-production-update.md))로 되어 있는지, `ats_integration='ats2'`인지. webhook이 호출되지 않은(§3.6-4) 이상 URL의 정오는 직접적인 발화 요인이 아니지만, 연동 전제의 정합성 확인용.

#### 쿼리 E: company4-demo2 전체의 충족률(횡단 비교·선택)

```sql
SELECT
  COUNT(*)                                                                 AS total_sessions,
  COUNT(*) FILTER (WHERE s.ats_integration = 'ats2')                       AS with_ats2,
  COUNT(*) FILTER (WHERE s.ats_integration = 'ats2' AND s.ats_id IS NOT NULL) AS with_ats2_and_ats_id,
  COUNT(ir.id) FILTER (WHERE ir.ats_sync_status = 'success')               AS sync_success
FROM interview_sessions s
JOIN jobs j ON j.id = s.job_id
LEFT JOIN interview_reports ir ON ir.session_id = s.id AND ir.deleted = false
WHERE j.company_code = 'company4-demo2'
  AND s.deleted = false
  AND s.created_at >= NOW() - INTERVAL '60 days';
```

**확인하고 싶은 것**: company4-demo2에서 과거에 ats2 연동이 성공(`ats_sync_status='success'`)한 세션이 존재하는지(연동이 한 번이라도 동작했는지).

### 3.9 DB 확인 결과(사용자가 Prisma Studio에서 실행·`.claude/logs/studio_results_20260527_1843*.json`)

#### 쿼리 B: 대상 job의 interview_end_url(★결정적)

| job_id | job_code | company_code | interview_end_url | allow_query_override | updated_at (UTC) |
|---|---|---|---|---|---|
| `e5b968e1-...` | `company4-demo2-86c2ad01-...` | `company4-demo2` | **`""`(빈 문자열)** | `false` | `2026-05-27T02:53:30.697Z`(= 11:53 JST) |

**사실**: `interview_end_url`은 **빈 문자열(`""`)**. job의 `updated_at`은 오늘 11:53 JST로 **응시 시작(13:25 JST)보다 전**. 지난번([20260522](docs/work/bug/2026/20260522-company4-ats2-manual-submission-no-history.md) §10)의 근본 원인(`interview_end_url`이 null/빈 값 → 표준 화면 fallback)과 동형. `allow_query_override=false`이므로 쿼리 파라미터로 덮어쓸 수도 없다.

#### 쿼리 A: 해당 세션의 ats 정보

| session_id | user_id | job_id | ats_integration | ats_id | finish_type | session_date (UTC) |
|---|---|---|---|---|---|---|
| `43130c6c-...` | `79cc7779-...` | `e5b968e1-...` | **`ats2`** | **`CMP4000040_20000_0_1_57_0_d403e919ee030808353131d7cf_d403e91906ff070834342e04cf04`** | `manual` | `2026-05-27T04:36:12Z` |

**사실**: 세션의 `ats_id`는 **보고된 지원자 ID와 완전 일치**. `ats_integration='ats2'`도 기록되어 있음 → **session 측 ats2 연동 정보는 정상**(지난번 후보 1·2 = session 측 누락은 기각).

#### 쿼리 C: report 14432의 ats2 동기화 상태

| report_id | session_id | report_submission_state | ats_sync_status | ats_synced_at | updated_at (UTC) |
|---|---|---|---|---|---|
| `14432` | `43130c6c-...` | **`submitted`** | **`""`(빈 값)** | **`""`(빈 값)** | `2026-05-27T04:58:09.408Z`(= 13:58 JST) |

**사실**: `report_submission_state='submitted'`(app0 「제출 완료」 표시의 뒷받침, PUT 13:58:09와 `updated_at` 일치). 반면 `ats_sync_status` / `ats_synced_at`은 **비어 있음** → **ats2 연동 처리(`Ats2WebhookService`)가 한 번도 실행되지 않았다**. §3.6-4(webhook route 미발화)와 완전히 정합.

#### 쿼리 D: companies의 연동 설정

| code | name | ats_integration | ats_webhook_url | updated_at (UTC) |
|---|---|---|---|---|
| `company4` | 주식회사 company4 | `ats2` | `https://stg111.ats2.example/tenant0/applicant/app0/app0ai-complete` | `2026-05-27T00:40:55Z` |
| `company4-demo2` | 주식회사 company4(ats2-demo2) | `ats2` | `https://stg103.company4.example/tenant1/applicant/app0/app0ai-complete` | `2026-05-27T03:25:42Z`(= 12:25 JST) |

**사실**: company4-demo2의 `ats_webhook_url`은 오늘 갱신한 stg103 계열([work/20260527](docs/work/plan/2026/20260527-ats2-demo2-webhook-url-production-update.md)). `ats_integration='ats2'`. 다만 webhook route 자체가 미발화(§3.6-4)이므로 **이 URL 갱신은 본 증상의 직접 요인이 아니다**.

#### 쿼리 E: company4-demo2 전체의 충족률(최근 60일)

| total_sessions | with_ats2 | with_ats2_and_ats_id | sync_success |
|---|---|---|---|
| 2 | 2 | 2 | **1** |

**사실**: 최근 60일의 company4-demo2 세션은 2건. 둘 다 `ats_integration='ats2'` + `ats_id` 비null. 그중 **1건은 `ats_sync_status='success'`(과거 ats2 연동 성공 실적 있음)**, 나머지 1건이 본 건(report 14432·실패). **→ company4-demo2에서도 webhook 경로 자체는 동작한다**(성공 시에는 커스텀 화면에 도달해 webhook이 발화했다고 추정). 해당 job의 `interview_end_url`이 빈 문자열이 된 결과, 본 건만 표준 화면으로 fallback한 구도.

### 3.10 Phase 2 + DB 확인으로 확정한 인과(사실 레벨)

> 아래는 §3.6(로그 사실) + §3.9(DB 사실)의 합성. **「동형」 판정까지는 사실로 말할 수 있지만, 빈 문자열이 fallback을 일으키는 코드상의 근거와 빈 문자열화의 발생원은 Phase 3(코드 독해)에서 확정한다.**

- 세션 측(`interview_sessions`)의 ats2 연동 정보(`ats_integration='ats2'` / `ats_id`)는 **정상**
- job(`jobs`)의 `interview_end_url`이 **빈 문자열**(응시 전인 11:53 JST 시점에 이미 그랬다)
- 면접 후 리다이렉트는 **표준 결과 화면**으로 흘러, 커스텀 결과 화면에 도달하지 않았다(§3.6-3)
- 커스텀 결과 화면에서만 호출되는 `POST /api/ats/ats2/webhook`이 **미발화**(§3.6-4)
- 그 결과 `interview_reports.report_submission_state='submitted'`(제출 완료)는 기록되었지만 `ats_sync_status`는 빈 채로, ats2에 이력이 반환되지 않는다
- company4-demo2는 과거 연동 성공 실적이 있어(쿼리 E), webhook 경로 자체는 고장 나지 않았다

---

## 4. 미확정 사항(다음 페이즈로 인계)

### 4.1 Phase 2에서 로그로 확정한 사실(해결 완료)

Phase 1 시점에 미확정이던 항목 중 로그 수집으로 확정한 것:

- ✅ **기업 확정**: `company4-demo2`(ats2-demo2). `company4`(ats2-demo)가 아니다.
- ✅ **응시 발생 시각**: 2026-05-27 13:25~13:35 JST(면접) / 13:58 JST(PUT submission-state = 제출 조작).
- ✅ **식별자 대조**: session_id `43130c6c-...` / job_id `e5b968e1-...` / user_id `79cc7779-...` / report_id `14432`(§3.4).
- ✅ **면접 후 이동 경로**: 표준 결과 화면 `/interview/result/[sessionId]`로 이동. 커스텀 결과 화면 `/interview-results/custom/company4(-demo2)`로의 이동은 **0건**(§3.6-3).
- ✅ **ats2 webhook 발화**: `POST /api/ats/ats2/webhook`은 **발화하지 않았다**(`/api/ats/` 전체 경로 0건, ats1 fallback도 없음. §3.6-4).
- ✅ **「제출 완료」의 뒷받침**: submission-state POST(자동·13:35:21) + PUT(제출 조작·13:58:09)이 발화(§3.6-5).

### 4.2 로그로는 판정할 수 없어 DB 확인이 필요한 사실(§3.8 쿼리로 결착)

- ⏳ 보고 ats_id `CMP4000040_..._d403e919...`와 session `43130c6c-...`의 DB상 연결(**쿼리 A**).
- ⏳ **대상 job `e5b968e1-...`의 `interview_end_url` 현재 값**(**쿼리 B** / 지난번 근본 원인의 재발 판정에 필수). `null`이면 지난번 §10과 동형, 올바른 커스텀 URL이면 다른 경로.
- ⏳ `interview_reports` 14432의 `report_submission_state` / `ats_sync_status` / `ats_synced_at`(**쿼리 C**).
- ⏳ `company4-demo2`의 `ats_webhook_url`이 오늘 갱신한 stg103 계열인지·`ats_integration='ats2'`인지(**쿼리 D**).
- ⏳ company4-demo2에서 과거에 ats2 연동이 성공한 실적이 있는지(**쿼리 E**·선택).

### 4.3 Phase 3(코드 독해)에 넘기는 논점

- 「커스텀 결과 화면으로 이동하지 않았다(§3.6-3)」「ats2 webhook이 발화하지 않았다(§3.6-4)」는 이번 로그 사실이, 지난번의 근본 원인 연쇄(관리 화면 버그로 `interview_end_url` null화 → 표준 화면 fallback → webhook 미발화)와 **구조적으로 일치한다**. 다만 기업이 `company4`(지난번)가 아니라 `company4-demo2`(이번)이고, 당일 `company4-demo2`의 webhook URL 운영 갱신([work/20260527](docs/work/plan/2026/20260527-ats2-demo2-webhook-url-production-update.md))도 이루어졌다.
- **DB 쿼리 B의 결과(`interview_end_url`)가 나올 때까지 근본 원인은 단정하지 않는다**. null이면 지난번과 동형, 비null이면 다른 가설(예: 커스텀 화면의 company 세그먼트가 `company4-demo2`로 미정의 → 라우팅을 해석하지 못해 표준 화면으로 fallback 등)을 Phase 3에서 검토한다.
- 보고 원문의 「조금 전에도 이 부근의 대응을 해서 일단 별 탈 없이 넘어갔다」는 오늘의 webhook URL 갱신 작업을 가리킬 가능성이 높지만(§1), 이는 webhook의 수신처 URL 이야기이며, 이번 로그상으로는 **webhook route 자체가 호출되지 않았으므로** URL 갱신 여부는 본 증상의 직접 요인이 아니다(§3.6-4). 이 원인 구분도 Phase 3의 대상.

---

## 5. 코드 독해(Phase 3 / code-researcher 출력)

> ⚠️ 본 섹션은 §3(로그 사실 + DB 사실)을 근거로, 그 사실을 설명하는 코드상의 동작을 **실제 코드로 확인**해 특정한 것이다. 빈 문자열 fallback의 코드 근거·올바른 복원 값·빈 문자열화의 발생원을 추측이 아니라 실제 파일의 행 번호와 함께 확정한다.

### 5.1 ★결정적: 빈 문자열 `""`이 표준 화면 fallback을 일으키는 코드 근거

**구현 위치**: `src/hooks/use-interview-end-url.ts`

빈 문자열 `""`은 **2단계의 falsy 판정**에서 걸러져 `null`과 완전히 같은 동작이 된다(DB의 `interview_end_url=""`이든 `null`이든 결과는 동일).

#### 1단계: `getInterviewEndUrl`(line 130-146)에서 jobConfig가 `undefined`가 됨

```ts
// line 134-140
const jobConfig =
  jobDetail.job.interviewEndUrl || jobDetail.job.allowQueryOverride
    ? {
        interviewEndUrl: jobDetail.job.interviewEndUrl || undefined,
        allowQueryOverride: jobDetail.job.allowQueryOverride || false,
      }
    : undefined;
```

본 건의 DB 값은 `interviewEndUrl=""`(빈 문자열 = **falsy**)·`allowQueryOverride=false`(falsy).
→ 삼항 연산자의 조건 `"" || false` = `false` → **`jobConfig = undefined`**.
(설령 이 조건을 통과해도 line 137 `interviewEndUrl: jobDetail.job.interviewEndUrl || undefined`에서 빈 문자열은 `undefined`로 정규화된다 = 이중의 falsy 가드.)

#### 2단계: `determineInterviewEndUrl`(line 66-93)에서 Priority 3으로 fallback

```ts
// line 85-92
// Priority 2: Job-level configuration
if (jobConfig?.interviewEndUrl && validateInterviewEndUrl(jobConfig.interviewEndUrl)) {
  return jobConfig.interviewEndUrl;
}
// Priority 3: Default URL (environment variable)
return defaultUrl;  // = process.env.NEXT_PUBLIC_INTERVIEW_END_URL || '/interview/result'
```

`jobConfig`가 `undefined`이므로 `jobConfig?.interviewEndUrl`은 `undefined`(falsy) → Priority 2를 건너뜀 → **Priority 3의 기본값 `/interview/result`(표준 결과 화면)로 fallback**.

**확정**: 지난번([20260522](docs/work/bug/2026/20260522-company4-ats2-manual-submission-no-history.md) §10.3)은 `interview_end_url=null`에서의 Priority 3 fallback이었지만, **이번의 빈 문자열 `""`도 `if (jobConfig.interviewEndUrl)` 계열의 falsy 판정(line 134·137·86)에서 똑같이 걸러져 완전히 동일한 표준 화면 fallback이 일어난다**. 이는 §3.6-3(커스텀 화면 이동 0건·표준 `/interview/result/43130c6c-...`에 도달)의 로그 사실과 코드로 완전히 정합한다.

#### fallback처(표준 화면)에서는 ats2 webhook이 호출되지 않음을 재확인

- ats2 webhook의 유일한 발화 경로(지난번 §5.2에서 전수 조사 완료·본 조사에서도 재확인):
  `custom-result/company4/result.tsx`의 `handleSubmit` line 198 `await sendInterviewSummaryResult(selectedSessionId, true, company)` → `custom-result/hooks/use-ats-integration.hook.ts` `sendInterviewSummaryResult` → `POST /api/ats/ats2/webhook` → `src/services/ats/ats2/webhook.ts` `Ats2WebhookService.sendInterviewCompletedWebhook`.
- 표준 결과 화면 루트 `src/app/interview/result/page.tsx` / `src/app/interview/result/[sessionId]/page.tsx`에는 `sendInterviewSummaryResult` / `ats2/webhook` / `useAtsIntegration`을 호출하는 코드가 **전혀 없다**(grep 0건으로 확인).
→ 표준 화면으로 흐른 시점에 webhook 경로는 구조적으로 거치지 않는다. 이는 §3.6-4(`/api/ats/ats2/webhook` 0건)·§3.9 쿼리 C(`ats_sync_status` 빈 값)의 로그/DB 사실과 코드로 완전히 정합한다. 지난번 §10.5의 인과 연쇄가 이번에도 성립한다.

### 5.2 ★본래 들어가야 할 올바른 `interview_end_url` 값 확정(즉시 복원 값)

**결론: 올바른 값은 `/interview-results/custom/company4`(company4-demo2 전용 경로가 아니라 company4 공용).** 다음 2가지 실제 코드 사실로 하나로 확정:

#### (a) 커스텀 결과 화면의 라우팅은 `company4` 세그먼트에만 매치

- 루트: `src/app/interview-results/custom/[company]/[sessionId]/page.tsx`(`[company]` 동적 세그먼트).
- 세그먼트 → 컴포넌트 해석: `src/components/contents/custom-result/get-company-component.ts`.
  - `case 'company4': return CustomResultCompany4`(line 33-34).
  - **`company4-demo2`라는 case는 존재하지 않음** → `default:`로 떨어져 표준 `Result` 컴포넌트(line 39-41)가 된다.
- 즉 **company4-demo2 전용 커스텀 결과 화면은 존재하지 않으며, `/interview-results/custom/company4`(company4 컴포넌트 공용)를 쓰는 설계**. 「`company4-demo2`라서 company 세그먼트가 미정의라 라우팅을 해석하지 못해 표준 화면으로 떨어졌다」는 다른 가설(§4.3에서 든 것)은, `interview_end_url=""` 자체가 애초에 커스텀 경로에 도달시키지 않으므로(§5.1) 성립하지 않아 기각.

> 참고: 같은 날 company3은 `/interview-results/custom/company3/[sessionId]` 형식에 도달(§3.6-3). 이는 company3 job의 `interview_end_url`에 `/interview-results/custom/company3`이 올바르게 들어 있었기 때문이며, 본 건의 「빈 문자열 → 표준 화면」과 대조적이다.

#### (b) seed상의 company4-demo2 job도 `/interview-results/custom/company4`를 사용

`prisma/seeds/production/data/jobs.json`의 company4 계열 전체 job의 `interviewEndUrl`(실제 값 확인):

| jobCode | companyCode | interviewEndUrl |
|---|---|---|
| `company4-02acc3e9-...` | `company4` | `/interview-results/custom/company4` |
| `company4-a89757fd-...`(지난번 대상) | `company4` | `/interview-results/custom/company4` |
| **`company4-demo2-4f562272-...`** | **`company4-demo2`** | **`/interview-results/custom/company4`** |
| `company4-test-1-50aa585c-...` | `company4-test-1` | `/interview-results/custom/company4` |

→ **company4-demo2 기업에서도 seed의 올바른 값은 `/interview-results/custom/company4`**(demo2 전용 경로가 아님). `allowQueryOverride`는 전 건 `false`.

#### (c) ★중요: 본 건 job `company4-demo2-86c2ad01-...`은 seed에 존재하지 않음

`86c2ad01` / `e5b968e1`(job_id)을 `prisma/` 하위 전체에서 grep → **0건**. seed상의 company4-demo2 job은 `company4-demo2-4f562272-...` 1건뿐이며, 본 건의 `company4-demo2-86c2ad01-...`은 seed에 없다.
→ **본 건 job은 관리 화면에서 생성되어 운영 DB에만 존재하는 job**이라고 판단할 수 있다. 따라서 seed 수정(지난번 PR #4025 형태)으로는 운영 DB의 해당 job이 복원되지 않으며, **운영 DB 직접 수정이 필수**(§5.4-1).

### 5.3 빈 문자열화 발생원의 원인 구분

#### (a) 본 리포지토리 안에 `jobs.interview_end_url`을 빈 문자열/null로 갱신하는 경로는 없음

- `src/` 하위의 `interviewEndUrl` 참조는 **모두 읽기**:
  - `src/app/api/companies/[companyCode]/jobs/[jobCode]/route.ts` line 69(Prisma `select`)·line 154(응답 조립) = GET 전용 읽기.
  - 각 interview-screen / confirm-modal-manager / tutorial-screen은 `useInterviewEndUrl()`의 반환값을 이동처 URL로 쓸 뿐(읽기).
- `prisma.job.*`를 `src/` 전체에서 grep → `findFirst` / `findUnique`뿐. **`prisma.job.update` / `create` / `upsert`는 src 하위에 1건도 없다**(job에 대한 쓰기 API가 프런트 측에 존재하지 않음).
- 배치 `scripts/batch/hourly/dump-master-data.ts`는 `prisma.job.findMany`(line 65)로 운영 DB에서 읽어 `jobs.json`에 `writeFileSync`(line 142)하는 **DB → JSON 읽기 방향**. 운영 DB에 `interview_end_url`을 되써 넣는 처리가 아니다.

→ **`jobs.interview_end_url`을 빈 문자열로 덮어쓸 수 있는 코드는 본 리포지토리 안에 존재하지 않는다**. 쓰기는 본 리포지토리 밖의 관리 화면(Admin panel)에서 이루어진다.

#### (b) 지난번(null화)과 동형. 발생원은 관리 화면의 편집 조작

- 지난번([20260522] §10.1-10.2 / PR #4025)의 commit message에 「**Admin panel bug overwrote interviewEndUrl with null**」이라고 명기. 관리 화면 버그로 `interview_end_url`이 사라지는 현상은 이미 알려져 있다.
- 이번에는 job `updated_at = 2026-05-27 11:53 JST`(§3.9 쿼리 B)로, **응시 시작 13:25 JST보다 전**에 해당 job이 편집되었다. 이는 관리 화면에서의 편집 조작 흔적과 정합한다.
- 지난번은 `null`, 이번은 빈 문자열 `""`이라는 값의 차이는 있지만, `VarChar` 타입 컬럼에 대한 「빈 입력」의 표현 차이(관리 화면 폼의 전송 값이 `null`인지 `""`인지)에 지나지 않으며, §5.1대로 코드상의 falsy 판정에서는 **어느 쪽이든 같은 표준 화면 fallback**을 일으킨다. 원인으로서 동형이라고 판단할 수 있다.

#### (c) PR #4025의 seed 복원은 본 건에 미치지 않음

PR #4025(commit `f17da7ca8`)의 diff는 `prisma/seeds/production/data/jobs.json`의 **`company4-a89757fd-...`(`company4` 기업) 1건만**을 `null → /interview-results/custom/company4`로 복원. 본 건의 `company4-demo2-86c2ad01-...`(`company4-demo2` 기업)은 대상 외. 게다가 §5.2(c)대로 본 건 job은 애초에 seed에 없으므로, seed를 통한 복원으로는 운영 DB의 해당 job이 고쳐지지 않는다.

### 5.4 근본 원인(확정)

#### 직접 원인

운영 DB의 해당 job `company4-demo2-86c2ad01-...`(job_id `e5b968e1-...`)의 `jobs.interview_end_url`이 **빈 문자열 `""`**(응시 전인 11:53 JST 시점에 이미 그랬음). `use-interview-end-url.ts`의 falsy 판정(§5.1)으로 면접 후 리다이렉트가 Priority 3의 표준 결과 화면 `/interview/result/[sessionId]`로 fallback하여, 커스텀 결과 화면 `company4/result.tsx`(ats2 webhook을 유일하게 발화시키는 화면)에 도달하지 않았다. 그 결과 `POST /api/ats/ats2/webhook`이 호출되지 않아 `Ats2WebhookService`가 한 번도 실행되지 않으므로, `interview_reports.report_submission_state='submitted'`(제출 완료 표시)는 기록되어도 `ats_sync_status`는 빈 채로, ats2에 이력이 반환되지 않았다.

#### 배경 원인

1. **관리 화면(Admin panel·본 리포지토리 밖)이 `jobs.interview_end_url`을 빈 값으로 덮어쓸 수 있다**. 지난번(null화·PR #4025)과 동형의 버그가 이번에 company4-demo2의 다른 job에서 재발했다(값이 `null`인지 `""`인지의 차이는 있지만 falsy라 동작은 동일). 본 리포지토리 안에는 해당 컬럼에 대한 쓰기 경로가 없으므로(§5.3-a), 덮어쓰기의 원천은 관리 화면 쪽이다.
2. **fail silent 설계**: ats2 webhook 경로는 커스텀 결과 화면 도달이 전제이며, 표준 화면에는 webhook 호출이 없다(§5.1). 게다가 `company4/result.tsx` line 198의 `sendInterviewSummaryResult`는 반환값(boolean)을 검증하지 않아, webhook이 건너뛰어져도(`return true`) UI는 「리포트를 제출했습니다」(success 토스트·line 211)를 표시한다. 설정 실수가 일어나도 아무도 알아챌 수 없다.
3. **해당 job이 seed 관리 밖**(§5.2-c). seed에 없는 job은 PR #4025 형태의 seed 복원 보호망에서 벗어나며, 운영 DB 직접 수정으로만 고칠 수 있다.

#### 미해명 사항(원인 특정에는 불필요·운용/재발 방지에 관련)

- 관리 화면의 어떤 조작·어떤 입력으로 `interview_end_url`이 빈 문자열이 되었는지(관리 화면 리포지토리 = **본 리포지토리 밖** 조사가 필요).
- company4-demo2의 또 다른 성공 세션(§3.9 쿼리 E) 응시 시에 해당 job의 `interview_end_url`이 올바른 값이었는지(= 빈 문자열화 시점이 이번 job 편집인 11:53 JST에 한정되는지). 운영 DB에서 해당 성공 세션의 job_id·응시 시각을 대조하면 확인할 수 있지만, 원인 확정에는 불필요.
- 같은 관리 화면 버그로 다른 company4 계열 job·타 기업 job의 `interview_end_url`이 빈 값/null이 되어 있지 않은지(확대 점검).

### 5.5 수정 방침

#### (1) 잠정 대응(즉시·최우선)

**(1-a) 운영 DB의 해당 job의 `interview_end_url`을 올바른 값으로 복원**

```sql
-- 복원 전에 현재 값 확인(빈 문자열임을 재확인)
SELECT id, job_code, company_code, interview_end_url, updated_at
FROM jobs
WHERE id = '197544cf-46e0-4d9d-acc3-bc5a155d4eb9';

-- 복원(올바른 값은 §5.2에서 /interview-results/custom/company4로 확정)
UPDATE jobs
SET interview_end_url = '/interview-results/custom/company4',
    updated_at = NOW()
WHERE id = '197544cf-46e0-4d9d-acc3-bc5a155d4eb9'
  AND interview_end_url = '';  -- 빈 문자열일 때만 갱신(가드)
```

- 복원 값 `/interview-results/custom/company4`는 §5.2(a)(b)에서 실제 코드·seed 양면으로 하나로 확정 완료.
- 본 건 job은 seed 관리 밖(§5.2-c)이므로 seed 수정만으로는 고쳐지지 않으며 운영 DB 직접 수정이 필수. 운영 DB 변경은 운용 절차(권한·승인·실행 기록)에 따라 실시한다.
- 확대 점검: 같은 관리 화면 버그로 다른 job이 빈 값/null이 되어 있지 않은지, `SELECT id, job_code, company_code, interview_end_url FROM jobs WHERE interview_end_url IS NULL OR interview_end_url = '';`로 일괄 점검하는 것을 권장.

**(1-b) report 14432의 ats2 연동을 수동 재전송(운용 판단 필요)**

- report 14432는 `ats_sync_status`가 비어 있음(§3.9 쿼리 C) = webhook 미전송. `interview_end_url`을 복원해도 **기존 세션의 이력은 소급해서 자동 재전송되지 않는다**(리다이렉트는 응시 후 한 번뿐).
- 재전송 경로 후보: ① 해당 세션으로 커스텀 결과 화면 `/interview-results/custom/company4/43130c6c-...`을 열어 다시 제출(`handleSubmit`이 `sendInterviewSummaryResult`를 재실행), ② `POST /api/ats/ats2/webhook { sessionId: '43130c6c-...', isCustom: true }`를 직접 호출하는 운용 조작.
- ⚠️ 지난번([20260522] CMP4 담당자C·report 12754)의 ats2 연동을 최종적으로 어떤 절차로 처치했는지는 지난번 파일에 확정 기록이 없다(§10.7-1에서 「수동 재실행(운용 대응)」이라는 방침 제시뿐). **본 건 report 14432의 수동 재전송은 운용 판단이 필요**(재전송에 따른 ats2 측 중복 등록 가부·ATS 사업자와의 조율 포함).

#### (2) 구조적 수정(선택·본 리포지토리·방침 제시만 / 이번에는 구현하지 않음)

지난번 §10.7-3을 답습. `interview_end_url` 설정 실수가 있어도 webhook 경로가 빠지지 않게 하는 견고화:

- **(2-a) fail silent 개선**: `company4/result.tsx` line 198 `await sendInterviewSummaryResult(...)`의 반환값(boolean)을 검증하고, `false`(webhook 건너뜀/실패)면 에러 토스트로 알린다. 최소한 「성공 표시인데 연동되지 않은」 상태를 가시화한다.
- **(2-b) 표준 화면에서도 ats 연동 호출**: 표준 결과 화면 `/interview/result/[sessionId]`에서도 `interview_sessions.ats_integration`이 설정된 세션은 webhook을 호출한다. `interview_end_url` fallback이 일어나도 연동이 빠지지 않지만, 제출 UX·중복 전송 가드 설계가 필요해 영향 범위가 넓다. 도입 여부는 리뷰 ②에서 판단.
- 영향 범위: (2-a)는 company4 커스텀 화면만으로 국소적. (2-b)는 표준 결과 화면을 쓰는 전 기업에 파급되므로 신중해야 한다. 최소 diff 원칙에 따라 (2-a)를 우선 후보로 한다.
- 회귀 테스트 관점(test-implementer용): `use-interview-end-url.ts`의 `determineInterviewEndUrl` / `getInterviewEndUrl`에 대해 **`interviewEndUrl=""`(빈 문자열)·`null`·`undefined` 각 케이스에서 Priority 3(defaultUrl)으로 fallback하는** 것을 검증하는 단위 테스트를 추가(빈 문자열 케이스가 현재의 맹점).

#### (3) 재발 방지(관리 화면 측·본 리포지토리 밖일 가능성)

- 관리 화면에서 `interview_end_url`을 빈 문자열/null로 덮어쓰지 못하게 하는 validation(필수화, 또는 커스텀 화면을 쓰는 job의 보호). 지난번 PR #4025에서 「Admin panel bug」로 특정 완료했지만, 본 건에서 **동형이 재발**했으며 이는 관리 화면 측의 항구 대책이 미완료임을 보여 준다.
- 관리 화면은 **본 리포지토리 밖(별도 리포지토리일 가능성)**이므로 본 리포지토리에서는 대처할 수 없다. 관리 화면 리포지토리 측에 수정 의뢰가 필요.

### 5.6 지난번([20260522])과의 대조(동형 확인)

| 관점 | 지난번 [20260522](company4 / CMP4 담당자C / report 12754) | 이번 [20260527](company4-demo2 / report 14432) |
|---|---|---|
| 대상 기업 | `company4`(ats2-demo) | `company4-demo2`(ats2-demo2) |
| 대상 job | `company4-a89757fd-...`(seed에 존재) | `company4-demo2-86c2ad01-...`(**seed에 존재하지 않음**) |
| `interview_end_url` 이상 값 | **`null`** | **빈 문자열 `""`** |
| fallback 동작 | Priority 3 표준 화면(§10.3) | Priority 3 표준 화면(§5.1·**빈 문자열도 falsy라 동일 동작**) |
| 올바른 복원 값 | `/interview-results/custom/company4` | `/interview-results/custom/company4`(§5.2·company4 공용) |
| webhook 발화 | 없음(커스텀 화면 미도달) | 없음(커스텀 화면 미도달) |
| 덮어쓰기 원천 | 관리 화면 버그(PR #4025 commit에 명기) | 관리 화면의 편집(updated_at 11:53 JST·본 리포지토리 안에 쓰기 경로 없음) |
| seed 복원의 보호 | PR #4025에서 company4 1건 복원 | **본 건 job은 seed 밖이라 PR #4025의 대상 외**·운영 DB 직접 수정 필수 |

→ **근본 원인은 지난번과 동형**(관리 화면이 `interview_end_url`을 빈 값으로 덮어씀 → 표준 화면 fallback → ats2 webhook 미발화)으로 확정. 값이 `null`에서 `""`으로 바뀌었고, 대상이 seed 관리 밖의 job이라는 점이 차이.

### 5.7 Phase 3 결론

- **근본 원인(확정)**: 운영 DB `jobs.interview_end_url = ""`(빈 문자열, 관리 화면 유래) → `use-interview-end-url.ts`의 falsy 판정으로 표준 결과 화면에 fallback → ats2 webhook 미발화 → 이력 미반환. 실제 코드·seed·git 전 측면에서 뒷받침 완료.
- **즉시 복원해야 할 값(확정)**: `/interview-results/custom/company4`(company4-demo2 전용이 아니라 company4 공용. §5.2).
- **로그 부족에 의한 중단이 아니다**: 원인 특정에 필요한 정보는 갖춰져 추가 로그는 불필요(log-planter 이행 불필요).
- **다음 액션**: 사용자 리뷰 ②에서 (1) 잠정 대응(운영 DB 복원 SQL·report 14432 수동 재전송의 운용 판단), (2) 구조적 수정의 도입 여부, (3) 관리 화면 측 재발 방지 의뢰를 확인. 승인 후에는 운영 DB 수정(운용) + (구조적 수정을 넣는 경우) task-manager에 인계.

### 5.8 사용자 리뷰 ②의 결정(2026-05-27)

| 논점 | 결정 |
|---|---|
| (1) 운영 DB 복원 | **운용에서 실시**(§5.5-1-a의 `UPDATE jobs ... interview_end_url='/interview-results/custom/company4'`). 코드 대상 외. 확대 점검 SQL도 운용에서 실행. |
| (2) 구조적 수정의 범위 | **2-a + 2-b 둘 다 본 리포지토리에 구현**(PR화). |
| (1-b) report 14432의 ats2 재전송 | **지금은 판단하지 않는다**(후속 운용 판단에 맡긴다. 본 조사 스코프 밖). |
| (3) 관리 화면 측 재발 방지 | 본 리포지토리 밖(별도 리포지토리). 별도로 수정 의뢰가 필요(본 조사에서는 다루지 않음). |

→ 2-a는 국소적이고 계획이 명확. **2-b(표준 결과 화면에서도 ats 연동 webhook 호출)는 전 기업의 결과 화면에 파급되므로, 구현 계획(훅 위치·중복 전송 가드·대상 세션 조건·테스트 관점)을 §6에서 구체화한 뒤 task-manager에 인계한다.**

---

## 6. 구현 계획(2-a + 2-b / task-manager 인계용)

### 6.1 표준 결과 화면의 제출 흐름 특정

#### 6.1.1 페이지 → 컴포넌트 라우팅

| URL 경로 | page.tsx | 컴포넌트 |
|---|---|---|
| `/interview/result/[sessionId]` | `src/app/interview/result/[sessionId]/page.tsx` line 1-5 | `src/components/contents/result/result.tsx` `Result` 컴포넌트 |
| `/interview/result` | `src/app/interview/result/page.tsx` line 1-4 | `src/components/contents/result-limit-reached` `ResultLimitReached` 컴포넌트 |

본 인시던트(session `43130c6c-...`)가 도달한 것은 전자(`/interview/result/43130c6c-...`)이며, `Result` 컴포넌트가 해당한다.

#### 6.1.2 `Result` 컴포넌트의 제출 흐름(현황)

**파일**: `src/components/contents/result/result.tsx`

`Result` 컴포넌트에는 **제출 조작(submission-state PUT / ATS webhook 호출)이 일절 존재하지 않는다**. `Result`가 사용하는 hook은 재시도 버튼 표시용 `useGetInterviewLimit`(line 25-28)뿐.

- `useAtsIntegration` / `sendInterviewSummaryResult` / `useReportSubmissionState`를 호출하는 코드는 전혀 없음
- 「제출」 버튼·제출 모달·제출 UI도 존재하지 않음
- 페이지 도달 후에는 `HistoryRow`(동영상 이력) 표시와 「한 번 더 응시하기」 버튼뿐

**grep 근거**: `result.tsx` 안에 `sendInterviewSummaryResult` / `useAtsIntegration` / `submission-state` 문자열이 0건(지난번 §5.1에서 확인 완료).

이는 로그 사실(§3.6-4: `/api/ats/ats2/webhook` 0건)과 코드상으로 완전히 정합한다.

#### 6.1.3 표준 화면 패밀리의 전체상(README.md에 기재)

`src/components/contents/result/` 하위에는 여러 결과 화면 컴포넌트가 존재한다:

| 컴포넌트 | 파일 | `useAtsIntegration` | 제출 핸들러 |
|---|---|---|---|
| `Result` | `result.tsx` | **없음** | **없음** |
| `ResultWithSubmission` | `result-with-submission/result-with-submission.tsx` | **있음**(line 63) | `handleSubmit`(line 184-230) |
| `ResultWithReport` | `result-with-report/result-with-report.tsx` | **있음**(line 56) | `handleSubmit`(line 179-225) |
| `ResultPlain` | `result-plain/result-plain.tsx` | 없음 | 없음 |
| `ResultSimple` | `result-simple/result-simple.tsx` | —(미확인) | 없음 |

`ResultWithSubmission`·`ResultWithReport`의 `handleSubmit`은 `sendInterviewSummaryResult(selectedSessionId, true, company)`를 이미 호출하고 있다. 이들은 `/interview-results/submission/[sessionId]` / `/interview-results/report/[sessionId]`에서 도달하며, `interview_end_url`이 올바른 기업용으로 쓰이는 새 루트다.

fallback처인 **구 루트 `/interview/result/[sessionId]` → `Result`만 ATS 연동을 갖지 않는다**.

---

### 6.2 2-a: fail silent 개선(국소적)

#### 대상 파일

`src/components/contents/custom-result/company4/result.tsx`

#### 변경 위치

**`handleSubmit` 함수**(line 195-218)의 `sendInterviewSummaryResult` 호출 부분.

현황(line 196-198):
```ts
await saveReportSubmissionState(selectedSessionId, 'submitted', jobId);
// ATS webhook 전송(커스텀 리포트로 전송)
await sendInterviewSummaryResult(selectedSessionId, true, company);
```

문제: `sendInterviewSummaryResult`는 실패·건너뜀 시 `false`를 반환하지만, 반환값을 검증하지 않아 뒤따르는 `addToast({ message: '리포트를 제출했습니다', state: 'success' })`가 무조건 실행된다(line 211).

#### 수정 방침

`sendInterviewSummaryResult`의 반환값(`boolean`)을 받아 `false`인 경우 에러 토스트를 표시한다. 예:

```ts
const webhookSuccess = await sendInterviewSummaryResult(selectedSessionId, true, company);
if (!webhookSuccess) {
  addToast({
    message: '리포트는 제출되었지만 ATS 연동 전송에 실패했습니다. 고객 지원에 문의해 주세요.',
    state: 'error',
  });
  // ※ return은 하지 않는다(PDF 처리·세션 재취득·제출 완료 상태 갱신은 계속한다)
}
```

- 제출 상태(`saveReportSubmissionState`) 호출은 이미 성공했으므로, ATS 연동 실패로 전체를 abort하지 않고 UI에 가시화만 한다
- 현재의 success 토스트(line 211)는 ATS 연동 성공 시에만 표시하도록 변경한다(또는 항상 토스트를 띄우고 연동 실패는 추가 에러 토스트로 보충한다)
- 구현자는 어느 UI 설계로 할지 판단해도 된다(「제출은 완료했지만 연동은 실패」의 2-message 패턴 권장)

#### 영향 범위

`custom-result/company4/result.tsx`만. 다른 컴포넌트·다른 기업에 대한 파급 없음(국소적).

---

### 6.3 2-b: 표준 결과 화면에서도 ATS 연동 webhook 호출

#### 6.3.1 훅 위치 확정

**대상 컴포넌트**: `src/components/contents/result/result.tsx`(`Result`)

`Result`는 현재 **제출 기능이 없다**(§6.1.2). 2-b의 구현은 `Result`에 `useAtsIntegration` + 제출 흐름(`saveReportSubmissionState` + `sendInterviewSummaryResult`)을 추가하는 것을 뜻한다.

다만 README의 이행 계획(`src/components/contents/result/README.md` §부록)에 따르면:

- 구 `/interview/result/[sessionId]` → `Result`는 신 `/interview-results/history/[sessionId]` → `ResultSimple`로의 이행이 예정되어 있다
- company4는 신 `/interview-results/report/[sessionId]` → `ResultWithReport`로의 이행이 예정되어 있으며, `ResultWithReport`는 이미 `useAtsIntegration`을 갖고 있다(§6.1.3)

이 이행이 완료되면 company4는 `ResultWithReport`에 도달하고 2-b의 문제는 자연히 해소된다. 하지만 **이행이 완료되지 않은 현재**, 운영의 company4-demo2는 구 루트 `/interview/result/[sessionId]` → `Result`로 fallback한다.

**훅 삽입 위치**:

`Result` 컴포넌트에 다음을 추가한다:

1. `useAtsIntegration(sessionId)` 호출(`sessionId`는 이미 props로 받고 있다)
2. `useReportSubmissionState()` 호출(PUT submission-state용)
3. `session?.user?.company_code`를 `company` 변수로 취득(`Result`는 이미 `const { data: session } = useSession()`을 갖고 있다. line 22)
4. `handleSubmit` 또는 동등한 제출 함수를 추가하고, `saveReportSubmissionState` → `sendInterviewSummaryResult` 순서로 호출한다

**인수 취득 방법**:

| 인수 | `Result`에서의 취득 방법 | 근거 |
|---|---|---|
| `sessionId` | `Props`에서 받는다(`{ sessionId: string }` / line 14-16) | 기존 |
| `company`(companyCode) | `session?.user?.company_code`(`useSession` / line 22) | 기존 |
| `isCustom` | `false`(표준 화면은 비커스텀) | `result.tsx`는 범용 결과 화면 |

#### 6.3.2 제출 UI 위치

`Result` 컴포넌트는 현재 제출 UI가 없다. 2-b에서 「제출 버튼」을 추가할지, **면접 종료 직후에 자동으로 ATS webhook을 발화할지** 설계 판단이 필요.

`ResultWithSubmission` / `ResultWithReport` / `CustomResultCompany4` 패턴에서는 사용자가 「제출하기」 버튼을 누른 시점에 `sendInterviewSummaryResult`를 호출한다. `Result`에 제출 UI를 추가하면 UX가 바뀌므로 다음 2가지 안을 제시한다:

| 안 | 개요 | 근거 |
|---|---|---|
| 안 A: 제출 버튼 추가 | `ResultWithReport` 패턴을 답습해 제출 UI를 `Result`에도 추가 | 기존 패턴에 맞춰진다. 다만 `Result`를 쓰는 전 기업에 제출 UI가 나온다 |
| 안 B: 자동 발화 | `useEffect`로 ATS 타입이 판명되면 자동으로 `sendInterviewSummaryResult`를 호출 | 제출 UI 추가 불필요. 다만 기존 화면의 동작 변경이 없는 기업에도 영향이 갈 가능성 있음 |

구현자는 안 A를 기본으로 채택하되, **ATS 연동이 설정된 세션(`atsType !== null`)인 경우에만 제출 UI를 표시한다**는 조건을 두는 것을 권장한다(§6.3.4의 대상 세션 조건과 조합).

#### 6.3.3 중복 전송 가드 설계

**현황**: `Ats2WebhookService.sendInterviewCompletedWebhook`(`src/services/ats/ats2/webhook.ts` line 21-145)에는 `ats_sync_status='success'`면 재전송하지 않는 멱등성 가드가 **존재하지 않는다**.

현황 처리 흐름(line 31-137):
1. `prisma.interviewSession.findUnique`로 세션 취득
2. `session.atsIntegration !== 'ats2'` 체크(line 66-69) → 건너뜀
3. `session.atsId` null 체크(line 71-74) → 건너뜀
4. `webhookUrl` null 체크(line 77-81) → 건너뜀
5. `sendWithRetry`로 외부 webhook POST
6. 성공하면 `atsSyncStatus: 'success'`로 갱신(line 118-124), 실패하면 `'failed'`(line 128-133)

**문제**: 커스텀 화면에서든 표준 화면에서든 webhook이 호출된 경우, `ats_sync_status` 값과 관계없이 재전송이 일어난다.

**가드를 두는 위치**: `Ats2WebhookService.sendInterviewCompletedWebhook`의 앞부분(DB에서 세션을 취득한 직후)에 다음을 추가한다:

```ts
// 이미 성공한 경우는 건너뜀(멱등성 가드)
const existingReport = await prisma.interviewReport.findFirst({
  where: { sessionId, atsSyncStatus: 'success' },
  select: { id: true },
});
if (existingReport) {
  console.log(`ℹ️ ats2 webhook already succeeded for session: ${sessionId}, skipping`);
  return true;
}
```

이 가드를 `src/services/ats/ats2/webhook.ts`의 `sendInterviewCompletedWebhook` 안, line 31(`prisma.interviewSession.findUnique`) 전후에 추가하면, 커스텀 화면이 이미 발화한 뒤 표준 화면에서 중복 전송이 일어나도 안전해진다.

**통상 케이스에서 이중 전송이 일어나지 않는 이유**: `interview_end_url`이 올바르게 설정된 job에서는 표준 결과 화면 `/interview/result/[sessionId]`에 도달하지 않으므로(커스텀 화면으로 리다이렉트됨), 2-b 변경으로 통상 흐름이 바뀌지는 않는다. 다만 앞으로의 회귀를 방지하기 위해 가드는 필요.

#### 6.3.4 대상 세션 조건

2-b에서 `sendInterviewSummaryResult`를 호출하는 조건: **`atsType !== null`**.

`useAtsIntegration`(`src/components/contents/result/hooks/use-ats-integration.hook.ts` line 9-141)은 `sessionId`를 받아 `/api/interview-sessions/${sessionId}`에서 `atsIntegration`을 취득해 `atsType` state에 설정한다(line 19-36).

- `atsType`이 `'ats2'` / `'ats1'` / `'ats3'` 중 하나면 webhook을 호출한다
- `atsType`이 `null`(비 ATS 기업)이면 처리를 건너뛴다

**중요**: `atsType=null`인 경우, `sendInterviewSummaryResult` 안의 `getWebhookEndpoint(null)`은 `null`을 반환하고, line 50-52 분기에서 `/api/ats/ats1/webhook`으로 fallback 전송된다. 이것이 **비 ATS 기업에 오발화할 위험**.

따라서 구현 시에는 `sendInterviewSummaryResult`를 호출하기 전에 명시적으로 `atsType !== null`을 확인하는 가드를 `Result` 컴포넌트 측에 둘 필요가 있다:

```ts
if (atsType !== null) {
  const webhookSuccess = await sendInterviewSummaryResult(selectedSessionId, false, companyCode);
  // ...
}
```

`isCustom`은 `false`(표준 화면은 비커스텀)로 한다. `version`은 `company`(companyCode 문자열)를 넘긴다(`CustomResultCompany4`와 같은 시그니처로 호출하는 경우는 `company` 상당 값).

---

### 6.4 변경 파일 목록과 영향 범위

| 수정 | 파일 | 변경 내용 | 영향 범위 |
|---|---|---|---|
| 2-a | `src/components/contents/custom-result/company4/result.tsx` | `handleSubmit`(line 198)의 `sendInterviewSummaryResult` 반환값 검증·에러 토스트 추가 | company4 커스텀 화면만(국소적) |
| 2-b-frontend | `src/components/contents/result/result.tsx` | `useAtsIntegration` / `useReportSubmissionState` 추가, 제출 흐름(`handleSubmit`) 추가, `atsType !== null` 조건 가드 추가 | 전 기업의 `/interview/result/[sessionId]` fallback 화면(단, 제출 UI는 `atsType !== null` 조건부 표시이므로 ATS 미설정 기업의 UI 변화는 없음) |
| 2-b-backend | `src/services/ats/ats2/webhook.ts` | `sendInterviewCompletedWebhook`(line 21)에 `ats_sync_status='success'` 멱등성 가드 추가 | ats2 webhook의 모든 호출자(`CustomResultCompany4` / `Result` 추가 후) |
| 회귀 테스트 | `src/hooks/use-interview-end-url.test.ts` | `determineInterviewEndUrl` / `getInterviewEndUrl`에 빈 문자열·null·undefined 각 케이스 추가 | 테스트만 |
| 회귀 테스트 | `src/components/contents/result/hooks/use-ats-integration.hook.test.ts` | 2-b 추가 후 동작(`atsType=null`일 때 건너뜀)을 기존 테스트에 덧붙이거나 새 test 파일 추가 | 테스트만 |

---

### 6.5 테스트 계획(test-implementer용)

테스트 프레임워크: Vitest. `vi`를 사용(`jest` 불가).

#### 6.5.1 `determineInterviewEndUrl` / `getInterviewEndUrl`의 회귀 테스트

**대상 파일**: `src/hooks/use-interview-end-url.test.ts`(기존에 추가)

| # | 테스트명 | input | expected |
|---|---|---|---|
| T-1 | 빈 문자열 `""`은 Priority 3으로 fallback한다 | `interviewEndUrl: ""`, `allowQueryOverride: false` | `defaultUrl`을 반환 |
| T-2 | 빈 문자열 + `allowQueryOverride: true`여도 Priority 3으로 fallback한다 | `interviewEndUrl: ""`, `allowQueryOverride: true`, 쿼리 없음 | `defaultUrl`을 반환 |
| T-3 | `null`은 Priority 3으로 fallback한다(기존 케이스 확인) | `interviewEndUrl: null as any`, `allowQueryOverride: false` | `defaultUrl`을 반환 |
| T-4 | `undefined`는 Priority 3으로 fallback한다 | `interviewEndUrl: undefined`, `allowQueryOverride: false` | `defaultUrl`을 반환 |
| T-5 | 빈 문자열이어도 `allowQueryOverride: true`이고 유효한 쿼리 파라미터가 있으면 Priority 1이 사용된다 | `interviewEndUrl: ""`, `allowQueryOverride: true`, `queryParams: interview_end_url=https://valid.com` | `https://valid.com`을 반환 |

**배치**: 기존 `describe('Edge cases')` 블록 안 또는 `describe('Priority logic for entry service type')` 안에 추가한다(`determineInterviewEndUrl`의 단위 테스트이므로 hook이 아니라 순수 함수 테스트로 작성).

**근거**: §5.1에서 확인한 대로, `determineInterviewEndUrl` line 86의 조건 `if (jobConfig?.interviewEndUrl && ...)`은 빈 문자열이 falsy라 마찬가지로 건너뛰어지지만, 기존 테스트(`use-interview-end-url.test.ts` line 192-203)의 `Edge cases`는 `{}`와 `undefined`만 커버하며 **빈 문자열 `""` 케이스가 빠져 있다**(§5.5에서 지적한 맹점).

#### 6.5.2 2-a(fail silent 개선)의 회귀 테스트

`custom-result/company4/result.tsx`는 컴포넌트이므로 Storybook 스토리 또는 `renderHook`이 아닌 `render` 테스트가 되지만, CLAUDE.md의 지침(hooks에 mandatory test)에 따라 관련 hook 단위 테스트를 우선한다.

2-a의 수정은 `CustomResultCompany4` 안의 `handleSubmit` 함수 로직 변경이므로, 다음 관점으로 기존 `use-ats-integration.hook.test.ts`에 관점을 추가한다:

| # | 테스트명 | input | expected |
|---|---|---|---|
| T-6 | `sendInterviewSummaryResult`가 `false`를 반환한 경우 `webhookError`가 설정된다(기존 테스트 확인) | `atsType: 'ats2'`, webhook endpoint에서 error response | `webhookError`에 문자열이 설정되고, 반환값은 `false` |

T-6은 기존 테스트(line 228-244)에서 커버 완료. 2-a의 변경은 `CustomResultCompany4` 측에서의 반환값 검증이므로, **`CustomResultCompany4`에 대해 `handleSubmit` 호출 후 UI가 에러 토스트를 표시하는지 확인하는 컴포넌트 테스트**를 추가하는 것이 바람직하다. 다만 CLAUDE.md의 규약(hooks에 unit test 필수)에 따라, 컴포넌트 테스트보다 `handleSubmit`의 로직 부분을 독립된 hook으로 뽑아낼 수 있다면 그 hook에 대해 테스트를 작성하는 것을 권장한다.

#### 6.5.3 2-b(표준 화면 ATS 연동) 테스트

**대상 파일**: 신규 `src/components/contents/result/hooks/use-result-ats-submit.hook.test.ts`(제출 로직을 hook으로 분리한 경우) 또는 기존 `use-ats-integration.hook.test.ts`에 덧붙임

| # | 테스트명 | input | expected |
|---|---|---|---|
| T-7 | `atsType=null`일 때 `sendInterviewSummaryResult`를 호출하지 않는다 | `atsType: null`(`/api/interview-sessions`에서 `null`) | `sendInterviewSummaryResult` / `/api/ats/ats1/webhook`이 호출되지 않는다 |
| T-8 | `atsType='ats2'`일 때 `sendInterviewSummaryResult`를 호출한다 | `atsType: 'ats2'` | `/api/ats/ats2/webhook`이 호출된다 |
| T-9 | `atsType='ats1'`일 때 `sendInterviewSummaryResult`를 호출한다 | `atsType: 'ats1'` | `/api/ats/ats1/webhook`이 호출된다 |

T-7은 **비 ATS 기업에 대한 오발화 방지 가드 검증**으로서 필수. 현재 `useAtsIntegration`은 `atsType=null`일 때 ats1로 fallback하므로(line 50-52), `Result` 컴포넌트 측의 `atsType !== null` 가드를 테스트로 담보해야 한다.

#### 6.5.4 멱등성 가드 테스트

**대상 파일**: `src/services/ats/ats2/webhook.ts`의 `Ats2WebhookService`에 대한 테스트(기존 / 신규)

| # | 테스트명 | input | expected |
|---|---|---|---|
| T-10 | `ats_sync_status='success'`인 report가 존재하는 경우 webhook을 전송하지 않는다 | `prisma.interviewReport.findFirst`가 `{ id: 1 }`을 반환 | 외부 webhook에 대한 `fetch`가 호출되지 않는다. 반환값 `true` |
| T-11 | `ats_sync_status`가 빈 값/null인 경우 정상적으로 webhook을 전송한다 | `prisma.interviewReport.findFirst`가 `null`을 반환 | 외부 webhook에 대한 `fetch`가 호출된다 |

---

### 6.6 구현 전제 확인 사항(task-manager / fix-implementer 인계 사항)

1. **이행 계획과의 정합성**: README §부록에 `/interview/result/[sessionId]` → `/interview-results/history/[sessionId]` 이행 계획이 기재되어 있다. 2-b를 `result.tsx`에 추가하기 전에 이 이행 작업의 우선순위·타임라인을 확인할 것. 이행이 가까우면 `Result` 수정보다 `ResultSimple`(이행처 컴포넌트) 쪽에 처음부터 ATS 연동을 넣는 편이 효율적.
2. **`isCustom` 값**: 표준 화면에서 `sendInterviewSummaryResult`를 호출할 때의 `isCustom`은 `false`. 이에 따라 `Ats2WebhookService` 안의 `reportUrl` 생성(line 90-99)이 `${frontendBaseUrl}/company-report/${sessionId}`가 된다(custom인 경우는 `/company-report/custom/${version}/${sessionId}`). 기업 측 수신 시스템(ats2)이 이 URL 형식을 받아들이는지 확인이 필요.
3. **`company` prop의 부재**: `Result` 컴포넌트는 `company` props를 갖지 않는다(`result.tsx` line 14-16: `{ sessionId: string }`). `sendInterviewSummaryResult`의 3번째 인수 `version`은 `company` 문자열로 쓰이고 있지만, `Ats2WebhookService`는 이를 URL 생성 시의 `version` 세그먼트에만 사용한다(line 90-93). `isCustom=false`인 경우 `version`이 URL에 나타나지 않으므로, `result.tsx`에서는 `company` 없이 호출할 수 있다(`sendInterviewSummaryResult(sessionId, false)`로 가능).
