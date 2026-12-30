# SP1: 기업 설정 SQL 운영 skill(company-settings-ops) 구현 계획

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** seed/dump 폐지 후, 관리 화면에서 설정할 수 없는 기업 설정 변경을 사업 측 요청부터 SQL 실행까지 안전하게 처리하는 Claude Code skill 일체를 만든다.

**Architecture:** 기존 `interview-count-reset` skill의 형식(SKILL.md + query-templates.md + checklist.md + lessons-learned.md)을 따르고, 대상을 기업 설정 전반으로 일반화한다. 작업 카탈로그는 로드맵 spec의 3분류(영구 SQL 조 / 임시 SQL 조 / UI 완료)를 따르며, SQL 템플릿에는 2026-07의 company18 / company13 실제 대응에서 검증한 패턴을 담는다. 실행 기록은 `docs/operations/db-ops/`에 md로 남긴다.

**Tech Stack:** Claude Code skill(markdown만·코드 변경 없음). AlloyDB (PostgreSQL).

**가결정(tweak 포인트 — 팀 리뷰에서 뒤집히면 해당 파일의 기술만 교체):**

1. 운영 승인 = 위험도 2단계(Tier1 가역·정형 → 실행 후 Slack 보고 / Tier2 비가역·비정형 → 실행 전 SQL 리뷰 필수)
2. 실행 기록 = `docs/operations/db-ops/` 아래 월별 md
3. QA(dev) = 단독 실행 OK(기록은 운영과 동일)

**Spec:** `docs/work/discussion/2026/20260712-settings-operation-migration-roadmap-design.md`

---

### Task 1: SKILL.md(발동 조건·운영 흐름·안전 규약)

**Files:**

- Create: `.claude/skills/company-settings-ops/SKILL.md`

- [ ] **Step 1: SKILL.md 작성**

```markdown
---
name: company-settings-ops
description: >
  기업 설정 SQL 직접 변경의 운영 가이드. 관리 화면에서 설정할 수 없는 기업 설정
  (interviewUrl 전환·모집 기간 연장·DB 아젠다 조작·자동 제출 설정·
  심층 질문 계열 설정의 안내 경로)을, 사업 측 요청부터 대상 특정→SQL 생성→승인→
  실행 기록까지 안전하게 처리한다. 「설정 변경 요청」「interviewUrl 변경」「기간 연장」
  「아젠다 삭제」「자동 제출 설정」「기업 설정 SQL」「db-ops」로 발동.
globs:
alwaysApply: false
---

# 기업 설정 SQL 운영 스킬(company-settings-ops)

## 개요

seed/dump 폐지(DB 일원화) 후, 관리 화면에서 설정할 수 없는 기업 설정은 이 스킬을 거친
SQL 직접 변경으로 대응한다. 대상 작업은 [query-templates.md](query-templates.md)의
카탈로그를 따른다. 카탈로그에 없는 요청은 그때그때 설계하고, 실행 후 카탈로그에 추가한다.

## 운영 흐름
```

사업 측 요청(request-template.md 형식으로 접수)
│
▼

1. 대상 특정(근거 확인 필수·지도는 실제 땅이 아니다)
   - company_code / job_code를 DB 실데이터로 확인(요청문의 명칭만으로 확정하지 않는다)
   - 현재 값의 SELECT를 반드시 실행하고, 요청 내용과 현황의 차이를 확인
     │
     ▼
2. SQL 생성(query-templates.md의 템플릿 사용)
   - 정형: 사전 확인 SELECT → BEGIN → 변경 → 확인 SELECT → COMMIT
     │
     ▼
3. 위험도 판정(checklist.md의 Tier 표)
   - Tier1(가역·정형): 그대로 실행 가능
   - Tier2(비가역·비정형): 실행 전에 다른 엔지니어의 SQL 리뷰 필수
     │
     ▼
4. 실행(운영 / QA)
   │
   ▼
5. 실행 기록(docs/operations/db-ops/에 추가) + 요청자에게 Slack 보고

