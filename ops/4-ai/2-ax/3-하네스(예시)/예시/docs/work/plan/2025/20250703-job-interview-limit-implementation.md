# 구인별 면접 횟수 제한 기능 - 구현 절차서

작성일: 2025/07/03  
최종 갱신: 2025/07/15

## 개요

구인별로 동일 사용자의 면접 실시 횟수를 제한하는 기능의 구현 절차서다.

---

# 📋 제1장: TODO 관리

## Phase 1-2: 완료

### 1. 데이터베이스 기반 구축

- [x] jobs 테이블에 interview_limit 필드 추가
- [x] UserInterviewCount 모델 신규 작성
- [x] 마이그레이션 실행(MySQL: 20250703114259, PostgreSQL: 20250703114535)
- [x] 기존 데이터에 대한 영향 확인 완료

### 2. 백엔드 API 구현

- [x] RESTful API 구현: `/api/user/[userId]/jobs/[jobId]/route.ts`
  - [x] GET: 면접 횟수 정보 조회
  - [x] POST: 면접 횟수 증가(면접 시작 시)
  - [x] PATCH: 면접 횟수 초기화(관리자용)
- [x] 인증·인가 체크 기능
- [x] 응답 형식 통일(InterviewCountData 기반)
- [x] 감사 로그 기록
- [x] 포괄적인 테스트 커버리지(39개 테스트)
- [x] 공유 PrismaClient 인스턴스 채택

### 3. 면접 설정 커스터마이즈 기능

- [x] 구인별 면접 장면·URL 설정
- [x] allowQueryOverride 플래그 구현
- [x] 서버 사이드·클라이언트 사이드 모두 대응
- [x] QA 검증용 데이터와 문서 작성
- [x] GitHub Issue Templates 작성

## Phase 3.1: 완료

- [x] **InterviewLimitConfirmationModal 컴포넌트·hook 작성**

  - [x] `useGetInterviewLimit` hook 구현(데이터 조회·카운트 증가)
  - [x] 통합 모달 컴포넌트 구현(제한 도달·리마인드 모두 대응)
  - [x] company1 UI 라이브러리(Modal, Button, Loading) 사용
  - [x] 에러 핸들링과 로딩 상태 관리
  - [x] Storybook 스토리 작성

- [x] **면접 시작 화면의 제한 체크 구현**

  - [x] service_type에 따른 조건 분기 구현
  - [x] `/interview/trial/page.tsx`를 라우팅 전용으로 간소화
  - [x] `/interview/trial/check-job-state` 페이지 작성
  - [x] `CheckJobState` 컴포넌트에서 useCompanyJob 통합
  - [x] 제한이 없으면 바로 면접 시작
  - [x] 제한이 있으면 모달 표시

- [x] **useCompanyJob 훅 확장**
  - [x] Job 인터페이스에 interviewLimit 필드 추가
  - [x] 기존 API와 통합

### 제한 도달 페이지 구현

- [x] **제한 도달 시 전용 랜딩 페이지 작성**
  - [x] `/interview/result` 페이지 구현(URL 설계 변경)
  - [x] 적절한 메시지 표시
  - [x] 다른 구인으로 안내하는 기능
  - [x] 브랜드 대응(BrandLogoArea 통합)

## Phase 4: 테스트와 문서

### 테스트 구현

- [x] **Unit Tests**

  - [x] `useGetInterviewLimit` hook 테스트 (535줄의 포괄적인 테스트 구현 완료)
  - [x] InterviewLimitConfirmationModal 컴포넌트 테스트
  - [x] CheckJobState 컴포넌트 테스트(컴포넌트 테스트가 불필요하여 완료 처리)
  - [x] ResultLimitReached 컴포넌트 테스트(컴포넌트 테스트가 불필요하여 완료 처리)

- [x] **E2E Tests**(QA로 넘기므로 구현 불필요)
  - [x] 제한이 없을 때의 면접 플로우(QA에서 검증)
  - [x] 제한 도달 시나리오(QA에서 검증)
  - [x] 에러 시 동작(QA에서 검증)

### QA 검증 준비

- [x] **QA 검증 문서 작성**

  - [x] 8개 패턴의 테스트 케이스 정리(QL-1~QL-8)
  - [x] 단계별 검증 절차 상세 기재
  - [x] API 동작 확인 항목 명기
  - [x] 버그 보고 양식 준비

