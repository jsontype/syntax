# company7 이력서 면접 화면 전환 흐름 정리

## 개요

company7 이력서 면접(`company7-resume-interview-v1`)의 화면 전환 흐름 전체를 정리한 문서.
쿼리 파라미터(`questionGroupId`, `applicantSummaryId`)의 전달과 파라미터 소실 버그의 원인 분석을 포함한다.

---

## 1. 화면 전환 흐름 전체도

```
[Step 0] 엔트리 폼 전송
  │
  ▼
[Step 1] /generating-applicant-summary/company7-resume-interview-v1
  │       ?company_code=company7
  │       &job_code=company7-resume-interview-v1
  │       &questionGroupId=company7-resume-interview-v1
  │
  │  (API 호출 → 요약 생성 → 2초 후 리다이렉트)
  │  pushWithQuery('/interview/custom/company7_v2', { applicantSummaryId })
  │
  ▼
[Step 2] /interview/custom/company7_v2
  │       ?company_code=company7
  │       &job_code=company7-resume-interview-v1
  │       &questionGroupId=company7-resume-interview-v1
  │       &applicantSummaryId=<생성된 ID>
  │
  │  (서버 컴포넌트 → redirectWithQuery)
  │  redirectWithQuery('/interview/custom/company7_v2/check-job-state', searchParams)
  │
  ▼
[Step 3] /interview/custom/company7_v2/check-job-state
  │       ?company_code=company7
  │       &job_code=company7-resume-interview-v1
  │       &questionGroupId=company7-resume-interview-v1
  │       &applicantSummaryId=<생성된 ID>
  │
  │  (job 제한 확인 → pushWithQuery)
  │  pushWithQuery('/interview/custom/company7_v2/<sessionId>')
  │
  ▼
[Step 4] /interview/custom/company7_v2/<sessionId>
         ?company_code=company7
         &job_code=company7-resume-interview-v1
         &questionGroupId=company7-resume-interview-v1
         &applicantSummaryId=<생성된 ID>
```

---

## 2. 각 단계 상세

### Step 1: generating-applicant-summary(요약 생성 화면)

| 항목 | 내용 |
|------|------|
| URL | `/generating-applicant-summary/company7-resume-interview-v1` |
| 페이지 파일 | `src/app/(entry)/generating-applicant-summary/[questionGroupId]/page.tsx` |
| 컴포넌트 | `src/components/contents/generating-applicant-summary/generating-applicant-summary.tsx` |
| 주요 hook | `src/components/contents/generating-applicant-summary/hooks/use-generate-applicant-summary.hook.ts` |
| config | `src/configs/applicant-summary/configs/company7-resume-interview-v1.config.ts` |

**처리 흐름:**

1. `[questionGroupId]` 경로 파라미터에서 `summaryConfigId`를 가져온다(L10)
2. `summaryConfigId`로 `getApplicantSummaryConfig()`를 호출해 설정을 가져온다
3. `searchParams`에서 `questionGroupId`, `sessionId`를 가져온다
4. `generateSummary()`에서 다음을 실행:
   - `applicantSummaryApi.createApplicantSummaryApiApplicantSummaryApplicantSummaryPost()`로 요약 생성
   - `embeddedQuestionsApi.generateEmbeddedQuestionsApiV1EmbeddedQuestionsGeneratePost()`로 질문 생성
5. 성공하면 2초 지연 후 리다이렉트(hook L125-129):
   ```typescript
   const redirectUrl = summaryConfig.redirectUrl || `/interview/custom/${company_code}`;
   pushWithQuery(redirectUrl, { applicantSummaryId: result.data.applicantSummaryId });
   ```

**config 설정:**
```typescript
// company7-resume-interview-v1.config.ts
redirectUrl: '/interview/custom/company7_v2'
```

### Step 2: 서버 리다이렉트(custom company page)

| 항목 | 내용 |
|------|------|
| URL | `/interview/custom/company7_v2` |
| 페이지 파일 | `src/app/interview/custom/[company]/page.tsx` |
| 유틸리티 | `src/utils/url-helper.ts`의 `redirectWithQuery()` |

