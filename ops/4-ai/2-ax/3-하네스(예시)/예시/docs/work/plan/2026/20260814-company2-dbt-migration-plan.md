# company2 BQ 예약 쿼리 → dbt 완전 이관 구현 계획

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** company2용 BQ 예약 쿼리군(funnel 2개·매시 report 1개)을 dbt 모델 4개로 대체하고, 옛 쿼리 8개를 정지·삭제한다.

**Architecture:** company14 funnel과 같은 「매번 로그 전체 이력에서 완전 재구축」 방식. base(external_query) → int(agg) → provide(리포트)의 3층. 병행 가동으로 대조 검증한 뒤 커넥티드 시트 연결을 교체하고 옛 계통을 정지한다.

**Tech Stack:** dbt(BigQuery / uv), bq CLI(예약 쿼리 조작)

**설계서:** `docs/work/plan/2026/20260814-company2-dbt-migration-design.md`(승인 완료)

---

## 전제 지식(구현자용)

- dbt 디렉터리: `dbt/`. 로컬 실행은 루트의 `profiles.yml`(**app2-development = dev 환경**에 쓴다. 운영에는 쓰지 않는다)
- `BQ_CONNECTION_ID` 환경 변수가 external_query의 접속 대상. dev용은 `dbt/.env.app2-development`에 정의되어 있다(`source`해서 쓴다. **내용을 읽어 표시하지 않는다**)
- action_logs source는 `dbt/models/int/sources.yml`에 정의되어 있다. 데이터셋 이름은 `target.name`에 따라 운영/dev가 바뀐다
- app2 전용 모델에는 `tags=["app2"]`가 필수(`selectors.yml`의 default 셀렉터가 app2 태그를 제외하므로, 빠뜨리면 app1 환경에서도 실행되어 사고가 난다)
- SQL은 `uv run sqlfmt models`로 포맷(4칸 공백·소문자 키워드)
- 검증 완료 regexp(2026-08-05 BQ 실측): `/interview/(?:mobile/)?(?:ap/)?custom/[^/]+/(uuid)`는 PC·mobile·ap에 매치되고, `check-job-state`·`/interview/mobile/tutorial/...`에는 매치되지 않는다
- **커밋은 각 작업 끝에서 하되, push·PR 생성은 사용자 확인 후**(프로젝트 규약)

---

## Phase 1: dbt 모델 구현

### Task 0: 브랜치 생성과 잠정 수정 폐기

2026-08-05에 준비한 예약 쿼리 쪽의 잠정 수정(미커밋)은 설계 판단에 따라 폐기한다(결정 사항 3).

**Files:**
- Revert: `bigquery/app2_analytics/user_funnel_summary_daily.sql`
- Revert: `bigquery/app2_analytics/user_funnel_summary_backfill.sql`
- Revert: `bigquery/app2_analytics/user_funnel_summary_preview.sql`
- Revert: `bigquery/app2_analytics/create_tables.sql`
- Revert: `bigquery/report_for_company/funnel_analysis_report_for_company2.sql`
- Delete: `bigquery/app2_analytics/alter_add_interview_device_columns.sql`(미추적 파일)

- [ ] **Step 0-1: 현재 변경 상태 확인**

Run: `git status --short`
Expected: 위 5개 파일이 ` M`, alter 파일이 `??`로 표시된다(다른 변경이 섞여 있으면 중단하고 사용자에게 확인)

- [ ] **Step 0-2: 브랜치 생성**

```bash
git checkout main && git pull origin main
git checkout -b feature/company2-dbt-migration
```

- [ ] **Step 0-3: 잠정 수정 폐기**

```bash
git restore bigquery/app2_analytics/user_funnel_summary_daily.sql \
  bigquery/app2_analytics/user_funnel_summary_backfill.sql \
  bigquery/app2_analytics/user_funnel_summary_preview.sql \
  bigquery/app2_analytics/create_tables.sql \
  bigquery/report_for_company/funnel_analysis_report_for_company2.sql
rm bigquery/app2_analytics/alter_add_interview_device_columns.sql
```

- [ ] **Step 0-4: 깨끗한 상태인지 확인**

Run: `git status --short`
Expected: 출력 없음

---

### Task 1: base_temporary_ats_sessions

ats_id 해석의 4단째(로그인 전 접속의 연결)에 쓴다. 실제 컬럼은 `prisma/schema.prisma:504`의 `TemporaryAtsSession`에서 확인 완료. PII(email / name)는 용도가 없으므로 추출하지 않는다.

**Files:**
- Create: `dbt/models/base/base_temporary_ats_sessions.sql`
- Create: `dbt/models/base/schema/base_temporary_ats_sessions.yml`

- [ ] **Step 1-1: 모델 생성**

`dbt/models/base/base_temporary_ats_sessions.sql`:

```sql
{{
    config(
        materialized='table',
        tags=['app2'],
        partition_by={
            "field": "created_at",
            "data_type": "timestamp",
            "granularity": "day"
        }
    )
}}

with src as (
    select * from external_query(
        '{{ var("bq_connection_id") }}',
        '''
        select
            id,
            compound_id,
            ats_id,
            ats_integration,
            company_code,
            job_code,
            status,
            created_at,
            expires_at,
            consumed_at
        from temporary_ats_sessions
        '''
    )
)

select
    -- 기본 키
    id as temporary_ats_session_id,

    -- 업무 열
    compound_id,
    ats_id,
    ats_integration,
    company_code,
    job_code,
    status,

    -- 일시 열(created_at / expires_at은 timestamp without time zone이라
    -- EXTERNAL_QUERY 경유로는 DATETIME으로 반환된다. 다른 base 모델과 맞추기 위해 TIMESTAMP(UTC)로 변환)
    timestamp(created_at) as created_at,
    timestamp(expires_at) as expires_at,
    consumed_at
from src
```

**실측 완료 타입 정보(2026-08-16 운영 확인)**: `created_at` / `expires_at` = DATETIME, `consumed_at` = TIMESTAMP(timestamptz). 캐스트하지 않으면 `partition_by`(timestamp 지정)가 `TIMESTAMP_TRUNC(DATETIME)`에서 실패한다. `status`의 실제 값은 issued(4893) / accessed(13)이며, 코드상으로는 consumed도 쓰인다(`src/app/api/ats/*/loginless/session/route.ts`).

