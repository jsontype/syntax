# ats2 ATS 연동 확인 가이드 - 사내 확인용

## 개요

ats2 ATS와 app0 AI 면접 연동 문서의 사내 확인용 파일이다.

**PR**: https://github.com/company1/app1-frontend/pull/2602

## 작성한 문서

| 파일 | 설명 |
|---------|------|
| `docs/ats/ats2/integration-check-guide.md` | 연동 확인 가이드 본체 |
| `docs/ats/ats2/ats2-test.html` | 브라우저용 테스트 도구 |
| `docs/ats/ats2/README.md` | 디렉터리 설명 |

---

## 운영 환경 확인 체크리스트

### 테스트 정보

| 항목 | 값 |
|------|-----|
| URL | `https://app.entry-interview.app0.example` |
| company_code | `company4` |
| job_code | `company4-fd1238d8-addf-4346-a17f-482beedf4eff` |
| 테스트용 compound_id | `company1-test-applicant-002` |

### Step 1-2: POST → 리다이렉트

- [x] HTML 테스트 도구에서 POST 전송 ✅ 2026-01-20
- [x] 303 리다이렉트로 홈 화면으로 이동 ✅
  - 도착 URL: `https://app.entry-interview.app0.example/?company_code=company4&job_code=company4-fd1238d8-addf-4346-a17f-482beedf4eff`
- [x] DB 확인: `temporary_ats_sessions`에 레코드 생성 ✅
  - [x] `compound_id` = `company1-test-applicant-002`
  - [x] `ats_integration` = `ats2`
  - [x] `company_code` = `company4`
  - [x] `job_code` = `company4-fd1238d8-addf-4346-a17f-482beedf4eff`
  - [x] `status` = `issued`
  - DB 레코드 ID: `9eb299c5-db31-418f-aed8-30a5cd33b8d6`

### Step 3: 로그인

- [x] Google 로그인 실행 ✅ 2026-01-20
- [x] 홈 화면으로 이동 ✅
- [x] DB 확인: `temporary_ats_sessions`에서 레코드가 삭제됨 ✅
- [x] DB 확인: `job_applicants`에 `applicant_id` = `company1-test-applicant-002`인 레코드가 생성됨 ✅(이번 수정이 동작)
  - `id` = `316`
  - `user_id` = `a8239b2f-3b82-4bb8-a950-bcdbe943bb78`
  - `job_id` = `9fbb7d40-b14b-4470-a6d2-4a4ebcf46bf7`
  - `applicant_id` = `company1-test-applicant-002`

### Step 4-5: 면접 완료 후 API 확인

- [x] 면접을 시작 ✅ 2026-01-21
- [x] DB 확인: `interview_sessions`에 `ats_id`가 저장됨 ✅
  - `id` = `ed0a51f1-bb10-4495-a2a0-0899e86b0937`
  - `ats_id` = `company1-test-applicant-002`
  - `ats_integration` = `ats2`
  - `is_finished` = `false`
- [x] 면접을 완료 ✅ 2026-01-21
- [x] 인증 API(`/api/v1/oauth/authorizations`)로 토큰 발급 ✅
- [x] 지원자 API(`/api/v1/oauth/job_candidates/{id}`)로 정보 조회 ✅
  - `client_entry_id` = `company1-test-applicant-002`
  - `company_code` = `company4`
  - `job_code` = `company4-fd1238d8-addf-4346-a17f-482beedf4eff`
  - `name` = `지원자 A`
  - `report_submission_state` = `planned` → `submitted`
  - `company_report_url` = `https://company.entry-interview.app0.example/company-report/ed0a51f1-bb10-4495-a2a0-0899e86b0937`

### 확인 결과

**운영 환경의 ats2 ATS 연동 확인 완료 ✅**

PR #2614의 수정(로그인 시 `job_applicants` 레코드를 생성)으로
지원자 관리 API에서 지원자 정보를 정상적으로 가져올 수 있음을 확인.

리포트 제출 후(`report_submission_state = submitted`)에 `company_report_url`이 정상 반환되는 것도 확인.

