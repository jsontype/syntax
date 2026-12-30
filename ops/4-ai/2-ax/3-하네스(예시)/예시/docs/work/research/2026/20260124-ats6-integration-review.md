# ATS6 ATS 연동 확인 가이드 - 사내 확인용

## 개요

ATS6 ATS와 app0 AI 면접의 사전 등록 방식 연동 문서의 사내 확인용 파일이다.

**설계 문서**: `docs/work/plan/2026/20260124-ats6-pre-registration-design.md`
**구현 PR**: https://github.com/company1/app1-frontend/pull/2711

## 작성한 문서

| 파일 | 설명 |
|---------|------|
| `docs/ats/ats6/integration-check-guide.md` | 연동 확인 가이드 본체(사전 등록 방식) |
| `docs/ats/ats6/ats6-test.html` | 브라우저용 테스트 도구(레거시 POST 형식) |

---

## 운영 환경 확인 체크리스트

### 테스트 정보

| 항목 | 값 |
|------|-----|
| API URL | `https://developers.entry-interview.app0.example` |
| Frontend URL | `https://app.entry-interview.app0.example` |
| company_code | `company12` |
| job_code | `company12-b521bfba-a8ce-4b0d-a1d5-03931c31232d` |
| 테스트용 client_entry_id | `company1-ats6-test-001` |

### Step 1: 인증 API 확인

- [x] CLIENT_ID / CLIENT_SECRET 발급
  - app0 환경: 「기업 정보 편집 > 시스템 연동 > API·시스템 연동 > API 인증 정보 발급」
- [x] 인증 API(`/api/v1/oauth/authorizations`)로 토큰 발급

**실행 명령어:**
```bash
CLIENT_ID="xxxxxxxx"
CLIENT_SECRET="xxxxxxxx"
curl -s -X GET "https://developers.entry-interview.app0.example/api/v1/oauth/authorizations?client_id=${CLIENT_ID}&client_secret=${CLIENT_SECRET}" | jq
```

**기대 응답:**
```json
{
  "access_token": "token=xxxxxxxxx",
  "token_type": "Bearer",
  "expires_in": 3600
}
```

### Step 2: 후보자 사전 등록 API

- [x] POST `/api/v1/oauth/job_candidates`로 후보자를 사전 등록
  - 요청 본문:
    - `client_entry_id`: `test-ats6-applicant-001`
    - `job_code`: `company12-b521bfba-a8ce-4b0d-a1d5-03931c31232d`
    - `email`: `test@example.com`
    - `name`: `테스트 타로`
  - 응답:
    - `interview_url`: `https://app.entry-interview.app0.example/ats6?code=Z6TUGrjSqvzGhXkVfS6SY9X8tZCuKPl7`
- [ ] DB 확인: `temporary_ats_sessions`에 레코드 생성
  - `compound_id` = `company1-ats6-test-001`
  - `ats_integration` = `ats6`
  - `company_code` = `company12`
  - `job_code` = `company12-b521bfba-a8ce-4b0d-a1d5-03931c31232d`
  - `registration_type` = `pre_registered`
  - `registration_code` = 생성된 코드(예: `abc123xyz`)
  - `status` = `issued`
  - `email` = `test@example.com`
  - `name` = `테스트 타로`

**실행 명령어:**
```bash
ACCESS_TOKEN="Step1에서 발급받은 access_token을 여기에 설정"
curl -X POST "https://developers.entry-interview.app0.example/api/v1/oauth/job_candidates" \
  -H "Authorization: Bearer ${ACCESS_TOKEN}" \
  -H "Content-Type: application/json" \
  -d '{
    "client_entry_id": "company1-ats6-test-001",
    "job_code": "company12-b521bfba-a8ce-4b0d-a1d5-03931c31232d",
    "email": "test@example.com",
    "name": "테스트 타로"
  }' | jq
```

**기대 응답:**
```json
{
  "interview_url": "https://app.entry-interview.app0.example/ats6?code=xxxxxxxxx",
  "expires_at": "2027-01-24T00:00:00Z"
}
```

