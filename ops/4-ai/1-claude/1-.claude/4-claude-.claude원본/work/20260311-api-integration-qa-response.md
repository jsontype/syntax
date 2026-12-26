# API連携に関する確認事項への回答

## 前提事項

- 先方にはAPI仕様書 v1（2025/10/29版）を提供済み
- 現在の最新版は v5（2026/02/25版）であり、APIパスやHOST URL等に変更あり

## 確認事項

### 1. 受験用URLの生成仕様について
応募者情報の送付時、レスポンスに受験用URLが含まれるという認識で相違ないでしょうか。
（例：POST https://app.entry-interview.tsubasa.example/{事業者コード}?company_code=xxx&job_code=yyy の実行時など）

### 2. Webhook URLの登録方法について
Webhook URLの登録は、Tsubasaの管理画面上から設定可能という理解でよろしいでしょうか。

### 3. Webhookの認証・検証方法について
ご提示いただいている資料では「User-Agent情報」の記載のみとなっておりますが、その他の認証や検証（署名検証など）についてはどのような仕様を想定されていますでしょうか。

### 4. Webhookのリトライポリシーについて
送信失敗時のリトライ回数や間隔など、規定のポリシーがございましたら詳細を教えてください。

### 5. report_urlと応募者閲覧用URLの違いについて
以下の点について詳細をご教示ください。
- 面接結果の参照にあたり、どちらの利用が推奨されますか。
- 閲覧用URLはaccess_tokenを利用していますが、将来的に有効期限が設定される認識でよいでしょうか。
- どちらのURLもiframeでの埋め込み表示は可能でしょうか（ドメイン許可設定の要否など）。

### 6. 応募者管理APIのレスポンス詳細について
GET /api/v1/job_candidates/{client_entry_id} におけるレスポンス情報の詳細は既に確定していますでしょうか。

### 7. レート制限について（※こちらは至急ではございません）
API呼び出しのレート制限に関する具体的な数値等の情報が決まっていましたら、併せてご教示ください。

### 8. 受験用URLの形式について
受験用URLは「単一」でしょうか、それとも「複数（選択式）」の形式でしょうか。
他社サービスでは複数選択可能なケースも多いため、設計判断のため確認させてください。

---

## 回答案 (インラインで回答)

### 1. 受験用URLの生成仕様について

はい、相違ございません。API仕様書に記載の通り、以下のエンドポイントに対して企業コードと求人コードを指定してPOSTする形式となります。

```
POST https://app.entry-interview.tsubasa.example/{事業者コード}?company_code=xxx&job_code=yyy
```

送信データ: `client_entry_id=zzz`

### 2. Webhook URLの登録方法について

現時点では管理画面上からのAI面接用のWebhook URL設定機能はございませんが、今後、tsubasa管理画面からWebhook URLを設定可能にする予定です。

### 3. Webhookの認証・検証方法について

署名検証（HMAC-SHA256等）やIP制限による送信元制御など、ご要望いただいた内容での検討はさせていただきますので、ご相談ください。

### 4. Webhookのリトライポリシーについて

以下のリトライポリシーを想定しております。

- **リトライ回数**: 最大3回
- **リトライ間隔**: 2秒 × 試行回数（線形バックオフ: 2秒、4秒、6秒）
- **タイムアウト**: 10秒

レスポンス要件として、HTTP 200を10秒以内に返却いただく仕様となっております。

### 5. report_urlと応募者閲覧用URLの違いについて

1. **推奨利用**: 閲覧用URL（`/oauths/candidate`）を推奨いたします。認証付きでセキュアにアクセス可能です。`report_url`はWebhook通知時の参考情報としてご利用ください。

2. **access_tokenの有効期限**: はい、将来的に有効期限を設ける予定です。

3. **iframeでの埋め込み**:
   - 閲覧用URL（`/oauths/candidate`）: iframe埋め込み **可能** です。
   - `report_url`: iframe埋め込み **不可** です。
   - iframe許可ドメインの設定にも対応しております。

### 6. 応募者管理APIのレスポンス詳細について

確定しております。お渡ししたv1資料には未記載でしたが、最新版の仕様書にレスポンス詳細を追記しております。最新版を別途お送りいたしますのでご確認ください。

### 7. レート制限について

現時点では明確な閾値としては定めておりません。貴社のご利用想定（リクエスト頻度・規模等）がございましたらお知らせいただければ、それに応じた制限値の設定を検討させていただきます。

### 8. 受験用URLの形式について

単一URL形式です。1候補者につき1つの `interview_url` を返却いたします。複数選択式には現在対応しておりません。

---

## 調査結果

### 調査対象ファイル

| ファイル | 内容 |
|---------|------|
| `services/external-api/docs/api-spec/20251029_AI面接_外部連携API.md` | 先方提供済みAPI仕様書 (v1) |
| `services/external-api/docs/api-spec/20260225_AI面接_外部連携API.md` | 最新API仕様書 (v5) |
| `services/external-api/docs/README.md` | 外部連携API概要ドキュメント |
| `services/external-api/app/api/v1/oauths/job_candidates.py` | 候補者管理APIエンドポイント |
| `services/external-api/app/services/job_candidates/main.py` | 候補者サービスロジック |
| `services/external-api/app/core/settings.py` | 設定値 |
| `services/external-api/app/core/auth.py` | 認証処理 |
| `services/company-web/src/app/(ats)/oauths/candidate/route.ts` | OAuth閲覧用URLのRoute Handler |
| `services/company-web/src/app/(ats)/oauths/report/[sessionId]/page.tsx` | レポート表示ページ |
| `services/company-web/next.config.ts` | セキュリティヘッダー設定 |
| `services/company-web/src/types/ats-integration.ts` | ATS連携型定義 |
| `infra/modules/cloudrun-webhook/` | Webhookインフラ構成 |
| `wing-frontend/src/services/ats/iweb/webhook.ts` | i-web Webhook送信・リトライ実装 |
| `wing-frontend/src/services/ats/iweb/types.ts` | i-web Webhook定数（リトライ回数・間隔・タイムアウト） |

