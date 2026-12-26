# Next.js App Router API Conventions

このドキュメントは、ilink プロジェクトにおける Next.js App Router API Routes の詳細な規約を定義します。

## 1. URL設計規約

### 1.1 リソース指向設計

- **URLはリソース（名詞）を表現する**
  - ✅ 良い例: `/api/users/123` - ID 123のユーザーリソース
  - ❌ 悪い例: `/api/getUser/123` - 動詞を含むURL

- **リソースの階層構造を明確にする**
  - ✅ 良い例: `/api/users/123/interviews/456`
  - ❌ 悪い例: `/api/getUserInterview/123/456`

- **資源名は Prisma モデル名に正直な kebab-case にする（DB単位の命名）**
  - ✅ 良い例: `UserFormResponse` → `user-form-response`、`UserApplicantSummary` → `user-applicant-summary`
  - ❌ 悪い例: `submitted-documents`（実体は UserFormResponse の file-upload 行）、`ap-report`（複数テーブルの集約で対応するモデルが無い）
  - 表示・画面都合の概念名を API の資源名にしない。資源名を見ればどのテーブルか分かる状態を保つ
  - 既存の複数形コレクション（`companies` / `jobs` / `users` / `job-route-urls` 等）はそのまま維持する（改名しない）

- **データ取得の階層とURLの階層を一致させる**
  - 実際のデータモデルが `interviewSession` → `feedbackReport` → `dialogueEvaluation` の場合
  - ✅ 良い例: `/api/interview-sessions/123/feedback-report/dialogue-evaluation`
  - ❌ 悪い例: `/api/feedback/123/messages` - 階層構造が不明確

### 1.2 配置とネスト構造

- **テナント階層（companies / jobs）を省略しない**。企業・求人に属するデータの API は `/api/companies/[companyCode]/jobs/[jobCode]/` 配下に生やす。ネストが深くなること自体は問題ではなく、データの所属関係を URL が表現していることを優先する
- **セッション配下の新規リソース**は `/api/companies/[companyCode]/jobs/[jobCode]/interview-sessions/[sessionId]/<resource>` に配置し、Route Handler で session が companyCode / jobCode に属することを必ず検証する

```
# ✅ 推奨パターン（テナント階層下・資源名はモデル名）
/api/companies/[companyCode]/jobs/[jobCode]/interview-sessions/[sessionId]/user-form-response

# ❌ 避けるべきパターン（テナント階層の省略）
/api/interview-sessions/[sessionId]/submitted-documents
/api/user-form-responses?sessionId=101
```

- `/api/interview-sessions/[sessionId]/` 直下の既存ルート（video-url / feedback-report 等）は**旧配置**。流用は可だが、新規 API で配置を真似しない（既存分の移設は別途判断）

### 1.3 行リソース原則（集約・射影 API の禁止）

- **API は 1 Prisma モデルの「行」を返すだけ**にする。複数テーブルの join・集約・射影・表示整形は API に持ち込まず、呼び出し側（hooks）の責務とする（PR #1776 で確立した方針）
  - ❌ 集約API: 複数テーブルを join した「レポート」型レスポンス（例: `ap-report`）
  - ❌ 射影API: 行から導出できる一覧の切り出し（例: `session-evaluation-states` = session-evaluations の state distinct。全行取得から hooks 側で導出する）
- 行の絞り込みはクエリパラメータで表現する（例: `?fieldType=file-upload`）
- **必要な行が既存ルートで取得できる場合は新設せず流用する**（例: 設問・選択肢は `job-entry-movie-configs`、評価行は `feedback-report/session-evaluations`）
- 例外: 複数テーブルの集約が必要な internal API（`/api/internal/`）は、集約処理を `src/libs/composites/<概念>/` に置き、Route Handler はそれを呼ぶだけにする（[libs/README.md](/services/company-web/src/libs/README.md)）

## 2. ファイル構造規約

### 2.1 ディレクトリ構造

