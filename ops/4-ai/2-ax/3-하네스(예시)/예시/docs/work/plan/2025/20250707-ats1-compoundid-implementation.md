# ats1용 CompoundId 설정 기능 - 구현 절차서

작성일: 2025/07/07
관련 Issue: company1/app1#58

## 개요

후보자가 ATS에서 받은 URL을 통해 AI 면접관에 들어올 때, 기업 코드·job 코드와 함께 ats1의 CompoundId를 쿼리 파라미터로 받아 저장하는 기능의 구현 절차서다.

## 배경

- ATS 시스템(ats1)과 연동한 기업의 후보자가 면접을 볼 때, CompoundId를 사용해 결과를 ats1에 돌려줘야 한다
- user 자체는 여러 기업에 응시하며, ats1과 연동하지 않은 기업도 있다
- ats1과 연동된 면접 결과만 돌려줘야 한다
- 기업 코드와 job 코드만 전달되는 경우도 있다

## Phase 1: 데이터베이스 기반 구축 ✅

### 1. Prisma 스키마 갱신

- [x] companies 테이블에 ATS 연동 필드 추가

  ```prisma
  atsIntegration    String?   @map("ats_integration") @db.VarChar(50)
  ```
  ※ 요건 정의에 따라 `allowQueryOverride`는 불필요하다고 판단해 추가하지 않았다

- [x] ~~jobs 테이블에 ATS 설정 필드 추가~~
  ※ 요건 정의에 따라 ATS 설정은 코드 안에서 관리하므로 불필요

- [x] interview_sessions 테이블에 ATS 관련 필드 추가

  ```prisma
  atsId            String?   @map("ats_id") @db.VarChar(255)
  atsIntegration   String?   @map("ats_integration") @db.VarChar(50)
  ```
  ※ 통일된 `atsId` 필드를 사용

- [x] interview_reports 테이블에 ATS 연동 정보 추가
  ```prisma
  atsId            String?   @map("ats_id") @db.VarChar(255)
  atsIntegration   String?   @map("ats_integration") @db.VarChar(50)
  atsSyncStatus    String?   @map("ats_sync_status") @db.VarChar(20)
  atsSyncedAt      DateTime? @map("ats_synced_at")
  ```

### 2. 마이그레이션 실행

- [x] 마이그레이션 파일 생성
  ※ 개발 환경에서 수동 실행 완료

- [x] Prisma 클라이언트 재생성
  ```bash
  npx prisma generate  # MySQL용
  npx prisma generate --schema=prisma/postgresql/schema.prisma  # PostgreSQL용
  ```

**완료 일시**: 2025/07/07
**PR**: #627

## Phase 2: 쿼리 파라미터 처리 구현 ✅

### 1. 미들웨어 갱신

- [x] ATS 통합용 타입 정의와 유틸리티 함수 작성
  - `src/types/ats-integration.ts`: ATS 관련 타입 정의
  - `src/utils/ats-integration.ts`: ATS 정보 추출·검증 로직

- [x] `src/middleware/save-ats-query.ts` 신규 작성
  - 쿼리 파라미터 `compound_id` 검출(ats1용)
  - 쿼리 파라미터 `ats` 검출
  - 통일된 `ats_id`, `ats_type`으로 Cookie에 저장

- [x] `src/middleware.ts`를 갱신해 ATS 관련 미들웨어 추가

### 2. 타입 정의 갱신

- [x] `src/hooks/use-company-job.ts`의 타입 정의 갱신
  - Company 타입에 `ats_integration` 필드 추가

※ ATS 통합 훅은 실제 사용처가 없어 불필요하다고 판단해 삭제

**완료 일시**: 2025/07/07

## Phase 3: 면접 세션 시작 시 처리

### 1. 백엔드 구조 조사 결과

**app1-ai-backend 구조 분석 완료:**

- **Interview Session Model**: `app/models/interview_session.py`
  - 현재 필드: `id`, `user_id`, `job_id`, `request_index`, `data`, `session_date`, `is_finished`, `video_url`, `transcript_url`
  - ATS 관련 필드 추가 필요

