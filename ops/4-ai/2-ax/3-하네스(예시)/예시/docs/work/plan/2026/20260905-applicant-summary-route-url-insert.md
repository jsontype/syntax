# 지원자 서머리 생성 페이지 행의 DB 투입 절차(job_route_urls)

작성일: 2026-09-05
최종 갱신: 2026-09-05
상태: 계획 중(**미실행**. SQL 준비까지가 이 파일의 범위)

## 개요

company2AP의 모집 `company2-ap-v3` 채용 플로우에, 지원자 서머리 생성 페이지
`/generating-applicant-summary/company2-ap-interview-v1`을 **`/personal-info/` 뒤 · AI 면접 앞**에 1개 스텝으로 삽입한다.

- 구현 플랜: [20260830-applicant-summary-generalization-plan.md](docs/work/plan/2026/20260830-applicant-summary-generalization-plan.md) §3 Phase 1 / §3 Phase 4
- 제약의 근거: [20260830-applicant-summary-generalization-research.md](docs/work/research/2026/20260830-applicant-summary-generalization-research.md) 논점 7
- 요건: `docs/requirements/20260830_applicant-summary-generalization.md` §3.6 / N8

### 왜 SQL 직접 투입인가(seed로는 들어가지 않는다)

`prisma/seeds/{development,production}/data/jobs.json`의 `routeUrls`를 고쳐도 **dev / 운영에는 반영되지 않는다**.

| 경로                                                                       | 호출 원본                     | 반영 대상                       |
| -------------------------------------------------------------------------- | ------------------------------ | ---------------------------- |
| `seedCompanyJobDataFromJson()`(`prisma/seeds/development/seed-from-json.ts:14`) | `seedLocalOnly()`만(`prisma/seed.ts:69`) | **local만**               |
| `seedProductionCompanyJobDataFromJson()`(`prisma/seeds/production/seed-from-json.ts:14`) | **어디에서도 호출되지 않는다**(`prisma/seed.ts`에 import 없음) | 없음                         |
| `seedDevOnly()`(`prisma/seed.ts:45-52`)                                  | dev의 seed Job                | `recruitment-flow.json` 계열만 |

`prisma/seeds/production/company-job-data.ts:2165-2175`의 `jobRouteUrl.upsert`도 `update`가 `url` / `company_id` /
`company_code`뿐이고 다른 열은 건드리지 않는다(애초에 호출되지 않는다).

**따라서 dev · 운영에 반영하는 경로는 이 파일의 SQL뿐이다.** jobs.json 쪽의 행 추가는 **local seed와 정의의 기록**을 위해 한다.

### 이 절차서와 PR의 대응

dev와 운영은 다른 시점에 적용하므로, jobs.json의 PR을 2개로 나눴다. **SQL은 dev / 운영에서 동일**(§3)하므로,
절차서는 이 파일 하나만 두고, 운영 쪽 PR에서도 이 파일을 참조한다.

| PR   | 변경                                             | 적용 대상 |
| ---- | ------------------------------------------------ | ------ |
| PR A | `prisma/seeds/development/data/jobs.json` + 이 파일 | dev    |
| PR B | `prisma/seeds/production/data/jobs.json`         | 운영   |

## 1. 실행 전에 충족할 것

| #   | 전제                                                                                                                                                                                                 | 충족하지 못하면 어떻게 되는가                                                                                                              |
| --- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------- |
| 1   | **`summaryConfigId`를 해석할 수 있을 것.** 현재 `src/configs/applicant-summary/configs/company2-ap-interview-v1.config.ts`는 없다. 설정 테이블 `job_applicant_summary_configs`는 #5378에서 들어갔지만, 생성 페이지는 아직 `getApplicantSummaryConfig()`만으로 해석한다(`generating-applicant-summary.tsx:22`) = **DB에서의 해석(플랜 Phase 3의 읽기 창구)은 미구현** | 생성 페이지가 `getApplicantSummaryConfig()`에서 null을 받아, **「문제가 발생했습니다」를 띄운 채 다음으로 넘어가지 않는다**(`src/components/contents/generating-applicant-summary/generating-applicant-summary.tsx:43-51`) = **플로우가 막다른 길이 된다** |
| 2   | 대상 모집을 **진행 중인 지원자가 없을** 것                                                                                                                                                             | 기존 행의 `order`를 밀기 때문에, 진행 중 세션의 진척(`user_recruitment_flow_steps`는 `(flow_session_id, order)`로 가진다 · `prisma/schema.prisma:795`)이 새 정의와 어긋난다 |
| 3   | jobs.json 쪽의 행 추가 PR이 **먼저 머지 완료**되어 있을 것                                                                                                                                              | 덤프 배치(`scripts/batch/hourly/dump-master-data.ts:71,115-127`)가 DB → JSON을 되써넣으므로, 순서가 반대면 한쪽이 사라진다        |