```
# RESTful リソース設計
src/app/api/
├── {resources}/                    # 既存コレクションは複数形（companies, jobs, users）
│   ├── route.ts                    # 一覧操作（GET: 一覧, POST: 作成）
│   └── [{resourceId}]/             # 動的セグメント
│       ├── route.ts                # 個別操作（GET, PUT, DELETE）
│       └── {sub-resources}/        # ネストリソース（新規は Prisma モデル名の kebab-case）
│           └── route.ts
```

libs / utils / configs / types の配置は [libs/README.md](/services/company-web/src/libs/README.md) が正本。要点:

```
src/libs/resources/<table>/<table>.server.ts     1 テーブルの行（find<Resources>・<MODEL>_SELECT・そのテーブルだけの条件）
src/libs/resources/<table>/<table>.<用途>.server.ts  そのテーブルだけで閉じる特殊な読み方
src/libs/composites/<概念>/<役割>.server.ts      複数テーブルをまとめる処理（テナント分離もここ）
src/utils/[<概念>/]                             DB・env を使わない純粋な関数
src/configs/                                    定義・企業ごとの設定（libs を import しない）
src/types/<概念>.ts                             条件の型・DTO 型（BigInt→string・日付→ISO 文字列・QUERY_KEYS）
```

- Route Handler は企業の確認・`withAuditLog`・レスポンスだけにする。検証は utils、DB アクセスと組み立ては libs（`{ data, error }` 返却・validate before mutate）
- 依存の向きは route → composites → resources。resources は他の resources・composites を import しない
- 既存のフラットな `src/libs/*.server.ts` はそのまま使える。新規に書く処理と手を入れる処理から上の構成に寄せる

### 2.2 命名規則

```
# ディレクトリ: kebab-case
interview-sessions/
feedback-report/
ats-config/

# 動的セグメント: camelCase in brackets
[companyCode]/
[jobCode]/
[sessionId]/
[userId]/

# ファイル: 常に route.ts
route.ts
```

libs / utils / types のファイルとディレクトリも kebab-case にする。

```
# ユーティリティ
helper-name.ts               # ヘルパー関数
helper-name.test.ts          # ヘルパーのテスト

# サーバー専用（Prisma・env を使う）
<table>.server.ts            # 配置は §2.1、書き方は §12

# 型定義
types.ts                     # ローカル型定義
index.ts                     # 公開型定義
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

## 3. Route Handler 構造規約

### 3.1 Import 順序

```typescript
// 1. Next.js
import { NextResponse, type NextRequest } from 'next/server';

// 2. External libraries
import { Storage } from '@google-cloud/storage';

// 3. Internal absolute imports (@/)
import { prisma } from '@/libs/prisma';

// 4. Relative imports
import { helperName } from './helper-name';

// 5. Types (必要な場合)
import type { Job, Company } from '@prisma/client';
```

### 3.2 RouteParams 型定義

```typescript
// 動的ルートの場合は必ず型を定義
type RouteParams = {
  params: Promise<{ companyCode: string; jobCode: string }>;
};

// 単一パラメータの場合
type RouteParams = {
  params: Promise<{ sessionId: string }>;
};

// インライン定義も可（シンプルな場合）
export async function GET(
  request: NextRequest,
  { params }: { params: Promise<{ id: string }> },
) {
  // ...
}
```

### 3.3 関数シグネチャ

```typescript
/**
 * [METHOD] /api/path/to/endpoint
 * エンドポイントの説明
 */
export async function GET(request: NextRequest, { params }: RouteParams) {
  // 実装
}

export async function POST(request: NextRequest, { params }: RouteParams) {
  // 実装
}

export async function PUT(request: NextRequest, { params }: RouteParams) {
  // 実装
}

