# 録画選考 移行対応表

セクションごとに移行元（harutaka）と移行後（ilink）の ER 図を上下に並べる形式。各 ER 図は **`companies` / `Company` を起点** に階層を辿る。

**色分け**:
- 🔵 青: **今回新設するテーブル**（ilink 側で新規追加）
- 🔴 赤: **今回不要なテーブル / カラム**（削除、移行しない）
- ⚪ 色なし: 既存テーブル流用（カラム追加なし）

**5 セクション + 不要セクション**:
- §1 質問系
- §2 マスタ系
- §3 応募者系
- §4 回答系（4a 設問への回答 / 4b 追加情報の回答）
- §5 ストレージ系（5a〜5d の用途別）
- §6 今回不要（テーブル単位 / カラム単位）

---

## §1 質問系

### 移行元（harutaka）

```mermaid
erDiagram
    direction TB

    companies {
        int id PK "企業ID"
        string company_code "企業コード"
        string name "企業名"
        string email "代表メールアドレス"
        string logo_image_file_name "ロゴ画像ファイル名"
        string background_image_file_name "背景画像ファイル名"
    }

    jobs {
        int id PK "募集ID"
        int company_id FK "企業ID"
        int job_basic_info_id FK "募集基本情報ID"
        int start_video_id FK "開始動画ストレージID"
        int end_video_id FK "終了動画ストレージID"
        string entry_code "公募コード"
        datetime open_from "公開開始日時"
        datetime open_to "公開終了日時"
        boolean entry_flag "公募有効フラグ"
        boolean can_edit_result "応募者の回答訂正可否"
        boolean show_self_answer "応募者の自己回答閲覧可否"
        int invitation_template_id "招待メールテンプレID"
        int completion_template_id "完了メールテンプレID"
        int review_template_id "評価テンプレID"
        datetime deleted_at "削除日時"
    }

    job_basic_infos {
        int id PK "募集基本情報ID"
        string name "募集名"
        text description "募集説明"
        string overview "概要文"
        string logo_file_name "ロゴ画像"
        string background_image_file_name "背景画像"
        boolean require_play_intro "開始動画の視聴必須"
        boolean enable_candidate_additional_info "応募者基本情報入力の有効化"
        int reapply_waiting_period_days "再応募待機期間"
        int source_job_template_id "複製元テンプレ募集ID"
        boolean invitation_mail_flag "招待メール送信フラグ"
        boolean thanks_mail_flag "完了メール送信フラグ"
        boolean entry_finder_analytics_flag "動画解析有効化フラグ"
        datetime deleted_at "削除日時"
    }

    questions {
        int id PK "設問ID"
        int job_id FK "募集ID"
        int storage_id FK "設問動画ストレージID"
        text content "設問文"
        int answer_type "回答タイプ"
        int position "並び順"
        int max_answer_length "最大録画時間/最大文字数"
        boolean answer_required_flag "回答必須フラグ"
        boolean one_shot_recording "一発撮り"
        boolean allow_video_uploading_flag "動画アップロード許可"
        boolean accept_hashtag_flag "ハッシュタグ受付"
        boolean include_resume_flag "履歴書添付"
        boolean is_entry_gpt_summary "GPT要約対象"
        string question_uid "設問の自前UID"
        string next_question_uid "次設問の自前UID"
        int schedule_id "日程調整スケジュールID"
        datetime deleted_at "削除日時"
    }

    answers {
        int id PK "選択肢ID"
        int question_id FK "設問ID"
        text content "選択肢の文言"
        int point "得点"
        string next_question_uid "次設問の自前UID（分岐先）"
        boolean editable "編集可能フラグ"
        datetime deleted_at "削除日時"
    }

    job_templates {
        int id PK "募集テンプレID"
        int job_target "新卒/中途/AP/インターン/その他"
        int job_type "募集タイプ"
        int job_id FK "テンプレ実体の募集ID"
    }

    companies ||--o{ jobs : "offers"
    jobs ||--o| job_basic_infos : "has"
    jobs ||--o{ questions : "contains"
    questions ||--o{ answers : "has_choices"
    jobs }o--|| job_templates : "cloned_from"
```

### 移行後（ilink）

```mermaid
erDiagram
    direction TB

    Company {
        string id PK "企業ID"
        string code UK "企業コード"
        string name "企業名"
        string description "企業説明"
        string atsIntegration "ATS連携設定"
    }

    Job {
        string id PK "募集ID"
        string code UK "募集コード"
        string companyId FK "企業ID"
        string companyCode FK "企業コード"
        string title "募集名"
        string description "募集説明"
        boolean isActive "有効フラグ"
        boolean showPeriod "期間表示フラグ"
        int interviewLimit "面接回数制限"
    }

    JobEntryMovieConfig {
        bigint id PK "録画選考設定ID"
        string jobId FK "募集ID"
        string entryCode UK "公募コード"
        datetime openFrom "公開開始日時"
        datetime openTo "公開終了日時"
        boolean isOpen "公募有効フラグ"
        string logoImageUrl "ロゴ画像URL"
        string backgroundImageUrl "背景画像URL"
        bigint introVideoStorageId FK "開始動画ストレージID"
        bigint endingVideoStorageId FK "終了動画ストレージID"
        text introMessage "開始テキストメッセージ"
        text endingMessage "終了テキストメッセージ"
        boolean requirePlayIntro "開始動画の視聴必須"
        boolean enableApplicantInfo "応募者基本情報入力の有効化"
        boolean canEditResult "応募者の回答訂正可否"
        boolean showSelfAnswer "応募者の自己回答閲覧可否"
        int reapplyWaitingPeriodDays "再応募待機期間"
        int jobType "ターゲット種別"
        text adminMemo "管理者メモ"
        datetime deletedAt "削除日時"
    }

    EntryMovieQuestion {
        string id PK "設問ID"
        bigint jobEntryMovieConfigId FK "録画選考設定ID"
        text content "設問文"
        int answerType "回答タイプ"
        int position "並び順"
        int maxAnswerLength "最大録画時間/最大文字数"
        boolean answerRequiredFlag "回答必須フラグ"
        boolean oneShotRecording "一発撮り"
        boolean allowVideoUploadingFlag "動画アップロード許可"
        boolean acceptHashtagFlag "ハッシュタグ受付"
        boolean includeResumeFlag "履歴書添付"
        bigint videoStorageId FK "設問動画ストレージID"
        string questionUid "設問の自前UID"
        string nextQuestionUid "次設問の自前UID"
        datetime deletedAt "削除日時"
    }

    EntryMovieQuestionChoice {
        bigint id PK "選択肢ID"
        string entryMovieQuestionId FK "設問ID"
        text content "選択肢の文言"
        int point "得点"
        string nextQuestionUid "次設問の自前UID（分岐先）"
        int position "並び順"
        datetime deletedAt "削除日時"
    }

    JobTemplate {
        bigint id PK "募集テンプレID"
        int jobTarget "ターゲット種別"
        int jobType "募集タイプ"
        bigint templateJobEntryMovieConfigId FK "テンプレ実体の録画選考設定ID"
    }

    Company ||--o{ Job : "offers"
    Job ||--o| JobEntryMovieConfig : "has_recording_config"
    JobEntryMovieConfig ||--o{ EntryMovieQuestion : "contains"
    EntryMovieQuestion ||--o{ EntryMovieQuestionChoice : "has_choices"
    JobEntryMovieConfig ||--o{ JobTemplate : "available_as_template"

    style JobEntryMovieConfig fill:#dbeafe,stroke:#3b82f6,color:#1e40af
    style EntryMovieQuestion fill:#dbeafe,stroke:#3b82f6,color:#1e40af
    style EntryMovieQuestionChoice fill:#dbeafe,stroke:#3b82f6,color:#1e40af
    style JobTemplate fill:#dbeafe,stroke:#3b82f6,color:#1e40af
```

