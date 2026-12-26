# Route Handler と server のテスト

Route Handler（`route.ts`）と、DB を読み書きする server 処理（`*.server.ts`、`libs/resources/` / `libs/composites/` など）のテストの方針。

ilink（company-web）と ilink-frontend は同じ構成のガイドラインを持つ。見出しに **【リポジトリ固有】** と付けた節だけがリポジトリごとに違い、それ以外の本文は両リポジトリで同じ。

## 目次

1. 何を確かめるか
2. Route Handler は関数を直接呼ぶ
3. prisma のモックで確かめること
4. where で行を選ぶロジックは、where を解釈する簡易 DB で確かめる
5. 書かないテスト
6. 手元での実行
7. 置き場・実行環境・実行コマンド・実例【リポジトリ固有】
8. チェックリスト

---

## 1. 何を確かめるか

| 確かめること | 例 |
|---|---|
| 認可 | 未ログイン・他テナント・権限不足で弾く |
| 入力検証 | 不正なパラメータ・body で 400 を返す |
| ステータスコードとレスポンス | 正常時の `response.json()` 全体、見つからないときの 404 |
| DB に渡す条件 | テナント・論理削除・絞り込みの where |
| 行の選び方 | 絞り込み・並び順・重複・冪等性の結果 |

テストを書く前に、確かめる振る舞いを「正常系 / 異常系」で漏れなく重複なく分解し、ファイル先頭のコメントに書く。ケースは input と expected の組の配列で列挙し、1 つのテスト本体で回す。expected はハードコードし、テスト対象の定数から組み立てない。

---

## 2. Route Handler は関数を直接呼ぶ

依存（DB・認証・外部 API）だけを `vi.mock` で差し替え、`GET` / `POST` などを直接呼んで `response.status` と `await response.json()` を確かめる。動的セグメントは第 2 引数の `params` に `Promise` で渡す。

