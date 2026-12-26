# 共有リンクのログイン不要化（share-token 配線）

作成日: 2026-06-04

## 背景・課題

- 面談ログの Drawer に「URLを共有」機能がある。発行される共有URLは
  `/company-report/{sessionId}?company_code=..&job_code=..`。
- 本来は「次の日時に共有リンクを無効にする」で期間を指定すると **ログイン不要**で閲覧できる想定だったが、
  実際にはそうなっていなかった。
- 原因: コピー処理 `handleShareUrlCopy`（`interview-logs.tsx:248`）が `expiresAt` を無視し、
  常に通常URL（`/company-report/...` = `(entry)` 配下 = ログイン必須）を返していた。
  share-token の発行API・検証ガードは実装済みだが、**コピー処理にも閲覧ページにも繋がっていない**。

### 現状の share-token 基盤（実装済みだが未接続）

| パーツ | 状態 | 場所 |
|---|---|---|
| 発行API（JWT署名生成, `expiresAt`必須, `type:"share"`, `exp`付き） | ✅ | `api/interview-sessions/[sessionId]/feedback-report/share-tokens/route.ts` |
| shareTokenGuard（`/shared/*` の `?token=` を検証, 失敗で404） | ✅ | `middleware/share-token-guard.ts` |
| authGuard が `/shared/` をスキップ | ✅ | `middleware/auth-guard.ts`（SKIP_PATH_PREFIXES） |
| `/shared/` ページルート | ❌ 未実装 | — |
| コピー処理での発行API呼び出し・token付与 | ❌ | `interview-logs.tsx` |
| **API層での share-token 検証** | ❌（Firebase必須のまま） | `middleware/api-auth-guard.ts` |

### API層の壁（重要）

レポート画面はクライアントから `/api/...` を叩いてデータ取得する。これらは `apiAuthGuard`（Firebase JWT必須）で守られており、
`shareTokenGuard` は `/shared/*` しか見ないため、`/shared` ページを作っても **API が 401 になり中身が空**になる。
→ API層にも「有効な share-token なら該当 sessionId の GET を許可する」経路が必要。

## 決定事項

- **チェックOFF（期間未指定）→ トークンなし＝従来どおりログイン必須**（通常URL `/company-report/...`）。
- **チェックON（期間指定）→ トークン付与でログイン不要** `/shared/company-report/{id}?...&token={JWT}`。
- チェックONにした時の失効日時デフォルト = **今から30日後 00:00**（その日の頭で失効。`6/4` なら `7/4 00:00`、有効範囲は `6/4〜7/3`）。
  - 分ドロップダウン（00/15/30/45）と整合（00分）。
- 日付欄はデフォルト30日後をプリフィルし、任意の失効日時に変更可能。
- トークン受け渡しは **cookie に保持せず、毎回URLクエリ `token` から取得** → `x-share-token` ヘッダで API へ送る。
  - 多タブ衝突 / ログインcookie併用 / スコープ漏れ / 失効管理 の問題を回避（ステートレス）。
- API層は「スキップ」ではなく **「share-token を Firebase の代替認証として認める」**（OAuth cookie 分岐と同じ形）。
- PDFダウンロードも共有画面で有効化する（生 `fetch` 側にもヘッダ付与）。
- 動画は `video-url` が GCS 署名URL（2h）を返し `<video>` は GCS 直参照 → ヘッダ不要。

### 未決定（要確認）

- **カスタム企業レポート**（skylark / nishimatsuya 等 `/company-report/custom/...`）を共有対象に含めるか。
  - 本計画は **デフォルト `/shared/company-report/[sessionId]` のみ**を一次スコープとする。
  - 含める場合は `/shared/.../custom/[company]/...` の並行ルートを同パターンで追加。

## 全体フロー

```
[発行側：面談ログ Drawer]
モーダル:
  チェックOFF（期間未指定）→ トークンなし → コピーURL = /company-report/{id}?... （ログイン必須）
  チェックON（期間指定, デフォルト30日後00:00）
    └─ POST /api/.../share-tokens { expiresAt } → { token }（JWT, exp付き）
         └─ コピーURL = /shared/company-report/{id}?company_code=..&job_code=..&token={JWT}（ログイン不要）

[閲覧側：ログイン不要]
GET /shared/company-report/{id}?token=JWT
  ├─ ① shareTokenGuard   : token 署名/exp/type 検証 → authGuard をスキップ
  ├─ ② /shared ページ(SC) : token.sessionId === path sessionId を再検証（不一致は notFound）
  └─ ③ クライアント描画
        └─ fetchApi / PDF fetch が x-share-token ヘッダを付与
              └─ apiAuthGuard : token 検証 + GET + sessionId一致 なら通す（代替認証）
                   ・動画は GCS署名URL直参照なのでヘッダ不要
```

## データ取得経路（調査済み）

すべて `fetchApi`（= ヘッダ注入1箇所でカバー可）。PDF のみ生 `fetch`。

