# 지원자 서머리 운영 DB 투입 절차(job_route_urls + job_applicant_summary_configs)

작성일: 2026-09-09
최종 갱신: 2026-09-09
상태: 계획 중(**미실행**. dev에서 연동 확인 완료)

## 개요

company2AP의 모집 `company2-ap-v3` 채용 플로우에 지원자 서머리 생성 페이지를 삽입하고,
어떤 답변을 AI 면접에 넘길지 정하는 설정 행을 투입한다. **2개 테이블에 대한 INSERT가 필요**하며,
한쪽만 하면 플로우가 막다른 길이 된다(§1-3).

- dev 절차: [20260905-applicant-summary-route-url-insert.md](docs/work/plan/2026/20260905-applicant-summary-route-url-insert.md)
- 구현 플랜: [20260830-applicant-summary-generalization-plan.md](docs/work/plan/2026/20260830-applicant-summary-generalization-plan.md) §10
- 요건: `docs/requirements/20260830_applicant-summary-generalization.md` §3.1 / §3.6

## dev에서의 실적(2026-09-09)

같은 SQL을 dev에 적용하고, 지원자 플로우를 통과시켜 연동을 확인했다.

| 확인 항목 | 결과 |
| --- | --- |
| 생성 페이지를 거친다 | 200(`/generating-applicant-summary/company2-ap-interview-v1`) |
| 서머리 생성 API | 201 Created · **1초 미만**(`needs_llm_summary=false`라 LLM을 호출하지 않는다) |
| 직무 경력 읽기 | `Loaded personal info sections=1 from steps=1` |
| 식별자 | `question_group_id=job-applicant-summary`(DB 경로의 고정값) |
| `applicantSummaryId`의 전달 | `/controller/next` → `enter-name-only` → `camera-check`에 부여 |
| 면접에서의 동작 | **사전 입력한 직무 경력을 바탕으로 질문했다**(실기기 확인) |

## 1. 실행 전에 충족할 것

| # | 전제 | 충족하지 못하면 어떻게 되는가 |
| --- | --- | --- |
| 1-1 | **운영 릴리스에 구현이 실려 있을 것.** 설정 테이블 · DB 해석 창구 · personalInfo 데이터 소스 · 직무 경력 프롬프트의 4가지 | 설정을 해석하지 못해 생성 페이지에서 멈춘다 / 사전 정보가 면접에 전달되지 않는다 |
| 1-2 | **`job_route_urls`와 `job_applicant_summary_configs`의 INSERT를 동일 트랜잭션에서 할 것** | 생성 페이지 행만 넣으면 `summaryConfig`가 `null`이 되어 「문제가 발생했습니다」로 **플로우가 막다른 길**이 된다(company2는 프론트엔드 config를 갖지 않으므로 fallback하지 않는다) |
| 1-3 | 진행 중인 지원자가 없는 시간대를 고를 것 | 진척의 `order` 참조가 삽입으로 어긋난다 |

### 운영 릴리스에 구현이 실려 있는지 확인

지원자용 공개 API에서 `routeUrls`를 읽을 수 있다. **투입 전은 9건 · 투입 후는 10건**이 된다.

```
curl -s "https://app.entry-interview.app0.example/api/companies/company2-ap/jobs/company2-ap-v3" | jq '.routeUrls | length'
```

## 2. 왜 SQL 직접 투입인가(seed로는 들어가지 않는다)

`prisma/seeds/production/data/jobs.json`의 `routeUrls`를 고쳐도 **운영에는 반영되지 않는다**.

| 경로 | 호출 원본 | 반영 대상 |
| --- | --- | --- |
| `seedCompanyJobDataFromJson()` | `seedLocalOnly()`만(`prisma/seed.ts:69`) | **local만** |
| `seedProductionCompanyJobDataFromJson()` | **어디에서도 호출되지 않는다**(`prisma/seed.ts`에 import 없음) | 없음 |

