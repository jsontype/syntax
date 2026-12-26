# 録画選考 移行調査

## 概要

harutakaの録画選考機能をAI面接（ilink / ilink-frontend）に移植する。
harutakaには動画選考・動画解析・Web面接・管理画面の機能がある。
今回の移行対象は**動画選考（動画をアップロードして投稿する機能）のみ**。移行先はilink-frontend。
管理画面については今回は対象外とし、必要に応じて今後移行する。

## 関連リポジトリ

### 移行先

- `ilink` — 企業向け（company-web）
- `ilink-frontend` — 応募者向け（今回の移行先）

### 移行元（調査対象）

- `HARUTAKA_Frontend`
- `HARUTAKA_Server`
- `harutaka-v1-headquarter`
- `harutaka-ef-nlp`：前処理ではあるが今回は不要だと考える：https://github.com/jsontyper/harutaka-ef-nlp
- `harutaka-ef-nlp-infra`：上記のインフラ：https://github.com/jsontyper/harutaka-ef-nlp-infra/tree/main

## 前提事項

### ilink: 企業向け

- リポジトリ: `ilink`（モノレポ）
- 主要サービス: `services/company-web`（Next.js 16, App Router, React 19, Tailwind CSS 4, Prisma）
- 用途: 企業が募集・応募者・面接結果を管理する画面
- 主なページ:
  - `(entry)/` — 募集一覧（`/`）、募集ダッシュボード（`/jobs/[jobCode]/dashboard/`）、募集編集、面接レポート
  - `(ats)/` — ATS/OAuth連携（候補者登録、レポート参照）
- API（BFF層）: `/api/companies/[companyCode]/...`、`/api/interview-sessions/[sessionId]/...` 等
- DB: Prisma（PostgreSQL / AlloyDB）。**スキーマはilink-frontendから同期**（`npm run db:setup`）
- コンポーネント構成: `contents/` → `features/` → `shared/` の3層構造
- UIライブラリ: `@jsontyper-inc/component-ui`

### ilink-frontend: 応募者向け

- リポジトリ: `ilink-frontend`
- スタック: Next.js 14, App Router, React, TypeScript, Tailwind CSS, Prisma
- 用途: 応募者がAI面接を受ける画面
- **DB管理はこちらが担当**（マイグレーション・Seed含む）
- 主なページ:
  - `interview-setup/` — 面接準備フロー（名前入力、カメラ/マイクチェック、面接官選択、チュートリアル等）
  - `interview/` — AI面接実施画面（3Dアバター、音声処理、多言語対応）
  - `feedback-report/` / `feedback-history/` — フィードバックレポート
  - `interview-results/` — 面接結果
  - `sign-in` / `forgot-password` / `change-password` — 認証系
- API: `/api/` 配下に多数（interview-sessions, jobs, companies, feedback-reports, upload-video-chunk 等）
- 認証: NextAuth.js + AWS Cognito
- 特徴的な技術:
  - 3D Virtual Human（VRM/Three.js）
  - リアルタイム音声処理（VAD/ONNX）
  - マルチブランド対応（OfferBox, uCareer, Harutaka）
- コンポーネント構成: `contents/` → `features/` → `shared/` の3層構造（ilinkと同じパターン）
- DB: Prisma（MySQL主体 + PostgreSQL/AlloyDB）。マイグレーション・Seedはこちらで管理

## 調査項目

### 1. コードの全容

#### 1-1. DB（スキーマ・テーブル構成・ER図）

録画選考に関連するテーブル一覧（HARUTAKA_Server、Ridgepoleによるスキーマ管理）。

##### 中核テーブル