```

## 안전 규약(전 작업 공통)

- **논리 삭제를 우선한다**. 물리 DELETE는 기본 금지.
  존재 판정이 `deleted=false`로 걸러지는 테이블(예: `job_interview_configs`)은
  논리 삭제로 목적(YAML 폴백 등)을 달성할 수 있다
- 변경 전에 **반드시 백업 SELECT**(변경 대상 행의 전체 컬럼)를 실행하고,
  출력을 실행 기록에 남긴다(롤백 재료)
- UPDATE / DELETE는 반드시 `BEGIN` → 영향 행 수·확인 SELECT → `COMMIT`의
  트랜잭션으로 감싼다. 예상 건수와 일치하지 않으면 `ROLLBACK`
- 마스터 계열 테이블(`interview_section_masters` 등)의 재활성화는,
  **다른 모집에 대한 영향 범위를 먼저 SELECT로 확인**한다(공유 마스터가 딸려서 부활하는 것 방지)
- seed CSV 기반 테이블(section master 등)은 DB 직접 변경이
  소스 오브 트루스와 어긋나지 않는지 확인한다(해당 CSV의 수정 PR이 정석인 경우가 있다)

## 환경과 승인(가결정·팀 리뷰에서 확정)

| 환경 | 승인 | 기록 |
|---|---|---|
| QA (dev) | 단독 실행 OK | 필수 |
| 운영 Tier1(가역·정형) | 실행 후 Slack 보고 | 필수 |
| 운영 Tier2(비가역·비정형) | 실행 전 SQL 리뷰 필수 | 필수 |

## 관련 스킬·문서

- 면접 횟수 리셋: [interview-count-reset](../interview-count-reset/SKILL.md)(이 카탈로그의 일부·기존)
- 커스텀 기업 설정(구현+SQL 복합): [custom-company-setup](../custom-company-setup/SKILL.md)
- 실행 기록: `docs/operations/db-ops/README.md`
- 로드맵: `docs/work/discussion/2026/20260712-settings-operation-migration-roadmap-design.md`
```

- [ ] **Step 2: 검증**

Run: `head -12 .claude/skills/company-settings-ops/SKILL.md | grep -E "name:|description"`
Expected: frontmatter에 name / description이 존재

- [ ] **Step 3: 커밋**

```bash
git add .claude/skills/company-settings-ops/SKILL.md
git commit -m "feat(skills): company-settings-ops 스킬의 골격을 추가"
```

---

### Task 2: query-templates.md(작업 카탈로그 + 검증 완료 SQL 템플릿)

**Files:**

- Create: `.claude/skills/company-settings-ops/query-templates.md`

- [ ] **Step 1: query-templates.md 작성**

내용은 아래 구성. SQL은 2026-07의 company18 / company13 대응에서 실행·검증한 패턴을 `{{placeholder}}`화해 담는다.