---

## 개발 환경 확인 체크리스트(완료)

### 테스트 정보

| 항목 | 개발 환경 | 운영 환경 |
|------|---------|---------|
| URL | `https://app.development.app2.app0-dev.example` | `https://app.entry-interview.app0.example` |
| company_code | `company4` | `company4` |
| job_code | `company4` | `company4-fd1238d8-addf-4346-a17f-482beedf4eff` |
| 테스트용 client_entry_id | `company1-test-applicant-001` | `company1-test-applicant-001` |

### Step 1-2: POST → 리다이렉트

- [x] HTML 테스트 도구에서 POST 전송 ✅ 2026-01-19 16:17
- [x] 303 리다이렉트로 홈 화면으로 이동 ✅
  - 도착 URL: `https://app.development.app2.app0-dev.example/?company_code=company4&job_code=company4`
- [x] DB 확인: `temporary_ats_sessions`에 레코드 생성 ✅
  - [x] `compound_id` = `company1-test-applicant-001`
  - [x] `ats_integration` = `ats2`
  - [x] `status` = `issued`
  - DB 레코드 ID: `a64db381-7327-46e3-a4a5-11af850f749c`

### Step 3: 로그인

- [x] Google 로그인 실행 ✅ 2026-01-19 16:20
- [x] 홈 화면으로 이동 ✅
- [x] DB 확인: `temporary_ats_sessions`에서 레코드가 삭제됨 ✅

### Step 4-5: 면접 완료 후 API 확인

- [x] 면접을 시작 ✅ 2026-01-19 16:20
- [x] DB 확인: `interview_sessions`에 `ats_id`가 저장됨 ✅
  - [x] `ats_id` = `company1-test-applicant-001`
  - [x] `ats_integration` = `ats2`
  - session_id: `891c9877-1f8a-4c91-a803-0a25c18ecc24`
- [x] 면접을 완료 ✅ 2026-01-19 16:25
- [x] 인증 API(`/api/v1/oauth/authorizations`)로 토큰 발급 ✅
- [ ] 지원자 API(`/api/v1/oauth/job_candidates/{id}`)로 정보 조회
  - 에러: `Job candidate not found`
  - 원인: `is_finished=false`, `report_submission_state=planned`
  - API는 리포트가 제출된(`submitted`) 지원자만 반환할 가능성 있음

### 디버깅용 쿼리

```sql
SELECT
  i.id,
  i.ats_id,
  i.ats_integration,
  i.is_finished,
  r.id as interview_report_id,
  r.report_submission_state
FROM interview_sessions i
LEFT JOIN interview_reports r ON r.session_id = i.id
WHERE i.ats_id = 'company1-test-applicant-001';
```

### API 확인 명령어

```bash
# 변수 설정
CLIENT_ID="xxxxxxxx"
CLIENT_SECRET="xxxxxxxx"
CLIENT_ENTRY_ID="company1-test-applicant-001"
API_BASE="https://developers.development.app2.app0-dev.example"

# 액세스 토큰 발급
curl -s -X GET "${API_BASE}/api/v1/oauth/authorizations?client_id=${CLIENT_ID}&client_secret=${CLIENT_SECRET}"

# 토큰 설정 후
ACCESS_TOKEN="발급받은 토큰"

# 지원자 정보 조회
curl -s -H "Authorization: Bearer ${ACCESS_TOKEN}" \
     -X GET "${API_BASE}/api/v1/oauth/job_candidates/${CLIENT_ENTRY_ID}" | jq
```

---

## 데이터 흐름

```
POST /ats2 (client_entry_id)
    ↓
temporary_ats_sessions 테이블에 저장
    ↓
리다이렉트 → 홈 화면
    ↓
로그인 (NextAuth)
    ↓
temporary_ats_sessions에서 조회 → JWT 토큰에 atsId 설정 → 레코드 삭제
    ↓
면접 시작 (Backend API)
    ↓
interview_sessions 테이블에 ats_id로 저장
```