---

## §2 マスタ系

### 移行元（harutaka）

```mermaid
erDiagram
    direction TB

    companies {
        int id PK "企業ID"
        string company_code "企業コード"
        string name "企業名"
        string email "代表メールアドレス"
        string logo_image_file_name "ロゴ画像ファイル名"
        string background_image_file_name "背景画像ファイル名"
    }

    jobs {
        int id PK "募集ID"
        int company_id FK "企業ID"
        int job_basic_info_id FK "募集基本情報ID"
        int start_video_id FK "開始動画ストレージID"
        int end_video_id FK "終了動画ストレージID"
        string entry_code "公募コード"
        datetime open_from "公開開始日時"
        datetime open_to "公開終了日時"
        boolean entry_flag "公募有効フラグ"
        boolean can_edit_result "応募者の回答訂正可否"
        boolean show_self_answer "応募者の自己回答閲覧可否"
        int invitation_template_id "招待メールテンプレID"
        int completion_template_id "完了メールテンプレID"
        int review_template_id "評価テンプレID"
        datetime deleted_at "削除日時"
    }

    candidate_additional_info_items {
        int id PK "応募者基本情報項目ID"
        int job_id FK "募集ID"
        string name "項目名（氏名カナ/電話番号/性別等）"
        int position "並び順（27項目内）"
        int input_type "入力タイプ（テキスト/テキストエリア/ラジオ）"
        boolean is_enabled "募集側で有効化されているか"
        boolean is_required "応募者にとって必須か"
        text remarks "応募者画面で表示される注釈文"
        boolean is_basic_info "基本情報カテゴリかどうか"
        string basic_info_column_name "対応する応募者カラム名"
        boolean is_fixed "サブ項目フラグ"
        datetime deleted_at "削除日時"
    }

    candidate_additional_select_items {
        int id PK "応募者基本情報の選択肢ID"
        int candidate_additional_info_item_id FK "項目ID"
        string option_content "選択肢の文言（男性/女性/既婚/未婚等）"
        datetime deleted_at "削除日時"
    }

    companies ||--o{ jobs : "offers"
    jobs ||--o{ candidate_additional_info_items : "configures"
    candidate_additional_info_items ||--o{ candidate_additional_select_items : "has_options"
```

### 移行後（ilink）

```mermaid
erDiagram
    direction TB

    UserAdditionalInfoMaster {
        int id PK "項目マスターID"
        string code UK "項目コード（name_kana等）"
        string name "項目名（氏名カナ/電話番号/性別等）"
        int position UK "並び順（1-27、固定）"
        int inputType "入力タイプ（0:テキスト/1:単一選択/2:複数選択）"
        boolean isBasicInfo "応募者本体カラムに書き戻す項目か"
        string basicInfoColumnName "応募者本体カラム名（name_kana等）"
    }

    UserAdditionalInfoChoiceMaster {
        int id PK "選択肢ID"
        int userAdditionalInfoMasterId FK "項目マスターID"
        string optionContent "選択肢の文言（男性/女性等）"
        int position "並び順"
    }

    Company {
        string id PK "企業ID"
        string code UK "企業コード"
        string name "企業名"
        boolean enableCandidateAdditionalInfo "27項目入力機能の有効化フラグ"
        boolean enableCandidateFreeArea "フリーエリア機能の有効化フラグ"
    }

    UserAdditionalInfoCustom {
        bigint id PK "カスタム項目ID"
        string companyId FK "企業ID"
        int position "並び順（101-130、企業内ユニーク）"
        string name "管理者が自由入力するラベル名"
        int inputType "入力タイプ（基本0:テキスト）"
        datetime deletedAt "削除日時"
    }

    Job {
        string id PK "募集ID"
        string code UK "募集コード"
        string companyId FK "企業ID"
        string title "募集名"
    }

    JobApplicantAdditionalInfoConfig {
        bigint id PK "募集別項目設定ID"
        string jobId FK "募集ID"
        int userAdditionalInfoMasterId FK "項目マスターID（固定項目の場合、nullable）"
        bigint userAdditionalInfoCustomId FK "カスタム項目ID（フリーエリアの場合、nullable）"
        boolean isEnabled "募集側で有効化されているか"
        boolean isRequired "必須か"
        text remarks "注釈文"
        datetime deletedAt "削除日時"
    }

    UserAdditionalInfoMaster ||--o{ UserAdditionalInfoChoiceMaster : "has_options"
    Company ||--o{ UserAdditionalInfoCustom : "owns_custom_fields"
    Company ||--o{ Job : "offers"
    Job ||--o{ JobApplicantAdditionalInfoConfig : "has_field_configs"
    UserAdditionalInfoMaster ||--o{ JobApplicantAdditionalInfoConfig : "configured_per_job"
    UserAdditionalInfoCustom ||--o{ JobApplicantAdditionalInfoConfig : "configured_per_job"

    style UserAdditionalInfoMaster fill:#dbeafe,stroke:#3b82f6,color:#1e40af
    style UserAdditionalInfoChoiceMaster fill:#dbeafe,stroke:#3b82f6,color:#1e40af
    style UserAdditionalInfoCustom fill:#dbeafe,stroke:#3b82f6,color:#1e40af
    style JobApplicantAdditionalInfoConfig fill:#dbeafe,stroke:#3b82f6,color:#1e40af
```

**注**: `JobApplicantAdditionalInfoConfig` は固定マスタ・カスタム項目の両方の設定を 1 テーブルに集約し、`userAdditionalInfoMasterId` / `userAdditionalInfoCustomId` のどちらか一方を持つ。

---

## §3 応募者系

### 移行元（harutaka）

```mermaid
erDiagram
    direction TB

    companies {
        int id PK "企業ID"
        string company_code "企業コード"
        string name "企業名"
        string email "代表メールアドレス"
        string logo_image_file_name "ロゴ画像ファイル名"
        string background_image_file_name "背景画像ファイル名"
    }

    jobs {
        int id PK "募集ID"
        int company_id FK "企業ID"
        int job_basic_info_id FK "募集基本情報ID"
        int start_video_id FK "開始動画ストレージID"
        int end_video_id FK "終了動画ストレージID"
        string entry_code "公募コード"
        datetime open_from "公開開始日時"
        datetime open_to "公開終了日時"
        boolean entry_flag "公募有効フラグ"
        boolean can_edit_result "応募者の回答訂正可否"
        boolean show_self_answer "応募者の自己回答閲覧可否"
        int invitation_template_id "招待メールテンプレID"
        int completion_template_id "完了メールテンプレID"
        int review_template_id "評価テンプレID"
        datetime deleted_at "削除日時"
    }

    progress_statuses {
        int id PK "選考進捗ステータスID"
        int company_id FK "企業ID"
        string name "ステータス名（企業ごと自由定義）"
        datetime deleted_at "削除日時"
    }

    job_candidates {
        int id PK "応募者ID"
        int candidate_id "candidatesテーブル参照"
        int job_id FK "募集ID"
        int progress_status_id FK "選考進捗ステータスID"
        int current_question_id "現在表示中の設問ID"
        int interview_status "面接ステータス"
        int evaluation_status "評価ステータス"
        string invitation_code "個別招待コード"
        boolean intro_watched "開始動画視聴済み"
        int interview_url_click_count "招待URLクリック回数"
        datetime interview_completed_at "回答完了日時"
        boolean created_with_login_url "ログインURL経由作成"
        boolean created_in_entry "公募経由作成"
        boolean is_reapplication "再応募フラグ"
        int original_job_candidate_id "再応募元応募者ID"
        string language "言語"
        string name "氏名"
        string name_kana "氏名カナ"
        string phone_number "電話番号"
        date birth_day "生年月日"
        string university "大学名"
        string major "学部・専攻"
        string department "学科"
        int gender "性別"
        text self_introduction "自己PR"
        text working_history "職務経歴"
        string ats_candidate_id "ATS候補者ID"
        string applicant_id_on_ats "ATS側応募者ID"
        text note "管理者メモ"
        int total_point "ライブ評価合計点"
        float average_review_point "ライブ評価平均"
        datetime invitation_code_sent_at "招待メール送信日時"
        boolean is_uncountable "契約集計対象外"
        boolean is_only_web_interview "Web面談専用"
        string zoom_meeting_uid "Zoom面談UID"
        text shared_items_memo "共有メモ（ライブ用）"
        string client_entry_id "ATS応募経路ID"
        text client_entry_route "ATS応募経路"
        datetime open_video_entered_at "動画ページ入室日時"
        datetime deleted_at "削除日時"
    }

    companies ||--o{ jobs : "offers"
    companies ||--o{ progress_statuses : "defines"
    jobs ||--o{ job_candidates : "has_applicants"
    progress_statuses ||--o{ job_candidates : "tracks"
```