jobs.json 쪽의 행 추가(PR #5412)는 **local seed와 정의의 기록**을 위해 하고 있다.

## 3. 실행 전 확인 SELECT

**모두 실행해 기대값과 일치하는 것을 확인한 뒤 4로 넘어간다.**
`(2)`의 출력은 롤백 자료로 실행 기록에 남긴다.

```sql
SELECT current_database(), inet_server_addr(), current_user;
```

```sql
SELECT j.id AS job_id, j.company_id, j.company_code, j.code, j.title, j.is_active, j.deleted
FROM jobs j
WHERE j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3';
```

대상 모집이 1건으로 좁혀지고 `deleted = false`일 것.

```sql
SELECT r.*
FROM job_route_urls r
JOIN jobs j ON j.id = r.job_id
WHERE j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3'
ORDER BY r."order";
```

**모든 컬럼을 기록해 둔다.** 이것이 롤백 자료가 된다.

```sql
SELECT count(*) AS all_rows,
       count(*) FILTER (WHERE deleted = false) AS active_rows,
       count(*) FILTER (WHERE deleted = true) AS deleted_rows,
       count(*) FILTER (WHERE url LIKE '/generating-applicant-summary/%') AS generating_rows,
       count(*) FILTER (WHERE "order" >= 1000) AS parked_range_used,
       max("order") AS max_order
FROM job_route_urls r
JOIN jobs j ON j.id = r.job_id
WHERE j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3';
```

**이 1개가 가장 중요하다.** 읽는 법은 다음과 같다.

| 열 | 의미 | 진행해도 되는 값 |
| --- | --- | --- |
| `active_rows` | 지원자가 거치는 동선의 행 수. 공개 API의 건수와 일치한다 | 9 |
| `deleted_rows` | **논리 삭제 행. `order`를 점유하므로, 대피 UPDATE의 건수가 이에 따라 달라진다** | 몇 행이든 되지만 값을 기록한다 |
| `generating_rows` | 생성 페이지 행이 이미 있는가(재실행 방지) | 0 |
| `parked_range_used` | 대피처(1000번대)가 비어 있는가 | 0 |

> **dev에서는 `all_rows = 13`(유효 9 + 논리 삭제 4)이었다.** 공개 API는 `deleted = false`로 거르므로
> (`src/libs/route-urls-extension.ts:136-138`), **API의 건수를 DB의 행 수와 혼동하지 않는다**.
> 대피 UPDATE의 건수는 `all_rows` 쪽으로 센다.

```sql
SELECT count(*) AS config_rows
FROM job_applicant_summary_configs c
JOIN jobs j ON j.id = c.job_id
WHERE j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3';
```

기대값은 0. 1 이상이면 이미 투입된 것이므로 4를 실행하지 않는다.

```sql
SELECT count(*) AS in_flight
FROM user_recruitment_flow_sessions s
JOIN jobs j ON j.id = s.job_id
WHERE j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3'
  AND s.deleted = false
  AND s.status = 'in_progress';
```

진행 중인 지원자. 0이 바람직하다. 1 이상이면 시간대를 다시 고른다.

## 4. 투입 SQL

**`BEGIN;`부터 `COMMIT;`까지를 한 번에 실행한다.** 도구에 따라서는 문장 단위 실행에서 세션이 닫혀
암묵적으로 롤백된다(dev에서 실제로 일어났다).

`order` 대피를 2단계로 나누는 것은, `(job_id, order)`가 `DEFERRABLE`이 아닌 UNIQUE INDEX
(`prisma/migrations/20260311021232_add_job_route_urls/migration.sql:20`)라서
`SET "order" = "order" + 1` 1문장이 행의 처리 순서에 따라 중복 키로 실패할 수 있기 때문이다.
**대피 UPDATE에 `deleted` 조건을 넣지 않는** 것은 논리 삭제 행도 `(job_id, order)`를 점유하기 때문이다.

```sql
BEGIN;

UPDATE job_route_urls r
SET "order" = r."order" + 1000, updated_at = now()
FROM jobs j
WHERE j.id = r.job_id
  AND j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3'
  AND r."order" >= 6;

UPDATE job_route_urls r
SET "order" = r."order" - 999, updated_at = now()
FROM jobs j
WHERE j.id = r.job_id
  AND j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3'
  AND r."order" >= 1000;

INSERT INTO job_route_urls (company_id, company_code, job_id, "order", url)
SELECT j.company_id, j.company_code, j.id, 6,
       '/generating-applicant-summary/company2-ap-interview-v1'
FROM jobs j
WHERE j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3'
  AND j.deleted = false;

INSERT INTO job_applicant_summary_configs
  (job_id, job_route_url_id, is_enabled, selector, needs_llm_summary,
   summary_version, slice_by_section, enable_embedded_q, redirect_url)
SELECT j.id, r.id, true,
       '{"groupCodes": ["work_history"]}'::jsonb,
       false, NULL, false, false, NULL
FROM jobs j
JOIN job_route_urls r ON r.job_id = j.id
WHERE j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3'
  AND j.deleted = false
  AND r.deleted = false
  AND r.flow_step_type = 'personalInfo';

SELECT r."order", r.url, r.flow_step, r.flow_step_type, r.step_title
FROM job_route_urls r
JOIN jobs j ON j.id = r.job_id
WHERE j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3'
  AND r.deleted = false
ORDER BY r."order";

SELECT c.id, c.is_enabled, c.selector, c.needs_llm_summary, c.enable_embedded_q,
       r."order" AS target_order, r.flow_step_type, r.url AS target_url
FROM job_applicant_summary_configs c
JOIN job_route_urls r ON r.id = c.job_route_url_id
JOIN jobs j ON j.id = c.job_id
WHERE j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3';

COMMIT;
```

### COMMIT 전에 확인할 값

**하나라도 어긋나면 `COMMIT` 대신 `ROLLBACK;`을 입력한다.**

첫 번째 SELECT(유효 행만)

| order | url | flow_step_type |
| --- | --- | --- |
| 5 | `/personal-info/{step_access_uid}` | `personalInfo` |
| **6** | **`/generating-applicant-summary/company2-ap-interview-v1`** | **NULL** |
| 7 | `/interview-setup/enter-name-only/mobile` | `aiInterview` |

**10행 · `order` 1~10의 연번**일 것. order 6은 `flow_step` 이후가 모두 NULL
(`buildRecruitmentFlowSteps()`가 건너뛰므로, 지원자에게 보이는 스텝 수는 7 그대로 변하지 않는다).

두 번째 SELECT(설정 행)

**1행만 반환되고 `target_order = 5` / `flow_step_type = personalInfo` / `is_enabled = t`**일 것.

> **`job_route_url_id`는 personal-info 행을 가리킨다(생성 페이지 행이 아니다).**
> 설정은 「해석 대상 스텝」에 붙고, 답변 저장소는 그 스텝의 `flow_step_type`으로 결정된다(요건서 §3.1 / §3.6).
> 잘못 지정하면 `resolveApplicantAnswerStore`가 `null`을 반환해 config 경로로 떨어지고, 막다른 길이 된다.

## 5. 실행 후 확인

```
curl -s "https://app.entry-interview.app0.example/api/companies/company2-ap/jobs/company2-ap-v3" \
  | jq '.routeUrls | map({order, url, flowStepType})'
```

**10건**이 반환되고 order 6이 생성 페이지일 것.

### 실기기로 통과시키기

**`/introduction`부터 신규로 1회 통과시킨다.** 기존 세션은 진척이 기록되어 있어,
personal-info를 지난 상태라면 생성 페이지에 들어가지 않는다.

| # | 확인 |
| --- | --- |
| 1 | 기본 정보 입력에서 **직무 경력을 입력**한다 |
| 2 | 생성 페이지를 **순식간에 통과**한다(`needs_llm_summary=false`라 대기 0) |
| 3 | 면접 URL에 **`?applicantSummaryId=...`가 붙는다** |
| 4 | 직무 경력 섹션에서 **면접관이 회사명 · 재직 기간 · 직종을 제시하고, 퇴직 사유만 묻는다** |

### 로그로 확인

```
.claude/skills/log-collection/scripts/fetch_logs.sh service:generate-api-entry-interview-production app2-entry-prod \
  "<시작>" "<종료>" '"applicant"'
```

`Loaded personal info sections=1 from steps=1`과 `status=generated`가 나올 것.
**개인정보는 로그에 남기지 않는 설계**이므로, 건수와 id만이 단서가 된다.

## 6. 원상 복구

**`is_enabled`를 false로 하는 것만으로는 되돌아가지 않는다.** 설정 행이 무효가 되면 해석 순서가 프론트엔드 config로 떨어지는데,
company2는 config를 갖지 않으므로 `null`이 되어, 생성 페이지가 「문제가 발생했습니다」로 멈춘다.
**반드시 둘 다 되돌린다.**

### A. 참조가 없는 경우(물리 삭제해 투입 전 상태로 되돌린다)

```sql
BEGIN;

DELETE FROM job_applicant_summary_configs c
USING jobs j
WHERE j.id = c.job_id
  AND j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3';

DELETE FROM job_route_urls r
USING jobs j
WHERE j.id = r.job_id
  AND j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3'
  AND r.url LIKE '/generating-applicant-summary/%';

UPDATE job_route_urls r
SET "order" = r."order" + 1000, updated_at = now()
FROM jobs j
WHERE j.id = r.job_id
  AND j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3'
  AND r."order" >= 7;

UPDATE job_route_urls r
SET "order" = r."order" - 1001, updated_at = now()
FROM jobs j
WHERE j.id = r.job_id
  AND j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3'
  AND r."order" >= 1000;

SELECT r."order", r.url
FROM job_route_urls r
JOIN jobs j ON j.id = r.job_id
WHERE j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3'
  AND r.deleted = false
ORDER BY r."order";

COMMIT;
```

투입 전과 같은 **유효 9행 · order 1~9의 연번**으로 돌아올 것.

### B. 지원자가 이미 거친 경우(논리 삭제만)

`user_recruitment_flow_steps`에서 생성 페이지 행이 참조되고 있는 경우는, 이력이 깨지지 않도록 논리 삭제에 그친다.

```sql
SELECT count(*) AS referenced
FROM user_recruitment_flow_steps s
JOIN job_route_urls r ON r.id = s.job_route_url_id
JOIN jobs j ON j.id = r.job_id
WHERE j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3'
  AND r.url LIKE '/generating-applicant-summary/%';
```

1 이상이면 A가 아니라 다음을 사용한다.

```sql
BEGIN;

UPDATE job_applicant_summary_configs c
SET is_enabled = false, deleted = true, deleted_at = now(), updated_at = now()
FROM jobs j
WHERE j.id = c.job_id
  AND j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3';

UPDATE job_route_urls r
SET deleted = true, deleted_at = now(), updated_at = now()
FROM jobs j
WHERE j.id = r.job_id
  AND j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3'
  AND r.url LIKE '/generating-applicant-summary/%';

COMMIT;
```

**`order`는 당기지 않는다.** 읽기는 `deleted = false` + `order` 오름차순이므로 결번이 있어도 동선은 성립한다.
다만 논리 삭제 행은 `(job_id, order)`를 계속 점유하므로, **재투입 시에는 §3의 `deleted_rows`가 늘어난 것을 전제로 다시 센다**.

## 7. 주의

- **SQL은 dev / 운영에서 동일하다.** 대상을 `company_code` + `jobs.code`로 조회하기 때문이다(`jobs.id`는 환경마다 다른 UUID)
- **`selector`를 `{"groupCodes": ["work_history"]}`로 했다.** 이것으로 직무 경력만 전달되고, 기본 정보(성명 · 생년월일 · 성별 · 전화 · 메일 · 주소)는 제외된다. 학력도 들어가지 않는다
- **`enable_embedded_q`는 false 그대로.** true로 하면 기업별 질문 YAML이 백엔드에 없으므로 면접 중에 500이 된다
- **`needs_llm_summary`는 false.** LLM을 호출하지 않으므로 생성 대기가 발생하지 않고, 지원자가 기본 정보를 고칠 때마다 다시 만들어진다

## 8. 미확인

- **DB 아젠다의 덮어쓰기.** `job_interview_configs` 행이 있고 `job_interview_sections`가 1건 이상 있으면,
  YAML의 중간 섹션이 DB 쪽으로 교체된다. 섹션 마스터에 `company2-ap` 계열 행이 1건도 없으므로,
  DB 아젠다가 유효하면 `work_history`를 `prompt_version: company2-ap_v2`로 선택할 수 없어 프롬프트 변경이 반영되지 않는다.
  **dev에서는 사전 정보를 바탕으로 한 질문이 나왔으므로, dev에서는 문제가 되지 않았다.** 운영 상태는 미확인

```sql
SELECT count(*) AS section_rows
FROM job_interview_sections s
JOIN job_interview_configs c ON c.id = s.job_interview_config_id
JOIN jobs j ON j.id = c.job_id
WHERE j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3';
```

## 9. 참조

- dev 절차: [20260905-applicant-summary-route-url-insert.md](docs/work/plan/2026/20260905-applicant-summary-route-url-insert.md)
- 구현 플랜 §10: [20260830-applicant-summary-generalization-plan.md](docs/work/plan/2026/20260830-applicant-summary-generalization-plan.md)
- 요건: `docs/requirements/20260830_applicant-summary-generalization.md`
- 운영 seed의 jobs.json: PR #5412
