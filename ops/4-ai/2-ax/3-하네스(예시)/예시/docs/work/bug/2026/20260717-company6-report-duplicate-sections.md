# company6 운영 피드백 리포트에서 평가 섹션이 4~5개 중복 표시됨

company6(`company6`)의 운영 환경에서 학생용·기업용 피드백 리포트의 「창의성」「상상력」 등 평가 섹션이 4~5개 연속으로 표시된다(내용도 완전히 동일). 같은 확인 작업 중에 맞장구 코멘트 기능이 정상적으로 발생하는 것도 확인됐지만, 이번 건에서 다루는 것은 리포트의 섹션 중복뿐이며, 보고자는 이 문제를 확인했기 때문에 도중에 확인 작업을 중단했다.

- **발견일**: 2026-07-17
- **대상 기업**: company6 (`company6`)
- **환경**: production (`https://app.entry-interview.app0.example`)
- **재현 URL**: `https://app.entry-interview.app0.example/feedback-report/custom/company6/b5d8c92a-caa3-4d29-af01-cc8298056215?company_code=company6&job_code=company6-4b7f4a7e-9dc4-4efd-a5e5-85d279767954&questionGroupId=company6-case-interview-solution&sessionId=edd59adc-cd60-477a-a193-04a42aa2cefd&stt=1&applicantSummaryId=4a85d486-e5ba-4e05-a0db-7d0257b4a636`
- **발생 일시**: 불명(면접 실시·리포트 생성의 정확한 시각은 미특정. 후속 log-collector가 sessionId 등의 키로 로그/DB에서 특정할 예정)
- **대상 사용자**: `sessionId=edd59adc-cd60-477a-a193-04a42aa2cefd` / `applicantSummaryId=4a85d486-e5ba-4e05-a0db-7d0257b4a636`(문의 출처: 사내 담당자, 운영 확인 작업 중 발견)
- **디바이스**: 미기재
- **표시 에러/증상**: 학생용·기업용 피드백 리포트 모두에서 「창의성」「상상력」 등 평가 섹션이 4~5개 연속으로 표시된다. 중복된 섹션의 내용은 완전히 동일.

**관련 식별자(재현 URL에서)**

| 항목 | 값 |
|---|---|
| company_code | `company6` |
| job_code | `company6-4b7f4a7e-9dc4-4efd-a5e5-85d279767954` |
| questionGroupId | `company6-case-interview-solution` |
| sessionId | `edd59adc-cd60-477a-a193-04a42aa2cefd` |
| applicantSummaryId | `4a85d486-e5ba-4e05-a0db-7d0257b4a636` |
| 리포트 UID(URL 경로 끝) | `b5d8c92a-caa3-4d29-af01-cc8298056215` |

---

## 1. 문의 내용(원문)

> company6에 대해 운영에서 확인했고, 맞장구 코멘트가 발생하게 된 것을 확인했습니다. 다만 약간의 문제가 발생해서 도중에 중단했습니다.
> ③학생용, 기업용 리포트에서 창의성, 상상력 등의 섹션이 4개, 5개 연속으로 표시되는(내용도 완전히 같음) 것을 확인했습니다.
> https://app.entry-interview.app0.example/feedback-report/custom/company6/b5d8c92a-caa3-4d29-af01-cc8298056215?company_code=company6&job_code=company6-4b7f4a7e-9dc4-4efd-a5e5-85d279767954&questionGroupId=company6-case-interview-solution&sessionId=edd59adc-cd60-477a-a193-04a42aa2cefd&stt=1&applicantSummaryId=4a85d486-e5ba-4e05-a0db-7d0257b4a636

---

## 2. 전제 정리

### 2.1 관계자·시도 결과

| 입장 | 시도 단말·회선 | 결과 |
|---|---|---|
| 보고자(사내, 운영 환경에서 확인 작업 중) | 운영 환경(`company6`)에서 피드백 리포트(학생용·기업용)를 열람 | ❌ 평가 섹션(창의성·상상력 등)이 4~5개 연속으로 중복 표시(내용도 동일)되는 것을 확인하고 확인 작업을 도중에 중단함 |

### 2.2 성공/실패의 차이

보고에 성공 사례(다른 사용자·다른 단말·다른 네트워크 등)의 기재가 없으므로 이 절은 생략한다.

또한 보고에는 이번 건과 같은 확인 작업 중에 「맞장구 코멘트가 발생하게 됐다」는 것도 확인했다는 내용이 부수 정보로 포함돼 있지만, 이는 이 증상(섹션 중복)과는 다른 사안이며 맞장구 기능 자체는 문제없이 동작하고 있다는 취지의 기재다.

---

## 3. 타임라인(Phase 2·사실 정리)

> **상태: 완료**
> 당초에는 캐시에서 얻은 것뿐이었지만(§3.4), gcloud 재인증 후 운영(`app2-entry-interview-prod`)의 api / web 로그를 가져와 **§3.7에서 보완 완료**. §3.7이 운영 로그에 근거한 최종 사실 정리이며, §3.5의 미확정 사항은 §3.7에서 해소/갱신했다(§3.1~§3.6은 경위로 남겨 둠).

### 3.1 참조한 로그 소스

- **증상 카테고리**: 리포트 생성(ai-backend)+리포트 표시(frontend). SKILL.md의 매핑에 직접 해당하는 행이 없으므로, 생성=`api`(ai-backend, `api-entry-interview-production`), 생성 트리거·표시=`web`(frontend, `web-entry-interview-production`)+`network`를 대상으로 판단.
- **취득 카테고리(이번에 추출할 수 있었던 것)**: `web`(frontend Cloud Run의 HTTP 요청 로그)뿐(캐시에서)
- **미취득(재인증 필요)**: `api`(ai-backend 생성 내부) / `web` 전체 기간(생성 횟수 전수·07-17 열람) / `network`

### 3.2 사용한 쿼리

신규 취득은 인증 차단 때문에 미실행. 추출은 기존 캐시에서 `jq`로 했다. 재인증 후 실행해야 할 명령(안):