- [ ] **Step 1-2: schema yml 생성**

`dbt/models/base/schema/base_temporary_ats_sessions.yml`:

```yaml
version: 2

models:
  - name: base_temporary_ats_sessions
    description: |
      AlloyDB의 temporary_ats_sessions 테이블에서 EXTERNAL_QUERY로 추출한 ATS 연동 임시 세션. 1:1 정규화.
      로그인 전 action-log(temporary_ats_session_id 포함)를 ATS 지원자 ID(compound_id)로
      해석하는 데 쓴다. PII(email / name)는 용도가 없으므로 추출하지 않는다.
    columns:
      - name: temporary_ats_session_id
        description: '임시 세션 ID(기본 키. action-log의 temporary_ats_session_id와 대응)'
        tests:
          - unique
          - not_null
      - name: compound_id
        description: 'ATS 쪽 지원자 ID(ATS1은 compound_id, ats2 / ats4 / ats6 / ats3은 client_entry_id로 수령한 값)'
        tests:
          - not_null
      - name: ats_id
        description: 'ats2의 entry_id(ats2 연동 시에만 설정. 다른 ATS에서는 null)'
      - name: ats_integration
        description: 'ATS 연동 종류(ats1 / ats2 / ats6 / ats3 / ats4)'
      - name: company_code
        description: '기업 코드'
        tests:
          - not_null
      - name: job_code
        description: '구인 코드'
        tests:
          - not_null
      - name: status
        description: '세션 상태(issued=발행 / accessed=접속 완료 / consumed=소비 완료)'
        tests:
          - not_null
          - accepted_values:
              values: ['issued', 'accessed', 'consumed']
      - name: created_at
        description: '생성 일시(파티션 키. TIMESTAMP로 변환 완료·UTC)'
      - name: expires_at
        description: '유효 기한(TIMESTAMP로 변환 완료·UTC)'
      - name: consumed_at
        description: '소비 일시(nullable)'
```

- [ ] **Step 1-3: dev에서 컴파일·실행 확인**

```bash
cd dbt
source .env.app2-development
uv run dbt compile --select base_temporary_ats_sessions
uv run dbt run --select base_temporary_ats_sessions
uv run dbt test --select base_temporary_ats_sessions
```

Expected: compile OK → `Completed successfully`(1 model) → 테스트 2건 PASS

- [ ] **Step 1-4: 커밋**

```bash
git add dbt/models/base/base_temporary_ats_sessions.sql dbt/models/base/schema/base_temporary_ats_sessions.yml
git commit -m "feat(dbt): base_temporary_ats_sessions를 추가"
```

---

### Task 2: agg_company2_funnel_users

funnel의 중간 집계. `agg_company14_funnel_users`가 템플릿. 차이점: ① ats_id 4단 해석 ② tutorial 도선의 스텝 정의 ③ 스마트폰 면접 플래그.

**Files:**
- Create: `dbt/models/int/agg_company2_funnel_users.sql`
- Create: `dbt/models/int/schema/agg_company2_funnel_users.yml`
- 참조(읽기만): `dbt/models/int/agg_company14_funnel_users.sql`, `dbt/models/int/sources.yml`

- [ ] **Step 2-1: 모델 생성**

`dbt/models/int/agg_company2_funnel_users.sql`:

```sql
{{ config(materialized="table", tags=["app2"]) }}

/*
    company2용 사용자별 퍼널 분석 요약(ats_id × job_code 입도)
    - action-log(page-transition)에서 각 스텝의 도달 상황을 집계
    - ats_id 해석은 4단 폴백:
      로그 직접 기록 → interview_sessions → job_applicants → temporary_ats_sessions
      (ats_id를 해석할 수 없는 로그는 대상 외)
    - reached_interview_*는 PC(/interview/custom/)와 스마트폰(/interview/mobile/custom/)의
      두 라우트를 모두 면접 도달로 취급한다(2026-07 스마트폰 개방 대응)
    - reached_interview_mobile은 라우트 기반 판정(태블릿 포함). 단말 내역은 devices_used로 확인
    - 옛 BQ 예약 쿼리(merge user_funnel_summary_daily, 가동 중인 본문이 정본.
      bigquery/ 아래의 버전 관리 파일은 오래됨)에서의 이전. 옛 버전과의 의도적 차분:
      ① type = 'page-transition'만 대상(옛 버전은 전체 type. company14와 동일 기준)
      ② tutorial·면접 도달 판정에 스마트폰 라우트(/interview/mobile/...)를 포함
      ③ device_type을 시계열 기준으로 결정적으로 취득(옛 버전은 any_value)
      ④ 전체 이력 풀 리빌드이므로 reached_interview_2nd가 통산 판정이 된다
        (옛 버전은 일 단위 MERGE 구조상 날짜를 넘긴 두 번째 세션을 놓친다. 새 버전 >= 옛 버전)
    - 테스트 사용자(@company1.jp / @company2.jp)를 제외
    - 로그 싱크에 유효 기한이 없으므로 매번 전체 이력에서 재구축한다
*/
with
    action_logs as (
        select
            jsonpayload.ats_id as ats_id,
            jsonpayload.temporary_ats_session_id as temporary_ats_session_id,
            jsonpayload.user_id as user_id,
            jsonpayload.job_code as job_code,
            jsonpayload.path as path,
            jsonpayload.metadata.devicetype as device_type,
            timestamp
        from {{ source("action_logs", "run_googleapis_com_stdout") }}
        where jsonpayload.company_code = 'company2' and jsonpayload.type = 'page-transition'
    ),

    -- ats_id 해석 2단째: interview_sessions에 기록된 ats_id(로그인 후)
    -- 주의: user_id만으로 조회하므로 기업 횡단(타사 구인에서 온 ats_id가 해당될 수 있음).
    -- 구인 단위인 3단째보다 우선하는 것은 옛 버전과의 패리티 유지를 위해서다.
    -- 패리티 검증 완료 후에는 base_interview_sessions.job_id로 구인 단위로 좁히는 개선 여지가 있음
    session_ats_ids as (
        select distinct user_id, ats_id
        from {{ ref("base_interview_sessions") }}
        where ats_id is not null
    ),

    -- ats_id 해석 3단째: job_applicants의 applicant_id(로그인 후·구인 단위)
    applicant_ats_ids as (
        select distinct applicants.user_id, jobs.job_code, applicants.applicant_id as ats_id
        from {{ ref("base_job_applicants") }} as applicants
        inner join {{ ref("base_jobs") }} as jobs on applicants.job_id = jobs.job_id
        where not applicants.is_deleted
    ),

    -- 테스트 사용자 제외(사내: @company1.jp, 기업 담당자: @company2.jp)
    excluded_users as (
        select user_id
        from {{ ref("base_users") }}
        where ends_with(email, '@company1.jp') or ends_with(email, '@company2.jp')
    ),

    logs as (
        select
            coalesce(
                action_logs.ats_id,
                session_ats_ids.ats_id,
                applicant_ats_ids.ats_id,
                temp_sessions.compound_id
            ) as ats_id,
            action_logs.job_code,
            action_logs.path,
            regexp_extract(
                action_logs.path,
                r'/interview/(?:mobile/)?(?:ap/)?custom/[^/]+/([a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12})'
            ) as interview_session_id,
            action_logs.device_type,
            action_logs.timestamp
        from action_logs
        left join session_ats_ids on action_logs.user_id = session_ats_ids.user_id
        left join
            applicant_ats_ids
            on action_logs.user_id = applicant_ats_ids.user_id
            and action_logs.job_code = applicant_ats_ids.job_code
        left join
            {{ ref("base_temporary_ats_sessions") }} as temp_sessions
            on action_logs.temporary_ats_session_id = temp_sessions.temporary_ats_session_id
        left join excluded_users on action_logs.user_id = excluded_users.user_id
        where excluded_users.user_id is null
    ),

    -- 각 스텝의 도달 판정(ats_id × job_code 입도)
    user_steps as (
        select
            ats_id,
            job_code,
            min(timestamp) as first_access_at,

            -- 단말 종류가 기록된 첫 로그의 단말(ignore nulls이므로 엄밀한 첫 행이라고는 할 수 없음)
            array_agg(device_type ignore nulls order by timestamp limit 1)[
                safe_offset(0)
            ] as device_type,
            array_agg(distinct device_type ignore nulls) as devices_used,

            -- 스텝 1: 로그인 전(/ or /sign-in or /loginless)
            logical_or(path in ('/', '/sign-in', '/loginless')) as reached_login_before,

            -- 스텝 2: 로그인 직후(/interview-setup/tutorial/enter-name)
            logical_or(path = '/interview-setup/tutorial/enter-name') as reached_login_after,

            -- 스텝 3: 스마트폰 차단 화면(/mobile-info. 2026-07 스마트폰 개방 후에는 원칙적으로 도달하지 않음)
            logical_or(path = '/mobile-info') as reached_mobile_info,

            -- 스텝 4: 셋업(/interview-setup/tutorial/camera-check)
            logical_or(path like '/interview-setup/tutorial/camera-check%') as reached_setup,

            -- 스텝 5: 튜토리얼(PC: /interview/tutorial/ / 스마트폰: /interview/mobile/tutorial/)
            logical_or(
                regexp_contains(path, r'/interview/(?:mobile/)?(?:ap/)?tutorial/')
            ) as reached_tutorial,

            -- 스마트폰 최적화 화면에서의 면접 실시(태블릿 포함·라우트 기반)
            logical_or(
                regexp_contains(
                    path,
                    r'/interview/mobile/(?:ap/)?custom/[^/]+/[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}'
                )
            ) as reached_interview_mobile,

            -- PC 화면에서의 면접 실시
            logical_or(
                regexp_contains(
                    path,
                    r'/interview/(?:ap/)?custom/[^/]+/[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}'
                )
            ) as reached_interview_pc,

            -- 면접 URL에서 추출한 session_id 목록(PC / 스마트폰 두 라우트)
            array_agg(distinct interview_session_id ignore nulls) as session_ids
        from logs
        where ats_id is not null
        group by ats_id, job_code
    ),

    -- 제출 완료 판정(interview_reports.report_submission_state = 'submitted')
    submitted_reports as (
        select session_id
        from {{ ref("base_interview_reports") }}
        where report_submission_state = 'submitted'
    )

select
    user_steps.ats_id,
    user_steps.job_code,
    user_steps.first_access_at,
    user_steps.device_type,
    user_steps.devices_used,
    user_steps.reached_login_before,
    user_steps.reached_login_after,
    user_steps.reached_mobile_info,
    user_steps.reached_setup,
    user_steps.reached_tutorial,

    -- 스텝 6/7: AI 면접 1회차·2회차(PC / 스마트폰 두 라우트의 UUID 수로 판정)
    array_length(user_steps.session_ids) >= 1 as reached_interview_1st,
    array_length(user_steps.session_ids) >= 2 as reached_interview_2nd,

    user_steps.reached_interview_mobile,
    user_steps.reached_interview_pc,
    user_steps.session_ids,
    exists (
        select 1
        from unnest(user_steps.session_ids) as sid
        inner join submitted_reports on sid = submitted_reports.session_id
    ) as is_submitted,
    current_timestamp() as updated_at
from user_steps
```

- [ ] **Step 2-2: schema yml 생성**

`dbt/models/int/schema/agg_company2_funnel_users.yml`:

```yaml
version: 2

models:
  - name: agg_company2_funnel_users
    description: |
      company2용 사용자별 퍼널 분석 요약(ats_id × job_code 입도).
      action-log(page-transition)에서 각 스텝의 도달 상황을 집계한다.
      ats_id는 로그 직접 기록 → interview_sessions → job_applicants →
      temporary_ats_sessions의 4단 폴백으로 해석한다.
      reached_interview_*는 PC / 스마트폰 두 라우트가 대상(2026-07 스마트폰 개방 대응).
      테스트 사용자(@company1.jp / @company2.jp)는 제외 완료.
      로그 싱크에 유효 기한이 없으므로 매번 전체 이력에서 재구축한다.
      옛 BQ 예약 쿼리(merge user_funnel_summary_daily)에서의 이전.
    columns:
      - name: ats_id
        description: 'ATS ID(compound_id. 퍼널 키)'
        tests:
          - not_null
      - name: job_code
        description: '구인 코드'
      - name: first_access_at
        description: '첫 접속 일시'
        tests:
          - not_null
      - name: device_type
        description: '단말 종류가 기록된 첫 로그의 단말(mobile / tablet / desktop)'
      - name: devices_used
        description: '사용 디바이스 목록(mobile / tablet / desktop의 ARRAY)'
      - name: reached_login_before
        description: '로그인 전 화면 도달(/ or /sign-in or /loginless)'
      - name: reached_login_after
        description: '로그인 직후 도달(/interview-setup/tutorial/enter-name)'
      - name: reached_mobile_info
        description: '스마트폰 차단 화면 도달(/mobile-info). 2026-07 스마트폰 개방 후에는 원칙적으로 도달하지 않음'
      - name: reached_setup
        description: '셋업 도달(/interview-setup/tutorial/camera-check)'
      - name: reached_tutorial
        description: '튜토리얼 도달(/interview/tutorial/ 또는 /interview/mobile/tutorial/)'
      - name: reached_interview_1st
        description: 'AI 면접 1회차 도달(PC / 스마트폰 두 라우트의 UUID가 1개 이상). 면접 URL에 도달하지 않은 행은 false가 아니라 null(옛 버전과 동일한 동작. countif는 null을 세지 않으므로 집계 영향 없음)'
      - name: reached_interview_2nd
        description: 'AI 면접 2회차 도달(같은 ats_id에 UUID가 2개 이상). 면접 URL에 도달하지 않은 행은 false가 아니라 null'
      - name: reached_interview_mobile
        description: '스마트폰 최적화 화면에서 면접 실시(/interview/mobile/custom/. 태블릿 포함·라우트 기반 판정). /ap/ 라우트에도 전방 호환'
      - name: reached_interview_pc
        description: 'PC 화면에서 면접 실시(/interview/custom/. mobile 라우트는 포함하지 않음). /ap/ 라우트에도 전방 호환'
      - name: session_ids
        description: '면접 URL에서 추출한 session_id 목록(ARRAY<STRING>)'
      - name: is_submitted
        description: '제출 완료 여부(interview_reports.report_submission_state = submitted라는 DB 사실로 판정)'
      - name: updated_at
        description: '최종 갱신 일시'
```

- [ ] **Step 2-3: dev에서 컴파일·실행 확인**

```bash
cd dbt
source .env.app2-development
uv run dbt compile --select agg_company2_funnel_users
uv run dbt run --select agg_company2_funnel_users
uv run dbt test --select agg_company2_funnel_users
```

Expected: `Completed successfully`·테스트 PASS. dev에는 company2의 실데이터가 거의 없으므로 **0행이어도 정상**(로직 검증은 Phase 2의 운영 병행 가동에서 한다)

- [ ] **Step 2-4: 커밋**

```bash
git add dbt/models/int/agg_company2_funnel_users.sql dbt/models/int/schema/agg_company2_funnel_users.yml
git commit -m "feat(dbt): agg_company2_funnel_users를 추가"
```

---

### Task 3: funnel_report_for_company2（provide）

주간 퍼널 리포트. **열 이름·열 순서는 기존 `funnel_analysis_report_for_company2`와 호환**(시트의 기존 참조를 깨지 않는다). 스마트폰 효과 측정 열을 맨 뒤에 추가한다.

**Files:**
- Create: `dbt/models/provide/funnel_report_for_company2.sql`
- Create: `dbt/models/provide/schema/funnel_report_for_company2.yml`

- [ ] **Step 3-1: 모델 작성**

`dbt/models/provide/funnel_report_for_company2.sql`:

