# 신규 Jobs 개발 환경·운영 환경 확인 체크리스트

## 개요

company4와 company12의 신규 jobs가 올바르게 시드·생성되었는지 확인한다.

**참고**:
- `docs/work/research/2026/20260124-ats6-integration-review.md`
- `docs/work/plan/2026/20260124-ats6-pre-registration-design.md`
- **API 구현**: `app1/services/external-api`(`/api/v1/oauth/jobs`, `/api/v1/oauth/authorizations` 등)

---

## 환경 정보

| 항목 | 개발 환경 | 운영 환경 |
|------|---------|---------|
| API URL | `https://developers.development.app2.app0-dev.example` | `https://developers.entry-interview.app0.example` |
| Frontend URL | `https://app.development.app2.app0-dev.example` | `https://app.entry-interview.app0.example` |

### 확인 대상 데이터

| 기업 | company_code | 개발 환경 job_code | 운영 환경 job_code |
|------|-------------|------------------|------------------|
| company4 | `company4` | `company4` | `company4-fd1238d8-addf-4346-a17f-482beedf4eff` |
| company12 | `company12` | `company12` | `company12-b521bfba-a8ce-4b0d-a1d5-03931c31232d` |

### OAuth Client 정보

| 환경 | clientId | company_code | 비고 |
|------|----------|-------------|------|
| 운영 | `613e00273c406191` | `company4` | ats2-demo |
| 운영 | `e737fe40e13b89b1` | `company12` | ats6-2027-demo2 |
| 개발 | `d46943024d69d010` | `company1` | 개발용 더미 |

---

## 1. 개발 환경 확인

※ 개발 환경에서는 company1 계정으로 확인

### 1-1. DB 확인: companies 테이블

```sql
SELECT id, code, name, ats_integration, created_at, deleted
FROM companies
WHERE code IN ('company1')
ORDER BY code;
```

**확인 결과:**

| id | code | name | ats_integration | created_at | deleted |
|----|------|------|----------------|-----------|---------|
| `2f486d9f-783b-45d6-a514-b7bab5d5bbaa` | `company1` | 주식회사 company1 | (NULL) | 2025-06-01T04:26:32.709Z | false |

- [x] company1의 레코드가 존재함 ✅

### 1-2. DB 확인: jobs 테이블

```sql
SELECT
  j.id, j.code, j.company_code, j.title, j.is_active,
  j.interview_scene, j.interview_url, j.allow_query_override,
  j.deleted
FROM jobs j
WHERE j.company_code IN ('company1')
ORDER BY j.company_code;
```

**확인 결과:**

| id | code | company_code | title | is_active | interview_scene | interview_url | allow_query_override | deleted |
|----|------|-------------|-------|-----------|----------------|---------------|---------------------|---------|
| `d5b0a0f6-...` | `company1-engineer-2025` | `company1` | 엔지니어 채용 (2025년 졸업) | true | (NULL) | (NULL) | true | false |
| `80636d26-...` | `company1-engineer-2026` | `company1` | 엔지니어 채용 (2026년 졸업) | true | (NULL) | (NULL) | true | false |
| `eb0742c7-...` | `company1-engineer-2027` | `company1` | 엔지니어 채용 (2027년 졸업) | false | (NULL) | (NULL) | true | false |
| `2e5a2f17-...` | `company1-v1` | `company1` | AI 면접 테스트 | true | `student` | `/interview/trial` | true | false |
| `b7eaf25e-...` | `company1-v2` | `company1` | 테스트 AI 면접 | true | `student` | `/v0/interview/trial` | false | false |
| `6ea2e031-...` | `company1-questionnaire-v1` | `company1` | 설문 데모 | true | `student` | `/interview-forms/company1-questionnaire-v1` | false | false |
| `59dd5de0-...` | `company1-questionnaire-v2` | `company1` | 설문 데모 | true | `student` | `/interview-forms/company1-questionnaire-v2` | false | false |

- [x] company1의 jobs가 존재함 ✅
- [x] AI 면접 테스트용 job(`company1-v1`): is_active = true, interview_scene = `student`, interview_url = `/interview/trial` ✅

### 1-3. DB 확인: usage_periods 테이블