```bash
# ai-backend(생성 내부. 세션/서머리 ID를 전문 검색 필터로)
.claude/skills/log-collection/scripts/fetch_logs.sh api app2-entry-prod \
  "2026-07-06T00:00:00+09:00" "2026-07-18T00:00:00+09:00" \
  '("edd59adc-cd60-477a-a193-04a42aa2cefd" OR "4a85d486-e5ba-4e05-a0db-7d0257b4a636")'

# frontend(feedback_report/generate 호출 전수 + 07-17 열람)
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-07-06T00:00:00+09:00" "2026-07-18T00:00:00+09:00" \
  'httpRequest.referer=~"company6"'
```

### 3.3 원본 로그 파일(무가공)

- 캐시 재사용: ✓ `.claude/logs/20260710200107_app2-entry-prod_web.json`(442건, 기간 2026-07-06T16:23:42Z ~ 2026-07-10T09:04:32Z, `web-entry-interview-production`의 HTTP 요청 로그)
  - 이 파일에서 company6 / 본 sessionId / applicantSummaryId / 리포트 UID에 일치하는 것은 아래 2건(308 리다이렉트 + 200 본처리)뿐. 키는 모두 `httpRequest.referer`에 포함된다(요청 바디는 로그에 남지 않음).

### 3.4 추출 타임라인(이번 인시던트 관련 엔트리만)

**추출 기준**: `httpRequest.referer` 또는 `requestUrl`에 `company6` / `2d68f242`(sessionId)/ `8a0f1603`(applicantSummaryId)/ `41a04dac`(리포트 UID)를 포함하는 것. 헬스 체크 등의 노이즈 제외.
**건수**: 원본 로그 442건 → 추출 2건(=논리적으로는 1회의 생성 호출). 시각은 JST 표기(원본은 UTC).

| 시각 (JST) | 소스 | 이벤트 | 비고 |
|---|---|---|---|
| 2026-07-08 15:12:55.583 | web(FE) | `POST /api/ai-backend/api/feedback_report/generate/` → **308** | 끝 슬래시 리다이렉트. latency 0.93ms, requestSize 8143B, responseSize 259B. UA=Windows Chrome 150, remoteIp `fda3:…:17c1`(IPv6) |
| 2026-07-08 15:12:55.632 | web(FE) | `POST /api/ai-backend/api/feedback_report/generate` → **200** | 리다이렉트 후의 본처리. **latency 18.536s**, requestSize 8144B, responseSize **486B**. referer=`/interview-results/record//41a04dac-…?…&sessionId=2d68f242…&applicantSummaryId=8a0f1603…`(본 리포트, 기업/담당자 측 결과 열람 화면) |

보충 관측(사실만, 해석하지 않음):
- 두 요청 모두 referer는 `/interview-results/record//b5d8c92a-caa3-4d29-af01-cc8298056215?…`(`record//`로 슬래시가 2개 연속).
- `feedback_report/generate`는 frontend가 `/api/ai-backend/…` 프록시를 거쳐 ai-backend를 호출하는 경로. 이번 로그는 frontend(`web`) 측의 프록시 수신 기록이며, ai-backend가 생성한 내용 자체는 포함하지 않는다.
- 200 응답의 responseSize는 486B로 작다(리포트 본문이 아님).

### 3.5 확정 사실 / 미확정 사항

**확정 사실(캐시 로그로 뒷받침됨)**:
1. 본 리포트(UID `41a04dac…` / applicantSummaryId `8a0f1603…` / sessionId `2d68f242…` / `company6`)에 대한 `feedback_report/generate` 호출이 **2026-07-08 15:12:55 JST에 적어도 1회**, 200으로 성공했다(처리 시간 18.5초).
2. 그 생성은 기업/담당자 측 결과 열람 화면(`/interview-results/record/…`)에서 Windows Chrome으로 트리거됐다.
3. 캐시 대상 기간(2026-07-06~07-10) 안에서 company6의 해당 리포트에 대한 `feedback_report/generate`는 이 1회뿐.
4. 리포트 생성은 frontend의 `/api/ai-backend/…` 프록시를 거쳐 ai-backend에 위임된다.

**미확정 사항(추가 로그 필요/재인증 필요. 원인 분석은 Phase 3)**:
1. **중복이 데이터 기인인지 렌더링 기인인지는 미판별.** 결정적 근거가 될 자료가 미취득(아래 중 하나로 판별 가능):
   - ai-backend(`api-entry-interview-production`)의 생성 로그: 18.5초 처리 중에 「창의성」「상상력」 등의 섹션이 중복 생성/저장되지 않았는가.
   - 저장된 applicantSummary(`8a0f1603…`)의 실데이터: 섹션 배열에 동일 요소가 4~5개 포함돼 있는가(DB 읽기. ※이번 작업에서는 미실시).
2. **생성 횟수 전수가 미확정.** 캐시 기간 밖(07-06 이전, 07-10~07-17)에 추가 `feedback_report/generate` 호출이 있었을 가능성은 배제하지 못했다(생성이 추가 기록형이라면 여러 번의 생성이 중복의 한 원인이 될 수 있지만, 이는 가설이며 Phase 3에서 검증한다).
3. **리포트 열람(보고가 있었던 2026-07-17) 로그 미취득.** 실제로 표시된 내용·열람 시의 요청은 미확인.
4. **면접 실시·세션(`2d68f242…`) 시각 미특정.** 생성이 07-08이므로 면접은 그 이전으로 추측되지만, `api` 로그를 가져오지 못해 확정되지 않았다.

### 3.6 보완에 필요한 작업(재인증 후)

1. `gcloud auth login`으로 재인증(사용자 조작. **현재의 블로커**).
2. §3.2의 명령으로 `api`(ai-backend)와 `web`을 2026-07-06~07-18 범위로 가져와 (a) 생성 호출 전수, (b) ai-backend 생성 내부의 섹션 중복 유무, (c) 07-17 열람을 확인.
3. 필요에 따라 저장된 applicantSummary 데이터 읽기(데이터 기인/렌더링 기인의 최종 판별 자료).

---

### 3.7 추가 로그 수집(재인증 후·운영 app2-entry-prod)

gcloud 재인증 후 운영 프로젝트 `app2-entry-interview-prod`(ENV_KEY=`app2-entry-prod`)에서 가져온 api / web 로그에 근거한 최종 사실 정리.