- **Interview Session Schema**: `app/schemas/interview_session.py`
  - Pydantic 모델: `InterviewSessionBase`, `InterviewSessionCreate`, `InterviewSessionUpdate`, `InterviewSession`
  - ATS 정보용 스키마 추가 필요

- **Main API Endpoint**: `app/api/v1/interview_response.py`
  - Route: `POST /api/interview_response/`
  - Request Model: `InterviewRequestModel` (sessionId, userId, jobId, applicantText, sceneType 등)
  - ATS 정보 처리 로직 추가 필요

### 2. Frontend 측 구현

- [ ] `src/app/api/interview-sessions/route.ts` 갱신
  - Cookie에서 ATS 정보(`ats_id`, `ats_type`) 조회
  - DB에 저장할 때 ATS 관련 필드 포함
  - 기존 NextAuth 인증 플로우와의 정합성 확보

### 3. Backend 측 구현(app1-ai-backend)

- [ ] `app/models/interview_session.py` 갱신
  - ATS 관련 필드 추가:
    ```python
    ats_id = Column(String(255), nullable=True)
    ats_integration = Column(String(50), nullable=True)
    ```

- [ ] `app/schemas/interview_session.py` 갱신
  - Pydantic 모델에 ATS 관련 필드 추가:
    ```python
    ats_id: Optional[str] = None
    ats_integration: Optional[str] = None
    ```

- [ ] `app/api/v1/interview_response.py` 갱신
  - `InterviewRequestModel`에 ATS 정보 추가
  - 세션 생성 시 ATS 정보 처리
  - `SessionManager.save_session()`에 ATS 정보 전달

- [ ] `app/services/session_manager.py` 갱신
  - `save_session()` 메서드에서 ATS 정보 처리
  - 데이터베이스에 ATS 정보를 저장하는 로직 추가

### 4. 구현 우선순위

1. **Backend Model & Schema 갱신** (app1-ai-backend)
2. **Backend API 갱신** (app1-ai-backend)
3. **Frontend API 갱신** (app1-frontend)
4. **통합 테스트**

## Phase 4: 보안과 검증

### 1. 입력 검증

- [ ] CompoundId 형식 검증(ats1 사양 준수)
- [ ] ATS type 검증(현시점에는 'ats1'만 허용)
- [ ] 기업의 ATS 연동 설정과의 정합성 체크

### 2. 에러 핸들링

- [ ] ATS 연동이 없는 기업에 CompoundId가 전달된 경우의 처리
- [ ] 잘못된 CompoundId 형식인 경우의 처리
- [ ] 로그 기록과 모니터링

## Phase 5: 테스트와 문서

### 1. 테스트 케이스 작성

- [ ] CompoundId가 붙은 URL로 접속 테스트
- [ ] CompoundId가 없는 URL로 접속 테스트
- [ ] 잘못된 CompoundId로 접속 테스트
- [ ] ATS 연동 설정 유무에 따른 테스트

### 2. 문서 갱신

- [ ] API 문서 갱신
- [ ] 개발자용 가이드 작성
- [ ] 데모 절차서 작성

## 구현 시 주의 사항

1. **하위 호환성 유지**

   - CompoundId가 없는 기존 처리에 영향을 주지 않는다
   - 단계적 이행을 가능하게 한다

2. **보안**

   - CompoundId는 외부에서 받으므로 반드시 검증한다
   - SQL 인젝션과 XSS 공격에 주의

3. **성능**

   - CompoundId 검증을 위한 DB 조회를 최소화
   - 캐시 활용 검토

4. **에러 처리**
   - 사용자가 이해하기 쉬운 에러 메시지
   - 처리는 가능한 한 계속(그레이스풀 디그레이드)

## 데모 절차

1. ats1 연동이 있는 기업 생성
2. ats1 연동이 없는 기업 생성
3. CompoundId가 붙은 URL로 접속
4. 면접 실시
5. DB에서 CompoundId가 저장되었는지 확인
6. (향후) ats1로의 결과 전송 확인

## 관련 태스크

- Issue #56: Web 검사 연동 (POST) - 면접 결과를 ats1에 전송하는 기능
- Issue #37: 【ats1】ATS 기본 정보와의 연동 - 상위 태스크