### 移行後（ilink）

```mermaid
erDiagram
    direction TB

    Company {
        string id PK "企業ID"
        string code UK "企業コード"
        string name "企業名"
        string description "企業説明"
        string atsIntegration "ATS連携設定"
    }

    Job {
        string id PK "募集ID"
        string code UK "募集コード"
        string companyId FK "企業ID"
        string companyCode FK "企業コード"
        string title "募集名"
        string description "募集説明"
        boolean isActive "有効フラグ"
        boolean showPeriod "期間表示フラグ"
        int interviewLimit "面接回数制限"
    }

    JobApplicant {
        bigint id PK "応募者情報ID"
        string userId FK "ユーザーID"
        string jobId FK "募集ID"
        string applicantId "応募者ID（ATS連携）"
        boolean isLoginless "ログインレスフラグ"
        datetime deletedAt "削除日時"
    }

    UserEntryMovieSession {
        bigint id PK "録画選考セッションID"
        bigint jobApplicantId FK "応募者情報ID"
        string invitationCode UK "個別招待コード"
        int interviewStatus "面接ステータス"
        string currentEntryMovieQuestionId FK "現在表示中の設問ID"
        boolean introWatched "開始動画視聴済み"
        int interviewUrlClickCount "招待URLクリック回数"
        datetime interviewCompletedAt "回答完了日時"
        boolean isReapplication "再応募フラグ"
        bigint originalJobApplicantId "再応募元応募者ID"
        string language "言語"
        boolean createdWithLoginUrl "招待URL経由作成"
        boolean createdInEntry "公募経由作成"
        datetime deletedAt "削除日時"
    }

    Company ||--o{ Job : "offers"
    Job ||--o{ JobApplicant : "has_applicants"
    JobApplicant ||--o| UserEntryMovieSession : "recording_session"

    style UserEntryMovieSession fill:#dbeafe,stroke:#3b82f6,color:#1e40af
```

**注**: harutaka の `job_candidates` の氏名 / 電話番号 / 生年月日 / 大学名等の基本情報カラムは §4b の `UserEntryMovieAdditionalAnswer` に分離。評価系（`total_point` / `average_review_point` / `evaluation_status`）はライブ専用なので移行不要（§6-B 参照）。

---

## §4 回答系

回答系は内部的に **「設問への回答」** と **「追加情報の回答」** の 2 つの独立した機能で、利用するテーブル群も別系統。ER 図も分けて記載する。

### §4a 設問への回答

#### 移行元（harutaka）

```mermaid
erDiagram
    direction TB

    companies {
        int id PK "企業ID"
        string company_code "企業コード"
        string name "企業名"
        string email "代表メールアドレス"
        string logo_image_file_name "ロゴ画像ファイル名"
        string background_image_file_name "背景画像ファイル名"
    }

    jobs {
        int id PK "募集ID"
        int company_id FK "企業ID"
        int job_basic_info_id FK "募集基本情報ID"
        int start_video_id FK "開始動画ストレージID"
        int end_video_id FK "終了動画ストレージID"
        string entry_code "公募コード"
        datetime open_from "公開開始日時"
        datetime open_to "公開終了日時"
        boolean entry_flag "公募有効フラグ"
        boolean can_edit_result "応募者の回答訂正可否"
        boolean show_self_answer "応募者の自己回答閲覧可否"
        int invitation_template_id "招待メールテンプレID"
        int completion_template_id "完了メールテンプレID"
        int review_template_id "評価テンプレID"
        datetime deleted_at "削除日時"
    }

    questions {
        int id PK "設問ID"
        int job_id FK "募集ID"
        int storage_id FK "設問動画ストレージID"
        text content "設問文"
        int answer_type "回答タイプ"
        int position "並び順"
        int max_answer_length "最大録画時間/最大文字数"
        boolean answer_required_flag "回答必須フラグ"
        boolean one_shot_recording "一発撮り"
        boolean allow_video_uploading_flag "動画アップロード許可"
        boolean accept_hashtag_flag "ハッシュタグ受付"
        boolean include_resume_flag "履歴書添付"
        string question_uid "設問の自前UID"
        string next_question_uid "次設問の自前UID"
        datetime deleted_at "削除日時"
    }

    answers {
        int id PK "選択肢ID"
        int question_id FK "設問ID"
        text content "選択肢の文言"
        int point "得点"
        string next_question_uid "次設問の自前UID（分岐先）"
        datetime deleted_at "削除日時"
    }

    job_candidates {
        int id PK "応募者ID"
        int candidate_id "candidatesテーブル参照"
        int job_id FK "募集ID"
        int interview_status "面接ステータス"
        int current_question_id "現在表示中の設問ID"
        string invitation_code "個別招待コード"
        boolean intro_watched "開始動画視聴済み"
        datetime interview_completed_at "回答完了日時"
        boolean is_reapplication "再応募フラグ"
        string language "言語"
        datetime deleted_at "削除日時"
    }

    results {
        int id PK "回答ID"
        int job_candidate_id FK "応募者ID"
        int question_id FK "設問ID"
        int answer_id FK "選択肢ID（選択時のみ）"
        int storage_id FK "回答動画ストレージID（動画時のみ）"
        text content "回答内容（テキスト/日付など）"
        datetime deleted_at "削除日時"
    }

    result_hashtags {
        int id PK "ハッシュタグID"
        int result_id FK "回答ID"
        int job_candidate_id FK "応募者ID（補助）"
        int job_id FK "募集ID（補助）"
        int company_id FK "企業ID（補助）"
        text hashtags "ハッシュタグ文字列（カンマ区切り）"
    }

    storages {
        int id PK "ストレージID"
        int storable_id "親レコードID（ポリモーフィック）"
        string storable_type "親レコード種別（Question/Result）"
        int company_id "企業ID（補助）"
        string media_file_name "ファイル名"
        string media_content_type "MIMEタイプ"
        int media_file_size "ファイルサイズ"
        int video_length "動画長さ（秒）"
        string transcoder_status "トランスコードステータス"
        boolean silent_video_flag "無音動画検出フラグ"
        text thumbnail_url "サムネイルURL"
    }

    companies ||--o{ jobs : "offers"
    jobs ||--o{ questions : "contains"
    questions ||--o{ answers : "has_choices"
    jobs ||--o{ job_candidates : "has_applicants"
    job_candidates ||--o{ results : "answers"
    questions ||--o{ results : "answered_by"
    answers ||--o{ results : "selected_in"
    results ||--o{ result_hashtags : "tagged_with"
    questions ||--o| storages : "question_video"
    results ||--o| storages : "answer_video"
```

