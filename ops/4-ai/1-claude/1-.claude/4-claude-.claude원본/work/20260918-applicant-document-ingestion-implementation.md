# 応募者提出書類の取り込み（ファイルインプット）実装作業記録

作成日: 2026-09-18
最終更新: 2026-09-19
ステータス: 実装完了（PR レビュー・QA 待ち）

## 概要

要件書 `services/company-web/docs/requirements/20260905-applicant-document-ingestion-requirements.md`（PR #2434）の実装。
**まずは採用担当者が 1 名ずつアップロードできるところまで**を対象にし、一括取り込みと突合は後続にする。

- 要件書: `services/company-web/docs/requirements/20260905-applicant-document-ingestion-requirements.md`
- 調査記録: `.claude/work/20260905-applicant-document-ingestion-research.md`
- 決定の経緯: `.claude/work/20260905-applicant-document-ingestion-discussion.md`

## スコープ

| 要件 | 今回 |
|---|---|
| R3 経路②（画面から 1 名ずつ） | **対象** |
| R4 経路③（一括）・突合ルール・突合プレビュー | **対象外**。1 名ずつの設計が固まってから着手する |
| R4-2 LLM によるファイル内容の解釈 | 対象外（突合と一緒に後続） |
| R2 経路①（受験時登録） | 対象外・現行のまま |
| R5 経路④（ATS 連携） | 対象外。ただし受け取った経路として `external` は最初から持つ |

一括取り込みを後回しにしたため、`job_document_matching_rules` テーブル・突合プレビュー API・
一括アップロード画面・突合ルール設定画面は**作らない**。

## 着手時に確定した判断

| # | 項目 | 決定 |
|---|---|---|
| 1 | 1 ファイルのサイズ上限 | **10MB**（受験時登録と同じ） |
| 2 | PR の base | `release/20260929` |
| 3 | schema の追加先 | `ilink-frontend`（真実源）に migration + model を追加し、company-web へ model を同期 |

## データモデル

### `job_applicant_documents`（新設・今回はこれだけ）

事前登録の書類。`job_applicants`（募集 × 人）に紐付く。受験時登録（`user_form_responses` の
`file-upload` 行）は受験セッションにも紐付くため混ぜない（R1-3）。

- **`user_id` も併せて持つ。** `job_applicants` から辿れるが、人単位で書類を引くクエリのために正規化を崩す
- **`source` は受け取った経路**（`admin_single` / `external`）。一括を足す時に値を増やす
- 差し替えは `version` を積み上げ、同一 `job_applicant_id` × `document_type` の**最大 version が有効な書類**（R1-7）
- `content_hash`（SHA-256）が最新版と一致したら新しい版を作らない（R1-7）
- **保管先は列に持たない。** バケットは環境設定で 1 つに決まり、オブジェクトパスは
  `company_id` / `job_id` / `job_applicant_id` と書類 id から規則で組み立てる

## API

| メソッド | パス | 役割 |
|---|---|---|
| GET | `.../jobs/{jobCode}/job-applicant-documents` | 書類行の取得（`jobApplicantIds` で絞り込み可） |
| POST | `.../jobs/{jobCode}/job-applicant-documents` | 登録済みの応募者に書類を紐付ける |
| GET | `.../jobs/{jobCode}/job-applicant-documents/{documentId}` | 署名付き URL 付きの詳細 |
| DELETE | `.../jobs/{jobCode}/job-applicant-documents/{documentId}` | 論理削除 |
| GET | `.../jobs/{jobCode}/job-applicant-documents/upload-url` | 一時領域への PUT 署名付き URL |

権限は middleware（`src/middleware/api-auth-guard.ts`）が担保する。
`/api/companies/{companyCode}/` 配下なので、変更系は HR_STAFF 以上・GET は EVALUATOR 以上・
テナント突合も自動で効く（R1-8 と一致）。

## 画面

| 画面 | 実装 |
|---|---|
| 応募者一覧 | `features/applicant-list` を改修。書類 / 最終アップロード列を追加し、行の「開く」から詳細を開く |
| 応募者詳細・書類 | `features/applicant-document-drawer`（新規） |

### フィーチャーガード

**この機能はまだ出さない。** 既存の共通アクセスコード（`libs/feature-gate.ts` の `isFeatureAccessible`）で
出し分けており、`useFeatureAccessible()` が true のときだけ列・ドロワー・書類の取得を出す。
「新規応募者登録」「招待URL列」と同じゲートに乗せている。

フィーチャーごとにコードを分けることも検討したが、運用を増やさない判断で共通コードのままにした。
共通コードを渡した相手にはこの機能も一緒に見える。

API（`/api/companies/{companyCode}/jobs/{jobCode}/job-applicant-documents`）には追加のゲートを
置いていない。middleware の認証・ロール（変更系 HR_STAFF 以上）・テナント突合は効くので、
その企業の権限を持つ人以外は叩けない。画面が出ない以上、機能としては現れない。

## PR 構成とマージ順

レビューしやすいよう役割ごとに分けた。**上から順にマージする。**

| # | リポジトリ | PR | base | 内容 |
|---|---|---|---|---|
| 1 | ilink-frontend | #5562 | `main` | ER 図（`prisma/README.md`）。ドキュメントのみ |
| 2 | ilink-frontend | #5555 | `release/20260929` | migration + schema |
| 3 | ilink | #2652 | `release/20260929` | schema コピーの同期 |
| 4 | ilink | #2660 | #3 のブランチ | 型・定数（参照するコードはまだ無い） |
| 5 | ilink | #2661 | #4 のブランチ | 保管と紐付けの API |
| 6 | ilink | #2657 | `release/20260929` | 画面 2 つ（専用アクセスコードでガード） |

DB マイグレーションの適用は ilink-frontend 側で別途。未適用のまま 5 以降をデプロイすると
テーブル不存在で API が 500 になる。

## 後続

| # | 内容 |
|---|---|
| 1 | **一括取り込み（R4）**。1 名ずつの設計が固まってから。突合ルールのテーブル・突合プレビュー・一括アップロード画面・突合ルール設定画面が必要 |
| 2 | **LLM 二次突合（R4-2）**。company-web に LLM SDK も PDF/Excel テキスト抽出も無く、ai-backend 側にしかない。抽出エンドポイントを新設して呼ぶのが本命 |
| 3 | **外部連携での受け取り**。`source = 'external'` の書き手。経路④の実装時 |
| 4 | **ai-backend のデータソース追加**（R1-3 / R9-5）。`job_applicant_documents` を `job_applicant_id`（または `user_id`）で引き、`deleted = false` かつ同一 `document_type` の最大 `version` の行が有効な書類一式 |
| 5 | **フィーチャーゲートを開ける**。既存の共通アクセスコード（`libs/feature-gate.ts` の `isFeatureAccessible`）に乗せてあり、「新規応募者登録」「招待URL列」と同じゲート。全員に出すときは `isFeatureAccessible` の分岐ごと外す |
