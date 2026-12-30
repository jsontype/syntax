# Route Handler 와 server 의 테스트

Route Handler(`route.ts`)와 DB 를 읽고 쓰는 server 처리(`*.server.ts`, `libs/resources/` / `libs/composites/` 등)의 테스트 방침.

app1(web)과 app1-frontend 는 같은 구성의 가이드라인을 가진다. 제목에 **【저장소 고유】** 를 붙인 절만 저장소마다 다르고, 그 밖의 본문은 두 저장소에서 같다.

## 목차

1. 무엇을 확인하는가
2. Route Handler 는 함수를 직접 호출한다
3. prisma 모크에서 확인할 것
4. where 로 행을 고르는 로직은 where 를 해석하는 간이 DB 로 확인한다
5. 작성하지 않는 테스트
6. 로컬에서 실행
7. 두는 위치·실행 환경·실행 커맨드·실례【저장소 고유】
8. 체크리스트

---

## 1. 무엇을 확인하는가

| 확인할 것 | 예 |
|---|---|
| 인가 | 미로그인·타 테넌트·권한 부족을 차단한다 |
| 입력 검증 | 잘못된 파라미터·body 에 400 을 반환한다 |
| 상태 코드와 응답 | 정상 시 `response.json()` 전체, 찾지 못했을 때의 404 |
| DB 에 넘기는 조건 | 테넌트·논리 삭제·좁히기의 where |
| 행을 고르는 방식 | 좁히기·정렬 순서·중복·멱등성의 결과 |

테스트를 쓰기 전에, 확인할 동작을 「정상계 / 이상계」로 빠짐없이 중복 없이 분해해 파일 맨 위 주석에 적는다. 케이스는 input 과 expected 쌍의 배열로 열거하고, 테스트 본체 하나로 돌린다. expected 는 하드코딩하고 테스트 대상의 상수에서 조립하지 않는다.

---

## 2. Route Handler 는 함수를 직접 호출한다

의존(DB·인증·외부 API)만 `vi.mock` 으로 교체하고, `GET` / `POST` 등을 직접 호출해 `response.status` 와 `await response.json()` 을 확인한다. 동적 세그먼트는 두 번째 인수의 `params` 에 `Promise` 로 넘긴다.

```typescript
import { NextRequest } from 'next/server';
import { beforeEach, describe, expect, it, vi } from 'vitest';

import { prisma } from '@/libs/prisma';

import { GET } from '../route';

vi.mock('@/libs/prisma', () => ({
  // 그 route 가 사용하는 모델과 메서드만 정의한다
  prisma: { job: { findFirst: vi.fn() } },
}));

const COMPANY_CODE = 'company-a';
const JOB_CODE = 'job-1';

describe('GET /api/companies/[companyCode]/jobs/[jobCode]', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('타사의 모집은 404 를 반환한다', async () => {
    vi.mocked(prisma.job.findFirst).mockResolvedValue(null);

    const request = new NextRequest(`http://localhost/api/companies/${COMPANY_CODE}/jobs/${JOB_CODE}`);
    const response = await GET(request, { params: Promise.resolve({ companyCode: COMPANY_CODE, jobCode: JOB_CODE }) });

    // 소속 기업으로 좁혀서 조회한다
    expect(prisma.job.findFirst).toHaveBeenCalledWith(
      expect.objectContaining({ where: expect.objectContaining({ code: JOB_CODE, company: { code: COMPANY_CODE } }) }),
    );
    // 찾지 못하면 404
    expect(response.status).toBe(404);
  });
});
```

- 시각에 의존하는 처리는 `vi.useFakeTimers()` 와 `vi.setSystemTime()` 을 사용하고, `afterEach` 에서 `vi.useRealTimers()` 로 되돌린다. 환경 변수를 바꿨다면 `afterEach` 에서 되돌린다.
- 인가 분기(미로그인·타 테넌트·권한 부족)는 케이스 배열로 열거한다.

---

## 3. prisma 모크에서 확인할 것

- **where 는 `expect.objectContaining` 으로 테넌트·논리 삭제·좁히기 조건을 확인한다.** 이것이 빠지면 테넌트를 넘거나 삭제된 행이 섞이게 되므로, 테스트로 담보할 가치가 높다.
- **select / include 를 그대로 베낀 `toHaveBeenCalledWith` 는 쓰지 않는다.** 취득하는 열을 하나 추가할 때마다 테스트가 실패하고, 확인하는 것은 「구현을 베껴 썼다는 것」뿐이 된다. 반환하는 열이 사양이라면 응답의 `toEqual` 로 확인한다.
- 모크는 그 처리가 실제로 사용하는 모델과 메서드만 `vi.fn()` 으로 정의한다.

---

## 4. where 로 행을 고르는 로직은 where 를 해석하는 간이 DB 로 확인한다

`mockResolvedValueOnce` 로 반환값을 쌓는 모크는 **where 를 보지 않고 쌓은 순서대로 값을 반환한다**. 그래서 「어느 행을 고르는가」가 테스트 대상일 때는 구현에서 좁히기를 빼도 테스트가 통과한다. 실패하는 것은 인수 assertion 뿐이고, DB 가 그 조건에서 무엇을 반환하는지는 확인하지 않는다.

좁히기·정렬 순서·중복·테넌트 대조가 테스트 대상이면, 행 배열을 가지고 where 로 filter 해 반환하는 간이 DB 로 교체한다. where 가 사용하는 연산자(등치·`in` 등)만 해석하면 충분하다.

```typescript
type Row = Record<string, unknown>;