**처리 흐름:**

1. 서버 컴포넌트로 실행(`force-dynamic`)
2. `NEXT_PUBLIC_SERVICE_TYPE`을 확인:
   - `'entry'`인 경우: `redirectWithQuery('/interview/custom/company7_v2/check-job-state', searchParams)`로 check-job-state로 이동
   - 그 외: 새 세션 ID를 생성해 면접 화면으로 바로 리다이렉트
3. `redirectWithQuery()`는 `searchParams` 객체로 쿼리 문자열을 만들고 Next.js `redirect()`를 호출

**중요:** 이 단계는 서버 사이드 리다이렉트(HTTP 307)이며 클라이언트 사이드 내비게이션이 아니다.

### Step 3: check-job-state(면접 제한 확인 화면)

| 항목 | 내용 |
|------|------|
| URL | `/interview/custom/company7_v2/check-job-state` |
| 페이지 파일 | `src/app/interview/custom/[company]/check-job-state/page.tsx` |
| 컴포넌트 | `src/components/contents/interview-setup/check-job-state/check-job-state.tsx` |
| 내비게이션 hook | `src/hooks/use-navigation-with-query.ts` |

**처리 흐름:**

1. 페이지가 props로 `customInterviewPath`를 전달:
   ```typescript
   customInterviewPath={`/interview/custom/${company}`}
   // → '/interview/custom/company7_v2'
   ```
2. `CheckJobState` 컴포넌트 안에서:
   - `useCompanyJob`으로 job 상세를 가져온다
   - `interviewLimit`을 확인
   - 제한 없음 → `startInterview()`를 즉시 실행
   - 제한 있음 → 확인 모달 표시
3. `startInterview()`의 구현(L31-35):
   ```typescript
   const startInterview = useCallback(() => {
     const sessionId = uuidv4();
     const path = customInterviewPath || '/interview/trial';
     pushWithQuery(`${path}/${sessionId}`);
   }, [pushWithQuery, customInterviewPath]);
   ```
4. `pushWithQuery()`가 현재 쿼리 파라미터를 자동으로 이어받음

### Step 4: 면접 화면

| 항목 | 내용 |
|------|------|
| URL | `/interview/custom/company7_v2/<sessionId>` |
| 페이지 파일 | `src/app/interview/custom/[company]/[sessionId]/page.tsx` |
| 레이아웃 | `src/app/interview/layout.tsx`, `src/app/interview/custom/[company]/layout.tsx` |

**처리 흐름:**

1. `useSearchParams()`로 쿼리 파라미터를 가져온다(L12-18):
   ```typescript
   const applicantSummaryId = searchParams.get('applicantSummaryId') || undefined;
   const ttsVersion = (searchParams.get('tts_ver') as TtsVersion) || 'v1';
   ```
2. `InterviewScreen` 컴포넌트에 `applicantSummaryId`를 전달
3. 레이아웃 `interview/layout.tsx`에서 `validateSessionAndCookie()`를 실행
   - cookie와 session의 `company_code`, `job_code`가 일치하는지 검증
   - 불일치하면 `notFound()`를 반환

---

## 3. 쿼리 파라미터 전달

### 파라미터 목록과 각 단계에서의 상태

| 파라미터 | Step 1 | Step 2 | Step 3 | Step 4 |
|-----------|--------|--------|--------|--------|
| `company_code` | URL에서 유래 | `pushWithQuery`로 이어받음 | `redirectWithQuery`로 이어받음 | `pushWithQuery`로 이어받음 |
| `job_code` | URL에서 유래 | `pushWithQuery`로 이어받음 | `redirectWithQuery`로 이어받음 | `pushWithQuery`로 이어받음 |
| `questionGroupId` | URL에서 유래 | `pushWithQuery`로 이어받음 | `redirectWithQuery`로 이어받음 | `pushWithQuery`로 이어받음 |
| `applicantSummaryId` | — | hook 안에서 부여 | `redirectWithQuery`로 이어받음 | `pushWithQuery`로 이어받음 |

### 쿼리를 이어받는 구조