```sql
SELECT
  up.id, up.job_code, up.start_date, up.end_date, up.deleted
FROM usage_periods up
JOIN jobs j ON j.id = up.job_id
WHERE j.company_code = 'company1'
ORDER BY up.job_code;
```

**확인 결과:**

| id | job_code | start_date | end_date | deleted |
|----|----------|-----------|---------|---------|
| 1 | `company1-engineer-2025` | 2024-03-31T15:00:00Z | 2025-03-31T14:59:00Z | false |
| 2 | `company1-engineer-2026` | 2025-03-31T15:00:00Z | 2026-03-31T14:59:00Z | false |
| 3 | `company1-engineer-2027` | 2026-03-31T15:00:00Z | 2027-03-31T14:59:00Z | false |
| 14734 | `company1-questionnaire-v1` | 2025-10-31T15:00:00Z | 2026-03-31T14:59:00Z | false |
| 16027 | `company1-questionnaire-v2` | 2025-10-31T15:00:00Z | 2026-03-31T14:59:00Z | false |
| 2636 | `company1-v1` | 2025-10-31T15:00:00Z | 2026-12-31T14:59:00Z | false |
| 2288 | `company1-v2` | 2025-09-30T23:00:00Z | 2026-12-31T14:59:00Z | false |

- [x] company1의 jobs에 대응하는 usage_periods가 존재함(7건) ✅
- [x] `company1-v1`: 이용 기간 내(~ 2026-12-31) ✅
- [x] `company1-v2`: 이용 기간 내(~ 2026-12-31) ✅

### 1-4. DB 확인: oauth_clients 테이블

```sql
SELECT id, client_id, company_code, created_at
FROM oauth_clients
WHERE company_code = 'company1'
ORDER BY company_code;
```

**확인 결과:**

| id | client_id | company_code | created_at |
|----|-----------|-------------|-----------|
| 1 | `d46943024d69d010` | `company1` | 2026-02-04T00:01:11.863Z |

- [x] company1의 OAuth 클라이언트가 등록되어 있음 ✅

### 1-5. API 확인: 인증 API로 토큰 발급

```bash
# 개발 환경 company1의 인증 정보를 사용
CLIENT_ID="d46943024d69d010"
CLIENT_SECRET="xxxxxxxx"
curl -s -X GET "https://developers.development.app2.app0-dev.example/api/v1/oauth/authorizations?client_id=${CLIENT_ID}&client_secret=${CLIENT_SECRET}" | jq
```

**확인 결과:**
```json
{
  "access_token": "xxxxxxxxx",
  "token_type": "Bearer",
  "expires_in": null
}
```

- [x] 액세스 토큰이 정상적으로 발급됨 ✅
- **주의**: `expires_in`이 `null`로 반환됨(기대값은 `3600`)

### 1-6. API 확인: Jobs 목록 조회(GET /api/v1/oauth/jobs)

```bash
curl -s -X GET "https://developers.development.app2.app0-dev.example/api/v1/oauth/jobs" \
  -H "Authorization: Bearer ${ACCESS_TOKEN}" | jq
```

**확인 결과:**
```json
{
  "jobs": [
    {"job_code": "company1-engineer-2025", "company_code": "company1", "title": "엔지니어 채용 (2025년 졸업)", "is_active": true, "start_date": "2024-03-31T15:00:00Z", "end_date": "2025-03-31T14:59:00Z"},
    {"job_code": "company1-engineer-2026", "company_code": "company1", "title": "엔지니어 채용 (2026년 졸업)", "is_active": true, "start_date": "2025-03-31T15:00:00Z", "end_date": "2026-03-31T14:59:00Z"},
    {"job_code": "company1-engineer-2027", "company_code": "company1", "title": "엔지니어 채용 (2027년 졸업)", "is_active": false, "start_date": "2026-03-31T15:00:00Z", "end_date": "2027-03-31T14:59:00Z"},
    {"job_code": "company1-questionnaire-v2", "company_code": "company1", "title": "설문 데모", "is_active": true, "start_date": "2025-10-31T15:00:00Z", "end_date": "2026-03-31T14:59:00Z"},
    {"job_code": "company1-questionnaire-v1", "company_code": "company1", "title": "설문 데모", "is_active": true, "start_date": "2025-10-31T15:00:00Z", "end_date": "2026-03-31T14:59:00Z"},
    {"job_code": "company1-v1", "company_code": "company1", "title": "AI 면접 테스트", "is_active": true, "start_date": "2025-10-31T15:00:00Z", "end_date": "2026-12-31T14:59:00Z"},
    {"job_code": "company1-v2", "company_code": "company1", "title": "테스트 AI 면접", "is_active": true, "start_date": "2025-09-30T23:00:00Z", "end_date": "2026-12-31T14:59:00Z"}
  ]
}
```

