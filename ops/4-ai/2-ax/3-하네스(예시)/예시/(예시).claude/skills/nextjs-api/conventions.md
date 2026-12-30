# Next.js App Router API Conventions

이 문서는 app1 프로젝트의 Next.js App Router API Routes 상세 규약을 정의합니다.

## 1. URL 설계 규약

### 1.1 리소스 지향 설계

- **URL 은 리소스(명사)를 표현한다**
  - ✅ 좋은 예: `/api/users/123` - ID 123 의 사용자 리소스
  - ❌ 나쁜 예: `/api/getUser/123` - 동사를 포함한 URL

- **리소스의 계층 구조를 명확히 한다**
  - ✅ 좋은 예: `/api/users/123/interviews/456`
  - ❌ 나쁜 예: `/api/getUserInterview/123/456`

- **ID 를 사용하는 경우 리소스명은 복수형으로 한다**
  - ✅ 좋은 예: `/api/users/123` - users 컬렉션에서 ID 123 을 취득
  - ❌ 나쁜 예: `/api/user/123` - 단수형은 피한다

- **데이터 취득 계층과 URL 계층을 일치시킨다**
  - 실제 데이터 모델이 `interviewSession` → `feedbackReport` → `dialogueEvaluation` 인 경우
  - ✅ 좋은 예: `/api/interview-sessions/123/feedback-report/dialogue-evaluation`
  - ❌ 나쁜 예: `/api/feedback/123/messages` - 계층 구조가 불명확

### 1.2 중첩 구조 제한

- **최대 3계층까지**로 제한한다
- 깊은 중첩이 필요하면 독립 엔드포인트를 검토한다

```
# ❌ 피해야 할 패턴(4계층 이상)
/api/companies/123/jobs/456/users/789/interviews/101/reports

# ✅ 권장 대안
/api/interview-reports?sessionId=101
/api/interviews/101/reports
```

## 2. 파일 구조 규약

### 2.1 디렉터리 구조

```
# RESTful 리소스 설계
src/app/api/
├── {resources}/                    # 복수형(companies, jobs, users)
│   ├── route.ts                    # 목록 조작(GET: 목록, POST: 작성)
│   └── [{resourceId}]/             # 동적 세그먼트
│       ├── route.ts                # 개별 조작(GET, PUT, DELETE)
│       └── {sub-resources}/        # 중첩 리소스
│           └── route.ts
```

### 2.2 명명 규칙

```
# 디렉터리: kebab-case
interview-sessions/
feedback-report/
ats-config/

# 동적 세그먼트: camelCase in brackets
[companyCode]/
[jobCode]/
[sessionId]/
[userId]/

# 파일: 항상 route.ts
route.ts
```

libs / utils / types 의 파일과 디렉터리도 kebab-case 로 한다.

```
# 유틸리티
helper-name.ts               # 헬퍼 함수
helper-name.test.ts          # 헬퍼 테스트

# 서버 전용(Prisma·env 를 사용)
<resource>.server.ts         # 작성법은 §12

# 타입 정의
types.ts                     # 로컬 타입 정의
index.ts                     # 공개 타입 정의
```

```bash
# NG: camelCase
helperName.ts

# NG: PascalCase directories
InterviewSessions/

# OK: kebab-case throughout
interview-sessions/
helper-name.ts
```

## 3. Route Handler 구조 규약

### 3.1 Import 순서

```typescript
// 1. Next.js
import { NextResponse, type NextRequest } from 'next/server';

// 2. External libraries
import { Storage } from '@google-cloud/storage';

// 3. Internal absolute imports (@/)
import { prisma } from '@/libs/prisma';

// 4. Relative imports
import { helperName } from './helper-name';

// 5. Types (필요한 경우)
import type { Job, Company } from '@prisma/client';
```

### 3.2 RouteParams 타입 정의

```typescript
// 동적 라우트의 경우 반드시 타입을 정의
type RouteParams = {
  params: Promise<{ companyCode: string; jobCode: string }>;
};

// 단일 파라미터의 경우
type RouteParams = {
  params: Promise<{ sessionId: string }>;
};

// 인라인 정의도 가능(단순한 경우)
export async function GET(
  request: NextRequest,
  { params }: { params: Promise<{ id: string }> },
) {
  // ...
}
```

### 3.3 함수 시그니처