const { rows } = vi.hoisted(() => ({ rows: [] as Row[] }));

const matches = (row: Row, where: Record<string, unknown> = {}): boolean =>
  Object.entries(where).every(([key, condition]) =>
    condition !== null && typeof condition === 'object' && 'in' in condition
      ? (condition as { in: unknown[] }).in.includes(row[key])
      : row[key] === condition,
  );

vi.mock('@/libs/prisma', () => ({
  prisma: {
    jobLabel: {
      findMany: vi.fn(async ({ where }: { where?: Record<string, unknown> }) => rows.filter((row) => matches(row, where))),
    },
  },
}));
```

- 작성했으면 **구현에서 좁히기를 하나 빼고 그 테스트가 실패하는지 확인한다**. 실패하지 않으면 아무것도 검증하지 않는 것이다.
- 유니크 제약이 사양에 관계된다면, 간이 DB 의 create 에서 실제 DB 와 같은 단위의 중복을 `P2002` 로 던진다.
- 같은 간이 DB 를 여러 테스트 파일에서 사용한다면 helpers 에 둔다(두는 위치는 7장).
- `mockResolvedValueOnce` 를 사용할 때는 분기에 따라 소비되지 않은 값이 다음 테스트로 샌다. `beforeEach` 에서 `mockReset()` 한다.

---

## 5. 작성하지 않는 테스트

| 작성하지 않는 것 | 이유 | 대신 |
|---|---|---|
| prisma 의 select / include 를 그대로 베낀 `toHaveBeenCalledWith` | 취득하는 열을 추가할 때마다 실패하고, 구현을 베껴 썼다는 것만 확인한다 | where 는 `objectContaining` 으로, 반환하는 열은 응답의 `toEqual` 로 확인한다(3장) |
| 행을 고르는 방식을 `mockResolvedValueOnce` 반환값만으로 확인하는 테스트 | where 를 보지 않고 쌓은 순서대로 반환하므로 좁히기를 빼도 통과한다 | where 를 해석하는 간이 DB 로 확인한다(4장) |
| 실제 DB / 실제 API 가 없는 환경에서 `if (process.env.X) return;` 처럼 본체를 건너뛰는 테스트 | 그 환경 변수가 있는 CI 에서는 아무것도 확인하지 않고 성공한다 | 의존을 `vi.mock` 으로 교체한다 |

---

## 6. 로컬에서 실행

변경한 파일에 관련된 테스트만 실행한다.

```bash
vitest related <변경한 route.ts / *.server.ts ...> --run
```

- `related` 는 import 를 따라가, 넘긴 파일에 의존하는 테스트를 고른다. 테스트 파일 자체를 넘기면 그 테스트도 실행한다.
- `--run` 을 붙이지 않으면 워치 모드가 되어, TTY 가 없는 백그라운드 실행에서는 끝나지 않는다.
- PR 의 CI 도 차이에서 import 를 따라갈 수 있는 테스트만 실행한다(`vitest run --changed`).
- **테스트가 `fs` 로 읽는 fixture(CSV·JSON 등)는 import 에 나타나지 않는다.** fixture 만 바꿨을 때는 `related` 로도 CI 로도 해당 테스트가 선택되지 않으므로, `vitest run <테스트 파일>` 로 명시적으로 실행한다.
- CI 는 `TZ=Asia/Tokyo` 로 실행한다. 날짜를 다루는 처리는 로컬에서도 같은 타임존으로 확인한다.

---

## 7. 두는 위치·실행 환경·실행 커맨드·실례【저장소 고유】

### 두는 위치

| 대상 | 두는 위치 |
|---|---|
| Route Handler | `route.ts` 와 같은 계층의 `__tests__/route.test.ts` |
| libs / services | 대상과 같은 계층의 `<name>.test.ts`, 또는 같은 계층의 `__tests__/` |
| where 를 해석하는 간이 DB | 사용하는 테스트 파일 안. 여러 파일에서 사용한다면 같은 계층의 `__tests__/helpers/<대상>-fake-prisma.ts` |

### 실행 환경

- `vitest.config.ts` 의 `test.projects` 에서 테스트는 파일명에 따라 node 와 happy-dom 으로 나뉜다. route / server 의 테스트는 node 에서 동작하도록 `HAPPY_DOM_PATTERNS` 에 해당하는 이름(`*.test.tsx`·`use-*.test.ts`·`*.hook.test.ts`·`src/hooks/` 하위)으로 하지 않는다.
- node 테스트에서는 `vitest.setup.ts` 가 읽히지 않는다. 인증(`next-auth`) 등의 모크는 그 테스트 파일에서 `vi.mock` 한다.
- `server-only` 는 `vitest.config.ts` 의 alias 로 빈 모듈을 가리키게 해 두었으므로, `*.server.ts` 는 그대로 import 할 수 있다.

### 실행 커맨드

vitest 는 저장소 루트에서 실행한다. worktree 에서는 `pnpm` 을 사용하지 말고 `node_modules/.bin/vitest` 를 직접 호출한다(pnpm 의 의존성 검증이 install 을 실행하는데, symlink 한 node_modules 에서는 실패한다).

```bash
./node_modules/.bin/vitest related src/libs/job-applicants.server.ts --run
./node_modules/.bin/vitest run src/libs/job-applicants.server.test.ts
```

### 실례

| 내용 | 파일 |
|---|---|
| MECE 분해 주석 | `src/app/api/auth/signup/__tests__/route.test.ts` |
| where 를 해석하는 간이 DB(`AND` / `OR` / `some` / `lt` 등을 Prisma 와 같은 의미로 평가한다) | `src/services/batch/__tests__/interview-post-process.test.ts` 의 `matchesWhere` |
| Route Handler 테스트 | `src/app/api/**/__tests__/route.test.ts` |

---

## 8. 체크리스트

- [ ] 확인할 동작을 정상계 / 이상계로 분해해 파일 맨 위 주석에 적었는가
- [ ] 인가 분기(미로그인·타 테넌트·권한 부족)를 케이스로 열거했는가
- [ ] 모크는 그 처리가 실제로 사용하는 모델과 메서드뿐인가
- [ ] where 는 `objectContaining` 으로 확인하고, select / include 를 그대로 베끼지 않았는가
- [ ] 행을 고르는 방식이 테스트 대상이면, where 를 해석하는 간이 DB 를 사용하고 좁히기를 빼면 실패하는지 확인했는가
- [ ] `beforeEach` 에서 모크를 리셋했는가(`mockResolvedValueOnce` 를 사용한다면 `mockReset()`)
- [ ] `vitest related <변경 파일> --run` 이 통과하는가. fs 로 읽는 fixture 를 바꿨다면 해당 테스트를 명시적으로 실행했는가