| テーブル | 概要 | 参照パス |
|---------|------|---------|
| `jobs` | 募集。`start_video_id`/`end_video_id`（開始・終了動画）、`entry_code`（エントリーコード）、`open_from`/`open_to`（公開期間） | `db/schemas/jobs.schema` |
| `job_basic_infos` | 募集の基本情報。名前、説明、ロゴ、背景画像、`entry_finder_analytics_flag`（動画解析）等 | `db/schemas/job_basic_infos.schema` |
| `job_candidates` | 応募者（募集×候補者）。`interview_status`、`current_question_id`、`invitation_code`、`interview_completed_at`等 | `db/schemas/job_candidates.schema` |
| `questions` | 設問。`content`（設問文）、`answer_type`（回答タイプ）、`storage_id`（設問動画）、`max_answer_length`、`one_shot_recording`（一発撮り）、`allow_video_uploading_flag`（動画アップロード許可）、`position`（並び順） | `db/schemas/questions.schema` |
| `answers` | 設問の選択肢。`question_id`、`content`、`point`、`next_question_uid`（分岐先） | `db/schemas/answers.schema` |
| `results` | 応募者の回答。`job_candidate_id`、`question_id`、`answer_id`、`content`（テキスト回答）、`storage_id`（動画回答） | `db/schemas/results.schema` |
| `companies` | 企業。`company_code`、ロゴ、背景画像等 | `db/schemas/companies.schema` |

##### 動画ストレージ関連

| テーブル | 概要 | 参照パス |
|---------|------|---------|
| `storages` | 動画・ファイルのメタデータ。ポリモーフィック（`storable_type`/`storable_id`）。`media_file_name`、`transcoder_status`、`video_length`、`amivoice_transcription_status`等 | `db/schemas/storages.schema` |
| `storage_chunked_uploads` | チャンクアップロード管理。`uuid` | `db/schemas/storage_chunked_uploads.schema` |
| `storage_logs` | アップロードログ。`upload_started_at`/`upload_finished_at`、`job_candidate_id`、`question_id`、`success` | `db/schemas/storage_logs.schema` |
| `video_keys` | 動画キー。`storage_log_id`、`key` | `db/schemas/video_keys.schema` |

##### 動画解析・AI関連（移行対象外だが参考）

※ 文字起こしだけ、リアルタイムなので、対応必要(かも)

| テーブル | 概要 | 参照パス |
|---------|------|---------|
| `entry_movie_reviews` | 動画解析結果（スコア・印象分析）。`job_candidate_id`、各種スコア | `db/schemas/entry_movie_reviews.schema` |
| `entry_movie_review_averages` | 解析スコアの募集平均値 | `db/schemas/entry_movie_review_averages.schema` |
| `entry_movie_transcriptions` | 動画の文字起こし。`storage_id`、`amivoice_text_all` | `db/schemas/entry_movie_transcriptions.schema` |
| `entry_movie_keywords` | 動画から抽出されたキーワード | `db/schemas/entry_movie_keywords.schema` |
| `entry_movie_gpt_results` | GPTによる動画評価・深掘り質問生成 | `db/schemas/entry_movie_gpt_results.schema` |
| `entry_movie_feedbacks` | 企業ごとのフィードバック設定 | `db/schemas/entry_movie_feedbacks.schema` |

##### 応募者追加情報

| テーブル | 概要 | 参照パス |
|---------|------|---------|
| `candidate_additional_info_items` | 追加情報の項目定義（募集単位）。`input_type`、`is_required`、`position` | `db/schemas/candidate_additional_info_items.schema` |
| `candidate_additional_info_contents` | 応募者ごとの追加情報回答 | `db/schemas/candidate_additional_info_contents.schema` |
| `candidate_additional_select_items` | 選択式追加情報の選択肢 | `db/schemas/candidate_additional_select_items.schema` |
| `candidate_additional_select_contents` | 選択式追加情報の回答 | `db/schemas/candidate_additional_select_contents.schema` |

##### その他関連

| テーブル | 概要 | 参照パス |
|---------|------|---------|
| `progress_statuses` | 選考ステータス（企業ごとにカスタム定義） | `db/schemas/progress_statuses.schema` |
| `result_hashtags` | 回答に付けられたハッシュタグ | `db/schemas/result_hashtags.schema` |

##### ER図（録画選考の中核）