**DB 확인 SQL:**
```sql
SELECT
  id, compound_id, ats_integration, company_code, job_code,
  registration_type, registration_code, email, name, status, created_at, expires_at
FROM temporary_ats_sessions
WHERE compound_id = 'company1-ats6-test-001'
  AND registration_type = 'pre_registered'
ORDER BY created_at DESC
LIMIT 5;
```

### Step 3: 후보자의 면접 URL 접속

- [x] `interview_url`(ats6-test.html에서 POST 전송)에 브라우저로 접속
- [x] 303 리다이렉트로 홈 화면으로 이동
  - 도착 URL: `https://app.entry-interview.app0.example/?company_code=company12&job_code=company12-b521bfba-a8ce-4b0d-a1d5-03931c31232d`
- [x] DB 확인: `temporary_ats_sessions`의 상태 갱신
  - `status` = `accessed` ✅
  - `consumed_at` = `2026-01-27T23:33:25.407Z` ✅
  - **주의**: 레코드는 삭제되지 않고 상태로 관리됨

**기대 결과:** `status = 'accessed'`, `consumed_at`에 일시가 설정됨

**확인 절차:**
1. Step 2에서 받은 `interview_url`을 브라우저로 연다
2. 리다이렉트 대상 URL: `https://app.entry-interview.app0.example/?company_code=company12&job_code=company12-b521bfba-a8ce-4b0d-a1d5-03931c31232d`

**DB 확인 SQL:**
```sql
SELECT id, compound_id, registration_code, status, consumed_at, created_at
FROM temporary_ats_sessions
WHERE compound_id = 'company1-ats6-test-001'
  AND registration_type = 'pre_registered';
```

**기대 결과:** `status = 'accessed'`, `consumed_at`에 일시가 설정됨

### Step 4: 로그인

- [x] Google 로그인 실행
- [x] 홈 화면으로 이동
- [x] DB 확인: `temporary_ats_sessions`에서 레코드가 삭제됨(0건 확인 완료)
- [x] DB 확인: `job_applicants`에 레코드 생성(id=383, applicant_id=company1-ats6-test-001)
  - `applicant_id` = `company1-ats6-test-001`
  - `job_id` = (채용 공고의 ID)
  - `user_id` = (로그인 사용자의 ID)

**DB 확인 SQL (temporary_ats_sessions - 삭제 확인):**
```sql
SELECT id, compound_id, status, consumed_at
FROM temporary_ats_sessions
WHERE compound_id = 'company1-ats6-test-001';
```

**기대 결과:** 레코드가 존재하지 않음(삭제 완료)

**DB 확인 SQL (job_applicants - 생성 확인):**
```sql
SELECT id, user_id, job_id, applicant_id, created_at
FROM job_applicants
WHERE applicant_id = 'company1-ats6-test-001'
ORDER BY created_at DESC
LIMIT 5;
```

**기대 결과:** `applicant_id = 'company1-ats6-test-001'`인 레코드가 존재

### Step 5: 면접 완료 후 API 확인

- [x] 면접을 시작
- [x] 면접을 완료
- [x] 리포트를 제출
- [x] 지원자 API로 정보 조회 확인
  - `report_submission_state`: `submitted`
  - `company_report_url`: `https://app.entry-interview.app0.example/company-report/df5c5295-2e95-4913-aa55-811d551b9b07`
  - `client_entry_id` = `company1-ats6-test-001`
  - `company_code` = `company12`
  - `job_code` = `company12-b521bfba-a8ce-4b0d-a1d5-03931c31232d`
  - `name` = `테스트 타로`
  - `email` = `test@example.com`
  - `report_submission_state` = `submitted`
  - `company_report_url` = `https://company.entry-interview.app0.example/company-report/{session_id}`

**DB 확인 SQL (interview_sessions):**
```sql
SELECT id, user_id, ats_id, ats_integration, job_id, is_finished, created_at
FROM interview_sessions
WHERE ats_id = 'company1-ats6-test-001'
ORDER BY created_at DESC
LIMIT 5;
```

**기대 결과:** `ats_id = 'company1-ats6-test-001'`, `ats_integration = 'ats6'`