#### 移行後（ilink）

```mermaid
erDiagram
    direction TB

    Company {
        string id PK "企業ID"
        string code UK "企業コード"
        string name "企業名"
        string description "企業説明"
        string atsIntegration "ATS連携設定"
    }

    Job {
        string id PK "募集ID"
        string code UK "募集コード"
        string companyId FK "企業ID"
        string companyCode FK "企業コード"
        string title "募集名"
        string description "募集説明"
        boolean isActive "有効フラグ"
        boolean showPeriod "期間表示フラグ"
        int interviewLimit "面接回数制限"
    }

    JobEntryMovieConfig {
        bigint id PK "録画選考設定ID"
        string jobId FK "募集ID"
        string entryCode UK "公募コード"
        datetime openFrom "公開開始日時"
        datetime openTo "公開終了日時"
        boolean isOpen "公募有効フラグ"
        bigint introVideoStorageId FK "開始動画ストレージID"
        bigint endingVideoStorageId FK "終了動画ストレージID"
        boolean requirePlayIntro "開始動画の視聴必須"
        boolean enableApplicantInfo "応募者基本情報入力の有効化"
        boolean canEditResult "応募者の回答訂正可否"
        boolean showSelfAnswer "応募者の自己回答閲覧可否"
        datetime deletedAt "削除日時"
    }

    EntryMovieQuestion {
        string id PK "設問ID"
        bigint jobEntryMovieConfigId FK "録画選考設定ID"
        text content "設問文"
        int answerType "回答タイプ"
        int position "並び順"
        int maxAnswerLength "最大録画時間/最大文字数"
        boolean answerRequiredFlag "回答必須フラグ"
        boolean oneShotRecording "一発撮り"
        boolean allowVideoUploadingFlag "動画アップロード許可"
        boolean acceptHashtagFlag "ハッシュタグ受付"
        boolean includeResumeFlag "履歴書添付"
        bigint videoStorageId FK "設問動画ストレージID"
        string questionUid "設問の自前UID"
        string nextQuestionUid "次設問の自前UID"
        datetime deletedAt "削除日時"
    }

    EntryMovieQuestionChoice {
        bigint id PK "選択肢ID"
        string entryMovieQuestionId FK "設問ID"
        text content "選択肢の文言"
        int point "得点"
        string nextQuestionUid "次設問の自前UID（分岐先）"
        int position "並び順"
        datetime deletedAt "削除日時"
    }

    JobApplicant {
        bigint id PK "応募者情報ID"
        string userId FK "ユーザーID"
        string jobId FK "募集ID"
        string applicantId "応募者ID（ATS連携）"
        boolean isLoginless "ログインレスフラグ"
        datetime deletedAt "削除日時"
    }

    UserEntryMovieAnswer {
        string id PK "回答ID"
        string userId FK "ユーザーID"
        string jobId FK "募集ID"
        string entryMovieQuestionId FK "設問ID"
        bigint entryMovieQuestionChoiceId FK "選んだ選択肢ID（選択タイプ用）"
        text textContent "テキスト回答（テキスト/日付タイプ用）"
        bigint videoStorageId FK "動画ストレージID（動画タイプ用）"
        json hashtags "ハッシュタグ配列"
        datetime submittedAt "提出日時"
        datetime deletedAt "削除日時"
    }

    EntryMovieStorage {
        bigint id PK "ストレージID"
        string ownerType "親レコード種別（Question/Answer等）"
        string ownerId "親レコードID"
        string companyId "企業ID（補助）"
        string mediaFileName "ファイル名"
        string mediaContentType "MIMEタイプ"
        bigint mediaFileSize "ファイルサイズ"
        int videoLength "動画長さ（秒）"
        string transcoderStatus "トランスコードステータス"
        boolean silentVideoFlag "無音動画検出フラグ"
        text thumbnailUrl "サムネイルURL"
        string gcsBucketName "GCSバケット名"
        string gcsObjectPath "GCSオブジェクトパス"
        datetime deletedAt "削除日時"
    }

    Company ||--o{ Job : "offers"
    Job ||--o| JobEntryMovieConfig : "has_recording_config"
    JobEntryMovieConfig ||--o{ EntryMovieQuestion : "contains"
    EntryMovieQuestion ||--o{ EntryMovieQuestionChoice : "has_choices"
    Job ||--o{ JobApplicant : "has_applicants"
    JobApplicant ||--o{ UserEntryMovieAnswer : "answers"
    EntryMovieQuestion ||--o{ UserEntryMovieAnswer : "answered_by"
    EntryMovieQuestionChoice ||--o| UserEntryMovieAnswer : "selected_in"
    EntryMovieQuestion ||--o| EntryMovieStorage : "question_video"
    UserEntryMovieAnswer ||--o| EntryMovieStorage : "answer_video"

    style JobEntryMovieConfig fill:#dbeafe,stroke:#3b82f6,color:#1e40af
    style EntryMovieQuestion fill:#dbeafe,stroke:#3b82f6,color:#1e40af
    style EntryMovieQuestionChoice fill:#dbeafe,stroke:#3b82f6,color:#1e40af
    style UserEntryMovieAnswer fill:#dbeafe,stroke:#3b82f6,color:#1e40af
    style EntryMovieStorage fill:#dbeafe,stroke:#3b82f6,color:#1e40af
```

**注**: ハッシュタグは独立テーブル化せず `UserEntryMovieAnswer.hashtags`（JSON カラム）に統合。

---

### §4b 追加情報の回答

#### 移行元（harutaka）

```mermaid
erDiagram
    direction TB

    companies {
        int id PK "企業ID"
        string company_code "企業コード"
        string name "企業名"
        string email "代表メールアドレス"
        string logo_image_file_name "ロゴ画像ファイル名"
        string background_image_file_name "背景画像ファイル名"
    }

    jobs {
        int id PK "募集ID"
        int company_id FK "企業ID"
        int job_basic_info_id FK "募集基本情報ID"
        string entry_code "公募コード"
        datetime open_from "公開開始日時"
        datetime open_to "公開終了日時"
        boolean entry_flag "公募有効フラグ"
        datetime deleted_at "削除日時"
    }

    candidate_additional_info_items {
        int id PK "応募者基本情報項目ID"
        int job_id FK "募集ID"
        string name "項目名"
        int position "並び順（27項目内）"
        int input_type "入力タイプ"
        boolean is_enabled "募集側で有効化されているか"
        boolean is_required "必須か"
        text remarks "注釈文"
        boolean is_basic_info "基本情報カテゴリかどうか"
        string basic_info_column_name "対応する応募者カラム名"
        boolean is_fixed "サブ項目フラグ"
        datetime deleted_at "削除日時"
    }

    candidate_additional_select_items {
        int id PK "応募者基本情報の選択肢ID"
        int candidate_additional_info_item_id FK "項目ID"
        string option_content "選択肢の文言"
        datetime deleted_at "削除日時"
    }

    job_candidates {
        int id PK "応募者ID"
        int candidate_id "candidatesテーブル参照"
        int job_id FK "募集ID"
        int interview_status "面接ステータス"
        string invitation_code "個別招待コード"
        datetime interview_completed_at "回答完了日時"
        datetime deleted_at "削除日時"
    }

    candidate_additional_info_contents {
        int id PK "応募者基本情報回答ID"
        int candidate_additional_info_item_id FK "項目ID"
        int job_candidate_id FK "応募者ID"
        text contents "テキスト系項目の回答内容"
        datetime deleted_at "削除日時"
    }

    candidate_additional_select_contents {
        int id PK "選択式応募者基本情報回答ID"
        int candidate_additional_info_content_id FK "応募者基本情報回答ID"
        int candidate_additional_select_item_id FK "選択肢ID"
        datetime deleted_at "削除日時"
    }

    companies ||--o{ jobs : "offers"
    jobs ||--o{ candidate_additional_info_items : "configures"
    candidate_additional_info_items ||--o{ candidate_additional_select_items : "has_options"
    jobs ||--o{ job_candidates : "has_applicants"
    job_candidates ||--o{ candidate_additional_info_contents : "fills_in"
    candidate_additional_info_items ||--o{ candidate_additional_info_contents : "answered_in"
    candidate_additional_info_contents ||--o{ candidate_additional_select_contents : "has_selections"
    candidate_additional_select_items ||--o{ candidate_additional_select_contents : "selected_in"
```

