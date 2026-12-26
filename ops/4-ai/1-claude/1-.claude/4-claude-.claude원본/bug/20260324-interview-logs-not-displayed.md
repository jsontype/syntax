# 面談ログが表示されないバグ調査

## 報告日
2026-03-24

## 対象企業
OKI

## お問い合わせ内容

OKIさんのところで、ログインしても管理画面に面接ログが表示されないという問い合わせをいただきました。

募集一覧の画面では実施者数など確認できるようですが、面接ログでは1件も表示されない状態です。

この辺りで心当たりはありますか？
募集一覧の数字が出るのは SSRで読めているからで、 面接ログを改めてfetch する部分で失敗しているのかなという認識です。401 エラーもログで出ていたので、権限周りかなというところで見ています

## 前提条件

- 現状問題が起きているのがOKI様の社内からのアクセスに限定される
- JSONTYPERの社内からのアクセス、他の企業様でのアクセスした際にはちゃんと表示がされる
- OKI様に関しては、IP制限を行っている点は他社とは異なる
- @jsontyper.jpについてはカウントや表示に入れない処理をしている

## 調査範囲

- 正常に処理が行われている画面（募集一覧）: https://company.entry-interview.harutaka.ai/
  - こちらでもGETの処理は行われている
- 問題が発生している画面（面談ログ）: https://company.entry-interview.harutaka.ai/jobs/oki-osk-3984ec05-e467-44e9-9575-5219603d6a91/dashboard/interview-logs

### 募集一覧の表示内容（JSONTYPER社内・OKI様社内ともに同一）

AI面接
公開中
一次面接
期間: 2026/03/10 09:00 〜 2027/03/09 23:59

登録者数 6
実施者数 4

### 面談ログ一覧の表示内容

JSONTYPER社内での表示（正しい表示）:

- 江澤　伸太郎 / 7回 / 2026年03月23日 14:53
- 津田　茉里 / 2回 / 2026年03月23日 13:44
- 村岡　美和子 / 4回 / 2026年03月19日 17:22
- 渡辺　三和 / 3回 / 2026年03月17日 18:17

OKI様社内での表示: 「検索結果がありません」

## Google Cloud環境情報

- プロジェクト名: terras-entry-interview-prod
- Cloud Run名: company-web-entry-interview-production

## 確認済みログ

- 以下の401エラーが検出されていることは確認済み:
  - 2026-03-23 16:09:58.628 GET 401 https://company.entry-interview.harutaka.ai/api/companies/oki-osk/jobs/oki-osk-3984ec05-e467-44e9-9575-5219603d6a91/users
- これ以外についてもログの調査が必要

## 事前調査SQL

### 企業情報
```sql
SELECT id, code, name, description, ats_integration, ats_webhook_url, created_at, deleted
FROM companies
WHERE code = 'oki-osk' AND deleted = false;
```

### 登録者情報（job_applicant）
```sql
SELECT ja.id, ja.user_id, ja.job_id, ja.applicant_id, ja.is_loginless, ja.created_at,
       u.name_kanji, u.name_kana, u.email
FROM job_applicants ja
JOIN users u ON u.id = ja.user_id AND u.deleted = false
JOIN jobs j ON j.id = ja.job_id
WHERE j.code = 'oki-osk-3984ec05-e467-44e9-9575-5219603d6a91'
  AND ja.deleted = false
ORDER BY ja.created_at DESC;
```

### 面接実施状況（interview_session）
```sql
SELECT is2.id, is2.user_id, is2.session_date, is2.is_finished, is2.finish_type,
       is2.interview_type, is2.created_at,
       u.name_kanji, u.email
FROM interview_sessions is2
JOIN users u ON u.id = is2.user_id AND u.deleted = false
JOIN jobs j ON j.id = is2.job_id
WHERE j.code = 'oki-osk-3984ec05-e467-44e9-9575-5219603d6a91'
  AND is2.deleted = false
ORDER BY is2.session_date DESC;
```

### SQL実行結果

- `.claude/bug/20260324-interview-logs-not-displayed/studio_results_20260324_0312.csv`
- `.claude/bug/20260324-interview-logs-not-displayed/studio_results_20260324_0313.csv`
- `.claude/bug/20260324-interview-logs-not-displayed/studio_results_20260324_0313 (1).csv`

## Cloud Runログ取得コマンド

