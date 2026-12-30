# 상한 횟수 도달 시 자동 제출 단축(minutes-after) 구현 계획

> ⚠️ **주기(2026-06-24 갱신)**: 이 계획은 당초의 「frequent 전용 엔트리 + config 분할」 방식일 때의 것이다. 최종 구현은 **`minutely` 배치 타입(hourly/daily와 같은 main.ts 디스패처 방식) / daily 불변 / 스케줄러 `*/10`**으로 이미 변경했다. 최신 설계는 요건서 v0.2(`docs/requirements/20260621-auto-submission-minutes-after-requirements.md`)를 참조.

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** company3의 max 도달 회차 리포트를, 변하지 않는 `generatedAt`을 기점으로 최대 약 15분 이내에 자동 제출한다(1회차·타사는 현상 유지).

**Architecture:** 기존 일 배치(매일 아침)는 그대로 두고, `minutesAfter`가 있는 config만 처리하는 고빈도 배치(`*/5`)를 신설한다. 서비스 계층에 `minutes-after` 모드(리포트 기점·max 도달 사용자의 최신 planned 1건만·`generatedAt` 기점)를 추가한다. config는 공유 모듈로 만들어 `minutesAfter` 유무로 파티션한다.

**Tech Stack:** TypeScript / Prisma (PostgreSQL/AlloyDB) / Node Cloud Run Job / Vitest / Terraform (app2-gcp-infra)

**설계 사양서:** `docs/requirements/20260621-auto-submission-minutes-after-requirements.md`

---

## 파일 구성

**프런트엔드(app1-frontend)**
- Modify: `src/services/batch/auto-submission.ts` — `minutesAfter` 인수·`minutes-after` 모드·리포트 기점 선정·검증
- Modify: `src/services/batch/__tests__/auto-submission.test.ts` — minutes-after 테스트 추가
- Create: `scripts/batch/auto-submission.config.ts` — 공유 config map + 일 배치/고빈도 파티션 함수
- Create: `scripts/batch/auto-submission.config.test.ts` — 파티션 함수 테스트
- Create: `scripts/batch/auto-submission.runner.ts` — 공유 실행 루프(DRY)
- Modify: `scripts/batch/daily/auto-submission.ts` — 공유 config/runner를 쓰는 얇은 엔트리로
- Create: `scripts/batch/frequent/auto-submission.ts` — 고빈도 엔트리(직접 실행)

**인프라(app2-gcp-infra)**
- Modify: `environments/production-entry-interview/main.tf` — 고빈도 Job + Scheduler + 모니터링
- Modify: `environments/development/main.tf` — 고빈도 Job + Scheduler + 모니터링

---

## Phase 1: 서비스 계층(minutes-after 모드)

### Task 1: `minutesAfter` 인수와 검증

**Files:**
- Modify: `src/services/batch/auto-submission.ts`
- Test: `src/services/batch/__tests__/auto-submission.test.ts`

- [ ] **Step 1: 실패하는 테스트 작성**

`auto-submission.test.ts`의 `describe('processAutoSubmission', ...)` 안에 추가:

```ts
describe('minutesAfter 검증', () => {
  it('minutesAfter가 음수면 예외를 던진다', async () => {
    await expect(processAutoSubmission(createParams({ minutesAfter: -5 }))).rejects.toThrow(/minutesAfter/);
  });

  it('minutesAfter가 소수면 예외를 던진다', async () => {
    await expect(processAutoSubmission(createParams({ minutesAfter: 1.5 }))).rejects.toThrow(/minutesAfter/);
  });
});
```

- [ ] **Step 2: 테스트가 실패하는 것을 확인**

Run: `npm run test -- src/services/batch/__tests__/auto-submission.test.ts -t "minutesAfter 검증"`
Expected: FAIL(`minutesAfter`는 타입에 없고 예외도 던지지 않음)

- [ ] **Step 3: 구현**

`AutoSubmissionParams`에 추가(`daysAfter: number;` 바로 뒤):

```ts
  daysAfter: number;
  /** 분 단위 지연(지정하면 minutes-after 모드. InterviewReport.generatedAt 기점) */
  minutesAfter?: number;
```

`EffectiveMode`의 타입 주석과 유니언을 갱신:

```ts
// 실행 모드
// - 'period-ended': 모집 기간 종료를 기점으로 planned 전건을 제출
// - 'minutes-after': InterviewReport.generatedAt에서 minutesAfter분이 지난 「max 도달자의 최신 planned 1건」을 제출
// - 'days-after':   면접 실시일에서 daysAfter가 지난 세션을 제출(기존 로직)
type EffectiveMode = 'period-ended' | 'minutes-after' | 'days-after';
```

파일 아래쪽(`getJobMeta` 앞 등)에 검증 함수를 추가:

