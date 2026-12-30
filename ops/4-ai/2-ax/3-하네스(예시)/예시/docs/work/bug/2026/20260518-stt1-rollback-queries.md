# 20260518 stt=1 전환의 운영 DB 롤백 / 재부여 쿼리

## 배경

`?stt=1` 전환을 진행하고 있었으나 **운영에서만 WebSocket 경유 STT 접속이 성립하지 않아** 면접이 진행되지 않으므로, 긴급히 `?stt=1`을 운영 DB(AlloyDB / PostgreSQL)에서 **일단 제거하고(§A)**, 수정 릴리스 후에 **다시 부여하기(§B)** 위한 쿼리 모음.

### 운영 고유 문제의 원인과 수정

WebSocket 접속 대상이 **`api.entry-interview.app0.example` 서브도메인 직결**(`wss://api.entry-interview.app0.example/ws/...`)로 되어 있었는데, 운영에서는 해당 서브도메인에 WebSocket 종단 구성이 없어 504 Gateway Timeout을 반환했다.

수정에서 **프론트엔드 도메인 경유**(`wss://app.entry-interview.app0.example/ws/...`)로 전환하고, 외부 LB의 `path_matcher`에서 `/v2/ws/*`와 `/ws/*`를 backend로 보내는 방식으로 변경.

- 원인 릴리스 반영 완료: 2026-05-18 **08:13 JST**(Cloud Build 시작 07:39 + 소요 34분 14초)
- 수정 릴리스 반영 완료: 2026-05-18 **12:01 JST**(Cloud Build 시작 11:38 + 소요 22분 59초)
- PR #4013(v2/stt만): merged
- PR #4014(mobile / v1 / v2 전 hook에 전개): 12:01 JST 반영 완료

**§B(재부여)는 수정 릴리스 반영 완료(12:01 JST) 후에 실행한다.**

## 대상

`prisma/seeds/production/data/jobs.json`에서 `interviewUrl`에 `?stt=1`이 포함된 모든 job. **12 jobs / 9개 기업**.

| companyCode | jobs |
|---|---:|
| company10 | 4 |
| company28 | 1 |
| company29 | 1 |
| company26 | 1 |
| company11 | 1 |
| company18 | 1 |
| company9 | 1 |
| company30 | 1 |
| company13 | 1 |

모두 `/interview/custom/<company>?stt=1`의 단순한 구조로, 끝의 `?stt=1`만 삭제하면 원래대로 돌아간다.

## 실행 절차(공통)

1. AlloyDB Studio에 해당 절의 쿼리를 **그대로** 붙여 넣고 실행
2. SELECT의 **§1 / §3 결과**를 비교한다
    - §1: 변경 전 상태
    - §3: 변경 후 상태
3. UPDATE의 영향 행 수가 **12행**인 것을 확인
4. 문제없으면 끝의 **`ROLLBACK;`을 `COMMIT;`으로 바꿔서 재실행**

## 안전장치

- LIKE 조건으로 **상태가 일치하는 job만 갱신**(이중 부여·오갱신 방지)
- BEGIN; … ROLLBACK;으로 **기본값은 롤백**. 확인하기 전까지 운영에 반영되지 않는다
- master data sync가 실행되면 jobs.json이 진실로 취급되어 상태가 되돌아갈 가능성이 있으므로 jobs.json 쪽도 별도 PR로 동기화한다

---

## §A 롤백 쿼리(`?stt=1` 제거)

`?stt=1`을 12 jobs에서 **삭제**한다.