export async function DELETE(request: NextRequest, { params }: RouteParams) {
  // 実装
}
```

## 4. パラメータ処理規約

### 4.1 パスパラメータの取得

```typescript
export async function GET(request: NextRequest, { params }: RouteParams) {
  // params は Promise なので await が必要
  const { companyCode, jobCode } = await params;

  // バリデーション
  if (!companyCode || !jobCode) {
    return NextResponse.json(
      { error: 'Company code and job code are required' },
      { status: 400 }
    );
  }

  // 処理続行
}
```

### 4.2 リクエストボディの取得

```typescript
export async function POST(request: NextRequest, { params }: RouteParams) {
  const { companyCode, jobCode } = await params;
  const body = await request.json();

  // ボディのバリデーション
  if (body.daysAfterMax === undefined || body.daysAfterDefault === undefined) {
    return NextResponse.json(
      { error: 'daysAfterMax and daysAfterDefault are required' },
      { status: 400 }
    );
  }

  // 型バリデーション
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

  // 処理続行
}
```

### 4.3 クエリパラメータの取得

```typescript
export async function GET(request: NextRequest, { params }: RouteParams) {
  const { searchParams } = new URL(request.url);
  const page = parseInt(searchParams.get('page') || '1', 10);
  const limit = parseInt(searchParams.get('limit') || '20', 10);
  const search = searchParams.get('search') || '';

  // 処理続行
}
```

### 4.4 クエリパラメータの使用指針

クエリパラメータは以下の用途に使用する：

- **フィルタリング**: `?status=active&category=engineer`
- **ソート**: `?sort=createdAt&order=desc`
- **ページネーション**: `?page=2&limit=20`
- **検索**: `?search=keyword`

**注意**: リソースの動作変更にはクエリパラメータを使用しない

## 5. Prisma クエリ規約

### 5.1 SELECT の明示

```typescript
// OK: 必要なフィールドを明示的に select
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

