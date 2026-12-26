# 管理画面不具合 (2026/03/06 報告)

## 概要

管理画面（company-web）において、セッション経過後に面談ログが表示されなくなる不具合が報告されている。

---

## 面談ログの表示不具合

### 再現タイムライン（PPT報告者による操作記録）

| 時刻  | 経過時間 | 操作・現象 |
|-------|---------|-----------|
| 10:22 | 0分     | SSOでログイン直後。面談ログの表示に問題なし |
| 11:18 | 56分経過 | ブラウザ操作、画面読み込み、いずれの操作でも面談ログの表示に問題なし |
| 11:25 | 63分経過 | ブラウザ操作直後に強制ログアウト（セッション切れと思われる） |
| 11:36 | 74分経過 | 再度SSOログイン。直後は問題なく面接ログ表示。10分ほど経過した時点で各ログの詳細を表示し回っていたところ、エラー発生 |
| 11:36 | 74分経過 | ブラウザリロードしたところ、面談ログの表示が消える |
| 11:38 | 76分経過 | シークレットモードで新規SSOログインするが、面談ログは表示されず（セッション切れが原因ではない可能性） |
| 11:57 | 95分経過 | 元のブラウザに戻りリロードしたところ、面談ログが表示された |

### ポイント

- 最初のセッション切れは約63分で発生（セッションタイムアウト関連の可能性）
- 再ログイン後、10分程度の操作で面談ログにエラーが発生
- シークレットモードでも面談ログが表示されない → セッション切れではなくサーバー側/データ側の問題の可能性
- 約20分後に元ブラウザで再度表示可能に → 一時的な障害（バックエンド側のリソースや接続の問題？）

---

## 追加検証（Slackでの佐久間さんの報告）

### 検証1: セッション切れの再現

- 1時間放置した状態でレポート部分のタブ操作 → 即時ログイン画面にリダイレクトされることを確認
- その後10分ほどしてからPPTに記載されているようなエラーが発生しないか確認予定

### 検証2: PPTとは異なる挙動の確認

- 再ログイン後10分ほどレポートなどを触っていた際に、PPTの現象とは異なる挙動が発生:
  - **レポートのスクロール中に内容がエラーに変わっていく**
  - **直前まで見れていたセクションの評価が見れなくなっていく**
- その後画面リロードをしたが、他のレポートの面談ログが表示されなくなる現象は確認できず

### 共通点・差異

| 観点 | PPT報告 | 担当者Aさん検証 |
|------|---------|--------------|
| セッション切れ | 63分で強制ログアウト | 1時間放置で即時リダイレクト |
| 再ログイン後のエラー | 10分で面談ログにエラー、表示消失 | 10分でレポート内容がスクロール中にエラーに変化 |
| シークレットモードでの再現 | 面談ログ表示されず | 未検証 |
| リロード後の復旧 | 約20分後に復旧 | リロード後は面談ログ表示の問題なし |

---

## エラーログ（本番 Cloud Run）

不具合発生時刻（11:36-11:37 JST = 02:36-02:37 UTC）に複数エンドポイントで500エラーが連続発生:

```
# 02:36 UTC — 複数エンドポイントが同時に500（レポート詳細操作中）
ERROR 02:36:16.846Z  GET /api/companies/.../jobs/.../users/{userId}                          500 (6ms)
ERROR 02:36:16.852Z  GET /api/interview-report/{sessionId}/interview-summary-states          500 (7ms)
ERROR 02:36:16.857Z  GET /api/interview-sessions/{sessionId}/interview-report/interview-summaries?state=総合評価  500 (5ms)
ERROR 02:36:20.872Z  GET /api/companies/.../jobs/.../users/{userId}                          500 (8ms)
ERROR 02:36:20.875Z  GET /api/interview-report/{sessionId}/interview-summary-states          500 (10ms)
ERROR 02:36:20.879Z  GET /api/interview-sessions/{sessionId}/interview-report/interview-summaries?state=総合評価  500 (10ms)
ERROR 02:36:34.321Z  GET /api/companies/.../jobs/.../users?page=1&limit=100                  500 (7ms)
ERROR 02:36:35.349Z  GET /api/companies/.../jobs/.../users?page=1&limit=100                  500 (6ms)

# 02:37 UTC — ユーザー一覧取得が継続的に500
ERROR 02:37:15.253Z  GET /api/companies/.../jobs/.../users?page=1&limit=100                  500 (6ms)
ERROR 02:37:17.280Z  GET /api/companies/.../jobs/.../users?page=1&limit=100                  500 (10ms)
ERROR 02:37:21.308Z  GET /api/companies/.../jobs/.../users?page=1&limit=100                  500 (7ms)
```

- 影響エンドポイント（全て同時に500）:
  - `/api/companies/{companyCode}/jobs/{jobCode}/users` — ユーザー一覧
  - `/api/companies/{companyCode}/jobs/{jobCode}/users/{userId}` — 個別ユーザー
  - `/api/interview-report/{sessionId}/interview-summary-states` — レポート状態
  - `/api/interview-sessions/{sessionId}/interview-report/interview-summaries` — 面接サマリー
- 全レスポンス時間が5-10msと非常に短い → DB接続前にエラーが発生している可能性
- **複数の異なるAPIが同時に一斉失敗** → 個別Route Handlerではなく共通の認証レイヤーで失敗している可能性が高い
- referer: `/jobs/.../dashboard/interview-logs`（面談ログタブ）
- Cloud Run revision: `company-web-entry-interview-production-00234-m7v`

---

## 根本原因（確定）

**`interview-summary-states` Route Handlerの `finally` ブロックで共有Prismaシングルトンに対して `$disconnect()` を呼んでいた。**

### エラーログ（stderr）の証拠

3/6、3/7の2回の検証で同一エラーを確認:

```
PrismaClientUnknownRequestError:
Invalid `prisma.job.findFirst()` invocation:
Engine is not yet connected.
Backtrace []
clientVersion: '6.19.2'
```

```
PrismaClientUnknownRequestError:
Invalid `prisma.interviewSummary.findFirst()` invocation:
Response from the Engine was empty
clientVersion: '6.19.2'
```

### メカニズム

1. ユーザーが面談ログ一覧でセッション詳細をクリック → 複数APIが並行発射
2. `interview-summary-states` Route Handlerの `finally` ブロックで `await prisma.$disconnect()` が実行
3. 共有Prismaシングルトンのクエリエンジンが停止（コネクションプールも閉じる）
4. 同一Cloud Runインスタンス内の他のRoute Handlerが `Engine is not yet connected.` エラー → catch句で500
5. エンジン再起動完了まで全APIが500を返し続ける

### 該当コード

`services/company-web/src/app/api/interview-report/[sessionId]/interview-summary-states/route.ts`

```typescript
} finally {
  await prisma.$disconnect(); // ← これが原因。コードベース全体でこの1ファイルのみ。
}
```

### 修正

- `finally` ブロックを削除（他の全Route Handlerと同様にPrismaシングルトンを維持）
- CIに `$disconnect()` 検出ガードを追加（再発防止）