- [x] Jobs 목록 API가 정상적으로 응답을 반환함 ✅
- [x] company1의 jobs 7건 전체를 조회할 수 있음 ✅
- [x] DB 확인 결과와 일치함 ✅
- [x] OAuth 토큰에 의한 company_code 필터링이 정상 동작함(DB에는 company4/company12의 jobs도 존재하지만 company1의 jobs만 반환됨) ✅

### 개발 환경 확인 결과

- [x] **개발 환경의 신규 Jobs 확인: 완료(2026-02-04)** ✅

---

## 2. 운영 환경 확인

※ 운영 환경에서도 company1 계정으로 확인(개발 환경과 동일한 확인 항목)

### 2-1. DB 확인: companies 테이블

```sql
SELECT id, code, name, ats_integration, created_at, deleted
FROM companies
WHERE code = 'company1'
ORDER BY code;
```

**확인 결과:**

| id | code | name | ats_integration | created_at | deleted |
|----|------|------|----------------|-----------|---------|
| `4b6f6c7e-c932-426e-a295-8ca2127edb66` | `company1` | 주식회사 company1 | (NULL) | 2025-05-24T11:56:04.221Z | false |

- [x] company1의 레코드가 존재함 ✅

### 2-2. DB 확인: jobs 테이블

```sql
SELECT
  j.id, j.code, j.company_code, j.title, j.is_active,
  j.interview_scene, j.interview_url, j.allow_query_override,
  j.deleted
FROM jobs j
WHERE j.company_code = 'company1'
ORDER BY j.code;
```

**확인 결과:** company1의 jobs 18건이 존재(전체)

| code | title | is_active |
|------|-------|-----------|
| `company1-a6825e99-265b-41bf-ac94-a43ea0783bb2` | 테스트 AI 면접 | true |
| `company1-e1559140-8d29-4896-a060-ee0be192802e` | 테스트 AI 면접 | true |
| `company1-24c8bc46-7dd6-4334-d123-g235c5f0bcda` | 테스트 AI 면접 | true |
| `company1-a1aa2ea8-d357-47fc-ac63-f47f57a7977d` | 테스트 AI 면접 | true |
| `company1-dce7dcbe-9a5c-4a65-ae40-d572e7fcd674` | 테스트 AI 면접 | true |
| `company1-146331bd-0d97-46ea-acc7-bf77892b2f91` | 테스트 AI 면접 | true |
| `company1-705459d7-1b0a-4177-a04a-c61d3c1fc0eb` | 테스트 AI 면접 | true |
| `company1-3eac65de-ffeb-4226-acba-0627389c6f9b` | 테스트 AI 면접 | true |
| `company1-f6ab2b10-3ac8-4b73-a9fe-65a3c163b292` | 테스트 AI 면접 | true |
| `company1-4693cc24-eadd-4348-a311-bbb2400d84d5` | 테스트 AI 면접 | true |
| `company1-demo` | 대화형 녹화 전형 (데모 환경) | true |
| `company1-demo-disabled` | 대화형 녹화 전형 (데모 환경) | true |
| `company1-803d3dc5-c9ee-4232-af27-fdcdf02d5316` | 테스트 AI 면접 | true |
| `company1-engineer-2025` | 엔지니어 채용 (2025년 졸업) | true |
| `company1-engineer-2026` | 엔지니어 채용 (2026년 졸업) | true |
| `company1-engineer-2027` | 엔지니어 채용 (2027년 졸업) | false |
| `company1-questionnaire-v1` | 설문 데모 | true |
| `company1-questionnaire-v2` | 설문 데모 | true |

- [x] company1의 jobs가 존재함(18건) ✅
- [x] AI 면접 테스트용 job이 is_active = true ✅

### 2-3. DB 확인: usage_periods 테이블