| 取得 | エンドポイント（GET） | 取得関数 |
|---|---|---|
| ユーザー | `/api/interview-sessions/{id}` | fetchApi |
| タブ | `/api/interview-sessions/{id}/feedback-report/session-evaluations`(+`?state=`) | fetchApi |
| 対話評価 | `/api/interview-sessions/{id}/feedback-report/dialogue-evaluation` | fetchApi |
| サマリ | `/api/interview-sessions/{id}/interview-report/interview-summaries?state=` | fetchApi |
| 動画URL | `/api/interview-sessions/{id}/video-url`（GCS署名URLを返す） | fetchApi |
| PDF | `/api/pdf-export/{company}?sessionId=&tabs=` | **生 fetch** |

## 変更・新規ファイル

### 新規

| ファイル | 役割 |
|---|---|
| `src/libs/share-token.ts` | `verifyShareToken(token)` 共通化（署名・exp・`type==="share"`）。Edge/Node 両対応(jose) |
| `src/app/shared/company-report/[sessionId]/page.tsx` | `oauths/report/[sessionId]/page.tsx` を踏襲。token.sessionId === sessionId を再検証し `<CompanyReport company="" sessionId={sessionId} />` を描画 |
| `src/app/shared/layout.tsx` | 最小レイアウト（`company-report/layout.tsx` 同様の薄いラッパ） |

### 修正

| ファイル | 変更 |
|---|---|
| `src/middleware/share-token-guard.ts` | 検証を `verifyShareToken` に置換（挙動不変・重複排除） |
| `src/middleware/api-auth-guard.ts` | share-token 分岐を追加（許可条件は下記） |
| `src/libs/fetch.ts` | `/shared/` パス上のときだけ URLクエリ `token` を `x-share-token` ヘッダに付与（fetchApi/fetchWithCsrf） |
| `src/components/shared/pdf-download-button/hooks/use-pdf-generator.hook.ts` | 生 fetch にも `x-share-token` 付与 |
| `src/components/shared/share-url-modal/share-url-modal.tsx` | 失効デフォルト=30日後00:00、日付欄プリフィル、`buildExpiresAt` は常に Date を返す |
| `src/components/features/interview-logs/interview-logs.tsx` | `handleShareUrlCopy(expiresAt)`：share-tokens API を叩き `/shared/...&token=` を生成 |
| `src/app/layout.tsx` | `NAVIGATION_DISABLED_PATH_PREFIXES` に `/shared/` 追加（ナビ非表示） |

## apiAuthGuard の share-token 許可条件（代替認証）

すべて満たした時のみ `return`（許可）。欠ければ通常の Firebase 検証へフォールバック。

| # | 条件 |
|---|---|
| 1 | `x-share-token` が有効（署名OK・`exp`未失効・`type==="share"`） |
| 2 | `req.method === 'GET'`（閲覧専用） |
| 3 | パスが許可対象 |
| 4 | token.sessionId === リクエストの sessionId |

許可対象パスと sessionId 抽出（`getShareScopedSessionId(req)` に集約）:

| パスパターン | sessionId 取得元 |
|---|---|
| `/api/interview-sessions/{id}/**`（本体/session-evaluations/dialogue-evaluation/interview-summaries/video-url, GET） | パスセグメント |
| `/api/pdf-export/{company}?sessionId={id}` | クエリ `sessionId` |

→ 「session A のトークンで B を読む」「更新系」「無関係なGET」をすべて遮断。

## トークン受け渡し（ステートレス）

- `fetchApi`/`fetchWithCsrf`：`window.location.pathname.startsWith('/shared/')` のときだけ
  `new URLSearchParams(window.location.search).get('token')` を読み、`x-share-token` ヘッダに付与。
- PDF の生 fetch も同様に付与。
- cookie / localStorage には保持しない。リロードは URL の token で復元。

## 30日デフォルトの実装

- チェックボックスは OFF 初期。**OFF のとき `buildExpiresAt` は undefined を返し、トークンなしの通常URL（ログイン必須）を返す。**
- **ON のとき**のみトークンを発行。失効日時の既定値 = 現在の30日後・00:00 を日付欄にプリフィル（分は 00）。任意の日時に変更可。

## 前提

- 環境変数 `SHARE_TOKEN_SECRET` がデプロイ環境に設定済み（未設定: 発行500 / 閲覧404）。発行・検証で同一値。

## テスト

- `share-token-guard` 既存テスト維持。
- `api-auth-guard` に share-token 分岐テスト追加（有効/method≠GET/sessionId不一致/失効/署名不正）。
- `share-url-modal` のデフォルト失効値・`buildExpiresAt`。
- `interview-logs` の `handleShareUrlCopy`（発行API呼び出し→URL生成）。

## 実装手順（順序）

1. `libs/share-token.ts`（`verifyShareToken`）→ `share-token-guard.ts` を置換
2. `api-auth-guard.ts` に share-token 分岐 + `getShareScopedSessionId`
3. `fetch.ts` / `use-pdf-generator.hook.ts` にヘッダ注入
4. `app/shared/layout.tsx` + `app/shared/company-report/[sessionId]/page.tsx`
5. `app/layout.tsx` のナビ非表示プレフィックス追加
6. `share-url-modal.tsx`（30日デフォルト）
7. `interview-logs.tsx` の `handleShareUrlCopy` 実装
8. テスト追加・更新 → lint / vitest
9. ローカル（npm run dev）で閲覧（未ログイン）・PDF・動画・失効を確認
