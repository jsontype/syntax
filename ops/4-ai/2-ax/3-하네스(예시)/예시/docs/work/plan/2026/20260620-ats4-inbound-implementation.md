# ats4 왕로(로그인리스 응시 입구) 구현 계획

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** ats4에서 지원자를 app0 AI 면접으로 유도해 로그인리스로 응시를 시작할 수 있는 "왕로"를 구현한다(B안 = POST 입구 + 임시 세션 + 범용 `/loginless`).

**Architecture:** 기존 ats2 연동의 복제판. `POST /(ats)/ats4`에서 `client_entry_id`를 받아 임시 세션(`temporary_ats_sessions`)을 발행 → Cookie → `/loginless?...&ats_integration=ats4`로 303 → 범용 `/loginless`가 `POST /api/ats/ats4/loginless/session`을 호출해 User/JobApplicant 생성 + 서명 토큰 발행 → NextAuth `loginless`로 로그인. `client_entry_id`(연도+ID)는 왕로에서는 opaque로 보유한다(분할은 복로 스펙).

**Tech Stack:** Next.js 14 App Router (Route Handlers), Prisma, NextAuth(loginless), Vitest. **DB 마이그레이션 불필요**(`ats_integration='ats4'`는 기존 VARCHAR에 들어간다).

**설계 근거:** [`docs/ats/ats4/requirements/20260618_ats4-inbound-loginless-design.md`](../../docs/ats/ats4/requirements/20260618_ats4-inbound-loginless-design.md) / Backlog [PROJ-210](https://company1.backlog.com/view/PROJ-210)

**스코프 밖(상대측 회신 대기·별도 스펙):** 복로 C `student/add`(PROJ-212) / 연도별 크리덴셜(PROJ-211) / 리포트 열람(PROJ-213) / 관리 화면 설정(PROJ-214). 이 계획은 app0 쪽에서 상대측 회신에 의존하지 않고 구현할 수 있는 왕로 코드만 다룬다.

---

## File Structure

| 파일 | 구분 | 책임 |
| --- | --- | --- |
| `src/types/ats-integration.ts` | 변경 | `ATS_TYPE_ATS4` 상수·`AtsType` union·`ATS_PARAM_MAPPING`에 ats4 추가(최하층·시작점) |
| `src/app/(ats)/ats4/route.ts` | 신규 | 입구 POST: `client_entry_id` 수신 → 임시 세션 + Cookie → `/loginless`로 303 |
| `src/app/(ats)/ats4/__tests__/route.test.ts` | 신규 | 입구 route의 유닛 테스트 |
| `src/app/api/ats/ats4/loginless/session/route.ts` | 신규 | 임시 세션 검증 → User/JobApplicant 생성 + 서명 토큰 발행 |
| `src/app/api/ats/ats4/loginless/session/__tests__/route.test.ts` | 신규 | session API의 유닛 테스트 |
| `src/components/contents/loginless-entry/loginless-entry.tsx` | 변경(몇 줄) | `LOGINLESS_SESSION_ENDPOINTS`에 ats4 추가 |

---

## Setup(구현 시작 전)

- [ ] **최신 main에서 구현용 브랜치 생성**

Run:
```bash
cd "$(git rev-parse --show-toplevel)"
git fetch origin main
git checkout -b feature/ats4-inbound-loginless origin/main
```
Expected: `Switched to a new branch 'feature/ats4-inbound-loginless'`

> 문서 PR(#4426 / `docs/ats-ats4-integration`)과는 다른 브랜치. 구현은 이 브랜치에서 진행한다.

---

## Task 1: ATS 종류 상수 `ats4` 추가

**Files:**
- Modify: `src/types/ats-integration.ts`

- [ ] **Step 1: `ATS_TYPE_ATS4` 상수 추가**

`src/types/ats-integration.ts`의 상수 모음(`ATS_TYPE_ATS3` 바로 뒤)에 추가:

```ts
export const ATS_TYPE_ATS3 = 'ats3';
export const ATS_TYPE_ATS4 = 'ats4';
```

- [ ] **Step 2: `AtsType` union에 추가**

같은 파일의 `AtsType`을 아래로 치환:

```ts
export type AtsType =
  | typeof ATS_TYPE_ATS1
  | typeof ATS_TYPE_ATS2
  | typeof ATS_TYPE_ATS6
  | typeof ATS_TYPE_ATS3
  | typeof ATS_TYPE_ATS4;
```

- [ ] **Step 3: `ATS_PARAM_MAPPING`에 ats4 엔트리 추가**

`ATS_PARAM_MAPPING`의 `[ATS_TYPE_ATS3]: {...}` 바로 뒤(닫는 `} as const;` 앞)에 추가:

```ts
  [ATS_TYPE_ATS4]: {
    identifierKey: 'client_entry_id',
    atsTypeKey: 'ats',
    apiEndpoint: '', // 복로는 별도 스펙(student/add). 왕로에서는 미사용
  },
```

> `ATS_PARAM_MAPPING`은 `Record<AtsType, AtsParamMapping>`이므로, union에 추가하고 매핑을 추가하지 않으면 타입 에러가 난다(= 타입이 커버리지를 강제한다). 이 타입 에러가 이 태스크의 "테스트"다.

- [ ] **Step 4: 타입 체크로 정합성 확인**

Run: `npm run type-check`
Expected: 에러 없이 완료(`ATS_PARAM_MAPPING`의 키 망라가 통과)

- [ ] **Step 5: Lint**

Run: `npm run lint`
Expected: 0 error / 0 warning

- [ ] **Step 6: Format & Commit**

```bash
npm run format
git add src/types/ats-integration.ts
git commit -m "feat(ats4): ATS 종류 ats4의 상수·파라미터 매핑 추가"
```

---

## Task 2: 입구 라우트 `(ats)/ats4/route.ts`

**Files:**
- Create: `src/app/(ats)/ats4/route.ts`
- Test: `src/app/(ats)/ats4/__tests__/route.test.ts`

- [ ] **Step 1: 실패하는 테스트 작성**

Create `src/app/(ats)/ats4/__tests__/route.test.ts`:

```ts
import { POST } from '../route';
import { NextRequest } from 'next/server';
import { vi, describe, it, expect, beforeEach, afterEach } from 'vitest';

const mockCreate = vi.hoisted(() => vi.fn());
vi.mock('@/libs/prisma', () => ({
  prisma: {
    temporaryAtsSession: {
      create: mockCreate,
    },
  },
}));

vi.mock('uuid', () => ({
  v4: vi.fn(() => 'mocked-uuid-12345'),
}));

const mockSet = vi.hoisted(() => vi.fn());
vi.mock('next/headers', () => ({
  cookies: vi.fn(() => ({
    set: mockSet,
  })),
}));

describe('/ats4 route', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  afterEach(() => {
    vi.resetAllMocks();
  });

  describe('POST', () => {
    it('정상계: 유효한 데이터면 /loginless?ats_integration=ats4로 리다이렉트', async () => {
      mockCreate.mockResolvedValue({});

      const formData = new URLSearchParams();
      formData.append('client_entry_id', '2027-test-applicant-123');

      const requestUrl = 'http://localhost/ats4?company_code=test-company&job_code=test-job';
      const request = new NextRequest(requestUrl, {
        method: 'POST',
        body: formData.toString(),
        headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      });

      const response = await POST(request);

      expect(response.status).toBe(303);
      const location = response.headers.get('location');
      expect(location).toMatch(/\/loginless\?/);
      expect(location).toContain('company_code=test-company');
      expect(location).toContain('job_code=test-job');
      expect(location).toContain('ats_integration=ats4');

      expect(mockCreate).toHaveBeenCalledWith({
        data: {
          id: 'mocked-uuid-12345',
          compoundId: '2027-test-applicant-123',
          atsIntegration: 'ats4',
          companyCode: 'test-company',
          jobCode: 'test-job',
          expiresAt: expect.any(Date),
          status: 'issued',
        },
      });

      expect(mockSet).toHaveBeenCalledWith('temp_session_id_test-company_test-job', 'mocked-uuid-12345', {
        httpOnly: true,
        secure: false,
        sameSite: 'lax',
        maxAge: 30 * 60,
        path: '/',
      });
    });

    it('이상계: client_entry_id가 없으면 /not-found로 리다이렉트', async () => {
      const formData = new URLSearchParams();

      const requestUrl = 'http://localhost/ats4?company_code=test-company&job_code=test-job';
      const request = new NextRequest(requestUrl, {
        method: 'POST',
        body: formData.toString(),
        headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      });

      const response = await POST(request);

      expect(response.status).toBe(303);
      expect(response.headers.get('location')).toMatch(/\/not-found$/);
      expect(mockCreate).not.toHaveBeenCalled();
    });

    it('이상계: company_code가 없으면 /not-found로 리다이렉트', async () => {
      const formData = new URLSearchParams();
      formData.append('client_entry_id', '2027-test-applicant-123');

      const requestUrl = 'http://localhost/ats4?job_code=test-job';
      const request = new NextRequest(requestUrl, {
        method: 'POST',
        body: formData.toString(),
        headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      });

      const response = await POST(request);

      expect(response.status).toBe(303);
      expect(response.headers.get('location')).toMatch(/\/not-found$/);
      expect(mockCreate).not.toHaveBeenCalled();
    });

    it('이상계: 데이터베이스 에러면 /not-found로 리다이렉트', async () => {
      mockCreate.mockRejectedValue(new Error('Database connection failed'));
      const consoleSpy = vi.spyOn(console, 'error').mockImplementation(() => {});

      const formData = new URLSearchParams();
      formData.append('client_entry_id', '2027-test-applicant-123');

      const requestUrl = 'http://localhost/ats4?company_code=test-company&job_code=test-job';
      const request = new NextRequest(requestUrl, {
        method: 'POST',
        body: formData.toString(),
        headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      });

      const response = await POST(request);

      expect(response.status).toBe(303);
      expect(response.headers.get('location')).toMatch(/\/not-found$/);
      expect(consoleSpy).toHaveBeenCalledWith('ats4 entry error:', expect.any(Error));

      consoleSpy.mockRestore();
    });
  });
});
```

- [ ] **Step 2: 테스트가 실패하는 것을 확인**

Run: `npm run test -- --run 'src/app/(ats)/ats4/__tests__/route.test.ts'`
Expected: FAIL(`../route`가 존재하지 않아 import 에러)

- [ ] **Step 3: 입구 라우트 구현**

Create `src/app/(ats)/ats4/route.ts`:

```ts
import { NextRequest, NextResponse } from 'next/server';
import { cookies } from 'next/headers';
import { prisma } from '@/libs/prisma';
import { v4 as uuidv4 } from 'uuid';
import { ATS_TYPE_ATS4 } from '@/types/ats-integration';

async function saveTempAtsSession(data: {
  compoundId: string;
  atsIntegration: string;
  companyCode: string;
  jobCode: string;
}): Promise<string> {
  const tempSessionId = uuidv4();
  const expiresAt = new Date(Date.now() + 30 * 60 * 1000);

  await prisma.temporaryAtsSession.create({
    data: {
      id: tempSessionId,
      compoundId: data.compoundId,
      atsIntegration: data.atsIntegration,
      companyCode: data.companyCode,
      jobCode: data.jobCode,
      expiresAt,
      status: 'issued',
    },
  });

  return tempSessionId;
}

export async function POST(request: NextRequest) {
  try {
    const { searchParams } = new URL(request.url);
    const company_code = searchParams.get('company_code');
    const job_code = searchParams.get('job_code');

    const body = await request.text();
    const formData = new URLSearchParams(body);
    const client_entry_id = formData.get('client_entry_id');

    if (!client_entry_id || !company_code || !job_code) {
      console.error('Missing required parameters:', { client_entry_id, company_code, job_code });
      return NextResponse.redirect(new URL('/not-found', request.url), { status: 303 });
    }

    const tempSessionId = await saveTempAtsSession({
      compoundId: client_entry_id,
      atsIntegration: ATS_TYPE_ATS4,
      companyCode: company_code,
      jobCode: job_code,
    });

    const cookieName = `temp_session_id_${company_code}_${job_code}`;
    cookies().set(cookieName, tempSessionId, {
      httpOnly: true,
      secure: process.env.NODE_ENV === 'production',
      sameSite: 'lax',
      maxAge: 30 * 60,
      path: '/',
    });

    const atsIdCookieName = `ats_id_${company_code}_${job_code}`;
    cookies().set(atsIdCookieName, client_entry_id, {
      httpOnly: true,
      secure: process.env.NODE_ENV === 'production',
      sameSite: 'lax',
      maxAge: 30 * 60,
      path: '/',
    });

    const baseUrl = process.env.NEXTAUTH_URL || new URL(request.url).origin;
    const loginlessParams = new URLSearchParams(searchParams.toString());
    loginlessParams.set('ats_integration', ATS_TYPE_ATS4);
    const loginlessUrl = '/loginless?' + loginlessParams.toString();
    return NextResponse.redirect(new URL(loginlessUrl, baseUrl), { status: 303 });
  } catch (error) {
    console.error('ats4 entry error:', error);
    const baseUrl = process.env.NEXTAUTH_URL || new URL(request.url).origin;
    return NextResponse.redirect(new URL('/not-found', baseUrl), { status: 303 });
  }
}
```

- [ ] **Step 4: 테스트가 통과하는 것을 확인**

Run: `npm run test -- --run 'src/app/(ats)/ats4/__tests__/route.test.ts'`
Expected: PASS(4케이스)

- [ ] **Step 5: Format & Commit**

```bash
npm run format
git add 'src/app/(ats)/ats4/route.ts' 'src/app/(ats)/ats4/__tests__/route.test.ts'
git commit -m "feat(ats4): 왕로 입구 라우트(/ats4) 추가"
```

---

## Task 3: 로그인리스 세션 API `api/ats/ats4/loginless/session/route.ts`

**Files:**
- Create: `src/app/api/ats/ats4/loginless/session/route.ts`
- Test: `src/app/api/ats/ats4/loginless/session/__tests__/route.test.ts`

- [ ] **Step 1: 실패하는 테스트 작성**

Create `src/app/api/ats/ats4/loginless/session/__tests__/route.test.ts`:

```ts
import { describe, it, expect, vi, beforeEach } from 'vitest';
import { NextRequest } from 'next/server';
import { cookies } from 'next/headers';
import { prisma } from '@/libs/prisma';
import { createSessionToken } from '@/libs/session-token';

vi.mock('next/headers', () => ({
  cookies: vi.fn(),
}));

vi.mock('@/libs/prisma', () => ({
  prisma: {
    temporaryAtsSession: { findUnique: vi.fn(), update: vi.fn() },
    job: { findUnique: vi.fn() },
    user: { upsert: vi.fn() },
    jobApplicant: { findFirst: vi.fn(), create: vi.fn() },
  },
}));

vi.mock('@/libs/session-token', () => ({
  createSessionToken: vi.fn(),
}));

vi.mock('@/services/consent/insert-consent-record', () => ({
  insertConsentRecordOf: vi.fn(),
}));

const { POST } = await import('../route');

const mockPrisma = prisma as any;
const mockCookies = cookies as any;
const mockCreateSessionToken = createSessionToken as any;

const COMPANY_CODE = 'company-001';
const JOB_CODE = 'job-001';
const JOB_ID = 'job-id-001';
const CLIENT_ENTRY_ID = '2027-ats4-entry-123';
const DETERMINISTIC_EMAIL = `${CLIENT_ENTRY_ID}@ats4.loginless.com`.toLowerCase();
const USER_ID = 'user-created-001';
const SESSION_TOKEN = 'mock-session-token';
const TEMP_SESSION_ID = 'temp-session-id-001';
const TEMP_SESSION_COOKIE_NAME = `temp_session_id_${COMPANY_CODE}_${JOB_CODE}`;

const VALID_TEMP_SESSION = {
  id: TEMP_SESSION_ID,
  companyCode: COMPANY_CODE,
  jobCode: JOB_CODE,
  compoundId: CLIENT_ENTRY_ID,
  atsIntegration: 'ats4',
  expiresAt: new Date(Date.now() + 60 * 60 * 1000),
  status: 'issued',
};

const VALID_JOB = { id: JOB_ID, code: JOB_CODE };

const VALID_BODY = {
  companyCode: COMPANY_CODE,
  jobCode: JOB_CODE,
  consents: { terms: true, privacy: true },
};

function setupSuccessMocks() {
  mockCookies.mockReturnValue({
    get: vi.fn((name: string) => {
      if (name === TEMP_SESSION_COOKIE_NAME) return { value: TEMP_SESSION_ID };
      return undefined;
    }),
  });
  mockPrisma.temporaryAtsSession.findUnique.mockResolvedValue(VALID_TEMP_SESSION);
  mockPrisma.temporaryAtsSession.update.mockResolvedValue({});
  mockPrisma.job.findUnique.mockResolvedValue(VALID_JOB);
  mockPrisma.jobApplicant.findFirst.mockResolvedValue(null);
  mockPrisma.user.upsert.mockResolvedValue({ id: USER_ID, email: DETERMINISTIC_EMAIL });
  mockPrisma.jobApplicant.create.mockResolvedValue({ id: 1 });
  mockCreateSessionToken.mockResolvedValue(SESSION_TOKEN);
}

function createRequest(body: object) {
  return new NextRequest('http://localhost:3000/api/ats/ats4/loginless/session', {
    method: 'POST',
    body: JSON.stringify(body),
  });
}

describe('ats4 로그인리스 세션 API - POST', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  describe('정상계', () => {
    it('최초 등록 시 결정론적 메일로 User를 upsert하고, JobApplicant를 생성해 세션 토큰이 반환된다', async () => {
      setupSuccessMocks();
      mockPrisma.jobApplicant.findFirst.mockResolvedValue(null);

      const response = await POST(createRequest(VALID_BODY));
      const data = await response.json();

      expect(response.status).toBe(200);
      expect(data).toEqual({ token: SESSION_TOKEN });

      expect(mockPrisma.user.upsert).toHaveBeenCalledWith({
        where: { email: DETERMINISTIC_EMAIL },
        update: {},
        create: {
          nameKanji: '',
          nameKana: '',
          email: DETERMINISTIC_EMAIL,
          university: '',
        },
      });

      expect(mockPrisma.jobApplicant.create).toHaveBeenCalledWith({
        data: {
          userId: USER_ID,
          jobId: JOB_ID,
          applicantId: CLIENT_ENTRY_ID,
          isLoginless: true,
        },
      });
    });

    it('client_entry_id에 대문자가 포함되어도 결정론적 메일은 소문자화된다', async () => {
      setupSuccessMocks();
      const upperEntryId = '2027-Ats4-ENTRY-123';
      mockPrisma.temporaryAtsSession.findUnique.mockResolvedValue({
        ...VALID_TEMP_SESSION,
        compoundId: upperEntryId,
      });

      await POST(createRequest(VALID_BODY));

      expect(mockPrisma.user.upsert).toHaveBeenCalledWith(
        expect.objectContaining({
          where: { email: `${upperEntryId}@ats4.loginless.com`.toLowerCase() },
        }),
      );
    });

    it('동일 client_entry_id로 재접속하면 JobApplicant는 중복 생성되지 않는다', async () => {
      setupSuccessMocks();
      mockPrisma.user.upsert.mockResolvedValue({ id: USER_ID, email: DETERMINISTIC_EMAIL });
      mockPrisma.jobApplicant.findFirst.mockResolvedValue({
        id: 1,
        userId: USER_ID,
        jobId: JOB_ID,
        applicantId: CLIENT_ENTRY_ID,
      });

      const response = await POST(createRequest(VALID_BODY));
      const data = await response.json();

      expect(response.status).toBe(200);
      expect(data).toEqual({ token: SESSION_TOKEN });
      expect(mockPrisma.jobApplicant.create).not.toHaveBeenCalled();
    });

    it('JobApplicant create가 P2002 충돌해도, 다시 find한 기존 행으로 세션을 발행하며 500이 되지 않는다', async () => {
      setupSuccessMocks();
      const existingJobApplicant = { id: 1, userId: USER_ID, jobId: JOB_ID, applicantId: CLIENT_ENTRY_ID };
      mockPrisma.jobApplicant.findFirst.mockResolvedValueOnce(null).mockResolvedValueOnce(existingJobApplicant);
      mockPrisma.jobApplicant.create.mockRejectedValue({ code: 'P2002' });

      const response = await POST(createRequest(VALID_BODY));
      const data = await response.json();

      expect(response.status).toBe(200);
      expect(data).toEqual({ token: SESSION_TOKEN });
      expect(mockPrisma.jobApplicant.create).toHaveBeenCalledTimes(1);
      expect(mockPrisma.jobApplicant.findFirst).toHaveBeenCalledWith({
        where: { userId: USER_ID, jobId: JOB_ID, applicantId: CLIENT_ENTRY_ID, deleted: false },
      });
      expect(mockCreateSessionToken).toHaveBeenCalledWith(
        expect.objectContaining({ userId: USER_ID, atsIntegration: 'ats4' }),
      );
    });

    it('임시 세션이 consumed로 갱신된다', async () => {
      setupSuccessMocks();

      await POST(createRequest(VALID_BODY));

      expect(mockPrisma.temporaryAtsSession.update).toHaveBeenCalledWith({
        where: { id: TEMP_SESSION_ID },
        data: {
          status: 'consumed',
          consumedAt: expect.any(Date),
        },
      });
    });

    it('createSessionToken이 ats4의 atsIntegration / atsId로 호출된다', async () => {
      setupSuccessMocks();

      await POST(createRequest(VALID_BODY));

      expect(mockCreateSessionToken).toHaveBeenCalledWith(
        expect.objectContaining({
          atsIntegration: 'ats4',
          atsId: CLIENT_ENTRY_ID,
        }),
      );
    });
  });

  describe('가드 조건', () => {
    it('companyCode가 미지정이면 400을 반환한다', async () => {
      setupSuccessMocks();
      const response = await POST(createRequest({ ...VALID_BODY, companyCode: undefined }));
      expect(response.status).toBe(400);
      expect(mockPrisma.jobApplicant.create).not.toHaveBeenCalled();
    });

    it('jobCode가 미지정이면 400을 반환한다', async () => {
      setupSuccessMocks();
      const response = await POST(createRequest({ ...VALID_BODY, jobCode: undefined }));
      expect(response.status).toBe(400);
      expect(mockPrisma.jobApplicant.create).not.toHaveBeenCalled();
    });

    it('consents가 부족하면 400을 반환한다', async () => {
      setupSuccessMocks();
      const response = await POST(createRequest({ ...VALID_BODY, consents: { terms: true, privacy: false } }));
      expect(response.status).toBe(400);
      expect(mockPrisma.jobApplicant.create).not.toHaveBeenCalled();
    });

    it('임시 세션 Cookie가 없으면 401을 반환한다', async () => {
      setupSuccessMocks();
      mockCookies.mockReturnValue({ get: vi.fn(() => undefined) });
      const response = await POST(createRequest(VALID_BODY));
      expect(response.status).toBe(401);
      expect(mockPrisma.jobApplicant.create).not.toHaveBeenCalled();
    });

    it('임시 세션이 DB에 없으면 401을 반환한다', async () => {
      setupSuccessMocks();
      mockPrisma.temporaryAtsSession.findUnique.mockResolvedValue(null);
      const response = await POST(createRequest(VALID_BODY));
      expect(response.status).toBe(401);
      expect(mockPrisma.jobApplicant.create).not.toHaveBeenCalled();
    });

    it('임시 세션이 기한 만료면 403을 반환한다', async () => {
      setupSuccessMocks();
      mockPrisma.temporaryAtsSession.findUnique.mockResolvedValue({
        ...VALID_TEMP_SESSION,
        expiresAt: new Date(Date.now() - 1000),
      });
      const response = await POST(createRequest(VALID_BODY));
      expect(response.status).toBe(403);
      expect(mockPrisma.jobApplicant.create).not.toHaveBeenCalled();
    });

    it('임시 세션의 companyCode가 불일치하면 403을 반환한다', async () => {
      setupSuccessMocks();
      mockPrisma.temporaryAtsSession.findUnique.mockResolvedValue({
        ...VALID_TEMP_SESSION,
        companyCode: 'wrong-company',
      });
      const response = await POST(createRequest(VALID_BODY));
      expect(response.status).toBe(403);
      expect(mockPrisma.jobApplicant.create).not.toHaveBeenCalled();
    });

    it('ATS 연동이 ats4 이외이면 400을 반환한다', async () => {
      setupSuccessMocks();
      mockPrisma.temporaryAtsSession.findUnique.mockResolvedValue({
        ...VALID_TEMP_SESSION,
        atsIntegration: 'ats1',
      });
      const response = await POST(createRequest(VALID_BODY));
      expect(response.status).toBe(400);
      expect(mockPrisma.jobApplicant.create).not.toHaveBeenCalled();
    });

    it('Job이 존재하지 않으면 404를 반환한다', async () => {
      setupSuccessMocks();
      mockPrisma.job.findUnique.mockResolvedValue(null);
      const response = await POST(createRequest(VALID_BODY));
      expect(response.status).toBe(404);
      expect(mockPrisma.jobApplicant.create).not.toHaveBeenCalled();
    });
  });

  describe('이상계', () => {
    it('예기치 않은 에러가 발생하면 500을 반환한다', async () => {
      setupSuccessMocks();
      mockPrisma.job.findUnique.mockRejectedValue(new Error('Unexpected DB error'));
      const consoleSpy = vi.spyOn(console, 'error').mockImplementation(() => {});

      const response = await POST(createRequest(VALID_BODY));

      expect(response.status).toBe(500);
      expect(consoleSpy).toHaveBeenCalled();

      consoleSpy.mockRestore();
    });
  });
});
```

- [ ] **Step 2: 테스트가 실패하는 것을 확인**

Run: `npm run test -- --run 'src/app/api/ats/ats4/loginless/session/__tests__/route.test.ts'`
Expected: FAIL(`../route`가 존재하지 않아 import 에러)

- [ ] **Step 3: session API 구현**

Create `src/app/api/ats/ats4/loginless/session/route.ts`:

```ts
import { NextRequest, NextResponse } from 'next/server';
import { cookies } from 'next/headers';
import { prisma } from '@/libs/prisma';
import { createSessionToken } from '@/libs/session-token';
import { insertConsentRecordOf } from '@/services/consent/insert-consent-record';
import { ATS_TYPE_ATS4 } from '@/types/ats-integration';

type ApiError = {
  message: string;
  status: number;
};

const LOGINLESS_EMAIL_DOMAIN = `${ATS_TYPE_ATS4}.loginless.com`;

const buildTempSessionCookieName = (companyCode: string, jobCode: string) =>
  `temp_session_id_${companyCode}_${jobCode}`;

function validateRequestBody(body: any): ApiError | null {
  const { companyCode, jobCode, consents } = body ?? {};

  if (!companyCode || !jobCode) {
    return { message: 'company_code and job_code are required', status: 400 };
  }

  if (!consents || !consents.terms || !consents.privacy) {
    return { message: 'All mandatory consents must be accepted', status: 400 };
  }

  return null;
}

async function getTempSession(
  companyCode: string,
  jobCode: string,
): Promise<
  { error: ApiError } | { tempSession: NonNullable<Awaited<ReturnType<typeof prisma.temporaryAtsSession.findUnique>>> }
> {
  const cookieStore = cookies();
  const tempSessionCookie = cookieStore.get(buildTempSessionCookieName(companyCode, jobCode));

  if (!tempSessionCookie) {
    return { error: { message: 'Temporary session cookie is missing', status: 401 } };
  }

  const tempSession = await prisma.temporaryAtsSession.findUnique({
    where: { id: tempSessionCookie.value },
  });

  if (!tempSession) {
    return { error: { message: 'Temporary session not found', status: 401 } };
  }

  return { tempSession };
}

function validateTemporarySession(
  tempSession: NonNullable<Awaited<ReturnType<typeof prisma.temporaryAtsSession.findUnique>>>,
  companyCode: string,
  jobCode: string,
): ApiError | null {
  if (
    tempSession.companyCode !== companyCode ||
    tempSession.jobCode !== jobCode ||
    tempSession.expiresAt < new Date()
  ) {
    return { message: 'Temporary session is invalid or expired', status: 403 };
  }

  if (tempSession.atsIntegration !== ATS_TYPE_ATS4) {
    return { message: 'Unsupported ATS integration', status: 400 };
  }

  return null;
}

async function validateJob(
  jobCode: string,
): Promise<{ error: ApiError } | { job: NonNullable<Awaited<ReturnType<typeof prisma.job.findUnique>>> }> {
  const job = await prisma.job.findUnique({ where: { code: jobCode } });

  if (!job) {
    return { error: { message: 'Job not found', status: 404 } };
  }

  return { job };
}

async function findOrCreateUser(
  compoundId: string,
): Promise<NonNullable<Awaited<ReturnType<typeof prisma.user.findUnique>>>> {
  const normalizedEmail = `${compoundId}@${LOGINLESS_EMAIL_DOMAIN}`.toLowerCase();

  return prisma.user.upsert({
    where: { email: normalizedEmail },
    update: {},
    create: {
      nameKanji: '',
      nameKana: '',
      email: normalizedEmail,
      university: '',
    },
  });
}

async function findOrCreateJobApplicant(userId: string, jobId: string, compoundId: string) {
  const existing = await prisma.jobApplicant.findFirst({
    where: { userId, jobId, applicantId: compoundId, deleted: false },
  });

  if (existing) {
    return existing;
  }

  try {
    return await prisma.jobApplicant.create({
      data: {
        userId,
        jobId,
        applicantId: compoundId,
        isLoginless: true,
      },
    });
  } catch (error) {
    if (error && typeof error === 'object' && 'code' in error && error.code === 'P2002') {
      const reused = await prisma.jobApplicant.findFirst({
        where: { userId, jobId, applicantId: compoundId, deleted: false },
      });
      if (reused) {
        return reused;
      }
    }
    throw error;
  }
}

export async function POST(request: NextRequest) {
  try {
    const body = await request.json();
    const { companyCode, jobCode, consents } = body ?? {};

    const bodyError = validateRequestBody(body);
    if (bodyError) {
      return NextResponse.json({ message: bodyError.message }, { status: bodyError.status });
    }

    const tempSessionResult = await getTempSession(companyCode, jobCode);
    if ('error' in tempSessionResult) {
      return NextResponse.json(
        { message: tempSessionResult.error.message },
        { status: tempSessionResult.error.status },
      );
    }
    const tempSession = tempSessionResult.tempSession;

    const sessionError = validateTemporarySession(tempSession, companyCode, jobCode);
    if (sessionError) {
      return NextResponse.json({ message: sessionError.message }, { status: sessionError.status });
    }

    const jobResult = await validateJob(jobCode);
    if ('error' in jobResult) {
      return NextResponse.json({ message: jobResult.error.message }, { status: jobResult.error.status });
    }

    const job = jobResult.job;

    const user = await findOrCreateUser(tempSession.compoundId);
    const jobApplicant = await findOrCreateJobApplicant(user.id, job.id, tempSession.compoundId);

    await prisma.temporaryAtsSession.update({
      where: { id: tempSession.id },
      data: {
        status: 'consumed',
        consumedAt: new Date(),
      },
    });

    try {
      await insertConsentRecordOf(jobApplicant.id);
    } catch (error) {
      console.error('[ats4 loginless session] ConsentRecord create error:', error);
    }

    const sessionToken = await createSessionToken({
      userId: user.id,
      provider: ATS_TYPE_ATS4,
      providerAccountId: tempSession.compoundId,
      companyCode,
      jobCode,
      jobId: job.id,
      atsIntegration: ATS_TYPE_ATS4,
      atsId: tempSession.compoundId,
      consents: {
        terms: !!consents.terms,
        privacy: !!consents.privacy,
        device: !!consents.device,
      },
    });

    return NextResponse.json({ token: sessionToken });
  } catch (error) {
    console.error('[ats4 loginless session] error', error);
    return NextResponse.json({ message: 'Unexpected error' }, { status: 500 });
  }
}
```

- [ ] **Step 4: 테스트가 통과하는 것을 확인**

Run: `npm run test -- --run 'src/app/api/ats/ats4/loginless/session/__tests__/route.test.ts'`
Expected: PASS(정상계 6 + 가드 9 + 이상계 1)

- [ ] **Step 5: Format & Commit**

```bash
npm run format
git add 'src/app/api/ats/ats4/loginless/session/route.ts' 'src/app/api/ats/ats4/loginless/session/__tests__/route.test.ts'
git commit -m "feat(ats4): 로그인리스 세션 API 추가"
```

---

## Task 4: 범용 `/loginless`의 endpoint 매핑에 ats4 연결

**Files:**
- Modify: `src/components/contents/loginless-entry/loginless-entry.tsx`

- [ ] **Step 1: import에 `ATS_TYPE_ATS4` 추가**

`loginless-entry.tsx`의 ats-integration import를 아래로 치환:

```ts
import { ATS_TYPE_ATS2, ATS_TYPE_ATS3, ATS_TYPE_ATS1, ATS_TYPE_ATS4 } from '@/types/ats-integration';
```

- [ ] **Step 2: `LOGINLESS_SESSION_ENDPOINTS`에 ats4 추가**

`LOGINLESS_SESSION_ENDPOINTS`를 아래로 치환:

```ts
const LOGINLESS_SESSION_ENDPOINTS: Record<string, string> = {
  [ATS_TYPE_ATS2]: '/api/ats/ats2/loginless/session',
  [ATS_TYPE_ATS1]: ATS1_LOGINLESS_SESSION_ENDPOINT,
  [ATS_TYPE_ATS3]: '/api/ats/ats3/loginless/session',
  [ATS_TYPE_ATS4]: '/api/ats/ats4/loginless/session',
};
```

- [ ] **Step 3: 타입 체크·Lint**

Run: `npm run type-check && npm run lint`
Expected: 둘 다 에러 없음

- [ ] **Step 4: 기존 loginless 관련 테스트가 깨지지 않았는지 확인**

Run: `npm run test -- --run loginless`
Expected: 기존 테스트가 PASS(회귀 없음)

- [ ] **Step 5: Format & Commit**

```bash
npm run format
git add src/components/contents/loginless-entry/loginless-entry.tsx
git commit -m "feat(ats4): /loginless의 session endpoint 매핑에 ats4 추가"
```

---

## 최종 품질 게이트(전체 태스크 후)

- [ ] **타입·Lint·전체 테스트**

```bash
npm run format
npm run type-check
npm run lint
npm run test -- --run
```
Expected: format diff 없음 / 타입 에러 0 / lint 0 error 0 warning / 전체 테스트 pass

- [ ] **PR 작성(`/pr` 또는 수동)**

드래프트 PR을 작성하고 본문에 "왕로(B안) ats2 복제·DB 마이그레이션 불필요·복로/열람은 별도 스펙"을 명기.

---

## Deferred(이 계획의 스코프 밖·전제 대기)

- **dev 연동 확인용 seed(`company1-ats4` 기업 + ats4 연동 job)**: #4187(company1-ats2)/#4191(company1-ats3)을 템플릿으로 추가. 유닛 테스트는 prisma를 모킹하므로 불필요하지만, dev에서의 브라우저 E2E 확인에는 필요. **상대측이 제공하는 company_code/job_code가 확정된 뒤**, 또는 임시 dev seed로 실시.
- **상대측 확인 대기**: ats4의 POST 중계 구현 가부(불가 = GET 링크만 가능하면 A안 = ATS3형으로 전환. 이 경우 Task 2의 입구는 불필요해지고, `loginless/session`을 body에서 `client_entry_id`를 취득하는 형태로 변경). 연도+ID 구분 규약(왕로는 opaque이므로 이 구현은 불변).
- **별도 스펙**: 복로 C(PROJ-212) / 연도별 크리덴셜(PROJ-211) / 리포트 열람(PROJ-213) / 관리 화면(PROJ-214).

## Self-Review 체크 결과
- **Spec coverage**: 설계서 §3~§7(변경 파일·데이터 플로우·에러 처리·테스트)을 Task 1~4가 커버. seed/E2E는 Deferred에 명기.
- **Placeholder**: 모든 Step에 실제 코드·실제 커맨드·기대 출력이 있음(TBD 없음).
- **타입 정합**: `ATS_TYPE_ATS4`(Task1) → route/session/hook(Task2-4)에서 일관. email 도메인 `ats4.loginless.com`, `atsIntegration='ats4'`, `compoundId=client_entry_id`, `applicantId=client_entry_id`가 전체 태스크에서 일치.