**1이 이 Phase의 실행 게이트다.** Phase 1의 SQL은 「Phase 3의 읽기 창구가 들어간 뒤」에 실행한다.

## 2. 투입하는 행

| 열                                                                     | 값                                                              |
| ---------------------------------------------------------------------- | ---------------------------------------------------------------- |
| `url`                                                                  | `/generating-applicant-summary/company2-ap-interview-v1`    |
| `order`                                                                | `6`(`/personal-info/` 바로 뒤. 기존 6~9는 7~10으로 민다)    |
| `flow_step` / `flow_step_type` / `step_title` / `step_description` / `duration_label` / `step_detail` | **모두 `NULL`**                                               |
| `company_id` / `company_code` / `job_id`                               | `jobs`에서 가져온다                                                 |
| `step_access_uid` / `created_at` / `updated_at` / `deleted`            | DB 기본값에 맡긴다(`gen_random_uuid()` / `CURRENT_TIMESTAMP` / `false`) |

6개 열을 모두 `NULL`로 하는 것은 **스텝 제목에 표시하지 않기** 위해서다. `buildRecruitmentFlowSteps()`는
`flow_step == null || !step_title`인 행을 건너뛰므로(`src/utils/recruitment-flow.ts:22`), 7스텝 표시는 바뀌지 않는다.
선례는 company8(`prisma/seeds/production/data/jobs.json`의 `company8-resume-interview-v1`).

**URL에 쿼리를 쓰지 않는다.** `decideUrlSyncAction()`은 pathname만 Route Plan의 `url`과 대조하므로
(`src/libs/route-plan-url-sync.ts:41-42`), 쿼리를 붙여 등록하면 뒤로 가기 조작에서 이 행이 plan의 행으로 인식되지 않는다.

## 3. 대상(dev / 운영에서 같은 코드)

| 환경   | `company_code`    | `jobs.code`          | 현재의 routeUrls |
| ------ | ----------------- | -------------------- | ---------------- |
| dev    | `company2-ap` | `company2-ap-v3` | 9행(order 1~9) |
| 운영   | `company2-ap` | `company2-ap-v3` | 9행(order 1~9) |

**SQL은 두 환경에서 동일하다.** 접속 대상만 전환한다(`jobs.id`는 환경마다 다른 UUID이므로, SQL은 반드시
`company_code` + `code`로 조회한다).

## 4. 실행 전 확인 SELECT

**모두 실행해 기대값과 일치하는 것을 확인한 뒤 5로 넘어간다.** ②의 출력은 롤백 자료로 실행 기록에 남긴다.

```sql
-- ① 대상 모집이 1건으로 좁혀지는가
SELECT j.id AS job_id, j.company_id, j.company_code, j.code, j.title, j.is_active, j.deleted
FROM jobs j
WHERE j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3';
-- 기대: 1행 / deleted = false
```

```sql
-- ② 현재의 routeUrls(백업. 모든 컬럼을 기록해 둔다)
SELECT r.*
FROM job_route_urls r
JOIN jobs j ON j.id = r.job_id
WHERE j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3'
ORDER BY r."order";
-- 기대: 9행 / order 1~9가 연번 / order 5 = '/personal-info/' / order 6 = '/interview-setup/enter-name-only/mobile'
```

```sql
-- ③ 생성 페이지의 행이 이미 들어 있지 않은가(재실행 방지)
SELECT count(*) AS already_exists
FROM job_route_urls r
JOIN jobs j ON j.id = r.job_id
WHERE j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3'
  AND r.url LIKE '/generating-applicant-summary/%';
-- 기대: 0
```

```sql
-- ④ 논리 삭제된 행이 order를 점유하고 있지 않은가
--    unique index는 deleted를 보지 않으므로, 논리 삭제 행이 있으면 ②의 연번 전제가 무너진다
SELECT r.id, r."order", r.url, r.deleted, r.deleted_at
FROM job_route_urls r
JOIN jobs j ON j.id = r.job_id
WHERE j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3'
  AND r.deleted = true;
-- 기대: 0행. 1행이라도 있으면 5의 예상 건수가 바뀌므로, 개별로 판단한 뒤 진행한다
```

```sql
-- ⑤ 대피에 쓰는 order 대역(1000 이상)이 비어 있는가
SELECT count(*) AS parked_range_used
FROM job_route_urls r
JOIN jobs j ON j.id = r.job_id
WHERE j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3'
  AND r."order" >= 1000;
-- 기대: 0
```

