# 작업 카탈로그 & SQL 템플릿

**블록 일괄 실행 금지**: SQL 은 한 문장씩 실행하고, 영향 행 수·확인 SELECT 결과를 본 뒤 COMMIT 한다.

## 설정의 3분류

| 분류 | 작업 | 수단 |
| --------------------------------- | ------------------------------------------------------------------------------------------------------------ | --------------------------------------------- |
| 영구: SQL+구현 | 설문 심층 질문(interview-forms) / ES 심층 질문 / 커스텀 기업 설정 / 섹션 마스터 | 이 스킬 + custom-company-setup(구현을 동반) |
| 잠정: SQL(SP2 가 UI 화할 때까지) | 자동 제출(job_ats_configs) / 지원자 ID 유효성 검사(현재는 코드 쪽·SQL 단독으로는 불가) / interviewUrl·기간 연장 | 이 스킬 |
| UI 완료 | 아젠다의 일반 편집(구성·순서·심층 질문 값 변경) / 모집 기본 설정 | web 을 안내(SQL 로 대응하지 않음) |

## T1. interviewUrl 전환(jobs)

위험도: Tier1(UPDATE 1행·가역)

```sql
-- 사전 확인(대상 행의 전체 컬럼을 백업으로 기록)
SELECT * FROM jobs WHERE code = '{{job_code}}';

BEGIN;
UPDATE jobs
SET interview_url = '{{new_interview_url}}', updated_at = now()
WHERE code = '{{job_code}}' AND deleted = false;
-- 1 row 갱신을 확인
-- 확인 후 손으로 실행: COMMIT;(예상 밖이면 ROLLBACK;)
```

## T2. 모집 기간 연장(usage_periods)

위험도: Tier1

```sql
-- 사전 확인(대상 행의 전체 컬럼을 백업으로 기록)
SELECT * FROM usage_periods WHERE job_code = '{{job_code}}' AND deleted = false;

BEGIN;
-- end_date_jst 의 형식: YYYY-MM-DD HH:MM:SS+09(JST)
UPDATE usage_periods
SET end_date = '{{end_date_jst}}', updated_at = now()
WHERE job_code = '{{job_code}}' AND deleted = false;
-- 1 row 갱신을 확인
-- 확인 후 손으로 실행: COMMIT;(예상 밖이면 ROLLBACK;)
```

## T3. DB 아젠다 논리 삭제 → YAML 폴백(job_interview_configs / sections)

위험도: Tier1(논리 삭제·가역. backend 의 존재 판정은 deleted=false 로 거르므로 물리 삭제 불필요)

```sql
-- 사전 확인: 아젠다 현황(백업으로 전체 행 기록)
SELECT jic.id AS config_id, jic.job_code, jic.name,
       jis.sort_order, ism.code AS section_code,
       jis.depth_mode, jis.depth_min, jis.depth_max, jis.deleted
FROM job_interview_configs jic
LEFT JOIN job_interview_sections jis ON jis.job_interview_config_id = jic.id
LEFT JOIN interview_section_masters ism ON ism.id = jis.section_master_id
WHERE jic.job_code = '{{job_code}}'
ORDER BY jis.sort_order;

-- 백업(대상 행의 전체 컬럼)
SELECT * FROM job_interview_configs WHERE job_code = '{{job_code}}';
SELECT * FROM job_interview_sections
WHERE job_interview_config_id IN (
  SELECT id FROM job_interview_configs WHERE job_code = '{{job_code}}'
);

BEGIN;
UPDATE job_interview_sections
SET deleted = true, deleted_at = now(), updated_at = now()
WHERE job_interview_config_id IN (
  SELECT id FROM job_interview_configs WHERE job_code = '{{job_code}}'
) AND deleted = false;
UPDATE job_interview_configs
SET deleted = true, deleted_at = now(), updated_at = now()
WHERE job_code = '{{job_code}}' AND deleted = false;
-- 살아 있는 config가 0건인지 확인하고 COMMIT
SELECT count(*) FROM job_interview_configs
WHERE job_code = '{{job_code}}' AND deleted = false;
-- 확인 후 손으로 실행: COMMIT;(예상 밖이면 ROLLBACK;)

-- 되돌리는 경우: deleted = false, deleted_at = NULL로 UPDATE(가역)
```

주의 사항: 삭제 후에는 backend 가 `interviews/custom/config.{{promptVersion}}.yaml` 로 폴백한다. **대상 YAML 이 운영에 배포되어 있는지 먼저 확인**(머지≠릴리스. 배치되어 있지 않으면 면접/리포트가 500).

## T4. 아젠다에 섹션 추가(job_interview_sections)

위험도: Tier2(sort_order 시프트·마스터 재활성화의 영향 범위 있음 → 실행 전 리뷰)