```typescript
/**
 * [METHOD] /api/path/to/endpoint
 * 엔드포인트 설명
 */
export async function GET(request: NextRequest, { params }: RouteParams) {
  // 구현
}

export async function POST(request: NextRequest, { params }: RouteParams) {
  // 구현
}

export async function PUT(request: NextRequest, { params }: RouteParams) {
  // 구현
}

export async function DELETE(request: NextRequest, { params }: RouteParams) {
  // 구현
}
```

## 4. 파라미터 처리 규약

### 4.1 경로 파라미터 취득

```typescript
export async function GET(request: NextRequest, { params }: RouteParams) {
  // params 는 Promise 이므로 await 가 필요
  const { companyCode, jobCode } = await params;

  // 검증
  if (!companyCode || !jobCode) {
    return NextResponse.json(
      { error: 'Company code and job code are required' },
      { status: 400 }
    );
  }

  // 처리 계속
}
```

### 4.2 요청 바디 취득

```typescript
export async function POST(request: NextRequest, { params }: RouteParams) {
  const { companyCode, jobCode } = await params;
  const body = await request.json();

  // 바디 검증
  if (body.daysAfterMax === undefined || body.daysAfterDefault === undefined) {
    return NextResponse.json(
      { error: 'daysAfterMax and daysAfterDefault are required' },
      { status: 400 }
    );
  }

  // 타입 검증
  if (
    typeof body.daysAfterMax !== 'number' ||
    typeof body.daysAfterDefault !== 'number' ||
    body.daysAfterMax < 0 ||
    body.daysAfterDefault < 0 ||
    !Number.isInteger(body.daysAfterMax) ||
    !Number.isInteger(body.daysAfterDefault)
  ) {
    return NextResponse.json(
      { error: 'daysAfterMax and daysAfterDefault must be non-negative integers' },
      { status: 400 }
    );
  }

  // 처리 계속
}
```

### 4.3 쿼리 파라미터 취득

```typescript
export async function GET(request: NextRequest, { params }: RouteParams) {
  const { searchParams } = new URL(request.url);
  const page = parseInt(searchParams.get('page') || '1', 10);
  const limit = parseInt(searchParams.get('limit') || '20', 10);
  const search = searchParams.get('search') || '';

  // 처리 계속
}
```

### 4.4 쿼리 파라미터 사용 지침

쿼리 파라미터는 다음 용도로 사용한다:

- **필터링**: `?status=active&category=engineer`
- **정렬**: `?sort=createdAt&order=desc`
- **페이지네이션**: `?page=2&limit=20`
- **검색**: `?search=keyword`

**주의**: 리소스의 동작 변경에는 쿼리 파라미터를 사용하지 않는다

## 5. Prisma 쿼리 규약

### 5.1 SELECT 명시

```typescript
// OK: 필요한 필드를 명시적으로 select
const job = await prisma.job.findFirst({
  where: { id: jobId, deleted: false },
  select: {
    id: true,
    code: true,
    title: true,
    description: true,
    isActive: true,
    createdAt: true,
    updatedAt: true,
    company: {
      select: {
        id: true,
        code: true,
        name: true,
      },
    },
  },
});

// NG: select 없이 전체 필드 취득(불필요한 데이터가 포함될 수 있음)
const job = await prisma.job.findFirst({
  where: { id: jobId },
});
```

### 5.2 논리 삭제 필터링

```typescript
// 취득 시에는 항상 deleted: false 를 포함한다
const jobs = await prisma.job.findMany({
  where: {
    companyCode: companyCode,
    deleted: false,  // 필수
  },
  orderBy: {
    createdAt: 'desc',
  },
});
```

### 5.3 릴레이션 취득

```typescript
const job = await prisma.job.findFirst({
  where: { id: jobId, deleted: false },
  select: {
    id: true,
    code: true,
    // 1대1 릴레이션
    company: {
      select: {
        id: true,
        code: true,
        name: true,
      },
    },
    // 1대1 릴레이션(nullable)
    usagePeriod: {
      select: {
        startDate: true,
        endDate: true,
      },
    },
    // 1대다 릴레이션
    users: {
      where: { deleted: false },
      select: {
        id: true,
        name: true,
      },
    },
  },
});
```

### 5.4 Upsert 패턴

