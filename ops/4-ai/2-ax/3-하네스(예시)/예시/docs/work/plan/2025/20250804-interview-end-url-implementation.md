# 면접 종료 URL 구인별 커스터마이즈 기능 구현 계획

## 📋 작업 개요

NEXT_PUBLIC_INTERVIEW_END_URL의 구인별 커스터마이즈 기능을 구현한다.
요건 정의: [`docs/requirements/20250804_interview-end-url-customization.md`](../docs/requirements/20250804_interview-end-url-customization.md)

## 🎯 구현 페이즈

### Phase 1: 데이터베이스 스키마 변경 ✨ High Priority
- [ ] Job 테이블에 `interview_end_url` 필드 추가
- [ ] Prisma 스키마 갱신(MySQL·PostgreSQL 모두)
- [ ] 마이그레이션 파일 작성·실행
- [ ] Prisma 클라이언트 재생성

### Phase 2: 통합 로직 구현 ✨ High Priority
- [ ] 커스텀 훅 `useInterviewEndUrl` 작성
- [ ] URL 결정 우선순위 로직 구현
- [ ] 보안 유효성 검사 구현
- [ ] 에러 핸들링 구현

### Phase 3: API 확장 ✨ High Priority
- [ ] 세션 정보 API에 면접 종료 URL 정보 추가
- [ ] 구인 정보 API 확장
- [ ] API 응답 타입 정의 갱신

### Phase 4: 프런트엔드 통합 ✨ High Priority
- [ ] interview-screen.tsx에 커스텀 훅 적용
- [ ] interview-screen-mobile.tsx에 커스텀 훅 적용
- [ ] tutorial-screen.tsx에 커스텀 훅 적용
- [ ] 기존 고정 URL 구현 치환

### Phase 5: 테스트·검증 🔧 Medium Priority
- [ ] 단위 테스트 작성(커스텀 훅)
- [ ] API 테스트 추가
- [ ] 통합 테스트 구현
- [ ] 보안 테스트

### Phase 6: 문서·최종 확인 📚 Low Priority
- [ ] API 문서 갱신
- [ ] 구현 가이드 작성
- [ ] 기존 기능에 대한 영향 확인
- [ ] 성능 테스트

## 🗂️ 상세 구현 계획

### Phase 1: 데이터베이스 스키마 변경

#### 1.1 Prisma 스키마 갱신
```typescript
// prisma/schema.prisma - Job model  
model Job {
  // ... existing fields ...
  interviewEndUrl String? @map("interview_end_url") @db.Text
}
```

#### 1.2 마이그레이션 작성
```bash
npx prisma migrate dev --name add_interview_end_url_to_jobs
npx prisma generate
```

#### 1.3 PostgreSQL 스키마도 마찬가지로 갱신
```bash
# PostgreSQL용
cd prisma/postgresql
npx prisma migrate dev --name add_interview_end_url_to_jobs
```

### Phase 2: 통합 로직 구현

#### 2.1 커스텀 훅 작성
```typescript
// src/hooks/use-interview-end-url.hook.ts
export interface InterviewEndUrlOptions {
  sessionId: string;
  serviceType: ServiceType;
  jobCode?: string;
  queryParams?: URLSearchParams;
}

export const useInterviewEndUrl = (options: InterviewEndUrlOptions) => {
  // ServiceType이 'entry' 이외인 경우는 early return
  if (options.serviceType !== 'entry') {
    return {
      interviewEndUrl: process.env.NEXT_PUBLIC_INTERVIEW_END_URL || '',
      isLoading: false,
      error: undefined
    };
  }
  
  // URL 결정 로직 구현
  // 우선순위: 쿼리 → 구인 → 기본값
}
```

#### 2.2 URL 결정 로직
```typescript
// src/lib/interview-end-url.ts
export function determineInterviewEndUrl(
  serviceType: ServiceType,
  queryParams: URLSearchParams,
  jobConfig?: { interviewEndUrl?: string; allowQueryOverride?: boolean },
  defaultUrl: string
): string {
  // ServiceType이 'entry' 이외인 경우는 early return
  if (serviceType !== 'entry') {
    return defaultUrl;
  }
  
  // 보안 유효성 검사를 포함한 우선순위 처리
}

export function validateInterviewEndUrl(url: string): boolean {
  // HTTPS 강제·도메인 검증 등
}
```

### Phase 3: API 확장

