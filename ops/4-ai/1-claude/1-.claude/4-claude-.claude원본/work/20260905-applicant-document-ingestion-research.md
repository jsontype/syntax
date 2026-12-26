# 応募者提出書類の取り込み（ファイルインプット）調査記録

作成日: 2026-09-05
最終更新: 2026-09-05
ステータス: 調査完了（要件整理中）

## 概要

ES・職務経歴書・適性試験結果などのファイルを、自社の解析ロジックに投入するための「取り込み口」を設計するための事前調査。
解析ロジック本体・解析結果の返却/AI面接への読み込みは今回スコープ外だが、**取り込んだファイルが確実に個人（応募者）へ紐付いていること**を担保する必要があるため、既存の同一性モデルまで踏み込んで調べた。

- 要件整理: `services/company-web/docs/requirements/20260905-applicant-document-ingestion-requirements.md`
- 確認事項: `.claude/work/20260905-applicant-document-ingestion-discussion.md`

想定する取り込み経路（4つ）:

| # | 経路 | 分類 | 現状 |
|---|---|---|---|
| ① | 受験者本人がアップロード | 受験時登録 | **実装済み**（ilink-frontend の interview-forms `file-upload`） |
| ② | 採用担当者 / RPO が 1 名ずつ画面から | 事前登録 | 未実装 |
| ③ | 採用担当者 / RPO が一括で | 事前登録 | 未実装 |
| ④ | ATS から API 連携 | 事前登録 | 未実装（登録 API のみ存在） |

**分類の意味（2026-09-05 の決定）**: ①は応募者に加えて**受験セッション（`user_form_session`）にも紐付く**（差し替え・再解析が受験単位）。②〜④は受験の有無に関係なく成立し、応募者（`job_applicants`）だけに紐付く。
本要件のスコープは②③。①は現行のまま、④は先方仕様が未確定のため対象外。

**想定案件は NTT 東日本**。同社は既に①で ES アップロードを利用しており（`east-ntt-resume-interview-v1` は PDF、`v2` は **Excel**・`enableExamHistory: true`）、事前登録でも Excel が来る前提で設計する必要がある。

---

## 1. 経路①（応募者本人アップロード）の既存実装

「アップロード → 保管 → 解析 → AI面接 → 管理画面で閲覧」の縦串が既に 1 本通っている。**今回の新経路は、この縦串のどこに合流させるかを決める話**になる。

### 1-1. 設問定義（ilink-frontend）

- `src/configs/interview-forms/configs/*.config.ts` に企業ごとの設問グループを **コードでハードコード**（canon / east-ntt / nichia / skylark / realizegroup / resume-demo 等）。
- `component: 'file-upload'`、`validation: { maxFileSize, allowedTypes, message }`（例: canon は PDF のみ・10MB）。
- 管理画面から「この募集ではどの書類を集めるか」を設定する仕組みは**無い**（企業ごとに config ファイルを足す運用）。

参照: `ilink-frontend/src/configs/interview-forms/configs/canon-resume-interview-v1.config.ts`, `.../types.ts`

### 1-2. アップロード（ilink-frontend）

`POST /api/upload-resume-file`（multipart / XHR で進捗表示）

- 保存パス: `resume/jobId={jobId}/questionGroupId={questionGroupId}/user_id={userId}/{uuid}_{safeFileName}`（Hive パーティション形式。BigQuery/Athena から読める意図）
- `CLOUD_PROVIDER` で GCS / S3 を切替。戻り値は `gs://{bucket}/{path}`。
- 既定許可形式: pdf / doc / docx / xls / xlsx。既定上限 10MB。
- ファイル内容の **SHA-256** を算出して返す（「同じ ES か」を内容ベースで判定するため）。

参照: `ilink-frontend/src/app/api/upload-resume-file/route.ts`

### 1-3. DB 保存（ilink-frontend）

`POST /api/user-form-responses` → `user_form_responses`

- `fieldType = 'file-upload'`
- `responseData = { fileUrl(gs://...), fileName, fileSize, mimeType, uploadedAt, sha256 }`
- `userFormSessionId` を持たせると「受験（回数）」単位に回答を分離できる（config の `enableExamHistory`）。ES 差し替え時の再解析・履歴保持がこれで成立している。

参照: `company-web/prisma/schema.prisma:565`（UserFormResponse）, `ilink-frontend/src/app/api/user-form-responses/route.ts`

### 1-4. 解析（ilink-ai-backend）

