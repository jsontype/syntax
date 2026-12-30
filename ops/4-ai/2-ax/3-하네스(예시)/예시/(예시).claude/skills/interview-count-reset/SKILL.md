---
name: interview-count-reset
description: >
  면접 횟수 리셋의 AlloyDB 조작 가이드. session_id 또는 user_id+job_id 로부터
  횟수 리셋·리포트 비표시·세션 논리 삭제 SQL 을 생성.
  「횟수 리셋」「count reset」「면접 횟수」「interview count」「AlloyDB 조작」으로 발동.
globs:
alwaysApply: false
---

# 면접 횟수 리셋 AlloyDB 조작 스킬

## 개요

면접 실시 횟수 상한에 도달한 사용자의 카운트를 리셋하는 운영 오퍼레이션.
AlloyDB(PostgreSQL)에 직접 SQL 을 실행하는 3단계 절차.

| Step | 조작 | 대상 테이블 |
|------|------|-------------|
| 1 | 실시 횟수 리셋 | `user_interview_counts` |
| 2 | 피드백 리포트 비표시 | `feedback_reports` |
| 3 | 면접 세션 논리 삭제 | `interview_sessions` |

> **기존 API 와의 관계:** `src/app/api/users/[userId]/jobs/[jobId]/reset-count/route.ts` 는 Step1 만 대응.
> 수동 AlloyDB 조작은 Step2,3(리포트 비표시·세션 삭제)도 포함하는 완전판.

## 진입점

### A. session_id 에서 시작(가장 일반적)

1. `interview_sessions` 에서 `user_id`, `job_id` 를 취득
2. 이후 Step 1~3 을 실행

### B. user_id + job_id 에서 시작

1. 바로 Step 1 로 진행

### C. 여러 사용자 일괄 대응

1. 여러 개의 session_id(또는 user_id + job_id 쌍)를 받는다
2. Step 0 에서 전체 사용자의 정보를 일괄 수집
3. Step 1~3 을 **사용자마다 SQL 주석으로 구분해** 일괄 출력
4. 오퍼레이터는 한 번 복사로 전체 사용자분을 실행할 수 있다

## 워크플로

```
Input: session_id or (user_id + job_id)
  │
  ▼
Step 0: 정보 수집
  - user_id, job_id 특정
  - user_interview_counts 현재 상태 확인
  - 관련 세션·리포트 목록 취득
  - 【판단】어느 세션을 삭제 대상으로 할지
  │
  ▼
Step 1: 횟수 리셋 (user_interview_counts)
  - count → 0, reset_count++, last_reset_at → NOW()
  │
  ▼
Step 2: 리포트 비표시 (feedback_reports)
  - 대상 session_id 의 리포트를 deleted = true
  │
  ▼
Step 3: 세션 논리 삭제 (interview_sessions)
  - 대상 session_id 를 deleted = true
  │
  ▼
완료: 최종 확인 SELECT + 감사 기록
```

## 대상 테이블 정의

### user_interview_counts

| 컬럼 | 타입 | 설명 |
|--------|-----|------|
| id | BigInt (PK) | 자동 채번 |
| user_id | VARCHAR(191) | 사용자 ID |
| job_id | VARCHAR(191) | 구인 ID |
| count | Int | 현재 실시 횟수(리셋 대상) |
| total_count | Int | 누적 실시 횟수(리셋하지 않음) |
| reset_count | Int | 리셋 횟수 |
| last_reset_at | Timestamptz | 최종 리셋 일시 |
| last_started_at | Timestamptz | 최종 시작 일시 |
| created_at | Timestamptz | 작성 일시 |
| updated_at | Timestamptz | 갱신 일시 |
| deleted_at | Timestamptz | 논리 삭제 일시 |

### interview_sessions

| 컬럼 | 타입 | 설명 |
|--------|-----|------|
| id | VARCHAR (PK, UUID) | 세션 ID |
| user_id | VARCHAR(191) | 사용자 ID |
| job_id | VARCHAR(191) | 구인 ID |
| deleted | Boolean | 삭제 플래그 |
| deleted_at | Timestamptz | 논리 삭제 일시 |
| created_at | Timestamptz | 작성 일시 |
| updated_at | Timestamptz | 갱신 일시 |

### feedback_reports