```bash
# 基本のログ取得（直近のログ）
gcloud logging read \
  'resource.type="cloud_run_revision" AND resource.labels.service_name="company-web-entry-interview-production"' \
  --project=terras-entry-interview-prod \
  --limit=100 \
  --format=json

# 401エラーに絞る場合
gcloud logging read \
  'resource.type="cloud_run_revision" AND resource.labels.service_name="company-web-entry-interview-production" AND httpRequest.status=401' \
  --project=terras-entry-interview-prod \
  --limit=100 \
  --format=json

# 時間帯を指定する場合（2026-03-23のOKI様アクセス前後）
gcloud logging read \
  'resource.type="cloud_run_revision" AND resource.labels.service_name="company-web-entry-interview-production" AND timestamp>="2026-03-23T06:00:00Z" AND timestamp<="2026-03-23T10:00:00Z"' \
  --project=terras-entry-interview-prod \
  --limit=500 \
  --format=json

# oki-oskに関するリクエストに絞る場合
gcloud logging read \
  'resource.type="cloud_run_revision" AND resource.labels.service_name="company-web-entry-interview-production" AND "oki-osk"' \
  --project=terras-entry-interview-prod \
  --limit=100 \
  --format=json
```

## 調査計画

### 仮説

募集一覧はSSRでサーバーサイドからデータ取得しているため正常に表示される。一方、面談ログはクライアントサイドからAPIをfetchしており、そこで401エラーが発生している。OKI様のみIP制限を設定しているため、IP制限がクライアントサイドのAPI認証に影響している可能性が高い。

### 調査ステップ

1. **Cloud Runログの詳細確認**
   - 2026-03-23前後のoki-osk関連リクエストのログを取得
   - 401エラーが発生しているAPIエンドポイントを網羅的に洗い出す（usersエンドポイント以外にもあるか）
   - 正常時（JSONTYPER社内アクセス）と異常時（OKI様社内アクセス）のリクエストの違いを比較

2. **面談ログ画面のデータフロー確認**
   - 面談ログ画面がクライアントサイドで呼び出しているAPIエンドポイントの特定
   - 募集一覧画面のデータ取得方法（SSR）との違いの確認

3. **IDPプラットフォームの調査**
   - OKI向けのIP制限がIDPプラットフォーム側で管理されているかの確認
   - IDPのテナント設定・認証フロー・IP制限設定の確認
   - IDPのIP制限がクライアントサイドAPIリクエストにどう影響するかの調査
   - IDPのログ調査（OKI様アクセス時の認証ログ、エラーログの確認）

4. **認証・ミドルウェアの確認**
   - apiAuthGuard（API認証）の処理内容を確認
   - authGuard（ページ認証）との違いを確認
   - IP制限がどのレイヤーで実装されているか確認（Cloud Armor / ミドルウェア / アプリケーション）

5. **IP制限の実装確認**
   - OKI様向けのIP制限設定の確認（Terraform / Cloud Armor）
   - IP制限がAPIリクエストに対してどう作用しているかの確認
   - SSR経由のリクエスト（Cloud Runからの内部リクエスト）はIP制限の対象外になっているか確認

6. **再現・検証**
   - 原因特定後、修正案の策定と検証

## 原因調査

### ステップ1: Cloud Runログ調査結果（2026-03-23）

#### 観測されたIPアドレスと役割

| IP | UA | 役割 | 備考 |
|---|---|---|---|
| `210.166.123.101` / `.102` | Edge(Win) | OKI社内 | ページ200、APIコール記録なし |
| `104.198.89.53` | Edge(Win) | 不明（Google Cloud IP帯） | ページ307、API 401 |
| `61.120.204.197` | Chrome(Mac) | JSONTYPER社内 | ページ200、API 200 |
| `203.167.56.164` | - | JSONTYPER（テストアカウント） | ページ200、API 200 |

#### 最重要事実: OKI社内IPからAPIコールが1件も到達していない

- OKI社内IP (`210.166.123.*`) からのリクエスト:
  - ページ読み込み（`_rsc`パラメータ付きRSC）→ すべて **200 OK**
  - `/api/companies/oki-osk/...` へのリクエスト → **0件**（1件も記録なし）

- JSONTYPER IP (`61.120.204.197`) からのリクエスト:
  - ページ読み込み → **200 OK**
  - `/api/companies/oki-osk/.../users?page=1&limit=100` → **200 OK**（11件成功）

#### 401エラーの詳細（3件）