`applicant-summary` API が `user_form_responses` を読みに行く。

- `field_type == 'file-upload'` の行の `responseData.fileUrl`（gs://）を GCS から一時ファイルへ DL → テキスト抽出。
- 対応形式は **PDF（PyPDF2）と Excel のみ**。`.doc/.docx` は分岐が無く `Unsupported file type` で空文字になる。
- PyPDF2 の `extract_text()` のみ = **画像PDF（スキャン）は空文字**（OCR 無し）。
- `content_hash`（file-upload 行は `sha256`）でキャッシュ/再解析を判定。完了済み面接が参照するサマリは封印され上書きされない。
- 出力は `user_applicant_summaries.summary_data`。AI面接は `applicantSummaryId` で参照する。

参照: `ilink-ai-backend/app/services/applicant_info_service/data_sources/form_response_data_source/main.py:114,148,158`, `.../base_entry_sheet_source.py`, `app/utils/pdf_loader.py`

### 1-5. 管理画面での閲覧（company-web）

面談ログ詳細の「提出書類」タブ。

- `getUserFormResponses(companyCode, jobCode, sessionId, 'file-upload')` が `gs://` を **署名付きURL（2時間）**に変換して返す。
- PDF は iframe インラインプレビュー、doc/xls 系はダウンロード導線。
- 到達単位は **interview_sessions**（＝面接セッションがある人にしか無い）。

参照: `company-web/src/libs/user-form-response.server.ts:11,55,74`, `.../submitted-documents-tab/submitted-documents-tab.tsx`

### 1-6. 設計に効く観察

- 解析の入力契約は「`user_form_responses` の file-upload 行」。**新経路もここに書ければ解析側は無改修で動く**（ただし `questionGroupId` がフロント config 前提という結合が付いてくる）。
- 解析可能なのは実質 **PDF / Excel**。docx はアップロードできてしまうのに解析されない。
- 画像PDF（複合機スキャンの職務経歴書）は現状テキストが取れない。一括取り込みでは特に混入しやすい。
- `POST /api/upload-resume-file` は認証済みかどうかしか見ておらず、FormData の `userId` とセッションの `user.id` を突合していない（DB 書き込み側 `/api/user-form-responses` は突合して 403 を返す）。**新経路では「誰の書類か」をサーバ側で決める**設計にする。

---

## 2. 応募者一覧の現状（活用先の下地）

- 画面: `/jobs/[jobCode]/dashboard/applicants`。サイドバー「応募者一覧」は常時表示（フィーチャーゲート無し）。
- 表示は **登録名 / メールアドレス /（条件付き）ATS ID の 3 列のみ**。検索（登録名・メール・ATS ID）とページング（100件/頁）のみで、**行クリックの詳細導線は無い**。
- API: `GET /api/companies/{companyCode}/jobs/{jobCode}/job-applicants`。`job_applicants` を job 単位で引き、`user` を join。`showApplicantId` は `job.interviewSetupUrl` が `enter-name-with-applicant-id` 系のときだけ true。
- 隣に「面談ログ」画面があり、そちらは `interview_sessions` 単位。**提出書類タブは面談ログ側にある**＝「まだ面接していない応募者の書類」を置く場所は今どこにも無い。
- 列の出し分けについては既存要件書があるので整合させる必要がある: `docs/requirements/20260605-applicant-list-company-columns-requirements.md`

参照: `company-web/src/components/features/applicant-list/applicant-list.tsx`, `src/app/api/companies/[companyCode]/jobs/[jobCode]/job-applicants/route.ts`, `src/components/features/job-detail-sidebar/job-detail-sidebar.tsx:51-70`

### 2-1. 進行中の関連実装（未 PR）

`origin/feature/admin-applicant-registration`（commit 7bdeb886「管理画面から応募者を登録できるようにする」・PR 未作成）が、応募者一覧に **「新規応募者登録」ボタン + 登録モーダル** を追加している。

- 追加物: `applicant-register-modal/`、`POST` 側の `jobApplicant/route.ts`、`job-applicants.server.ts`（invited 系）、`types/job-applicant.ts`
- 影響: 経路②の起点となるヘッダーに既にボタンが 1 つ増える前提で画面を設計する必要がある。
- 影響: 「一括取り込み時に未登録応募者を同時に作るか」（discussion Q5）は、この登録ロジックを再利用できる可能性が高い。着手前に必ずこのブランチの `job-applicants.server.ts` を読むこと。