**클라이언트 사이드: `useNavigationWithQuery` hook**

파일: `src/hooks/use-navigation-with-query.ts`

```typescript
// 1. useSearchParams()로 현재 파라미터를 가져온다
// 2. 비어 있으면 window.location.search를 fallback으로 사용
// 3. 추가 파라미터가 있으면 덮어쓴다
// 4. router.push()로 이동
```

**fallback 메커니즘(L27):**
```typescript
const effectiveParams = searchParams.toString()
  ? searchParams
  : new URLSearchParams(window.location.search);
```
이는 Next.js 14에서 서버 사이드 redirect를 거친 소프트 내비게이션 후 `useSearchParams()`의 내부 상태와 실제 URL이 일치하지 않게 되는 경우에 대한 대응이다.

**서버 사이드: `redirectWithQuery` 유틸리티**

파일: `src/utils/url-helper.ts`

```typescript
// searchParams(Record or URLSearchParams)를 쿼리 문자열로 변환
// Next.js redirect()로 이동
```

---

## 4. URL 직접 입력 시의 동작

### 인증된 경우

```
브라우저에서 URL 직접 입력
  │
  ▼
미들웨어(src/middleware.ts)
  │
  ├─ saveQueryParams: company_code, job_code를 Cookie에 저장
  │  ※ questionGroupId, applicantSummaryId는 저장 대상 외
  │
  ├─ saveAtsQueryParams: ATS 연동 파라미터를 저장
  │
  ├─ authGuard: 토큰 있음 → 통과
  │
  ├─ mobileInterviewRedirect: 모바일 확인
  │
  └─ mobileRedirect / interviewSetupRedirect
  │
  ▼
interview/layout.tsx
  │
  ├─ validateSessionAndCookie(): cookie/session 일치 확인
  │  ※ company_code, job_code의 일치를 검증
  │  ※ 불일치 → notFound()
  │
  ▼
페이지 렌더링
  │
  └─ useSearchParams()로 쿼리 파라미터 조회
     ※ 직접 URL이면 정상적으로 조회 가능
```

**포인트:** 인증된 상태에서 URL에 직접 접속하면 미들웨어가 리다이렉트하지 않으므로 쿼리 파라미터가 유지된다. 다만 `validateSessionAndCookie()`에서 cookie와 session의 `company_code`/`job_code`가 일치하지 않으면 `notFound()`가 된다.

### 미인증인 경우

```
브라우저에서 URL 직접 입력
  │
  ▼
withAuth callbacks.authorized
  │
  ├─ token 없음 & 비공개 경로
  │  → NextAuth가 /sign-in?callbackUrl=<원래 URL>로 리다이렉트
  │
  ▼
로그인 처리
  │
  ▼
NextAuth redirect callback
  │
  └─ callbackUrl 파라미터로 원래 URL에 리다이렉트
     ※ callbackUrl에 쿼리 파라미터가 포함되는지는
        NextAuth v4의 구현에 의존
```

**파라미터 소실 위험:**
- `withAuth`의 미인증 리다이렉트 시 `callbackUrl`에 원래 쿼리 파라미터가 포함된다
- 다만 `callbackUrl`은 미들웨어의 `saveQueryParams`에 의해 30분간 유효한 cookie에도 저장된다
- 로그인 후 리다이렉트에서는 cookie 안의 `callbackUrl`이 우선되는 경우가 있다
- `callbackUrl` 검증(`isValidCallbackUrl`)은 내부 경로만 허용

---

## 5. 버그 원인과 수정

### 문제: check-job-state → 면접 화면 전환 시 쿼리 파라미터 소실

**원인:**

Step 2(`/interview/custom/company7_v2`)에서 서버 사이드 `redirect()`가 발생한 뒤, Step 3의 `CheckJobState` 컴포넌트 안에서 `useSearchParams()`가 빈 값을 반환하는 경우가 있다.

Next.js 14의 App Router에서는 서버 사이드 `redirect()`에 의한 소프트 내비게이션 후 클라이언트의 라우터 내부 상태(`useSearchParams()`)와 실제 브라우저 URL(`window.location.search`)이 일치하지 않는 경우가 있다.

