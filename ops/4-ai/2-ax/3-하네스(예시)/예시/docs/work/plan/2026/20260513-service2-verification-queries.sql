-- ================================================================
-- Service2 로그인리스 송객 스테이징 검증용 SQL(PostgreSQL / AlloyDB)
-- 대상 DB: app2-staging AlloyDB `app2`
-- 관련 PR: #3957
-- ----------------------------------------------------------------
-- 사용법:
--   검증에서 보낼 값을 정하고, 각 섹션을 위에서부터 차례로 실행한다.
--   외부 IF: POST body의 `client_entry_id` 파라미터
--   내부 DB: `temporary_ats_sessions.compound_id` 컬럼에 저장된다
--   예: \set compound_id 'stg-service2-20260513-002'
--   psql 환경 변수로 넘기는 경우: psql ... -v compound_id="'stg-service2-20260513-002'"
-- ================================================================


-- ================================================================
-- 0. 사전 확인(B. DB 준비)
-- ================================================================

-- 0-0. Service2용 Job 레코드 존재 확인(필수)
-- 새 API `/api/service2/loginless/session`은 validateJob에서
-- `Job.code = tempSession.jobCode`를 조회하므로 jobCode='service2'인 행이 필요.
-- 없으면 seed가 필요(또는 route.ts 쪽에서 jobCode를 바꾼다).
SELECT id, code, name, deleted, deleted_at
FROM jobs
WHERE code = 'service2';

-- 0-1. 테이블 존재 확인(최소한의 스모크)
SELECT EXISTS (
    SELECT FROM information_schema.tables
    WHERE table_schema = 'public' AND table_name = 'temporary_ats_sessions'
) AS table_exists;

-- 0-2. 테이블 정의 확인(컬럼 / 타입 / NOT NULL)
SELECT column_name, data_type, character_maximum_length, is_nullable, column_default
FROM information_schema.columns
WHERE table_schema = 'public' AND table_name = 'temporary_ats_sessions'
ORDER BY ordinal_position;

-- 0-3. 인덱스 확인(route.ts는 compound_id를 키로 등록한다. 검색 용이성 관점)
SELECT indexname, indexdef
FROM pg_indexes
WHERE schemaname = 'public' AND tablename = 'temporary_ats_sessions';

-- 0-4. 최신 migration 적용 상황(PR에서 전제로 하는 migration이 적용되어 있는지)
SELECT migration_name, finished_at, applied_steps_count
FROM _prisma_migrations
WHERE migration_name LIKE '%temporary_ats_sessions%'
   OR migration_name LIKE '%loginless%'
ORDER BY finished_at DESC
LIMIT 10;


-- ================================================================
-- 1. POST /service2 실행 직전의 베이스라인 취득
-- ================================================================

-- 1-1. 검증 compound_id의 기존 행 클린업(과거 검증 잔해 제거)
-- ⚠️ 필요에 따라 수동으로 실행한다. 실수로 지우지 않도록 dry-run 권장.
SELECT id, compound_id, status, created_at, expires_at, consumed_at
FROM temporary_ats_sessions
WHERE compound_id = 'stg-service2-20260513-002'
  AND ats_integration = 'service2'
ORDER BY created_at DESC;

-- 삭제(필요하면)
-- DELETE FROM temporary_ats_sessions
-- WHERE compound_id = 'stg-service2-20260513-002' AND ats_integration = 'service2';

-- 1-2. POST 전 건수 기록
SELECT COUNT(*) AS before_count
FROM temporary_ats_sessions
WHERE ats_integration = 'service2';


-- ================================================================
-- 2. POST /service2 실행 직후 확인
-- ================================================================

-- 2-1. 새 row가 생성되었는지(최신 1건)
SELECT
    id,
    compound_id,
    ats_integration,
    company_code,
    job_code,
    status,
    created_at,
    expires_at,
    consumed_at,
    registration_type
FROM temporary_ats_sessions
WHERE compound_id = 'stg-service2-20260513-002'
  AND ats_integration = 'service2'
ORDER BY created_at DESC
LIMIT 1;

-- 2-2. route.ts의 고정값이 올바르게 들어갔는지(service2/service2/service2)
-- 기대값:
--   ats_integration = 'service2'
--   company_code    = 'service2'
--   job_code        = 'service2'
--   status          = 'issued'
--   expires_at - created_at = 30 minutes
SELECT
    id,
    ats_integration = 'service2' AS ats_ok,
    company_code = 'service2' AS company_ok,
    job_code = 'service2' AS job_ok,
    status = 'issued' AS status_ok,
    EXTRACT(EPOCH FROM (expires_at - created_at)) = 1800 AS ttl_30min_ok
FROM temporary_ats_sessions
WHERE compound_id = 'stg-service2-20260513-002'
  AND ats_integration = 'service2'
ORDER BY created_at DESC
LIMIT 1;

-- 2-3. Cookie의 `temp_session_id_service2`와 DB의 id가 일치하는지
-- → 브라우저 DevTools의 Cookie 값을 WHERE id = '...'에 붙여 일치 확인
-- SELECT * FROM temporary_ats_sessions WHERE id = '<cookie_value>';


-- ================================================================
-- 3. /service2/loginless에서 「AI 면접을 시작한다」 클릭 후 확인
-- ================================================================

-- 3-1. 세션이 consumed 상태로 전이되었는지
-- 기대값: status = 'consumed' / consumed_at IS NOT NULL
SELECT
    id,
    compound_id,
    status,
    consumed_at,
    created_at,
    expires_at
FROM temporary_ats_sessions
WHERE compound_id = 'stg-service2-20260513-002'
  AND ats_integration = 'service2'
ORDER BY created_at DESC
LIMIT 1;

-- 3-2. User 레코드가 생성되어 있는지
-- Service2에서는 `${client_entry_id}@service2.loginless.com`을 email 키로 사용한다.
SELECT id, email, name_kanji, name_kana, university, created_at
FROM users
WHERE email = 'stg-service2-20260513-002@service2.loginless.com';

-- 3-3. 같은 client_entry_id로 재방문했을 때 User가 새로 생성되지 않을 것
-- (미리 SELECT한 뒤, 한 번 더 POST → 시작 버튼 클릭 → 다시 SELECT해 건수가 변하지 않는지 확인)
SELECT COUNT(*) AS user_count
FROM users
WHERE email = 'stg-service2-20260513-002@service2.loginless.com';


-- ================================================================
-- 4. 이상계
-- ================================================================

-- 4-1. compound_id를 누락하고 POST하면 row가 만들어지지 않을 것
-- → 건수 증감이 없는지 확인
SELECT COUNT(*) AS after_count
FROM temporary_ats_sessions
WHERE ats_integration = 'service2';


-- ================================================================
-- 5. 검증 후 클린업
-- ================================================================

-- 검증에서 만든 row 삭제(compound_id를 좁혀 안전하게 지운다)
-- DELETE FROM temporary_ats_sessions
-- WHERE compound_id IN ('stg-service2-20260513-002')
--   AND ats_integration = 'service2';

-- 만료된 row를 겸사겸사 정리하는 경우(선택·운용에 따라)
-- DELETE FROM temporary_ats_sessions
-- WHERE ats_integration = 'service2'
--   AND expires_at < NOW() - INTERVAL '1 day';