---

## 3. 応募者の同一性モデル（「個人に紐付く」の担保に直結）

| モデル | 粒度 | 要点 |
|---|---|---|
| `User` | 人 | `email` が**全社横断で unique**。`findOrCreateApplicantUser(email, name)` は既存行を再利用するので、他社の応募でも同一 User 行になりうる |
| `JobApplicant` | 募集 × 人 | 実質 `userId × jobId` で 1 件。`applicantId`（応募者が自己入力する受験番号）と `clientEntryId`（ATS 連携ID）は**別カラム** |
| `TemporaryAtsSession` | 事前登録 | `registration_type='pre_registered'`, `registration_code`, `expires_at`, email/name を持つ。**JobApplicant はまだ無い** |

### 3-1. 事前登録が 2 系統ある（重要）

- **external-api `POST /api/v1/oauths/job_candidates`（AOL 等の ATS）**
  → `temporary_ats_sessions` を作るだけで **`job_applicants` は作らない**。JobApplicant は応募者が実際に受検導線に入った時点で生成される。
- **company-web `POST /api/internal/.../job_candidates`（workspace BE 中継 / E動画）**
  → その場で `User` + `JobApplicant` を作り、招待コード（`user_entry_movie_sessions.invitation_code`）から個別 URL まで発行する。

→ **経路④（ATS が登録と同時にファイルを送る）では、受け皿の JobApplicant がまだ存在しない可能性がある。**

> **2026-09-05 の決定によりこの懸念は当面不要になった。** 経路④は今回スコープ外で、将来も「`job_applicants` の登録が済んだ後に紐付ける」形になる見込みのため、書類が応募者より先に届くケースの作り込みは入れない。あわせて「保留 → 後から突合」というモデル自体も廃止した（経路②③では取り込み時に必ず人が画面の前におり、突合できない行はその場でプレビュー上で判断するため）。上記の事実（事前登録が 2 系統ある）は、経路④を実装する時点で再度参照すること。

### 3-2. 二重応募・衝突の既存ルール（`createJobCandidate`）

- 同一 user × job に既存応募があり `clientEntryId` が未設定 → その行に紐付ける（公募経由の応募と ATS 登録の合流）。
- 別の `clientEntryId` が既に付いている → **409**（上書きすると連携の追跡が壊れるため）。
- 同じ ID の再送 → 200 で既存を返す（冪等）。

参照: `company-web/src/libs/resources/job-applicants/job-applicants.server.ts`, `src/libs/users.server.ts`, `prisma/schema.prisma:511,670`, `external-api/app/services/job_candidates/main.py:68-155`

---

## 4. ファイル保管基盤（company-web 側）

- `src/libs/gcs.server.ts`: 署名付きURL（GET/PUT、既定 1 時間）、`moveGcsFile`、`deleteGcsFile`。
- **動画アップロードの先例**（`src/libs/movies.server.ts`）:
  1. アップロード用バケットの `temporary/{日時}_{hash}.{ext}.tmp` に対する **PUT 署名付きURL** を発行
  2. ブラウザから GCS へ直接 PUT
  3. 確定時に本バケットの `{gcsDir}/{companyCode}/{seminarId}/{movieId}/{filename}` へ `move`
  - GCS 側 lifecycle で **`.tmp` は 7 日で自動削除**（`infra/modules/gcs/main.tf`）＝確定されなかった残骸が自然に消える。
- バケットは **CORS で PUT/GET/POST を許可済み**（`origin = ["*"]`）→ ブラウザからの直接 PUT が可能。
- `GCS_DIR` は `movie-seminar` / `entry-movie` の 2 つのみ。**書類用ディレクトリは未定義**（追加が要る）。
- ローカル開発: 署名付きURLを作れない（ADC が authorized_user）ため、`NEXT_PUBLIC_ENV=local` では `.local-storage/` に実ファイルを保存し `/api/local-storage/...` から配信するフォールバックがある。
- 応募者側（ilink-frontend）の `resume/...` は**別アプリの GCS バケット**だが、company-web からその `gs://` を署名付きURL化して閲覧できている実績がある（提出書類タブ）＝バケットを跨いだ読みは可能。書き込み先を揃えるかは要決定。

参照: `company-web/src/libs/gcs.server.ts`, `src/libs/movies.server.ts`, `src/libs/local-storage.server.ts`, `src/types/gcs.ts`, `infra/modules/gcs/main.tf`