```sql
-- (A) 추가하려는 섹션의 마스터 확인
-- interview_section_masters 는 [code, company_code] 복합 유니크(같은 이름의 code 가 여러 회사에 존재할 수 있다)
SELECT id, code, name, prompt_version, company_code, is_active, deleted
FROM interview_section_masters
WHERE code = '{{section_code}}' AND (company_code = '{{company_code}}' OR company_code IS NULL);

-- (B) 마스터가 deleted=true이면 재활성화의 영향 범위를 반드시 확인
--     (다른 모집이 이 마스터를 참조하고 있으면 딸려서 부활한다)
SELECT jis.job_interview_config_id, jic.job_code, jis.deleted
FROM job_interview_sections jis
JOIN job_interview_configs jic ON jic.id = jis.job_interview_config_id
WHERE jis.section_master_id = {{master_id}};

BEGIN;
-- 마스터 재활성화(B에서 영향 없음을 확인한 경우에만)
UPDATE interview_section_masters
SET deleted = false, deleted_at = NULL, updated_at = now()
WHERE id = {{master_id}};
-- 삽입 위치보다 뒤를 뒤로 시프트
UPDATE job_interview_sections
SET sort_order = sort_order + 1, updated_at = now()
WHERE job_interview_config_id = {{config_id}} AND sort_order > {{insert_after}};
-- 삽입
INSERT INTO job_interview_sections
  (job_interview_config_id, section_master_id, sort_order,
   initial_question, depth_mode, depth_min, depth_max,
   created_at, updated_at, deleted)
VALUES
  ({{config_id}}, {{master_id}}, {{insert_after}} + 1,
   NULL, '{{count_or_time}}', {{min}}, {{max}}, now(), now(), false);
-- 확인: 순서·master_deleted=false 를 본다
-- 확인 후 손으로 실행: COMMIT;(예상 밖이면 ROLLBACK;)
```

주의 사항:

- depth_mode='time' 의 min/max 는 **분**(횟수가 아니다). 횟수 제어는 'count'.
- 마스터가 seed CSV(web 쪽)로 구동되는 경우, DB 재활성화는 CSV 와 괴리된다. 영구 대응은 CSV 수정 PR(담당 팀에 확인).

## T5. 자동 제출 설정(job_ats_configs) ※ SP2a UI화까지의 임시 조치

위험도: Tier1

```sql
SELECT * FROM job_ats_configs WHERE job_code = '{{job_code}}';

-- 기존 행이 있으면 UPDATE, 없으면 INSERT
BEGIN;
UPDATE job_ats_configs
SET days_after_max = {{max}}, days_after_default = {{default}}, updated_at = now()
WHERE job_code = '{{job_code}}' AND deleted = false;
-- 1 row 갱신을 확인
-- 확인 후 손으로 실행: COMMIT;(예상 밖이면 ROLLBACK;)
```

```sql
-- 행이 없는 경우(사전 SELECT 가 0건): jobs 에서 job_id 를 가져와 INSERT
BEGIN;
INSERT INTO job_ats_configs
  (job_id, job_code, days_after_max, days_after_default, created_at, updated_at, deleted)
SELECT id, code, {{max}}, {{default}}, now(), now(), false
FROM jobs
WHERE code = '{{job_code}}' AND deleted = false;
-- 1 row INSERT 를 확인
-- 확인 후 손으로 실행: COMMIT;(예상 밖이면 ROLLBACK;)
```

```sql
-- 논리 삭제된 행이 남아 있는 경우(job_code / job_id 가 UNIQUE 이므로 INSERT 는 유일 제약 위반이 된다)
-- → 물리 DELETE 하지 않고 기존 행을 되살려 값을 설정
BEGIN;
UPDATE job_ats_configs
SET days_after_max = {{max}}, days_after_default = {{default}},
    deleted = false, deleted_at = NULL, updated_at = now()
WHERE job_code = '{{job_code}}';
-- 확인 후 손으로 실행: COMMIT;(예상 밖이면 ROLLBACK;)
```

주의 사항: 현재 배치 auto-submission.ts 는 DB 를 참조하지 않는다(하드코딩). 배치가 DB 를 참조하게 되기(SP2a) 전까지 이 설정은 배치에 반영되지 않는다. 하드코딩 변경이 필요하면 코드 PR 로 대응한다.

## T7. interviewSetupUrl 전환(jobs)

위험도: Tier1(UPDATE 1행·가역)

```sql
-- 사전 확인(대상 행의 전체 컬럼을 백업으로 기록)
SELECT * FROM jobs WHERE code = '{{job_code}}';

BEGIN;
UPDATE jobs
SET interview_setup_url = '{{new_interview_setup_url}}', updated_at = now()
WHERE code = '{{job_code}}' AND deleted = false;
-- 1 row 갱신을 확인
-- 확인 후 손으로 실행: COMMIT;(예상 밖이면 ROLLBACK;)
```

주의 사항:

- **seed(jobs.json upsert) 가동 중에는 SQL 단독으로 완결되지 않는다**. `prisma/seeds/*/data/jobs.json` 의 같은 값 변경 PR 과 세트로 실행한다(PR 머지 전에 배포가 돌면 seed 가 옛 값으로 되돌린다). seed 정지 후에는 SQL 단독으로 가능.
- 이동할 라우트(예: `/interview-setup/tutorial/enter-name-with-applicant-id`)와, applicant ID 입력 화면인 경우 `validation-rules.config.ts` 의 company_code 항목이 **운영에 배포되어 있는지** 먼저 확인한다.

## T6. SQL 단독으로 대응할 수 없는 것(안내 경로)

| 요청 | 대응 |
| ---------------------------- | --------------------------------------------------------------------------------------- |
| 지원자 ID 유효성 검사 변경 | src/configs/enter-name/validation-rules.config.ts의 코드 PR(SP2b에서 DB화 예정) |
| 설문 심층 질문 추가 | interview-forms 라우트 + backend YAML의 구현 PR + 필요한 SQL. custom-company-setup 참조 |
| ES 심층 질문 설정 | backend YAML(embedded questions / applicant_info)의 구현 PR. custom-company-setup 참조 |
| 면접 횟수 리셋 | interview-count-reset skill |
| 아젠다의 일반 편집 | web 관리 화면 안내 |