```sql
BEGIN;

-- ===== 1. 변경 전 상태 확인 =====
SELECT
  c.code AS company_code,
  j.code AS job_code,
  j.interview_url
FROM jobs j
JOIN companies c ON c.id = j.company_id
WHERE j.code IN (
  'company28-c6afdb65-7061-493b-ac4b-f16f74055d34',
  'company29-bafb1dbd-63d2-47ad-aae4-e49f436a7a74',
  'company26-e986f85c-f318-4bb1-aac6-78540750d5c4',
  'company11-8ece475c-c9a7-4f8a-a213-e60c8fa06a3d',
  'company18-320d473e-7a4d-484c-af73-d0b7edbec6cb',
  'company9-5ec8f73a-5e9e-49b2-abff-2d68a94a2227',
  'company10-60c74b5d-8077-4a13-ab6e-e7e263d06696',
  'company10-5c75ba18-db77-44b8-ad3b-467d10fa6953',
  'company10-0c13c22f-b4bd-4137-a14a-af426a23842f',
  'company10-50da0c60-56f9-48f5-a526-b5cdcf7c7398',
  'company30-545c0eed-3fbe-429b-a429-e4568e40fb68',
  'company13-1fd9903b-3e4e-4e08-aabc-39e2eddc50f1'
)
ORDER BY c.code, j.code;

-- ===== 2. 일괄 UPDATE(끝의 ?stt=1 삭제) =====
UPDATE jobs
SET interview_url = REPLACE(interview_url, '?stt=1', '')
WHERE code IN (
  'company28-c6afdb65-7061-493b-ac4b-f16f74055d34',
  'company29-bafb1dbd-63d2-47ad-aae4-e49f436a7a74',
  'company26-e986f85c-f318-4bb1-aac6-78540750d5c4',
  'company11-8ece475c-c9a7-4f8a-a213-e60c8fa06a3d',
  'company18-320d473e-7a4d-484c-af73-d0b7edbec6cb',
  'company9-5ec8f73a-5e9e-49b2-abff-2d68a94a2227',
  'company10-60c74b5d-8077-4a13-ab6e-e7e263d06696',
  'company10-5c75ba18-db77-44b8-ad3b-467d10fa6953',
  'company10-0c13c22f-b4bd-4137-a14a-af426a23842f',
  'company10-50da0c60-56f9-48f5-a526-b5cdcf7c7398',
  'company30-545c0eed-3fbe-429b-a429-e4568e40fb68',
  'company13-1fd9903b-3e4e-4e08-aabc-39e2eddc50f1'
)
AND interview_url LIKE '%?stt=1';

-- ===== 3. 변경 후 상태 확인 =====
SELECT
  c.code AS company_code,
  j.code AS job_code,
  j.interview_url
FROM jobs j
JOIN companies c ON c.id = j.company_id
WHERE j.code IN (
  'company28-c6afdb65-7061-493b-ac4b-f16f74055d34',
  'company29-bafb1dbd-63d2-47ad-aae4-e49f436a7a74',
  'company26-e986f85c-f318-4bb1-aac6-78540750d5c4',
  'company11-8ece475c-c9a7-4f8a-a213-e60c8fa06a3d',
  'company18-320d473e-7a4d-484c-af73-d0b7edbec6cb',
  'company9-5ec8f73a-5e9e-49b2-abff-2d68a94a2227',
  'company10-60c74b5d-8077-4a13-ab6e-e7e263d06696',
  'company10-5c75ba18-db77-44b8-ad3b-467d10fa6953',
  'company10-0c13c22f-b4bd-4137-a14a-af426a23842f',
  'company10-50da0c60-56f9-48f5-a526-b5cdcf7c7398',
  'company30-545c0eed-3fbe-429b-a429-e4568e40fb68',
  'company13-1fd9903b-3e4e-4e08-aabc-39e2eddc50f1'
)
ORDER BY c.code, j.code;

-- ===== 4. 문제없으면 COMMIT으로 바꿔서 재실행 =====
ROLLBACK;
```

---

## §B 재부여 쿼리(수정 릴리스 후에 `?stt=1`을 다시 부여)

PR #4013 / #4014 릴리스 반영 후 12 jobs에 **`?stt=1`을 재부여**한다.