```markdown
# 작업 카탈로그 & SQL 템플릿

## 설정의 3분류

| 분류 | 작업 | 수단 |
| --------------------------------- | ------------------------------------------------------------------------------------------------------------- | --------------------------------------------- |
| 영구: SQL+구현 | 설문 심층 질문(interview-forms) / ES 심층 질문 / 커스텀 기업 설정 / 섹션 마스터 | 이 스킬 + custom-company-setup(구현 수반) |
| 임시: SQL(SP2가 UI화할 때까지) | 자동 제출(job_ats_configs) / 지원자 ID 유효성 검사(※현재는 코드 쪽·SQL 단독으로는 불가) / interviewUrl·기간 연장 | 이 스킬 |
| UI 완료 | 아젠다 / 모집 기본 설정 | web 안내(SQL 대응하지 않음) |

## T1. interviewUrl 전환(jobs)

위험도: Tier1(UPDATE 1행·가역)

    -- 사전 확인(현재 값을 백업으로 기록)
    SELECT code, company_code, interview_url, deleted
    FROM jobs WHERE code = '{{job_code}}';

    BEGIN;
    UPDATE jobs
    SET interview_url = '{{new_interview_url}}', updated_at = now()
    WHERE code = '{{job_code}}' AND deleted = false;
    -- 1 row 갱신을 확인하고 COMMIT, 다르면 ROLLBACK
    COMMIT;

## T2. 모집 기간 연장(usage_periods)

위험도: Tier1

    SELECT job_code, start_date, end_date FROM usage_periods
    WHERE job_code = '{{job_code}}' AND deleted = false;

    BEGIN;
    UPDATE usage_periods
    SET end_date = '{{YYYY-MM-DD HH:MM:SS}}+09', updated_at = now()
    WHERE job_code = '{{job_code}}' AND deleted = false;
    COMMIT;

## T3. DB 아젠다 논리 삭제 → YAML 폴백(job_interview_configs / sections)

위험도: Tier1(논리 삭제·가역. deleted=false로 거르는 존재 판정이므로 물리 삭제 불필요)

    -- 사전 확인: 아젠다 현황(백업으로 전체 행 기록)
    SELECT jic.id AS config_id, jic.job_code, jic.name,
           jis.sort_order, ism.code AS section_code,
           jis.depth_mode, jis.depth_min, jis.depth_max, jis.deleted
    FROM job_interview_configs jic
    LEFT JOIN job_interview_sections jis ON jis.job_interview_config_id = jic.id
    LEFT JOIN interview_section_masters ism ON ism.id = jis.section_master_id
    WHERE jic.job_code = '{{job_code}}'
    ORDER BY jis.sort_order;

    BEGIN;
    UPDATE job_interview_sections SET deleted = true, deleted_at = now()
    WHERE job_interview_config_id IN (
      SELECT id FROM job_interview_configs WHERE job_code = '{{job_code}}'
    );
    UPDATE job_interview_configs SET deleted = true, deleted_at = now()
    WHERE job_code = '{{job_code}}';
    -- 살아 있는 config가 0건인지 확인하고 COMMIT
    SELECT count(*) FROM job_interview_configs
    WHERE job_code = '{{job_code}}' AND deleted = false;
    COMMIT;

    -- 되돌리는 경우: deleted = false, deleted_at = NULL로 UPDATE(가역)

주의: 삭제 후 backend는 interviews/custom/config.{{promptVersion}}.yaml로
폴백한다. **대상 YAML이 운영에 배포되어 있는지 먼저 확인**
(머지≠릴리스. 배치되어 있지 않으면 면접/리포트가 500).

## T4. 아젠다에 섹션 추가(job_interview_sections)

위험도: Tier2(sort_order 시프트·마스터 재활성화의 영향 범위 있음 → 실행 전 리뷰)

    -- (A) 추가하려는 섹션의 마스터 확인
    SELECT id, code, name, prompt_version, company_code, is_active, deleted
    FROM interview_section_masters WHERE code = '{{section_code}}';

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
    -- 확인: 순서·master_deleted=false를 보고 COMMIT
    COMMIT;

주의: depth_mode='time'의 min/max는 **분**(횟수가 아니다). 횟수 제어는 'count'.
주의: 마스터가 seed CSV(web 쪽) 기반이면 DB 재활성화는 CSV와
어긋난다. 영구 대응은 CSV 수정 PR(담당 팀에 확인).

## T5. 자동 제출 설정(job_ats_configs) ※ SP2a UI화까지의 임시 조치

위험도: Tier1

    SELECT * FROM job_ats_configs WHERE job_code = '{{job_code}}';

    -- 기존 행이 있으면 UPDATE, 없으면 INSERT
    BEGIN;
    UPDATE job_ats_configs
    SET days_after_max = {{max}}, days_after_default = {{default}}, updated_at = now()
    WHERE job_code = '{{job_code}}' AND deleted = false;
    COMMIT;

주의: 현행 배치 auto-submission.ts는 DB를 참조하지 않는다(하드코딩).
배치의 DB 참조화(SP2a) 전까지 이 설정은 배치에 반영되지 않는다.
하드코딩 변경이 필요하면 코드 PR로 대응한다.

## T6. SQL 단독으로 대응할 수 없는 것(안내 경로)

| 요청 | 대응 |
| ---------------------------- | --------------------------------------------------------------------------------------- |
| 지원자 ID 유효성 검사 변경 | src/configs/enter-name/validation-rules.config.ts의 코드 PR(SP2b에서 DB화 예정) |
| 설문 심층 질문 추가 | interview-forms 라우트 + backend YAML의 구현 PR + 필요한 SQL. custom-company-setup 참조 |
| ES 심층 질문 설정 | backend YAML(embedded questions / applicant_info)의 구현 PR. custom-company-setup 참조 |
| 면접 횟수 리셋 | interview-count-reset skill |
| 아젠다의 일반 편집 | web 관리 화면 안내 |
```

- [ ] **Step 2: 검증**

Run: `grep -c "^## T" .claude/skills/company-settings-ops/query-templates.md`
Expected: 6(T1~T6)

Run: `grep -c "BEGIN;" .claude/skills/company-settings-ops/query-templates.md`
Expected: 4 이상(T1~T5의 모든 변경 계열 템플릿에 트랜잭션 적용)

- [ ] **Step 3: 커밋**

```bash
git add .claude/skills/company-settings-ops/query-templates.md
git commit -m "feat(skills): company-settings-ops 작업 카탈로그와 SQL 템플릿을 추가"
```

---

### Task 3: request-template.md(사업 측 요청 템플릿)