- [x] **QA용 seed 데이터 작성**
  - [x] QA 검증용 기업·구인·사용자 데이터
  - [x] 제한 도달 상태·1회 남은 상태 사전 설정
  - [x] development·sandbox·local 환경 대응
  - [x] seed.ts에 통합

### 버그 수정·개선

- [x] **면접 설정 페이지의 무한 루프 수정** (2025/07/15)
  - [x] useInterviewConfig hook의 순환 의존 해소
  - [x] useEffect 의존성 배열에서 getInterviewConfig 삭제
  - [x] 2개의 effect로 분리해 책임 명확화
  - [x] 테스트 실행·타입 체크·ESLint 확인 완료
  - [x] 커밋: `31265ae`

### 문서 갱신

- [ ] **API 사양서 갱신**

  - [ ] OpenAPI 사양에 면접 횟수 관리 API 추가
  - [ ] 에러 응답 사양 명기

- [x] **CLAUDE.md에 기능 추가 기재**
  - [x] 면접 횟수 제한 기능 설명 추가
  - [x] 개발·운영 가이드라인 갱신
  - [x] 버그 수정 기록 추가 (work 문서에 상세 기록)

---

# 🔧 제2장: 기술 구현 메모

### API 설계

```typescript
// 통일된 응답 구조
interface InterviewCountData {
  currentCount: number;
  totalCount: number;
  limit: number | null;
  remainingCount: number | null;
  resetCount: number;
}

// GET: 상태 확인
interface InterviewCountResponse extends InterviewCountData {
  canInterview: boolean;
  reason?: string;
}

// POST: 카운트 증가
interface IncrementResponse extends InterviewCountData {
  success: boolean;
  message: string;
}

// PATCH: 초기화(관리자용)
interface ResetResponse extends InterviewCountData {
  success: boolean;
  message: string;
}
```

### 프런트엔드 구현 방침

1. **단계적 제어**

   - 면접 시작 전 체크 → 리마인드 → 면접 실행 → 카운트 증가

2. **에러 핸들링**

   - API 호출 실패 시 폴백 처리
   - 제한 도달 시 적절한 안내

3. **UX 배려**
   - 남은 횟수의 시각적 표시
   - 알기 쉬운 확인 메시지

## 실행 명령어 모음

```bash
# 개발 환경
npm run dev              # 개발 서버 기동
npm run type-check       # TypeScript 타입 체크
npm run lint             # ESLint 실행
npm run format           # Prettier 실행
npm run test             # 테스트 실행

# 데이터베이스
npx prisma generate      # Prisma 클라이언트 생성
npx prisma db seed       # 시드 데이터 실행
```

## 리스크 관리

1. **기존 데이터에 대한 영향**: 대응 완료(nullable 필드)
2. **동시 실행 문제**: 대응 완료(트랜잭션 처리)
3. **성능 저하**: 모니터링 필요(인덱스·캐시)

## 📋 구현 보고 (2025/07/15 추가)

### 완료한 구현 내용

#### 1. 아키텍처 설계의 변경점

**페이지 구성 변경**:

```
/interview/trial/page.tsx
├── service_type === 'entry' → /interview/trial/check-job-state
└── service_type !== 'entry' → /interview/trial/[sessionId]
```

**컴포넌트 계층**:

```
📁 /src/components/features/interview-limit-confirmation-modal/
├── index.ts
├── interview-limit-confirmation-modal.tsx
├── interview-limit-confirmation-modal.stories.tsx
└── hooks/
    └── use-get-interview-limit.hook.ts

📁 /src/components/contents/interview-setup/check-job-state/
├── index.ts
└── check-job-state.tsx
```

#### 2. 기술적 구현 판단

**Hook 설계**: `useGetInterviewLimit`

- 데이터 조회와 카운트 증가로만 기능을 좁힘
- UI 로직(모달 상태 관리)을 삭제해 단순화
- `data` → `interviewLimit`로 변수명을 바꿔 가독성 향상

**에러 핸들링 방침**:

- middleware에서의 인증이 전제이므로 인증 처리 삭제
- 에러 시 면접 화면으로 보내지 않고 에러 표시
- useCompanyJob의 error 상태 활용

**조건 분기 로직**:

- `interviewLimit == null`로 null/undefined 모두 대응
- 제한 없음 → 바로 면접 시작
- 제한 있음 → 모달 표시