```
companies ─── jobs ─── job_basic_infos
                │
                ├── questions ─── answers
                │       │
                │       └── storages（設問動画）
                │
                └── job_candidates
                        │
                        ├── results ─── storages（回答動画）
                        │       │
                        │       ├── answer_id → answers
                        │       └── question_id → questions
                        │
                        ├── candidate_additional_info_contents
                        │
                        └── entry_movie_reviews（解析結果）
```

#### 1-2. API リスト

HARUTAKA_Server（Rails API）の録画選考関連エンドポイント。全て `/api/v1/` 配下。
参照: `HARUTAKA_Server/config/routes.rb`

##### 応募者向け（front namespace）— 録画選考の中心

| メソッド | パス | コントローラー | 機能 |
|---------|------|--------------|------|
| GET | `/front/questions/:id` | `front/questions#show` | 設問取得 |
| POST | `/front/questions/:questionId/results` | `front/questions/results#create` | 回答（動画含む）の投稿 |
| DELETE | `/front/questions/:questionId/results` | `front/questions/results#delete` | 回答の削除 |
| GET | `/front/answers/:id` | `front/answers#show` | 選択肢取得 |
| GET/PATCH | `/front/job_candidates/:id` | `front/job_candidates#show/update` | 応募者情報の取得・更新 |
| PATCH | `/front/interview_statuses/:job_candidate_id` | `front/interview_statuses#update` | 面接ステータス更新 |
| GET | `/front/user` | `front/user#show` | 現在のユーザー情報 |
| GET | `/front/companies` | `front/companies#show` | 企業情報取得 |
| GET | `/front/jobs/:jobId/session` | `front/jobs/session#show` | 募集のセッション情報 |
| GET/PATCH | `/front/candidate_additional_info/:job_candidate_id` | `front/candidate_additional_info#show/update` | 追加情報の取得・更新 |
| POST/PATCH | `/front/pincodes` | `front/pincodes#create/update` | PINコード認証 |

##### ストレージ（動画アップロード）— uploadサブドメイン

| メソッド | パス | コントローラー | 機能 |
|---------|------|--------------|------|
| POST | `/storages` | `storages#create` | 動画アップロード（メタデータ作成） |
| POST | `/storages/file` | `storages#create_file` | ファイルアップロード |
| PUT | `/storages/file/:uuid` | `storages#update_file` | チャンクアップロード（続き） |

##### セッション認証

| メソッド | パス | コントローラー | 機能 |
|---------|------|--------------|------|
| POST | `/candidate_session` | `candidate_sessions#create` | 応募者ログイン |
| DELETE | `/candidate_session` | `candidate_sessions#destroy` | 応募者ログアウト |
| GET | `/candidate_session/:id` | `candidate_sessions#show` | セッション確認 |
| POST | `/candidate_invitation_session` | `candidate_invitation_sessions#create` | 招待コードでのログイン |

##### その他関連

| メソッド | パス | コントローラー | 機能 |
|---------|------|--------------|------|
| POST | `/storage_logs` | `storage_logs#create` | アップロードログ記録 |
| GET | `/questions` | `questions#index` | 設問一覧 |
| POST | `/result_hashtags` | `result_hashtags#create` | ハッシュタグ付与 |

##### 参照コントローラーパス

- `app/controllers/api/v1/front/questions_controller.rb`
- `app/controllers/api/v1/front/questions/results_controller.rb`
- `app/controllers/api/v1/front/answers_controller.rb`
- `app/controllers/api/v1/front/job_candidates_controller.rb`
- `app/controllers/api/v1/front/interview_statuses_controller.rb`
- `app/controllers/api/v1/front/candidate_additional_info_controller.rb`
- `app/controllers/api/v1/storages_controller.rb`
- `app/controllers/api/v1/storage_logs_controller.rb`
- `app/controllers/api/v1/candidate_sessions_controller.rb`
- `app/controllers/api/v1/candidate_invitation_sessions_controller.rb`

#### 1-3. ページリスト

HARUTAKA_Frontend の `packages/candidate/` が応募者向けフロントエンド（SPA、React + webpack）。
参照: `HARUTAKA_Frontend/packages/candidate/src/scripts/pages/`

##### Entry（エントリー・ログイン）