---

## 5. 一括処理の既存パターン（そのまま踏襲できる）

### 5-1. CSV 一括登録の 2 段構え（録画選考募集）

- UI: ファイル選択 → **「アップロード」で検証プレビュー**（行別エラー・登録可能件数・エラー件数を表で表示） → 確認モーダル → 「登録」。
- API 2 本: `POST .../import-csv/check`（dry-run）と `POST .../import-csv`（本実行）。
- 本実行はサーバ側で**再検証**し、**エラーが 1 件でもあれば作成せずプレビューを返す**。エラーが無ければ 1 トランザクションで全件作成（全件成功 or 全件中止）。

参照: `company-web/src/components/contents/entry-movie/import-jobs/entry-movie-import-jobs.tsx`, `src/app/api/companies/[companyCode]/jobs/entry-movie/import-csv/route.ts`

### 5-2. バッチ基盤

- `scripts/batch/main.ts` + `Dockerfile.batch` + `cloudbuild.batch.yaml`（Cloud Run Job）。現状は hourly の `movie-log-summary` のみ。
- 重い後処理（大量PDFの解析キュー等）はここに載せられる。

### 5-3. サイズ上限の制約

- Cloud Run のリクエストサイズ上限は 32MB。**数百件の PDF を 1 リクエストの multipart で送るのは不可**。
- → 一括でも「クライアントが署名付きURLで 1 ファイルずつ GCS へ直接 PUT し、メタデータ（突合キー付き）だけを API に送る」方式が現実解。動画の先例と同じ形。

---

## 6. 権限・監査・個人情報

- ロールは 5 段（SUPER_ADMIN 100 / HR_MANAGER 80 / HR_STAFF 60 / EVALUATOR 40 / GUEST 20）。応募者管理の作成・更新・削除は **HR_STAFF 以上**、レポート閲覧は EVALUATOR 以上。未知ロールは fail-closed（全拒否）。
- **RPO 事業者専用のロールは存在しない**。現状は企業アカウントを共有する運用と思われる（要確認）。
- 監査ログ: 全 route に `withAuditLog(AUDIT_LOG.X.Y, handler)` を付ける規約（eslint `custom/require-audit-log` で強制）。バイナリボディは `skipBodyParams` で除外できる。個人情報を `parameters` に残さない先例あり（internal job_candidates は `client_entry_id` だけ記録）。
- 提出書類は現状「面談ログ詳細」配下＝レポート閲覧系の導線にある。新画面（応募者一覧側）に置く場合、閲覧権限の線引きを改めて決める必要がある。

参照: `company-web/src/types/role.ts`, `src/libs/role-permission.ts`, `src/libs/audit-log.server.ts`, `src/types/audit-log.ts`

---

## 7. 隣接する既存要件・関連ドキュメント

| ドキュメント | 関連 |
|---|---|
| `docs/20260516-ai-insight-requirements/appendix/future-roadmap.md` | Phase 3 に「ES / 書類選考の AI スクリーニング（EYEQ 領域）」。今回の取り込み口はその前段基盤にあたる |
| `services/company-web/docs/requirements/20260605-applicant-list-company-columns-requirements.md` | 応募者一覧の列出し分け（Phase1: 静的許可リスト → Phase2: enter-name 設定ドリブン）。列追加はこの方針と整合させる |
| `services/external-api/docs/api-spec/20260820_AI面接_外部連携API.md` | ATS 連携の往路/復路/閲覧の公開仕様。経路④はこの仕様の拡張になる |

---

## 8. 調査から出た論点（→ discussion）

1. 保存モデル: 既存 `user_form_responses`(file-upload) に相乗り vs 新テーブル
2. 紐付け単位: `User`（人）か `JobApplicant`（募集×人）か
3. 経路④で JobApplicant が未生成の場合の受け皿（`client_entry_id` 保留 → 突合）
4. 一括アップロードの突合キー（ファイル名規約 / マニフェストCSV / 画面上の手動マッピング）
5. 書類種別のマスタ化と、募集ごとの「集める書類」設定の要否
6. 解析可能形式の現実（docx 不可・画像PDF不可）をどこで弾くか
7. 差し替え時の履歴保持／上書き
8. 権限（RPO の扱い）・保持期間・削除
9. 適性試験ファイルと既存 LMI 診断連携の住み分け

詳細と選択肢は `.claude/work/20260905-applicant-document-ingestion-discussion.md` に記載。