**지원자 정보 조회 명령어:**
```bash
ACCESS_TOKEN="Step1에서 발급받은 access_token을 여기에 설정"
CLIENT_ENTRY_ID="company1-ats6-test-001"
curl -s -H "Authorization: Bearer ${ACCESS_TOKEN}" \
     -X GET "https://developers.entry-interview.app0.example/api/v1/oauth/job_candidates/${CLIENT_ENTRY_ID}" | jq
```

**기대 응답:**
```json
{
  "client_entry_id": "company1-ats6-test-001",
  "company_code": "company12",
  "job_code": "company12-b521bfba-a8ce-4b0d-a1d5-03931c31232d",
  "name": "테스트 타로",
  "email": "test@example.com",
  "report_submission_state": "submitted",
  "company_report_url": "https://company.entry-interview.app0.example/company-report/{session_id}"
}
```

### 확인 결과

**운영 환경의 ATS6 ATS 연동 확인: ✅ 완료(2026-01-28)**

---

## 개발 환경 확인 체크리스트

### 테스트 정보

| 항목 | 개발 환경 | 운영 환경 |
|------|---------|---------|
| API URL | `https://developers.development.app2.app0-dev.example` | `https://developers.entry-interview.app0.example` |
| Frontend URL | `https://app.development.app2.app0-dev.example` | `https://app.entry-interview.app0.example` |
| company_code | `company12` | `company12` |
| job_code | `company12` | `company12-b521bfba-a8ce-4b0d-a1d5-03931c31232d` |
| 테스트용 client_entry_id | `company1-ats6-test-dev-001` | `company1-ats6-test-001` |

### Step 1: 인증 API 확인

- [x] CLIENT_ID / CLIENT_SECRET 발급
- [x] 인증 API(`/api/v1/oauth/authorizations`)로 토큰 발급

**실행 명령어:**
```bash
CLIENT_ID="xxxxxxxx"
CLIENT_SECRET="xxxxxxxx"
curl -s -X GET "https://developers.development.app2.app0-dev.example/api/v1/oauth/authorizations?client_id=${CLIENT_ID}&client_secret=${CLIENT_SECRET}" | jq
```

**기대 응답:**
```json
{
  "access_token": "token=xxxxxxxxx",
  "token_type": "Bearer",
  "expires_in": 3600
}
```

### Step 2: 후보자 사전 등록 API

- [x] POST `/api/v1/oauth/job_candidates`로 후보자를 사전 등록
  - 요청 본문:
    - `client_entry_id`: `company1-ats6-test-dev-001`
    - `job_code`: `company12`
    - `email`: `test-dev@example.com`
    - `name`: `개발 테스트 타로`
  - 응답: `interview_url`, `expires_at`
  - **주의**: interview_url이 운영 URL(`https://app.entry-interview.app0.example/...`)로 반환됨(백엔드 설정 확인 필요)
- [ ] DB 확인: `temporary_ats_sessions`에 레코드 생성
  - `registration_type` = `pre_registered`
  - `registration_code`가 생성됨

**실행 명령어:**
```bash
ACCESS_TOKEN="Step1에서 발급받은 access_token을 여기에 설정"
curl -X POST "https://developers.development.app2.app0-dev.example/api/v1/oauth/job_candidates" \
  -H "Authorization: Bearer ${ACCESS_TOKEN}" \
  -H "Content-Type: application/json" \
  -d '{
    "client_entry_id": "company1-ats6-test-dev-001",
    "job_code": "company12",
    "email": "test-dev@example.com",
    "name": "개발 테스트 타로"
  }' | jq
```

**기대 응답:**
```json
{
  "interview_url": "https://app.development.app2.app0-dev.example/ats6?code=xxxxxxxxx",
  "expires_at": "2027-01-24T00:00:00Z"
}
```

**DB 확인 SQL:**
```sql
SELECT
  id, compound_id, ats_integration, company_code, job_code,
  registration_type, registration_code, email, name, status, created_at, expires_at
FROM temporary_ats_sessions
WHERE compound_id = 'company1-ats6-test-dev-001'
  AND registration_type = 'pre_registered'
ORDER BY created_at DESC
LIMIT 5;
```

### Step 3: 후보자의 면접 URL 접속