---

## DB 확인 절차

### 확인 시점별 체크 항목

| 시점 | 확인 테이블 | 확인 내용 |
|-----------|-------------|---------|
| POST 직후(로그인 전) | `temporary_ats_sessions` | 레코드가 생성됨 |
| 로그인 후 | `temporary_ats_sessions` | 레코드가 **삭제됨**(소비 완료) |
| 면접 시작 후 | `interview_sessions` | `ats_id`에 client_entry_id가 저장됨 |

### Step 1-2 확인: POST 직후(로그인 전)

```sql
-- temporary_ats_sessions 테이블 확인
SELECT
  id,
  compound_id,
  ats_integration,
  company_code,
  job_code,
  status,
  created_at,
  expires_at
FROM temporary_ats_sessions
WHERE compound_id = 'company1-test-applicant-001'
ORDER BY created_at DESC
LIMIT 5;
```

**기대 결과:**
| 컬럼 | 기대값 |
|--------|--------|
| `compound_id` | `company1-test-applicant-001` |
| `ats_integration` | `ats2` |
| `company_code` | `company4` |
| `job_code` | `company4-fd1238d8-addf-4346-a17f-482beedf4eff` |
| `status` | `issued` |

### Step 3 확인: 로그인 후

```sql
-- 로그인 후에는 임시 세션이 삭제되었는지 확인
SELECT
  id,
  compound_id,
  status,
  consumed_at
FROM temporary_ats_sessions
WHERE compound_id = 'company1-test-applicant-001';
```

**기대 결과:** 레코드가 존재하지 않음(삭제 완료)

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
WHERE ats_id = 'company1-test-applicant-001'
ORDER BY created_at DESC
LIMIT 5;
```

**기대 결과:**
| 컬럼 | 기대값 |
|--------|--------|
| `ats_id` | `company1-test-applicant-001` |
| `ats_integration` | `ats2` |

---

## 사내 확인 사항

### 확인이 필요한 항목

- [ ] **테스트용 파라미터의 타당성**
  - `company4` / `company4-fd1238d8-addf-4346-a17f-482beedf4eff`로 괜찮은지
  - 실제로 테스트할 수 있는 환경인지

- [ ] **문서 내용**
  - 고객사 전달용으로 적절한지
  - 추가·삭제해야 할 정보는 없는지
  - 기술적 정확성 확인

- [ ] **인증 정보 취급**
  - `client_id` / `client_secret` 발급 방법을 ats2 측에 별도로 안내할지
  - 발급 절차를 추가해야 하는지

- [ ] **HTML 테스트 도구**
  - 고객사에 제공할지(개발자용 도구로 유용)
  - 제공하는 경우 가이드에 링크 추가 필요

---

## 동작 확인용 명령어

### Step 1: 엔트리 포인트로 POST 요청

```bash
curl -X POST "https://app.entry-interview.app0.example/ats2?company_code=company4&job_code=company4-fd1238d8-addf-4346-a17f-482beedf4eff" \
  -H "Content-Type: application/x-www-form-urlencoded" \
  -d "client_entry_id=company1-test-applicant-001" \
  -v -L
```

### Step 4: 인증 API로 액세스 토큰 발급

```bash
curl -X GET "https://developers.entry-interview.app0.example/api/v1/oauth/authorizations?client_id=xxxxxxxx&client_secret=xxxxxxxx"
```

### Step 5: 지원자 정보 조회

```bash
curl -H "Authorization: Bearer {access_token}" \
     -X GET "https://developers.entry-interview.app0.example/api/v1/oauth/job_candidates/company1-test-applicant-001"
```

---

## 다음 액션

- [ ] 사내 리뷰 완료
- [ ] PR을 Ready for Review로 변경
- [ ] 머지
- [ ] ats2 측에 문서 송부

---

## 변경 이력

| 날짜 | 내용 |
|------|------|
| 2026-01-19 | 초판 작성 |
| 2026-01-19 | DB 확인 절차 추가(데이터 흐름, 시점별 확인 항목) |