```ts
/**
 * minutesAfter의 입력 검증(음이 아닌 유한 정수만 허용)
 */
function assertValidMinutesAfter(minutesAfter: number | undefined): void {
  if (minutesAfter === undefined) return;
  if (!Number.isInteger(minutesAfter) || minutesAfter < 0) {
    throw new Error(`Invalid minutesAfter: ${minutesAfter} (음이 아닌 정수로 지정하세요)`);
  }
}
```

`processAutoSubmission`의 첫 줄(`const prisma = new PrismaClient();` 바로 앞)에 호출을 추가:

```ts
export async function processAutoSubmission(
  params: AutoSubmissionParams
): Promise<AutoSubmissionResult> {
  assertValidMinutesAfter(params.minutesAfter);
  const prisma = new PrismaClient();
```

- [ ] **Step 4: 테스트가 통과하는 것을 확인**

Run: `npm run test -- src/services/batch/__tests__/auto-submission.test.ts -t "minutesAfter 검증"`
Expected: PASS

- [ ] **Step 5: 커밋은 하지 않는다(후속 태스크와 묶어 사용자 지시 때 실시)**

---

### Task 2: `minutes-after` 모드와 리포트 기점 선정

**Files:**
- Modify: `src/services/batch/auto-submission.ts`
- Test: `src/services/batch/__tests__/auto-submission.test.ts`

- [ ] **Step 1: 실패하는 테스트 작성**

테스트 상수(파일 첫머리의 상수군 부근)에 추가:

```ts
// minutes-after용(NOW = 2026-05-21T09:00:00Z, minutesAfter=10 → 임계값 08:50:00Z)
const GEN_AT_ELIGIBLE = new Date('2026-05-21T08:40:00Z'); // 20분 전 → 대상
const GEN_AT_NOT_ELIGIBLE = new Date('2026-05-21T08:55:00Z'); // 5분 전 → 비대상
const GEN_AT_OLD = new Date('2026-05-21T08:00:00Z'); // 1회차에 해당(오래됨)
const SESSION_ID_2 = 'session-2';
```

`describe('processAutoSubmission', ...)` 안에 추가:

```ts
describe('minutes-after 모드', () => {
  it('max 도달자의 최신 planned가 임계값 이전이면 그 1건만 submit한다', async () => {
    const prisma = await getMockPrisma();
    prisma.job.findUnique.mockResolvedValueOnce(
      createJobMeta({ interviewLimit: 2, usagePeriod: { endDate: FUTURE_END_DATE } }),
    );
    // getUserInterviewCounts: 2건 → interviewCount=2=limit(max 도달)
    prisma.interviewReport.findMany.mockResolvedValueOnce([{ userId: USER_ID }, { userId: USER_ID }]);
    // findTargetSessionsByMinutesAfter: planned 리포트(generatedAt desc)
    prisma.interviewReport.findMany.mockResolvedValueOnce([
      { userId: USER_ID, generatedAt: GEN_AT_ELIGIBLE, interviewSession: createSession({ id: SESSION_ID_2 }) },
      { userId: USER_ID, generatedAt: GEN_AT_OLD, interviewSession: createSession({ id: SESSION_ID }) },
    ]);
    // getTargetReports
    prisma.interviewReport.findMany.mockResolvedValueOnce([createReport({ sessionId: SESSION_ID_2 })]);
    prisma.interviewReport.count.mockResolvedValueOnce(1);
    prisma.interviewReport.updateMany.mockResolvedValueOnce({ count: 1 });

    const result = await processAutoSubmission(createParams({ isMaxInterview: true, minutesAfter: 10 }));

    expect(result.successCount).toBe(1);
    // 최신(SESSION_ID_2)만 제출 대상. 오래된 1회차(SESSION_ID)는 대상 밖
    expect(prisma.interviewReport.updateMany).toHaveBeenCalledTimes(1);
    const updateWhere = prisma.interviewReport.updateMany.mock.calls[0][0].where;
    expect(updateWhere.sessionId).toBe(SESSION_ID_2);
    // minutes-after에서는 interviewSession.findMany(days-after 경로)를 쓰지 않는다
    expect(prisma.interviewSession.findMany).not.toHaveBeenCalled();
  });

  it('최신 planned가 임계값보다 새로우면(minutesAfter 미경과) submit하지 않는다', async () => {
    const prisma = await getMockPrisma();
    prisma.job.findUnique.mockResolvedValueOnce(
      createJobMeta({ interviewLimit: 2, usagePeriod: { endDate: FUTURE_END_DATE } }),
    );
    prisma.interviewReport.findMany.mockResolvedValueOnce([{ userId: USER_ID }, { userId: USER_ID }]);
    prisma.interviewReport.findMany.mockResolvedValueOnce([
      { userId: USER_ID, generatedAt: GEN_AT_NOT_ELIGIBLE, interviewSession: createSession({ id: SESSION_ID_2 }) },
      { userId: USER_ID, generatedAt: GEN_AT_OLD, interviewSession: createSession({ id: SESSION_ID }) },
    ]);

    const result = await processAutoSubmission(createParams({ isMaxInterview: true, minutesAfter: 10 }));

    expect(result.successCount).toBe(0);
    expect(prisma.interviewReport.updateMany).not.toHaveBeenCalled();
  });

  it('max 미도달(interviewCount < limit)이면 대상 0건', async () => {
    const prisma = await getMockPrisma();
    prisma.job.findUnique.mockResolvedValueOnce(
      createJobMeta({ interviewLimit: 2, usagePeriod: { endDate: FUTURE_END_DATE } }),
    );
    prisma.interviewReport.findMany.mockResolvedValueOnce([{ userId: USER_ID }]); // count=1 < 2

    const result = await processAutoSubmission(createParams({ isMaxInterview: true, minutesAfter: 10 }));

    expect(result.successCount).toBe(0);
    expect(prisma.interviewReport.updateMany).not.toHaveBeenCalled();
  });

  it('minutes-after에서는 period-ended를 발동시키지 않는다(기간 종료여도 최신 1건만)', async () => {
    const prisma = await getMockPrisma();
    prisma.job.findUnique.mockResolvedValueOnce(
      createJobMeta({ interviewLimit: 2, usagePeriod: { endDate: PAST_END_DATE } }), // 기간 종료
    );
    prisma.interviewReport.findMany.mockResolvedValueOnce([{ userId: USER_ID }, { userId: USER_ID }]);
    prisma.interviewReport.findMany.mockResolvedValueOnce([
      { userId: USER_ID, generatedAt: GEN_AT_ELIGIBLE, interviewSession: createSession({ id: SESSION_ID_2 }) },
      { userId: USER_ID, generatedAt: GEN_AT_OLD, interviewSession: createSession({ id: SESSION_ID }) },
    ]);
    prisma.interviewReport.findMany.mockResolvedValueOnce([createReport({ sessionId: SESSION_ID_2 })]);
    prisma.interviewReport.count.mockResolvedValueOnce(1);
    prisma.interviewReport.updateMany.mockResolvedValueOnce({ count: 1 });

    const result = await processAutoSubmission(createParams({ isMaxInterview: true, minutesAfter: 10 }));

    // period-ended라면 planned 전체지만, minutes-after 우선으로 최신 1건만
    expect(prisma.interviewReport.updateMany).toHaveBeenCalledTimes(1);
    expect(result.successCount).toBe(1);
  });
});
```

- [ ] **Step 2: 테스트가 실패하는 것을 확인**

Run: `npm run test -- src/services/batch/__tests__/auto-submission.test.ts -t "minutes-after 모드"`
Expected: FAIL(`minutes-after` 분기가 미구현)

- [ ] **Step 3: 구현**

`processAutoSubmission`의 `effectiveMode` 산출을 교체(기존 2줄을 치환):

```ts
    const now = new Date();
    const isPeriodEnded = usagePeriod !== null && usagePeriod.endDate < now;
    // minutesAfter를 지정하면 minutes-after를 최우선(period-ended를 발동시키지 않음)
    const effectiveMode: EffectiveMode =
      params.minutesAfter != null
        ? 'minutes-after'
        : isPeriodEnded && params.isMaxInterview
          ? 'period-ended'
          : 'days-after';
```

`targetSessions` 취득 부분(`const targetSessions = await findTargetSessions(...)`)을 분기로 교체:

```ts
    const targetSessions =
      effectiveMode === 'minutes-after'
        ? await findTargetSessionsByMinutesAfter(prisma, params, filteredUsers)
        : await findTargetSessions(prisma, params, filteredUsers, effectiveMode);
```

`findTargetSessions` 함수 바로 뒤에 새 함수를 추가:

```ts
/**
 * minutes-after 모드의 대상 세션 선정(리포트 기점)
 * max 도달 사용자마다 「최신 generatedAt의 planned 리포트」를 고르고,
 * generatedAt이 minutesAfter분 이상 전인 것만 대상으로 한다.
 * 오래된 planned(1회차 등)는 대상으로 하지 않는다(일 배치 fallback에 맡김).
 */
async function findTargetSessionsByMinutesAfter(
  prisma: PrismaClient,
  params: AutoSubmissionParams,
  filteredUsers: Array<{ userId: string; interviewCount: number }>,
) {
  const targetUserIds = filteredUsers.map((user) => user.userId);
  if (targetUserIds.length === 0) {
    return [];
  }

  const minutesAfter = params.minutesAfter ?? 0;
  const threshold = new Date(Date.now() - minutesAfter * 60_000);
  console.log(`   ⏱️ minutes-after 기준: generatedAt <= ${threshold.toISOString()} (${minutesAfter}분 전)`);

  // max 도달 사용자의 planned 리포트를 generatedAt 내림차순으로 취득
  const plannedReports = await prisma.interviewReport.findMany({
    where: {
      deleted: false,
      reportSubmissionState: 'planned',
      userId: { in: targetUserIds },
      interviewSession: {
        deleted: false,
        job: {
          code: params.jobCode,
          company: { code: params.companyCode },
        },
      },
    },
    select: {
      userId: true,
      generatedAt: true,
      interviewSession: {
        include: {
          user: true,
          job: { include: { company: true } },
          interviewReports: true,
        },
      },
    },
    orderBy: { generatedAt: 'desc' },
  });

  // 사용자마다 최신(맨 앞) planned 리포트를 1건만 채택
  const latestByUser = new Map<string, (typeof plannedReports)[number]>();
  for (const report of plannedReports) {
    if (!latestByUser.has(report.userId)) {
      latestByUser.set(report.userId, report);
    }
  }

  // 최신 planned가 임계값 이전(minutesAfter 경과)인 사용자만 대상
  const targetSessions = [];
  for (const report of latestByUser.values()) {
    if (report.generatedAt <= threshold) {
      targetSessions.push(report.interviewSession);
    }
  }
  return targetSessions;
}
```

- [ ] **Step 4: 테스트가 통과하는 것을 확인**

Run: `npm run test -- src/services/batch/__tests__/auto-submission.test.ts`
Expected: PASS(기존 테스트 포함 전건)

- [ ] **Step 5: 포맷**

Run: `npm run format`

---

## Phase 2: config 파티션과 고빈도 엔트리

### Task 3: 공유 config 모듈과 파티션 함수

**Files:**
- Create: `scripts/batch/auto-submission.config.ts`
- Test: `scripts/batch/auto-submission.config.test.ts`
- Modify: `scripts/batch/daily/auto-submission.ts`(다음 태스크에서 참조)

- [ ] **Step 1: 실패하는 테스트 작성**

`scripts/batch/auto-submission.config.test.ts`를 신규 작성:

```ts
import { describe, expect, it } from 'vitest';

import { configs, getDailyConfigs, getFrequentConfigs } from './auto-submission.config';

describe('auto-submission config 파티션', () => {
  it('getFrequentConfigs는 minutesAfter가 있는 config만 반환한다', () => {
    const frequent = getFrequentConfigs();
    expect(Object.keys(frequent).length).toBeGreaterThan(0);
    for (const config of Object.values(frequent)) {
      expect(config.minutesAfter).not.toBeUndefined();
    }
  });

  it('getDailyConfigs는 minutesAfter가 없는 config만 반환한다', () => {
    const daily = getDailyConfigs();
    for (const config of Object.values(daily)) {
      expect(config.minutesAfter).toBeUndefined();
    }
  });

  it('일 배치와 고빈도는 중복되지 않고, 합계는 전체 config와 일치한다', () => {
    const total = Object.keys(configs).length;
    const daily = Object.keys(getDailyConfigs()).length;
    const frequent = Object.keys(getFrequentConfigs()).length;
    expect(daily + frequent).toBe(total);
  });

  it('company3-max-frequent는 고빈도 쪽에 포함되고 minutesAfter=10', () => {
    const frequent = getFrequentConfigs();
    expect(frequent['company3-max-frequent']).toBeDefined();
    expect(frequent['company3-max-frequent'].minutesAfter).toBe(10);
  });

  it('company3-max(일 배치 fallback)는 일 배치 쪽에 남는다', () => {
    const daily = getDailyConfigs();
    expect(daily['company3-max']).toBeDefined();
    expect(daily['company3-max'].minutesAfter).toBeUndefined();
  });
});
```

- [ ] **Step 2: 테스트가 실패하는 것을 확인**

Run: `npm run test -- scripts/batch/auto-submission.config.test.ts`
Expected: FAIL(`auto-submission.config`가 존재하지 않음)

- [ ] **Step 3: 구현**

`scripts/batch/auto-submission.config.ts`를 신규 작성한다. `scripts/batch/daily/auto-submission.ts`의 `configs` 객체 전체를 이 파일로 이설하고 `export`한다. 첫머리에 타입 import, 끝에 파티션 함수를 추가한다.