| 時刻(UTC) | IP | URL | requestSize |
|---|---|---|---|
| 07:09:58 | `104.198.89.53` | `/api/.../users`（クエリパラメータなし） | 549 |
| 10:29:48 | `61.120.204.197` | `/api/.../users`（クエリパラメータなし） | 713 |
| 11:06:25 | `104.198.89.53` | `/api/.../users`（クエリパラメータなし） | 548 |

- 401リクエストはいずれもクエリパラメータなし（通常のクライアント呼び出しは `?page=1&limit=100` 付き）
- requestSizeが小さい = 認証情報（Cookie/Authorizationヘッダー）が付与されていない可能性
- `61.120.204.197`の401はBot UA（facebookexternalhit/Twitterbot）→ リンクプレビュー

#### `104.198.89.53` のアクセスパターン

OKI社内IPからのページアクセスと同タイミングで発生:
```
11:06:24.756 | 104.198.89.53 | 307 | GET /jobs/.../dashboard/interview-logs  ← 認証リダイレクト
11:06:24.906 | 210.166.123.101 | 200 | GET /jobs/...?_rsc=1v48l               ← OKI（RSC成功）
11:06:25.201 | 104.198.89.53 | 401 | GET /api/.../users                      ← 認証失敗
```

#### Cloud Armor / ロードバランサー

- Cloud Armor DENYログ: **0件**（2026-03-20〜03-24の範囲で確認）
- LBログ: **記録なし**（ログが有効化されていない可能性）

#### Cloud Run NATアドレス

- NAT IP: `34.84.248.164`（`104.198.89.53`ではない）
- Global IP（LB）: `34.8.237.199`

#### AUDITログ

- `tomoki.takiuchi+oki.osk@jsontyper.jp`（JSONTYPER テストアカウント）からのアクセスのみ記録
- OKI社内ユーザーによるAUDITログは0件（APIコールが到達していないため）

### ログ調査からの結論

**確定事実:**
- OKI社内IPからはページ表示は正常だが、`/api/` パスへのクライアントサイドリクエストがCloud Runに1件も到達していない
- Cloud ArmorによるブロックはDENYログがないため確認できず（LBログ自体が記録されていない）

**この時点で特定できないこと:**
- OKI社内からのAPIリクエストがどこでブロックされているか（OKI社内プロキシ/Cloud Armor/ブラウザ内）
- `104.198.89.53` の正体（OKI社内プロキシ or Google サービス or その他）

### ステップ2: コード調査結果

#### データフローの違い（募集一覧 vs 面談ログ）

| 画面 | データ取得方法 | 認証方式 |
|---|---|---|
| 募集一覧（`/`） | **SSR**: `getServerSession()` → Prisma直接クエリ | authGuard（JWT decode + 有効期限のみ） |
| 面談ログ（`/jobs/.../dashboard/interview-logs`） | **クライアントサイドfetch**: `useGetUsers` → `fetchApi('/api/.../users')` | apiAuthGuard（Firebase JWT **署名検証**） |

#### 認証方式の決定的な違い

- **authGuard**（ページ認証）: `decodeToken()` + `isTokenExpired()` → 署名検証なし、デコードと有効期限チェックのみ
  - ファイル: `src/middleware/auth-guard.ts`
- **apiAuthGuard**（API認証）: `verifyFirebaseToken()` → Google JWKS (`googleapis.com`) に対する**完全な署名検証**
  - ファイル: `src/middleware/api-auth-guard.ts`
  - 署名検証にはCloud RunからGoogle JWKSエンドポイントへのネットワークアクセスが必要

#### fetchApi()の実装

- ファイル: `src/libs/fetch.ts`
- `fetch()` をラップしただけのシンプルな関数。認証ヘッダーは付与しない
- 認証は完全にブラウザのCookie自動送信に依存（`AUTH_COOKIE_NAME` Cookie）
- 401レスポンスで `UnauthorizedError` をthrow

#### useGetUsersフックの動作

- ファイル: `src/components/features/interview-logs/hooks/use-get-users.hook.ts`
- `companyCode` または `jobCode` が空の場合、fetchをスキップ（→ 空結果）
- `fetchApi('/api/companies/${companyCode}/jobs/${jobCode}/users?page=1&limit=100')` を実行
- エラー時は `setError()` するが、**コンポーネント側で `error` を使用していない**

#### エラーハンドリングの問題

- ファイル: `src/components/features/interview-logs/interview-logs.tsx` (63行目)
- `const { users, total, isLoading } = useGetUsers(...)` — **`error` を destructure していない**
- APIが失敗しても `users = []`, `total = 0` として表示 → **「検索結果がありません」が表示される**
- 401の場合: React Queryグローバルエラーハンドラが `window.location.reload()` を実行
- ネットワークエラーの場合: `users = []` のまま「検索結果がありません」が表示される（リロードなし）