| ページ | パス | 機能 |
|-------|------|------|
| `StartPage` | `Entry/StartPage.tsx` | エントリー開始画面 |
| `LoginPage` | `Entry/LoginPage.tsx` | ログイン画面 |
| `SigninPage` | `Entry/SigninPage/index.tsx` | サインイン（メールアドレス入力） |
| `SignupPage` | `Entry/SignupPage/index.tsx` | サインアップ（プロフィール入力 → 確認） |
| `ClosedPage` | `Entry/ClosedPage/index.tsx` | 募集終了画面 |

##### Interview（録画選考の中心フロー）

| ページ | パス | 機能 |
|-------|------|------|
| `Interview/index.tsx` | ルートコンポーネント | 面接フロー全体の制御 |
| `StartPage` | `Interview/StartPage/index.tsx` | 面接開始画面（チュートリアルカルーセル付き） |
| `AdditionalInfoPage` | `Interview/AdditionalInfoPage/index.tsx` | 追加情報入力（テキスト、テキストエリア、ラジオボタン） |
| `QuestionPage` | `Interview/QuestionPage/index.tsx` | 設問への回答画面 |
| `ConfirmPage` | `Interview/ConfirmPage/index.tsx` | 回答確認画面（追加情報含む） |
| `ReviewPage` | `Interview/ReviewPage/index.tsx` | 回答レビュー画面（追加情報含む） |
| `ThanksPage` | `Interview/ThanksPage/index.tsx` | 完了画面 |

##### QuestionPage 内の回答タイプ別コンポーネント

| コンポーネント | パス | 機能 |
|-------------|------|------|
| `VideoAnswer` | `QuestionPage/VideoAnswer/index.tsx` | **動画回答**（録画選考の核心） |
| `TextAnswer` | `QuestionPage/TextAnswer/index.tsx` | テキスト回答 |
| `ImageAnswer` | `QuestionPage/ImageAnswer/index.tsx` | 画像回答 |
| `SingleAndMultipleChoiceAnswer` | `QuestionPage/SingleAndMultipleChoiceAnswer/index.tsx` | 単一選択・複数選択回答 |
| `DateYmdAnswer` | `QuestionPage/DateYmdAnswer/index.tsx` | 日付回答 |
| `ScheduleAnswer` | `QuestionPage/ScheduleAnswer/index.tsx` | 日程調整回答 |
| `ResumeAnswer` | `QuestionPage/ResumeAnswer/index.tsx` | 履歴書アップロード |

##### VideoAnswer のサブコンポーネント（録画・アップロード）

| コンポーネント | パス | 機能 |
|-------------|------|------|
| `UploadOrRecordModal` | `VideoAnswer/parts/UploadOrRecordModal/index.tsx` | 録画 or アップロード選択モーダル |
| `RecordVideoModal` | `VideoAnswer/parts/RecordVideoModal/index.tsx` | カメラ録画モーダル（設定、タイマー、ビデオコンテナ） |
| `FileUpload` | `VideoAnswer/parts/FileUpload/index.tsx` | ファイルアップロード |
| `UploadedVideoReview` | `VideoAnswer/parts/UploadedVideoReview/index.tsx` | アップロード済み動画のレビュー（ハッシュタグ編集） |
| `Instructions` | `VideoAnswer/parts/Instructions/index.tsx` | 録画の説明・手順 |
| `RecordingTipsModal` | `VideoAnswer/parts/RecordingTipsModal/index.tsx` | 録画のコツモーダル |
| `ConfirmUploadModal` | `VideoAnswer/parts/ConfirmUploadModal/index.tsx` | アップロード確認モーダル |
| `SilentVideoConfirmModal` | `VideoAnswer/parts/SilentVideoConfirmModal/index.tsx` | 無音動画の確認モーダル |

##### その他ページ

| ページ | パス | 機能 |
|-------|------|------|
| `ReportPage` | `ReportPage/index.tsx` | レポート画面 |
| `SchedulePage` | `SchedulePage.tsx` | 日程調整画面 |
| `NotFoundPage` | `NotFoundPage.tsx` | 404画面 |

