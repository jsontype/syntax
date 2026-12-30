# ats2-demo2(company4-demo2) ats2 webhook URL 운영 갱신 SQL

- 대상 환경: 운영 AlloyDB(PostgreSQL)
- 대상 기업: `companies.code = 'company4-demo2'`(ats2-demo2)
- 변경 내용: `ats_webhook_url`을 `https://stg103.company4.example/tenant1/applicant/app0/app0ai-complete`로 갱신
- 실행 방법: 트랜잭션 안에서 「확인 → UPDATE → 확인」하고, 결과가 올바르면 `COMMIT`, 잘못되었으면 `ROLLBACK`

```sql
BEGIN;

-- 1. 변경 전 확인(1행·ats_integration='ats2'·현행 stg111 계열일 것)
SELECT id, code, name, ats_integration, ats_webhook_url, deleted, updated_at
FROM companies
WHERE code = 'company4-demo2';

-- 2. webhook URL을 stg103 계열로 갱신
--    (raw SQL에서는 Prisma의 @updatedAt이 동작하지 않으므로 updated_at을 명시)
UPDATE companies
SET ats_webhook_url = 'https://stg103.company4.example/tenant1/applicant/app0/app0ai-complete',
    updated_at      = NOW()
WHERE code = 'company4-demo2';

-- 3. 변경 후 확인(ats_webhook_url이 stg103 계열로 되어 있고 UPDATE가 1행일 것)
SELECT code, ats_integration, ats_webhook_url, updated_at
FROM companies
WHERE code = 'company4-demo2';

-- 4. 위 3이 예상대로면 COMMIT, 예상 밖이면 아래 줄을 ROLLBACK으로 바꾼다
COMMIT;
-- ROLLBACK;
```