```typescript
// 기존 레코드가 있으면 갱신, 없으면 작성
await prisma.jobAtsConfig.upsert({
  where: { jobId: existingJob.id },
  update: {
    daysAfterMax,
    daysAfterDefault,
    deleted: false,
    deletedAt: null,
  },
  create: {
    jobId: existingJob.id,
    jobCode: existingJob.code,
    daysAfterMax,
    daysAfterDefault,
  },
});
```

### 5.5 Select 공통화(상수화)

같은 select 를 여러 곳에서 사용하는 경우는 상수로 정의해 중복을 없앤다.

```typescript
// OK: 상수로 정의
const JOB_SELECT = {
  id: true,
  code: true,
  companyId: true,
  companyCode: true,
  title: true,
  description: true,
  isActive: true,
  createdAt: true,
  updatedAt: true,
  company: {
    select: {
      id: true,
      code: true,
      name: true,
    },
  },
  usagePeriod: {
    select: {
      startDate: true,
      endDate: true,
    },
  },
} as const;

// GET 과 PUT 에서 공통 이용
export async function GET(_request: NextRequest, { params }: RouteParams) {
  const job = await prisma.job.findFirst({
    where: { ... },
    select: JOB_SELECT,
  });
  return NextResponse.json(job);
}

export async function PUT(request: NextRequest, { params }: RouteParams) {
  // ... 갱신 처리
  const result = await prisma.job.findFirst({
    where: { id: existingJob.id },
    select: JOB_SELECT,
  });
  return NextResponse.json(result);
}

// NG: 같은 select 를 여러 곳에 복붙
export async function GET(...) {
  const job = await prisma.job.findFirst({
    select: { id: true, code: true, ... },  // 중복
  });
}

export async function PUT(...) {
  const result = await prisma.job.findFirst({
    select: { id: true, code: true, ... },  // 중복
  });
}
```

## 6. 응답 규약

### 6.1 성공 응답

```typescript
// GET: 단일 리소스
return NextResponse.json(job);

// GET: 목록
return NextResponse.json(jobs);

// POST: 작성 성공(201)
return NextResponse.json(createdResource, { status: 201 });

// PUT/PATCH: 갱신 성공
return NextResponse.json(updatedResource);

// DELETE: 삭제 성공
return NextResponse.json({ message: 'Resource deleted successfully' });
```

### 6.2 에러 응답

```typescript
// 400: Bad Request
return NextResponse.json(
  { error: 'Company code and job code are required' },
  { status: 400 }
);

// 404: Not Found
return NextResponse.json(
  { error: 'Job not found' },
  { status: 404 }
);

// 409: Conflict
return NextResponse.json(
  { error: 'ATS config already exists for this job' },
  { status: 409 }
);

// 500: Internal Server Error
return NextResponse.json(
  { error: 'Internal server error' },
  { status: 500 }
);
```

## 7. 에러 핸들링 규약

### 7.1 표준 패턴

```typescript
export async function GET(request: NextRequest, { params }: RouteParams) {
  try {
    const { companyCode, jobCode } = await params;

    // 파라미터 검증
    if (!companyCode || !jobCode) {
      return NextResponse.json(
        { error: 'Company code and job code are required' },
        { status: 400 }
      );
    }

    // 리소스 존재 확인
    const job = await prisma.job.findFirst({
      where: { companyCode, code: jobCode, deleted: false },
    });

    if (!job) {
      return NextResponse.json({ error: 'Job not found' }, { status: 404 });
    }

    // 처리
    return NextResponse.json(job);

  } catch (error) {
    // 에러 로그(컨텍스트 포함)
    console.error('Error fetching job:', error);

    // 범용 에러 응답
    return NextResponse.json(
      { error: 'Internal server error' },
      { status: 500 }
    );
  }
}
```

### 7.2 에러 로그의 컨텍스트

```typescript
// OK: 어떤 조작에서 에러가 발생했는지 명확
console.error('Error fetching job:', error);
console.error('Error creating ATS config:', error);
console.error('Error updating job:', error);
console.error('Error deleting ATS config:', error);

// NG: 컨텍스트 없음
console.error(error);
console.error('Error:', error);
```

## 8. CRUD 구현 패턴

### 8.1 목록 취득(GET)