#### 1-4. その他（ジョブ・バッチ・外部連携等）

##### Sidekiqワーカー（バックグラウンドジョブ）

| ワーカー | パス | 機能 |
|---------|------|------|
| `UpdateStorageWorker` | `app/workers/update_storage_worker.rb` | 動画アップロード後のメタデータ更新・トランスコード |
| `DeleteStorageWorker` | `app/workers/delete_storage_worker.rb` | 動画の削除処理 |
| `PostWebhookEntryFinderWorker` | `app/workers/post_webhook_entry_finder_worker.rb` | 動画解析のWebhook通知 |

##### サービス層

| サービス | パス | 機能 |
|---------|------|------|
| `UpdateCurrentQuestionService` | `app/services/update_current_question_service.rb` | 回答後の現在質問の更新（フロー制御） |
| `UpdateNextQuestionUidService` | `app/services/update_next_question_uid_service.rb` | 分岐ロジックに基づく次の質問の決定 |
| `MovieMetadataService` | `app/services/movie_metadata_service.rb` | 動画メタデータの処理 |
| `UpdateStorageMaskNameService` | `app/services/update_storage_mask_name_service.rb` | ストレージのマスク名更新 |
| `EntryGptService` | `app/services/entry_gpt_service.rb` | GPTによる動画評価（解析系、参考） |
| `UpdateEntryMovieReviewService` | `app/services/update_entry_movie_review_service.rb` | 解析結果の更新（解析系、参考） |

##### メーラー

| メーラー | パス | 機能 |
|---------|------|------|
| `JobCandidateSender` | `app/mailers/job_candidate_sender.rb` | 応募者への招待メール・完了メール送信 |

##### 外部連携

- **AWS S3**: 動画ファイルの保存先
- **AWS Elastic Transcoder / MediaConvert**: 動画のトランスコード処理
- **AmiVoice**: 音声文字起こし（解析系）
- **ATS連携**: OAuth経由での応募者登録・動画投稿（`oauths` namespace）

### 2. 機能一覧・要件

#### 2-1. エントリー・認証

- **エントリーコードによるアクセス**: `jobs.entry_code` でURLを生成、応募者がアクセス
- **招待コードによるアクセス**: `job_candidates.invitation_code` による個別招待
- **サインアップ**: メールアドレス + 名前等を入力して応募者アカウント作成
- **サインイン**: 既存アカウントでのログイン
- **PINコード認証**: 一時的なアクセス認証
- **募集公開期間制御**: `jobs.open_from` / `jobs.open_to` による公開期間、期間外は `ClosedPage` 表示
- **多言語対応**: `job_candidates.language` による言語切替（`constants/i18n/`）

#### 2-2. 面接フロー（録画選考の中心）

- **開始画面**: チュートリアルカルーセルによる操作説明
- **追加情報入力**: 企業が定義した追加項目への回答（テキスト、テキストエリア、ラジオボタン、選択式）
  - 項目定義: `candidate_additional_info_items`（`input_type`、`is_required`、`position`で制御）
  - 選択肢: `candidate_additional_select_items`
- **設問への回答**: `questions` テーブルの `position` 順に表示
  - `answer_type` による回答タイプの分岐（動画、テキスト、画像、単一選択、複数選択、日付、日程調整、履歴書）
  - 分岐ロジック: `answers.next_question_uid` / `questions.next_question_uid` による条件分岐
  - 設問動画の再生: `questions.storage_id` で紐づく動画を設問として再生
- **回答確認画面**: 全回答の確認（追加情報含む）
- **回答レビュー画面**: 投稿前の最終確認
- **完了画面**: 投稿完了のサンクス画面

#### 2-3. 動画回答（VideoAnswer）

- **録画 or アップロードの選択**: `UploadOrRecordModal` で選択
  - `questions.allow_video_uploading_flag` でアップロード可否を制御
- **カメラ録画**:
  - カメラ・マイク設定モーダル（`SettingsModal`）
  - タイマー表示（`Timer`）
  - `questions.max_answer_length` による最大録画時間
  - `questions.one_shot_recording` による一発撮り制御（撮り直し不可）
  - 録画のコツモーダル（`RecordingTipsModal`）