```ts
import { type AutoSubmissionParams, type Ats1PdfType } from '@/services/batch/auto-submission';

export const configs: Record<string, Omit<AutoSubmissionParams, 'dryRun'>> = {
  // (여기에 daily/auto-submission.ts의 configs 전체 엔트리를 그대로 이설한다)
  // ... 기존 엔트리 ...
};

/** 일 배치(매일 아침)가 처리하는 config(minutesAfter 미지정) */
export function getDailyConfigs(): Record<string, Omit<AutoSubmissionParams, 'dryRun'>> {
  return Object.fromEntries(Object.entries(configs).filter(([, c]) => c.minutesAfter == null));
}

/** 고빈도 배치(몇 분마다)가 처리하는 config(minutesAfter 지정 있음) */
export function getFrequentConfigs(): Record<string, Omit<AutoSubmissionParams, 'dryRun'>> {
  return Object.fromEntries(Object.entries(configs).filter(([, c]) => c.minutesAfter != null));
}
```

이설한 `configs`의 `company3-max-qa` 바로 뒤에 company3 고빈도 엔트리를 추가:

```ts
  // company3 고빈도(QA 환경용·상한 도달 회차를 minutesAfter로 앞당김)
  'company3-max-qa-frequent': {
    companyCode: 'company3',
    jobCode: 'company3',
    isMaxInterview: true,
    daysAfter: 1,
    minutesAfter: 10,
  },
```

이설한 `configs`의 운영 `company3-max` 바로 뒤에 운영 고빈도 엔트리를 추가:

```ts
  // company3 고빈도(운영 환경용·상한 도달 회차를 minutesAfter로 앞당김)
  'company3-max-frequent': {
    companyCode: 'company3',
    jobCode: 'company3-32f91812-9b91-417e-a07d-b8e23de421f1',
    isMaxInterview: true,
    daysAfter: 1,
    minutesAfter: 10,
  },
```

- [ ] **Step 4: 테스트가 통과하는 것을 확인**

Run: `npm run test -- scripts/batch/auto-submission.config.test.ts`
Expected: PASS

- [ ] **Step 5: 포맷**

Run: `npm run format`

---

### Task 4: 공유 runner + 일 배치/고빈도 엔트리

**Files:**
- Create: `scripts/batch/auto-submission.runner.ts`
- Modify: `scripts/batch/daily/auto-submission.ts`
- Create: `scripts/batch/frequent/auto-submission.ts`

- [ ] **Step 1: 공유 runner 작성**

`scripts/batch/auto-submission.runner.ts`:

```ts
import { processAutoSubmission, type AutoSubmissionParams } from '@/services/batch/auto-submission';

/**
 * 자동 제출 배치의 공통 실행 루프.
 * 주어진 config 군을 순서대로 처리한다. --dry-run은 process.argv에서 판정.
 */
export async function runAutoSubmissionBatch(
  batchConfigs: Record<string, Omit<AutoSubmissionParams, 'dryRun'>>,
): Promise<void> {
  const args = process.argv.slice(2);
  const isDryRun = args.includes('--dry-run');

  if (isDryRun) {
    console.log('🔥🔥🔥 DRY RUN 모드: 데이터베이스 갱신과 ATS 연동은 건너뜁니다 🔥🔥🔥');
  }

  console.log('🚀 자동 제출 배치 처리를 시작했습니다');

  try {
    for (const [, config] of Object.entries(batchConfigs)) {
      console.log(`📋 처리 중: ${config.companyCode} (${config.jobCode})`);

      const params: AutoSubmissionParams = {
        companyCode: config.companyCode,
        jobCode: config.jobCode,
        isMaxInterview: config.isMaxInterview,
        daysAfter: config.daysAfter,
        minutesAfter: config.minutesAfter,
        dryRun: isDryRun,
        atsInfo: config.atsInfo,
      };

      const result = await processAutoSubmission(params);

      console.log(
        `   📊 결과: 처리 ${result.processedCount}건, 성공 ${result.successCount}건, 실패 ${result.failureCount}건${isDryRun ? ' (dry run)' : ''}`,
      );

      if (result.errors.length > 0) {
        result.errors.forEach((error) => {
          console.log(`     ❌ ${error.sessionId}: ${error.error}`);
        });
      }
    }

    console.log(`✅ 전체 기업 처리가 완료되었습니다${isDryRun ? ' (dry run)' : ''}`);
  } catch (error) {
    console.error('❌ 배치 실행 오류:', error);
    throw error;
  }
}
```

- [ ] **Step 2: 일 배치 엔트리를 얇게 만든다**

`scripts/batch/daily/auto-submission.ts`의 `configs` 정의와 `execBatch` 본체를 삭제하고 다음으로 치환(파일 전체):

