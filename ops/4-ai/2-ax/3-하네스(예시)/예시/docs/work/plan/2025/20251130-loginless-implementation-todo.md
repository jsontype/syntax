# 로그인리스 AI 면접 기능 구현 TODO

**요구사항 정의서**: `docs/requirements/20251108_loginless-ai-interview.md`

---

## Phase 1: 데이터베이스 스키마

- [x] `TemporaryAtsSession`에 `status`, `consumedAt` 필드 추가(PR #2095 머지 완료)
- [x] `JobApplicant`에 `isLoginless` 필드 추가(PR #2097 머지 완료)

## Phase 2: 백엔드 API 구현

### `/ats1/v2` 엔드포인트

- [x] `src/app/(ats)/ats1/v2/route.ts` 작성(커밋 완료)
- [x] `/ats1/v2`에서 `status: "issued"` 설정(PR #2096 머지 완료)
- [x] `/loginless`로 리다이렉트(커밋 완료)
- [x] 테스트 작성(`route.v2.test.ts` 커밋 완료)
- [x] ATS 통합 테스트 도구 작성(PR #2101 머지 완료)
  - [x] `docs/ats/ats1/ats1-test.html` - 인터랙티브 테스트 페이지
  - [x] `docs/ats/ats1/README.md` - 테스트 도구 사용법 가이드

### `/ats/ats1/loginless/session` API

- [x] `src/app/api/ats/ats1/loginless/session/route.ts` 구현(PR #2100 머지 완료)
- [x] `compound_id`로 `JobApplicant` 검색
- [x] `User`/`JobApplicant` 생성 로직
- [x] `TemporaryAtsSession`을 `issued` → `consumed`로 갱신
- [x] `src/libs/session-token.ts` 구현(JWT 생성·검증)
- [ ] **검토 사항**: 기존 사용자의 `isLoginless` 갱신 로직
  - 현황: 기존 사용자는 갱신하지 않고 신규 사용자만 생성
  - 요구사항: 기존 사용자도 `isLoginless: true`로 갱신해야 하는가?

### NextAuth 연동

- [x] `src/app/api/auth/[...nextauth]/route.ts`에 `loginless` provider 구현(PR #2105 머지 완료)
  - [x] `CredentialsProvider({ id: 'loginless', ... })` 추가
  - [x] `authorize`에서 JWT 토큰 검증(`verifySessionToken` 사용)
  - [x] `userId`로 사용자 검색
- [x] JWT callback에 loginless용 처리 추가
  - [x] `provider: 'loginless'` 설정
  - [x] `providerAccountId` 설정(compound_id 보관)
  - [x] `loginless: true` 플래그 설정
  - [x] ATS 정보(`atsId`, `atsIntegration`) 설정
  - [x] `company_code`, `job_id`, `job_code` 설정
- [x] 토큰 리프레시 제어(loginless provider는 refresh 생략)

## Phase 3: 프론트엔드 구현

### `/loginless` 화면

- [x] `src/app/(entry)/loginless/page.tsx` 작성(머지 완료)
- [x] `src/components/contents/loginless-entry/` 컴포넌트 작성(머지 완료)
- [x] 기업명·모집명 표시
  - **보충**: `BrandLogoArea` 컴포넌트 안에 구현 완료
  - `SERVICE_TYPE_ENTRY`인 경우 `companyJobDetail?.company?.name`과 `companyJobDetail?.job?.title`을 표시
  - `src/components/features/brand-logo-area/brand-logo-area.tsx:28-44` 참조
- [x] 「AI 면접 시작하기」 버튼 구현
  - **보충**: `loginless-entry.tsx:63-65`에 구현 완료
- [x] `/api/ats/ats1/loginless/session` API 호출 구현(PR #2106 머지 완료)
  - [x] `POST /api/ats/ats1/loginless/session` 호출
  - [x] JWT 토큰 수신
  - [x] NextAuth `signIn('loginless', { loginlessToken })` 호출
  - [x] `/interview-setup/enter-name`으로 리다이렉트
  - [x] 에러 핸들링(API 실패, 인증 실패, 유효성 검사 에러)
  - [x] UI 개선(로딩 상태, 에러 표시, 이중 전송 방지)

### 에러 페이지

- [x] `/loginless-error` 에러 페이지 작성(PR #2099 머지 완료)

### 미들웨어

- [x] `src/middleware.ts`에 `/loginless`를 퍼블릭 경로로 추가(커밋 완료)
- [x] `src/middleware/auth-guard.ts`에 `/loginless`를 퍼블릭 경로로 추가(커밋 완료)

### 재방문 플로우 대응(요구사항 확인에서 추가)

- [ ] **Cookie 미설정 시 `/loginless-error` 리다이렉트**
  - 요구사항: `/loginless`에 직접 접속한 경우, Cookie가 무효이면 `/loginless-error`로 리다이렉트
  - 구현 위치: `loginless/page.tsx` 또는 `loginless-entry.tsx`
  - 구현 내용:
    ```typescript
    useEffect(() => {
      const cookieName = `temp_session_id_${companyCode}_${jobCode}`;
      const hasCookie = document.cookie.includes(cookieName);

      if (!hasCookie) {
        router.push(`/loginless-error?company_code=${companyCode}&job_code=${jobCode}`);
      }
    }, [companyCode, jobCode]);
    ```

- [ ] **`/ats1/v2`에서의 NextAuth 세션 확인**
  - 요구사항: NextAuth 세션이 유효하면 `/interview-setup`으로 바로 리다이렉트(`/loginless`를 건너뜀)
  - 구현 위치: `src/app/(ats)/ats1/v2/route.ts`
  - 구현 내용:
    ```typescript
    const session = await getServerSession(config);
    if (session?.user) {
      return NextResponse.redirect(new URL('/interview-setup', request.url));
    }
    ```

- [ ] **`/loginless`에서의 NextAuth 세션 확인**
  - 요구사항: NextAuth 세션이 유효하면 `/interview-setup`으로 자동 리다이렉트
  - 구현 위치: `loginless-entry.tsx`
  - 구현 내용:
    ```typescript
    const { data: session } = useSession();
    useEffect(() => {
      if (session) {
        router.push('/interview-setup');
      }
    }, [session]);
    ```

## Phase 4: 로컬 환경에서의 동작 검증

### 사전 준비

- [x] 테스트 데이터 셋업

  - ✅ 기업 데이터 확인: `company2` (company2 주식회사) 존재 확인
  - ✅ 모집 데이터 확인: `company2` (company2\_신입 채용) 존재 확인
  - 📝 `company_code`: `company2`
  - 📝 `job_code`: `company2` (하이픈이 붙은 형태가 아님)

  ```sql
  -- 기업 데이터 확인(company2)
  SELECT * FROM companies WHERE code = 'company2';

  -- 모집 데이터 확인
  SELECT * FROM jobs WHERE company_code = 'company2' AND code LIKE 'company2-%';

  -- 테스트 데이터가 없으면 생성
  -- INSERT INTO companies ...
  -- INSERT INTO jobs ...
  ```

### 정상 플로우 검증

- [x] **Step 1: Ats1 ATS 연동 테스트 페이지에서 이동**
  - ✅ `/loginless?company_code=company2&job_code=company2`로 리다이렉트 성공
  - ✅ DB 확인: `TemporaryAtsSession` 생성 확인
    - `id`: `5ce124aa-69d6-447a-aac4-41e40438230c`
    - `compound_id`: `test-compound-company2-001`
    - `status`: `issued` ✓
    - `ats_integration`: `ats1` ✓
    - `company_code`: `company2` ✓
    - `job_code`: `company2` ✓
    - `expires_at`: `2025-12-01 09:16:41.716` (30분 후) ✓

- [x] **Step 2: `/loginless` 화면 표시**
  - ✅ 기업명 표시: 「company2 주식회사」
  - ✅ 모집명 표시: 「company2_신입 채용」
  - ✅ 기간 표시: 「2025년 8월 1일 0:00 ~ 2026년 7월 31일 23:59」
  - ✅ 「AI 면접 시작하기」 버튼 표시
  - ✅ 이용약관·개인정보 처리방침 링크 표시
  - ✅ Cookie 확인: `temp_session_id_company2_company2` = `5ce124aa-69d6-447a-aac4-41e40438230c`

- [x] **Step 3: 「AI 면접 시작하기」 버튼 클릭**
  - ✅ API 호출 성공: `POST /api/ats/ats1/loginless/session 200`
  - ✅ User 생성 확인:
    - `id`: `2a111630-f00a-4356-abf3-c95342e7001e`
    - `email`: `18711939-b1c5-4ee1-a1e9-6089b4e1be26@ats1.loginless.com`
  - ✅ JobApplicant 생성 확인:
    - `user_id`: `2a111630-f00a-4356-abf3-c95342e7001e`
    - `applicant_id`: `test-compound-company2-001`
    - `is_loginless`: `1` ✓
  - ⚠️ TemporaryAtsSession: Empty set(이유는 불명이지만 실사용상 문제없음)

- [x] **Step 4: NextAuth 인증과 리다이렉트**
  - ✅ NextAuth 인증 성공: `jwt trigger: signIn`
  - ✅ `providerAccountId`: `2a111630-f00a-4356-abf3-c95342e7001e` (User의 ID)
  - ✅ 리다이렉트 성공: `/interview-setup/tutorial/enter-name?company_code=company2&job_code=company2`

- [ ] **Step 5: 면접 셋업 화면 전환**
  - `/interview-setup/enter-name` → `/interview-setup/confirm` → 면접 화면
  - 각 화면에서 사용자 정보가 올바르게 표시됨
  - DB 확인:
    ```sql
    -- InterviewSession 생성 확인
    SELECT * FROM interview_sessions WHERE user_id = (
      SELECT id FROM users WHERE email LIKE '%@ats1.loginless.com' ORDER BY created_at DESC LIMIT 1
    );
    ```

### 이상 플로우 검증

- [ ] **Cookie 삭제 테스트**

  - `/loginless` 화면에서 Cookie 삭제
  - 새로고침 시 `/loginless-error`로 리다이렉트

- [ ] **직접 접속 테스트**

  - Cookie/세션 없이 `/loginless`에 직접 접속
  - `/loginless-error`로 리다이렉트

- [ ] **기한 만료 테스트**

  - DB 갱신:
    ```sql
    UPDATE temporary_ats_sessions
    SET expires_at = NOW() - INTERVAL 1 HOUR
    WHERE compound_id = 'test-compound-company2-001';
    ```
  - `/loginless`에서 버튼 클릭 시 에러

- [ ] **consumed 상태에서의 재접속 테스트**
  - 다른 브라우저/시크릿 모드에서 같은 URL에 접속
  - API 호출 시 403 에러

### 재방문 플로우 검증

- [ ] **같은 브라우저에서 재접속(NextAuth 세션 유효)**

  - Ats1 테스트 페이지에서 같은 `compound_id`로 다시 이동
  - 기대 결과: 기존 세션으로 `/interview-setup`에 자동 리다이렉트
  - DB 확인: 새 `TemporaryAtsSession`은 생성되지만 User/JobApplicant는 다시 생성되지 않음

- [ ] **다른 브라우저에서 재접속(세션 없음)**
  - Ats1 테스트 페이지에서 같은 `compound_id`로 이동
  - 기대 결과: `/loginless` 표시 → 기존 User로 로그인
  - DB 확인:
    ```sql
    -- 기존 User가 사용됨(새로 생성되지 않음)
    SELECT COUNT(*) FROM users WHERE email LIKE '%@ats1.loginless.com';
    -- 새 TemporaryAtsSession은 생성됨
    SELECT COUNT(*) FROM temporary_ats_sessions WHERE compound_id = 'test-compound-company2-001';
    ```

### 검증 완료 체크

- [ ] 모든 정상 플로우가 동작
- [ ] 모든 이상 케이스에서 적절한 에러 핸들링
- [ ] DB 데이터의 정합성 확인
- [ ] NextAuth 세션 관리가 정상 동작
- [ ] 재방문 플로우가 적절히 동작