**수정(PR #2980으로 대응 완료):**

`useNavigationWithQuery` hook에 fallback 메커니즘을 추가:

```typescript
// src/hooks/use-navigation-with-query.ts L27
const effectiveParams = searchParams.toString()
  ? searchParams
  : new URLSearchParams(window.location.search);
```

`useSearchParams()`가 빈 문자열을 반환하면 `window.location.search`를 fallback으로 사용해, 서버 사이드 리다이렉트 후에도 쿼리 파라미터를 올바르게 이어받는다.

### 문제: URL 직접 입력 시 파라미터 소실

**상황:**
- 면접 화면 URL(예: `/interview/custom/company7_v2/<sessionId>?applicantSummaryId=...`)을 직접 입력한 경우
- 인증된 상태라면 미들웨어가 리다이렉트하지 않으므로 쿼리 파라미터가 유지된다
- 미인증이면 NextAuth 인증 흐름을 거치므로 `callbackUrl` 인코딩에 의존한다

**미들웨어의 저장 대상 파라미터:**
```typescript
saveQueryParams([
  'interview_scene',
  'interview_url',
  'company_code',
  'job_code',
  { name: 'callbackUrl', maxAge: 60 * 30, validate: isValidCallbackUrl },
])
```
주의: `questionGroupId`와 `applicantSummaryId`는 Cookie 저장 대상이 아니다. 이들은 쿼리 파라미터로만 이어받는다.

---

## 6. 관련 파일 목록

| 카테고리 | 파일 | 역할 |
|---------|--------|------|
| 페이지 | `src/app/(entry)/generating-applicant-summary/[questionGroupId]/page.tsx` | 요약 생성 페이지 |
| 컴포넌트 | `src/components/contents/generating-applicant-summary/generating-applicant-summary.tsx` | 요약 생성 UI |
| hook | `src/components/contents/generating-applicant-summary/hooks/use-generate-applicant-summary.hook.ts` | 요약 생성 로직·리다이렉트 |
| config | `src/configs/applicant-summary/configs/company7-resume-interview-v1.config.ts` | company7 고유 설정(redirectUrl 등) |
| 페이지 | `src/app/interview/custom/[company]/page.tsx` | 서버 리다이렉트 |
| 유틸리티 | `src/utils/url-helper.ts` | `redirectWithQuery()`, `redirectWithQueryParams()` |
| 페이지 | `src/app/interview/custom/[company]/check-job-state/page.tsx` | check-job-state 페이지 |
| 컴포넌트 | `src/components/contents/interview-setup/check-job-state/check-job-state.tsx` | job 제한 확인 로직 |
| hook | `src/hooks/use-navigation-with-query.ts` | 쿼리를 이어받는 내비게이션 |
| 페이지 | `src/app/interview/custom/[company]/[sessionId]/page.tsx` | 면접 화면 |
| 미들웨어 | `src/middleware.ts` | 미들웨어 체인 |
| 미들웨어 | `src/middleware/save-query.ts` | 쿼리 파라미터 Cookie 저장 |
| 미들웨어 | `src/middleware/auth-guard.ts` | 인증 가드 |
| 레이아웃 | `src/app/interview/layout.tsx` | session/cookie 검증 |
| 레이아웃 | `src/app/interview/custom/[company]/layout.tsx` | MediaStreamProvider |
| 서비스 | `src/services/company/validate-session-and-cookie.ts` | cookie/session 일치 검증 |

---

## 7. 주의 사항

- `useNavigationWithQuery`의 `window.location.search` fallback은 서버 사이드 redirect 후의 불일치를 해소하기 위한 우회책이다
- `applicantSummaryId`는 Cookie 저장 대상이 아니므로 전환 체인이 끊기면 복원 불가능
- `validateSessionAndCookie()`는 `company_code`와 `job_code`만 검증하며 다른 파라미터는 대상 외
- Step 2의 서버 리다이렉트는 `force-dynamic`으로 동작하며 캐시되지 않는다