```ts
#!/usr/bin/env ts-node

/**
 * 자동 제출 배치 처리(일 배치)
 * minutesAfter가 없는 config(날짜 기반)를 처리한다.
 */

import { getDailyConfigs } from '../auto-submission.config';
import { runAutoSubmissionBatch } from '../auto-submission.runner';

export async function execBatch(): Promise<void> {
  await runAutoSubmissionBatch(getDailyConfigs());
}

if (require.main === module) {
  execBatch().catch((error) => {
    console.error('배치 실행 오류:', error);
    process.exit(1);
  });
}
```

- [ ] **Step 3: 고빈도 엔트리 작성**

`scripts/batch/frequent/auto-submission.ts`:

```ts
#!/usr/bin/env ts-node

/**
 * 자동 제출 배치 처리(고빈도)
 * minutesAfter가 있는 config(시각 기반)만 처리한다.
 * Cloud Scheduler에서 몇 분마다 실행된다.
 */

import { getFrequentConfigs } from '../auto-submission.config';
import { runAutoSubmissionBatch } from '../auto-submission.runner';

export async function execBatch(): Promise<void> {
  await runAutoSubmissionBatch(getFrequentConfigs());
}

if (require.main === module) {
  execBatch().catch((error) => {
    console.error('배치 실행 오류:', error);
    process.exit(1);
  });
}
```

- [ ] **Step 4: 전체 테스트·타입·lint·포맷**

Run: `npm run format && npm run type-check && npm run lint && npm run test -- src/services/batch scripts/batch`
Expected: 모두 PASS

- [ ] **Step 5: dry-run으로 로컬 확인(선택·DB 접속 필요)**

Run: `npx ts-node scripts/batch/frequent/auto-submission.ts --dry-run`
Expected: company3 계열만 처리 대상으로 로그에 나온다(타사는 나오지 않음)

---

## Phase 3: 인프라(app2-gcp-infra)

> 각 환경의 `main.tf`에, 기존 `module "run-job-auto-submission"`을 복제한 고빈도 Job + Scheduler + 모니터링을 추가한다.

### Task 5: 운영(production-entry-interview)

**Files:**
- Modify: `app2-gcp-infra/environments/production-entry-interview/main.tf`

- [ ] **Step 1: 고빈도 Job 모듈 추가**

`module "run-job-auto-submission-dry-run"`(~861번째 줄) 바로 뒤에 추가. 내용은 `module "run-job-auto-submission"`(716-787줄)과 동일하며 `service_name` / `run_service_name` / `command`만 변경:

```hcl
# 자동 제출 배치(고빈도)용 Cloud Run Job
module "run-job-auto-submission-frequent" {
  source            = "../../modules/run-job"
  project_id        = var.project_id
  project_name      = var.project_name
  region            = var.region
  env_name          = var.environment
  service_name      = "auto-submission-frequent"
  service_account   = module.sa-for-cloudrun.service_account_email
  repository_name   = var.repository_name-frontend
  subnetwork_number = var.subnetwork_number
  network_prefix    = var.project_id
  image             = "${var.region}-docker.pkg.dev/${var.project_id}/${module.registry.ai_solution_repository_id}/${var.repository_name-frontend}:batch-latest"

  environment_variables = {
    "ALLOY_DB_NAME" = var.alloy_db_service_name
    "ALLOY_DB_USER" = var.alloy_db_username
    "ALLOY_DB_HOST" = "127.0.0.1"
    "CLOUDRUN_ENV"  = var.environment
    "BUCKET_NAME"   = module.gcs.gcs_bucket

    "ENV"                                        = var.environment
    "NEXT_PUBLIC_INTERVIEW_LANGUAGE"             = var.NEXT_PUBLIC_INTERVIEW_LANGUAGE
    "NEXT_PUBLIC_INTERVIEW_SCENE"                = var.NEXT_PUBLIC_INTERVIEW_SCENE
    "NEXT_PUBLIC_ENTRY_URL"                      = var.NEXT_PUBLIC_ENTRY_URL
    "NEXT_PUBLIC_INTERVIEW_URL"                  = var.NEXT_PUBLIC_INTERVIEW_URL
    "NEXT_PUBLIC_DISABLE_RECORDING"              = var.NEXT_PUBLIC_DISABLE_RECORDING
    "NEXT_PUBLIC_FEEDBACK_REPORT_PROMPT_VERSION" = var.NEXT_PUBLIC_FEEDBACK_REPORT_PROMPT_VERSION
    "NEXT_PUBLIC_APP_URL"                        = "https://web-${var.project_name}-${var.environment}-${var.project_number}.${var.region}.run.app"
    "NEXT_PUBLIC_FRONTEND_BASE_URL"              = var.FRONTEND_BASE_URL
    "NEXT_PUBLIC_REPORT_BASE_URL"                = var.REPORT_BASE_URL
    "REDIS_DATABASE"                             = var.REDIS_DATABASE
    "NEXTAUTH_URL"                               = var.NEXTAUTH_URL
    "NEXTAUTH_COGNITO_USER_POOL_ID"              = var.NEXTAUTH_COGNITO_USER_POOL_ID
    "NEXTAUTH_COGNITO_ISSUER"                    = var.NEXTAUTH_COGNITO_ISSUER
    "AWS_REGION"                                 = var.AWS_REGION
    "AWS_ROLE_ARN"                               = var.AWS_ROLE_ARN
  }

  secrets_variables = {
    "ALLOY_DB_PASS" = "${var.project_id}-${var.alloy_db_secret_name}"
    "DATABASE_URL"  = "${var.project_id}-${var.alloy_db_url_secret_name}"

    "NEXTAUTH_SECRET"                                = "${var.project_id}-${var.NEXTAUTH_SECRET_NAME}"
    "GOOGLE_CLIENT_SECRET"                           = "${var.project_id}-${var.google_client_secret_name}"
    "COGNITO_DOMAIN"                                 = "${var.project_id}-${var.COGNITO_DOMAIN_SECRET_NAME}"
    "NEXT_PUBLIC_GTM_ID"                             = "${var.project_id}-${var.NEXT_PUBLIC_GTM_ID_SECRET_NAME}"
    "NEXTAUTH_COGNITO_CLIENT_ID"                     = "${var.project_id}-${var.NEXTAUTH_COGNITO_CLIENT_ID_SECRET_NAME}"
    "NEXTAUTH_COGNITO_CLIENT_SECRET"                 = "${var.project_id}-${var.NEXTAUTH_COGNITO_CLIENT_SECRET_NAME}"
    "NEXTAUTH_COGNITO_CLIENT_ID_OF_GOOGLE_LOGIN"     = "${var.project_id}-${var.NEXTAUTH_COGNITO_CLIENT_ID_OF_GOOGLE_LOGIN_SECRET_NAME}"
    "NEXTAUTH_COGNITO_CLIENT_SECRET_OF_GOOGLE_LOGIN" = "${var.project_id}-${var.NEXTAUTH_COGNITO_CLIENT_SECRET_OF_GOOGLE_LOGIN_NAME}"

    "ATS1_API_SUBSCRIPTION_KEY" = "${var.project_id}-${var.ATS1_API_SUBSCRIPTION_KEY_SECRET_NAME}"
  }

  ai_solution_repository_id    = module.registry.ai_solution_repository_id
  network_name                 = module.network.vpc_network_name
  run_service_name             = "auto-submission-frequent"
  alloy_db_instance_name       = module.alloydb_init.instance_name
  alloy_db_cluster_name        = module.alloydb_init.cluster_name
  gcs_bucket                   = module.gcs.gcs_bucket
  alloy_db_proxy_repository_id = module.registry.ai_solution_repository_id
  command = [
    "node",
    "dist/batch/scripts/batch/frequent/auto-submission.js"
  ]
}
```

- [ ] **Step 2: 고빈도 Scheduler 추가**

`module "scheduler-auto-submission"`(~931줄) 바로 뒤에 추가:

```hcl
# 자동 제출 배치(고빈도)의 정기 실행 스케줄러
module "scheduler-auto-submission-frequent" {
  source = "../../modules/run-job-scheduler"

  project_id = var.project_id
  region     = var.region

  scheduler_name = "auto-submission-frequent-${var.environment}"
  description    = "Frequent auto submission batch every 5 minutes (minutes-after configs)"
  schedule       = "*/5 * * * *"
  time_zone      = "Asia/Tokyo"

  job_name                        = module.run-job-auto-submission-frequent.run_service_name
  scheduler_service_account_email = module.sa-for-cloudrun.service_account_email
}
```

- [ ] **Step 3: 모니터링 모듈 추가**

`module "monitor_job_auto_submission"`(~1171줄) 바로 뒤에 추가:

```hcl
# Cloud Run Job 모니터링: auto-submission-frequent
module "monitor_job_auto_submission_frequent" {
  count  = var.slack_notification_channel_id != null ? 1 : 0
  source = "../../modules/monitor-run"

  project_id   = var.project_id
  location     = var.region
  service_name = ""
  is_job       = true
  job_name     = module.run-job-auto-submission-frequent.run_service_name
  env          = var.environment

  slack_notification_channel_id = var.slack_notification_channel_id
}
```

- [ ] **Step 4: 포맷 & 정적 검증**

Run(`app2-gcp-infra/environments/production-entry-interview`에서): `terraform fmt && terraform validate`
Expected: 포맷 정리·`Success! The configuration is valid.`

- [ ] **Step 5: plan으로 차분 확인(apply는 사용자 지시 때)**

Run: `terraform plan -no-color -lock=false -input=false`
Expected: 추가 리소스는 Job/Scheduler/모니터링의 3개 모듈분뿐(기존 리소스의 변경·삭제가 없을 것)