#### 移行後（ilink）

```mermaid
erDiagram
    direction TB

    Company {
        string id PK "企業ID"
        string code UK "企業コード"
        string name "企業名"
        string description "企業説明"
        string atsIntegration "ATS連携設定"
    }

    Job {
        string id PK "募集ID"
        string code UK "募集コード"
        string companyId FK "企業ID"
        string companyCode FK "企業コード"
        string title "募集名"
        string description "募集説明"
        boolean isActive "有効フラグ"
        boolean showPeriod "期間表示フラグ"
        int interviewLimit "面接回数制限"
    }

    UserAdditionalInfoMaster {
        int id PK "項目マスターID"
        string code UK "項目コード"
        string name "項目名"
        int position UK "並び順（1-27、固定）"
        int inputType "入力タイプ"
        boolean isBasicInfo "応募者本体カラムに書き戻す項目か"
        string basicInfoColumnName "応募者本体カラム名"
    }

    UserAdditionalInfoChoiceMaster {
        int id PK "選択肢ID"
        int userAdditionalInfoMasterId FK "項目マスターID"
        string optionContent "選択肢の文言"
        int position "並び順"
    }

    UserAdditionalInfoCustom {
        bigint id PK "カスタム項目ID"
        string companyId FK "企業ID"
        int position "並び順"
        string name "管理者が自由入力するラベル名"
        int inputType "入力タイプ"
    }

    JobApplicant {
        bigint id PK "応募者情報ID"
        string userId FK "ユーザーID"
        string jobId FK "募集ID"
        string applicantId "応募者ID（ATS連携）"
        boolean isLoginless "ログインレスフラグ"
        datetime deletedAt "削除日時"
    }

    UserEntryMovieSession {
        bigint id PK "録画選考セッションID"
        bigint jobApplicantId FK "応募者情報ID"
        string invitationCode UK "個別招待コード"
        int interviewStatus "面接ステータス"
        datetime interviewCompletedAt "回答完了日時"
        datetime deletedAt "削除日時"
    }

    UserEntryMovieAdditionalAnswer {
        bigint id PK "追加情報回答ID"
        bigint userEntryMovieSessionId FK "録画選考セッションID"
        int userAdditionalInfoMasterId FK "項目マスターID（固定項目への回答、nullable）"
        bigint userAdditionalInfoCustomId FK "カスタム項目ID（カスタム項目への回答、nullable）"
        text textValue "テキスト系の入力値"
        int userAdditionalInfoChoiceMasterId FK "選んだ選択肢ID（固定マスタのラジオ系のみ）"
        datetime deletedAt "削除日時"
    }

    Company ||--o{ Job : "offers"
    Company ||--o{ UserAdditionalInfoCustom : "owns_custom_fields"
    UserAdditionalInfoMaster ||--o{ UserAdditionalInfoChoiceMaster : "has_options"
    Job ||--o{ JobApplicant : "has_applicants"
    JobApplicant ||--o| UserEntryMovieSession : "recording_session"
    UserEntryMovieSession ||--o{ UserEntryMovieAdditionalAnswer : "fills_in"
    UserAdditionalInfoMaster ||--o{ UserEntryMovieAdditionalAnswer : "answered_in"
    UserAdditionalInfoChoiceMaster ||--o{ UserEntryMovieAdditionalAnswer : "selected_in"
    UserAdditionalInfoCustom ||--o{ UserEntryMovieAdditionalAnswer : "answered_in"

    style UserAdditionalInfoMaster fill:#dbeafe,stroke:#3b82f6,color:#1e40af
    style UserAdditionalInfoChoiceMaster fill:#dbeafe,stroke:#3b82f6,color:#1e40af
    style UserAdditionalInfoCustom fill:#dbeafe,stroke:#3b82f6,color:#1e40af
    style UserEntryMovieSession fill:#dbeafe,stroke:#3b82f6,color:#1e40af
    style UserEntryMovieAdditionalAnswer fill:#dbeafe,stroke:#3b82f6,color:#1e40af
```

**注**:

- 追加情報の回答は **1 テーブル（`UserEntryMovieAdditionalAnswer`）に集約**。固定マスタ由来の項目への回答は `userAdditionalInfoMasterId` に値を入れ、カスタム項目への回答は `userAdditionalInfoCustomId` に値を入れる（どちらか必須、両方 null は不可とアプリ側で担保）。
- テキスト系の回答は `textValue` に、固定マスタのラジオ系は `userAdditionalInfoChoiceMasterId` に格納（どちらか一方）。カスタム項目は text のみで選択肢を持たない前提。
- 募集ごとの項目設定（`JobApplicantAdditionalInfoConfig`）は §2 で定義済みのため省略。

---

## §5 ストレージ系

ストレージは用途別に **4 パターン** 存在する。harutaka では `storages.storable_type` でポリモーフィックに親レコードを識別している。ilink でも 1 テーブル方針なので、`EntryMovieStorage.ownerType` で同様に識別する。

- §5a 設問動画（Question 用）
- §5b 募集の開始 / 終了動画（Job 用）
- §5c 応募者の動画回答 / 履歴書（Result 用）
- §5d 動画ライブラリ（Company 所有のテンプレ動画、Company 用）

### §5a 設問動画

管理者が募集編集画面で設問ごとに紐付ける動画。

#### 移行元（harutaka）

```mermaid
erDiagram
    direction TB

    companies {
        int id PK "企業ID"
        string company_code "企業コード"
        string name "企業名"
        string email "代表メールアドレス"
        string logo_image_file_name "ロゴ画像ファイル名"
        string background_image_file_name "背景画像ファイル名"
    }

    jobs {
        int id PK "募集ID"
        int company_id FK "企業ID"
        int job_basic_info_id FK "募集基本情報ID"
        int start_video_id FK "開始動画ストレージID"
        int end_video_id FK "終了動画ストレージID"
        string entry_code "公募コード"
        datetime deleted_at "削除日時"
    }

    questions {
        int id PK "設問ID"
        int job_id FK "募集ID"
        int storage_id FK "設問動画ストレージID"
        text content "設問文"
        int answer_type "回答タイプ"
        int position "並び順"
        datetime deleted_at "削除日時"
    }

    storages {
        int id PK "ストレージID"
        int storable_id "親レコードID（Question.id）"
        string storable_type "親レコード種別（Question）"
        int company_id "企業ID（補助）"
        string media_file_name "ファイル名"
        string media_content_type "MIMEタイプ"
        int media_file_size "ファイルサイズ"
        int video_length "動画長さ（秒）"
        string transcoder_status "トランスコードステータス"
        string aws_mc_job_id "MediaConvertジョブID"
        boolean silent_video_flag "無音動画検出フラグ"
        text thumbnail_url "サムネイルURL"
        text memo "ライブラリ説明文"
    }

    companies ||--o{ jobs : "offers"
    jobs ||--o{ questions : "contains"
    questions ||--o| storages : "video (storable_type=Question)"
```