### 各回答の論拠

#### 1. 受験用URLの生成仕様

- `POST /api/v1/oauths/job_candidates` のレスポンスに `interview_url` が含まれる
- URL形式: `{APP_URL}/{ats_integration}?company_code={company_code}&job_code={job_code}`
- 同一候補者（企業 x ATS x client_entry_id）が既に登録済みの場合は既存データを返却（冪等性あり）
- API仕様書の「往路：応募者情報の送付」にはブラウザリダイレクト方式（`POST https://app.entry-interview.tsubasa.example/{事業者コード}?company_code=xxx&job_code=yyy`）も記載あり。外部連携APIとしては `POST /api/v1/oauths/job_candidates` を使用

#### 2. Webhook URLの登録方法

- API仕様書にWebhook通知の仕様は記載あるが、Webhook URLの登録方法については明示的な記載なし
- コードベース上のATS連携パターン:
  - SONAR: 固定エンドポイント（`https://sonar-apigateway.snar.jp/webtest/WebTestResults`）
  - i-web: `Company.atsWebhookUrl` フィールドに格納されたURLを使用
  - AOL: Pull型（Webhookではなく、GET APIで結果取得）
- AOL連携はPull型のためWebhook不要と想定。Push型が必要な場合は管理画面設定 or API登録の実装が必要

#### 3. Webhookの認証・検証方法

- v1資料の記載: `User-Agent: I-Link-Webhook/1.0`、`Content-Type: application/json`
- v5ではWebhookヘッダーからUser-Agentの記載が削除されている
- 署名検証等の追加認証は現在仕様に含まれていない
- インフラ側のセキュリティ機構:
  - Cloud Run Webhookサービス用のHMAC鍵管理（Secret Manager）
  - Cloud Armor によるIP制限（許可リスト設定済み）

#### 4. Webhookのリトライポリシー

- API仕様書記載のレスポンス要件: HTTP 200、10秒以内に応答、レスポンスボディは512バイト以内
- `wing-frontend` のi-web Webhook実装（`src/services/ats/iweb/webhook.ts`）に基づく:
  - 最大リトライ回数: 3回（`IWEB_CONSTANTS.MAX_RETRIES`）
  - リトライ間隔: 2秒 × attempt（線形バックオフ、`IWEB_CONSTANTS.RETRY_DELAY = 2000`）
  - タイムアウト: 10秒（`IWEB_CONSTANTS.API_TIMEOUT = 10000`）
  - 失敗時: `InterviewReport.atsSyncStatus` を `'failed'` に更新

#### 5. report_urlと応募者閲覧用URLの違い

| 項目 | report_url (Webhook内) | 閲覧用URL (oauths/candidate) |
|------|----------------------|------------------------------|
| 形式 | `https://app.entry-interview.tsubasa.example/report/{interview_uuid}` | `https://company.entry-interview.tsubasa.example/oauths/candidate?access_token={token}&client_entry_id={id}` |
| 用途 | Webhook通知時のレポート直接参照 | ATS側からの企業向けレポート閲覧 |
| 認証 | URLに含まれるuuidのみ | access_token + client_entry_id（OAuthセッション + HMAC-SHA256署名Cookie） |
| 有効期限 | なし（UUID知得で恒久アクセス可） | access_tokenは現在無期限（将来的に有効期限設定予定）、Cookieセッションは30分 |

- iframeヘッダー設定（`next.config.ts`）:
  - 閲覧用URL（`/oauths/*`）: `X-Frame-Options: SAMEORIGIN`, `Content-Security-Policy: frame-ancestors 'self' *` → iframe可
  - report_url（`/report/*`）: `X-Frame-Options: DENY`, `Content-Security-Policy: frame-ancestors 'none'` → iframe不可
  - iframe許可ドメイン設定時は `document.referrer` との照合で制限適用

#### 6. 応募者管理APIのレスポンス詳細

- v1（20251029版）: `GET /api/v1/job_candidates/{client_entry_id}` のレスポンス詳細の記載なし
- v5（20260225版）: `GET /api/v1/oauths/job_candidates/{client_entry_id}` のレスポンス例・フィールド定義が追記済み
- v1→v5でAPIパスが `/api/v1/job_candidates/` → `/api/v1/oauths/job_candidates/` に変更

実装済みレスポンスフィールド:

| フィールド | 型 | 説明 |
|-----------|-----|------|
| client_entry_id | string | ATS側で管理する応募者ID |
| company_code | string | 企業コード |
| job_code | string | 求人コード |
| name | string | 候補者名 |
| email | string | メールアドレス |
| report_submission_state | string | `"planned"` / `"submitted"` / `"declined"` |
| company_report_url | string \| null | submitted時のみ値が入る企業向けレポートURL |
| created_at | datetime | 作成日時（ISO 8601） |
| updated_at | datetime | 更新日時（ISO 8601） |

#### 7. レート制限

- 明確な閾値は現時点で未定義
- アプリケーションレベル・インフラレベル（Cloud Armor / Cloud Run）ともにレート制限は未実装
- HTTP 429 (Too Many Requests) はAPI仕様のレスポンスコード一覧に定義済み
- 先方の利用想定に応じて制限値を設定する方針

#### 8. 受験用URLの形式

- `POST /api/v1/oauths/job_candidates` のレスポンスで `interview_url` は1候補者につき1つ
- 1つの求人（job_code）に対して1つの受験URLを生成。複数選択式は未対応