```typescript
export async function GET(
  request: NextRequest,
  { params }: { params: Promise<{ companyCode: string }> },
) {
  try {
    const { companyCode } = await params;

    if (!companyCode) {
      return NextResponse.json(
        { error: 'Company code is required' },
        { status: 400 }
      );
    }

    const jobs = await prisma.job.findMany({
      where: {
        companyCode: companyCode,
        deleted: false,
      },
      select: {
        id: true,
        code: true,
        title: true,
        isActive: true,
        createdAt: true,
        updatedAt: true,
      },
      orderBy: {
        createdAt: 'desc',
      },
    });

    return NextResponse.json(jobs);
  } catch (error) {
    console.error('Error fetching jobs:', error);
    return NextResponse.json({ error: 'Internal server error' }, { status: 500 });
  }
}
```

### 8.2 페이지네이션 포함 목록 취득(GET)

```typescript
export async function GET(
  request: NextRequest,
  { params }: { params: Promise<{ companyCode: string }> },
) {
  try {
    const { companyCode } = await params;
    const { searchParams } = new URL(request.url);

    // 페이지네이션 파라미터
    const page = parseInt(searchParams.get('page') || '1', 10);
    const limit = parseInt(searchParams.get('limit') || '20', 10);
    const skip = (page - 1) * limit;

    if (!companyCode) {
      return NextResponse.json(
        { error: 'Company code is required' },
        { status: 400 }
      );
    }

    const where = {
      companyCode: companyCode,
      deleted: false,
    };

    // 병렬로 데이터 취득과 건수 취득
    const [jobs, total] = await Promise.all([
      prisma.job.findMany({
        where,
        select: {
          id: true,
          code: true,
          title: true,
          isActive: true,
          createdAt: true,
          updatedAt: true,
        },
        orderBy: { createdAt: 'desc' },
        skip,
        take: limit,
      }),
      prisma.job.count({ where }),
    ]);

    return NextResponse.json({
      data: jobs,
      pagination: {
        page,
        limit,
        total,
        totalPages: Math.ceil(total / limit),
      },
    });
  } catch (error) {
    console.error('Error fetching jobs:', error);
    return NextResponse.json({ error: 'Internal server error' }, { status: 500 });
  }
}
```

### 8.3 상세 취득(GET)

```typescript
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
        // ... 상세 필드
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

### 8.4 작성(POST)

```typescript
export async function POST(request: NextRequest, { params }: RouteParams) {
  try {
    const { companyCode, jobCode } = await params;
    const body = await request.json();

    // 파라미터 검증
    if (!companyCode || !jobCode) {
      return NextResponse.json(
        { error: 'Company code and job code are required' },
        { status: 400 }
      );
    }

    // 바디 검증
    if (body.requiredField === undefined) {
      return NextResponse.json(
        { error: 'requiredField is required' },
        { status: 400 }
      );
    }

    // 부모 리소스 존재 확인
    const job = await prisma.job.findFirst({
      where: { companyCode, code: jobCode, deleted: false },
    });

    if (!job) {
      return NextResponse.json({ error: 'Job not found' }, { status: 404 });
    }

    // 중복 체크(필요한 경우)
    const existing = await prisma.someModel.findFirst({
      where: { jobId: job.id, deleted: false },
    });

    if (existing) {
      return NextResponse.json(
        { error: 'Resource already exists' },
        { status: 409 }
      );
    }

    // 작성
    const created = await prisma.someModel.create({
      data: {
        jobId: job.id,
        // ... 다른 필드
      },
      select: {
        id: true,
        // ... 반환 필드
      },
    });

    return NextResponse.json(created, { status: 201 });
  } catch (error) {
    console.error('Error creating resource:', error);
    return NextResponse.json({ error: 'Internal server error' }, { status: 500 });
  }
}
```

### 8.5 갱신(PUT)

```typescript
export async function PUT(request: NextRequest, { params }: RouteParams) {
  try {
    const { companyCode, jobCode } = await params;
    const body = await request.json();

    if (!companyCode || !jobCode) {
      return NextResponse.json(
        { error: 'Company code and job code are required' },
        { status: 400 }
      );
    }

    // 갱신 대상 존재 확인
    const existing = await prisma.job.findFirst({
      where: { companyCode, code: jobCode, deleted: false },
    });

    if (!existing) {
      return NextResponse.json({ error: 'Job not found' }, { status: 404 });
    }

    // 갱신
    const updated = await prisma.job.update({
      where: { id: existing.id },
      data: {
        title: body.title,
        isActive: body.isActive,
        // ... 갱신 필드
      },
      select: {
        id: true,
        // ... 반환 필드
      },
    });

    return NextResponse.json(updated);
  } catch (error) {
    console.error('Error updating job:', error);
    return NextResponse.json({ error: 'Internal server error' }, { status: 500 });
  }
}
```

### 8.6 삭제(DELETE)- 논리 삭제

```typescript
export async function DELETE(request: NextRequest, { params }: RouteParams) {
  try {
    const { companyCode, jobCode } = await params;

    if (!companyCode || !jobCode) {
      return NextResponse.json(
        { error: 'Company code and job code are required' },
        { status: 400 }
      );
    }

    // 삭제 대상 존재 확인
    const existing = await prisma.someModel.findFirst({
      where: { /* 조건 */, deleted: false },
    });

    if (!existing) {
      return NextResponse.json({ error: 'Resource not found' }, { status: 404 });
    }

    // 논리 삭제
    await prisma.someModel.update({
      where: { id: existing.id },
      data: {
        deleted: true,
        deletedAt: new Date(),
      },
    });

    return NextResponse.json({ message: 'Resource deleted successfully' });
  } catch (error) {
    console.error('Error deleting resource:', error);
    return NextResponse.json({ error: 'Internal server error' }, { status: 500 });
  }
}
```

## 9. 검증 규약

### 9.1 수치 검증

```typescript
// 0 이상 정수 검증
if (
  typeof body.value !== 'number' ||
  body.value < 0 ||
  !Number.isInteger(body.value)
) {
  return NextResponse.json(
    { error: 'value must be a non-negative integer' },
    { status: 400 }
  );
}
```

### 9.2 문자열 검증

```typescript
// 필수 문자열
if (!body.title || typeof body.title !== 'string') {
  return NextResponse.json(
    { error: 'title is required and must be a string' },
    { status: 400 }
  );
}

