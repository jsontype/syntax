# SQL 템플릿 모음

플레이스홀더: `{{user_id}}`, `{{job_id}}`, `{{session_id}}`, `{{uic_id}}`, `{{session_ids}}`

SQL 을 생성할 때는 모든 플레이스홀더를 실제 값으로 치환하고, SQL 주석으로 단계 라벨을 삽입할 것.

**중요 규칙:**
- UPDATE 는 반드시 `BEGIN;` 으로 시작한다
- 확인 SELECT 뒤에 `-- COMMIT;` 과 `-- ROLLBACK;` 을 주석으로 둘 다 출력한다
- 오퍼레이터가 확인한 뒤 둘 중 하나를 실행한다

---

## 정보 수집 쿼리

### session_id 로 user_id, job_id 취득

```sql
-- ================================================
-- Step 0-1: session_id 로 user_id, job_id 취득
-- ================================================
SELECT id, user_id, job_id, deleted, created_at
FROM "public"."interview_sessions"
WHERE id = '{{session_id}}';
```

### 여러 session_id 로 일괄 취득

```sql
-- ================================================
-- Step 0-1: 여러 session_id 로 user_id, job_id 일괄 취득
-- ================================================
SELECT id, user_id, job_id, deleted, created_at
FROM "public"."interview_sessions"
WHERE id IN (
    '{{session_id_1}}',
    '{{session_id_2}}'
);
```

### user_interview_counts 확인

```sql
-- ================================================
-- Step 0-2: user_interview_counts 확인
-- ================================================
SELECT * FROM "public"."user_interview_counts"
WHERE user_id = '{{user_id}}'
AND deleted_at IS NULL;
```

### 여러 사용자의 user_interview_counts 일괄 확인

```sql
-- ================================================
-- Step 0-2: 여러 사용자 user_interview_counts 일괄 확인
-- ================================================
SELECT * FROM "public"."user_interview_counts"
WHERE (user_id, job_id) IN (
    ('{{user_id_1}}', '{{job_id_1}}'),
    ('{{user_id_2}}', '{{job_id_2}}')
)
AND deleted_at IS NULL;
```

### 관련 세션 목록(해당 user_id + job_id)

```sql
-- ================================================
-- Step 0-3: 관련 세션·리포트 목록
-- ================================================
SELECT
    is_tbl.id as session_id,
    is_tbl.user_id,
    is_tbl.job_id,
    is_tbl.deleted as session_deleted,
    is_tbl.created_at as session_created_at,
    fr.id as feedback_report_id,
    fr.deleted as feedback_deleted,
    fr.deleted_at as feedback_deleted_at
FROM "public"."interview_sessions" is_tbl
LEFT JOIN "public"."feedback_reports" fr ON is_tbl.id = fr.session_id
WHERE is_tbl.job_id = '{{job_id}}'
    AND is_tbl.user_id = '{{user_id}}'
ORDER BY is_tbl.created_at DESC;
```

### 여러 사용자의 관련 세션 목록

```sql
-- ================================================
-- Step 0-3: 여러 사용자 관련 세션·리포트 목록
-- ================================================
SELECT
    is_tbl.id as session_id,
    is_tbl.user_id,
    is_tbl.job_id,
    is_tbl.deleted as session_deleted,
    is_tbl.created_at as session_created_at,
    fr.id as feedback_report_id,
    fr.deleted as feedback_deleted,
    fr.deleted_at as feedback_deleted_at
FROM "public"."interview_sessions" is_tbl
LEFT JOIN "public"."feedback_reports" fr ON is_tbl.id = fr.session_id
WHERE (is_tbl.user_id, is_tbl.job_id) IN (
    ('{{user_id_1}}', '{{job_id_1}}'),
    ('{{user_id_2}}', '{{job_id_2}}')
)
ORDER BY is_tbl.user_id, is_tbl.created_at DESC;
```

---

## Step 1: 횟수 리셋

### 단일 사용자

```sql
-- ================================================
-- Step 1: 횟수 리셋 (user_interview_counts)
-- ================================================
BEGIN;

UPDATE "public"."user_interview_counts"
SET
  count = 0,
  reset_count = reset_count + 1,
  last_reset_at = NOW(),
  updated_at = NOW()
WHERE id = {{uic_id}}
AND user_id = '{{user_id}}'
AND deleted_at IS NULL;

-- 확인 → 문제없으면 COMMIT, 되돌리려면 ROLLBACK
SELECT id, user_id, job_id, count, total_count, reset_count, last_reset_at, updated_at
FROM "public"."user_interview_counts"
WHERE id = {{uic_id}}
AND user_id = '{{user_id}}';

-- COMMIT;
-- ROLLBACK;
```

### 여러 사용자 일괄

