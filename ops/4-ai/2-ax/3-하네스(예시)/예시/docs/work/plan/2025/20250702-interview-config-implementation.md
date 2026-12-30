# 구인별 면접 설정 기능 - 구현 작업 TODO 관리

## 개요

구인 코드(job_code)에 연결하여 면접 유형(interview_scene)과 면접 URL(interview_url)을 미리 설정할 수 있는 기능을 구현한다.

## 구현 작업

### Phase 1: 데이터베이스 계층

- [x] Prisma 스키마 갱신(jobs 테이블에 필드 3개 추가)
- [x] MySQL 마이그레이션 파일 작성·실행
- [x] PostgreSQL 마이그레이션 파일 작성·실행
- [x] Prisma 클라이언트 재생성·타입 정의 확인
- [x] 검증용 시드 데이터 추가(test-career-no-override, test-selfpr-with-override)

### Phase 2: API 계층

- [x] 구인 조회 API 조사(기존 엔드포인트 특정)
- [x] API 응답 확장(신규 필드 추가)
- [x] 유효성 검사 추가(interview_scene 값 검증)
- [x] API 테스트 파일 작성·실행

### Phase 3: 프런트엔드 계층(새 접근 방식)

- [x] ~~use-select-interviewer.hook.ts 현황 조사~~
- [x] ~~우선순위 로직 구현(allowQueryOverride 대응)~~
- [x] ~~에러 핸들링 구현(경고 표시 기능)~~
- [x] config-check 페이지 작성(통과 판정 페이지)
- [x] useInterviewConfig 훅 작성(통합 로직)
- [x] enter-name 내비게이션 갱신(config-check 경유)
- [x] 기존 코드를 원래 상태로 복원

### Phase 4: 기존 코드 통합·수정

- [x] 【최우선】select-interviewer(contents 버전)에서 useInterviewConfig 사용
- [x] 【최우선】interview-sidebar(features 버전)에서 useInterviewConfig 사용
- [x] thank-you-service2의 Cookie 직접 읽기 수정
- [x] useCompanyJob 훅에 신규 필드 타입 정의 추가
- [x] enter-name 관련 컴포넌트의 환경 변수 직접 참조 통일화 검토

### Phase 5: 테스트·검증

- [x] useInterviewConfig 단위 테스트 구현
- [x] useSelectInterviewer 훅 통합 테스트 구현
- [x] useCompanyJob 훅 타입 정의 테스트 구현
- [x] 통합 테스트 구현(우선순위 확인)
- [x] 수동 테스트 실시(각 시나리오 확인)
- [x] 타입 체크·린트 실행

### Phase 6: 우선순위 로직 수정(2025-07-03 추가)

- [x] 요건 정의와 구현의 차이 조사
- [x] 우선순위 로직 문제 특정(Job을 건너뛰어 Query→Env로 조기 폴백)
- [x] 쌍 평가 방식으로 리팩터링
- [x] useInterviewConfig 훅 수정(getCookieConfig, getEnvConfig 구현)
- [x] 서버 사이드 interview-config.ts 수정
- [x] 전체 테스트 실행·확인(53개 테스트 통과)
- [x] TypeScript 타입 체크·ESLint 실행
- [x] Prettier 포맷 실행

## 작업 상세

### 1. 데이터베이스 스키마 설계

**추가할 필드**:

```prisma
model Job {
  // 기존 필드...

  // 신규 추가 필드
  interviewScene      String?   @db.VarChar(50)    // 'student' | 'career' | 'self_pr'
  interviewUrl        String?   @db.Text           // '/interview/trial' 등
  allowQueryOverride  Boolean   @default(true)     // 쿼리 파라미터 덮어쓰기 허용
}
```

**실행 예정 마이그레이션**:

- MySQL: `20250702_add_interview_config_to_jobs`
- PostgreSQL: `20250702_add_interview_config_to_jobs_pg`

### 2. 우선순위 로직 사양

```typescript
function getInterviewConfig(job: Job, queryParams: QueryParams) {
  // allowQueryOverride=false 이고 DB 설정이 있는 경우
  if (!job.allowQueryOverride && job.interviewScene) {
    if (queryParams.interview_scene && queryParams.interview_scene !== job.interviewScene) {
      // 에러 경고를 표시
      showWarning('QUERY_OVERRIDE_NOT_ALLOWED', {
        attemptedScene: queryParams.interview_scene,
        appliedScene: job.interviewScene,
      });
    }
    return { scene: job.interviewScene, url: job.interviewUrl };
  }

  // 일반 우선순위: 쿼리 → DB 설정 → 기본값
  return {
    scene: queryParams.interview_scene || job.interviewScene || DEFAULT_INTERVIEW_SCENE,
    url: queryParams.interview_url || job.interviewUrl || DEFAULT_INTERVIEW_URL,
  };
}
```