// 글자 수 제한
if (body.title.length > 100) {
  return NextResponse.json(
    { error: 'title must be 100 characters or less' },
    { status: 400 }
  );
}
```

### 9.3 날짜 검증

```typescript
// 날짜 문자열을 파싱
const startDate = new Date(body.startDate);
const endDate = new Date(body.endDate);

// 유효한 날짜인지 체크
if (isNaN(startDate.getTime()) || isNaN(endDate.getTime())) {
  return NextResponse.json(
    { error: 'Invalid date format' },
    { status: 400 }
  );
}

// 날짜 순서 체크
if (startDate > endDate) {
  return NextResponse.json(
    { error: 'startDate must be before endDate' },
    { status: 400 }
  );
}
```

## 10. JSDoc 규약

### 10.1 엔드포인트 문서

```typescript
/**
 * GET /api/companies/[companyCode]/jobs/[jobCode]
 * 지정한 구인의 상세를 취득
 */
export async function GET(request: NextRequest, { params }: RouteParams) {
  // ...
}

/**
 * POST /api/companies/[companyCode]/jobs/[jobCode]/ats-config
 * Job 의 ATS 설정을 신규 작성
 */
export async function POST(request: NextRequest, { params }: RouteParams) {
  // ...
}

/**
 * PUT /api/companies/[companyCode]/jobs/[jobCode]/ats-config
 * Job 의 ATS 설정을 갱신
 */
export async function PUT(request: NextRequest, { params }: RouteParams) {
  // ...
}

/**
 * DELETE /api/companies/[companyCode]/jobs/[jobCode]/ats-config
 * Job 의 ATS 설정을 논리 삭제
 */
export async function DELETE(request: NextRequest, { params }: RouteParams) {
  // ...
}
```

## 11. 헬퍼 함수 규약

### 11.1 검증과 갱신 처리의 분리

복잡한 갱신 처리에서는 검증 함수와 갱신 함수를 분리해 책무를 명확히 한다.

```typescript
type ValidationError = { error: string };

// 검증 함수(동기)
function validateUsagePeriod(usagePeriod: UsagePeriodInput): ValidationError | null {
  const startDate = new Date(usagePeriod.startDate);
  const endDate = new Date(usagePeriod.endDate);

  if (isNaN(startDate.getTime()) || isNaN(endDate.getTime())) {
    return { error: 'Invalid date format for usagePeriod' };
  }

  if (endDate < startDate) {
    return { error: 'endDate must be after startDate' };
  }

  return null;
}