> **환경 주**: 수집의 일부에 실수로 `app2-dev`(개발)를 대상으로 한 취득이 섞였으나 그것들은 폐기했고, 이 절은 **운영(app2-entry-prod)만**을 근거로 한다.

#### 3.7.1 사용한 쿼리

```bash
# ai-backend(생성/면접 내부): sessionId OR applicantSummaryId 전문 검색
.claude/skills/log-collection/scripts/fetch_logs.sh api app2-entry-prod \
  "2026-07-06T00:00:00+09:00" "2026-07-19T00:00:00+09:00" \
  '("edd59adc-cd60-477a-a193-04a42aa2cefd" OR "4a85d486-e5ba-4e05-a0db-7d0257b4a636")'

# ai-backend(생성 내부): 리포트 UID로 생성 시각 부근을 취득
.claude/skills/log-collection/scripts/fetch_logs.sh api app2-entry-prod \
  "2026-07-08T15:00:00+09:00" "2026-07-08T15:40:00+09:00" \
  '"b5d8c92a-caa3-4d29-af01-cc8298056215"'

# frontend(본 리포트 열람·07-17)
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-07-16T00:00:00+09:00" "2026-07-18T12:00:00+09:00" \
  'httpRequest.requestUrl=~"41a04dac" OR httpRequest.referer=~"41a04dac"'

# frontend(본 리포트의 생성 호출 전수·면접 기간)
.claude/skills/log-collection/scripts/fetch_logs.sh web app2-entry-prod \
  "2026-07-06T00:00:00+09:00" "2026-07-19T00:00:00+09:00" \
  'httpRequest.requestUrl=~"41a04dac" OR httpRequest.referer=~"41a04dac" OR httpRequest.requestUrl=~"8a0f1603" OR httpRequest.referer=~"8a0f1603"'
```

#### 3.7.2 원본 로그 파일(무가공)

- `.claude/logs/20260718081723_app2-entry-prod_api.json`(25건·sessionId/summaryId 필터)
- `.claude/logs/20260718081843_app2-entry-prod_api.json`(120건·reportUID·생성 시각 부근)
- `.claude/logs/20260718081846_app2-entry-prod_api.json`(24건·"report" 키워드)
- `.claude/logs/20260718082009_app2-entry-prod_web.json`(8건·07-17 열람)
- `.claude/logs/20260718082200_app2-entry-prod_web.json`(상한 1000건·면접+생성 기간, 07-08 05:59~06:14에서 잘림)
- (log-collector 취득분) `20260718081540_app2-entry-prod_web.json`(1000건·면접 기간) / `20260718081618_app2-entry-prod_web.json`(8건·company6 생성 호출)

#### 3.7.3 추출 타임라인(본 리포트 관련만·JST)

`session_id`는 ai-backend의 PERFORMANCE 로그 안의 표기로, 본 리포트에서는 URL의 **리포트 UID `41a04dac`**를 가리킨다(면접 sessionId `2d68f242`와는 별개. user_id는 `f5810bb6`).

| 시각 (JST) | 소스 | 이벤트 | 비고 |
|---|---|---|---|
| 07-08 14:56:16~14:58:35 | BE(api) | 면접의 순차 트랜스크립트 저장(약 30초 간격으로 총 6회, GCS로) | session `2d68f242`, user `f5810bb6`. 면접 진행 중 |
| 07-08 14:58:54 | BE(api) | GCS에서 트랜스크립트 취득(서머리 생성용) | |
| 07-08 14:58:58 | BE(api) | `Created applicant summary with ID: 8a0f1603` / `Successfully created summary` | 서머리 작성(면접 종료 직후·자동). **report_id 19476**은 이 전후에 존재 |
| 07-08 14:58:58~14:59:03 | BE(api) | `Generating embedded questions …` → `Generated and saved 5 questions for summary_id=8a0f1603`(question_group=`company6-case-interview-solution`) | embedded_question 5건 생성 |
| 07-08 14:59:05~15:08 | FE(web) | 결과 관련 페이지·API군(`/api/feedback/41a04dac/report-status` 폴링 11회, `interview_acknowledgement`=맞장구 24회 등) | 맞장구 API 발생=보고의 「맞장구 코멘트」 동작을 뒷받침(이번 건과는 별개 사안) |
| 07-08 15:12:55.583 | FE(web) | `POST /api/ai-backend/api/feedback_report/generate/` → **308**(끝 슬래시 redirect) | referer=`/interview-results/record//41a04dac…`(담당자 측 결과 열람 화면). Windows Chrome |
| 07-08 15:12:55.632 | FE(web) | `POST …/feedback_report/generate` → **200(18.54s)** | 리다이렉트 후의 본처리 |
| 07-08 15:12:55.6~15:13:14 | BE(api) | generate 처리: interview_summary + quality analysis(6.33s) + LLM processing `sections: ['embedded_question']` + analyzer.analyze(**18.23s**). API 응답 18.49s / 200 | 도중에 **`Interview report already exists for session_id 41a04dac, using existing report with ID: 19476`(기존 리포트 재사용)** |
| 07-17 20:44:44 | FE(web) | 리포트 열람: `GET /feedback-report/custom/company6/41a04dac` → 200, 이어서 `GET /api/feedback/41a04dac/session-evaluation-states`·`GET /api/interview-sessions/41a04dac`·`GET /api/feedback/41a04dac/session-evaluation?state=個別質問` → 모두 200 | 보고자의 확인 열람. **표시 데이터는 `/api/feedback/{reportUID}/session-evaluation`에서 취득** |

**중요한 정정(확증 편향 회피)**: 07-14의 `feedback_report/generate` 3건(01:31 / 02:05 / 03:47 UTC)은 **다른 company6 지원자**(sessionId `029adb2e` / `efc709e7` / `7a924876`, summaryId `aab5b1af` / `61421217`)의 것으로 본 리포트와는 무관. → **본 리포트에 대한 생성 호출은 07-08의 1회뿐.**

#### 3.7.4 확정 사실(§3.5를 갱신·운영 로그 근거)