// NG: select なしで全フィールド取得（不要なデータが含まれる可能性）
const job = await prisma.job.findFirst({
  where: { id: jobId },
});
```

### 5.2 論理削除のフィルタリング

```typescript
// 取得時は常に deleted: false を含める
const jobs = await prisma.job.findMany({
  where: {
    companyCode: companyCode,
    deleted: false,  // 必須
  },
  orderBy: {
    createdAt: 'desc',
  },
});
```

### 5.3 リレーション取得

```typescript
const job = await prisma.job.findFirst({
  where: { id: jobId, deleted: false },
  select: {
    id: true,
    code: true,
    // 1対1 リレーション
    company: {
      select: {
        id: true,
        code: true,
        name: true,
      },
    },
    // 1対1 リレーション（nullable）
    usagePeriod: {
      select: {
        startDate: true,
        endDate: true,
      },
    },
    // 1対多 リレーション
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

### 5.4 Upsert パターン

```typescript
// 既存レコードがあれば更新、なければ作成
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

### 5.5 Select の共通化（定数化）

同じ select を複数箇所で使用する場合は、定数として定義して重複を排除する。

```typescript
// OK: 定数として定義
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

// GET と PUT で共通利用
export async function GET(_request: NextRequest, { params }: RouteParams) {
  const job = await prisma.job.findFirst({
    where: { ... },
    select: JOB_SELECT,
  });
  return NextResponse.json(job);
}

export async function PUT(request: NextRequest, { params }: RouteParams) {
  // ... 更新処理
  const result = await prisma.job.findFirst({
    where: { id: existingJob.id },
    select: JOB_SELECT,
  });
  return NextResponse.json(result);
}

// NG: 同じ select を複数箇所にコピペ
export async function GET(...) {
  const job = await prisma.job.findFirst({
    select: { id: true, code: true, ... },  // 重複
  });
}

export async function PUT(...) {
  const result = await prisma.job.findFirst({
    select: { id: true, code: true, ... },  // 重複
  });
}
```

## 6. レスポンス規約

### 6.1 成功レスポンス

```typescript
// GET: 単一リソース
return NextResponse.json(job);

// GET: 一覧
return NextResponse.json(jobs);

// POST: 作成成功（201）
return NextResponse.json(createdResource, { status: 201 });

// PUT/PATCH: 更新成功
return NextResponse.json(updatedResource);

// DELETE: 削除成功
return NextResponse.json({ message: 'Resource deleted successfully' });
```

### 6.2 エラーレスポンス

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

## 7. エラーハンドリング規約

### 7.1 標準パターン

```typescript
export async function GET(request: NextRequest, { params }: RouteParams) {
  try {
    const { companyCode, jobCode } = await params;

    // パラメータバリデーション
    if (!companyCode || !jobCode) {
      return NextResponse.json(
        { error: 'Company code and job code are required' },
        { status: 400 }
      );
    }

    // リソース存在確認
    const job = await prisma.job.findFirst({
      where: { companyCode, code: jobCode, deleted: false },
    });

    if (!job) {
      return NextResponse.json({ error: 'Job not found' }, { status: 404 });
    }

    // 処理
    return NextResponse.json(job);

  } catch (error) {
    // エラーログ（コンテキスト付き）
    console.error('Error fetching job:', error);

    // 汎用エラーレスポンス
    return NextResponse.json(
      { error: 'Internal server error' },
      { status: 500 }
    );
  }
}
```

### 7.2 エラーログのコンテキスト

```typescript
// OK: 何の操作でエラーが発生したか明確
console.error('Error fetching job:', error);
console.error('Error creating ATS config:', error);
console.error('Error updating job:', error);
console.error('Error deleting ATS config:', error);

// NG: コンテキストなし
console.error(error);
console.error('Error:', error);
```

## 8. CRUD 実装パターン

> **注意**: 以下のコード例はハンドラ内の処理フロー（バリデーション→取得→レスポンス）の参考。新規実装では DB アクセスを `libs/{model}.server.ts` に分離し、Route Handler は薄く保つ（§2.1 / PR #1776 参照）。

### 8.1 一覧取得（GET）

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

### 8.2 ページネーション付き一覧取得（GET）

```typescript
export async function GET(
  request: NextRequest,
  { params }: { params: Promise<{ companyCode: string }> },
) {
  try {
    const { companyCode } = await params;
    const { searchParams } = new URL(request.url);

    // ページネーションパラメータ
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

    // 並列でデータ取得と件数取得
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

### 8.3 詳細取得（GET）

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
        // ... 詳細フィールド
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

### 8.4 作成（POST）

```typescript
export async function POST(request: NextRequest, { params }: RouteParams) {
  try {
    const { companyCode, jobCode } = await params;
    const body = await request.json();

    // パラメータバリデーション
    if (!companyCode || !jobCode) {
      return NextResponse.json(
        { error: 'Company code and job code are required' },
        { status: 400 }
      );
    }

    // ボディバリデーション
    if (body.requiredField === undefined) {
      return NextResponse.json(
        { error: 'requiredField is required' },
        { status: 400 }
      );
    }

    // 親リソース存在確認
    const job = await prisma.job.findFirst({
      where: { companyCode, code: jobCode, deleted: false },
    });

    if (!job) {
      return NextResponse.json({ error: 'Job not found' }, { status: 404 });
    }

    // 重複チェック（必要な場合）
    const existing = await prisma.someModel.findFirst({
      where: { jobId: job.id, deleted: false },
    });

    if (existing) {
      return NextResponse.json(
        { error: 'Resource already exists' },
        { status: 409 }
      );
    }

    // 作成
    const created = await prisma.someModel.create({
      data: {
        jobId: job.id,
        // ... 他のフィールド
      },
      select: {
        id: true,
        // ... 返却フィールド
      },
    });

    return NextResponse.json(created, { status: 201 });
  } catch (error) {
    console.error('Error creating resource:', error);
    return NextResponse.json({ error: 'Internal server error' }, { status: 500 });
  }
}
```

### 8.5 更新（PUT）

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

    // 更新対象の存在確認
    const existing = await prisma.job.findFirst({
      where: { companyCode, code: jobCode, deleted: false },
    });

    if (!existing) {
      return NextResponse.json({ error: 'Job not found' }, { status: 404 });
    }

    // 更新
    const updated = await prisma.job.update({
      where: { id: existing.id },
      data: {
        title: body.title,
        isActive: body.isActive,
        // ... 更新フィールド
      },
      select: {
        id: true,
        // ... 返却フィールド
      },
    });

    return NextResponse.json(updated);
  } catch (error) {
    console.error('Error updating job:', error);
    return NextResponse.json({ error: 'Internal server error' }, { status: 500 });
  }
}
```

### 8.6 削除（DELETE）- 論理削除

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

    // 削除対象の存在確認
    const existing = await prisma.someModel.findFirst({
      where: { /* 条件 */, deleted: false },
    });

    if (!existing) {
      return NextResponse.json({ error: 'Resource not found' }, { status: 404 });
    }

    // 論理削除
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

## 9. バリデーション規約

### 9.1 数値バリデーション

```typescript
// 非負整数のバリデーション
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

### 9.2 文字列バリデーション

```typescript
// 必須文字列
if (!body.title || typeof body.title !== 'string') {
  return NextResponse.json(
    { error: 'title is required and must be a string' },
    { status: 400 }
  );
}

// 文字数制限
if (body.title.length > 100) {
  return NextResponse.json(
    { error: 'title must be 100 characters or less' },
    { status: 400 }
  );
}
```

### 9.3 日付バリデーション

```typescript
// 日付文字列をパース
const startDate = new Date(body.startDate);
const endDate = new Date(body.endDate);

// 有効な日付かチェック
if (isNaN(startDate.getTime()) || isNaN(endDate.getTime())) {
  return NextResponse.json(
    { error: 'Invalid date format' },
    { status: 400 }
  );
}

// 日付の順序チェック
if (startDate > endDate) {
  return NextResponse.json(
    { error: 'startDate must be before endDate' },
    { status: 400 }
  );
}
```

## 10. JSDoc 規約

### 10.1 エンドポイントドキュメント

```typescript
/**
 * GET /api/companies/[companyCode]/jobs/[jobCode]
 * 指定された求人の詳細を取得
 */
export async function GET(request: NextRequest, { params }: RouteParams) {
  // ...
}

/**
 * POST /api/companies/[companyCode]/jobs/[jobCode]/ats-config
 * JobのATS設定を新規作成
 */
export async function POST(request: NextRequest, { params }: RouteParams) {
  // ...
}

/**
 * PUT /api/companies/[companyCode]/jobs/[jobCode]/ats-config
 * JobのATS設定を更新
 */
export async function PUT(request: NextRequest, { params }: RouteParams) {
  // ...
}

/**
 * DELETE /api/companies/[companyCode]/jobs/[jobCode]/ats-config
 * JobのATS設定を論理削除
 */
export async function DELETE(request: NextRequest, { params }: RouteParams) {
  // ...
}
```

## 11. ヘルパー関数規約

### 11.1 バリデーションと更新処理の分離

複雑な更新処理では、バリデーション関数と更新関数を分離して責務を明確にする。

```typescript
type ValidationError = { error: string };

// バリデーション関数（同期）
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

// 更新関数（非同期）
async function updateUsagePeriod(jobId: string, usagePeriod: UsagePeriodInput): Promise<void> {
  const startDate = new Date(usagePeriod.startDate);
  const endDate = new Date(usagePeriod.endDate);

  await prisma.usagePeriod.update({
    where: { jobId },
    data: { startDate, endDate },
  });
}
```

### 11.2 バリデーション優先の更新パターン

PUT/POST では、**バリデーションを先に実行**してからDB更新を行う。これにより、バリデーションエラー時にデータが中途半端に更新されることを防ぐ。

```typescript
export async function PUT(request: NextRequest, { params }: RouteParams) {
  try {
    const { companyCode, jobCode } = await params;
    const body = await request.json();

    // 1. パラメータバリデーション
    if (!companyCode || !jobCode) {
      return NextResponse.json({ error: 'Company code and job code are required' }, { status: 400 });
    }

    // 2. ボディのバリデーション（更新前に実行）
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

    // 3. 存在確認
    const existingJob = await prisma.job.findFirst({
      where: { companyCode, code: jobCode, deleted: false },
    });

    if (!existingJob) {
      return NextResponse.json({ error: 'Job not found' }, { status: 404 });
    }

    // 4. 更新処理（バリデーション通過後）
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

    // 5. 結果返却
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

### 11.3 ValidationError 型の統一

エラーレスポンスの形式を統一するため、`ValidationError` 型を使用する。

```typescript
// 型定義
type ValidationError = { error: string };

// バリデーション関数の戻り値
function validateSomething(input: SomeInput): ValidationError | null {
  if (!isValid(input)) {
    return { error: 'Validation failed' };
  }
  return null;
}

// 使用箇所
const error = validateSomething(body.something);
if (error) {
  return NextResponse.json(error, { status: 400 });
}
```

## 12. サーバーサイド共有関数規約

### 12.1 libs/**/*.server.ts パターン

prefetchとAPIルートの両方から呼べるように、Prismaクエリロジックを `src/libs/` に切り出す（1 テーブルは `resources/<table>/<table>.server.ts`、複数テーブルは `composites/<概念>/`。配置は §2.1）。`server.ts` サフィックスでサーバー専用であることを明示する。

```typescript
// src/libs/resources/jobs/jobs.server.ts — サーバー共有関数の例
import { prisma } from '@/libs/prisma';
import type { Job } from '@/types/job';

// SELECT定数もこのファイルで定義・エクスポート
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
 * 企業の募集一覧を取得する
 * サーバーコンポーネントとAPI routeの両方から利用可能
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
    createdAt: job.createdAt.toISOString(),  // Date → ISO文字列変換
    updatedAt: job.updatedAt.toISOString(),
    // ... 他のフィールド
  }));
}
```

**ルール:**
- ファイル名は `resources/<table>/<table>.server.ts`（複数テーブルは `composites/<概念>/<役割>.server.ts`）のパターンに従う
- SELECT定数もこのファイルで定義・エクスポート
- 関数はサーバーコンポーネント（prefetch）とAPI route の両方から呼び出し可能にする
- JSDocコメントで「サーバーコンポーネントとAPI routeの両方から利用可能」であることを明記

### 12.2 型定義の一元化

リソース型と Query Keys は `src/types/{resource}.ts`（composites の条件・DTO は `src/types/<概念>.ts`）に定義する。サーバー関数・APIルート・フック全てが同じ型を参照する。

```typescript
// src/types/agenda.ts — Query Keys + 型定義の例
export const QUERY_KEYS = {
  jobInterviewConfig: (companyCode: string, jobCode: string) => ['JobInterviewConfig', companyCode, jobCode],
  interviewSectionMasters: (companyCode: string) => ['InterviewSectionMasters', companyCode],
};