#### 移行後（ilink）

```mermaid
erDiagram
    direction TB

    Company {
        string id PK "企業ID"
        string code UK "企業コード"
        string name "企業名"
        string description "企業説明"
        string atsIntegration "ATS連携設定"
    }

    Job {
        string id PK "募集ID"
        string code UK "募集コード"
        string companyId FK "企業ID"
        string companyCode FK "企業コード"
        string title "募集名"
        string description "募集説明"
        boolean isActive "有効フラグ"
        boolean showPeriod "期間表示フラグ"
        int interviewLimit "面接回数制限"
    }

    JobEntryMovieConfig {
        bigint id PK "録画選考設定ID"
        string jobId FK "募集ID"
        string entryCode UK "公募コード"
        datetime openFrom "公開開始日時"
        datetime openTo "公開終了日時"
        boolean isOpen "公募有効フラグ"
        bigint introVideoStorageId FK "開始動画ストレージID"
        bigint endingVideoStorageId FK "終了動画ストレージID"
        datetime deletedAt "削除日時"
    }

    EntryMovieQuestion {
        string id PK "設問ID"
        bigint jobEntryMovieConfigId FK "録画選考設定ID"
        text content "設問文"
        int answerType "回答タイプ"
        int position "並び順"
        bigint videoStorageId FK "設問動画ストレージID"
        datetime deletedAt "削除日時"
    }

    EntryMovieStorage {
        bigint id PK "ストレージID"
        string ownerType "親レコード種別（EntryMovieQuestion）"
        string ownerId "親レコードID"
        string companyId "企業ID（補助）"
        string mediaFileName "ファイル名"
        string mediaContentType "MIMEタイプ"
        bigint mediaFileSize "ファイルサイズ"
        int videoLength "動画長さ（秒）"
        string transcoderStatus "トランスコードステータス"
        boolean silentVideoFlag "無音動画検出フラグ"
        text thumbnailUrl "サムネイルURL"
        text memo "ライブラリ説明文"
        string gcsBucketName "GCSバケット名"
        string gcsObjectPath "GCSオブジェクトパス"
        datetime deletedAt "削除日時"
    }

    Company ||--o{ Job : "offers"
    Job ||--o| JobEntryMovieConfig : "has_recording_config"
    JobEntryMovieConfig ||--o{ EntryMovieQuestion : "contains"
    EntryMovieQuestion ||--o| EntryMovieStorage : "question_video"

    style JobEntryMovieConfig fill:#dbeafe,stroke:#3b82f6,color:#1e40af
    style EntryMovieQuestion fill:#dbeafe,stroke:#3b82f6,color:#1e40af
    style EntryMovieStorage fill:#dbeafe,stroke:#3b82f6,color:#1e40af
```

---

### §5b 募集の開始 / 終了動画

管理者が募集編集画面の「開始メッセージ / 終了メッセージ」で募集に紐付ける動画。

#### 移行元（harutaka）

```mermaid
erDiagram
    direction TB

    companies {
        int id PK "企業ID"
        string company_code "企業コード"
        string name "企業名"
        string email "代表メールアドレス"
        string logo_image_file_name "ロゴ画像ファイル名"
        string background_image_file_name "背景画像ファイル名"
    }

    jobs {
        int id PK "募集ID"
        int company_id FK "企業ID"
        int job_basic_info_id FK "募集基本情報ID"
        int start_video_id FK "開始動画ストレージID"
        int end_video_id FK "終了動画ストレージID"
        string entry_code "公募コード"
        datetime open_from "公開開始日時"
        datetime open_to "公開終了日時"
        boolean entry_flag "公募有効フラグ"
        datetime deleted_at "削除日時"
    }

    storages {
        int id PK "ストレージID"
        int storable_id "親レコードID（Job.id）"
        string storable_type "親レコード種別（Job）"
        int company_id "企業ID（補助）"
        string media_file_name "ファイル名"
        string media_content_type "MIMEタイプ"
        int media_file_size "ファイルサイズ"
        int video_length "動画長さ（秒）"
        string transcoder_status "トランスコードステータス"
        boolean silent_video_flag "無音動画検出フラグ"
        text thumbnail_url "サムネイルURL"
        text memo "ライブラリ説明文"
    }

    companies ||--o{ jobs : "offers"
    jobs ||--o| storages : "start_video (start_video_id)"
    jobs ||--o| storages : "end_video (end_video_id)"
```

#### 移行後（ilink）

```mermaid
erDiagram
    direction TB

    Company {
        string id PK "企業ID"
        string code UK "企業コード"
        string name "企業名"
        string description "企業説明"
        string atsIntegration "ATS連携設定"
    }

    Job {
        string id PK "募集ID"
        string code UK "募集コード"
        string companyId FK "企業ID"
        string companyCode FK "企業コード"
        string title "募集名"
        string description "募集説明"
        boolean isActive "有効フラグ"
        boolean showPeriod "期間表示フラグ"
        int interviewLimit "面接回数制限"
    }

    JobEntryMovieConfig {
        bigint id PK "録画選考設定ID"
        string jobId FK "募集ID"
        string entryCode UK "公募コード"
        datetime openFrom "公開開始日時"
        datetime openTo "公開終了日時"
        boolean isOpen "公募有効フラグ"
        bigint introVideoStorageId FK "開始動画ストレージID"
        bigint endingVideoStorageId FK "終了動画ストレージID"
        boolean requirePlayIntro "開始動画の視聴必須"
        datetime deletedAt "削除日時"
    }

    EntryMovieStorage {
        bigint id PK "ストレージID"
        string ownerType "親レコード種別（JobEntryMovieConfig）"
        string ownerId "親レコードID"
        string companyId "企業ID（補助）"
        string mediaFileName "ファイル名"
        string mediaContentType "MIMEタイプ"
        bigint mediaFileSize "ファイルサイズ"
        int videoLength "動画長さ（秒）"
        string transcoderStatus "トランスコードステータス"
        boolean silentVideoFlag "無音動画検出フラグ"
        text thumbnailUrl "サムネイルURL"
        text memo "ライブラリ説明文"
        datetime deletedAt "削除日時"
    }

    Company ||--o{ Job : "offers"
    Job ||--o| JobEntryMovieConfig : "has_recording_config"
    JobEntryMovieConfig ||--o| EntryMovieStorage : "intro_video"
    JobEntryMovieConfig ||--o| EntryMovieStorage : "ending_video"

    style JobEntryMovieConfig fill:#dbeafe,stroke:#3b82f6,color:#1e40af
    style EntryMovieStorage fill:#dbeafe,stroke:#3b82f6,color:#1e40af
```

---

### §5c 応募者の動画回答 / 履歴書

応募者が録画選考フローで録画またはアップロードした動画 / 履歴書ファイル。

#### 移行元（harutaka）