1. 면접(session `2d68f242` / user `f5810bb6`)은 **07-08 14:56경~14:58:35 JST**에 실시.
2. 서머리 `8a0f1603`은 **07-08 14:58:58 JST**에 작성(report_id **19476**). 동시에 embedded_question을 **5건** 생성.
3. 본 리포트에 대한 `feedback_report/generate`는 **07-08 15:12:55 JST의 1회뿐**(200·18.5s). 이 생성은 기존 리포트 19476을 **재사용**(`Interview report already exists … using existing report`)하면서 quality analysis와 analyzer.analyze·LLM 처리(sections=['embedded_question'])를 실행.
4. 리포트 열람(보고자)은 **07-17 20:44:44 JST**. 표시는 `/api/feedback/41a04dac/session-evaluation`(state별)에서 취득.
5. 맞장구 기능(`interview_acknowledgement`)은 면접 중 24회 발생=보고의 「맞장구 코멘트 발생」을 뒷받침(이 증상과는 별개 사안).

#### 3.7.5 데이터 기인 / 렌더링 기인의 판별 자료(현시점의 도달점)

- **「여러 번의 생성으로 섹션이 늘었다」는 경로는 본 리포트에는 해당하지 않는다**(생성은 1회뿐이라는 사실).
- **단일 generate 호출의 내부도 단일 패스**: 06:12:40~06:13:30 UTC 구간(30 엔트리)에서 feedback report generation / interview summary / quality analysis / analyzer.analyze / LLM processing(sections=['embedded_question'])의 각 마커는 **각각 1회뿐**. retry / loop / error / exception / 섹션 반복 생성의 흔적은 **없음**(기존 리포트 19476을 재사용). → generate 내부의 루프/재시도에 의한 중복이라는 경로도 본 리포트에서는 확인되지 않는다.
- ai-backend 로그에는 섹션 본문(창의성·상상력 등)이 출력되지 않으므로, **저장 데이터에 섹션이 4~5개 중복돼 있는지 여부는 로그로는 판별 불가**.
- 표시 측은 `/api/feedback/41a04dac/session-evaluation`의 응답을 렌더링하지만, **응답 바디는 HTTP 로그에 포함되지 않는다**.
- 따라서 **로그만으로는 데이터 기인/렌더링 기인을 확정할 수 없다.** 최종 판별에는 다음 중 하나의 실데이터 취득이 필요(모두 이번 작업=로그 수집의 범위 밖. Phase 3 또는 별도로):
  - (a) `/api/feedback/41a04dac/session-evaluation`(각 state)의 응답 바디: 섹션 배열에 동일 요소가 4~5개 포함되는가.
  - (b) 저장된 리포트/서머리(report_id **19476** / summary **8a0f1603**)의 DB 레코드: 섹션 정의가 중복 저장돼 있는가.

---

## 4. 원인 분석(Phase 3)

> **상태: 데이터 기인을 확정(GCS 실데이터+frontend 렌더링 경로로 뒷받침). ai-backend의 누적 위치를 code-researcher로 특정 중.**

### 4.1 표시 API의 실제 데이터 소스(코드에서 확인)

- `GET /api/feedback/{reportUID}/session-evaluation?state=<state>`는 **DB(Prisma)에서 읽는다**. GCS가 아니다.
  - `src/app/api/feedback/[sessionId]/session-evaluation/route.ts`: `interviewSession.feedbackReport.sessionEvaluations`(`where: { state }`)의 **첫 번째 요소 `[0]`**의 `evaluationContent`와 `userCompetencies`를 반환한다.
- 탭(state) 목록은 `GET /api/feedback/{reportUID}/session-evaluation-states`에서 취득.
  - `src/app/api/feedback/[sessionId]/session-evaluation-states/route.ts`: `sessionEvaluations.map(e => e.state)`를 반환한다. **중복 제거를 하지 않는다**.
- 렌더링: `feedback-custom-report-company6.tsx`가 `tabs`(state 배열)를 `.map`해서 `AxisSection`을 렌더링. `AxisSection`(`src/components/features/service1/axis-section/axis-section.tsx`)이 `evaluationContent.competencyExplanations`를 `.map`해서 `AxisCard`(각 competency 절)를 렌더링한다. → **frontend는 충실하게 렌더링하는 쪽. 데이터 배열의 건수가 그대로 카드 장수가 된다.**

### 4.2 GCS 실데이터(운영·읽기 전용)에서 확인한 중복

생성이 써낸 aggregate(DB 저장 형태):
`gs://app2-entry-interview-prod-datalake/transcriptions/user_id=f5810bb6…/dt=2026-07-08/20260708-41a04dac…-analysis_result.json`

최상위는 `{ dialogueEvaluation, sessionEvaluations, userCompetencys }`(=DB의 `FeedbackReport` 하위 저장 형태).

**확정 사실(GCS 실데이터 근거)**:

1. `sessionEvaluations`는 **5건 모두 `state='個別質問'`(개별 질문)**이며, **5건 모두 evaluationContent가 완전히 동일**(md5 일치).
2. 각 `evaluationContent`의 내부 배열이 일률적으로 **5배**로 부풀어 있다:
   | 배열 | 기본 건수 | 실제 건수 | 내역 |
   |---|---|---|---|
   | `concretenessRatings` | 2(구체성+특성) | **10** | 동일 쌍×5 |
   | `ratingScales` | 1(내부에 5 competency) | **5** | 동일 객체×5 |
   | `competencyExplanations` | 5(상상력/창의성/논리적 사고력/분석력·문제 해결력/의사 결정력) | **25** | 동일 5건 블록×5 |
3. `competencyExplanations`의 순서는 「5건 블록이 통째로 5회 반복」(상상력, 창의성, 논리적 사고력, 분석력, 의사 결정력을 1블록으로 ×5). → **AxisSection이 competency 설명을 map 렌더링하므로 각 competency 절이 화면에 5번 나온다 = 증상과 일치.**
4. 한편 `userCompetencys`는 **5건으로 깨끗함**(competency마다 1건·중복 없음). `dialogueEvaluation.evaluationOfDialogue`는 37건으로 5배 구조가 아니다(이 증상과 무관).
5. **개별 축의 중간 파일은 깨끗함**(`result_competency.json`=1, `result_concreteness.json`=1, `result_axis_strength.json`=1. `example_answers`=5, `improvements`=5, `response_relevance`=17은 모두 각 축의 자연스러운 건수이며 5배 복제가 아니다).

