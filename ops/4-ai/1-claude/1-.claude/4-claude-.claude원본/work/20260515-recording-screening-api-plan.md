# 録画選考 API 移行対応表

セクションごとに移行元（harutaka）と移行後（ilink）の API を上下に並べる形式。セクション番号 = 当初の PR 計画番号で、実際の GitHub PR 番号と進捗を併記する。

**URL 設計**: `/api/companies/[companyCode]/jobs/[jobCode]/entry-movie/...` 配下に録画選考のサブリソースを集約する。

**セクション一覧**:

| §   | テーマ                                                              | GitHub PR                                                                                                   | 状態                         |
| --- | ------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------- | ---------------------------- |
| §1  | 動画ライブラリ + ストレージ基盤                                     | [#1322](https://github.com/jsontyper/ilink/pull/1322)                                                        | merged                       |
| §2  | 応募者基本情報マスタ + フリーエリア + Seed                          | [#1324](https://github.com/jsontyper/ilink/pull/1324) + [#1326](https://github.com/jsontyper/ilink/pull/1326) | merged                       |
| §3  | 募集の録画選考設定編集（管理者側）                                  | [#1329](https://github.com/jsontyper/ilink/pull/1329) → §4 に統合                                            | クローズ予定                 |
| §4  | 募集 Job 管理 + 設定編集（統合）                                    | [#1337](https://github.com/jsontyper/ilink/pull/1337)                                                        | open                         |
| §5  | 応募者フロー（公募）— 応募・設問読み取り・回答（旧 §5 + §6 を統合） | (未)                                                                                                        | 未着手                       |
| §6  | 応募者基本情報（27 項目）                                           | (未)                                                                                                        | 実装中（フリーエリアは除外） |
| §7  | 今回作成しないもの                                                  | —                                                                                                           | —                            |

---

## §1 動画ライブラリ + ストレージ基盤（PR #1322 merged）

### 移行元（harutaka）

| Method | URL                       | 操作                                |
| ------ | ------------------------- | ----------------------------------- |
| GET    | `/v1/storages`            | 動画ライブラリ一覧                  |
| POST   | `/v1/storages/file`       | チャンクアップロード初期化          |
| PUT    | `/v1/storages/file/:uuid` | チャンク単位の送信                  |
| POST   | `/v1/storages`            | チャンク結合 & Storage レコード作成 |
| PATCH  | `/v1/storages/:id`        | ファイル名 / メモ更新               |
| DELETE | `/v1/storages/:id`        | ストレージ削除                      |

### 移行後（ilink）

| Method | URL                                                             | 操作                                        |
| ------ | --------------------------------------------------------------- | ------------------------------------------- |
| GET    | `/api/companies/[companyCode]/entry-movie-storages`             | 動画ライブラリ一覧                          |
| POST   | `/api/companies/[companyCode]/entry-movie-storages`             | ライブラリへの新規登録                      |
| GET    | `/api/companies/[companyCode]/entry-movie-storages/[storageId]` | 動画 1 件取得                               |
| PATCH  | `/api/companies/[companyCode]/entry-movie-storages/[storageId]` | ファイル名 / メモ更新                       |
| DELETE | `/api/companies/[companyCode]/entry-movie-storages/[storageId]` | 論理削除                                    |
| GET    | `/api/companies/[companyCode]/movies/upload-url`                | アップロード用署名付き URL 発行（既存流用） |

---

## §2 応募者基本情報マスタ + フリーエリア + Seed（PR #1324 + #1326 merged）

### 移行元（harutaka）

| Method | URL                                                                                     | 操作                               |
| ------ | --------------------------------------------------------------------------------------- | ---------------------------------- |
| GET    | `/v1/free_areas`                                                                        | 企業のフリーエリア 30 枠ラベル取得 |
| PUT    | `/v1/free_areas`                                                                        | 企業のフリーエリアラベル一括更新   |
| PATCH  | `/v1/companies/:id` (`enable_candidate_additional_info` / `enable_candidate_free_area`) | 機能 ON/OFF フラグの更新           |

### 移行後（ilink）

| Method | URL                                                 | 操作                                           |
| ------ | --------------------------------------------------- | ---------------------------------------------- |
| GET    | `/api/companies/[companyCode]/user-additional-info` | 機能 ON/OFF + フリーエリア 30 枠ラベル一括取得 |
| PATCH  | `/api/companies/[companyCode]/user-additional-info` | 機能 ON/OFF + フリーエリアラベル一括更新       |

---

## §3 募集の録画選考設定編集（PR #1329 → §4 に統合、クローズ予定）

PR #1329 で実装した管理者側 GET / PUT は、§4 PR #1337 の `/jobs/[jobCode]/entry-movie` GET / PUT に **そのまま統合済み**。PR #1329 はクローズ予定。

PR #1329 で実装したエンドポイント（統合元）:

| Method | URL                                                              | 操作                                   |
| ------ | ---------------------------------------------------------------- | -------------------------------------- |
| GET    | `/api/companies/[companyCode]/jobs/[jobCode]/entry-movie-config` | 録画選考設定の取得 → §4 GET に統合     |
| PUT    | `/api/companies/[companyCode]/jobs/[jobCode]/entry-movie-config` | 録画選考設定の一括更新 → §4 PUT に統合 |

応募者側の GET 系（公開情報 / 設問一覧 / 設問詳細）は PR #1329 では作っておらず、§5 で応募者フローと一緒に作る方針。

---

## §4 募集 Job 管理 + 設定編集（PR #1337 open）

**§3 (PR #1329) を統合**。harutaka の `PUT /v1/jobs/:id` 互換で、Job + JobEntryMovieConfig + 設問 + 選択肢を 1 リソースとして扱う。

### 移行元（harutaka）

| Method | URL                       | 操作                                                                     |
| ------ | ------------------------- | ------------------------------------------------------------------------ |
| GET    | `/v1/jobs`                | 募集一覧                                                                 |
| GET    | `/v1/jobs/:id`            | 募集詳細（設問 / 選択肢 / 追加情報項目 nested）                          |
| GET    | `/v1/jobs/:id?clone=true` | コピー元の Job データ                                                    |
| POST   | `/v1/jobs`                | 募集作成（テンプレからの deep clone 含む）                               |
| PUT    | `/v1/jobs/:id`            | 募集更新（基本情報 / 公開設定 / 公募設定 / 設問 / 選択肢 すべて nested） |
| DELETE | `/v1/jobs/:id`            | 論理削除                                                                 |

### 移行後（ilink）

| Method | URL                                                                  | 操作                                                             |
| ------ | -------------------------------------------------------------------- | ---------------------------------------------------------------- |
| GET    | `/api/companies/[companyCode]/jobs/entry-movie`                      | 録画選考募集の一覧                                               |
| POST   | `/api/companies/[companyCode]/jobs/entry-movie`                      | 募集の作成（`sourceJobCode` でコピー）                           |
| GET    | `/api/companies/[companyCode]/jobs/[jobCode]/entry-movie`            | 詳細（Job + 設定 + 設問 + 選択肢）                               |
| GET    | `/api/companies/[companyCode]/jobs/[jobCode]/entry-movie?clone=true` | 新規作成フォーム pre-fill 用                                     |
| PATCH  | `/api/companies/[companyCode]/jobs/[jobCode]/entry-movie`            | 部分更新（タイトル / 公開期間 / 公募 ON/OFF / entryCode 再発行） |
| PUT    | `/api/companies/[companyCode]/jobs/[jobCode]/entry-movie`            | 全置換更新（設定 + 設問 + 選択肢 nested）                        |
| DELETE | `/api/companies/[companyCode]/jobs/[jobCode]/entry-movie`            | 論理削除                                                         |

---

## §5 応募者フロー（公募）— 応募・設問読み取り・回答（未着手）

スコープ方針: 今回は **公募 URL 経由のみ**。個別招待 URL ログイン / ATS 連携 / 応募者基本情報は移行範囲外。管理者向け応募者 CRUD は ilink 既存応募者管理で代替するため作らない。

### 移行元（harutaka）

#### 管理者向け

| Method | URL                      | 操作                        | 移行                                                       |
| ------ | ------------------------ | --------------------------- | ---------------------------------------------------------- |
| GET    | `/v1/job_candidates`     | 応募者一覧                  | しない（ilink 既存応募者管理で代替）                       |
| GET    | `/v1/job_candidates/:id` | 応募者詳細                  | しない（同上）                                             |
| POST   | `/v1/job_candidates`     | 応募者作成 / 招待コード発行 | しない（招待コード発行ロジックのみ server lib として移植） |
| PUT    | `/v1/job_candidates/:id` | 応募者情報更新              | しない                                                     |
| DELETE | `/v1/job_candidates/:id` | 応募者削除                  | しない                                                     |

#### 応募者向け

| Method | URL                                                 | 操作                                               | 移行                                                                                  |
| ------ | --------------------------------------------------- | -------------------------------------------------- | ------------------------------------------------------------------------------------- |
| POST   | `/v1/signup`                                        | 公募 URL 経由の応募者作成                          | しない（ilink 既存 signup + NextAuth signIn callback の JobApplicant 自動作成で代替） |
| POST   | `/v1/candidate_session`                             | 応募者ログイン（公募）                             | しない（NextAuth で代替）                                                             |
| GET    | `/v1/candidate_session/:invitation_code`            | 個別招待 URL のプリフロー                          | しない（今回は公募のみ）                                                              |
| GET    | `/v1/candidate_invitation_session/:invitation_code` | 招待用ログイン画面                                 | しない（今回は公募のみ）                                                              |
| POST   | `/v1/candidate_invitation_session`                  | 招待応募者登録 & ログイン                          | しない（今回は公募のみ）                                                              |
| PATCH  | `/v1/front/job_candidates/:id`                      | 応募者プロフィール更新（intro_watched / language） | する                                                                                  |
| GET    | `/v1/front/jobs/:jobId/session`                     | 自分の JobCandidate 取得（中断・再開用）           | する                                                                                  |
| GET    | `/v1/questions`                                     | 設問一覧（ATS 連携用、access_token 認証）          | しない（ATS 連携は別 PR）                                                             |
| GET    | `/v1/front/questions/:id`                           | 設問詳細（応募者向け）                             | する                                                                                  |
| POST   | `/v1/storage_logs`                                  | アップロード開始ログ記録                           | しない（GCS 側でアップロード状態を把握できるため不要）                                |
| POST   | `/v1/storages/file`                                 | チャンクアップロード初期化                         | しない（GCS 署名付き PUT URL で代替）                                                 |
| PUT    | `/v1/storages/file/:uuid`                           | チャンク単位の送信                                 | しない（同上）                                                                        |
| POST   | `/v1/storages`                                      | チャンク結合 & Storage レコード作成                | しない（GCS 署名付き PUT URL 発行 GET 1 本に集約）                                    |
| POST   | `/v1/front/questions/:questionId/results`           | 設問回答の提出                                     | する                                                                                  |
| DELETE | `/v1/front/questions/:questionId/results`           | 回答削除（撮り直し動線）                           | する                                                                                  |
| PATCH  | `/v1/front/interview_statuses/:job_candidate_id`    | 回答完了確定                                       | する                                                                                  |
| POST   | `/v1/result_hashtags`                               | 回答にハッシュタグ付与                             | する                                                                                  |

### 移行後（ilink）

#### 管理者側（company-web）

API endpoint は作らない。ilink 既存応募者管理機能を使う。

ただし server lib として以下を 1 つだけ用意する（API 非公開、呼び出し元は将来確定）:

| ファイル                   | 関数                       | 操作                                                                                                                                   |
| -------------------------- | -------------------------- | -------------------------------------------------------------------------------------------------------------------------------------- |
| `src/utils/random-code.ts` | `generateInvitationCode()` | harutaka `Devise.friendly_token` 互換の招待コード生成（15 バイト乱数を base64url エンコード + 紛らわしい文字 `lIO0` を `sxyz` に置換） |

回答取得系（応募者 1 件の全回答取得 / 回答 1 件取得）は未精査。応募者画面フローの確定後に決める。

#### 応募者側（ilink-frontend）

`session` 暗黙パターン（既存 `user-recording-answers` と同じ作法。URL に `userId` / `jobApplicantId` は出さず、NextAuth session から server 側で解決）。

| Method | URL                                                                              | 操作                                                                                                                  |
| ------ | -------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------- |
| GET    | `/api/companies/[companyCode]/jobs/[jobCode]/entry-movie/session`                | 自分のセッション取得（中断・再開用）                                                                                  |
| PATCH  | `/api/companies/[companyCode]/jobs/[jobCode]/entry-movie/session`                | セッション状態更新（`intro_watched` / `language`）                                                                    |
| GET    | `/api/companies/[companyCode]/jobs/[jobCode]/entry-movie/questions/[questionId]` | 設問詳細                                                                                                              |
| GET    | `/api/companies/[companyCode]/jobs/[jobCode]/entry-movie/answers/upload-url`     | 応募者動画用 署名付き PUT URL 発行                                                                                    |
| GET    | `/api/companies/[companyCode]/jobs/[jobCode]/entry-movie/answers`                | 自分の全回答取得                                                                                                      |
| POST   | `/api/companies/[companyCode]/jobs/[jobCode]/entry-movie/answers`                | 回答 1 件の作成 / 提出（テキスト / 選択 / 動画 / ハッシュタグ）                                                       |
| PATCH  | `/api/companies/[companyCode]/jobs/[jobCode]/entry-movie/answers/[answerId]`     | 回答 1 件の上書き                                                                                                     |
| DELETE | `/api/companies/[companyCode]/jobs/[jobCode]/entry-movie/answers/[answerId]`     | 回答 1 件の削除（撮り直し動線）                                                                                       |
| PATCH  | `/api/companies/[companyCode]/jobs/[jobCode]/entry-movie/answers/complete`       | 回答提出確定（全設問の回答完了確定、`UserEntryMovieSession.interviewStatus=2` + `interviewCompletedAt` を内部で更新） |

### Schema

[ilink-frontend #4053](https://github.com/jsontyper/ilink-frontend/pull/4053) で `UserEntryMovieSession` テーブルが追加された。`invitationCode` カラムを持ち、`JobApplicant` と 1:1 で紐付く。schema は company-web 側にコピー済み。

---

## §6 応募者基本情報（実装中、フリーエリアは除外）

応募者基本情報マスタ 27 項目（`UserAdditionalInfoMaster.isBasicInfo=true`）の Job 別 ON/OFF / 必須 / 注釈設定、および応募者からの回答取得・保存。

フリーエリア 30 項目（`UserAdditionalInfoCustom`）は harutaka 側で応募者入力 UI が未実装のため今回スコープ外（[[project_free_area_status]] 参照）。

### 設計方針

- **管理者側**: §4 で実装済みの `/jobs/[jobCode]/entry-movie` GET/PUT を**拡張**して `additionalInfoConfigs[]` を nested で同梱する。独立エンドポイントは作らない（harutaka `PUT /v1/jobs/:id` 互換、保存ボタン 1 回 / 1 transaction）。
- **応募者側**: ilink-frontend に新規エンドポイントを追加する。`JobEntryMovieConfig` → `UserEntryMovieSession` 配下に置き、応募者ごとの追加情報回答リソースとして表現する。

### 移行元（harutaka）

#### 管理者向け

| Method | URL                                                 | 操作                                  | 移行   |
| ------ | --------------------------------------------------- | ------------------------------------- | ------ |
| PUT    | `/v1/jobs/:id` (`candidate_additional_info` nested) | Job 別 27 項目の ON/OFF / 必須 / 注釈 | **§6** |

#### 応募者向け

| Method | URL                                                     | 操作                                            | 移行   |
| ------ | ------------------------------------------------------- | ----------------------------------------------- | ------ |
| GET    | `/v1/front/candidate_additional_info/:job_candidate_id` | 追加情報フォーム取得（マスタ + 既存回答マージ） | **§6** |
| PATCH  | `/v1/front/candidate_additional_info/:job_candidate_id` | 追加情報 一括保存                               | **§6** |

### 移行後（ilink）

#### §4 (#1337) GET/PUT への追加（ilink 側）

| 対象                                         | 現状                                           | §6 で追加する内容                                                                                  |
| -------------------------------------------- | ---------------------------------------------- | -------------------------------------------------------------------------------------------------- |
| `GET /jobs/[jobCode]/entry-movie` レスポンス | `additionalInfoConfigs` を含まない             | `entryMovieConfig.additionalInfoConfigs[]` を nested 同梱（27 項目マスタ × 既存設定マージ）        |
| `PUT /jobs/[jobCode]/entry-movie` リクエスト | `additionalInfoConfigs` を受け付けない         | `additionalInfoConfigs[]` を nested 受付、同 transaction で upsert                                 |
| `JobApplicantAdditionalInfoConfig` テーブル  | schema にあるが API で触っていない             | GET/PUT で読み書きする（`userAdditionalInfoMasterId` 紐付け、`isBasicInfo=true` の 27 行のみ対象） |
| 監査ログ定数                                 | `AUDIT_LOG.ENTRY_MOVIE_JOB.GET/PUT` の対象拡大 | 既存定数で吸収（新規定数なし）                                                                     |

`JobEntryMovieConfig.enableApplicantInfo` は録画選考フロー内で応募者情報入力ステップを挟むかのフラグ。GET/PUT/PATCH で読み書きするが、応募者基本情報機能そのものの ON/OFF とは独立。

#### 新規 API（ilink-frontend 側、応募者向け）

| Method | URL                                                                                                                                         | 操作                                                           |
| ------ | ------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------- |
| GET    | `/api/companies/[companyCode]/jobs/[jobCode]/job-entry-movie-config/user-entry-movie-sessions/[userId]/user-entry-movie-additional-answers` | 自分の応募者基本情報取得（マスタ + Job 設定 + 既存回答マージ） |
| PUT    | `/api/companies/[companyCode]/jobs/[jobCode]/job-entry-movie-config/user-entry-movie-sessions/[userId]/user-entry-movie-additional-answers` | 自分の応募者基本情報 一括保存                                  |

### Schema 状況

- `UserAdditionalInfoMaster` / `UserAdditionalInfoChoiceMaster`: seed 投入済み（`isBasicInfo=true` の 27 行）
- `UserAdditionalInfoCustom`: テーブル投入済み（フリーエリア用、今回スコープ外）
- `JobApplicantAdditionalInfoConfig`: schema 同期で追加済み（API 未対応 → 本セクションで対応）
- `UserEntryMovieAdditionalAnswer`: 応募者回答の保存先

---

## §7 今回作成しないもの

harutaka に存在するが移行しない API。

### §7-A メール送信関連

| Method                    | URL                                            |
| ------------------------- | ---------------------------------------------- |
| GET / POST / PUT / DELETE | `/v1/mail_templates`, `/v1/mail_templates/:id` |
| GET / POST                | `/v1/mail_histories`                           |

### §7-B 評価入力関連（ライブ面接専用）

| Method                    | URL                                 |
| ------------------------- | ----------------------------------- |
| GET / POST / PUT / DELETE | `/v1/review_templates`              |
| GET / POST / PUT / DELETE | `/v1/review_forms`                  |
| POST / PUT                | `/v1/reviews`, `/v1/review_answers` |

### §7-C 動画解析関連

| Method | URL                               |
| ------ | --------------------------------- |
| GET    | `/v1/entry_movie_reviews`         |
| GET    | `/v1/entry_movie_transcriptions`  |
| GET    | `/v1/entry_movie_gpt_results`     |
| POST   | `/v1/amivoice_transcription_jobs` |

### §7-D Zoom / ライブ連携

ライブ面接専用 API 全般。

### §7-E 要検討（今回見送り）

| Method                    | URL                      |
| ------------------------- | ------------------------ |
| GET / POST / PUT / DELETE | `/v1/progress_statuses`  |
| POST                      | `/v1/jobs/check`         |
| -                         | 日程調整スケジュール API |