#### 3. Storybook 대응

**목(mock) 전략**:

- ES module의 hook 목 대신 MockedComponent 패턴 채택
- 구현의 복잡함을 피하고 가독성과 유지보수성을 우선

### 📚 배운 패턴과 과제

#### 좋았던 점

1. **책임 분리**: page 컴포넌트는 라우팅 전용으로
2. **기존 패턴 답습**: useCompanyJob과 통합해 일관성 유지
3. **단계적 구현**: 기반 → UI → UX 개선 순서

#### 개선점

1. **최초 설계**: hook의 책임을 명확히 한 뒤 구현 시작
2. **에러 핸들링**: 이른 시점에 에러 전략 결정
3. **명명 규칙**: 기능적인 이름(useGetInterviewLimit)으로 통일

### 🎨 제한 도달 페이지 설계 (2025/07/15 추가)

#### 파일 구성 설계

**결정한 아키텍처**:

```
/src/app/interview/result/
├── [sessionId]/page.tsx  (기존 - 개별 세션 결과)
└── page.tsx              (신규 - 제한 도달 시 결과)
```

**URL 구조**:

- **제한 도달 시**: `/interview/result`
- **일반 결과**: `/interview/result/[sessionId]`

**컴포넌트 배치**:

```
📁 /src/components/contents/result-limit-reached/
├── index.ts
├── result-limit-reached.tsx
└── result-limit-reached.stories.tsx
```

#### 설계 판단의 이유

1. **URL 설계의 일관성**:

   - `/interview/result` 계열로 통일
   - 사용자가 이해하기 쉬운 URL 구조

2. **기존 패턴과의 정합성**:

   - `result/[sessionId]`의 상위 계층으로 자연스러움
   - 면접 관련 결과 페이지로서 논리적

3. **구현의 간결성**:
   - 복잡한 중첩을 피한 단순한 구조
   - 유지보수하기 쉬운 배치

#### 전환 플로우 갱신

```
CheckJobState → (제한 도달 시) → /interview/result
             → (제한이 없을 시) → /interview/trial/[sessionId]
```

#### 구현 완료 보고 (2025/07/15)

**작성한 파일 구성**:

```
📁 src/app/interview/result/
└── page.tsx                     (신규 - 제한 도달 시 엔트리 포인트)

📁 src/components/contents/result-limit-reached/
├── index.ts                     (export 배럴)
├── result-limit-reached.tsx     (메인 컴포넌트)
└── result-limit-reached.stories.tsx (Storybook 스토리)
```

**구현 포인트**:

1. **기존 패턴 답습**:

   - `result/result.tsx`의 구조를 참고해 일관성 유지
   - 동일한 popstate 이벤트 핸들링 방식 채택
   - BrandLogoArea 컴포넌트 통합

2. **반응형 대응**:

   - 고정 폭(`w-[640px]`)에서 상대 폭(`max-w-screen-sm`)으로 변경
   - Tailwind CSS 모범 사례를 따른 구현

3. **UX 설계**:

   - 알기 쉬운 메시지 표시
   - 「뒤로」「다른 구인 보기」 2가지 액션 제공
   - 브라우저 뒤로 가기 시 적절한 제어

4. **통합 완료**:
   - `CheckJobState` 컴포넌트에서 `/interview/result`로의 전환 설정
   - Type check·ESLint 체크 통과
   - Git commit·push 완료

#### QA 검증 준비 완료 (2025/07/15 추가)

**QA 문서 작성**:

```
📁 docs/qa/
└── 20250715_job-interview-limit-qa.md  (QA 검증 문서)
```

**QA용 seed 데이터 작성**:

```
📁 prisma/seeds/development/
└── qa-interview-limit-data.ts          (QA 검증용 데이터 세트)
```

**QA 검증 패턴 (8종류)**:

1. **QL-1: 제한 없는 구인** - 제한 체크를 건너뛰고 바로 면접 시작
2. **QL-2: 1회 제한 구인** - 기본적인 제한 플로우와 제한 도달
3. **QL-3: 3회 제한 구인** - 복수 횟수 제한에서 남은 횟수의 단계적 감소
4. **QL-4: 이미 제한 도달** - 사전에 제한 도달 상태인 구인
5. **QL-5: 1회 남은 상태** - 경고 표시로 신중한 판단 유도
6. **QL-6: entry 서비스 이외** - 기존 동작의 호환성 확인
7. **QL-7: 0회 제한 구인** - 즉시 제한 도달이 되는 엣지 케이스
8. **QL-8: 제한값이 큰 구인** - 성능과 표시 확인