- [x] `interview_url`에 브라우저로 접속(ats6-test.html에서 POST 전송)
- [x] 303 리다이렉트로 홈 화면으로 이동
- [x] DB 확인: `temporary_ats_sessions`의 상태가 `accessed`로 갱신

**확인 절차:**
1. Step 2에서 받은 `interview_url`을 브라우저로 연다
2. 리다이렉트 대상 URL: `https://app.development.app2.app0-dev.example/?company_code=company12&job_code=company12`

**DB 확인 SQL:**
```sql
SELECT id, compound_id, registration_code, status, consumed_at, created_at
FROM temporary_ats_sessions
WHERE compound_id = 'company1-ats6-test-dev-001'
  AND registration_type = 'pre_registered';
```

**기대 결과:** `status = 'accessed'`, `consumed_at`에 일시가 설정됨

### Step 4: 로그인

- [x] Google 로그인 실행
- [x] 홈 화면으로 이동
- [x] DB 확인: `temporary_ats_sessions`에서 레코드 삭제(0건 확인 완료)
- [x] DB 확인: `job_applicants`에 레코드 생성(id=477, applicant_id=company1-ats6-test-dev-001)

**DB 확인 SQL (temporary_ats_sessions - 삭제 확인):**
```sql
SELECT id, compound_id, status, consumed_at
FROM temporary_ats_sessions
WHERE compound_id = 'company1-ats6-test-dev-001';
```

**기대 결과:** 레코드가 존재하지 않음(삭제 완료)

**DB 확인 SQL (job_applicants - 생성 확인):**
```sql
SELECT id, user_id, job_id, applicant_id, created_at
FROM job_applicants
WHERE applicant_id = 'company1-ats6-test-dev-001'
ORDER BY created_at DESC
LIMIT 5;
```

**기대 결과:** `applicant_id = 'company1-ats6-test-dev-001'`인 레코드가 존재

### Step 5: 면접 완료 후 API 확인

- [x] 면접을 시작
- [x] DB 확인: `interview_sessions`에 `ats_id`가 저장됨(ats_id=company1-ats6-test-dev-001, ats_integration=ats6)
- [x] 면접을 완료
- [x] 리포트 제출
- [x] 지원자 API로 정보 조회 확인
  - `report_submission_state`: `submitted`
  - `company_report_url`: `https://app.entry-interview.app0.example/company-report/40d314e5-39a6-4c77-acc5-0282160b5227`
  - **주의**: company_report_url이 운영 도메인을 반환함(백엔드 설정 확인 필요)

**DB 확인 SQL (interview_sessions):**
```sql
SELECT id, user_id, ats_id, ats_integration, job_id, is_finished, created_at
FROM interview_sessions
WHERE ats_id = 'company1-ats6-test-dev-001'
ORDER BY created_at DESC
LIMIT 5;
```

**기대 결과:** `ats_id = 'company1-ats6-test-dev-001'`, `ats_integration = 'ats6'`

**지원자 정보 조회 명령어:**
```bash
ACCESS_TOKEN="Step1에서 발급받은 access_token을 여기에 설정"
CLIENT_ENTRY_ID="company1-ats6-test-dev-001"
curl -s -H "Authorization: Bearer ${ACCESS_TOKEN}" \
     -X GET "https://developers.development.app2.app0-dev.example/api/v1/oauth/job_candidates/${CLIENT_ENTRY_ID}" | jq
```

**기대 응답:**
```json
{
  "client_entry_id": "company1-ats6-test-dev-001",
  "company_code": "company12",
  "job_code": "company12",
  "name": "개발 테스트 타로",
  "email": "test-dev@example.com",
  "report_submission_state": "submitted",
  "company_report_url": "https://company.development.app2.app0-dev.example/company-report/{session_id}"
}
```

### 확인 결과

**개발 환경의 ATS6 ATS 연동 확인: ✅ 완료(2026-01-27)**

**주의 사항:**
- `interview_url`과 `company_report_url`이 운영 도메인을 반환함(백엔드 설정 확인 필요)

---

## 데이터 흐름

