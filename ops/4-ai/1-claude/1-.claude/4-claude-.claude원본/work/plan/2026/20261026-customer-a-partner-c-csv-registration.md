# サンプル社87 サンプル社C CSV からの応募者登録 実装計画

作成日: 2026-10-26
最終更新: 2026-10-31
ステータス: 計画中

## このファイルの役割

サンプル社87様のサンプル社C応募者 CSV を RPA が external-api に投げて応募者を登録する件の設計と実装 TODO を置く。事実は [research](../../research/2026/20261026-customer-a-partner-c-csv-registration.md)、論点と決定は [discussion](../../discussion/2026/20261026-customer-a-partner-c-csv-registration.md)。

## 設計

### 応募者 CSV の登録（external-api）

- `POST /api/v1/oauths/job_candidates/csv`（multipart: `file`・`send_notification`）
- 文字コードは BOM 付き UTF-8 → UTF-8 → cp932 の順に判定する
- 列の変換

| 登録の項目 | CSV の列 | 変換 |
|---|---|---|
| `client_entry_id` | 管理番号 | そのまま |
| `name` | 氏名 | そのまま |
| `email` | メールアドレス1 | そのまま |
| `users.phone_number` | 電話番号1 | そのまま保存する（SMS の宛先・`/v/` の照合に使う） |
| 募集 | 店舗・職種 | 募集ラベルから引く（下記） |

- 募集の引き方: トークンの企業の、削除されていない募集のうち、「店舗：{店舗}」「職種：{職種}」の 2 つのラベル（`company_job_labels.name` の完全一致、削除されていないもの）が両方付いたもの。無ければその行は失敗。あれば `is_active` の募集のうち `created_at` が最新のもの。公開中が無ければ失敗
- 登録は company-web の内部 API `POST /api/internal/companies/[companyCode]/jobs/[jobCode]/job_candidates`（`route.ts`）と同じ流れで、`users` と `job_applicants` に入れる。`temporary_ats_sessions` は作らない
  1. ブラックリスト照合（同じメール × 募集 × `client_entry_id` の応募がある再送は照合しない）
  2. `users` をメールアドレスで引き、無ければ作る（`findOrCreateUserByEmail` と同じ）。電話番号は `users.phone_number` が空のときだけ入れる（既存の値は上書きしない）
  3. `job_applicants` を登録する（`createJobCandidate` と同じ。同じ `client_entry_id` の応募があれば既存を返す、未紐付けの応募があれば `client_entry_id` を紐付ける、無ければ招待コードを採番して作る）
- 受験 URL は `/v/{job_applicants.invitation_code}`。リンク（GET）で開ける
- 受験案内の SMS・メールは `send_notification=true` かつ新規登録のときだけ、`/v/` の URL で送る
- 結果は行番号・管理番号・成否・理由・`job_code`・`entry_url` の配列で返す
- 店舗・職種・生年月日・性別は保存せず、行ごとの結果と合わせてログに出す
- external-api のモデルに足すもの: `company_job_labels` / `job_labels` の読み取り用モデル、`job_applicants` の `client_entry_id` / `invitation_code` 列、`users` の `phone_number` 列

### users の電話番号（migration は wing-frontend）

- `users.phone_number`（nullable）を足す

### `/v/` の入場（wing-frontend）

- ログイン画面の入力欄を「メールアドレスまたは電話番号」の 1 つにする。`@` を含めばメールアドレス、含まなければ電話番号として照合する
- 電話番号はハイフン・空白を除いて比べる
- 電話番号で入場できるのは `users.phone_number` が入っている応募者だけ。それ以外の応募者は今までどおりメールアドレスで照合する

### 企業の設定

- `/v/` から入場させるため、サンプル社87様の企業の `enable_invitation_entry` を true にする

## シーケンス図

### 応募者 CSV の登録

```mermaid
sequenceDiagram
    autonumber
    participant RPA
    participant API as external-api
    participant DB
    participant Notify as 配信基盤（SMS・メール）

    RPA->>API: POST /api/v1/oauths/authorizations（client_id / client_secret）
    API-->>RPA: access_token
    RPA->>API: POST /api/v1/oauths/job_candidates/csv<br/>Bearer トークン・file・send_notification
    API->>API: 文字コード判定（UTF-8 → cp932）・必要な列の確認
    alt 読めない / 列が足りない
        API-->>RPA: 400
    end

    loop CSV の 1 行ごと
        API->>API: 管理番号・氏名・メールアドレス1 を検証
        alt 不正
            Note over API: validation_error
        else
            API->>DB: 「店舗：{店舗}」「職種：{職種}」のラベルが両方付いた募集
            DB-->>API: 募集の一覧
            alt 0 件
                Note over API: job_not_found_by_labels
            else 公開中が無い
                Note over API: active_job_not_found
            else
                API->>API: 公開中のうち作成日時が最新の募集
                API->>DB: 同じ メール × 募集 × 管理番号 の応募があるか（再送か）
                opt 再送でない
                    API->>DB: ブラックリスト照合（当たれば blocked_email）
                end
                API->>DB: users をメールアドレスで引く・無ければ作る
                API->>DB: job_applicants を登録<br/>（再送は既存を返す・未紐付けは紐付け・無ければ招待コードを採番して作成）
                opt send_notification = true かつ 新規登録
                    API->>Notify: /v/{招待コード} を SMS（電話番号1）・メールで送る
                end
            end
        end
        API->>API: 行の結果と 店舗・職種・生年月日・性別 をログに出す
    end
    API-->>RPA: 200 件数と行ごとの結果（理由・job_code・entry_url）
```

### 応募者の受検

```mermaid
sequenceDiagram
    autonumber
    actor Applicant as 応募者
    participant FE as wing-frontend
    participant DB

    Applicant->>FE: GET /v/{招待コード}（SMS・メールのリンク）
    FE->>DB: job_applicants を招待コードで引く
    alt 見つからない
        FE-->>Applicant: 404
    end
    FE-->>Applicant: ログイン画面
    Applicant->>FE: メールアドレス または 電話番号 を入力
    FE->>DB: 招待コードの応募者のメールアドレス・電話番号と照合
    FE-->>Applicant: 入場（登録済みの users・job_applicants で受検）
    Note over FE: 受検結果はサンプル社Cへ返さない
```

## PR

予定（base は release/20261104。仕様書の追記は main）:

1. wing-frontend: migration（`users.phone_number`）
2. wing-frontend: `/v/` の入場をメールアドレスまたは電話番号の照合にする
3. wing: スキーマ同期
4. wing: external-api の募集ラベルのモデルと応募者 CSV の登録 API（[#3425](https://github.com/jsontyper/wing/pull/3425) を job_applicants への登録に作り直す）
5. wing: サンプル社C様向け仕様書の追記（[#3426](https://github.com/jsontyper/wing/pull/3426)）

## 実装 TODO

- [ ] 1〜5 の PR
- [ ] dev で 募集にラベルを付ける → 応募者 CSV の登録 → `/v/` から受検 を通す
- [ ] 本番のサンプル社87様の企業の `enable_invitation_entry` を true にする（運用手順は別途）