#### IP制限の実装確認結果

- **Cloud Armor**: デフォルトルールのみ（`src_ip_ranges = ["*"]` = 全IP許可）
- **アプリケーションコード**: IP制限のロジックなし（コード全体検索済み）
- **Cloud Run ingress**: `internal-and-cloud-load-balancing`（LB経由のみ、標準設定）
- **結論: このリポジトリ内にOKI向けIP制限の実装は存在しない**

### ステップ3: IDPプラットフォーム調査結果

#### リポジトリ構造（jsontyper-idp-platform）

- `services/idp/` — FastAPI バックエンド（IDPプラットフォーム）
- `services/idp-ip-filter/` — Firebase Cloud Function（IPフィルタリング）
- `services/frontend/` — Next.js フロントエンド
- `infra/` — Terraform（GCP）

#### IP制限の実装箇所が判明

**データベース駆動のテナント別IP許可リスト** として実装されている:

- テーブル: `tenant_allow_ipaddress`（PostgreSQL / AlloyDB）
- フィールド: `id`, `tenant_id`, `allow_ip_address`, `deleted_at`, `created_at`, `updated_at`
- モデル: `services/idp/app/models/tenant_allow_ipaddress.py`

#### IP制限の適用タイミング

1. **Firebase `beforeSignIn` Hook（Cloud Function）**
   - ファイル: `services/idp-ip-filter/src/main.py`
   - **ログイン時に実行される**
   - クライアントIPを `tenant_allow_ipaddress` テーブルと照合
   - 許可IPが登録されていない場合 → 全IP許可（オプトイン方式）
   - 許可IPが登録されている場合 → リスト外のIPからのログインをブロック

2. **カスタムトークンAPI**
   - ファイル: `services/idp/app/api/v1/auth/custom_token/custom_token_api.py`
   - ATS連携ユーザー等のカスタムトークン発行時にもIP検証

#### IP管理API

- `GET /api/v1/auth/tenant/allow_ip_address?tenant_id={id}` — 許可IP一覧取得
- `POST /api/v1/auth/tenant/allow_ip_address` — IP/CIDR登録
- `DELETE /api/v1/auth/tenant/allow_ip_address/{record_id}` — IP削除（論理削除）
- ファイル: `services/idp/app/api/v1/auth/ip_address/ip_address_api.py`

#### IDPログ調査結果（2026-03-23）

##### OKIテナント情報

- テナントID: `oki-osk-wcxs0`
- 許可IPリスト:
  - `210.166.123.161`
  - `210.166.123.122`
  - `210.166.123.121`
  - `210.166.123.103`
  - `210.166.123.102`
  - `210.166.123.101`
  - **`61.120.204.197`** ← JSONTYPERのIPが含まれている

##### ログインイベント

| 時刻(UTC) | ユーザー | IP | 結果 |
|---|---|---|---|
| 08:03-08:04 | j97Ph758PJc... | `240b:10:cb82:b500:...`(IPv6) | **BLOCKED** |
| 08:04 | Dp8MEG6mPE... | `203.167.56.164` | **BLOCKED**（6回試行） |
| 09:50 | `tatsuro.ide+oki-osk@jsontyper.jp` | `61.120.204.197` | 成功 |
| 10:40 | `muraoka877@oki.com` | `210.166.123.102` | 成功 |
| 11:06 | `ezawa586@oki.com` | `210.166.123.101` | 成功 |

##### IPフィルタのブロックログ

```
IP 203.167.56.164 is blocked for tenant oki-osk-wcxs0
IP 203.167.56.164 not found in allowed ranges: ['210.166.123.161', '210.166.123.122', '210.166.123.121', '210.166.123.103', '210.166.123.102', '210.166.123.101', '61.120.204.197']
```

- `203.167.56.164`（JSONTYPER別IP）はOKIテナントの許可リストに**含まれていない**→ ブロック
- ただし、このユーザーは `61.120.204.197`（許可IP）からログイン後、`203.167.56.164` からcompany-webのAPIを正常利用できている（200 OK）
- → **ログイン後のJWT Cookieは、ログイン時のIPと異なるIPからでも有効**

#### 結論: IP制限は今回の問題の原因ではない