// 갱신 함수(비동기)
async function updateUsagePeriod(jobId: string, usagePeriod: UsagePeriodInput): Promise<void> {
  const startDate = new Date(usagePeriod.startDate);
  const endDate = new Date(usagePeriod.endDate);

  await prisma.usagePeriod.update({
    where: { jobId },
    data: { startDate, endDate },
  });
}
```

### 11.2 검증 우선 갱신 패턴

PUT/POST 에서는 **검증을 먼저 실행**한 뒤 DB 갱신을 수행한다. 이를 통해 검증 에러 시 데이터가 어중간하게 갱신되는 것을 막는다.

```typescript
export async function PUT(request: NextRequest, { params }: RouteParams) {
  try {
    const { companyCode, jobCode } = await params;
    const body = await request.json();

    // 1. 파라미터 검증
    if (!companyCode || !jobCode) {
      return NextResponse.json({ error: 'Company code and job code are required' }, { status: 400 });
    }

    // 2. 바디 검증(갱신 전에 실행)
    if (body.usagePeriod) {
      const usagePeriodError = validateUsagePeriod(body.usagePeriod);
      if (usagePeriodError) {
        return NextResponse.json(usagePeriodError, { status: 400 });
      }
    }

    if (body.atsConfig !== undefined) {
      const atsConfigError = validateAtsConfig(body.atsConfig);
      if (atsConfigError) {
        return NextResponse.json(atsConfigError, { status: 400 });
      }
    }

    // 3. 존재 확인
    const existingJob = await prisma.job.findFirst({
      where: { companyCode, code: jobCode, deleted: false },
    });

    if (!existingJob) {
      return NextResponse.json({ error: 'Job not found' }, { status: 404 });
    }

    // 4. 갱신 처리(검증 통과 후)
    await prisma.job.update({
      where: { id: existingJob.id },
      data: { title: body.title, isActive: body.isActive },
    });

    if (body.usagePeriod) {
      await updateUsagePeriod(existingJob.id, body.usagePeriod);
    }

    if (body.atsConfig !== undefined) {
      await updateAtsConfig(existingJob.id, existingJob.code, body.atsConfig);
    }

    // 5. 결과 반환
    const result = await prisma.job.findFirst({
      where: { id: existingJob.id },
      select: JOB_SELECT,
    });

    return NextResponse.json(result);
  } catch (error) {
    console.error('Error updating job:', error);
    return NextResponse.json({ error: 'Internal server error' }, { status: 500 });
  }
}
```

### 11.3 ValidationError 타입 통일

에러 응답 형식을 통일하기 위해 `ValidationError` 타입을 사용한다.

```typescript
// 타입 정의
type ValidationError = { error: string };

// 검증 함수의 반환값
function validateSomething(input: SomeInput): ValidationError | null {
  if (!isValid(input)) {
    return { error: 'Validation failed' };
  }
  return null;
}

// 사용 부분
const error = validateSomething(body.something);
if (error) {
  return NextResponse.json(error, { status: 400 });
}
```

## 12. 서버 사이드 공유 함수 규약

### 12.1 libs/*.server.ts 패턴

prefetch 와 API 라우트 양쪽에서 호출할 수 있도록 Prisma 쿼리 로직을 `src/libs/{resource}.server.ts` 로 분리한다. `server.ts` 접미사로 서버 전용임을 명시한다.

```typescript
// src/libs/jobs.server.ts — 서버 공유 함수의 예
import { prisma } from '@/libs/prisma';
import type { Job } from '@/types/job';

// SELECT 상수도 이 파일에서 정의·익스포트
export const JOB_SELECT = {
  id: true,
  code: true,
  companyId: true,
  companyCode: true,
  title: true,
  description: true,
  isActive: true,
  createdAt: true,
  updatedAt: true,
  company: {
    select: {
      id: true,
      code: true,
      name: true,
    },
  },
} as const;

/**
 * 기업의 모집 목록을 취득한다
 * 서버 컴포넌트와 API route 양쪽에서 이용 가능
 */