```sql
{{ config(materialized="table", tags=["app2"]) }}

/*
    company2용 주간 퍼널 분석 리포트
    - agg_company2_funnel_users에서 주간(월요일 시작) × job_code로 도달 수·도달률을 집계
    - 열 이름·열 순서는 기존 BQ 스케줄 쿼리(funnel_analysis_report_for_company2)와 호환.
      스마트폰 효과 측정 열(2026-07 스마트폰 개방)을 맨 뒤에 추가
    - 행 집합은 의도적으로 확장: 구버전은 단일 job_code의 WHERE 고정이었지만,
      본 모델은 company_code = 'company2' 아래의 모든 모집을 job_code별로 출력한다
      (현시점에는 모집이 1개라 실질적으로 동일. 모집이 추가돼도 쿼리를 수정할 필요가 없어진다)
    - 커넥티드 시트로 제공
*/
with funnel_users as (select * from {{ ref("agg_company2_funnel_users") }})

select
    -- 기간(월요일을 주의 시작으로 한다)
    date_trunc(date(first_access_at, 'Asia/Tokyo'), week(monday)) as week_start,
    date_add(
        date_trunc(date(first_access_at, 'Asia/Tokyo'), week(monday)), interval 7 day
    ) as week_end,
    job_code,

    -- 지원자 수(ats_id의 고유 개수)
    count(distinct ats_id) as total_users,

    -- 스텝 1: 로그인 전(/ or /sign-in or /loginless)
    countif(reached_login_before) as count_login_before,
    safe_divide(countif(reached_login_before), count(distinct ats_id)) as rate_login_before,

    -- 스텝 2: 로그인 직후(/interview-setup/tutorial/enter-name)
    countif(reached_login_after) as count_login_after,
    safe_divide(countif(reached_login_after), count(distinct ats_id)) as rate_login_after,

    -- 스텝 3: 스마트폰 차단 화면(/mobile-info)
    countif(reached_mobile_info) as count_mobile_info,
    safe_divide(countif(reached_mobile_info), count(distinct ats_id)) as rate_mobile_info,

    -- 스텝 4: 셋업(/interview-setup/tutorial/camera-check)
    countif(reached_setup) as count_setup,
    safe_divide(countif(reached_setup), count(distinct ats_id)) as rate_setup,

    -- 스텝 5: 튜토리얼(/interview/tutorial/ 또는 /interview/mobile/tutorial/)
    countif(reached_tutorial) as count_tutorial,
    safe_divide(countif(reached_tutorial), count(distinct ats_id)) as rate_tutorial,

    -- 스텝 6: AI 면접 1회차(PC / 스마트폰 두 경로)
    countif(reached_interview_1st) as count_interview_1st,
    safe_divide(countif(reached_interview_1st), count(distinct ats_id)) as rate_interview_1st,

    -- 스텝 7: AI 면접 2회차(동일 ats_id에 session_id 여러 개)
    countif(reached_interview_2nd) as count_interview_2nd,
    safe_divide(countif(reached_interview_2nd), count(distinct ats_id)) as rate_interview_2nd,

    -- 스텝 8: 제출 완료(interview_reports.report_submission_state = 'submitted')
    countif(is_submitted) as count_submitted,
    safe_divide(countif(is_submitted), count(distinct ats_id)) as rate_submitted,

    -- 스마트폰 효과 측정(2026-07 스마트폰 개방. 기존 시트 호환을 위해 이후 열은 맨 뒤에 추가)
    -- 스마트폰 최적화 화면에서 면접한 인원 / 지원자 대비 비율
    countif(reached_interview_mobile) as count_interview_mobile,
    safe_divide(countif(reached_interview_mobile), count(distinct ats_id)) as rate_interview_mobile,
    -- 면접 실시자 중 스마트폰 화면에서 실시한 비율
    safe_divide(
        countif(reached_interview_mobile), countif(reached_interview_1st)
    ) as share_mobile_among_interviewed,
    -- PC 화면에서 면접한 인원
    countif(reached_interview_pc) as count_interview_pc,
    -- 스마트폰 화면에서 면접하고 제출까지 완료한 지원자 수(제출 세션의 귀속은 구분하지 않는다)
    countif(reached_interview_mobile and is_submitted) as count_submitted_mobile,
    -- 최초 접속 단말이 스마트폰이었던 지원자 수(태블릿 미포함. 잠재 수요 파악)
    countif(device_type = 'mobile') as count_first_access_mobile,

    -- 메타데이터
    current_timestamp() as updated_at
from funnel_users
group by week_start, week_end, job_code
order by week_start desc, job_code
```

- [ ] **Step 3-2: schema yml 작성**

`dbt/models/provide/schema/funnel_report_for_company2.yml`:

```yaml
version: 2

models:
  - name: funnel_report_for_company2
    description: |
      company2용 주간 퍼널 분석 리포트(주간 × job_code).
      열 이름·열 순서는 기존 BQ 스케줄 쿼리(report_for_company.funnel_analysis_report_for_company2)
      와 호환. 스마트폰 효과 측정 열(count_interview_mobile 등)을 맨 뒤에 추가.
      커넥티드 시트로 제공한다.
    columns:
      - name: week_start
        description: '주의 시작일(월요일)'
        tests:
          - not_null
      - name: week_end
        description: '주의 종료일(다음 주 월요일)'
        tests:
          - not_null
      - name: job_code
        description: '구인 코드'
      - name: total_users
        description: '지원자 수(ats_id의 고유 개수)'
        tests:
          - not_null
      - name: count_login_before
        description: '로그인 전 도달 수(/ or /sign-in or /loginless)'
      - name: rate_login_before
        description: '로그인 전 도달률'
      - name: count_login_after
        description: '로그인 직후 도달 수(/interview-setup/tutorial/enter-name)'
      - name: rate_login_after
        description: '로그인 직후 도달률'
      - name: count_mobile_info
        description: '스마트폰 차단 화면 도달 수(/mobile-info)'
      - name: rate_mobile_info
        description: '스마트폰 차단 화면 도달률'
      - name: count_setup
        description: '셋업 도달 수(/interview-setup/tutorial/camera-check)'
      - name: rate_setup
        description: '셋업 도달률'
      - name: count_tutorial
        description: '튜토리얼 도달 수(/interview/tutorial/ 또는 /interview/mobile/tutorial/)'
      - name: rate_tutorial
        description: '튜토리얼 도달률'
      - name: count_interview_1st
        description: 'AI 면접 1회차 도달 수(PC / 스마트폰 두 경로)'
      - name: rate_interview_1st
        description: 'AI 면접 1회차 도달률'
      - name: count_interview_2nd
        description: 'AI 면접 2회차 도달 수'
      - name: rate_interview_2nd
        description: 'AI 면접 2회차 도달률'
      - name: count_submitted
        description: '제출 완료 수'
      - name: rate_submitted
        description: '제출 완료율'
      - name: count_interview_mobile
        description: '스마트폰 최적화 화면에서 면접한 인원(태블릿 포함·라우트 기준)'
      - name: rate_interview_mobile
        description: '지원자 대비 스마트폰 면접 실시율'
      - name: share_mobile_among_interviewed
        description: '면접 실시자 중 스마트폰 화면에서 실시한 비율'
      - name: count_interview_pc
        description: 'PC 화면에서 면접한 인원'
      - name: count_submitted_mobile
        description: '스마트폰 화면에서 면접하고 제출까지 완료한 지원자 수(제출 세션이 스마트폰에서 나온 것인지는 구분하지 않는다)'
      - name: count_first_access_mobile
        description: '최초 접속 단말이 스마트폰(devicetype=mobile. 태블릿 미포함)이었던 지원자 수'
      - name: updated_at
        description: '최종 갱신 일시'
```

- [ ] **Step 3-3: dev에서 컴파일·실행 확인**

```bash
cd dbt
source .env.app2-development
uv run dbt compile --select funnel_report_for_company2
uv run dbt run --select funnel_report_for_company2
uv run dbt test --select funnel_report_for_company2
```

Expected: `Completed successfully`·테스트 PASS(dev는 0행 가능)

- [ ] **Step 3-4: 커밋**

```bash
git add dbt/models/provide/funnel_report_for_company2.sql dbt/models/provide/schema/funnel_report_for_company2.yml
git commit -m "feat(dbt): funnel_report_for_company2 추가"
```