### 3. 조사 대상 파일

**변경 필수**:

- `prisma/schema.prisma`
- `src/components/contents/interview-setup/select-interviewer/hooks/use-select-interviewer.hook.ts`

**조사 필요**:

- `src/app/api/jobs/[jobCode]/route.ts` (추정)
- `src/types/interview-scene.ts`
- `src/middleware/save-query.ts`

**신규 작성 예정**:

- 마이그레이션 파일 (MySQL/PostgreSQL)
- 에러 표시 컴포넌트
- 테스트 파일 모음

### 4. 에러 응답 사양

```typescript
// allowQueryOverride=false일 때의 경고
{
  "warning": {
    "code": "QUERY_OVERRIDE_NOT_ALLOWED",
    "message": "이 구인에서는 URL 파라미터로 면접 설정을 변경할 수 없습니다",
    "details": {
      "attemptedScene": "career",
      "appliedScene": "self_pr"
    }
  }
}
```

### 5. 테스트 케이스 목록

**Unit Tests**:

- `allowQueryOverride=true`: 쿼리 파라미터 우선
- `allowQueryOverride=false`: DB 설정 우선
- DB 설정 없음: 기본값 적용
- 잘못된 값: 폴백 동작

**Integration Tests**:

- 실제 URL 전환에서의 우선순위 확인
- 에러 경고 표시 확인
- API 응답의 신규 필드 확인

## 실행 명령어

### 데이터베이스 관련

```bash
# Prisma 마이그레이션 생성
npx prisma migrate dev --name add_interview_config_to_jobs

# Prisma 클라이언트 재생성
npx prisma generate

# 타입 체크
npm run type-check
```

### 테스트 관련

```bash
# 단위 테스트 실행
npm run test -- src/components/contents/interview-setup/select-interviewer/hooks/use-select-interviewer.hook.test.ts

# 전체 테스트 실행
npm run test

# 린트·포맷
npm run lint
npm run format
```

## 완료 후 확인 사항

### 1. 호환성 체크

- [ ] 기존 쿼리 파라미터 동작 확인
- [ ] 기본값이 정상적으로 적용되는지 확인
- [ ] 신규 필드가 옵셔널인지 확인

### 2. 보안 체크

- [ ] `allowQueryOverride=false`일 때의 경고 표시 확인
- [ ] 잘못된 값에 대한 유효성 검사 확인
- [ ] 로그에 적절한 정보가 기록되는지 확인

### 3. 성능 체크

- [ ] 추가 필드가 API 응답 시간에 미치는 영향 확인
- [ ] 데이터베이스 쿼리 성능에 미치는 영향 확인

## 2025-07-03 우선순위 로직 수정 상세

### 문제 특정

**요건 정의의 우선순위**:
- `allowQueryOverride=true`: Query → Job → Env → Default
- `allowQueryOverride=false`: Job → Env → Default (Query 무시)

**구현되어 있던 우선순위(문제)**:
- `allowQueryOverride=true`: Query → Env → Default (Job을 건너뜀)
- 조기 폴백 문제: `getInterviewScene`/`getInterviewUrl`에서 Query→Env로 직접 폴백

### 해결 접근 방식

**쌍 평가 방식 채택**:
- `getCookieConfig()`: scene과 url이 둘 다 있는 경우에만 설정을 반환
- `getEnvConfig()`: scene과 url이 둘 다 있는 경우에만 설정을 반환  
- `getDefaultConfig()`: 반드시 설정을 반환
- 부분적인 설정은 무효로 취급

**수정된 로직**:
```typescript
// allowQueryOverride=true 인 경우: Cookie → Job → Env → Default
if (allowOverride) {
  return cookieConfig || jobConfig || envConfig || defaultConfig;
}

// allowQueryOverride=false 인 경우: Job → Env → Default(Cookie는 무시)
return jobConfig || envConfig || defaultConfig;
```

### 수정 파일

- `src/hooks/use-interview-config.ts`: 프런트엔드 통합 로직
- `src/libs/interview-config.ts`: 서버 사이드 통합 로직

### 검증 결과

- ✅ 전체 53개 테스트 통과
- ✅ TypeScript 타입 에러 없음
- ✅ ESLint 경고만 있음(기존 경고)
- ✅ 요건 정의대로의 우선순위 동작

## 비고

**중요한 제약**:

- 기존 쿼리 파라미터 동작은 변경하지 않는다
- 하위 호환성을 유지한다
- 기업 수준의 설정은 구현하지 않는다(향후 확장으로 보류)

**참고 링크**:

- 요건 정의서: `docs/requirements/20250702_interview-config-by-company-job.md`
- 기존 면접 설정 타입 정의: `src/types/interview-scene.ts`

**구현 완료일**: 2025-07-03
**최종 확인**: 모든 기능이 요건 정의대로 동작함을 확인 완료
