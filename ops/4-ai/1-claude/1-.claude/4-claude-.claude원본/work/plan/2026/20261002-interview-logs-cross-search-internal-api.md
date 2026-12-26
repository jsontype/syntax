# 面談ログ横断検索 internal API 実装計画（西松屋 1-04 詳細検索 / 1-05 CSV ダウンロード）

作成: 2026-10-02 / 実装先: `release/20261006`

API の仕様は、検索 API が [`docs/internal-api/20261002-interview-logs-search-api.md`](../../../../docs/internal-api/20261002-interview-logs-search-api.md)、CSV API が [`docs/internal-api/20261002-interview-logs-search-csv-api.md`](../../../../docs/internal-api/20261002-interview-logs-search-csv-api.md) を正とする。本書は仕様に載せない実装の進め方、workspace 側の案との差分、未決事項を置く。

## 1. 背景

- 西松屋向け要件 1-04「募集を横断した詳細検索」と 1-05「検索結果の CSV ダウンロード」。検索 UI は harutaka-workspace 側にあり、iLink（company-web）は企業単位で面談ログを横断検索する internal API と、その結果を CSV で返す internal API を用意する。
- workspace 側には I/F 案がすでにある（harutaka-workspace `feature/2610-1/ilink-cross-search`）。
  - `docs/api/311-external-api-ilink-interview-logs-search.md`（iLink への新設依頼。`GET /api/internal/companies/{companyCode}/interview-logs/search` と `GET .../applicant-labels`）
  - `docs/api/034-internal-api-cross-job-ilink-interview-logs.md`（workspace BE 側 API）
  - 仕様は 311 のパス・命名・行の単位に合わせ、要件とずれる箇所だけを差分として提案する（3 章）。
- 034 には「結果の CSV ダウンロード: なし」「CSV ダウンロード機能はなくなる想定」とある。要件 1-05 と食い違うため、CSV API に着手する前に要否を確定する（未決 #1）。

## 2. 設計

### 2.1 再利用・共通化