```sql
BEGIN;

-- ===== 1. 변경 전 상태 확인 =====
SELECT
  c.code AS company_code,
  j.code AS job_code,
  j.interview_url
FROM jobs j
JOIN companies c ON c.id = j.company_id
WHERE j.code IN (
  'company28-c6afdb65-7061-493b-ac4b-f16f74055d34',
  'company29-bafb1dbd-63d2-47ad-aae4-e49f436a7a74',
  'company26-e986f85c-f318-4bb1-aac6-78540750d5c4',
  'company11-8ece475c-c9a7-4f8a-a213-e60c8fa06a3d',
  'company18-320d473e-7a4d-484c-af73-d0b7edbec6cb',
  'company9-5ec8f73a-5e9e-49b2-abff-2d68a94a2227',
  'company10-60c74b5d-8077-4a13-ab6e-e7e263d06696',
  'company10-5c75ba18-db77-44b8-ad3b-467d10fa6953',
  'company10-0c13c22f-b4bd-4137-a14a-af426a23842f',
  'company10-50da0c60-56f9-48f5-a526-b5cdcf7c7398',
  'company30-545c0eed-3fbe-429b-a429-e4568e40fb68',
  'company13-1fd9903b-3e4e-4e08-aabc-39e2eddc50f1'
)
ORDER BY c.code, j.code;

-- ===== 2. 일괄 UPDATE(끝에 ?stt=1 부여. 이미 붙어 있는 경우는 대상 외) =====
UPDATE jobs
SET interview_url = interview_url || '?stt=1'
WHERE code IN (
  'company28-c6afdb65-7061-493b-ac4b-f16f74055d34',
  'company29-bafb1dbd-63d2-47ad-aae4-e49f436a7a74',
  'company26-e986f85c-f318-4bb1-aac6-78540750d5c4',
  'company11-8ece475c-c9a7-4f8a-a213-e60c8fa06a3d',
  'company18-320d473e-7a4d-484c-af73-d0b7edbec6cb',
  'company9-5ec8f73a-5e9e-49b2-abff-2d68a94a2227',
  'company10-60c74b5d-8077-4a13-ab6e-e7e263d06696',
  'company10-5c75ba18-db77-44b8-ad3b-467d10fa6953',
  'company10-0c13c22f-b4bd-4137-a14a-af426a23842f',
  'company10-50da0c60-56f9-48f5-a526-b5cdcf7c7398',
  'company30-545c0eed-3fbe-429b-a429-e4568e40fb68',
  'company13-1fd9903b-3e4e-4e08-aabc-39e2eddc50f1'
)
AND interview_url NOT LIKE '%stt=%'
AND interview_url <> '';

-- ===== 3. 변경 후 상태 확인 =====
SELECT
  c.code AS company_code,
  j.code AS job_code,
  j.interview_url
FROM jobs j
JOIN companies c ON c.id = j.company_id
WHERE j.code IN (
  'company28-c6afdb65-7061-493b-ac4b-f16f74055d34',
  'company29-bafb1dbd-63d2-47ad-aae4-e49f436a7a74',
  'company26-e986f85c-f318-4bb1-aac6-78540750d5c4',
  'company11-8ece475c-c9a7-4f8a-a213-e60c8fa06a3d',
  'company18-320d473e-7a4d-484c-af73-d0b7edbec6cb',
  'company9-5ec8f73a-5e9e-49b2-abff-2d68a94a2227',
  'company10-60c74b5d-8077-4a13-ab6e-e7e263d06696',
  'company10-5c75ba18-db77-44b8-ad3b-467d10fa6953',
  'company10-0c13c22f-b4bd-4137-a14a-af426a23842f',
  'company10-50da0c60-56f9-48f5-a526-b5cdcf7c7398',
  'company30-545c0eed-3fbe-429b-a429-e4568e40fb68',
  'company13-1fd9903b-3e4e-4e08-aabc-39e2eddc50f1'
)
ORDER BY c.code, j.code;

-- ===== 4. 문제없으면 COMMIT으로 바꿔서 재실행 =====
ROLLBACK;
```

### §B의 안전장치

- `AND interview_url NOT LIKE '%stt=%'`로 **이미 `stt=`가 포함된 URL은 대상 외**(이중 부여 방지)
- `AND interview_url <> ''`로 **빈 문자열도 대상 외**
- 대상 12 jobs는 모두 `?`를 포함하지 않는 단순 경로이므로 끝에 `?stt=1`을 연결하면 올바른 URL이 된다

---

## 참고

- PR #3833: `docs/vtt-error-stt1-rollout-plan` — 전사 공통 stt=1 전환 계획
- PR #4013: WebSocket 접속 대상을 frontend 도메인 경유로 변경(v2/stt)
- PR #4014: 위 변경을 mobile / v1 / v2 전 hook에 전개(**2026-05-18 12:01 JST 반영 완료**)
- `docs/work/bug/2026/20260514-company18-vtt-error-investigation.md` — company18 단독의 vtt-error 조사