```typescript
import { NextRequest } from 'next/server';
import { beforeEach, describe, expect, it, vi } from 'vitest';

import { prisma } from '@/libs/prisma';

import { GET } from '../route';

vi.mock('@/libs/prisma', () => ({
  // その route が使うモデルとメソッドだけを定義する
  prisma: { job: { findFirst: vi.fn() } },
}));

const COMPANY_CODE = 'company-a';
const JOB_CODE = 'job-1';

describe('GET /api/companies/[companyCode]/jobs/[jobCode]', () => {
  beforeEach(() => {
    vi.clearAllMocks();
  });

  it('他社の募集は 404 を返す', async () => {
    vi.mocked(prisma.job.findFirst).mockResolvedValue(null);

    const request = new NextRequest(`http://localhost/api/companies/${COMPANY_CODE}/jobs/${JOB_CODE}`);
    const response = await GET(request, { params: Promise.resolve({ companyCode: COMPANY_CODE, jobCode: JOB_CODE }) });

    // 所属企業で絞り込んで引く
    expect(prisma.job.findFirst).toHaveBeenCalledWith(
      expect.objectContaining({ where: expect.objectContaining({ code: JOB_CODE, company: { code: COMPANY_CODE } }) }),
    );
    // 見つからなければ 404
    expect(response.status).toBe(404);
  });
});
```

- 時刻に依存する処理は `vi.useFakeTimers()` と `vi.setSystemTime()` を使い、`afterEach` で `vi.useRealTimers()` に戻す。環境変数を書き換えたら `afterEach` で戻す。
- 認可の分岐（未ログイン・他テナント・権限不足）は、ケースの配列で列挙する。

---

## 3. prisma のモックで確かめること

- **where は `expect.objectContaining` で、テナント・論理削除・絞り込みの条件を確かめる。** これが漏れるとテナント越えや削除済み行の混入になるので、テストで担保する価値が高い。
- **select / include を逐語で写した `toHaveBeenCalledWith` は書かない。** 取得する列を 1 つ足すたびにテストが落ち、確かめているのは「実装を書き写したこと」だけになる。返す列が仕様なら、レスポンスの `toEqual` で確かめる。
- モックは、その処理が実際に使うモデルとメソッドだけを `vi.fn()` で定義する。

---

## 4. where で行を選ぶロジックは、where を解釈する簡易 DB で確かめる

`mockResolvedValueOnce` で戻り値を積むモックは、**where を見ずに積んだ順で値を返す**。そのため「どの行を選ぶか」がテスト対象のとき、実装から絞り込みを外してもテストが通る。落ちるのは引数のアサーションだけで、DB がその条件で何を返すかは確かめていない。

絞り込み・並び順・重複・テナントの突合がテスト対象なら、行の配列を持ち、where で filter して返す簡易 DB に差し替える。where が使う演算子（等値・`in` など）だけを解釈すれば足りる。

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

- 書いたら、**実装から絞り込みを 1 つ外して、そのテストが落ちることを確かめる**。落ちなければ何も検証していない。
- 一意制約が仕様に関わるなら、簡易 DB の create で実 DB と同じ単位の重複を `P2002` で投げる。
- 同じ簡易 DB を複数のテストファイルで使うなら helpers に置く（置き場は 7 章）。
- `mockResolvedValueOnce` を使うときは、分岐によって消費されなかった値が次のテストに漏れる。`beforeEach` で `mockReset()` する。

---

## 5. 書かないテスト

| 書かないもの | 理由 | 代わりに |
|---|---|---|
| prisma の select / include を逐語で写す `toHaveBeenCalledWith` | 取得する列を足すたびに落ち、実装を書き写したことしか確かめていない | where を `objectContaining` で、返す列はレスポンスの `toEqual` で確かめる（3 章） |
| 行の選び方を `mockResolvedValueOnce` の戻り値だけで確かめるテスト | where を見ずに積んだ順で返すので、絞り込みを外しても通る | where を解釈する簡易 DB で確かめる（4 章） |
| 実 DB / 実 API が無い環境で `if (process.env.X) return;` のように本体を飛ばすテスト | その環境変数がある CI では何も確かめずに成功する | 依存を `vi.mock` で差し替える |

---

## 6. 手元での実行

変更したファイルに関係するテストだけを実行する。

```bash
vitest related <変更した route.ts / *.server.ts ...> --run
```

- `related` は import をたどって、渡したファイルに依存するテストを選ぶ。テストファイル自体を渡すと、そのテストも実行する。
- `--run` を付けないとウォッチモードになり、TTY の無いバックグラウンド実行では終わらない。
- PR の CI も、差分から import をたどれるテストだけを実行する（`vitest run --changed`）。
- **テストが `fs` で読む fixture（CSV・JSON など）は import に現れない。** fixture だけを変えたときは `related` でも CI でも該当テストが選ばれないので、`vitest run <テストファイル>` で明示的に実行する。
- CI は `TZ=Asia/Tokyo` で実行する。日付を扱う処理は、手元でも同じタイムゾーンで確かめる。

---

## 7. 置き場・実行環境・実行コマンド・実例【リポジトリ固有】

### 置き場

| 対象 | 置き場 |
|---|---|
| Route Handler | `route.ts` と同じ階層の `__tests__/route.test.ts` |
| libs（`resources/` / `composites/`） | `src/libs/__tests__/` に、`resources/` / `composites/` の構成をなぞって置く |
| where を解釈する簡易 DB | `src/libs/__tests__/helpers/<対象>-fake-prisma.ts` |

### 実行環境

- company-web の vitest は既定の環境が node。route / libs のテストに環境の指定は要らない。
- setup ファイルは無い。認証などのモックは、そのテストファイルで `vi.mock` する。
- `server-only` を import するモジュールをテストするときは `vi.mock('server-only', () => ({}))` を置く。
- `@prisma/client` の実行時クラス（`Prisma.PrismaClientKnownRequestError` など）を使うテストは、Prisma Client が生成済みでないと落ちる。CI は `prisma generate` してから実行する。

### 実行コマンド

vitest は `services/company-web` で実行する。worktree では `pnpm run` を使わず、`node_modules/.bin/vitest` を直接呼ぶ（pnpm の依存検証が install を走らせ、symlink 先の node_modules を張り替えることがある）。

```bash
cd services/company-web
./node_modules/.bin/vitest related src/libs/resources/jobs/jobs.server.ts --run
./node_modules/.bin/vitest run src/utils/__tests__/applicant-document-sheet/read-sheet.test.ts
```

### 実例

| 内容 | ファイル |
|---|---|
| where を解釈する簡易 DB（等値・`in`・一意制約） | `src/libs/__tests__/helpers/job-label-fake-prisma.ts` と、それを使う `src/libs/__tests__/composites/job-label/` |
| Route Handler のテスト | `src/app/api/**/__tests__/route.test.ts` |

---

## 8. チェックリスト

- [ ] 確かめる振る舞いを正常系 / 異常系で分解し、ファイル先頭のコメントに書いたか
- [ ] 認可の分岐（未ログイン・他テナント・権限不足）をケースとして列挙したか
- [ ] モックは、その処理が実際に使うモデルとメソッドだけか
- [ ] where は `objectContaining` で確かめ、select / include を逐語で写していないか
- [ ] 行の選び方がテスト対象なら、where を解釈する簡易 DB を使い、絞り込みを外すと落ちることを確かめたか
- [ ] `beforeEach` でモックをリセットしたか（`mockResolvedValueOnce` を使うなら `mockReset()`）
- [ ] `vitest related <変更ファイル> --run` が通るか。fs で読む fixture を変えたなら、該当テストを明示的に実行したか