---

### Task 4: report_for_company2（provide）

매시 스케줄 쿼리를 dbt로 전환(일 단위화). `report_for_company10`과 같은 형태. **열 이름(일본어)·열 순서는 기존 쿼리와 완전 호환**.

**Files:**
- Create: `dbt/models/provide/report_for_company2.sql`
- Create: `dbt/models/provide/schema/report_for_company2.yml`
- 참조(읽기만): `dbt/models/provide/report_for_company10.sql`, `bigquery/report_for_company/report_for_company2.sql`(기존 쿼리)

- [ ] **Step 4-1: 모델 작성**

`dbt/models/provide/report_for_company2.sql`:

```sql
{{ config(materialized="table", tags=["app2"]) }}

/*
    company2용 면접 결과 리포트
    - 모든 리포트(제출·미제출 포함)
    - 기존 BQ 스케줄 쿼리(report_for_company.report_for_company2, 매시.
      가동 중인 본문이 정본이며, bigquery/ 아래의 버전 관리 파일은 오래됨)에서 이전(일 단위화).
      열 이름·열 순서·URL 형식은 가동 중인 쿼리와 호환
    - 의도적 차분: 내부 사용자(사내 QA: @company1.jp / 상대 기업 데모: @company2.jp) 제외를 추가
      (가동 중인 쿼리는 미제외. submitted_report_for_company2와 같은 기준으로 통일)
    - 커넥티드 시트로 제공
*/
select
    company_name as `기업명`,
    job_title as `모집명`,
    session_date_jst as `실시 시간`,
    name_kanji as `성명`,
    email as `메일 주소`,
    -- 커스텀 리포트용 URL(feedback-report/custom/company2/[sessionId])
    concat(
        'https://app.entry-interview.app0.example/feedback-report/custom/company2/',
        session_id,
        '?company_code=',
        company_code,
        '&job_code=',
        job_code
    ) as `학생용 리포트 URL`,
    -- 커스텀 리포트용 URL(company-report/custom/company2/[sessionId])
    concat(
        'https://app.entry-interview.app0.example/company-report/custom/company2/',
        session_id,
        '?company_code=',
        company_code,
        '&job_code=',
        job_code
    ) as `기업용 리포트 URL`,
    gakuchika_concreteness as `학창 시절 주력 활동_구체성`,
    gakuchika_competency as `학창 시절 주력 활동_역량`,
    strength_concreteness as `강점_구체성`,
    strength_competency as `강점_역량`,
    weakness_concreteness as `약점_구체성`,
    weakness_competency as `약점_역량`
from {{ ref("wt_report_for_company") }}
where company_code = 'company2' and not is_internal_user
order by session_date_jst desc
```

주의: 기존 쿼리의 정본은 **가동 중인 스케줄 쿼리 본문**(`bq show --transfer_config`로 취득. `bigquery/` 아래의 버전 관리 파일은 URL 형식·내부 사용자 제외 여부가 어긋난 오래된 내용). 의도적 차분은 내부 사용자 제외 추가뿐이며, Phase 2 대조에서는 "내부 사용자 행이 구버전에만 존재"하는 것이 예상 차분이다.

- [ ] **Step 4-2: schema yml 작성**

`dbt/models/provide/schema/report_for_company2.yml`:

```yaml
version: 2

models:
  - name: report_for_company2
    description: |
      company2용 면접 결과 리포트(제출·미제출을 포함한 전체 리포트).
      기존 BQ 스케줄 쿼리(report_for_company.report_for_company2, 매시 실행.
      가동 중인 본문이 정본이며, bigquery/ 아래의 버전 관리 파일은 오래됨)에서 이전(일 단위화).
      열 이름·열 순서·URL 형식은 가동 중인 쿼리와 호환.
      의도적 차분으로 내부 사용자(@company1.jp / @company2.jp) 제외를 추가했다
      (가동 중인 쿼리는 미제외. submitted_report_for_company2와 같은 기준으로 통일).
      커넥티드 시트로 제공한다.
    columns:
      - name: 기업명
        description: '기업명'
      - name: 모집명
        description: '모집명'
      - name: 실시 시간
        quote: true
        description: '면접 실시 일시(JST)'
        tests:
          - not_null:
              name: not_null_report_for_company2_session_date_jst
      - name: 성명
        description: '지원자 성명(한자)'
      - name: 메일 주소
        quote: true
        description: '지원자 메일 주소'
        tests:
          - not_null:
              name: not_null_report_for_company2_email
      - name: 학생용 리포트 URL
        description: '지원자용 커스텀 리포트 URL(/feedback-report/custom/company2/[sessionId]?company_code=&job_code=)'
      - name: 기업용 리포트 URL
        description: '기업용 커스텀 리포트 URL(/company-report/custom/company2/[sessionId]?company_code=&job_code=)'
      - name: 학창 시절 주력 활동_구체성
        description: '학창 시절 주력 활동 섹션의 구체성 평가'
      - name: 학창 시절 주력 활동_역량
        description: '학창 시절 주력 활동 섹션의 역량 평가'
      - name: 강점_구체성
        description: '강점 섹션의 구체성 평가'
      - name: 강점_역량
        description: '강점 섹션의 역량 평가'
      - name: 약점_구체성
        description: '좌절(약점) 섹션의 구체성 평가'
      - name: 약점_역량
        description: '좌절(약점) 섹션의 역량 평가'
```

- [ ] **Step 4-3: dev에서 컴파일·실행 확인**

```bash
cd dbt
source .env.app2-development
uv run dbt compile --select report_for_company2
uv run dbt run --select report_for_company2
uv run dbt test --select report_for_company2
```

Expected: `Completed successfully`·테스트 PASS

- [ ] **Step 4-4: 커밋**

```bash
git add dbt/models/provide/report_for_company2.sql dbt/models/provide/schema/report_for_company2.yml
git commit -m "feat(dbt): report_for_company2 추가(매시 스케줄 쿼리의 일 단위 dbt 전환)"
```

---

### Task 5: 포맷팅·전체 빌드·PR