export interface JobInterviewConfig {
  id: string;
  name: string;
  description: string;
  sections: JobInterviewSection[];
  createdAt: string;  // ISO文字列
  updatedAt: string;  // ISO文字列
}
```

**ルール:**
- Query Keys はリソース型と同じファイルで定義する
- 日付フィールドはISO文字列型（`string`）として定義する（Prisma の `Date` からの変換後の型）
- サーバー関数の戻り値型・APIレスポンス型・フックのデータ型が全て一致すること

### 12.3 データ変換

Prisma の `Date` → ISO文字列変換はサーバー共有関数内で行う。変換後の型がフロントエンドの型定義と一致すること。

```typescript
// libs/resources/jobs/jobs.server.ts — Date変換の例
export async function getJobs(companyCode: string): Promise<Job[]> {
  const jobs = await prisma.job.findMany({ /* ... */ });

  return jobs.map((job) => ({
    id: job.id,
    code: job.code,
    title: job.title,
    createdAt: job.createdAt.toISOString(),  // Date → ISO文字列
    updatedAt: job.updatedAt.toISOString(),  // Date → ISO文字列
    usagePeriod: job.usagePeriod
      ? {
          startDate: job.usagePeriod.startDate.toISOString(),
          endDate: job.usagePeriod.endDate.toISOString(),
        }
      : null,
    // ... 他のフィールド
  }));
}
```

**ルール:**
- `Date` → ISO文字列変換はサーバー共有関数（`libs/**/*.server.ts`）の責務
- APIルート内で同じ変換処理を重複して書かない
- nullable なリレーションは `null` チェック後に変換する

## 13. TypeScript 規約

### 13.1 型定義パターン

```typescript
// Union types: type を使用
type SortOrder = 'asc' | 'desc';
type ResourceStatus = 'active' | 'archived';
```

- 選択肢の列挙（union）は `type` で定義する
- リソース型・DTO（API のレスポンスやサーバー共有関数の戻り値の形）は `interface` で `src/types/` に定義する（§12.2）

### 13.2 Import のパス

import の並び順は §3.1 に従う。

```typescript
// ✅ GOOD: 別のディレクトリのモジュールは @/ 絶対パス
import { withAuditLog } from '@/libs/audit-log.server';
import { AUDIT_LOG } from '@/types/audit-log';

