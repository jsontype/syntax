# 解析バージョン（analysis_version）の記録と再解析での参照

作成: 2026-08-25 / 起点: https://jsontyper.slack.com/archives/C07SHA0DY87/p1787094997612819

## 背景 / 目的

面接ログ画面の再解析（応募者向け feedback_report / 企業向け interview_summary）は、ai-backend へ渡す解析バージョンをクライアント側の推定ロジック（PR #2130: interviewUrl / routeUrls から解決）で決めていた。推定はズレうる（推定に失敗すると FileNotFound 500 や別バージョンでの解析になる）。

Slack での合意:
- **レポートのテーブルに「どのバージョンで解析されたか」カラムを持たせる**
- **再解析はその記録を参照して実行する**

PR #2130 はクローズし、本対応で置き換える。#2130 の解決ロジック（interviewUrl の `custom/` 直後セグメント → JobRouteUrl → v1）は**既存行のバックフィル SQL の根拠としてのみ**使う。

## 全体像

対象は 3 リポジトリ。デプロイ順に依存があるが、各段階は後方互換（カラムは nullable、読む側は null フォールバック）。

| 順 | リポジトリ | 変更 |
|---|---|---|
| 1 | ilink-frontend（schema 真実源） | migration: カラム追加 + 既存行バックフィル |
| 2 | ilink-ai-backend | 解析時に解決後バージョンを書き込み |
| 3 | ilink（company-web） | schema 同期・記録値を読んで再解析に使用 |

## 1. ilink-frontend: schema + migration

### schema.prisma（真実源）

- `model FeedbackReport` に追加: `analysisVersion String? @map("analysis_version") @db.VarChar(64)`
- `model InterviewReport` に追加: `analysisVersion String? @map("analysis_version") @db.VarChar(64)`

意味: **ai-backend が実際に読んだ解析設定 YAML のディレクトリ名**。
- feedback_reports.analysis_version → `app/yaml/feedback/{analysis_version}/config.yaml`（例: v1, skylark_v2, nishimatsuya）
- interview_reports.analysis_version → `app/yaml/interview_summary/custom/{analysis_version}` または `app/yaml/interview_summary/{analysis_version}`（例: v1, tokyocentury_v2）

### migration（1本。既存の `prisma/migrations/<timestamp>_add_report_analysis_version/migration.sql` 形式）

1. `ALTER TABLE feedback_reports ADD COLUMN analysis_version VARCHAR(64);`
2. `ALTER TABLE interview_reports ADD COLUMN analysis_version VARCHAR(64);`
3. **既存行のバックフィルは行わない（意図的）**
   - 現在の求人設定（interview_url / job_route_urls）からの一括推定は、設定を変更済みの求人（例: custom URL の v1→v2 切替）で過去レポートを誤ったバージョンでラベルし、履歴情報を破損させるため採用しない
   - NULL = 「解析バージョン未記録」。ai-backend デプロイ以降の生成・再解析で実際に使われた値が記録され、記録は再解析のたびに最新値へ更新される
   - NULL の行を再解析した場合は v1 フォールバックで実行される（従来の初回生成の既定値と同じ）。custom 求人の未記録レポートを初回と同じカスタム版で再解析したい場合は、従来どおり ai-backend API を手動で叩く運用でカバーする

### 注意

- このリポジトリが schema 真実源。migration の発行・実行はここでのみ行う
- **dual DB（MySQL legacy）は現行構成には無い**。`prisma/schema.prisma`（postgresql）のみ変更する

## 2. ilink-ai-backend: 書き込み

### モデル

- `app/models/feedback_report.py` の `FeedbackReport` に `analysis_version = Column(String(64), nullable=True)` を追加
- `app/models/interview_report.py` の `InterviewReport` に同カラムを追加

### feedback（応募者向け）

- `FeedbackReportAnalyzer.__init__`（app/services/feedback_report/analyzer.py）は `config_kwargs['prompt_version']`（デフォルト補完後の値）を解決している。この**解決後の値**を analyzer の属性（例: `self.resolved_prompt_version`）として保持する
- `FeedbackReportService`（app/services/feedback_report/main.py）の `generate_and_save_report` と `update_report` の両方で、`_insert_or_update_feedback_report` の中（または直後）に `analysis_version = <解決後の値>` を書く
  - **既存行がある場合も必ず更新する**（再解析で別バージョンが使われたら記録も更新）

### summary（企業向け）