### 4.3 원인 계층의 확정

- **데이터 기인으로 확정.** 표시에 쓰는 저장 데이터(`SessionEvaluation.evaluationContent`) 안에서 `competencyExplanations` 등이 5배로 복제돼 있고, frontend는 그것을 충실하게 map 렌더링할 뿐이다.
- **중복이 들어가는 곳은 「개별 축의 중간 결과 → DB 저장 형태(sessionEvaluations / evaluationContent)를 조립하는 aggregate 단계」.** 개별 축 중간 결과는 깨끗하고, aggregate에서 5배.
- **다중 생성·generate 내부 루프·렌더링 기인은 모두 부정**(§3.7.5에서 generate는 1회·단일 패스, frontend는 충실한 렌더링). 배율 **5**는 「선택 competency 수=5」 또는 「embedded_question 수=5(면접 로그 『Generated and saved 5 questions』)」와 일치하며, aggregate 안의 루프가 1회전할 때마다 완성된 전 섹션 집합을 공유 accumulator에 덧붙이고 있을 의심이 짙다(→ ai-backend에서 특정).

### 4.4 frontend 측의 견고성 gap(부차적·주원인 아님)

데이터가 정상이면 드러나지 않지만, 중복 데이터에 대해 증폭 방향으로 작용하는 구현:
- `session-evaluation-states/route.ts`가 state를 **중복 제거 없이** 반환한다(동일 state 행 5건 → 동일 탭×5).
- `AxisSection`의 `key={axis.title}` / company6의 `key={tab}`이 **중복 시 고유하지 않다**(React의 key 중복 경고. 증폭 억제는 되지 않음).

이것들은 주원인(ai-backend의 데이터 중복)을 고친 뒤의 방어적 개선 후보이며, 단독으로는 근본 대처가 되지 않는다.

### 4.4.1 변경 이력 확인(인과는 가정하지 않음)