- **ファイルアップロード**: 端末に保存済みの動画をアップロード（`FileUpload`）
- **チャンクアップロード**: 大容量動画を分割してアップロード（`storage_chunked_uploads`、`PUT /storages/file/:uuid`）
- **無音動画検出**: アップロードされた動画が無音の場合に確認モーダル（`SilentVideoConfirmModal`、`storages.silent_video_flag`）
- **アップロード済み動画レビュー**: 録画/アップロードした動画の確認・再録画
- **ハッシュタグ編集**: 動画回答にハッシュタグを付与（`result_hashtags`、`EditHashtagsModal`）
- **アップロードログ**: アップロードの成否を記録（`storage_logs`、`video_keys`）

#### 2-4. テキスト・その他回答

- **テキスト回答**: 自由記述テキスト入力
- **画像回答**: 画像ファイルのアップロード
- **単一選択・複数選択回答**: `answers` テーブルの選択肢から選択
- **日付回答**: 年月日の入力（PC/モバイル対応）
- **日程調整回答**: スケジュール選択
- **履歴書アップロード**: `questions.include_resume_flag` による履歴書添付

#### 2-5. 暗黙的な機能（DBスキーマから読み取れるもの）

- **interview_status管理**: `job_candidates.interview_status` による状態管理（未着手→回答中→完了）
- **current_question_id追跡**: 中断・再開時の位置管理
- **intro_watched管理**: `job_candidates.intro_watched` でイントロ動画の視聴済み管理
- **interview_url_click_count**: 面接URLのクリック回数追跡
- **回答必須制御**: `questions.answer_required_flag` による必須/任意の制御
- **開始・終了動画**: `jobs.start_video_id` / `jobs.end_video_id` で面接フローの開始・終了に動画を表示
- **評価ステータス**: `job_candidates.evaluation_status` による選考状態管理
- **進捗ステータス**: `progress_statuses` テーブルによる企業カスタムの選考段階管理
- **論理削除**: 各テーブルの `deleted_at` カラムによるソフトデリート
- **再応募**: `job_candidates.is_reapplication` フラグ、`job_basic_infos.reapply_waiting_period_days`
- **GPTによる動画要約**: `questions.is_entry_gpt_summary` フラグで要約対象を制御
- **回答編集可否**: `jobs.can_edit_result` / `answers.editable` による回答の編集制御
- **自己回答表示**: `jobs.show_self_answer` による応募者自身の回答表示制御

## メモ
- (既存) 各種端末で、上がってくるのでそれを全てmp4に変換しなければいけない
  - Media Converter：https://ap-northeast-1.console.aws.amazon.com/mediaconvert/home?region=ap-northeast-1#/jobs/summary/1775450627743-urp02u
- db/schemas/active_xxxxxx.schema
  - 動画ファイルアップロードの際に、一時保存的に利用するもの (Next.jpだと不要かも)
- 文字起こしだけはリアルタイムで実行している
  - 動画を上げる → s3に入る → media converterが検知する → mp4に変換される → 文字起こしだけ対応する
- 下記ドキュメント化
  - https://www.notion.so/jsontyper/D_20221214_EF-096d852a32f34882aa4a65ef40a5987d
- 途中離脱
  - 途中離脱等の場合に、current_question_idを都度設定する必要があるのでその点を考慮する
```
create_table "job_candidates", id: :integer, options: "ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 ROW_FORMAT=COMPRESSED", force: :cascade do |t|
  t.integer "current_question_id"
```
- APIは、https://github.com/jsontyper/HARUTAKA_Server/blob/master/app/controllers/api/v1/questions_controller.rb
- 無音動画検出:これはリリースしたが動いていないかも
- アップロードのところが、古い技術なので、その辺りの調査は行った方が良い (通信環境が悪くても対応できる仕組みにした方が良い)
- フロントでキャッシュして、streamingで見なければいけない (動画セミナーに関して瀬戸さんに確認)
- 同時に別の企業を応募した場合に、セッションが混ざってしまう