export async function getJobs(companyCode: string): Promise<Job[]> {
  const jobs = await prisma.job.findMany({
    where: { companyCode, deleted: false },
    select: JOB_SELECT,
    orderBy: { createdAt: 'desc' },
  });

  return jobs.map((job) => ({
    id: job.id,
    code: job.code,
    title: job.title,
    createdAt: job.createdAt.toISOString(),  // Date → ISO 문자열 변환
    updatedAt: job.updatedAt.toISOString(),
    // ... 다른 필드
  }));
}
```

**규칙:**
- 파일명은 `{resource}.server.ts` 패턴을 따른다
- SELECT 상수도 이 파일에서 정의·익스포트
- 함수는 서버 컴포넌트(prefetch)와 API route 양쪽에서 호출할 수 있게 한다
- JSDoc 주석에 「서버 컴포넌트와 API route 양쪽에서 이용 가능」함을 명기

### 12.2 타입 정의의 일원화

리소스 타입과 Query Keys 는 `src/types/{resource}.ts` 에 정의한다. 서버 함수·API 라우트·훅 모두가 같은 타입을 참조한다.

```typescript
// src/types/agenda.ts — Query Keys + 타입 정의 예
export const QUERY_KEYS = {
  jobInterviewConfig: (companyCode: string, jobCode: string) => ['JobInterviewConfig', companyCode, jobCode],
  interviewSectionMasters: (companyCode: string) => ['InterviewSectionMasters', companyCode],
};

export interface JobInterviewConfig {
  id: string;
  name: string;
  description: string;
  sections: JobInterviewSection[];
  createdAt: string;  // ISO 문자열
  updatedAt: string;  // ISO 문자열
}
```

**규칙:**
- Query Keys 는 리소스 타입과 같은 파일에서 정의한다
- 날짜 필드는 ISO 문자열 타입(`string`)으로 정의한다(Prisma 의 `Date` 에서 변환한 뒤의 타입)
- 서버 함수의 반환값 타입·API 응답 타입·훅의 데이터 타입이 모두 일치할 것

### 12.3 데이터 변환

Prisma 의 `Date` → ISO 문자열 변환은 서버 공유 함수 안에서 수행한다. 변환 후 타입이 프런트엔드 타입 정의와 일치할 것.

```typescript
// libs/jobs.server.ts — Date 변환 예
export async function getJobs(companyCode: string): Promise<Job[]> {
  const jobs = await prisma.job.findMany({ /* ... */ });

  return jobs.map((job) => ({
    id: job.id,
    code: job.code,
    title: job.title,
    createdAt: job.createdAt.toISOString(),  // Date → ISO 문자열
    updatedAt: job.updatedAt.toISOString(),  // Date → ISO 문자열
    usagePeriod: job.usagePeriod
      ? {
          startDate: job.usagePeriod.startDate.toISOString(),
          endDate: job.usagePeriod.endDate.toISOString(),
        }
      : null,
    // ... 다른 필드
  }));
}
```

**규칙:**
- `Date` → ISO 문자열 변환은 서버 공유 함수(`libs/*.server.ts`)의 책무
- API 라우트 안에서 같은 변환 처리를 중복해서 쓰지 않는다
- nullable 한 릴레이션은 `null` 체크 후에 변환한다

## 13. TypeScript 규약

### 13.1 타입 정의 패턴

```typescript
// Union types: type 을 사용
type SortOrder = 'asc' | 'desc';
type ResourceStatus = 'active' | 'archived';
```

- 선택지 열거(union)는 `type` 으로 정의한다
- 리소스 타입·DTO(API 응답이나 서버 공유 함수 반환값의 형태)는 `interface` 로 `src/types/` 에 정의한다(§12.2)

### 13.2 Explicit Type Imports

import 정렬 순서는 §3.1 을 따른다. 타입으로만 사용하는 것은 `import type` 으로 명시한다.

```typescript
// OK: type import
import type { NextRequest } from 'next/server';
import type { Job } from '@prisma/client';

// OK: combined import
import { NextResponse, type NextRequest } from 'next/server';

// NG: implicit type import
import { NextRequest } from 'next/server'; // 타입으로만 사용하는 경우
```

## 관련 문서

- [SKILL.md](SKILL.md) - 스킬 개요
- [API README.md](/services/web/src/app/api/README.md) - RESTful 설계 원칙·예외 케이스