- [ ] **Step 5-1: sqlfmt 포맷팅(신규 4개 파일 한정)**

기존 base/int/provide의 상당수는 sqlfmt가 적용되지 않았으므로, `models` 전체에 적용하면 무관한 차분이 대량으로 섞인다(2026-08-16 실측: 기존 `base_job_applicants.sql`도 `sqlfmt --check` fail). **신규 파일에만 개별 적용**한다:

```bash
cd dbt
uv run sqlfmt models/base/base_temporary_ats_sessions.sql \
  models/int/agg_company2_funnel_users.sql \
  models/provide/funnel_report_for_company2.sql \
  models/provide/report_for_company2.sql
git status --short
```

Expected: 차분은 신규 4개 파일뿐. 포맷팅 결과가 형제 파일과 스타일이 크게 어긋나면 포맷팅을 보류해도 된다(형제 파일과의 일관성 우선)

- [ ] **Step 5-2: 의존성을 포함한 전체 빌드(dev)**

```bash
cd dbt
source .env.app2-development
uv run dbt build --select +funnel_report_for_company2 +report_for_company2
```

Expected: base(의존분) → int → provide 순으로 모두 `PASS` / `Completed successfully`

- [ ] **Step 5-3: 포맷팅 차분 커밋**

```bash
git add dbt/models/base/base_temporary_ats_sessions.sql \
  dbt/models/int/agg_company2_funnel_users.sql \
  dbt/models/provide/funnel_report_for_company2.sql \
  dbt/models/provide/report_for_company2.sql
git commit -m "style(dbt): sqlfmt 포맷팅"
```

(포맷팅 차분이 없으면 스킵)

- [ ] **Step 5-4: 사용자 확인 후 push·draft PR 생성**

`/pr` 스킬의 절차를 따른다(dbt만 변경하므로 frontend 품질 게이트는 대상 밖이지만 스킬의 흐름에 맡긴다). PR 본문에 설계서 `docs/work/plan/2026/20260814-company2-dbt-migration-design.md`를 참조로 기재한다.

---

## Phase 2: 병행 가동 검증(머지 다음 날 아침 이후, 2~3일)

dbt run(매일 6:30 JST)이 provide에 출력한 뒤, 기존 스케줄 쿼리(~9:20 JST)와 대조한다.

- [ ] **Step P2-1: funnel 주간 대조**

```sql
-- 구 vs 신 주간 비교(완료된 지난 주만. 이번 주는 dbt가 당일 로그를 포함하므로 비교 대상 외)
select
  coalesce(old.week_start, new.week_start) as week_start,
  old.total_users as old_users, new.total_users as new_users,
  old.count_interview_1st as old_i1, new.count_interview_1st as new_i1,
  new.count_interview_mobile
from `app2-entry-interview-prod.report_for_company.funnel_analysis_report_for_company2` as old
full outer join `app2-entry-interview-prod.app2_entry_interview_prod_provide.funnel_report_for_company2` as new
  using (week_start, job_code)
where coalesce(old.week_start, new.week_start) < date_trunc(current_date('Asia/Tokyo'), week(monday))
order by week_start desc
```

**대조 시 기술적 주의(2026-08-16 리뷰에서 판명)**:
- `session_ids`의 배열 내 순서는 비결정적 → 비교는 반드시 정렬해서 한다(`array(select s from unnest(session_ids) as s order by s)`)
- 신버전의 `reached_interview_1st/2nd`는 면접 미도달 행에서 null(false가 아님). countif는 null을 세지 않으므로 집계값에는 영향이 없지만, 행 단위 비교에서는 `ifnull(x, false)`로 맞춘다
- 구버전(가동 중인 스케줄 쿼리)에도 /loginless와 job_applicants 3단째는 들어 있다(bigquery/ 아래의 버전 관리 파일은 오래됐으므로 비교 기준으로 삼지 않는다)

**허용되는 차분**(설계대로): ①`count_interview_1st/2nd`가 신버전에서 늘어난다(스마트폰 면접자, 2026-07 이후 주만) ②page-transition 한정화에 따른 경미한 차이 ③ats_id 해석의 distinct 동작 차이. **예상 밖의 차분**(지난 주에서 큰 괴리)이 나오면 원인을 특정할 때까지 Phase 3로 넘어가지 않는다.

- [ ] **Step P2-2: report 열 단위 대조**

```sql
-- 행 수와 대표 열의 일치 확인(소스가 reformatted → mart로 바뀌므로 전체 행 비교)
select
  (select count(*) from `app2-entry-interview-prod.report_for_company.report_for_company2`) as old_rows,
  (select count(*) from `app2-entry-interview-prod.app2_entry_interview_prod_provide.report_for_company2`) as new_rows
```

```sql
-- 메일 주소 × 실시 시간을 키로 구버전에만/신버전에만 있는 행을 추출한다
select 'old_only' as side, `메일 주소`, `실시 시간`
from `app2-entry-interview-prod.report_for_company.report_for_company2`
except distinct
select 'old_only', `메일 주소`, `실시 시간`
from `app2-entry-interview-prod.app2_entry_interview_prod_provide.report_for_company2`
```

Expected: 차분은 "old_only = 내부 사용자(@company1.jp / @company2.jp) 행"뿐(신버전은 제외를 추가했으므로). 구버전은 매시 갱신되므로 실행 시각 차이에 따른 당일 행의 차이도 허용

**Phase 2 추가 확인 항목(2026-08-16 최종 리뷰에서)**:
- [ ] `count_interview_2nd`는 신버전 >= 구버전이 된다(구버전은 일 단위 MERGE 구조상 날짜를 넘긴 두 번째 세션을 놓친다) — 차분이 나오면 날짜를 넘긴 케이스인지 확인
- [ ] `count(*)` vs `count(distinct ats_id)`가 agg에서 일치할 것(join 팬아웃 감지)
- [ ] `reached_login_after`가 구조적으로 0이 되지 않았는지(company2의 interviewSetupUrl이 enter-name-with-applicant-id 계열로 전환된 경우 경로 완전 일치에서 벗어난다)
- [ ] funnel_report의 행 집합은 신버전이 "company 아래의 모든 job_code"로 구버전보다 넓다(현재는 모집이 1개라 실질적으로 동일)
- [ ] report의 "강점/약점" 6개 열은 구버전도 전체 행이 null(1965행 중 0, 실측 완료) — 신버전도 null 그대로가 정상