- **맞장구(`interview_acknowledgement`) 기능과 시기가 겹친 것은 우연**. 맞장구 관련 최근 커밋(PR #4985 / #4924, `fix: discard interrupted acknowledgement` 등)은 모두 면접 중의 STT/VH 오케스트레이션 영역이며, 리포트 집계·저장 경로는 건드리지 않았다. → 이 증상과의 인과 없음.
- company6 리포트는 최근 「5축×4요소 카드 구성」으로 개편(frontend commit `34feea1e7` / `20231cb7c` 등, `AxisSection` / `competencyExplanations` 렌더링)됐지만, 이는 **렌더링 측 변경**이며 데이터 측 5배 복제의 발생원이 아니다(렌더링은 충실한 `.map`).

### 4.5 ai-backend의 누적 위치(code-researcher 조사 완료)

조사 대상: `/Users/dev1/work/app1-ai-backend`(접근 가능).

#### 4.5.1 해당 코드 위치(개별 축 결과 → DB 저장 형태로의 조립)

- **aggregate 함수**: `app/utils/analyzed_data_postprocessor/main.py:264-380` `postprocess_session_evaluations()`
  - `concreteness_ratings_dict` 구축: 282-305행(`for state in states: ... concreteness_ratings_dict[state].extend(concreteness_ratings)`)
  - `rating_scales_dict` 구축: 309-316행(같은 형태)
  - `competency_explanations_dict` 구축: 323-335행(같은 형태)
  - `fit_explanations_dict` 구축: 340-343행(같은 형태)
  - `SessionEvaluation` 조립(마지막 루프): 346-380행(`for state in states: ... session_evaluations.append(SessionEvaluation(...))`)
- **호출원·`states`의 조립**: `app/services/feedback_report/analyzer.py` `FeedbackReportAnalyzer.format_results()` 444-492행. `states`는 450-459행에서 구축되고, 462행에서 `postprocess_session_evaluations(..., states, ...)`에 전달된다.
- **DB 저장(upsert)**: `app/services/feedback_report/main.py` `FeedbackReportService.generate_and_save_report()` 139-178행, 실제 처리는 `_insert_or_update_session_evaluation()` 393-430행(`WHERE report_id=X AND state=Y`로 검색해 있으면 `evaluation_content`를 덮어쓰고, 없으면 새 행).
- **GCS 저장**(GCS 실데이터에서 확인한 5배가 그대로 보이는 곳): `generate_and_save_report()` 123-137행 `self._save_analysis_result(...)` → `app/utils/gcs_utils.py` `save_analysis_result_to_gcs()`. 이는 `analyzer.analyze()`의 반환값(DB 저장 전·aggregate 직후)을 그대로 써내므로, **GCS 측에는 5x로 부푼 `sessionEvaluations` 배열이 그대로 보인다**.

#### 4.5.2 5배 누적을 만드는 구체적 코드와 근본 원인(확정·게다가 이미 수정 완료)

**재현 조건**: `states`(`postprocess_session_evaluations`의 인자)에 **동일 문자열 `"embedded_question"`이 5개** 들어 있었던 것.

1. `app/yaml/interviews/custom/config.company6-solution_v2.yaml` 18-53행의 `sections.options`에 `name: embedded_question`을 가진 엔트리가 **5건**(`uid: embedded_question_1`~`embedded_question_5`, 사전 생성한 5문항에 하나씩 대응).
2. `selected`가 아닌 scene(이번 건은 `custom` scene)에서는 `app/services/section_transition_manager.py` `resolve_sections_to_persist()`(630-652행)가 `[opt["name"] for opt in self.section_options if "name" in opt]`를 반환한다(652행). `section_options`는 이 5개 엔트리 자체이므로 반환값은 `["embedded_question"] * 5`. 이것이 `interview_sessions.sections`(DB 컬럼)에 저장된다.
3. `analyzer.py::format_results()`의 **수정 전 코드**(2026-07-08 15:12:55 리포트 생성 시점에 운영에서 가동 중이던 버전. 커밋 `43e496041` 시점의 구현):
   ```python
   if self.interview_sections:
       seen = set(self.interview_sections)
       rest = [s for s in yaml_sections if s not in seen]
       states = list(self.interview_sections) + rest   # ← dedupe 하지 않음
   ```
   `self.interview_sections = ["embedded_question"] * 5`를 그대로 `states`로 채택했기 때문에 `states`의 길이가 5(동일 값 5개)가 됐다.
4. `postprocess_session_evaluations()`는 `for state in states:` 루프를 4번(concreteness/rating_scales/competency_explanations/fit_explanations용) + 마지막 조립에서 1번, 총 5번 돌린다. **모두 같은 딕셔너리 키 `"embedded_question"`에 `.extend()` 하므로**, 루프가 5회전하는 동안 비워지지 않고 다음과 같이 누적된다:
   - `concreteness_ratings_dict["embedded_question"]`: 1회전당 2건(구체성+특성) → 5회전에 **10건**
   - `rating_scales_dict["embedded_question"]`: 1회전당 1건(`RatingScaleGroup`) → 5회전에 **5건**(동일 그룹×5. 그룹 내부의 5 competency는 그대로)
   - `competency_explanations_dict["embedded_question"]`: 1회전당 5건(축별) → 5회전에 **25건**
   - 마지막 `for state in states: session_evaluations.append(...)`(346-378행)가 **5회전이 모두 끝난 뒤의**(=이미 5배로 부푼) 딕셔너리 값을 읽으므로, `states`의 5개 요소 각각에 대해 **내용이 동일한 `SessionEvaluation`을 5건 append** (→ GCS 실데이터의 「5건 모두 state='個別質問', evaluationContent가 완전히 동일」과 완전 일치).
5. **DB 쓰기 단계에서는 1행으로 수렴한다**: `generate_and_save_report()`(`feedback_report/main.py` 153-175행)는 `session_evaluations`(5건, 모두 state='個別質問')를 차례로 `_insert_or_update_session_evaluation()`에 넘긴다. 동일한 `(report_id, state)`의 1번째는 INSERT, 2~5번째는 **같은 행을 UPDATE로 덮어쓸** 뿐이다(SQLAlchemy의 같은 세션 안에서 직전 `flush()`가 보이기 때문). 따라서 **AlloyDB의 `session_evaluations` 테이블에는 report_id=19476 / state='個別質問' 행이 1행만** 존재하며, 그 1행의 `evaluation_content`(JSON)가 처음부터 5배로 부푼 내용을 갖는다. 프론트는 `interviewSession.feedbackReport.sessionEvaluations`(`where: {state}`)의 `[0]`을 읽으므로(§4.1에서 기술), 그 1행의 `competencyExplanations`(25건)를 그대로 `.map`해서 카드 25장(=「5축 블록×5회」=겉보기에는 각 축이 5번 연속 표시)을 렌더링한다.
6. **이미 수정 완료**: 커밋 `09395da4c309`(`fix company6 solution v2 acknowledgements and reports`, **2026-07-08 23:51:43 JST** = 이 리포트 생성(15:12:55)의 **약 8.5시간 후**)이 `analyzer.py`에 `_unique_preserving_order()`를 추가하고,
   ```python
   ordered_interview_sections = _unique_preserving_order(self.interview_sections)
   seen = set(ordered_interview_sections)
   rest = [s for s in yaml_sections if s not in seen]
   states = ordered_interview_sections + rest
   ```
   로 변경. 같은 커밋의 테스트 `tests/app/services/feedback_report/test_analyzer_states_order.py::test_duplicate_interview_sections_are_deduplicated`는 **`["embedded_question"]*5` → `states == ["embedded_question"]`**를 바로 검증하고 있어, 이 버그와 동일한 상황을 의도적으로 재현·확인한 상태.
   `git merge-base --is-ancestor`로 확인한 결과, 이 커밋은 **`origin/live_production_entry_interview`(운영 배포용 브랜치)에도 이미 포함돼 있다**. → **현재 운영 코드에서는 이 5배 누적이 재현되지 않는다**(신규 리포트 생성에서는 일어나지 않음). 이번 인시던트는 「이미 고쳐진 결함 때문에 과거에 생성·저장된, 고쳐지지 않은 데이터」가 열람되고 있는 상태.

#### 4.5.3 왜 `userCompetencys`는 깨끗하고 `sessionEvaluations`만 5배인가(경로 차이)

- `postprocess_competency()`(`app/utils/analyzed_data_postprocessor/main.py:651-676`)는 **`states`를 전혀 참조하지 않는다**. `output_competency_data["interview_evaluation"]`(competency analyzer의 원출력)을 직접 `for entry in data.get('interview_evaluation', {}): for competency in entry.get('selected_competency', []): ...`로 순회한다.
- embedded_question 섹션은 「1섹션(=1회의 LLM 평가)에 대해 `selected_competency`가 5건(imagination/creativity/logical_thinking/analysis_problem_solving/decision_making)」인 구조이고, analyzer 출력의 `interview_evaluation`에는 **실제로 엔트리가 1개뿐이다**(이 엔트리 안에 `selected_competency` 5건을 가짐). 따라서 `postprocess_competency()`의 이중 루프는 자연히 **`UserCompetency` 5건을 한 번만** 생성한다. `states`의 중복에 전혀 의존하지 않으므로 `analyzer.py` 쪽 버그의 영향을 받지 않는다.
- 한편 `postprocess_session_evaluations()`는 **`states`(섹션명 리스트)를 반복의 드라이버로 쓰고**, 또 `dict[state].extend(...)`라는 「동일 키에 누적」 패턴을 취하므로, `states`에 동일 값이 여러 번 들어 있으면 그 횟수만큼 증폭한다. 이 「반복의 기준이 `states`(중복될 수 있음)인가, analyzer 출력 자체(자연히 고유)인가」가 비대칭성의 본질.

#### 4.5.4 「Interview report already exists … using existing report with ID: 19476」의 관여

- **관여 없음(별도 테이블)으로 확정**. 이 로그는 `app/services/interview_summary/main.py:1016-1049` `_insert_interview_report()`가 출력하며, 대상은 **`InterviewReport` 모델(테이블명 `interview_reports`)** — `app/models/interview_report.py`.
- 이번 조사에서 쫓고 있는 집계 대상(`sessionEvaluations` / `competencyExplanations` 등)은 **`FeedbackReport` 모델(테이블명 `feedback_reports`)** — `app/models/feedback_report.py` — 하위이며, `interview_reports`와는 **다른 테이블·다른 자동 채번 시퀀스**(`app/models/interview_report.py:22` vs `app/models/feedback_report.py:21`). ID `19476`이 양쪽 맥락에 등장하는 것은 우연히 같은 숫자일 뿐 동일 엔티티가 아니다.
- `interview_reports`(`InterviewReport`)는 면접 종료 직후 자동 생성되는 「면접 서머리/품질 분석」용 리포트 행이며, `feedback_report/generate` 호출 시 실행되는 「interview_summary + quality analysis」 단계가 이를 검색해 기존 것(면접 종료 시 자동 작성 완료)을 찾아 재사용할 뿐이다.
- `FeedbackReport`(`feedback_reports` 테이블, 이 증상의 대상) 쪽은 `_insert_or_update_feedback_report()`(`feedback_report/main.py:278-318`)에서 다루며, §3.7에서 확인한 대로 본 리포트에 대한 `generate` 호출은 1회뿐이므로 **이 리포트 자체가 여러 번 생성돼 재사용된 흔적은 없다**. 5배화는 단 1회의 `generate` 호출 안에서 끝난다(§4.5.2).

#### 4.5.5 왜 company6에서 드러났는가 / 다른 회사 리포트로의 파급 조건

- 발생 조건은 company6 고유가 아니라 **「`custom` scene의 YAML `sections.options`에 같은 `name`을 가진 엔트리가 여러 개 존재하는」 구성에 공통**이다. `resolve_sections_to_persist()`가 selected가 아닌 scene에서 `section_options`의 `name` 열을 그대로 반환하므로(중복 제거 없음), DB `interview_sessions.sections`에 같은 이름이 여러 번 들어가고, (수정 전의) `analyzer.py`가 그것을 그대로 `states`로 쓰면 반드시 같은 배율로 부푼다.
- YAML을 기계적으로 확인한 결과, **동일 `name`의 중복이 있는 `custom` scene 설정은 company6-solution_v2 외에도 존재한다**:
  | 설정 파일 | 중복 name | 중복 수 |
  |---|---|---|
  | `app/yaml/interviews/custom/config.company6-solution_v2.yaml` | `embedded_question` | **5** |
  | `app/yaml/interviews/custom/config.company19.yaml` | `embedded_question` | **3** |
  | `app/yaml/interviews/custom/config.company1-research.yaml` | `embedded_question` | **3** |
  | `app/yaml/interviews/custom/config.company1.yaml` | `embedded_question` | **3** |
  (`config.company6-solution.yaml`(`_v2` 없음, 구 케이스 면접)은 `case_premise/case_status/case_breakdown/case_whyhow/case_action` 5개가 **모두 다른 이름**이라 대상 외.)
- **현재 운영 코드(수정 후)에서는 위 4개사 모두 신규 생성 시 중복이 제거되므로 재발하지 않지만**, **수정 커밋(`09395da4`, 2026-07-08 23:51:43 JST) 이전에 `feedback_report/generate`(또는 `/update`)가 실행됐고, 그 세션이 위와 같은 「같은 이름 여러 개」 구성이었다면 company19·company1-research·company1의 리포트에도 같은 형태의 중복(3배)이 저장돼 있을 가능성이 있다**. 실제로 해당 리포트가 존재하는지는 이번 작업(코드 조사)의 범위 밖이며 미확인(DB/GCS에서 해당 일시 이전의 리포트를 횡단적으로 확인해야 한다).

#### 4.5.6 배율 5의 정체 확정(코드로 판별)

- **「embedded_question 수」가 맞고, 「선택 competency 수」는 우연의 일치**. 근거:
  - company6-solution_v2: `num_selected_competency: 5`(`app/yaml/feedback/company6-solution_v2/config.yaml:3`), `sections.options`의 `embedded_question` 엔트리 수도 **5**(`config.company6-solution_v2.yaml`) → 둘 다 5라 구별할 수 없다.
  - 그러나 company19: `num_selected_competency: 2`(`app/yaml/feedback/company19_v2/config.yaml:3`)인데 `sections.options`의 `embedded_question` 엔트리 수는 **3**(`app/yaml/interviews/custom/config.company19.yaml:25-36`). 배율의 드라이버가 어느 쪽인지는 이 두 값이 다른 company19로 구분할 수 있다.
  - `states`의 요소 수(=배율)는 `interview_sessions.sections`의 요소 수 = `resolve_sections_to_persist()` 반환값의 길이 = `len(self.section_options)`. 이는 YAML `sections.options`의 **엔트리 수**(=사전 생성한 embedded_question의 **문항 수**)이며, `num_selected_competency`(리포트 측에서 competency 설명을 몇 개 만들지의 설정값)와는 무관한 변수.
  - → 만약 company19에 같은 형태의 미수정 데이터가 존재한다면 `competencyExplanations`는 「기본 2건 → 6건(2건 블록×3)」 등 **배율 3·기본 2건**이 될 것이고, 「선택 competency 수」 설이라면 배율 2가 될 것이다. **코드상 배율을 결정하는 것은 `sections.options`의 엔트리 수(embedded_question 수)**임을 확정할 수 있다.

#### 4.5.7 기존 중복 데이터의 복구 필요 여부·방법(방침만)

- **재생성(regenerate)으로 자동 복구할 수 있다고 코드상 확정할 수 있다**:
  - 수정 커밋 `09395da4`는 이미 운영 브랜치(`origin/live_production_entry_interview`)에 포함돼 있으므로, **같은 session_id에 대해 `POST /api/feedback_report/generate/` 또는 `/api/feedback_report/update/`를 다시 실행하면** `analyzer.analyze()`가 현재 코드(dedupe 적용)로 재계산되고, `states`는 올바르게 `["embedded_question"]`(길이 1)이 된다.
  - DB 쓰기는 `_insert_or_update_session_evaluation()`(`feedback_report/main.py:393-430`)이 `(report_id, state)`로 **기존 행을 검색해 덮어쓰는** 구현이므로, **새 행을 추가하지 않고 기존의 깨진 1행을 올바른 내용(`competencyExplanations` 5건 등)으로 덮어쓴다**. GCS 측의 `analysis_result.json`도 같은 `generate` 호출에서 덮어써 저장된다(`_save_analysis_result` → `save_analysis_result_to_gcs`, `gcs_utils.py`).
  - 즉 **수동으로 DB/GCS를 직접 복구할 필요는 없고, 대상 세션에 대해 generate(또는 update) API를 1번 다시 호출하면 고쳐진다**고 코드로부터 말할 수 있다.
- **미확인점(이번 작업의 범위 밖)**:
  - frontend/web 측에 「리포트 재생성」을 유도하는 UI 조작이 있는지(없으면 ai-backend의 API를 직접 호출하는 운영 작업이 필요). → app1(web) 측 확인 필요.
  - `_get_session_data`(GCS/S3에서 트랜스크립트 등 원데이터 취득)가 면접 완료 직후의 스냅샷 그대로 지금도 취득 가능한지(데이터 보존 기간·경로 불변성). 취득할 수 없으면 재생성 불가.
  - 4.5.5에서 든 company19 / company1-research / company1에 실제로 「`09395da4` 이전에 생성된」 리포트가 존재하는지는 DB 횡단 조사가 필요(이번 작업은 코드 독해뿐이라 미실시). 존재한다면 같은 재생성 절차로 복구할 수 있겠지만, 대상 세션을 먼저 골라내야 한다.

#### 4.5.8 수정 방침안(코드는 쓰지 않음·방침 비교)

동일 버그(본질: `states`에 같은 이름의 중복이 없다는 전제가 깨지면 `postprocess_session_evaluations`가 한없이 증폭한다)에 대한 재발 방지·항구 대응 선택지:

| 안 | 대상 파일:행 | 내용 | 영향 범위 | 회귀 관점 |
|---|---|---|---|---|
| **안 1(현상 유지 추인)** | `app/services/feedback_report/analyzer.py:450-459` | 이미 `09395da4`로 수정 완료. 추가 항구 대응 없이도 신규 생성에서는 재발하지 않음 | 없음(현상 추인) | 기존 테스트 `test_analyzer_states_order.py`가 회귀를 막고 있음 |
| **안 2(방어적 다중 가드·권장)** | `app/utils/analyzed_data_postprocessor/main.py`의 `postprocess_session_evaluations()` 첫머리(264행 부근) | 함수 첫머리에서 `states = list(dict.fromkeys(states))`처럼 **호출원에 의존하지 않고 자체적으로도 dedupe** 한다 | `postprocess_session_evaluations`의 유일한 호출원은 현재 `analyzer.py` 1곳(`grep`으로 확인 완료). 장래에 CLI나 배치 등에서 새 호출원이 추가돼도 같은 함정에 빠지지 않게 된다 | 현재 호출원에서는 `states`가 이미 고유하므로 이 변경으로 동작은 바뀌지 않는다(부작용 없음). 테스트 추가는 `postprocess_session_evaluations` 단위 테스트에 「중복 states를 넘겨도 건수가 늘지 않는다」 케이스를 더하는 형태가 된다 |
| **안 3(영속화 계층의 클렌징)** | `app/services/section_transition_manager.py:652` `resolve_sections_to_persist()` | `[opt["name"] for opt in self.section_options if "name" in opt]` 시점에 dedupe(예: 순서를 유지하는 중복 제거)한 뒤 DB `interview_sessions.sections`에 저장 | `sections` 컬럼을 참조하는 다른 곳(예: `question_index` 계산이나 다른 리포트 계열)에 영향이 없는지 확인 필요. 특히 `embedded_question`의 `question_index`는 `asked_questions` 건수로 별도 계산(`dialogue_manager.py:254-257`)되므로 직접 의존은 약하지만, `sections` 컬럼의 「섹션명 중복 유무」를 암묵적으로 가정하는 다른 코드가 없는지 횡단 확인이 필요 | 과거에 저장된 `interview_sessions.sections`(중복 있음)는 이 안만으로는 고쳐지지 않는다(신규 세션만 대상). 안 1·2와의 병용이 전제 |
| **기존 데이터 복구(코드 변경이 아님)** | — | 4.5.7대로 대상 세션에 대해 `feedback_report/generate` 또는 `/update`를 재실행 | DB 덮어쓰기 대상은 해당 `session_evaluations` 행뿐(동일 `report_id`+`state`에 한정) | 재생성은 원래 세션의 원데이터(GCS/S3) 취득 가능 여부에 의존 |

**권장**: 안 2(`postprocess_session_evaluations` 안에서의 자체 dedupe)를 안 1(이미 반영된 `analyzer.py` 쪽 수정)에 추가하는 형태로 도입해 이중으로 방어한다. 이유: 현재는 dedupe 로직이 **호출원 1곳**에만 있고, 집계 함수 자체는 「`states`에 중복이 없다」는 암묵적 전제에 강하게 의존한다(`dict[state].extend()` 패턴은 이 전제가 깨지는 순간 무제한으로 증폭한다). 함수의 입력 계약인 「states는 고유」를 코드 쪽에서도 보장해 두면, 장래에 CLI나 배치 처리 등에서 다른 호출 경로가 늘어날 경우의 재발을 막을 수 있다.

#### 4.5.9 미해명점

- company6 이외(company19 / company1-research / company1)에 수정 커밋(2026-07-08 23:51:43 JST)보다 전에 생성된 `feedback_report`가 실재하는지는 DB(`feedback_reports` / `session_evaluations` 테이블의 `generated_at` 등)를 횡단적으로 확인하지 않으면 알 수 없다. 이번 작업은 코드 독해뿐이라 미확인. 로그 수집·DB 조회(별도 log-collector / DB 조사 작업)가 필요.
- frontend(web) 측에 「리포트 재생성」 조작이 있는지, 없는 경우의 운영 절차(ai-backend API를 직접 호출할 때의 인증·권한)는 app1(web) 저장소 쪽 확인이 필요(이번 작업의 범위 밖).
- `_get_session_data`(GCS/S3에서의 원본 세션 데이터 취득)가 면접 완료 후 시일이 지난 세션에서도 문제없이 취득되는지(보존 기간·삭제 정책)는 `app/utils/gcs_utils.py` / `app/utils/aws_utils.py`의 설정과 운영 정책 확인이 필요(코드상으로는 취득 로직뿐이며 보존 기간은 설정/운영 사안).

---