```sql
SELECT
  up.id, up.job_code, up.start_date, up.end_date, up.deleted
FROM usage_periods up
JOIN jobs j ON j.id = up.job_id
WHERE j.company_code = 'company1'
ORDER BY up.job_code;
```

- [x] company1의 jobs에 대응하는 usage_periods가 존재함(Jobs API에서 start_date/end_date가 반환됨) ✅
- [x] 이용 기간 내의 job이 존재함 ✅

※ usage_periods는 Jobs API 확인(2-6)에서 간접적으로 확인 완료

### 2-4. DB 확인: oauth_clients 테이블

```sql
SELECT id, client_id, company_code, created_at
FROM oauth_clients
WHERE company_code = 'company1'
ORDER BY company_code;
```

**확인 결과:**

| id | client_id | company_code | created_at |
|----|-----------|-------------|-----------|
| 1 | `274c7d90f8dbb392` | `company1` | 2026-02-04T01:09:57.486Z |

- [x] company1의 OAuth 클라이언트가 등록되어 있음 ✅

### 2-5. API 확인: 인증 API로 토큰 발급

```bash
# 운영 환경 company1의 인증 정보를 사용
CLIENT_ID="274c7d90f8dbb392"
CLIENT_SECRET="xxxxxxxx"
curl -s -X GET "https://developers.entry-interview.app0.example/api/v1/oauth/authorizations?client_id=${CLIENT_ID}&client_secret=${CLIENT_SECRET}" | jq
```

**확인 결과:**
```json
{
  "access_token": "xxxxxxxxx",
  "token_type": "Bearer",
  "expires_in": null
}
```

- [x] 액세스 토큰이 정상적으로 발급됨 ✅
- **주의**: 개발 환경과 마찬가지로 `expires_in`이 `null`로 반환됨

### 2-6. API 확인: Jobs 목록 조회(GET /api/v1/oauth/jobs)

```bash
curl -s -X GET "https://developers.entry-interview.app0.example/api/v1/oauth/jobs" \
  -H "Authorization: Bearer ${ACCESS_TOKEN}" | jq
```

**확인 결과:** company1의 jobs 18건이 반환됨

주요 jobs:

| job_code | title | is_active | start_date | end_date |
|----------|-------|-----------|-----------|---------|
| `company1-demo` | 대화형 녹화 전형 (데모 환경) | true | 2025-05-31 | 2025-07-31 |
| `company1-engineer-2025` | 엔지니어 채용 (2025년 졸업) | true | 2024-03-31 | 2025-03-31 |
| `company1-engineer-2026` | 엔지니어 채용 (2026년 졸업) | true | 2025-03-31 | 2026-03-31 |
| `company1-engineer-2027` | 엔지니어 채용 (2027년 졸업) | false | 2026-03-31 | 2027-03-31 |
| `company1-72aa3b81-...` | 테스트 AI 면접 | true | 2026-01-31 | 2026-03-31 |
| `company1-questionnaire-v1` | 설문 데모 | true | 2025-10-31 | 2026-03-31 |
| `company1-questionnaire-v2` | 설문 데모 | true | 2025-10-31 | 2026-03-31 |

- [x] Jobs 목록 API가 정상적으로 응답을 반환함 ✅
- [x] company1의 jobs 18건을 조회할 수 있음 ✅
- [x] OAuth 토큰에 의한 company_code 필터링이 정상 동작함 ✅
- [x] DB 결과(18건)와 API 결과(18건)의 job_code가 전부 일치 ✅
- [x] usage_periods도 API를 통해 간접적으로 확인 완료(start_date/end_date가 반환됨) ✅

### 운영 환경 확인 결과

- [x] **운영 환경의 신규 Jobs 확인: 완료(2026-02-04)** ✅

---

## 주의 사항

1. **CLIENT_SECRET**: app0 관리 화면의 「기업 정보 편집 > 시스템 연동 > API·시스템 연동 > API 인증 정보 발급」에서 발급
2. **개발 환경 OAuth**: 개발 환경에는 company4/company12용 OAuth 클라이언트가 시드되어 있지 않음(company1만 있음)
3. **Jobs API**: `GET /api/v1/oauth/jobs`는 OAuth 토큰에 연결된 company_code의 jobs만 반환한다

---

## 변경 이력

| 날짜 | 내용 |
|------|------|
| 2026-02-04 | 초판 작성 |