**Files:**

- Create: `.claude/skills/company-settings-ops/request-template.md`

- [ ] **Step 1: request-template.md 작성**

```markdown
# 설정 변경 요청 템플릿(사업 측 → 엔지니어)

Slack의 요청 채널에 아래 형식으로 게시해 주세요.
모르는 항목은 「불명」이라고 적어 주세요(엔지니어 쪽에서 확인합니다).

    【설정 변경 요청】
    ■ 환경: 운영 / QA / 둘 다
    ■ 기업: (기업명 or company_code)
    ■ 모집: (모집명 or job_code. 리포트 URL을 붙여도 가능)
    ■ 변경하고 싶은 것: (예: 면접 접수 기간을 8/31까지 연장하고 싶다)
    ■ 희망 기한: (예: 7/15 면접 시작 전까지)
    ■ 배경: (예: 고객의 요청. Slack 스레드 URL)

## 엔지니어 쪽 접수 체크(요청을 받으면)

- [ ] company_code / job_code를 DB 실데이터로 특정했다(명칭만 보고 짐작해 진행하지 않는다)
- [ ] 변경 대상이 query-templates.md의 어느 작업인지 특정했다(T1~T6)
- [ ] 카탈로그에 없는 경우: 그때그때 설계하고, 완료 후 카탈로그에 추가한다
- [ ] UI 완료 작업(아젠다 편집 등)은 web 절차를 안내하고 완료
```

- [ ] **Step 2: 검증**

Run: `grep -c "■" .claude/skills/company-settings-ops/request-template.md`
Expected: 6

- [ ] **Step 3: 커밋**

```bash
git add .claude/skills/company-settings-ops/request-template.md
git commit -m "feat(skills): company-settings-ops 요청 템플릿을 추가"
```

---

### Task 4: checklist.md(위험도 Tier 표 + 실행 체크리스트)

**Files:**

- Create: `.claude/skills/company-settings-ops/checklist.md`

- [ ] **Step 1: checklist.md 작성**

```markdown
# 실행 체크리스트

## 위험도 Tier 판정

| Tier | 조건 | 승인 |
| ----- | ------------------------------------------------------------- | --------------------------------------- |
| Tier1 | 가역(논리 삭제·단일 행 UPDATE)이며 query-templates.md의 정형 | 단독 실행 가능 → 실행 후 Slack 보고 |
| Tier2 | 비가역(물리 DELETE·일괄 UPDATE·INSERT 포함) 또는 비정형 | 실행 전에 다른 엔지니어의 SQL 리뷰 필수 |
| QA | 환경이 QA(dev)뿐 | Tier와 관계없이 단독 실행 가능(기록은 필수) |

판정이 애매하면 Tier2로 본다.

## 실행 전

- [ ] 요청 내용과 DB 현재 값의 차이를 SELECT로 확인했다
- [ ] 백업 SELECT(대상 행의 전체 컬럼)를 실행하고 출력을 저장했다
- [ ] 영향 범위를 확인했다(공유 마스터·다른 모집으로의 파급이 없는지)
- [ ] YAML 폴백 등 코드 쪽 전제(배포 상황)를 확인했다
- [ ] Tier 판정을 하고, Tier2면 리뷰를 받았다

## 실행 중

- [ ] BEGIN → 변경 → 확인 SELECT → COMMIT 순서로 실행했다
- [ ] 영향 행 수가 예상과 일치했다(불일치면 ROLLBACK)

## 실행 후

- [ ] 사후 확인 SELECT로 기대 상태가 되었는지 확인했다
- [ ] docs/operations/db-ops/에 실행 기록을 추가했다
- [ ] 요청자에게 Slack으로 완료 보고했다(변경 전후의 값을 첨부)
- [ ] 카탈로그에 없는 작업이었다면 query-templates.md에 추가했다
```

- [ ] **Step 2: 검증**

Run: `grep -c "^- \[ \]" .claude/skills/company-settings-ops/checklist.md`
Expected: 12

- [ ] **Step 3: 커밋**

```bash
git add .claude/skills/company-settings-ops/checklist.md
git commit -m "feat(skills): company-settings-ops 실행 체크리스트를 추가"
```

---

### Task 5: 실행 기록 보관 위치(docs/operations/db-ops/)

**Files:**

- Create: `docs/operations/db-ops/README.md`
- Create: `docs/operations/db-ops/2026-07.md`

- [ ] **Step 1: README.md 작성**