---

### Task 6: QA（development）

**Files:**
- Modify: `app2-gcp-infra/environments/development/main.tf`

- [ ] **Step 1: 고빈도 Job 모듈 추가**

development의 기존 `module "run-job-auto-submission"` 블록을 **그대로 복제**하고 다음 3가지만 변경한다(dev는 `network_name = local.vpc_network_name` / `subnetwork_name = local.vpc_subnet_name` / `alloydb_use_psc = var.alloydb_use_psc` 등 prod와 인수가 다르므로 반드시 dev 자체의 블록을 복제할 것):
- `service_name = "auto-submission-frequent"`
- `run_service_name = "auto-submission-frequent"`
- `command = ["node", "dist/batch/scripts/batch/frequent/auto-submission.js"]`

- [ ] **Step 2: 고빈도 Scheduler 추가**

development의 `module "scheduler-auto-submission"`(893-907줄) 바로 뒤에 추가:

```hcl
# 자동 제출 배치(고빈도)의 정기 실행 스케줄러
module "scheduler-auto-submission-frequent" {
  source = "../../modules/run-job-scheduler"

  project_id = var.project_id
  region     = var.region

  scheduler_name = "auto-submission-frequent-${var.environment}"
  description    = "Frequent auto submission batch every 5 minutes (minutes-after configs)"
  schedule       = "*/5 * * * *"
  time_zone      = "Asia/Tokyo"

  job_name                        = module.run-job-auto-submission-frequent.run_service_name
  scheduler_service_account_email = module.sa-for-cloudrun.service_account_email
}
```

- [ ] **Step 3: 모니터링 모듈 추가**

development의 `module "monitor_job_auto_submission"` 바로 뒤에, Task 5 Step 3과 같은 내용(`monitor_job_auto_submission_frequent`)을 추가한다.

- [ ] **Step 4: 포맷 & 정적 검증**

Run(`app2-gcp-infra/environments/development`에서): `terraform fmt && terraform validate`
Expected: `Success! The configuration is valid.`

- [ ] **Step 5: plan으로 차분 확인**

Run: `terraform plan -no-color -lock=false -input=false`
Expected: 추가는 3개 모듈분뿐

---

## Phase 4: 최종 검증

### Task 7: 전체 품질 게이트

- [ ] **Step 1: 프런트 품질 게이트**

Run: `npm run format && npm run type-check && npm run lint && npm run test`
Expected: 모두 PASS

- [ ] **Step 2: QA에서 실제 동작 확인(development apply 후)**
  - `company3-max-qa-frequent` 잡이 5분마다 실행되는 것을 Cloud Scheduler / Cloud Run Job 실행 이력에서 확인.
  - company3 QA에서 max(2회차) 실시 → 결과 화면에서 제출하지 않고 이탈 → 약 15분 이내에 해당 최신 planned만 `submitted`가 되는 것을 확인.
  - 1회차 리포트가 즉시 제출되지 않은 것(다음 날까지 planned 그대로)을 확인.

- [ ] **Step 3: 운영 반영(사용자 지시 때)**
  - `production-entry-interview`를 `terraform apply`.
  - 모니터링(5분 빈도)의 실패율·실행 시간이 알림 임계값 안인지 확인.

---

## Self-Review(spec 대조)

- 요건 1(max를 약 15분 이내) → Task 2(minutes-after·generatedAt 기점) + Task 5/6(`*/5`)으로 커버.
- 요건 2(1회차는 다음 날) → Task 2(최신 planned 1건만) + Task 3(`company3-max`를 일 배치에 남김)으로 커버.
- 요건 3(타사 불변) → Task 3(파티션) + 일 배치는 minutesAfter가 없는 것만 처리하여 커버.
- 요건 4(상태 플래그만·webhook 불필요) → `company3-max-frequent`는 atsInfo가 없어 커버.
- 요건 5(하위 호환) → Task 2(minutesAfter 미지정이면 days-after 유지) + 회귀 테스트로 커버.
- codex 지적 1(1회차 혼입) → Task 2에서 최신 1건만. 지적 2(가변 sessionDate) → generatedAt 기점. 지적 4(period-ended) → minutes-after 우선으로 미발동. 지적 5(타이밍) → `*/5`. 지적 8(fallback 상실) → `company3-max` 일 배치에 남김. 지적 9(검증) → Task 1.
- 타입 정합: `findTargetSessionsByMinutesAfter`는 `findTargetSessions`와 같은 세션 형태(user / job.company / interviewReports를 include)를 반환하며, `getTargetReports` / `executeSubmission`이 그대로 동작한다. `getFrequentConfigs` / `getDailyConfigs`의 반환 타입은 `configs`와 동일.