```
[Step 1: 사전 등록]
ATS6 → POST /api/v1/oauth/job_candidates
     body: { client_entry_id, job_code, email, name }
           ↓
     TemporaryAtsSession 생성(registration_type='pre_registered')
     registration_code 생성
           ↓
     interview_url 반환: https://app.entry-interview.app0.example/ats6?code=abc123

[Step 2: 후보자 접속]
후보자 → GET /ats6?code=abc123
           ↓
     TemporaryAtsSession 검색(registration_code로)
     유효 기간 확인
     채용 공고의 이용 기간 확인
           ↓
     상태 갱신(status='accessed', consumed_at 설정)
     Cookie 설정
           ↓
     홈 화면으로 리다이렉트
           ↓
     로그인 (NextAuth)
           ↓
     TemporaryAtsSession에서 조회 → JWT 토큰에 atsId 설정 → 레코드 삭제
           ↓
     면접 시작 (Backend API)
           ↓
     interview_sessions 테이블에 ats_id로 저장
           ↓
     job_applicants 테이블에 applicant_id로 저장
```

---

## DB 확인 절차

### 확인 시점별 체크 항목

| 시점 | 확인 테이블 | 확인 내용 |
|-----------|-------------|---------|
| 사전 등록 직후 | `temporary_ats_sessions` | 레코드가 생성됨(`registration_type='pre_registered'`) |
| URL 접속 직후(로그인 전) | `temporary_ats_sessions` | `status='accessed'`, `consumed_at` 설정 |
| 로그인 후 | `temporary_ats_sessions` | 레코드가 **삭제됨**(소비 완료) |
| 로그인 후 | `job_applicants` | `applicant_id`에 client_entry_id가 저장됨 |
| 면접 시작 후 | `interview_sessions` | `ats_id`에 client_entry_id가 저장됨 |

### Step 2 확인: 사전 등록 직후

```sql
-- temporary_ats_sessions 테이블 확인
SELECT
  id,
  compound_id,
  ats_integration,
  company_code,
  job_code,
  registration_type,
  registration_code,
  email,
  name,
  status,
  created_at,
  expires_at
FROM temporary_ats_sessions
WHERE compound_id = 'company1-ats6-test-001'
  AND registration_type = 'pre_registered'
ORDER BY created_at DESC
LIMIT 5;
```

**기대 결과:**
| 컬럼 | 기대값 |
|--------|--------|
| `compound_id` | `company1-ats6-test-001` |
| `ats_integration` | `ats6` |
| `company_code` | `company12` |
| `job_code` | `company12-b521bfba-a8ce-4b0d-a1d5-03931c31232d` |
| `registration_type` | `pre_registered` |
| `registration_code` | 랜덤 코드(예: `abc123xyz`) |
| `email` | `test@example.com` |
| `name` | `테스트 타로` |
| `status` | `issued` |

### Step 3 확인: URL 접속 직후(로그인 전)

```sql
-- 상태가 'accessed'로 갱신되었는지 확인
SELECT
  id,
  compound_id,
  registration_code,
  status,
  consumed_at,
  created_at
FROM temporary_ats_sessions
WHERE compound_id = 'company1-ats6-test-001'
  AND registration_type = 'pre_registered';
```

**기대 결과:**
| 컬럼 | 기대값 |
|--------|--------|
| `status` | `accessed` |
| `consumed_at` | 접속 일시 |

### Step 4 확인: 로그인 후

```sql
-- 로그인 후에는 임시 세션이 삭제되었는지 확인
SELECT
  id,
  compound_id,
  status,
  consumed_at
FROM temporary_ats_sessions
WHERE compound_id = 'company1-ats6-test-001';
```

**기대 결과:** 레코드가 존재하지 않음(삭제 완료)

```sql
-- job_applicants 테이블 확인
SELECT
  id,
  user_id,
  job_id,
  applicant_id,
  created_at
FROM job_applicants
WHERE applicant_id = 'company1-ats6-test-001'
ORDER BY created_at DESC
LIMIT 5;
```

**기대 결과:**
| 컬럼 | 기대값 |
|--------|--------|
| `applicant_id` | `company1-ats6-test-001` |

### 면접 시작 후 확인