```sql
-- ⑥ 진행 중인 지원자가 없는가(전제 1-2의 확인)
SELECT count(*) AS in_flight_sessions
FROM user_recruitment_flow_sessions s
JOIN jobs j ON j.id = s.job_id
WHERE j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3'
  AND s.deleted = false
  AND s.status = 'in_progress';
-- 기대: dev는 0(남아 있으면 테스트 데이터로 지운 뒤 실행한다)
-- 운영은 0이 되는 시간대를 고른다
```

## 5. 투입 SQL

**`order` 대피를 2단계로 나누는 이유**: `(job_id, order)`는 `DEFERRABLE`이 아닌 UNIQUE INDEX
(`prisma/migrations/20260311021232_add_job_route_urls/migration.sql:20`)이므로,
`SET "order" = "order" + 1` 1문장은 행의 처리 순서에 따라 중복 키로 실패할 수 있다. 일단 1000번대로 대피시킨 뒤 되돌린다.

**대피 UPDATE에 `deleted` 조건을 넣지 않는** 것은 논리 삭제 행도 `(job_id, order)`를 점유하기 때문이다.

```sql
BEGIN;

-- 5-1. order 6 이후를 1000번대로 대피시킨다
UPDATE job_route_urls r
SET "order" = r."order" + 1000,
    updated_at = now()
FROM jobs j
WHERE j.id = r.job_id
  AND j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3'
  AND r."order" >= 6;
-- 기대: UPDATE 4

-- 5-2. 대피시킨 행을 +1 위치로 되돌린다(6→7, 7→8, 8→9, 9→10)
UPDATE job_route_urls r
SET "order" = r."order" - 999,
    updated_at = now()
FROM jobs j
WHERE j.id = r.job_id
  AND j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3'
  AND r."order" >= 1000;
-- 기대: UPDATE 4

-- 5-3. 생성 페이지의 행을 삽입한다
INSERT INTO job_route_urls (company_id, company_code, job_id, "order", url)
SELECT j.company_id,
       j.company_code,
       j.id,
       6,
       '/generating-applicant-summary/company2-ap-interview-v1'
FROM jobs j
WHERE j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3'
  AND j.deleted = false;
-- 기대: INSERT 0 1

-- 5-4. COMMIT 전 확인
SELECT r."order", r.url, r.flow_step, r.flow_step_type, r.step_title, r.deleted
FROM job_route_urls r
JOIN jobs j ON j.id = r.job_id
WHERE j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3'
ORDER BY r."order";
-- 기대: 10행 / order 1~10이 연번
--   5  /personal-info/
--   6  /generating-applicant-summary/company2-ap-interview-v1   ← flow_step 이하 모두 NULL
--   7  /interview-setup/enter-name-only/mobile
--   8  /interview-setup/camera-check/mobile
--   9  /v2/interview/ap/custom/company2-ap_v2
--  10  /interview-results/thank-you/mobile

COMMIT;
-- 예상과 하나라도 어긋나면 ROLLBACK;
```

## 6. 실행 후 확인

```sql
-- 표시 스텝(7스텝)이 바뀌지 않았을 것
SELECT r."order", r.flow_step, r.step_title
FROM job_route_urls r
JOIN jobs j ON j.id = r.job_id
WHERE j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3'
  AND r.deleted = false
  AND r.flow_step IS NOT NULL
  AND r.step_title IS NOT NULL
ORDER BY r.flow_step;
-- 기대: flow_step 1~7의 7행(투입 전과 동일)
```

화면 쪽은 대상 모집의 플로우를 `/personal-info/`까지 진행하고, `/generating-applicant-summary/...`를 거친 뒤
AI 면접으로 빠져나가는 지점까지를 실기기로 확인한다(**대기가 0이어도 이 페이지는 거친다**).
모바일판 라우트는 없으므로, 스마트폰에서는 PC용 레이아웃이 나온다(플랜 §8 향후6).

## 7. 원상 복구

**먼저 참조 유무를 확인한다.**

```sql
-- 생성 페이지 행을 완료한 진척 행이 존재하는가
SELECT count(*) AS referenced
FROM user_recruitment_flow_steps s
JOIN job_route_urls r ON r.id = s.job_route_url_id
JOIN jobs j ON j.id = r.job_id
WHERE j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3'
  AND r.url = '/generating-applicant-summary/company2-ap-interview-v1';
```

### A. 참조가 0일 때(투입 직후 · 권장)

물리 삭제하고 `order`를 다시 당겨, **투입 전과 같은 상태로 되돌린다**.
`job_route_urls`는 다른 테이블에서 참조될 수 있으므로 보통은 논리 삭제를 우선하지만,
`(job_id, order)`의 UNIQUE INDEX는 `deleted`를 보지 않으므로, 논리 삭제로는 order 6이 점유된 채 남아 다시 당길 수 없다.
**참조가 0인 것을 확인한 직후의 행에 한해** 물리 삭제를 택한다.