// ❌ BAD: 親ディレクトリ遡り（../）で別のモジュールを参照
import { withAuditLog } from '../../libs/audit-log.server';

// ✅ OK: 同じディレクトリ内のファイルは相対パス
import { helperName } from './helper-name';
```

**ルール:**
- `./` — 同じディレクトリ内のファイル参照に使用
- `@/` — 異なるディレクトリへの参照に使用
- `../` — **使用禁止**（`@/` 絶対パスに置き換える）。ただし `__tests__/` からテスト対象の `route.ts` を参照する `../route` は可

### 13.3 Explicit Type Imports

```typescript
// OK: type import
import type { NextRequest } from 'next/server';
import type { Job } from '@prisma/client';

// OK: combined import
import { NextResponse, type NextRequest } from 'next/server';

// NG: implicit type import
import { NextRequest } from 'next/server'; // 型としてしか使わない場合
```

## 14. Lint・フォーマット規約

### 14.1 ESLint 設定

company-web は ESLint 9（flat config）を使用。以下のルールセットが適用される：

- **nextVitals** — Next.js Core Web Vitals
- **nextTs** — Next.js TypeScript
- **eslintConfigPrettier** — Prettier 競合ルールの無効化
- **pluginPrettierRecommended** — Prettier を ESLint ルールとして実行
- **storybook/flat/recommended** — Storybook

### 14.2 Prettier 設定

```json
{
  "printWidth": 120,
  "tabWidth": 2,
  "useTabs": false,
  "semi": true,
  "singleQuote": true,
  "trailingComma": "all",
  "bracketSpacing": true,
  "plugins": ["prettier-plugin-tailwindcss"]
}
```

**重要ルール:**
- **printWidth: 120** — 1 行は 120 文字以内に収める
- **singleQuote** — 文字列はシングルクォート
- **trailingComma: 'all'** — 末尾カンマ必須

### 14.3 Pre-commit フック（lefthook）

コミット時に `services/company-web/` 配下の変更ファイルに対して自動実行される：

1. `pnpm run format` — Prettier 自動フォーマット（`.ts/.tsx/.js/.jsx/.css/.json/.md`）
2. `pnpm run lint` — ESLint（`.ts/.tsx/.js/.jsx`）

コミット前に `pnpm run lint` と `pnpm run format:check` で事前確認できる。

### 14.4 実装時のチェックリスト

- [ ] 1 行が 120 文字以内に収まっているか
- [ ] シングルクォートを使用しているか
- [ ] 末尾カンマを付けているか
- [ ] `import type` で型のみのインポートを明示しているか

## 関連ドキュメント

- [SKILL.md](SKILL.md) - スキル概要
- [API README.md](/services/company-web/src/app/api/README.md) - RESTful設計原則・例外ケース
- [libs/README.md](/services/company-web/src/libs/README.md) - libs / utils / configs / types の配置規約（正本）