| 既存 | 使い方 |
|---|---|
| `findCompanyOrError`（libs/companies.server.ts） | 企業の解決。既存の internal API と同じく `includeInactive: true` |
| `getFilteredEmailDomainConditionSql`（libs/user-email-filter.server.ts） | メールドメイン・`[QA]` の除外 |
| `excludeTutorialSessionConditionSql`（libs/interview-session-filter.server.ts） | チュートリアルの除外 |
| users/route.ts の回の CTE と `buildSearchConditionSql` / `escapeLikePattern` | lib に切り出して、募集単位と企業単位で共用する |
| `REPORT_SUBMISSION_STATES` / `getReportSubmissionStateLabel`（utils/interview-log/display.ts）/ `buildInterviewAttempts` / `getRepresentativeReport`（utils/interview-log.ts） | 値の検証とラベル。SQL の代表回が JS と一致することのテストに使う |
| `buildReportUrl`（libs/composites/interview-log/csv.server.ts） | CSV のレポート URL |
| `toHarutakaInterviewStatus`（utils/harutaka-interview-status.ts） | E動画単独募集の行の `interviewStatus` |
| `withAuditLog` / `respondWithAudit` | 監査ログ |
| `src/utils/csv.ts`（[#2463](https://github.com/jsontyper/ilink/pull/2463)） | CSV の行化とチャンク。未マージなら同等のものを作らず、#2463 を先に入れる |

新設する lib（案）: `src/libs/interview-log-search.server.ts`

- `buildInterviewAttemptAggregatesSql(scope: { jobId } | { companyId, jobCodes? })`: 回の CTE と集約
- `parseInterviewLogSearchQuery(searchParams)`: クエリの検証（400 の `ApiError` を返す）
- `searchInterviewLogs(company, query)`: 検索 API の 1 ページ
- `iterateInterviewLogExportRows(company, { conditions } | { rows })`: CSV の行を 200 件ずつ返す async generator

### 2.2 担当が決めた点

- 既存の募集単位の SQL（users/route.ts）は、代表回の同時刻のタイブレーク（回のキーの降順）を持たず、JS の `getRepresentativeReport` とずれうる。共通化のときに揃える。
- `formatDateTime` は `Date#getHours` を使っていてサーバーの TZ に依存する。既存の関数は触らず、JST 固定版を utils に足すか、TZ を引数で渡せるようにする。
- 提出状況の絞り込みは、仕様では案 A（代表回の動画提出状況）にしている。311 / 034 が想定する案 B（面接ステータス 0〜7）は、AI 面接の行では「未提出」が常に 0 件になる。AI 面接の行は回を 1 件以上持つ応募者に限るためで、AI 面接が中心の西松屋では使いにくい。案 B が必要と決まったら `interviewStatus` での絞り込みを追加する（未決 #2）。

### 2.3 SQL の方針

- フィルタ・並べ替え・ページングはすべて DB で行う。代表回の状態を SQL で求め（`MIN(priority_rank)`）、JS 側で全件を絞り込まない。
- 最初の CTE で企業の募集を確定し、回の CTE はすべてその募集で絞る。`jobCodes` もその中で絞るので、他社の code は自然に 0 件になる。
- メールドメインの除外とチュートリアルの除外は、既存の SQL 断片（`getFilteredEmailDomainConditionSql` / `excludeTutorialSessionConditionSql`）を使う。
- 総件数は同じクエリの `COUNT(*) OVER ()` で取る。
- 1 ページ分を 1 クエリで返す。既存一覧のように ID だけ取ってから Prisma で詳細を取り直す 2 段にはしない。
- ATS ID の検索は、行の募集の `job_applicants` に限る。

```sql
WITH company_jobs AS (
  SELECT id, code, title FROM jobs
  WHERE company_id = $companyId AND deleted = false AND is_template = false
    AND ($jobCodes IS NULL OR code = ANY($jobCodes))
),
flow_attempts AS (
  SELECT fs.user_id, fs.job_id, fs.id AS attempt_key, fs.started_at AS attempt_started_at,
         COALESCE(s.session_date, fs.started_at) AS attempt_date,
         s.id AS session_id, r.report_submission_state
  FROM user_recruitment_flow_sessions fs
  JOIN company_jobs j ON j.id = fs.job_id
  LEFT JOIN interview_sessions s ON s.id = fs.interview_session_id AND s.deleted = false
  LEFT JOIN interview_reports r ON r.session_id = s.id AND r.deleted = false
  WHERE fs.deleted = false
),
unlinked_interview_attempts AS (
  SELECT s.user_id, s.job_id, s.id, s.session_date, s.session_date, s.id, r.report_submission_state
  FROM interview_sessions s
  JOIN company_jobs j ON j.id = s.job_id
  LEFT JOIN interview_reports r ON r.session_id = s.id AND r.deleted = false
  WHERE s.deleted = false AND <excludeTutorialSessionConditionSql>
    AND NOT EXISTS (SELECT 1 FROM user_recruitment_flow_sessions fs
                    WHERE fs.interview_session_id = s.id AND fs.user_id = s.user_id
                      AND fs.job_id = s.job_id AND fs.deleted = false)
),
attempts AS (
  SELECT *, CASE report_submission_state::text
              WHEN 'submitted' THEN 0 WHEN 'planned' THEN 1 WHEN 'declined' THEN 2 ELSE 3 END AS priority_rank
  FROM (SELECT * FROM flow_attempts UNION ALL SELECT * FROM unlinked_interview_attempts) a
),
aggregates AS (
  SELECT user_id, job_id,
         COUNT(*) AS session_count,
         MIN(priority_rank) AS representative_rank,
         (ARRAY_AGG(attempt_date ORDER BY priority_rank, attempt_started_at DESC, attempt_key DESC))[1] AS representative_date,
         (ARRAY_AGG(session_id   ORDER BY priority_rank, attempt_started_at DESC, attempt_key DESC))[1] AS representative_session_id
  FROM attempts GROUP BY user_id, job_id
)
SELECT u.id, u.name_kanji, u.email, j.code, j.title, ag.*, ja.applicant_id,
       COUNT(*) OVER () AS total
FROM aggregates ag
JOIN users u ON u.id = ag.user_id AND u.deleted = false
JOIN company_jobs j ON j.id = ag.job_id
LEFT JOIN LATERAL (
  SELECT applicant_id FROM job_applicants
  WHERE user_id = ag.user_id AND job_id = ag.job_id AND deleted = false LIMIT 1
) ja ON true
WHERE <getFilteredEmailDomainConditionSql(companyCode)>
  AND <各語: (u.name_kanji ILIKE $p OR u.email ILIKE $p OR ja.applicant_id ILIKE $p)>
  AND <dateFrom / dateTo: representative_date の範囲>
  AND <submissionStatus: representative_rank IN (...)>
ORDER BY <sortKey> <sortOrder> NULLS LAST, u.id ASC, j.code ASC
LIMIT $limit OFFSET $offset;
```

### 2.4 性能

- 支配的なのは企業の全募集の回の集約で、行数は企業の flow session 数と、flow に結び付かない面接の数の和。
- 部分一致（ILIKE）は集約後の行（企業の応募者だけ）にかかるため、pg_trgm は使わない。
- 遅い場合のインデックス候補（migration は ilink-frontend 側で追加する）:
  - `interview_sessions (job_id, user_id) WHERE deleted = false`
  - `user_recruitment_flow_sessions (job_id, user_id) WHERE deleted = false`

### 2.5 CSV のストリーミング

- `conditions` のときは、200 行（応募者 × 募集）ずつ、2.3 のクエリと同じ並び順の keyset（`(並べ替えの値, user_id, job_code)`）で引く。
- `rows` のときは、リクエストの順に 200 行ずつ区切り、企業の募集・回の有無・メールドメインの除外で絞る。
- どちらも、取り出した行の回と表示値を取って CSV の行にする。
- 全件をメモリに組み立てない。Cloud Run は非ストリーミングの応答が 32MiB までで、company-web はメモリ 1Gi・同時 10 リクエストのため。

## 3. workspace 311 / 034 との差分（提案）

| 項目 | 311 / 034 | 本設計 | 理由 |
|---|---|---|---|
| 募集の絞り込み | `jobCode` 単一（034 は `job_id` 単一のオートコンプリート） | `jobCodes` カンマ区切りの複数 | 要件は「募集（複数）」 |
| 提出状況の絞り込み | `interviewStatus`（0〜7） | `submissionStatus`（submitted / planned / declined / none） | 2.2。AI 面接の行では進捗コードの「未提出」が出ない |
| `reportSubmissionState` | 返さない | 返す | 画面の「動画提出状況」列に必要 |
| CSV | なし | `POST …/interview-logs/search/csv` の 1 本。全件は `conditions`、選択分は `rows` | 要件 1-05 |
| `lastSessionId` | 返さない | 返す | 詳細を開くときに使える。`detailPath` と重なるので削ってもよい |
| `applicantLabelIds` | 受け付ける | 応募ラベル機能が入るまで 400 | 黙って無視しない |
| `ilinkType`（行の区分） | 返す | 返さない | 最初の実装は AI 面接の行だけで、常に同じ値になるため |

## 4. TODO（PR 分割）

本番に出る変更なので base は `release/20261006`。

| # | 内容 | 依存 |
|---|---|---|
| 1 | 回の集約 SQL を `libs/interview-log-search.server.ts` に切り出し、募集単位の一覧（users/route.ts）をそれに載せ替える。代表回のタイブレークを JS と揃え、提出状況で絞るときも DB でページングする。既存テストで挙動が変わらないことを確認する | - |
| 2 | 検索 API（`ai_interview` の行）、クエリの検証、監査ログのキー。代表回が JS 実装と一致するテストと、企業外の募集・応募者が出ないテスト | 1 |
| 3 | CSV API（`POST …/interview-logs/search/csv`。全件は `conditions`、選択分は `rows` で、ストリーミングで返す） | 2、[#2463](https://github.com/jsontyper/ilink/pull/2463) |
| 4 | E動画単独募集の行（含める場合は、行の区分を返すかもあわせて決める） | 2、未決 #7 |
| 5 | 1-06: `applicantLabels` の中身、`applicantLabelIds` での絞り込み、`GET applicant-labels`、CSV の応募ラベル列 | 1-06 のテーブル（ilink-frontend の migration） |
| (0) | 必要なら ilink-frontend にインデックスの migration。staging で `EXPLAIN (ANALYZE, BUFFERS)` を取り、1 秒を超えたら追加する | 計測結果 |

## 5. 未決事項

| # | 内容 | 確認先 |
|---|---|---|
| 1 | CSV の要否。workspace 034 は「CSV ダウンロード機能はなくなる想定」と書いており、要件 1-05 と食い違う | PO・workspace・顧客 |
| 2 | 詳細検索の「提出状況（未提出 / 選考中 / 提出済み）」の定義。案 A（動画提出状況）か案 B（面接ステータス）か。案 A なら「未提出」に「提出しない」を含めるか | 顧客・UI/UX・workspace |
| 3 | キーワードの「表示名」。iLink の `User` は `nameKanji` / `nameKana` / `email` しか持たない。`name_kana` を検索対象に足すか、プレースホルダーから外すか | UI/UX・顧客 |
| 4 | 募集の複数選択。311 / 034 は単一 | workspace |
| 5 | CSV の 1 行の単位（回 / 応募者 × 募集）。回にするなら、提出状況・回答日で回まで絞るか | 顧客 |
| 6 | CSV に要約列・評価列・チャット回答列を入れるか | 顧客 |
| 7 | E動画単独募集の行を 1-04 に含めるか。含めるなら `detailPath`（面談ログ画面のドロワーは E動画単独募集を表示しない）と、「動画提出状況」「実施回数」の値 | PO・workspace（311 の検討事項 No.1） |
| 8 | 西松屋の規模（募集数・応募者数・回数）。全件 CSV 10,000 行・選択 1,000 行・`limit` 100 の上限で足りるか | 顧客・CS |
| 9 | 監査ログの操作者。workspace から操作者の ID をヘッダ（例: `X-Workspace-Operator-Id`）で受けて記録するか | セキュリティ・workspace |
| 10 | 回答日での絞り込みの対象。代表回の実施日時（本設計・311）か、いずれかの回が期間内か | 顧客 |
| 11 | 「回答日」と「実施日時」の表記ゆれ（034 の確認事項 No.2）と、結果一覧に募集名の列が無い件（同 No.3） | UI/UX |
| 12 | 西松屋の企業コード。`nishimatsuya` と `nishimatsuya-ap`（メールドメイン除外のホワイトリストに入っている）があり、workspace の連携先がどちらか | CS |
| 13 | company-web-internal のメモリ・同時実行数。いまは company-web と同じ設定で min 0。CSV を流すなら company-web と同じく 1Gi で足りるか | インフラ |
