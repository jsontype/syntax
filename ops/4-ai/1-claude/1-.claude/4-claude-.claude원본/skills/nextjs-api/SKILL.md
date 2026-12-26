---
name: nextjs-api-design
description: Next.js App Router API Route設計ガイドライン。新規APIエンドポイント作成、Route Handler実装、Prismaクエリ、エラーハンドリング時に自動的に使用。API開発、バックエンド実装、RESTful設計に関する質問で発動。
allowed-tools: Read, Grep, Glob, Bash(npm:*)
---

# Next.js App Router API Design Skill

このSkillは、ilink プロジェクトにおける Next.js App Router の Route Handlers（API Routes）設計・実装ガイドラインを提供します。

## 設計原則（最優先）

新規 API を切る前に必ず守る原則（PR #1776 / PR #1789 レビューで確定）:

1. **リソース単位（DB単位）の設計**: 1ルート = 1 Prisma モデル。API はモデルの「行」を返すだけにする。複数テーブルの join・集約・射影（distinct 抽出）・表示整形は API に持ち込まず、呼び出し側（hooks）の責務（複数テーブルの集約が必要な internal API は例外で、`libs/composites/` に置く。[conventions.md §1.3](conventions.md#13-行リソース原則集約射影-api-の禁止)）。
   - ❌ 表示概念の集約・射影 API: `submitted-documents` / `ap-report` / `session-evaluation-states`
   - ✅ 行リソース: `user-form-response` / `user-entry-movie-answer` / `user-applicant-summary`
2. **資源名はストレージに正直に**: 資源セグメント名・libs ファイル名・型ファイル名は Prisma モデル名の kebab-case をそのまま使う（`UserFormResponse` → ルート `user-form-response` / `libs/resources/user-form-responses/user-form-responses.server.ts`）。既存の複数形コレクション（companies / jobs / users 等）は改名しない。
3. **テナント階層を省略しない**: セッション配下の新規 API は `/api/companies/[companyCode]/jobs/[jobCode]/interview-sessions/[sessionId]/<resource>` に生やし、session が companyCode / jobCode に属することを検証する。`/api/interview-sessions/[sessionId]/` 直下は旧配置（新規で真似しない）。
4. **既存ルートの流用優先**: 必要な行が既存ルートで取れるなら新設しない。
5. **レイヤリング**: `libs/resources/<table>/`（1 テーブル。`{ data, error }` 返却・SELECT 定数・validate before mutate）/ `libs/composites/<概念>/`（複数テーブル）+ 薄い Route Handler（`withAuditLog`）+ DTO 型 `types/{model}.ts`（BigInt→string・日付→ISO・QUERY_KEYS）+ route / libs テスト（書き方は [testing.md](testing.md)）。

## Quick Start

1. エンドポイントのパス設計を決定
2. `app/api/` 配下に `route.ts` を作成
3. RouteParams 型を定義（動的ルートの場合）
4. HTTP メソッド（GET, POST, PUT, DELETE）をエクスポート
5. Prisma でデータベースアクセス
6. エラーハンドリングを実装

## アーキテクチャ概要

このプロジェクトは **RESTful API** 設計を採用し、Next.js App Router の Route Handlers で実装しています。

### ディレクトリ構造

```
src/app/api/
└── companies/
    └── [companyCode]/
        └── jobs/
            ├── route.ts                    # GET: 求人一覧
            └── [jobCode]/
                ├── route.ts                # GET/PUT: 求人詳細
                ├── ats-config/
                │   └── route.ts            # GET/POST/PUT/DELETE: ATS設定
                ├── interview-config/
                │   └── route.ts            # 面接設定
                ├── users/
                │   ├── route.ts            # ユーザー一覧
                │   └── [userId]/
                │       └── route.ts        # ユーザー詳細
                └── interview-sessions/
                    └── [sessionId]/
                        └── user-form-response/
                            └── route.ts    # ★新規セッション系リソースはここに生やす
```

### 技術スタック

- **Next.js 16**: App Router (Route Handlers)
- **Prisma**: ORM / データベースアクセス
- **TypeScript**: 型安全な実装

## 基本パターン

### Route Handler の基本構造

```typescript
import { NextRequest, NextResponse } from 'next/server';
import { prisma } from '@/libs/prisma';

type RouteParams = {
  params: Promise<{ companyCode: string; jobCode: string }>;
};

/**
 * GET /api/companies/[companyCode]/jobs/[jobCode]
 * 指定された求人の詳細を取得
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
        // ... 必要なフィールド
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

## HTTP メソッド規約

| メソッド | 用途 | 成功時ステータス | 備考 |
|---------|------|-----------------|------|
| GET | リソース取得 | 200 | 一覧・詳細 |
| POST | リソース作成 | 201 | 新規作成 |
| PUT | リソース更新 | 200 | 全体更新 |
| PATCH | 部分更新 | 200 | 一部フィールド更新 |
| DELETE | リソース削除 | 200 | 論理削除推奨 |

## エラーレスポンス形式

```typescript
// 標準エラーレスポンス
{ error: 'エラーメッセージ' }

// ステータスコード
// 400: Bad Request（パラメータ不正）
// 401: Unauthorized（認証エラー）
// 403: Forbidden（権限エラー）
// 404: Not Found（リソースなし）
// 409: Conflict（重複など）
// 500: Internal Server Error（サーバーエラー）
```

## 論理削除パターン

```typescript
// 取得時: deleted: false でフィルタリング
const job = await prisma.job.findFirst({
  where: {
    id: jobId,
    deleted: false,  // 論理削除されていないもののみ
  },
});

// 削除時: deleted と deletedAt を更新
await prisma.job.update({
  where: { id: jobId },
  data: {
    deleted: true,
    deletedAt: new Date(),
  },
});
```

## 詳細ガイドライン

詳細な規約とパターンについては以下を参照:

- [conventions.md](conventions.md) - 完全な規約リスト
- [testing.md](testing.md) - Route Handler と server 処理のテスト

## Examples

### 新規 API エンドポイント作成時

```bash
# 1. ディレクトリ作成
mkdir -p src/app/api/companies/[companyCode]/new-feature

# 2. route.ts 作成
touch src/app/api/companies/[companyCode]/new-feature/route.ts
```

### 実装チェックリスト

- [ ] 資源名が Prisma モデル名の kebab-case になっている（表示概念名でない）
- [ ] API が行リソースを返すだけになっている（join・集約・射影は hooks 側）
- [ ] 既存ルートで取れる行を重複新設していない
- [ ] セッション系は companies/jobs 階層下に配置し、session の所属検証を実装
- [ ] DB アクセスを `libs/resources/` / `libs/composites/` に分離し（[libs/README.md](/services/company-web/src/libs/README.md)）、Route Handler は `withAuditLog` でラップ
- [ ] RouteParams 型を定義（動的ルートの場合）
- [ ] JSDoc でエンドポイントを文書化
- [ ] パラメータのバリデーション
- [ ] Prisma の select でレスポンスフィールドを明示
- [ ] 論理削除のフィルタリング（`deleted: false`）
- [ ] try-catch でエラーハンドリング
- [ ] console.error でエラーログ出力
- [ ] 適切な HTTP ステータスコードを返却
- [ ] route / libs のテストを [testing.md](testing.md) に沿って書いた（where を検証し、select / include を逐語で写さない）