| 컬럼 | 타입 | 설명 |
|--------|-----|------|
| id | VARCHAR (PK, UUID) | 리포트 ID |
| session_id | VARCHAR (UNIQUE) | 세션 ID |
| deleted | Boolean | 삭제 플래그 |
| deleted_at | Timestamptz | 논리 삭제 일시 |
| updated_at | Timestamptz | 갱신 일시 |

## 안전 규칙

1. **BEGIN → 확인 → ROLLBACK or COMMIT** — UPDATE 는 반드시 BEGIN 으로 시작하고, 확인 SELECT 결과를 본 뒤 COMMIT 또는 ROLLBACK 을 선택한다
2. **검증 SELECT 필수** — UPDATE 전후로 반드시 SELECT 로 상태를 확인한다
3. **WHERE 절 필수** — WHERE 없는 UPDATE 는 절대 금지
4. **`AND deleted = false` 가드** — 이미 삭제된 레코드를 이중 갱신하지 않는다
5. **단계마다 독립 실행** — Step1 완료 후 Step2 에서 문제가 생겨도 Step1 은 안전
6. **오퍼레이터 판단** — 어느 세션/리포트를 삭제 대상으로 할지는 오퍼레이터가 결정

## 출력 규칙

SQL 을 생성할 때는 다음 규칙을 따른다:

- **단계 라벨은 SQL 주석**(`-- Step N: ○○`)으로 삽입 → AlloyDB 에 그대로 붙여 넣을 수 있다
- **플레이스홀더는 실제 값으로 치환된 상태**로 출력한다(`{{user_id}}` 가 아니라 실제 UUID)
- **검증 SELECT 와 UPDATE 를 같은 출력에 포함한다** → 한 번 복사로 실행 가능
- **`/copy` 로 복사해 AlloyDB 에 그대로 붙여 넣을 수 있는** 형식으로 한다

### 출력 포맷 예(단일 사용자)

```sql
-- ================================================
-- Step 1: 횟수 리셋
-- ================================================
BEGIN;

UPDATE "public"."user_interview_counts"
SET
  count = 0,
  reset_count = reset_count + 1,
  last_reset_at = NOW(),
  updated_at = NOW()
WHERE id = 1690
AND user_id = '7b9a4463-0589-45c1-ad3a-d7238c95b277';

-- 확인 → 문제없으면 COMMIT, 되돌리려면 ROLLBACK
SELECT * FROM "public"."user_interview_counts"
WHERE id = 1690 AND user_id = '7b9a4463-0589-45c1-ad3a-d7238c95b277';

-- COMMIT;
-- ROLLBACK;
```

### 출력 포맷 예(여러 사용자 일괄)

```sql
-- ================================================
-- Step 1: 횟수 리셋
-- ================================================
BEGIN;

-- ---- 사용자1 ----
UPDATE "public"."user_interview_counts"
SET count = 0, reset_count = reset_count + 1, last_reset_at = NOW(), updated_at = NOW()
WHERE id = 1690 AND user_id = 'aaa-111';

-- ---- 사용자2 ----
UPDATE "public"."user_interview_counts"
SET count = 0, reset_count = reset_count + 1, last_reset_at = NOW(), updated_at = NOW()
WHERE id = 1705 AND user_id = 'bbb-222';

-- 확인
SELECT id, user_id, count, reset_count, last_reset_at
FROM "public"."user_interview_counts"
WHERE id IN (1690, 1705);

-- COMMIT;
-- ROLLBACK;
```

## 판단 포인트

오퍼레이터의 판단이 필요한 부분:

1. **Step 0 후** — 표시된 전체 세션 중 어느 session_id 를 삭제 대상으로 할지
2. **Step 2 대상** — feedback_reports 가 없는 세션은 건너뜀
3. **Step 3 대상** — Step 2 와 같은 session_id 를 쓰는 것이 기본이지만 다른 경우도 있을 수 있다

## 참조 파일

- `checklist.md` — 단계별 조작 체크리스트
- `query-templates.md` — 플레이스홀더가 있는 SQL 템플릿 모음
- `lessons-learned.md` — 과거 실패와 재발 방지책
- `prisma/postgresql/schema.prisma` — 테이블 정의의 정확한 소스
- `src/app/api/users/[userId]/jobs/[jobId]/reset-count/route.ts` — 기존 API 구현(Step1 만)