- OKI社内ユーザーはログインに成功している（`210.166.123.*` は許可IP）
- JWT Cookieも正常に取得できている
- ページ表示も正常（200 OK）
- IDPのIP制限はログイン時のみ適用（`beforeSignIn` Hook）であり、ログイン後のAPIコールには影響しない

### 調査結論

#### 確定事実

1. IP制限は原因ではない（IDP調査で確認済み）
2. OKI社内ユーザーはログイン成功・JWT Cookie取得済み・ページ表示正常
3. OKI社内IPからのクライアントサイドAPIコール（`/api/`パス）がCloud Runに1件も到達していない
4. JSONTYPER社内からは同一のAPIコールが正常に動作する（200 OK）
5. Cloud ArmorでのブロックはDENYログがなく確認不可（LBログ自体が未記録）

#### 未特定の原因

ログイン成功後のブラウザからのAPIコールが、Cloud Runに到達する前のどこかで失敗している。考えられる箇所:

1. **OKI社内のネットワーク（プロキシ/ファイアウォール）** がXHR/fetchの`/api/`パスをブロック
2. **ブラウザ内でのエラー**（Cookie送信失敗、ネットワークエラー等）によりfetchが失敗または実行されない

### ステップ4: インフラ確認・LBログ有効化

#### GCPインフラ側の確認結果

- **Cloud Armor**: デフォルトルール（全IP許可）のみ。手動追加ルールもなし
- **IAP**: `logConfig`は設定されているが、IAP自体は**無効**（`null`）
- **curlでの確認**: Cookieなしでリクエスト → Cloud Runまで到達し`401 Unauthorized: No token provided`が返る
- **結論: GCPインフラ側でリクエストをブロックしている要素はない**

#### LBログ有効化

- `terras-gcp-infra` リポジトリの `google_compute_backend_service.company_web` に `log_config { enable = true, sample_rate = 1.0 }` を追加
- `terraform apply -target=google_compute_backend_service.company_web` で本番適用済み
- LBログの記録を確認済み

### 正常時のリクエストパターン（JSONTYPER社内からの確認）

面談ログ画面からのAPIコール（開発者ツール Networkタブ）:

```
Request URL: https://company.entry-interview.harutaka.ai/api/companies/oki-osk/jobs/oki-osk-3984ec05-e467-44e9-9575-5219603d6a91/users?page=1&limit=100
Request Method: GET
Status Code: 200 OK
Remote Address: 34.8.237.199:443

【送信されるCookie】
- __csrf=<token>
- jsontyper_auth_session=<Firebase JWT>

【重要なヘッダー】
- sec-fetch-mode: cors（クライアントサイドfetchであることを示す）
- referer: https://company.entry-interview.harutaka.ai/jobs/.../dashboard/interview-logs
```

### OKI様への確認依頼事項

面談ログ画面で開発者ツール（F12）のNetworkタブを開いた状態でページを表示し、以下を確認:

1. `/api/companies/oki-osk/.../users` のリクエストが**存在するか**
2. 存在する場合、`cookie` ヘッダーに `jsontyper_auth_session` が**含まれているか**
3. Status Codeは何か

| パターン | 原因の切り分け |
|---|---|
| リクエスト自体が存在しない | ブラウザ側のJS問題 |
| リクエストはあるがCookieがない | Cookie送信の問題 |
| Cookieありで失敗 | サーバー側の問題 |

## 対応方針

### 次に必要な確認

1. **OKI様のブラウザでのネットワーク確認**: 上記の確認依頼事項に基づき、開発者ツールのスクリーンショットを取得
2. **LBログでの突合**: OKI様がアクセスした際のLBログを確認し、`/api/` リクエストがLBまで到達しているかを確認

## 備考

- AUDITのログが詳細取得しか表示されていなく、また非常に短期間に複数表示されているようにも思える点が気になっている（今回の調査とは別件）

## 別途対応事項

### SSR（Server Component）でのAUDITログ対応

現状、AUDITログはAPI Route Handler（`withAuditLog`）にのみ実装されており、SSRで直接Prismaクエリしている画面にはAUDITログが入っていない。データ取得の記録（誰がいつどのデータにアクセスしたか）の観点で、SSR側にもAUDITログを追加すべき。

| 画面 | データ取得方法 | AUDITログ |
|---|---|---|
| 募集一覧（`/`） | SSR: `getJobs()` → Prisma直接クエリ | ❌ なし |
| 面談ログ（`/jobs/.../dashboard/interview-logs`） | API: `/api/.../users` → `withAuditLog()` | ✅ あり |

→ 別issueとして対応
