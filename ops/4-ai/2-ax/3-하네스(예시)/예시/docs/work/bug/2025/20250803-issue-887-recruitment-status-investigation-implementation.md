# Issue #887 조사·구현 제안: 모집 범위 제한을 통한 리포트 제출 상태 수정

## 📋 문제 개요

**Issue**: [#887](https://github.com/company1/app1-frontend/issues/887) 【company62 님】서로 다른 모집에서 planed로 하면 다른 것에도 영향이 감
**관련 Issue**: [#885](https://github.com/company1/app1-frontend/issues/885)

**문제**: 학생이 서로 다른 모집에서 리포트 제출 상태를 「제출 예정(planned)」으로 변경하면, 다른 모집의 리포트도 멋대로 「제출하지 않음(declined)」으로 변경된다.

## 🔍 근본 원인 분석

### 문제 코드 특정

**파일**: `src/app/api/interview-report/[sessionId]/submission-state/route.ts:179-190`

```typescript
// 다른 리포트를 declined로 변경하는 함수
async function setOtherReportsToDeclined(tx: any, userId: string, sessionId: string) {
  await tx.interviewReport.updateMany({
    where: {
      userId: userId,
      sessionId: { not: sessionId },  // ← 문제: jobId로 범위를 제한하지 않음
      deleted: false,
    },
    data: {
      reportSubmissionState: SUBMISSION_STATE.DECLINED,
    },
  });
}
```

### 현재의 동작 흐름

1. 학생이 A 모집의 리포트를 「제출 예정」으로 설정
2. API가 `setOtherReportsToDeclined`를 실행
3. **같은 사용자의 다른 모든 리포트**(B 모집, C 모집 포함)가 「제출하지 않음」으로 변경됨
4. 서로 다른 모집 사이에서 의도하지 않은 상태 변경이 발생

### 데이터베이스 구조 확인

**InterviewSession → InterviewReport 관계**:

```prisma
model InterviewSession {
  id             String          @id @default(uuid())
  userId         String          @map("user_id")
  jobId          String?         @map("job_id")  // ← 모집 식별용
  // ...
  interviewReports InterviewReport[]
}

model InterviewReport {
  userId                String                  @map("user_id")
  sessionId             String                  @unique @map("session_id")
  reportSubmissionState ReportSubmissionState   @default(planned)
  // ...
  interviewSession      InterviewSession        @relation(fields: [sessionId], references: [id])
}
```

**중요**: InterviewSession에 `jobId`가 있으며, 이것이 모집을 식별하는 키

## ⚖️ 업무 사양과의 대조

### 요건 정의 확인 (`docs/requirements/20250512_report-submission-feature.md`)

**기본 전제**:
- 기업에 제출하는 것은 면접 리포트 1건뿐(같은 모집 안에서)
- 동시에 「제출 예정」이 될 수 있는 것은 면접 1건뿐(같은 모집 안에서)

**현재 구현과의 차이**:
- ❌ 현재 구현: 전체 모집에서 1건만 「제출 예정」 가능
- ✅ 올바른 사양: **모집별**로 1건만 「제출 예정」 가능

## 🎯 구현 제안

### 기본 원칙
1. **모집 단위의 상태 관리**: 같은 모집 안의 리포트끼리만 서로 영향
2. **서로 다른 모집 간의 독립성**: 모집 A의 상태 변경이 모집 B에 영향을 주지 않음
3. **하위 호환성 유지**: 기존 데이터(jobId=null)의 동작을 유지

## 🔧 구체적인 수정 내용

### 1. `setOtherReportsToDeclined` 함수 수정

**파일**: `src/app/api/interview-report/[sessionId]/submission-state/route.ts`

```typescript
// 수정 전
async function setOtherReportsToDeclined(tx: any, userId: string, sessionId: string) {
  await tx.interviewReport.updateMany({
    where: {
      userId: userId,
      sessionId: { not: sessionId },
      deleted: false,
    },
    data: {
      reportSubmissionState: SUBMISSION_STATE.DECLINED,
    },
  });
}

// 수정 후
async function setOtherReportsToDeclined(tx: any, userId: string, sessionId: string) {
  // 대상 세션의 jobId를 조회
  const targetSession = await tx.interviewSession.findUnique({
    where: { id: sessionId },
    select: { jobId: true }
  });

  if (!targetSession) {
    throw new Error('Interview session not found');
  }

  // 같은 모집 안의 다른 리포트만 대상으로 한다
  await tx.interviewReport.updateMany({
    where: {
      userId: userId,
      sessionId: { not: sessionId },
      deleted: false,
      interviewSession: {
        jobId: targetSession.jobId  // 같은 jobId로만 제한
      }
    },
    data: {
      reportSubmissionState: SUBMISSION_STATE.DECLINED,
    },
  });
}
```

### 2. `findExistingSubmittedReport` 함수 수정

```typescript
// 수정 전
async function findExistingSubmittedReport(tx: any, userId: string, sessionId: string) {
  return await tx.interviewReport.findFirst({
    where: {
      userId: userId,
      reportSubmissionState: SUBMISSION_STATE.SUBMITTED,
      sessionId: { not: sessionId },
      deleted: false,
    },
  });
}

// 수정 후
async function findExistingSubmittedReport(tx: any, userId: string, sessionId: string) {
  // 대상 세션의 jobId를 조회
  const targetSession = await tx.interviewSession.findUnique({
    where: { id: sessionId },
    select: { jobId: true }
  });

  if (!targetSession) {
    return null;
  }

  // 같은 모집 안의 기존 submitted 리포트만 검색
  return await tx.interviewReport.findFirst({
    where: {
      userId: userId,
      reportSubmissionState: SUBMISSION_STATE.SUBMITTED,
      sessionId: { not: sessionId },
      deleted: false,
      interviewSession: {
        jobId: targetSession.jobId  // 같은 jobId로만 제한
      }
    },
  });
}
```

## 🧪 테스트 구현 계획

### 테스트 케이스 추가 (`route.test.ts`)

```typescript
describe('모집 범위 제한 테스트', () => {
  test('다른 모집의 리포트에는 영향을 주지 않는다', async () => {
    // 준비: 서로 다른 2개 모집의 리포트를 생성
    // 실행: 모집 A의 리포트를 planned로 변경
    // 검증: 모집 B의 리포트는 변경되지 않음
  });

  test('같은 모집 안에서는 기존대로 동작한다', async () => {
    // 준비: 같은 모집의 리포트를 여러 개 생성
    // 실행: 하나를 planned로 변경
    // 검증: 나머지는 declined로 변경됨
  });

  test('jobId가 null인 경우의 하위 호환성', async () => {
    // 준비: jobId=null인 리포트를 생성
    // 실행: 상태 변경
    // 검증: 기존 동작을 유지
  });
});
```

## 🔄 데이터 흐름

### 수정 후의 처리 흐름

```mermaid
graph TD
    A[PUT /submission-state] --> B[대상 session의 jobId 조회]
    B --> C[같은 jobId 안의 다른 리포트 검색]
    C --> D[상태 변경 실행]
    D --> E[같은 모집 안에만 영향]
```

### 범위 제한의 효과

| 수정 전 | 수정 후 |
|--------|--------|
| 사용자 전체에서 1건만 planned 가능 | 모집별로 1건만 planned 가능 |
| 다른 모집에 의도하지 않은 영향 | 모집 간 완전 독립 |

## ⚠️ 주의 사항과 리스크

### 예상 리스크

1. **성능 영향**
   - 추가 DB 쿼리(jobId 조회)가 발생
   - 영향도: 경미(단일 레코드 조회이므로)

2. **데이터 정합성**
   - jobId가 null인 기존 데이터의 처리
   - 대응: null끼리의 동작은 기존대로 유지

### 회피책

- **단계적 릴리스**: 한정 사용자 대상 선행 테스트
- **롤백 계획**: 문제 발생 시 즉시 복구 절차
- **모니터링 강화**: 오류 로그와 성능 지표

## 📊 기대 효과

### 직접 효과
- ✅ 서로 다른 모집 간의 의도하지 않은 상태 변경 방지
- ✅ company62 님 등 여러 모집에 지원한 사용자의 문제 해결
- ✅ 제출 상태 관리의 사용성 향상

### 간접 효과
- 🔒 데이터 정합성 향상
- 📈 사용자 신뢰도 향상
- 🛡️ 유사 버그 예방

## ⏱️ 구현 일정

| 단계 | 작업 내용 | 소요 시간 |
|----------|----------|----------|
| Phase 1 | 핵심 함수 수정 | 2시간 |
| Phase 2 | 테스트 구현 | 3시간 |
| Phase 3 | 통합 테스트·검증 | 2시간 |
| **합계** | **구현 완료** | **7시간** |

## 🚀 배포 계획

### 릴리스 절차
1. **개발 환경 테스트**: 전체 테스트 케이스 통과 확인
2. **스테이징 검증**: 실제 데이터로 동작 확인
3. **운영 배포**: 모니터링을 강화한 상태에서 릴리스
4. **사후 검증**: company62 님 등에서 동작 확인

## 📈 영향 범위 분석

### 수정 대상 파일

- `src/app/api/interview-report/[sessionId]/submission-state/route.ts`
- `src/app/api/interview-report/[sessionId]/submission-state/__tests__/route.test.ts`

### 영향을 받는 사용자

- 여러 모집에 지원한 사용자(company62 님 포함)
- 리포트 제출 상태를 변경한 적이 있는 사용자

## ⏰ 구현 우선순위

**우선순위**: 🔴 **긴급**
- 사용자의 업무에 직접 영향을 주는 중요한 버그
- 제출 예정이 멋대로 변경되는 문제는 사용성에 심각한 영향

## 🚀 다음 단계

1. **즉시 수정 구현**
   - `setOtherReportsToDeclined` 함수 수정
   - `findExistingSubmittedReport` 함수 수정
   
2. **테스트 구현**
   - 모집을 넘나드는 테스트 케이스 추가
   - 회귀 방지 테스트 구현

3. **검증과 릴리스**
   - 여러 모집에 지원한 사용자로 동작 확인
   - 단계적 릴리스 검토

---

**작성 일시**: 2025-08-03
**작성자**: Claude Code
**관련 Issue**: #887, #885