#### 3.1 세션 정보 API 확장
```typescript
// src/app/api/interview-sessions/[sessionId]/route.ts
// 응답에 면접 종료 URL 정보 추가
interface SessionResponse {
  // ... existing fields ...
  interviewEndUrl: string;
  job?: {
    interviewEndUrl?: string;
    allowQueryOverride?: boolean;
  };
}
```

#### 3.2 타입 정의 갱신
```typescript
// src/types/api.ts or relevant type definition file
export interface JobConfig {
  // ... existing fields ...
  interviewEndUrl?: string;
}
```

### Phase 4: 프런트엔드 통합

#### 4.1 기존 컴포넌트 갱신 패턴
```typescript
// Before (예: interview-screen.tsx:500)
const url = `${baseInterviewEndUrl}/${sessionId}`;
router.push(url);

// After
const { interviewEndUrl, isLoading, error } = useInterviewEndUrl({
  sessionId,
  serviceType, // 컴포넌트의 props에서 가져옴
  jobCode,
  queryParams: new URLSearchParams(window.location.search)
});

if (interviewEndUrl) {
  const url = `${interviewEndUrl}/${sessionId}`;
  router.push(url);
}
```

#### 4.2 에러 핸들링 통합
```typescript
// 에러 시 폴백 처리
if (error || !interviewEndUrl) {
  console.warn('Interview end URL determination failed, using default');
  const url = `${process.env.NEXT_PUBLIC_INTERVIEW_END_URL}/${sessionId}`;
  router.push(url);
}
```

## 🧪 테스트 전략

### 단위 테스트
- [ ] `useInterviewEndUrl` 훅 테스트(ServiceType 제한 포함)
- [ ] `determineInterviewEndUrl` 함수 테스트(ServiceType 제한 포함)
- [ ] `validateInterviewEndUrl` 함수 테스트

### 통합 테스트
- [ ] API→프런트엔드 통합 테스트
- [ ] 면접 화면 컴포넌트 3개의 동작 확인
- [ ] 우선순위 로직 통합 테스트

### 보안 테스트
- [ ] 부정 URL 주입 테스트
- [ ] HTTPS 강제 확인
- [ ] 도메인 검증 테스트

## 🚨 리스크·주의 사항

### 기술 리스크
1. **기존 세션에 대한 영향**
   - 구현 중에 진행되는 면접 세션이 도중에 실패할 가능성
   - → 단계적 롤아웃·폴백 구현으로 대응

2. **성능 영향**
   - 데이터베이스 쿼리 증가
   - → 인덱스 설정·쿼리 최적화로 대응

3. **보안 허점**
   - 부정 URL로의 리다이렉트
   - → 엄격한 유효성 검사 구현으로 대응

### 비즈니스 리스크
1. **설정 실수로 인한 면접 플로우 붕괴**
   - → 관리 기능·유효성 검사 강화로 대응

2. **기존 기업에 대한 영향**
   - → 하위 호환성 완전 확보

## 📅 구현 일정

| 페이즈 | 예상 공수 | 의존 관계 |
|----------|----------|----------|
| Phase 1: DB 변경 | 0.5일 | - |
| Phase 2: 로직 구현 | 0.5일 | Phase 1 완료 후 |
| Phase 3: API 확장 | 0.5일 | Phase 1, 2 완료 후 |
| Phase 4: 프런트엔드 통합 | 1일 | Phase 2, 3 완료 후 |
| Phase 5: 테스트·검증 | 1일 | Phase 4 완료 후 |
| Phase 6: 문서 | 0.5일 | Phase 5 완료 후 |

**합계 예상 공수: 4일**

## 🎯 완료 기준

### 기능 완료 기준
- [ ] ServiceType이 `entry` 이외인 경우 기존 환경 변수 사용
- [ ] ServiceType이 `entry`인 경우 3개의 우선순위 레벨이 정상 동작
- [ ] 3개의 면접 화면 컴포넌트 모두에서 통일된 동작
- [ ] 보안 유효성 검사 완전 구현
- [ ] 기존 기능에 영향이 없음을 확인

### 품질 완료 기준
- [ ] 전체 단위 테스트 통과
- [ ] 전체 통합 테스트 통과
- [ ] TypeScript 타입 체크 통과
- [ ] ESLint 규칙 통과
- [ ] 보안 테스트 통과

### 문서 완료 기준
- [ ] API 문서 갱신 완료
- [ ] 구현 가이드 작성 완료
- [ ] 설정 예시·트러블슈팅 정비 완료

---

**다음 액션**: Phase 1(데이터베이스 스키마 변경)부터 시작 예정