- `InterviewSummaryService`（app/services/interview_summary/main.py）は `self.version` を持つ。`_insert_interview_report` で:
  - 新規作成時: `analysis_version=self.version` を設定
  - **既存行を再利用するパスでも `existing_report.analysis_version = self.version` で更新する**（現状は既存行を素通しで返しているので更新処理の追加が必要）

### テスト

- 既存のテスト方式に合わせる（pytest。LLM 依存を避け、`--env=test` で通る範囲でモデル/サービスの書き込みを検証）
- 少なくとも: (a) generate で analysis_version が入る、(b) update/再実行で上書き更新される、の 2 点を feedback / summary それぞれで

## 3. ilink（company-web）: 読み取り

### schema 同期

- `services/company-web/prisma/schema.prisma` は ilink-frontend からの同期コピー。**このリポジトリで migration は書かない**
- ilink-frontend 側と同一のカラム定義（`analysisVersion String? @map("analysis_version") @db.VarChar(64)`）を `FeedbackReport` / `InterviewReport` に追加し、`npx prisma generate` を通す（後で db:setup 同期しても差分が出ない状態にする）

### API（BFF）

- `GET /api/companies/[companyCode]/jobs/[jobCode]/users/[userId]`（src/app/api/.../users/[userId]/route.ts）の `interviewSessions` select に追加:
  - `feedbackReport: { select: { analysisVersion: true } }`（既存 select があれば統合）
  - `interviewReports: { select: { ..., analysisVersion: true } }`
- レスポンスの各 session に `feedbackAnalysisVersion: string | null` / `summaryAnalysisVersion: string | null` を載せる

### フロント

- `SessionDetail` 型（use-get-user-sessions.hook.ts）に上記 2 フィールドを追加
- `use-reanalyze-feedback-report.hook.ts`: params から `companyCode` 依存の `prompt_version` 指定を廃止し、`analysisVersion: string | null` を受けて
  `prompt_version: analysisVersion ?? (process.env.NEXT_PUBLIC_FEEDBACK_REPORT_PROMPT_VERSION ?? 'v1')` を送る
  - `companyCode` は総合評価（isOverallEvaluationEnabled）ゲート用に残す
- `use-reanalyze-interview-summary.hook.ts`: 同様に `version: analysisVersion ?? (env ?? 'v1')`（`resolveReportComponentKey` の使用は廃止。util 自体はレポート表示用に残す）
- `features/interview-logs/interview-logs.tsx`: `selectedSession.feedbackAnalysisVersion` / `summaryAnalysisVersion` をそれぞれの hook に渡す
- **UI にバージョンを表示する対応はスコープ外**（API に載せるまで）
- hook テスト・関連テストを新仕様に更新（vi.fn 使用、既存テスト構成踏襲）

### PR #2130 の扱い

- https://github.com/jsontyper/ilink/pull/2130 はクローズ（本対応で置き換え）。`resolveAnalysisPromptVersion` / page.tsx の job フェッチ拡張は取り込まない

## 受け入れ条件

1. 面接終了後の初回生成で feedback_reports / interview_reports に実際に使われたバージョンが記録される
2. 再解析が記録値と同じバージョンで実行され、記録が維持（または更新）される
3. 記録が NULL の行（ai-backend デプロイ前の既存レポート）でも再解析が v1 フォールバックで動作する
4. セッション詳細の取得完了前・取得失敗時は再解析を実行できない（誤った v1 フォールバック防止のガード）
5. 各リポジトリの品質ゲート（lint / format / テスト）が通る

## analysis_version の不変条件と既知の限界

- **意味**: `analysis_version` は「UI が読む DB 行（feedback: dialogue_evaluations / session_evaluations、summary: interview_summaries）を生成した解析設定 YAML のバージョン」。GCS の analysis_result.json 等のアーティファクトとの整合は保証対象外（デバッグ用ミラー）
- **既存レポートは NULL**: バックフィルしないため、ai-backend デプロイ前のレポートは未記録。再解析すると v1 で実行され、その時点で v1 が記録される
- **query override（allowQueryOverride）で実施されたセッション**は、override された URL が記録されないため復元不能（主にテスト用途）
- **既存問題（本対応のスコープ外・別 issue 候補）**: feedback の user_competencies は再解析のたびに追加 insert される（upsert でない）。summary は初回生成 POST の二重実行で summaries が重複しうる。いずれも本対応以前からの挙動

## スコープ外

- 管理画面でのバージョン選択 UI・バージョン表示 UI
- feedback の「YAML sections ホワイトリスト外セクションが解析されない」問題（別対応）
- session_evaluations / interview_summaries 行単位の記録（レポート単位で十分）