```markdown
# 기업 설정 SQL 실행 기록

company-settings-ops skill(`.claude/skills/company-settings-ops/`)에 의한
운영 / QA에 대한 SQL 실행 기록. 월별 파일(`YYYY-MM.md`)에 추가한다.

## 기록 형식

    ## YYYY-MM-DD 작업명(기업 / 모집)
    - 환경: 운영 / QA
    - 실행자:
    - 요청자: (Slack 스레드 URL)
    - Tier: 1 / 2(Tier2는 리뷰어 이름도)
    - 작업: query-templates.md의 T 번호 or 「카탈로그 외」
    - 변경 전 값: (백업 SELECT의 요점)
    - 실행 SQL: (실제로 실행한 것)
    - 결과: 영향 행 수·사후 확인의 요점
```

- [ ] **Step 2: 2026-07.md를 초기 항목과 함께 작성**

최근 실제 대응(company18_v2 아젠다 논리 삭제 / company13 계열) 중
실제로 실행을 마친 것을 실행자에게 확인해 초기 항목으로 기록한다.
미실행 건은 기록하지 않는다(기록은 사실만). 실행한 것이 없으면
「(기록 없음)」이라고만 적은 파일을 만든다.

- [ ] **Step 3: 커밋**

```bash
git add docs/operations/db-ops/README.md docs/operations/db-ops/2026-07.md
git commit -m "docs(operations): 기업 설정 SQL 실행 기록 보관 위치를 추가"
```

---

### Task 6: lessons-learned.md scaffold + 전체 정합 확인

**Files:**

- Create: `.claude/skills/company-settings-ops/lessons-learned.md`
- Verify: skill 일체의 상호 참조

- [ ] **Step 1: lessons-learned.md 작성**(interview-count-reset과 같은 형식의 빈 scaffold)

```markdown
# Lessons Learned(재발 방지책) - company-settings-ops

작업할 때 반드시 확인할 것. 과거의 지적·실패에서 배운 프로젝트 고유 규칙 모음.

---

## 안티패턴

(/levelup 커맨드로 자동 추가됩니다)

---

## 과거의 실패와 대책

(/levelup 커맨드로 자동 추가됩니다)
```

- [ ] **Step 2: 상호 참조 검증**

Run: `grep -l "query-templates.md" .claude/skills/company-settings-ops/SKILL.md && grep -l "interview-count-reset" .claude/skills/company-settings-ops/SKILL.md .claude/skills/company-settings-ops/query-templates.md`
Expected: 참조가 모두 존재(끊어진 링크 없음)

Run: `npm run format`
Expected: 추가한 md가 포맷된다(차이가 나오면 포함해서 커밋)

- [ ] **Step 3: 커밋**

```bash
git add .claude/skills/company-settings-ops/lessons-learned.md
git commit -m "feat(skills): company-settings-ops lessons-learned scaffold를 추가"
```

---

### Task 7: 사업 측 공유 문구(Slack 초안)

**Files:**

- Create: 없음(대화 출력만. 실제 파일은 request-template.md가 정본)

- [ ] **Step 1: Slack 공유 문구를 출력해 사용자에게 제시**

내용: seed 폐지 후의 설정 변경 요청 흐름(request-template.md 형식),
요청 채널, 대응 SLA 기준(Tier1 당일~다음 영업일 / Tier2 리뷰 후).
문구는 사용자가 다듬어 게시한다(게시는 자동화하지 않는다).

- [ ] **Step 2: 완료 확인**

사용자에게 아래를 확인:

- 가결정 3건(승인 2단계 / 기록 보관 위치 / QA 경량화)을 팀 리뷰 결과로 확정해도 되는지
- skill 이름 `company-settings-ops`로 확정해도 되는지

---

## Self-Review 완료

- Spec 커버리지: A1(형태=skill·흐름) → Task1, A2(카탈로그 3분류·기존 skill 통합) → Task2, 요청 접수(사업 측) → Task3/7, 승인·기록(가결정) → Task4/5. A3/A4/A5는 SP2a/2b·QA 운영의 별도 계획(이 계획의 범위 밖, spec에 명시 완료)
- 플레이스홀더: SQL 템플릿의 `{{...}}`는 작성 대상 파일 자체의 사양(변수)이며 계획의 미기재가 아니다
- 타입 정합: skill 이름 `company-settings-ops`를 전 작업에서 통일. 참조 경로(query-templates.md / checklist.md / request-template.md / docs/operations/db-ops/) 일치를 Task6 Step2에서 기계 검증