```sql
BEGIN;

-- 7A-1. 투입한 행을 삭제한다
DELETE FROM job_route_urls r
USING jobs j
WHERE j.id = r.job_id
  AND j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3'
  AND r.url = '/generating-applicant-summary/company2-ap-interview-v1';
-- 기대: DELETE 1

-- 7A-2. order 7 이후를 1000번대로 대피시킨다
UPDATE job_route_urls r
SET "order" = r."order" + 1000,
    updated_at = now()
FROM jobs j
WHERE j.id = r.job_id
  AND j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3'
  AND r."order" >= 7;
-- 기대: UPDATE 4

-- 7A-3. 대피시킨 행을 -1 위치로 되돌린다(7→6, 8→7, 9→8, 10→9)
UPDATE job_route_urls r
SET "order" = r."order" - 1001,
    updated_at = now()
FROM jobs j
WHERE j.id = r.job_id
  AND j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3'
  AND r."order" >= 1000;
-- 기대: UPDATE 4

-- 7A-4. 4-②에서 기록해 둔 투입 전 내용과 일치하는지 확인한다
SELECT r."order", r.url, r.flow_step, r.flow_step_type, r.step_title
FROM job_route_urls r
JOIN jobs j ON j.id = r.job_id
WHERE j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3'
ORDER BY r."order";
-- 기대: 9행 / order 1~9

COMMIT;
-- 어긋나면 ROLLBACK;
```

### B. 참조가 1건 이상 있을 때(지원자가 이미 거친 뒤)

진척의 이력 참조가 깨지지 않도록 **논리 삭제만** 하고, `order`는 다시 당기지 않는다.
읽는 쪽은 `deleted = false`로 거른 뒤 `order` 오름차순으로 정렬할 뿐이므로
（`src/libs/route-urls-extension.ts:137` / `src/libs/recruitment-flow-session.server.ts:134-137`）、
order 6이 결번이 되어도 표시 · 전환은 성립한다.

```sql
BEGIN;

UPDATE job_route_urls r
SET deleted = true,
    deleted_at = now(),
    updated_at = now()
FROM jobs j
WHERE j.id = r.job_id
  AND j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3'
  AND r.url = '/generating-applicant-summary/company2-ap-interview-v1'
  AND r.deleted = false;
-- 기대: UPDATE 1

SELECT r."order", r.url, r.deleted
FROM job_route_urls r
JOIN jobs j ON j.id = r.job_id
WHERE j.company_code = 'company2-ap'
  AND j.code = 'company2-ap-v3'
ORDER BY r."order";
-- 기대: deleted = false가 9행(order 6은 결번) / 생성 페이지 행만 deleted = true

COMMIT;
```

**B로 원상 복구한 뒤 다시 투입할 때는, 논리 삭제 행이 order 6을 점유하고 있다.** 먼저 그 행을 물리 삭제하거나,
다른 빈 order를 사용한다.

## 8. 주의

| #   | 내용                                                                                                                                                                                |
| --- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| 1   | **seed와 SQL 직접 변경을 병용하지 않는다**(research 논점 7 사실 4). 다만 현재 `routeUrls`는 local 외에서는 seed되지 않으므로, dev · 운영에서는 이 파일의 SQL이 유일한 반영 경로가 된다          |
| 2   | 덤프 배치가 DB → JSON을 되써넣는다(`scripts/batch/hourly/dump-master-data.ts`). **jobs.json의 PR을 머지한 뒤 SQL을 실행한다**. 순서가 반대면 덤프에서 나온 JSON이 이 PR의 행을 지운다 |
| 3   | `order`를 밀면, 기존 `user_recruitment_flow_steps`(`(flow_session_id, order)`로 진척을 가진다)의 order가 새 정의와 어긋난다. 진행 중 세션이 없는 시간대에 실행한다               |
| 4   | 운영 실행은 플랜 Phase 4(release 브랜치)의 작업. dev(Phase 1)에서 통과시킨 뒤 한다                                                                                                  |
| 5   | `company2-ap-interview-v1`은 **서머리 설정의 식별자**이며, 모집 코드의 `-v3` · 프롬프트의 `_v2`와는 무관한 연번이다                                                        |

## 9. 참조

- `prisma/schema.prisma:218-247`（`JobRouteUrl`）/ `:773-798`（`UserRecruitmentFlowStep`）
- `prisma/migrations/20260311021232_add_job_route_urls/migration.sql:20`（UNIQUE INDEX）
- `src/utils/recruitment-flow.ts:18-36`（`buildRecruitmentFlowSteps`）
- `src/libs/route-plan-url-sync.ts:38-45`（`decideUrlSyncAction`）
- `src/components/contents/generating-applicant-summary/generating-applicant-summary.tsx:22,43-51`
- 기업 설정의 SQL 운용 규약: `.claude/skills/company-settings-ops/SKILL.md`