```mermaid
erDiagram
    direction TB

    companies {
        int id PK "企業ID"
        string company_code "企業コード"
        string name "企業名"
        string email "代表メールアドレス"
        string logo_image_file_name "ロゴ画像ファイル名"
        string background_image_file_name "背景画像ファイル名"
    }

    jobs {
        int id PK "募集ID"
        int company_id FK "企業ID"
        int job_basic_info_id FK "募集基本情報ID"
        string entry_code "公募コード"
        datetime open_from "公開開始日時"
        datetime open_to "公開終了日時"
        datetime deleted_at "削除日時"
    }

    job_candidates {
        int id PK "応募者ID"
        int candidate_id "candidatesテーブル参照"
        int job_id FK "募集ID"
        int interview_status "面接ステータス"
        string invitation_code "個別招待コード"
        datetime interview_completed_at "回答完了日時"
        datetime deleted_at "削除日時"
    }

    results {
        int id PK "回答ID"
        int job_candidate_id FK "応募者ID"
        int question_id FK "設問ID"
        int answer_id FK "選択肢ID"
        int storage_id FK "回答動画ストレージID"
        text content "回答内容（テキスト系）"
        datetime deleted_at "削除日時"
    }

    storages {
        int id PK "ストレージID"
        int storable_id "親レコードID（Result.id）"
        string storable_type "親レコード種別（Result）"
        int company_id "企業ID（補助）"
        string media_file_name "ファイル名"
        string media_content_type "MIMEタイプ"
        int media_file_size "ファイルサイズ"
        int video_length "動画長さ（秒）"
        string transcoder_status "トランスコードステータス"
        boolean silent_video_flag "無音動画検出フラグ"
        text thumbnail_url "サムネイルURL"
    }

    companies ||--o{ jobs : "offers"
    jobs ||--o{ job_candidates : "has_applicants"
    job_candidates ||--o{ results : "answers"
    results ||--o| storages : "answer_video (storable_type=Result)"
```

#### 移行後（ilink）

```mermaid
erDiagram
    direction TB

    Company {
        string id PK "企業ID"
        string code UK "企業コード"
        string name "企業名"
        string description "企業説明"
        string atsIntegration "ATS連携設定"
    }

    Job {
        string id PK "募集ID"
        string code UK "募集コード"
        string companyId FK "企業ID"
        string companyCode FK "企業コード"
        string title "募集名"
        string description "募集説明"
        boolean isActive "有効フラグ"
        boolean showPeriod "期間表示フラグ"
        int interviewLimit "面接回数制限"
    }

    JobApplicant {
        bigint id PK "応募者情報ID"
        string userId FK "ユーザーID"
        string jobId FK "募集ID"
        string applicantId "応募者ID（ATS連携）"
        boolean isLoginless "ログインレスフラグ"
        datetime deletedAt "削除日時"
    }

    UserEntryMovieAnswer {
        string id PK "回答ID"
        string userId FK "ユーザーID"
        string jobId FK "募集ID"
        string entryMovieQuestionId FK "設問ID"
        bigint entryMovieQuestionChoiceId FK "選んだ選択肢ID"
        text textContent "テキスト回答"
        bigint videoStorageId FK "動画ストレージID"
        json hashtags "ハッシュタグ配列"
        datetime submittedAt "提出日時"
        datetime deletedAt "削除日時"
    }

    EntryMovieStorage {
        bigint id PK "ストレージID"
        string ownerType "親レコード種別（UserEntryMovieAnswer）"
        string ownerId "親レコードID"
        string companyId "企業ID（補助）"
        string mediaFileName "ファイル名"
        string mediaContentType "MIMEタイプ"
        bigint mediaFileSize "ファイルサイズ"
        int videoLength "動画長さ（秒）"
        string transcoderStatus "トランスコードステータス"
        boolean silentVideoFlag "無音動画検出フラグ"
        text thumbnailUrl "サムネイルURL"
        datetime deletedAt "削除日時"
    }

    Company ||--o{ Job : "offers"
    Job ||--o{ JobApplicant : "has_applicants"
    JobApplicant ||--o{ UserEntryMovieAnswer : "answers"
    UserEntryMovieAnswer ||--o| EntryMovieStorage : "answer_video"

    style UserEntryMovieAnswer fill:#dbeafe,stroke:#3b82f6,color:#1e40af
    style EntryMovieStorage fill:#dbeafe,stroke:#3b82f6,color:#1e40af
```

---

### §5d 動画ライブラリ（企業所有のテンプレ動画）

管理者が動画ライブラリ画面からアップロードし、設問動画 / 開始動画 / 終了動画で **使い回し可能** な動画。`storable_type = Company` で企業所有としてプールされる。

#### 移行元（harutaka）

```mermaid
erDiagram
    direction TB

    companies {
        int id PK "企業ID"
        string company_code "企業コード"
        string name "企業名"
        string email "代表メールアドレス"
        string logo_image_file_name "ロゴ画像ファイル名"
        string background_image_file_name "背景画像ファイル名"
    }

    storages {
        int id PK "ストレージID"
        int storable_id "親レコードID（Company.id）"
        string storable_type "親レコード種別（Company）"
        int company_id "企業ID（補助）"
        string media_file_name "ファイル名"
        string media_content_type "MIMEタイプ"
        int media_file_size "ファイルサイズ"
        int video_length "動画長さ（秒）"
        string transcoder_status "トランスコードステータス"
        boolean silent_video_flag "無音動画検出フラグ"
        text thumbnail_url "サムネイルURL"
        text memo "ライブラリ説明文（管理者が編集）"
    }

    companies ||--o{ storages : "library (storable_type=Company)"
```

**メモ**: ライブラリ動画は、設問 / 開始 / 終了動画として紐付けるときに参照される。紐付けると `storable_type` が `Question` / `Job` に切り替わる仕様か、それとも `Company` のままで参照 ID だけで紐付くかは要確認。

#### 移行後（ilink）

```mermaid
erDiagram
    direction TB

    Company {
        string id PK "企業ID"
        string code UK "企業コード"
        string name "企業名"
        string description "企業説明"
        string atsIntegration "ATS連携設定"
    }

    EntryMovieStorage {
        bigint id PK "ストレージID"
        string ownerType "親レコード種別（Company）"
        string ownerId "親レコードID（Company.id）"
        string companyId "企業ID（補助）"
        string mediaFileName "ファイル名"
        string mediaContentType "MIMEタイプ"
        bigint mediaFileSize "ファイルサイズ"
        int videoLength "動画長さ（秒）"
        string transcoderStatus "トランスコードステータス"
        boolean silentVideoFlag "無音動画検出フラグ"
        text thumbnailUrl "サムネイルURL"
        text memo "ライブラリ説明文"
        datetime deletedAt "削除日時"
    }

    Company ||--o{ EntryMovieStorage : "library (ownerType=Company)"

    style EntryMovieStorage fill:#dbeafe,stroke:#3b82f6,color:#1e40af
```

---

## §6 今回不要

harutaka に存在するが、今回の録画選考移行では使わないテーブル / カラムをまとめる。すべて 🔴 赤。

### §6-A 不要テーブル

カテゴリ別に整理。

#### §6-A-1 アップロード処理関連

S3 署名付き URL 方式に切り替えるため、harutaka のチャンクアップロード関連テーブルは全て移行しない。

```mermaid
erDiagram
    direction TB

    storage_chunked_uploads {
        int id PK "チャンクアップロードID"
        string uuid UK "アップロードUUID"
    }

    storage_logs {
        int id PK "アップロードログID"
        int job_candidate_id FK "応募者ID"
        int question_id FK "設問ID"
        int member_id "操作者ID"
        datetime upload_started_at "アップロード開始日時"
        datetime upload_finished_at "アップロード完了日時"
        boolean success "成功フラグ"
        text error_message "エラーメッセージ"
    }

    video_keys {
        int id PK "動画キーID"
        int storage_log_id FK "アップロードログID"
        string key "動画キー（チャンクごと）"
    }

    storage_logs ||--o{ video_keys : "has_keys"

    style storage_chunked_uploads fill:#fee2e2,stroke:#dc2626,color:#991b1b
    style storage_logs fill:#fee2e2,stroke:#dc2626,color:#991b1b
    style video_keys fill:#fee2e2,stroke:#dc2626,color:#991b1b
```