```sql
-- ================================================
-- Step 1: 횟수 리셋 (user_interview_counts) - 여러 사용자
-- ================================================
BEGIN;

-- ---- 사용자1: {{user_id_1}} ----
UPDATE "public"."user_interview_counts"
SET count = 0, reset_count = reset_count + 1, last_reset_at = NOW(), updated_at = NOW()
WHERE id = {{uic_id_1}} AND user_id = '{{user_id_1}}' AND deleted_at IS NULL;

-- ---- 사용자2: {{user_id_2}} ----
UPDATE "public"."user_interview_counts"
SET count = 0, reset_count = reset_count + 1, last_reset_at = NOW(), updated_at = NOW()
WHERE id = {{uic_id_2}} AND user_id = '{{user_id_2}}' AND deleted_at IS NULL;

-- 확인 → 문제없으면 COMMIT, 되돌리려면 ROLLBACK
SELECT id, user_id, job_id, count, total_count, reset_count, last_reset_at, updated_at
FROM "public"."user_interview_counts"
WHERE id IN ({{uic_id_1}}, {{uic_id_2}});

-- COMMIT;
-- ROLLBACK;
```

---

## Step 2: 리포트 비표시

### 단일 사용자

```sql
-- ================================================
-- Step 2: 리포트 비표시 (feedback_reports)
-- ================================================
BEGIN;

UPDATE "public"."feedback_reports"
SET
    deleted = true,
    deleted_at = NOW(),
    updated_at = NOW()
WHERE session_id IN ({{session_ids}})
AND deleted = false;

-- 확인 → 문제없으면 COMMIT, 되돌리려면 ROLLBACK
SELECT id, session_id, deleted, deleted_at, updated_at
FROM "public"."feedback_reports"
WHERE session_id IN ({{session_ids}});

-- COMMIT;
-- ROLLBACK;
```

### 여러 사용자 일괄

```sql
-- ================================================
-- Step 2: 리포트 비표시 (feedback_reports) - 여러 사용자
-- ================================================
BEGIN;

UPDATE "public"."feedback_reports"
SET
    deleted = true,
    deleted_at = NOW(),
    updated_at = NOW()
WHERE session_id IN (
    -- 사용자1
    '{{session_id_1a}}', '{{session_id_1b}}',
    -- 사용자2
    '{{session_id_2a}}', '{{session_id_2b}}'
)
AND deleted = false;

-- 확인 → 문제없으면 COMMIT, 되돌리려면 ROLLBACK
SELECT id, session_id, deleted, deleted_at
FROM "public"."feedback_reports"
WHERE session_id IN (
    '{{session_id_1a}}', '{{session_id_1b}}',
    '{{session_id_2a}}', '{{session_id_2b}}'
);

-- COMMIT;
-- ROLLBACK;
```

---

## Step 3: 세션 논리 삭제

### 단일 사용자

```sql
-- ================================================
-- Step 3: 세션 논리 삭제 (interview_sessions)
-- ================================================
BEGIN;

UPDATE "public"."interview_sessions"
SET
    deleted = true,
    deleted_at = NOW(),
    updated_at = NOW()
WHERE id IN ({{session_ids}})
AND deleted = false;

-- 확인 → 문제없으면 COMMIT, 되돌리려면 ROLLBACK
SELECT
    is_tbl.id,
    is_tbl.user_id,
    is_tbl.deleted as session_deleted,
    is_tbl.deleted_at,
    fr.deleted as feedback_deleted
FROM "public"."interview_sessions" is_tbl
LEFT JOIN "public"."feedback_reports" fr ON is_tbl.id = fr.session_id
WHERE is_tbl.id IN ({{session_ids}});

-- COMMIT;
-- ROLLBACK;
```

### 여러 사용자 일괄

```sql
-- ================================================
-- Step 3: 세션 논리 삭제 (interview_sessions) - 여러 사용자
-- ================================================
BEGIN;

UPDATE "public"."interview_sessions"
SET
    deleted = true,
    deleted_at = NOW(),
    updated_at = NOW()
WHERE id IN (
    -- 사용자1
    '{{session_id_1a}}', '{{session_id_1b}}',
    -- 사용자2
    '{{session_id_2a}}', '{{session_id_2b}}'
)
AND deleted = false;

-- 확인 → 문제없으면 COMMIT, 되돌리려면 ROLLBACK
SELECT
    is_tbl.id,
    is_tbl.user_id,
    is_tbl.deleted as session_deleted,
    is_tbl.deleted_at,
    fr.deleted as feedback_deleted
FROM "public"."interview_sessions" is_tbl
LEFT JOIN "public"."feedback_reports" fr ON is_tbl.id = fr.session_id
WHERE is_tbl.id IN (
    '{{session_id_1a}}', '{{session_id_1b}}',
    '{{session_id_2a}}', '{{session_id_2b}}'
);

-- COMMIT;
-- ROLLBACK;
```

---

## 감사 기록 템플릿

조작 완료 후 다음 형식으로 기록을 남긴다:

```markdown
| 항목 | 값 |
|------|-----|
| 실시 일시 | {{datetime}} |
| 실시자 | {{operator}} |
| user_id | {{user_id}} |
| job_id | {{job_id}} |
| user_interview_counts.id | {{uic_id}} |
| 리셋 전 count | {{before_count}} |
| 리셋 후 reset_count | {{after_reset_count}} |
| 삭제한 session_id | {{session_ids}} |
| 삭제한 feedback_report_id | {{feedback_report_ids}} |
```