```sql
-- interview_sessions 테이블 확인
SELECT
  id,
  user_id,
  ats_id,
  ats_integration,
  job_id,
  is_finished,
  created_at
FROM interview_sessions
WHERE ats_id = 'company1-ats6-test-001'
ORDER BY created_at DESC
LIMIT 5;
```

**기대 결과:**
| 컬럼 | 기대값 |
|--------|--------|
| `ats_id` | `company1-ats6-test-001` |
| `ats_integration` | `ats6` |

---

## 사내 확인 사항

### 확인이 필요한 항목

- [ ] **테스트용 파라미터의 타당성**
  - `company12` / `company12-b521bfba-a8ce-4b0d-a1d5-03931c31232d`로 괜찮은지
  - 실제로 테스트할 수 있는 환경인지

- [ ] **문서 내용**
  - 고객사 전달용으로 적절한지
  - 추가·삭제해야 할 정보는 없는지
  - 기술적 정확성 확인

- [ ] **인증 정보 취급**
  - `client_id` / `client_secret` 발급 방법을 ATS6 측에 별도로 안내할지
  - 발급 절차를 추가해야 하는지

- [ ] **공개 모집 방식과의 호환성**
  - 기존 공개 모집 방식(POST /ats6)을 폐지할지, 병용할지
  - 문서에 명시해야 하는지

- [ ] **백엔드 API 구현 상황**
  - app1 측 구현(PR #525)이 운영 환경에 배포되었는지
  - POST `/api/v1/oauth/job_candidates` API가 정상 동작하는지

---

## 동작 확인용 명령어

### Step 1: 인증 API로 액세스 토큰 발급

```bash
CLIENT_ID="xxxxxxxx"
CLIENT_SECRET="xxxxxxxx"
curl -s -X GET "https://developers.entry-interview.app0.example/api/v1/oauth/authorizations?client_id=${CLIENT_ID}&client_secret=${CLIENT_SECRET}"
```

### Step 2: 후보자 사전 등록

```bash
ACCESS_TOKEN="token=xxxxxxxx"
curl -X POST "https://developers.entry-interview.app0.example/api/v1/oauth/job_candidates" \
  -H "Authorization: Bearer ${ACCESS_TOKEN}" \
  -H "Content-Type: application/json" \
  -d '{
    "client_entry_id": "company1-ats6-test-001",
    "job_code": "company12-b521bfba-a8ce-4b0d-a1d5-03931c31232d",
    "email": "test@example.com",
    "name": "테스트 타로"
  }'
```

### Step 3: 후보자의 면접 URL 접속

```bash
# 응답에서 interview_url을 가져와 브라우저로 연다
# 예: https://app.entry-interview.app0.example/ats6?code=abc123xyz
```

### Step 5: 지원자 정보 조회

```bash
ACCESS_TOKEN="token=xxxxxxxx"
CLIENT_ENTRY_ID="company1-ats6-test-001"
curl -s -H "Authorization: Bearer ${ACCESS_TOKEN}" \
     -X GET "https://developers.entry-interview.app0.example/api/v1/oauth/job_candidates/${CLIENT_ENTRY_ID}" | jq
```

---

## 공개 모집 방식과의 비교

| 항목 | 공개 모집 방식(기존) | 사전 등록 방식(신규) |
|------|-----------------|---------------------|
| 등록 타입 | `registration_type = "open"` | `registration_type = "pre_registered"` |
| 시작 | POST /ats6 | POST /job_candidates API |
| 접속 | POST /ats6 → 리다이렉트 | GET /ats6?code=xxx |
| 사전 등록 | 불필요 | 필요(API로 사전 등록) |
| 유효 기간 | 1개월 후 | 1년 후(또는 채용 종료일) |
| 세션 삭제 | 로그인 후 삭제 | 접속 시 상태 갱신, 로그인 후 삭제 |
| 접근 제어 | 누구나 접근 가능 | 사전 등록된 후보자만 |

---

## 다음 액션

- [ ] 사내 리뷰 완료
- [ ] 개발 환경에서 동작 확인
- [ ] 운영 환경에서 동작 확인
- [ ] ATS6 측에 문서 송부

---

## 변경 이력

| 날짜 | 내용 |
|------|------|
| 2026-01-24 | 초판 작성 |
