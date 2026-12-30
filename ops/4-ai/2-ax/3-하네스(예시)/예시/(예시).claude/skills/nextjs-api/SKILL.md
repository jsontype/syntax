---
name: nextjs-api
description: Next.js App Router API Route 설계 가이드라인. 새 API 엔드포인트 작성, Route Handler 구현, Prisma 쿼리, 에러 핸들링 시 자동으로 사용. API 개발, 백엔드 구현, RESTful 설계에 관한 질문으로 발동.
allowed-tools: Read, Grep, Glob, Bash(npm:*)
---

# Next.js App Router API Design Skill

이 Skill 은 app1 프로젝트의 Next.js App Router Route Handlers(API Routes) 설계·구현 가이드라인을 제공합니다.

## Quick Start

1. 엔드포인트 경로 설계를 결정
2. `app/api/` 아래에 `route.ts` 를 작성
3. RouteParams 타입을 정의(동적 라우트인 경우)
4. HTTP 메서드(GET, POST, PUT, DELETE)를 익스포트
5. Prisma 로 데이터베이스 접근
6. 에러 핸들링 구현

## 아키텍처 개요

이 프로젝트는 **RESTful API** 설계를 채택하고, Next.js App Router 의 Route Handlers 로 구현하고 있습니다.

### 디렉터리 구조

```
src/app/api/
├── companies/
│   └── [companyCode]/
│       ├── jobs/
│       │   ├── route.ts                    # GET: 구인 목록
│       │   └── [jobCode]/
│       │       ├── route.ts                # GET/PUT: 구인 상세
│       │       ├── ats-config/
│       │       │   └── route.ts            # GET/POST/PUT/DELETE: ATS 설정
│       │       ├── interview-config/
│       │       │   └── route.ts            # 면접 설정
│       │       └── users/
│       │           ├── route.ts            # 사용자 목록
│       │           └── [userId]/
│       │               └── route.ts        # 사용자 상세
│       └── interview-sections/
│           └── route.ts                    # 면접 섹션
└── interview-sessions/
    └── [sessionId]/
        ├── route.ts                        # 세션 상세
        ├── feedback-report/
        │   └── ...
        └── interview-report/
            └── ...
```

### 기술 스택

- **Next.js 15+**: App Router (Route Handlers)
- **Prisma**: ORM / 데이터베이스 접근
- **TypeScript**: 타입 안전한 구현

## 기본 패턴

### Route Handler 의 기본 구조

```typescript
import { NextRequest, NextResponse } from 'next/server';
import { prisma } from '@/libs/prisma';

type RouteParams = {
  params: Promise<{ companyCode: string; jobCode: string }>;
};

/**
 * GET /api/companies/[companyCode]/jobs/[jobCode]
 * 지정한 구인의 상세를 취득
 */
export async function GET(request: NextRequest, { params }: RouteParams) {
  try {
    const { companyCode, jobCode } = await params;

    if (!companyCode || !jobCode) {
      return NextResponse.json(
        { error: 'Company code and job code are required' },
        { status: 400 }
      );
    }

    const job = await prisma.job.findFirst({
      where: {
        companyCode: companyCode,
        code: jobCode,
        deleted: false,
      },
      select: {
        id: true,
        code: true,
        title: true,
        // ... 필요한 필드
      },
    });

    if (!job) {
      return NextResponse.json({ error: 'Job not found' }, { status: 404 });
    }

    return NextResponse.json(job);
  } catch (error) {
    console.error('Error fetching job:', error);
    return NextResponse.json({ error: 'Internal server error' }, { status: 500 });
  }
}
```

## HTTP 메서드 규약

| 메서드 | 용도 | 성공 시 상태 | 비고 |
|---------|------|-----------------|------|
| GET | 리소스 취득 | 200 | 목록·상세 |
| POST | 리소스 작성 | 201 | 신규 작성 |
| PUT | 리소스 갱신 | 200 | 전체 갱신 |
| PATCH | 부분 갱신 | 200 | 일부 필드 갱신 |
| DELETE | 리소스 삭제 | 200 | 논리 삭제 권장 |

## 에러 응답 형식

```typescript
// 표준 에러 응답
{ error: '에러 메시지' }

// 상태 코드
// 400: Bad Request(파라미터 부정)
// 401: Unauthorized(인증 에러)
// 403: Forbidden(권한 에러)
// 404: Not Found(리소스 없음)
// 409: Conflict(중복 등)
// 500: Internal Server Error(서버 에러)
```

## 논리 삭제 패턴

```typescript
// 취득 시: deleted: false 로 필터링
const job = await prisma.job.findFirst({
  where: {
    id: jobId,
    deleted: false,  // 논리 삭제되지 않은 것만
  },
});

// 삭제 시: deleted 와 deletedAt 을 갱신
await prisma.job.update({
  where: { id: jobId },
  data: {
    deleted: true,
    deletedAt: new Date(),
  },
});
```

## 상세 가이드라인

상세한 규약과 패턴은 다음을 참조:

- [conventions.md](conventions.md) - 전체 규약 목록
- [testing.md](testing.md) - Route Handler 와 server 처리의 테스트

## Examples

### 새 API 엔드포인트를 만들 때

```bash
# 1. 디렉터리 작성
mkdir -p src/app/api/companies/[companyCode]/new-feature

# 2. route.ts 작성
touch src/app/api/companies/[companyCode]/new-feature/route.ts
```

### 구현 체크리스트

- [ ] RouteParams 타입을 정의(동적 라우트인 경우)
- [ ] JSDoc 으로 엔드포인트를 문서화
- [ ] 파라미터 검증
- [ ] Prisma 의 select 로 응답 필드를 명시
- [ ] 논리 삭제 필터링(`deleted: false`)
- [ ] try-catch 로 에러 핸들링
- [ ] console.error 로 에러 로그 출력
- [ ] 적절한 HTTP 상태 코드를 반환
- [ ] route / libs 의 테스트를 [testing.md](testing.md) 에 따라 작성했다(where 를 검증하고, select / include 를 그대로 베끼지 않는다)
