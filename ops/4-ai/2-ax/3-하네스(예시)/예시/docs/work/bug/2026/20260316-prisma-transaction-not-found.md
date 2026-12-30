# Prisma Transaction Not Found 에러

## 발생 일시
2026-03-16 03:57 UTC

## 에러 내용
```
Error creating reportSubmissionState: PrismaClientKnownRequestError:
Invalid `prisma.interviewReport.create()` invocation:
Transaction API error: Transaction not found. Transaction ID is invalid,
refers to an old closed transaction Prisma doesn't have information about anymore,
or was obtained before disconnecting.
```

## 증상
- `interviewReport`가 생성되지 않는다
- `dialogue_evaluation`도 존재하지 않는다
- `interview_sessions`는 정상적으로 존재

## 근본 원인

**Prisma 싱글턴 클라이언트에 대해 각 API 라우트의 `finally` 블록에서 `prisma.$disconnect()`를 호출하고 있다.**

### 발생 메커니즘

1. `src/libs/prisma.ts`에 PrismaClient가 싱글턴으로 정의돼 있다
2. 모든 API 라우트가 같은 인스턴스를 공유
3. 요청 A가 `$transaction`을 실행하는 중에 요청 B가 완료
4. 요청 B의 `finally` 블록에서 `prisma.$disconnect()`가 호출된다
5. 싱글턴의 공유 커넥션 풀이 **전부 폐기**된다
6. 요청 A의 트랜잭션이 무효화 → "Transaction not found" 에러

### 에러 발생 지점

`src/app/api/jobs/[jobId]/sessions/[sessionId]/interview-reports/submission-state/route.ts`
- POST handler (line 55): `prisma.$transaction()` 안에서 `interviewReport.create()` 실행
- finally (line 111): `await prisma.$disconnect()` ← 문제 지점

## 영향 범위

`prisma.$disconnect()`가 싱글턴에 대해 호출되는 지점: **16개 파일, 20곳 이상**

| 파일 | 줄 |
|---------|-----|
| `src/app/api/jobs/[jobId]/sessions/[sessionId]/interview-reports/submission-state/route.ts` | 36, 111, 198 |
| `src/app/api/companies/[companyCode]/jobs/[jobCode]/route.ts` | 177 |
| `src/app/api/companies/[companyCode]/jobs/route.ts` | 77 |
| `src/app/api/companies/[companyCode]/route.ts` | 55 |
| `src/app/api/feedback-reports/users/[userId]/jobs/[jobId]/route.ts` | 89 |
| `src/app/api/feedback-reports/users/[userId]/route.ts` | 48 |
| `src/app/api/feedback/[sessionId]/report-status/route.ts` | 38, 64 |
| `src/app/api/feedback/[sessionId]/session-evaluation-states/route.ts` | 34 |
| `src/app/api/feedback/[sessionId]/session-evaluation/route.ts` | 66 |
| `src/app/api/feedback/[sessionId]/messages/route.ts` | 34 |
| `src/app/api/users/[userId]/jobs/[jobId]/interview-sessions/route.ts` | 114 |
| `src/app/api/auth/signup/route.ts` | 126 |
| `src/app/api/interview-report/[sessionId]/interview-summary-states/route.ts` | 42 |
| `src/app/api/interview-report/[sessionId]/interview-summary/route.ts` | 79 |
| `src/app/api/interview-report/[sessionId]/interview-summary/report-status/route.ts` | 44 |
| `src/libs/interview-config.ts` | 145 |
| `src/app/api/healthcheck/route.ts` | 8 |

## 변경이 필요 없는 파일(자체 PrismaClient 사용)

다음은 `new PrismaClient()`로 자체 인스턴스를 만들고 있어 `$disconnect()`가 올바르다:
- `src/services/batch/auto-submission.ts` — 스탠드얼론 배치 스크립트
- `src/services/ats/ats1/webhook.ts` — 자체 인스턴스
- `src/services/ats/ats1/file-upload.ts` — 자체 인스턴스
- `src/services/ats/ats2/webhook.ts` — 자체 인스턴스

## 이미 수정된 올바른 패턴

`src/app/api/users/[userId]/jobs/[jobId]/route.ts` (lines 117-119)에는 이미 올바른 패턴이 있다:
```typescript
} finally {
    // 공유 인스턴스이므로 disconnect하지 않는다
}
```

## 수정 방침

싱글턴을 사용하는 모든 지점에서 `finally { await prisma.$disconnect(); }`를 삭제한다.

```typescript
// 수정 전
} finally {
    await prisma.$disconnect();
}

// 수정 후: finally 블록 통째로 삭제
```

### 추가 수정
- `src/app/api/healthcheck/route.ts`: `$connect()`와 `$disconnect()`를 모두 삭제
- `src/libs/interview-config.ts`: `new PrismaClient()`를 싱글턴 import로 변경
- 테스트 3개 파일: `$disconnect`의 어서션과 mock 정의 삭제

### 테스트 갱신 대상
- `src/app/api/companies/[companyCode]/jobs/[jobCode]/__tests__/route.test.ts`
- `src/app/api/companies/[companyCode]/jobs/__tests__/route.test.ts`
- `src/app/api/companies/[companyCode]/__tests__/route.test.ts`