**理由**: アップロード方式を S3 署名付き URL 直接アップロードに切り替えるため、チャンク管理 / 独自のアップロードログ管理が不要。

---

#### §6-A-2 メール送信関連

```mermaid
erDiagram
    direction TB

    mail_templates {
        int id PK "メールテンプレID"
        string title "テンプレート名"
        text body "本文"
    }

    mail_histories {
        int id PK "メール送信履歴ID"
        int job_candidate_id FK "応募者ID"
        string subject "件名"
        text body "本文"
        datetime sent_at "送信日時"
    }

    style mail_templates fill:#fee2e2,stroke:#dc2626,color:#991b1b
    style mail_histories fill:#fee2e2,stroke:#dc2626,color:#991b1b
```

**理由**: ilink では招待 / 完了 / リマインドメール送信を実装しない方針のため。

---

#### §6-A-3 評価機能（ライブ面接専用）

評価入力 UI は `LiveInterviewPage` の `RatingModal` にのみ存在。Candidates ページ（録画選考）からは使われていない。

```mermaid
erDiagram
    direction TB

    review_templates {
        int id PK "評価テンプレID"
        int company_id "企業ID"
        string title "テンプレート名"
    }

    review_forms {
        int id PK "評価項目ID"
        int review_template_id FK "評価テンプレID"
        string title "評価項目名"
        int max_point "満点（例: 5）"
        int position "並び順"
    }

    reviews {
        int id PK "評価ID"
        int job_candidate_id FK "応募者ID"
        int member_id "評価者ID"
        int total_point "合計点"
    }

    review_answers {
        int id PK "評価項目回答ID"
        int review_id FK "評価ID"
        int review_form_id FK "評価項目ID"
        int point "点数"
        text content "コメント"
    }

    review_templates ||--o{ review_forms : "has_items"
    reviews ||--o{ review_answers : "has_answers"
    review_forms ||--o{ review_answers : "answered_in"

    style review_templates fill:#fee2e2,stroke:#dc2626,color:#991b1b
    style review_forms fill:#fee2e2,stroke:#dc2626,color:#991b1b
    style reviews fill:#fee2e2,stroke:#dc2626,color:#991b1b
    style review_answers fill:#fee2e2,stroke:#dc2626,color:#991b1b
```

**理由**: ライブ面接後の管理者評価専用機能。Candidates ページ（録画選考）からは利用されていない。

---

#### §6-A-4 動画解析関連

「Candidates ページの応募者の回答内容のみ移行」スコープのため、解析結果データは持たない。

```mermaid
erDiagram
    direction TB

    entry_movie_reviews {
        int id PK "動画解析結果ID"
        int job_candidate_id "応募者ID"
        float total_score "総合スコア"
        json impression_scores "印象分析スコア"
    }

    entry_movie_transcriptions {
        int id PK "文字起こしID"
        int storage_id FK "ストレージID"
        text amivoice_text_all "全文文字起こし"
        text amivoice_text_filler_removed "フィラー除去後の文字起こし"
    }

    entry_movie_gpt_results {
        int id PK "GPT評価結果ID"
        int storage_id FK "ストレージID"
        text summary "GPT要約"
    }

    amivoice_transcription_jobs {
        int id PK "AmiVoiceジョブID"
        int storage_id FK "ストレージID"
        string status "ジョブステータス"
    }

    style entry_movie_reviews fill:#fee2e2,stroke:#dc2626,color:#991b1b
    style entry_movie_transcriptions fill:#fee2e2,stroke:#dc2626,color:#991b1b
    style entry_movie_gpt_results fill:#fee2e2,stroke:#dc2626,color:#991b1b
    style amivoice_transcription_jobs fill:#fee2e2,stroke:#dc2626,color:#991b1b
```

**理由**: 応募者の入力ではなくシステム側の解析結果のため、移行スコープ外。

---

### §6-B 不要カラム

移行する各テーブルのうち、移行しないカラムを一覧化。

#### `jobs` の不要カラム

| カラム | 理由 |
|---|---|
| `invitation_template_id` | メール送信機能不要 |
| `completion_template_id` | メール送信機能不要 |
| `review_template_id` | ライブ面接の評価機能専用 |
| `hearing_sheet_flag` | ヒアリング募集機能（録画選考と無関係） |
| `send_statistics_flag` | 統計送信機能 |

#### `job_basic_infos` の不要カラム

| カラム | 理由 |
|---|---|
| `invitation_mail_flag` | メール送信機能不要 |
| `thanks_mail_flag` | メール送信機能不要 |
| `entry_finder_analytics_flag` | 動画解析機能不要 |
| `entry_finder_model_id` | 動画解析機能不要 |
| `entry_finder_target` | 動画解析機能不要 |
| `live_time_keep_flag` | ライブ面接専用 |
| `live_transcription_flag` | ライブ面接専用 |
| `interview_assessment_flag` | ライブ面接専用 |
| `is_external_live` | ライブ面接専用 |
| `is_live_summary_gpt` | ライブ面接専用 |
| `enable_ai_live_support` | ライブ面接専用 |
| `job_live_auto_recording_flag` | ライブ面接専用 |
| `is_only_web_interview` | ライブ面接専用 |
| `use_recruitment_questionnaire` / `recruitment_questionnaire_*` | 採用アンケート機能（要検討） |

#### `questions` の不要カラム

| カラム | 理由 |
|---|---|
| `is_entry_gpt_summary` | GPT 要約機能不要 |
| `schedule_id` | 日程調整機能（要検討） |

#### `answers` の不要カラム

| カラム | 理由 |
|---|---|
| `editable` | （要検討） |

#### `job_candidates` の不要カラム

| カラム | 理由 |
|---|---|
| `evaluation_status` | ライブ面接の評価関連 |
| `total_point` | ライブ評価の集計値 |
| `average_review_point` | ライブ評価の集計値 |
| `invitation_code_sent_at` | メール送信履歴 |
| `is_uncountable` | 契約集計管理 |
| `is_only_web_interview` | ライブ面接専用 |
| `zoom_meeting_uid` | ライブ面接（Zoom）専用 |
| `zoom_bot_entry` | ライブ面接専用 |
| `shared_items_memo` | ライブ面接で共有するメモ |
| `profile_image_*` | 応募者プロフィール画像（要検討） |
| `progress_status_id` | 選考進捗ステータス（要検討、`progress_statuses` 自体の扱い次第） |
| `note` | 管理者メモ（要検討） |
| `open_video_entered_at` | 動画ページ入室時刻（要検討） |
| `client_entry_id` / `client_entry_route` | ATS 応募経路（要検討） |
| `aol_id` / `created_by_sc` | 内部運用フィールド |

#### `storages` の不要カラム

| カラム | 理由 |
|---|---|
| `extract_audio_status` | 音声抽出（解析関連） |
| `extract_audio_started_at` | 音声抽出（解析関連） |
| `extract_audio_ended_at` | 音声抽出（解析関連） |
| `amivoice_transcription_status` | AmiVoice 文字起こし（解析関連） |
| `nlp_preprocessing_status` | NLP 前処理（解析関連） |
| `entry_finder_status` | 動画解析ステータス |
| `aws_et_job_id` | 旧 ElasticTranscoder ジョブ ID |
| `aws_mc_mp3_job_id` | MP3 変換ジョブ ID（音声抽出関連） |
| `destroy_s3_input_flag` | S3 入力削除フラグ（GCS 移行で不要） |
| `mask_file_name` | マスク機能（要検討） |
| `orientation` / `image_deg` | 画像回転（要検討） |

#### `progress_statuses` の不要カラム

`progress_statuses` テーブル自体を移行するかが要検討（仕様未確定）。