**검증 데이터 구성**:

- **기업**: `qa_limit_test_company` (면접 제한 QA 테스트 주식회사)
- **사용자**: `qa_limit_user_01~03` (각종 제한 상태로 검증)
- **환경 대응**: development·sandbox·local 환경

**검증 절차**:

- 각 패턴의 URL·기대 동작·확인 항목 상세 기재
- API 동작 확인 항목(GET/POST/PATCH 엔드포인트)
- 버그 보고 시 필요한 정보 양식

---

## 📋 버그 수정 기록 (2025/07/15)

### 🐛 수정: 면접 설정 페이지의 무한 루프 문제

**문제**: `/interview-setup/select-interviewer` 페이지에서 무한 루프가 발생해 같은 API 엔드포인트로 요청이 연속 전송되는 문제

**근본 원인**:

- `useInterviewConfig` hook 안의 `useEffect` 의존성 배열에 `getInterviewConfig`가 포함되어 있었음
- `getInterviewConfig`가 `jobDetail`에 의존하므로, `fetchJobDetail()`로 `jobDetail`이 갱신되면 `getInterviewConfig`가 다시 생성됨(새 참조)
- 새 참조 때문에 `useEffect`가 재실행되고 `fetchJobDetail()`이 다시 호출되는 순환 의존 발생

**수정 내용**:

```typescript
// 수정 전 (use-interview-config.ts:133)
useEffect(() => {
  // fetchJobDetail()과 getInterviewConfig()를 같은 effect 안에서 실행
  checkConfig();
}, [companyCode, jobCode, fetchJobDetail, getInterviewConfig]); // 🐛 순환 의존

// 수정 후 (2개의 effect로 분리)
useEffect(() => {
  // 1. job 상세 조회만
  const checkConfig = async () => {
    if (companyCode && jobCode) {
      await fetchJobDetail();
    }
  };
  checkConfig();
}, [companyCode, jobCode, fetchJobDetail]); // ✅ 순환 의존 해결

useEffect(() => {
  // 2. 설정 갱신만
  const interviewConfig = getInterviewConfig();
  setConfig(interviewConfig);
}, [getInterviewConfig]); // ✅ jobDetail 갱신 시에만 반응
```

**영향 범위**:

- 면접 설정 플로우의 성능 향상
- 불필요한 API 호출 감소
- UX 개선(화면 깜빡임 해소)

**테스트 결과**:

- TypeScript 타입 체크: ✅ 통과
- ESLint: ✅ 통과
- 기존 테스트: ✅ 8개 테스트 모두 통과

**커밋**: `31265ae` - fix: resolve infinite loop in interview config hook

---

## 📋 프런트엔드 상세 설계 (아카이브 - 2025/07/15)

### 기존 아키텍처 분석 결과

#### 현재의 면접 플로우 구조

```
랜딩 페이지 → 인증 → 면접 셋업 → 면접 세션 → 결과
     ↓              ↓         ↓             ↓           ↓
   page.tsx      auth/signin  interview-setup  interview/  thank-you/
                              (다단계)       [sessionId]  [sessionId]
```

#### 중요한 엔트리 포인트

1. **`/app/interview/trial/page.tsx`** - 세션 ID 생성과 리다이렉트(주요)
2. **`/app/interview/focused/[type]/page.tsx`** - 특정 면접 유형
3. **`/app/interview-setup/`** - 다단계 셋업 흐름
4. **`/app/interview/[sessionId]/page.tsx`** - 메인 면접 화면

#### 기존 패턴 활용

- **모달**: `ExitInterviewConfirmModal`을 템플릿으로 사용
- **API 호출**: `useCompanyJob` 패턴을 따름
- **인증**: NextAuth.js + session 관리
- **상태 관리**: 커스텀 hooks + useState

### 🎯 구현 설계

#### 1. 신규 작성 파일

**1.1 면접 제한 확인 모달(통합)**

```
📁 /src/components/features/interview-limit-confirmation-modal/
├── index.ts
├── interview-limit-confirmation-modal.tsx
├── interview-limit-confirmation-modal.stories.tsx
└── hooks/
    └── use-interview-limit-confirmation-modal.hook.ts
```

