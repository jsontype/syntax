# company-web-internal 実装計画

> **注記:** この計画は初版(2026-08-16)のもので完了済み(PR #2290)。現行の要件は `docs/internal-api/20260816-company-web-internal-design.md`、2026-10 改訂の実装計画は `.claude/work/20261001-job-candidates-initial-selection-plan.md` を参照。

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** E動画向け応募者登録 API を、公開ドメインから到達できない内部専用 Cloud Run(company-web-internal)上の `/api/internal/v1/` namespace で提供する。

**Architecture:** company-web と同一イメージを ingress=INTERNAL_ONLY・LB 非接続で 2 本目デプロイし、middleware で「内部サービスのみ `/api/internal/` を開放、公開側は 404」に出し分ける。冪等性は DB 部分 unique index + unique violation 捕捉で担保する。設計書: `docs/internal-api/20260816-company-web-internal-design.md`

**Tech Stack:** Next.js 16 App Router / Prisma / Terraform (terras-gcp-infra) / Cloud Build / Cloud Run

**前提知識:**
- PR #2144(`feature/entry-movie-applicant-api` ブランチ)に旧実装がある。lib・テストは流用し、middleware 方式(Origin 照合 + allowlist)は採用しない。PR #2144 はこの計画の完了後にクローズする
- このリポジトリ(ilink)では Prisma migration を書かない。migration は ilink-frontend 側で行い、`npm run db:setup`(sh/sync-ilink-frontend.sh)で schema を同期する
- 品質ゲート: `npm run format` → `npm run lint` → `npx vitest run`(type-check スクリプトは無いので `npx tsc --noEmit` の対象ファイル grep で代替)
- コミットは各タスク末尾で行う(git add はファイル明示。`git add .` 禁止。ツール帰属を書かない)

**Part 依存関係:** Part A(アプリ)と Part B(migration)は並行可。Part C(infra)は Part A のフラグ名確定後いつでも。dev 検証(C-4)は A+B+C 完了後。

---

## Part A: company-web アプリ変更(ilink リポジトリ)

作業ブランチ: `main` から `feature/company-web-internal-api` を作成。

### Task A0: ブランチ作成と PR #2144 資産の取り込み

**Files:**
- 取得: `services/company-web/src/libs/entry-movie-applicant.server.ts`
- 取得: `services/company-web/src/libs/__tests__/entry-movie-applicant.server.test.ts`
- 取得: `services/company-web/src/types/audit-log.ts`(ENTRY_MOVIE_APPLICANT キー)

- [ ] **Step 1: ブランチ作成**

```bash
cd ~/vh/ilink-1 && git checkout main && git pull --ff-only
git checkout -b feature/company-web-internal-api
```

- [ ] **Step 2: PR ブランチから lib とテストを取得**

```bash
git checkout feature/entry-movie-applicant-api -- \
  'services/company-web/src/libs/entry-movie-applicant.server.ts' \
  'services/company-web/src/libs/__tests__/entry-movie-applicant.server.test.ts' \
  'services/company-web/src/types/audit-log.ts'
```

注意: middleware 系(`api-auth-guard.ts` / `is-internal-api.ts` とそのテスト)は**取得しない**(旧方式のため)。

- [ ] **Step 3: 取得物だけでテストが通ることを確認**

```bash
cd services/company-web && npx vitest run src/libs/__tests__/entry-movie-applicant.server.test.ts
```

Expected: PASS(24 tests)

- [ ] **Step 4: コミット**

```bash
git add 'services/company-web/src/libs/entry-movie-applicant.server.ts' \
        'services/company-web/src/libs/__tests__/entry-movie-applicant.server.test.ts' \
        'services/company-web/src/types/audit-log.ts'
git commit -m "feat(company-web): E動画応募者登録の lib・監査ログ定義を取り込み"
```

### Task A1: internal-api-guard(出し分け middleware)

**Files:**
- Create: `services/company-web/src/middleware/internal-api-guard.ts`
- Create: `services/company-web/src/middleware/__tests__/internal-api-guard.test.ts`
- Modify: `services/company-web/src/proxy.ts`

- [ ] **Step 1: 失敗するテストを書く**

`services/company-web/src/middleware/__tests__/internal-api-guard.test.ts`:

```typescript
/**
 * internalApiGuard のテスト
 *
 * /api/internal/ は ws↔iLink サーバー間 API の namespace。
 * - 内部専用サービス(ENABLE_WS_INTERNAL_API=true かつ K_SERVICE が company-web-internal 前綴り)
 *   でのみ通し、公開側では 404 で存在自体を隠す
 * - env 単独の誤設定で公開側に開かないよう二重条件とする
 * - ローカル開発(NEXT_PUBLIC_ENV=local)は通す
 * - /api/internal/ 以外のパスには関与しない(undefined を返す)
 */
import { NextRequest } from 'next/server';
import { afterEach, describe, expect, it, vi } from 'vitest';

import { internalApiGuard, isInternalApiPath } from '../internal-api-guard';

const INTERNAL_PATH = '/api/internal/v1/companies/c1/jobs/j1/entry-movie-applicant';

function createRequest(path: string): NextRequest {
  return new NextRequest(new URL(path, 'https://example.com'), { method: 'POST' });
}

afterEach(() => {
  vi.unstubAllEnvs();
});

describe('isInternalApiPath', () => {
  it('/api/internal/ 配下は true、それ以外は false', () => {
    expect(isInternalApiPath(INTERNAL_PATH)).toBe(true);
    expect(isInternalApiPath('/api/companies/c1/jobs')).toBe(false);
    expect(isInternalApiPath('/api/internalx')).toBe(false);
  });
});

describe('internalApiGuard', () => {
  it('内部サービス(env + K_SERVICE 前綴り一致)では通す(undefined)', () => {
    vi.stubEnv('NEXT_PUBLIC_ENV', 'development');
    vi.stubEnv('ENABLE_WS_INTERNAL_API', 'true');
    vi.stubEnv('K_SERVICE', 'company-web-internal-terras-development');
    expect(internalApiGuard(createRequest(INTERNAL_PATH))).toBeUndefined();
  });

  it('公開側(フラグ無し)では 404 を返す', async () => {
    vi.stubEnv('NEXT_PUBLIC_ENV', 'development');
    vi.stubEnv('ENABLE_WS_INTERNAL_API', '');
    vi.stubEnv('K_SERVICE', 'company-web-terras-development');
    const result = internalApiGuard(createRequest(INTERNAL_PATH));
    expect(result).toBeDefined();
    expect(result!.status).toBe(404);
  });

  it('env=true でも K_SERVICE が internal 前綴りでなければ 404(誤設定対策)', () => {
    vi.stubEnv('NEXT_PUBLIC_ENV', 'development');
    vi.stubEnv('ENABLE_WS_INTERNAL_API', 'true');
    vi.stubEnv('K_SERVICE', 'company-web-terras-development');
    const result = internalApiGuard(createRequest(INTERNAL_PATH));
    expect(result!.status).toBe(404);
  });

  it('K_SERVICE が internal でも env が true でなければ 404(誤設定対策)', () => {
    vi.stubEnv('NEXT_PUBLIC_ENV', 'development');
    vi.stubEnv('ENABLE_WS_INTERNAL_API', 'false');
    vi.stubEnv('K_SERVICE', 'company-web-internal-terras-development');
    const result = internalApiGuard(createRequest(INTERNAL_PATH));
    expect(result!.status).toBe(404);
  });

  it('ローカル開発(NEXT_PUBLIC_ENV=local)では K_SERVICE 無しでも通す', () => {
    vi.stubEnv('NEXT_PUBLIC_ENV', 'local');
    vi.stubEnv('ENABLE_WS_INTERNAL_API', '');
    expect(internalApiGuard(createRequest(INTERNAL_PATH))).toBeUndefined();
  });

  it('/api/internal/ 以外のパスには関与しない', () => {
    vi.stubEnv('NEXT_PUBLIC_ENV', 'development');
    expect(internalApiGuard(createRequest('/api/companies/c1/jobs'))).toBeUndefined();
  });
});
```

- [ ] **Step 2: テストが失敗することを確認**

```bash
cd services/company-web && npx vitest run src/middleware/__tests__/internal-api-guard.test.ts
```

Expected: FAIL(`Cannot find module '../internal-api-guard'`)

- [ ] **Step 3: 実装**

`services/company-web/src/middleware/internal-api-guard.ts`:

```typescript
import { NextRequest, NextResponse } from 'next/server';

const INTERNAL_API_PREFIX = '/api/internal/';
const INTERNAL_SERVICE_NAME_PREFIX = 'company-web-internal';

export function isInternalApiPath(pathname: string): boolean {
  return pathname.startsWith(INTERNAL_API_PREFIX);
}

// env の誤設定単独で公開サービスに内部 API が開かないよう、
// ENABLE_WS_INTERNAL_API と K_SERVICE(Cloud Run が注入するサービス名)の二重条件にする。
function isInternalApiHost(): boolean {
  if (process.env.NEXT_PUBLIC_ENV === 'local') return true;
  return (
    process.env.ENABLE_WS_INTERNAL_API === 'true' &&
    (process.env.K_SERVICE ?? '').startsWith(INTERNAL_SERVICE_NAME_PREFIX)
  );
}

/**
 * ws↔iLink サーバー間 API(/api/internal/)の出し分けガード。
 * 内部専用サービス上では通し、公開側では存在自体を隠すため 404 を返す
 * (401 だと API の存在を教えてしまう)。
 */
export function internalApiGuard(req: NextRequest): NextResponse | undefined {
  if (!isInternalApiPath(req.nextUrl.pathname)) return undefined;
  if (isInternalApiHost()) return undefined;
  return NextResponse.json({ error: 'Not found' }, { status: 404 });
}
```

- [ ] **Step 4: テストが通ることを確認**

```bash
npx vitest run src/middleware/__tests__/internal-api-guard.test.ts
```

Expected: PASS(7 tests)

- [ ] **Step 5: proxy.ts に組み込む**

`services/company-web/src/proxy.ts` の `proxy()` を変更(import 追加 + 冒頭分岐):

```typescript
import { internalApiGuard, isInternalApiPath } from './middleware/internal-api-guard';
```

```typescript
export async function proxy(req: NextRequest) {
  // /api/internal/ は ws↔iLink サーバー間 API。内部専用サービス以外では存在しない扱い(404)。
  // 内部サービス上では呼び出し元ユーザーが存在しないため、Firebase 認証・CSRF のチェーンを通さない。
  if (isInternalApiPath(req.nextUrl.pathname)) {
    return internalApiGuard(req) ?? withPathnameHeader(req);
  }
  const response = (await composedMiddleware(req)) ?? withPathnameHeader(req);
  return ensureCsrfCookie(req, response);
}
```

- [ ] **Step 6: 全 middleware テストが通ることを確認**

```bash
npx vitest run src/middleware/
```

Expected: PASS(既存テスト含む)

- [ ] **Step 7: コミット**

```bash
git add 'services/company-web/src/middleware/internal-api-guard.ts' \
        'services/company-web/src/middleware/__tests__/internal-api-guard.test.ts' \
        'services/company-web/src/proxy.ts'
git commit -m "feat(company-web): /api/internal/ の内部サービス出し分けガードを追加"
```

### Task A2: Route Handler(/api/internal/v1/ 配置)

**Files:**
- Create: `services/company-web/src/app/api/internal/v1/companies/[companyCode]/jobs/[jobCode]/entry-movie-applicant/route.ts`
- Create: `services/company-web/src/app/api/internal/v1/companies/[companyCode]/jobs/[jobCode]/entry-movie-applicant/__tests__/route.test.ts`

- [ ] **Step 1: route.ts を作成**

```typescript
import { NextResponse } from 'next/server';

import { withAuditLog } from '@/libs/audit-log.server';
import { createEntryMovieApplicant, validateEntryMovieApplicantInput } from '@/libs/entry-movie-applicant.server';
import { AUDIT_LOG } from '@/types/audit-log';

/**
 * POST /api/internal/v1/companies/[companyCode]/jobs/[jobCode]/entry-movie-applicant
 * workspace BE からの中継で、指定 E動画募集へ応募者を事前登録する。
 *
 * /api/internal/ 配下は内部専用サービス(company-web-internal)でのみ到達可能
 * (出し分けは internal-api-guard)。認証・CSRF は適用されない。
 *
 * リクエスト: { client_entry_id, email, name, language? }
 * レスポンス: { user_id, client_entry_id, name, email, language, interview_status, entry_url }
 * 登録済み client_entry_id の再送は 200 で既存データを返す(新規登録は 201)。
 */
export const POST = withAuditLog(AUDIT_LOG.ENTRY_MOVIE_APPLICANT.POST, async (request, { params }) => {
  try {
    const { companyCode, jobCode } = await params;
    if (!companyCode || !jobCode) {
      return NextResponse.json({ error: 'Company code and job code are required' }, { status: 400 });
    }

    const body = await request.json().catch(() => null);
    const input = validateEntryMovieApplicantInput(body);
    if ('message' in input) return NextResponse.json({ error: input.message }, { status: input.status });

    const { data, error } = await createEntryMovieApplicant(companyCode, jobCode, input);
    if (error) return NextResponse.json({ error: error.message }, { status: error.status });

    return NextResponse.json(
      {
        user_id: data.userId,
        client_entry_id: data.clientEntryId,
        name: data.name,
        email: data.email,
        language: data.language,
        interview_status: data.interviewStatus,
        entry_url: data.entryUrl,
      },
      { status: data.created ? 201 : 200 },
    );
  } catch (error) {
    console.error('Error creating entry movie applicant:', error);
    return NextResponse.json({ error: 'Internal server error' }, { status: 500 });
  }
});
```

- [ ] **Step 2: route テストを作成**

PR #2144 の route テストを流用する。まず取得:

```bash
git checkout feature/entry-movie-applicant-api -- \
  'services/company-web/src/app/api/companies/[companyCode]/jobs/[jobCode]/entry-movie-applicant/__tests__/route.test.ts'
mkdir -p 'services/company-web/src/app/api/internal/v1/companies/[companyCode]/jobs/[jobCode]/entry-movie-applicant/__tests__'
git mv 'services/company-web/src/app/api/companies/[companyCode]/jobs/[jobCode]/entry-movie-applicant/__tests__/route.test.ts' \
       'services/company-web/src/app/api/internal/v1/companies/[companyCode]/jobs/[jobCode]/entry-movie-applicant/__tests__/route.test.ts'
```

次に route.test.ts 内の URL を新パスに修正(1 箇所):

```typescript
// 変更前
return new NextRequest(new URL(`/api/companies/${COMPANY_CODE}/jobs/${JOB_CODE}/entry-movie-applicant`, HOST), {
// 変更後
return new NextRequest(
  new URL(`/api/internal/v1/companies/${COMPANY_CODE}/jobs/${JOB_CODE}/entry-movie-applicant`, HOST),
  {
```

冒頭のファイルコメントも新パスに合わせて `/api/internal/v1/...` に書き換える。
旧パスの空ディレクトリが残る場合は削除する(`find services/company-web/src/app/api/companies -type d -empty -delete`)。

- [ ] **Step 3: テストが通ることを確認**

```bash
npx vitest run 'src/app/api/internal/v1/companies/[companyCode]/jobs/[jobCode]/entry-movie-applicant/__tests__/route.test.ts'
```

Expected: PASS(5 tests)

- [ ] **Step 4: コミット**

```bash
git add 'services/company-web/src/app/api/internal/'
git commit -m "feat(company-web): E動画応募者登録 API を /api/internal/v1 に追加"
```

### Task A3: 冪等性の強化(unique violation 捕捉・条件付き紐付け)

**Files:**
- Modify: `services/company-web/src/libs/entry-movie-applicant.server.ts`
- Modify: `services/company-web/src/libs/__tests__/entry-movie-applicant.server.test.ts`

- [ ] **Step 1: 失敗するテストを追加**

`entry-movie-applicant.server.test.ts` に 2 ケース追加。mock に `mockApplicantUpdateMany` を追加する:

```typescript
// vi.hoisted に追加
mockApplicantUpdateMany: vi.fn(),
// prisma mock の jobApplicant に追加
jobApplicant: { findFirst: mockApplicantFindFirst, update: mockApplicantUpdate, updateMany: mockApplicantUpdateMany },
// beforeEach に追加
mockApplicantUpdateMany.mockReset().mockResolvedValue({ count: 1 });
```

```typescript
  it('作成時の unique violation(P2002)は既存データを再検索し created: false で返す', async () => {
    const { Prisma } = await import('@prisma/client');
    mockTransaction.mockRejectedValueOnce(
      new Prisma.PrismaClientKnownRequestError('Unique constraint failed', {
        code: 'P2002',
        clientVersion: 'test',
      }),
    );
    // 冪等検索(1回目 null)→ user×job 検索(null)→ P2002 後の再検索(既存行)
    mockApplicantFindFirst
      .mockResolvedValueOnce(null)
      .mockResolvedValueOnce(null)
      .mockResolvedValueOnce(applicantRow());

    const result = await createEntryMovieApplicant(COMPANY_CODE, JOB_CODE, VALID_INPUT);

    expect(result.error).toBeNull();
    expect(result.data).toMatchObject({ created: false, clientEntryId: CLIENT_ENTRY_ID });
  });

  it('紐付け update の競合(updateMany count=0 で別 ID が入っていた)は 409 を返す', async () => {
    mockUserFindUnique.mockResolvedValue({ id: USER_ID });
    mockApplicantFindFirst
      .mockResolvedValueOnce(null) // 冪等検索
      .mockResolvedValueOnce(applicantRow({ clientEntryId: null })) // user×job 検索
      .mockResolvedValueOnce(applicantRow({ clientEntryId: 'other-entry-id' })); // 競合後の再取得
    mockApplicantUpdateMany.mockResolvedValue({ count: 0 });

    const result = await createEntryMovieApplicant(COMPANY_CODE, JOB_CODE, VALID_INPUT);

    expect(result.data).toBeNull();
    expect(result.error).toMatchObject({ status: 409 });
  });
```

既存の「clientEntryId を紐付けて created: false」テストは `mockApplicantUpdate` → `mockApplicantUpdateMany`(where に `clientEntryId: null` を含む)+ 再取得 `mockApplicantFindFirst` 3 回目に `applicantRow()` を返す形に修正する。

- [ ] **Step 2: テストが失敗することを確認**

```bash
npx vitest run src/libs/__tests__/entry-movie-applicant.server.test.ts
```

Expected: FAIL(新規 2 ケース + 修正した紐付けケース)

- [ ] **Step 3: lib を実装**

`entry-movie-applicant.server.ts` の変更点(3 箇所):

import に Prisma を追加:

```typescript
import { Prisma } from '@prisma/client';
```

紐付けブロックを条件付き update に差し替え(既存の `if (sameJobApplicant) {...}` 内):

```typescript
  if (sameJobApplicant) {
    if (sameJobApplicant.clientEntryId && sameJobApplicant.clientEntryId !== input.clientEntryId) {
      return {
        data: null,
        error: { message: 'Applicant already registered with a different client_entry_id', status: 409 },
      };
    }
    // 並行リクエストとの競合に備え、clientEntryId が未設定の行だけを更新する。
    // 0 件更新 = 競合相手が先に紐付けた。再取得して一致していれば冪等応答、別 ID なら 409。
    await prisma.jobApplicant.updateMany({
      where: { id: sameJobApplicant.id, clientEntryId: null },
      data: { clientEntryId: input.clientEntryId },
    });
    const linked = await prisma.jobApplicant.findFirstOrThrow({
      where: { id: sameJobApplicant.id },
      select: APPLICANT_SELECT,
    });
    if (linked.clientEntryId !== input.clientEntryId) {
      return {
        data: null,
        error: { message: 'Applicant already registered with a different client_entry_id', status: 409 },
      };
    }
    return { data: toEntryMovieApplicant(linked, input.language, false), error: null };
  }
```

作成トランザクションを P2002 捕捉付きに差し替え:

```typescript
  const invitationCode = await allocateInvitationCode();
  try {
    const created = await prisma.$transaction(async (tx) => {
      const jobApplicant = await tx.jobApplicant.create({
        data: { userId: user.id, jobId: job.id, clientEntryId: input.clientEntryId, isLoginless: true },
        select: { id: true },
      });
      await tx.userEntryMovieSession.create({
        data: { jobApplicantId: jobApplicant.id, invitationCode, language: input.language },
      });
      return tx.jobApplicant.findFirstOrThrow({ where: { id: jobApplicant.id }, select: APPLICANT_SELECT });
    });
    return { data: toEntryMovieApplicant(created, input.language, true), error: null };
  } catch (e) {
    // client_entry_id の部分 unique index(ilink-frontend 側 migration)により、
    // 並行リクエストの同時作成は片方が P2002 で落ちる。冪等応答として既存行を返す。
    if (e instanceof Prisma.PrismaClientKnownRequestError && e.code === 'P2002') {
      const existing = await prisma.jobApplicant.findFirst({
        where: { clientEntryId: input.clientEntryId, deleted: false, job: { companyCode, deleted: false } },
        select: APPLICANT_SELECT,
      });
      if (existing) return { data: toEntryMovieApplicant(existing, input.language, false), error: null };
    }
    throw e;
  }
```

注: `sameJobApplicant` の取得 select から `clientEntryId` の重複キー指定(`{ ...APPLICANT_SELECT, clientEntryId: true }`)は APPLICANT_SELECT に含まれているため `APPLICANT_SELECT` のみに直してよい。`prisma.jobApplicant.update` の import・利用は無くなるので mock からも削除する(テスト側は Step 1 で修正済み)。

- [ ] **Step 4: テストが通ることを確認**

```bash
npx vitest run src/libs/__tests__/entry-movie-applicant.server.test.ts
```

Expected: PASS(全ケース)

- [ ] **Step 5: コミット**

```bash
git add 'services/company-web/src/libs/entry-movie-applicant.server.ts' \
        'services/company-web/src/libs/__tests__/entry-movie-applicant.server.test.ts'
git commit -m "feat(company-web): E動画応募者登録の冪等性を DB 制約前提で強化"
```

### Task A4: 品質ゲート

- [ ] **Step 1: format / lint / 全テスト**

```bash
cd ~/vh/ilink-1/services/company-web
npm run format && npm run lint && npx vitest run
```

Expected: format/lint pass。テストは既存の main 由来の失敗(4 ファイル: use-navigation-with-query 等)以外すべて PASS

- [ ] **Step 2: 型チェック(変更ファイルに限定して確認)**

```bash
npx tsc --noEmit -p tsconfig.json 2>&1 | grep -E "internal-api-guard|entry-movie-applicant|proxy|api/internal" || echo "変更ファイルの型エラーなし"
```

Expected: `変更ファイルの型エラーなし`

- [ ] **Step 3: format による差分があればコミット**

```bash
git status --short
# 差分があるファイルのみ git add(ファイル明示)して
git commit -m "style(company-web): format 適用"
```

---

## Part B: ilink-frontend — client_entry_id 部分 unique index

作業リポジトリ: `~/vh/ilink-frontend`(**注意: 自分の worktree で作業する。他ペインの worktree を触らない**)。ブランチ: `feat/job-applicant-client-entry-id-unique`。

### Task B1: migration 追加

**Files:**
- Create: `prisma/migrations/<timestamp>_add_job_applicants_client_entry_id_unique_index/migration.sql`
- Modify: `prisma/schema.prisma`(JobApplicant にコメント追記)

- [ ] **Step 1: ブランチ作成**

```bash
cd ~/vh/ilink-frontend && git checkout main && git pull --ff-only
git checkout -b feat/job-applicant-client-entry-id-unique
```

- [ ] **Step 2: migration ディレクトリと SQL を作成**

ディレクトリ名の timestamp は `date +%Y%m%d%H%M%S` で採番する。

`migration.sql`:

```sql
-- 並行リクエストによる client_entry_id の二重登録を防ぐ部分 unique index。
-- client_entry_id はテナント横断で一意(workspace 側で保証)のため単独カラムで張る。
-- 部分 index(WHERE 句)は Prisma schema で表現できないため raw SQL で管理する。
CREATE UNIQUE INDEX "job_applicants_client_entry_id_active_key"
  ON "job_applicants" ("client_entry_id")
  WHERE "client_entry_id" IS NOT NULL AND "deleted" = false;
```

- [ ] **Step 3: schema.prisma の JobApplicant にコメントを追記**

`clientEntryId` フィールドの既存コメント行の直後に追加:

```prisma
  // 部分 unique index(client_entry_id, WHERE not null AND deleted=false)を raw SQL migration で管理。
  // Prisma schema では部分 index を表現できない。migration: add_job_applicants_client_entry_id_unique_index
```

- [ ] **Step 4: ローカル DB で migration を適用して検証**

```bash
npx prisma migrate dev --skip-generate
```

Expected: migration 適用成功。既存データに client_entry_id 重複があると失敗する — その場合は dev DB の重複行を確認して解消してから再適用(本番適用前に同じ確認を行う)。

- [ ] **Step 5: 重複登録が DB で拒否されることを確認(手動 SQL)**

```bash
npx prisma db execute --stdin <<'SQL'
BEGIN;
INSERT INTO job_applicants (user_id, job_id, client_entry_id, is_loginless, created_at, updated_at)
SELECT user_id, job_id, 'dup-check-001', true, now(), now() FROM job_applicants LIMIT 1;
INSERT INTO job_applicants (user_id, job_id, client_entry_id, is_loginless, created_at, updated_at)
SELECT user_id, job_id, 'dup-check-001', true, now(), now() FROM job_applicants LIMIT 1;
ROLLBACK;
SQL
```

Expected: 2 本目の INSERT が `duplicate key value violates unique constraint "job_applicants_client_entry_id_active_key"` で失敗(ROLLBACK なので DB は汚れない)

- [ ] **Step 6: コミット・push・draft PR**

```bash
git add prisma/migrations prisma/schema.prisma
git commit -m "feat(prisma): job_applicants.client_entry_id に部分 unique index を追加"
git push -u origin feat/job-applicant-client-entry-id-unique
gh pr create --draft --title "feat(prisma): job_applicants.client_entry_id に部分 unique index を追加" \
  --body "E動画応募者登録 API(ws 中継)の冪等性を DB で担保する。詳細: ilink リポジトリ docs/internal-api/20260816-company-web-internal-design.md"
```

### Task B2: company-web への schema 同期(B1 マージ後)

- [ ] **Step 1: schema-sync 実行**

```bash
cd ~/vh/ilink-1/services/company-web && npm run db:setup
```

Expected: schema.prisma が同期され `npx prisma generate` が走る。差分は JobApplicant のコメントのみ(部分 index は schema 非表現のため)

- [ ] **Step 2: 差分があればコミット**

```bash
git add services/company-web/prisma/schema.prisma
git commit -m "chore(company-web): ilink-frontend から Prisma schema を同期"
```

---

## Part C: terras-gcp-infra + cloudbuild

作業リポジトリ: `~/vh/terras-gcp-infra`。ブランチ: `feature/company-web-internal-service`。まず development のみ。stg/prod は dev 検証(C-4)合格後に同じ差分を展開する。

### Task C1: run-frontend module に ingress 変数を追加

**Files:**
- Modify: `modules/run-frontend/variables.tf`
- Modify: `modules/run-frontend/main.tf:9`

- [ ] **Step 1: variables.tf に追加**

```hcl
variable "ingress" {
  description = "Cloud Run の ingress。内部専用サービスは INGRESS_TRAFFIC_INTERNAL_ONLY を指定する"
  type        = string
  default     = "INGRESS_TRAFFIC_INTERNAL_LOAD_BALANCER"
}
```

- [ ] **Step 2: main.tf の ingress を変数参照に変更**

```hcl
  ingress             = var.ingress
```

- [ ] **Step 3: 既存サービスに差分が出ないことを確認**

```bash
cd environments/development && terraform init -upgrade=false && terraform plan -no-color -lock=false -input=false | grep -E "^Plan:|No changes"
```

Expected: `No changes.`(default 値が現行値と同一のため)

- [ ] **Step 4: コミット**

```bash
git add modules/run-frontend/variables.tf modules/run-frontend/main.tf
git commit -m "feat(run-frontend): ingress を変数化(default は現行値で非破壊)"
```

### Task C2: development に company-web-internal を追加

**Files:**
- Modify: `environments/development/setup_company_web.tf`

- [ ] **Step 1: module 追加**

`setup_company_web.tf` の既存 `module "run-company-admin"` ブロックの直後に、**同ブロックをコピーして**次の変更を加えた `module "run-company-web-internal"` を追加する:

```hcl
# ws↔iLink サーバー間 API 専用の内部サービス。
# 公開ドメイン(外部 LB)経由では到達できないよう、LB に接続せず ingress も INTERNAL_ONLY にする。
# NEG・バックエンドサービス・IAP は作らない。設計: ilink リポジトリ docs/internal-api/20260816-company-web-internal-design.md
module "run-company-web-internal" {
  source            = "../../modules/run-frontend"
  # ... run-company-admin と同一の引数をすべてコピーした上で、以下だけ変える:
  service_name       = "company-web-internal"
  ingress            = "INGRESS_TRAFFIC_INTERNAL_ONLY"
  min_instance_count = 0
  environment_variables = {
    # run-company-admin の environment_variables 全キーをコピーし、以下を追加:
    "ENABLE_WS_INTERNAL_API" = "true"
  }
  # secrets_variables は run-company-admin と同一
}
```

コピー元と変更点(service_name / ingress / min_instance_count / ENABLE_WS_INTERNAL_API 追加)以外に差分を作らないこと。NEG(`google_compute_region_network_endpoint_group`)や backend service はこのサービス用には**作らない**。

- [ ] **Step 2: plan で追加リソースのみであることを確認**

```bash
cd environments/development && terraform plan -no-color -lock=false -input=false | tail -5
```

Expected: `Plan: N to add, 0 to change, 0 to destroy.`(add は run-company-web-internal 関連のみ)

- [ ] **Step 3: コミット**

```bash
git add environments/development/setup_company_web.tf
git commit -m "feat(development): company-web-internal(ws↔iLink 内部 API 専用サービス)を追加"
```

### Task C3: cloudbuild.yaml に内部サービスへのデプロイを追加(ilink リポジトリ)

**Files:**
- Modify: `services/company-web/cloudbuild.yaml`(ilink リポジトリ、Part A のブランチ)
- Modify: `environments/development/setup_company_web.tf` の cloudbuild substitutions(terras-gcp-infra)

- [ ] **Step 1: substitutions のデフォルトを追加**

`cloudbuild.yaml` 冒頭の `substitutions:` に追加:

```yaml
  _CLOUD_RUN_SERVICE_INTERNAL: ''
```

- [ ] **Step 2: deploy step の直後に internal デプロイ step を追加**

既存 `id: deploy` step の後に追加(traffic step の waitFor も更新する):

```yaml
  # 7b) 内部専用サービスへ同一イメージをデプロイ(_CLOUD_RUN_SERVICE_INTERNAL が空ならスキップ)。
  #     同一ビルドの :latest を続けてデプロイするため公開側とバージョンずれしない。
  #     env は公開側の env.yaml に内部 API フラグを足したものを使う。
  - name: 'gcr.io/google.com/cloudsdktool/cloud-sdk'
    id: deploy-internal
    waitFor: ['deploy']
    entrypoint: 'bash'
    args:
      - '-c'
      - |
        set -euo pipefail
        if [[ -z "${_CLOUD_RUN_SERVICE_INTERNAL}" ]]; then
          echo "SKIP: _CLOUD_RUN_SERVICE_INTERNAL is empty"
          exit 0
        fi

        cp /workspace/env.yaml /workspace/env-internal.yaml 2>/dev/null || touch /workspace/env-internal.yaml
        echo 'ENABLE_WS_INTERNAL_API: "true"' >> /workspace/env-internal.yaml

        ARGS=()
        if [[ -s /workspace/env-internal.yaml ]]; then
          ARGS+=( --env-vars-file /workspace/env-internal.yaml )
        fi

        gcloud run deploy ${_CLOUD_RUN_SERVICE_INTERNAL} \
          --image asia-northeast1-docker.pkg.dev/${_PROJECT_ID}/${_REPOSITORY_NAME}/${_SERVICE_NAME}:latest \
          --region asia-northeast1 \
          --project ${_PROJECT_ID} \
          "$${ARGS[@]}"

        gcloud run services update-traffic ${_CLOUD_RUN_SERVICE_INTERNAL} \
          --to-latest \
          --region asia-northeast1 \
          --project ${_PROJECT_ID}
```

- [ ] **Step 3: terras-gcp-infra 側の cloudbuild substitutions に実値を追加(development)**

`environments/development/setup_company_web.tf` の `module "cloudbuild-company-admin"` の `substitutions` に追加:

```hcl
    _CLOUD_RUN_SERVICE_INTERNAL = "company-web-internal-${var.project_name}-${var.environment}"
```

注意: module `run-frontend` のサービス名は `${var.service_name}-${var.project_id}` 形式。既存の `_CLOUD_RUN_SERVICE` の値と同じ命名規則(`company-web-...` の実値)に合わせること。**plan 前に既存 `_CLOUD_RUN_SERVICE` の値と `run-company-admin` の実サービス名を突き合わせ、同じ規則で internal 名を決める。K_SERVICE 判定はサービス名が `company-web-internal` で始まることに依存する。**

- [ ] **Step 4: コミット(両リポジトリ)**

```bash
# ilink リポジトリ
git add services/company-web/cloudbuild.yaml
git commit -m "feat(company-web): 内部専用サービスへの同一イメージデプロイを cloudbuild に追加"
# terras-gcp-infra リポジトリ
git add environments/development/setup_company_web.tf
git commit -m "feat(development): company-web-internal のデプロイ substitution を追加"
```

### Task C4: development 適用と検証

- [ ] **Step 1: terraform apply(development)**

```bash
cd ~/vh/terras-gcp-infra/environments/development && terraform apply
```

- [ ] **Step 2: ilink 側 PR をマージ or dev ブランチ反映後、Cloud Build 実行を確認**

dev トリガー(push_condition の dev 相当ブランチ)で build が走り、`deploy-internal` step が成功することを Cloud Build ログで確認。

- [ ] **Step 3: 到達性の検証(4 点)**

```bash
# 1) 内部サービスの URL を取得
gcloud run services describe company-web-internal-<project_name>-development \
  --region asia-northeast1 --project <dev-project-id> --format 'value(status.url)'

# 2) インターネットから run.app 直叩き → 404/403(Google Frontend が遮断)を確認
curl -s -o /dev/null -w '%{http_code}\n' -X POST '<internal-url>/api/internal/v1/companies/x/jobs/y/entry-movie-applicant'
# Expected: 404(Cloud Run の ingress 遮断応答)

# 3) 公開ドメインから /api/internal/ → 404(アプリの出し分け)を確認
curl -s -o /dev/null -w '%{http_code}\n' -X POST \
  'https://company.<dev-domain>/api/internal/v1/companies/x/jobs/y/entry-movie-applicant'
# Expected: 404

# 4) workspace dev(または共有 VPC 内の踏み台)から内部 URL へ実データで POST → 201/200 を確認
#    (workspace チームの疎通確認と合同で実施)
```

- [ ] **Step 4: 監視対象の確認**

エラーログ通知(cloudrun-error-log-notifier 等)の対象定義を確認し、サービス名列挙型なら `company-web-internal` を追加する。ログフィルタが全サービス対象なら対応不要 — どちらかを確認して結果を記録する。

---

## Part D: workspace チームへの連絡(実装ではなく文面)

- [ ] **Step 1: dev 検証(C4)後、以下を Slack スレッドに投稿**

内容(文面はユーザーが調整):
1. 内部サービスの dev URL と、env `ILINK_COMPANY_WEB_INTERNAL_HOST` としての設定依頼。E動画応募者登録 API はこの URL の `/api/internal/v1/companies/{companyCode}/jobs/{jobCode}/entry-movie-applicant` を呼ぶ
2. リクエスト/レスポンス仕様(client_entry_id 必須、201/200 冪等、entry_url 返却)
3. **API 契約の前提の認識合わせ**: client_entry_id は応募単位に一意で、別募集への使い回し・企業間の重複がないこと(workspace 側保証)
4. 認証ヘッダー・Origin ヘッダーは不要
5. 大谷さん向け: 不在中の進捗一報(依頼どおり)

---

## 完了条件

- [ ] Part A: `/api/internal/v1/` で応募者登録 API が動作し、テスト・lint・format が通る
- [ ] Part B: dev DB に部分 unique index が適用され、schema-sync 済み
- [ ] Part C: dev に company-web-internal がデプロイされ、検証 4 点(内部 201/公開 404×2/冪等 200)が通る
- [ ] Part D: workspace へ接続情報と前提を連絡済み
- [ ] PR #2144 をクローズ(本計画の PR に置き換え)
- [ ] stg / production-entry-interview へ同一差分を展開(別途リリース手順に従う)