## Phase 3: 커넥티드 시트 연결 전환(수작업)

- [ ] funnel 시트의 데이터 소스를 `report_for_company.funnel_analysis_report_for_company2` → `app2_entry_interview_prod_provide.funnel_report_for_company2`로 변경
- [ ] report 시트의 데이터 소스를 `report_for_company.report_for_company2` → `app2_entry_interview_prod_provide.report_for_company2`로 변경
- [ ] CS에 공지: 참조 대상 변경·갱신 시각이 6:00/9:20 → 6:30경으로 바뀜(Excel 송부 운영에는 영향 없음)·funnel에 스마트폰 열 추가

## Phase 4: 기존 스케줄 쿼리 정지 → 삭제

transferConfig ID는 `bq ls --transfer_config --transfer_location=asia-northeast1 --project_id=app2-entry-interview-prod`로 다시 취득한다(2026-08-05 시점의 ID는 설계서 참조).

- [ ] **Step P4-1: 즉시 삭제 그룹**(dbt 이전 완료·미사용·해지 완료)

```bash
# create submitted_report_for_company2(dbt 이전 완료)
bq rm -f --transfer_config projects/100000000011/locations/asia-northeast1/transferConfigs/2aaade78-7097-43e2-a4ed-adcf08187038
# adhoc relocation / offer_status(기존 submitted의 부품)
bq rm -f --transfer_config projects/100000000011/locations/asia-northeast1/transferConfigs/bf0c68cc-73ee-4617-aa9a-384906f709ae
bq rm -f --transfer_config projects/100000000011/locations/asia-northeast1/transferConfigs/bf2e8053-3098-42b9-ae80-8f1026a56b5e
# adhoc missing_ats_id(미사용)
bq rm -f --transfer_config projects/100000000011/locations/asia-northeast1/transferConfigs/ea329c1a-ed20-487f-a79e-6b5abf486c55
# funnel_report_for_company7(해지 완료)
bq rm -f --transfer_config projects/100000000011/locations/asia-northeast1/transferConfigs/3d976365-8114-4bb3-a994-865850e12118
```

- [ ] **Step P4-2: 전환 그룹을 disable**(Phase 3 완료 후)

```bash
# funnel 2개 + 매시 report
bq update --transfer_config --no_auto_scheduling projects/100000000011/locations/asia-northeast1/transferConfigs/a692f453-0e7a-4e21-a8a9-d98d17cce6ad
bq update --transfer_config --no_auto_scheduling projects/100000000011/locations/asia-northeast1/transferConfigs/dee46b6b-183e-432e-a64b-b95c8a878267
bq update --transfer_config --no_auto_scheduling projects/100000000011/locations/asia-northeast1/transferConfigs/07c09492-9e2f-4826-a287-a0084a3b6e99
```

- [ ] **Step P4-3: `fetch temporary_ats_sessions from production`(매시)의 소비자 조사**

`app2_entry_interview_prod.temporary_ats_sessions` 테이블을 참조하는 스케줄 쿼리·저장 쿼리·시트를 INFORMATION_SCHEMA.JOBS로 조사:

```sql
select job_id, user_email, query, creation_time
from `app2-entry-interview-prod.region-asia-northeast1.INFORMATION_SCHEMA.JOBS`
where creation_time > timestamp_sub(current_timestamp(), interval 30 day)
  and regexp_contains(query, r'app2_entry_interview_prod\.temporary_ats_sessions')
  and job_type = 'QUERY'
order by creation_time desc
limit 50
```

소비자가 0(fetch 자신뿐)이면 disable → 삭제. 있으면 그대로 두고 결과를 설계서에 추기한다.

- [ ] **Step P4-4: 1~2주 후 disable 그룹 삭제**(문제 보고가 없음을 확인한 뒤)

```bash
bq rm -f --transfer_config projects/100000000011/locations/asia-northeast1/transferConfigs/a692f453-0e7a-4e21-a8a9-d98d17cce6ad
bq rm -f --transfer_config projects/100000000011/locations/asia-northeast1/transferConfigs/dee46b6b-183e-432e-a64b-b95c8a878267
bq rm -f --transfer_config projects/100000000011/locations/asia-northeast1/transferConfigs/07c09492-9e2f-4826-a287-a0084a3b6e99
```

- [ ] **Step P4-5: 버전 관리 파일 뒷정리 PR**

```bash
git checkout -b chore/remove-company2-scheduled-query-sql
git rm bigquery/app2_analytics/user_funnel_summary_daily.sql \
  bigquery/app2_analytics/user_funnel_summary_backfill.sql \
  bigquery/app2_analytics/user_funnel_summary_preview.sql \
  bigquery/app2_analytics/create_tables.sql \
  bigquery/report_for_company/funnel_analysis_report_for_company2.sql \
  bigquery/report_for_company/report_for_company2.sql
git commit -m "chore(bigquery): dbt로 이관 완료한 company2 스케줄 쿼리 SQL 삭제"
```

`bigquery/README.md`의 `app2_analytics` / funnel에 대한 언급도 같은 PR에서 갱신한다(해당 절을 삭제하고 dbt 모델 참조로 교체).

- [ ] 기존 테이블(`analytics.user_funnel_summary`, `report_for_company.*`)은 **삭제하지 않는다**(아카이브로 방치)

---

## 검증 정리

| 검증 | 타이밍 | 방법 |
|---|---|---|
| SQL 구문·의존성 해석 | Task 1~5 | `dbt compile` / `dbt run`(dev) |
| schema 테스트 | Task 1~5 | `dbt test`(unique / not_null) |
| regexp 매치 동작 | 완료(2026-08-05) | BQ 실측(PC ✅ mobile ✅ ap ✅ 오매칭 없음) |
| 집계값의 정확성 | Phase 2 | 운영 병행 가동의 주간 대조 |
| report 열 호환 | Phase 2 | 행 단위 EXCEPT DISTINCT |