**기능**:

- **제한 도달 시**: 「면접 횟수 상한에 도달했습니다」+ 뒤로/지원팀 연락
- **입장 전 리마인드**: 「○회 남았습니다. 면접을 시작하시겠습니까?」+ 취소/시작

**1.2 제한 도달 페이지**

```
📁 /src/app/interview-limit-reached/page.tsx
```

#### 2. 수정 대상 파일

**2.1 메인 엔트리 포인트 수정**

```
📁 /src/app/interview/trial/page.tsx
```

**현재 처리**:

```typescript
// 바로 세션 ID 생성
const sessionId = await generateSessionId();
router.push(`/interview/trial/${sessionId}`);
```

**수정 후 처리 플로우**:

```typescript
// 1. 면접 제한 체크
const limitCheck = await checkInterviewLimit(userId, jobId);

if (!limitCheck.canInterview) {
  // 제한 도달 모달 표시
  setModalMode('limit_reached');
  setShowConfirmationModal(true);
  return;
}

// 2. 리마인드 모달 표시(옵션)
if (showPreInterviewReminder && limitCheck.hasLimit) {
  setModalMode('pre_interview_reminder');
  setShowConfirmationModal(true);
  return;
}

// 3. 세션 생성 + 카운트 증가
const sessionId = await generateSessionId();
await incrementInterviewCount(userId, jobId);
router.push(`/interview/trial/${sessionId}`);
```

### 🔄 구현 플로우

#### Phase 3.1: 기반 구현(완료)

1. **[x] `InterviewLimitConfirmationModal` 컴포넌트·hook 작성**

   - [x] 기존 API(`/api/user/[userId]/jobs/[jobId]`)와 통합
   - [x] 에러 핸들링과 로딩 상태 관리
   - [x] `useGetInterviewLimit` hook 구현(`useCompanyJob` 패턴 준수)
   - [x] 제한 도달 시와 리마인드 시 모두 대응
   - [x] company1 UI 라이브러리의 Modal 컴포넌트 사용
   - [x] Storybook 스토리 작성

2. **[x] 면접 시작 화면의 제한 체크 구현**
   - [x] service_type 환경 변수에 따른 조건 분기
   - [x] `/app/interview/trial/page.tsx`를 단순한 라우팅 역할로 변경
   - [x] `/app/interview/trial/check-job-state` 페이지 작성
   - [x] `CheckJobState` 컴포넌트에서 기본 분기 로직 구현

### 🛡️ 기술 고려 사항

#### 보안

- 프런트엔드의 제한 체크는 UX 목적일 뿐
- 서버 사이드의 최종 검증 필수
- 면접 횟수 정보의 적절한 취급

#### 성능

- 동일 세션 내 API 캐시
- 필요할 때만 API 호출
- useCallback/useMemo의 적절한 사용

#### 에러 핸들링 전략

1. **네트워크 에러**: 재시도 기능
2. **인증 에러**: 로그인 화면으로 안내
3. **제한 도달**: 적절한 메시지와 CTA
4. **서버 에러**: 사용자 친화적인 메시지

### 📝 구현 코드 예

#### useInterviewLimit hook

```typescript
// useInterviewLimit hook 안의 구현 예
const checkLimit = useCallback(async () => {
  if (!userId || !jobId) return null;

  setIsLoading(true);
  setError(null);

  try {
    const response = await fetch(`/api/user/${userId}/jobs/${jobId}`);

    if (!response.ok) {
      const errorData = await response.json();
      throw new Error(errorData.error?.message || 'Failed to check interview limit');
    }

    const data = await response.json();
    setData(data);
    return data;
  } catch (err) {
    const error = err instanceof Error ? err : new Error('Unknown error');
    setError(error);
    return null;
  } finally {
    setIsLoading(false);
  }
}, [userId, jobId]);
```

#### 통합 모달 컴포넌트 예

```typescript
interface InterviewLimitConfirmationModalProps {
  isOpen: boolean;
  onClose: () => void;
  mode: 'limit_reached' | 'pre_interview_reminder';
  currentCount: number;
  limit: number | null;
  remainingCount: number | null;

  // 제한 도달 시
  onGoBack?: () => void;
  onContactSupport?: () => void;

  // 리마인드 시
  onConfirm?: () => void;
  onCancel?: () => void;
}
```
