# フィーチャーゲート 解放状況整理

作成日: 2026-04-27
対象: `services/company-web` の `?access_code=11460926-5dff-4041-b596-9f04d13230d3` ゲート

## 1. ゲート実装

`services/company-web/src/libs/feature-gate.ts` で URL クエリの `access_code` を検証し、本番環境のみ非一致でブロックする。staging 以下は常に通過。

| ファイル | 用途 |
|---|---|
| `src/libs/feature-gate.ts` | 共通判定（`isFeatureAccessible`） |
| `src/libs/feature-gate.server.ts` | ページレベルガード（`guardFeatureAccess` → 404） |
| `src/hooks/use-feature-accessible.hook.ts` | クライアント表示制御（`useFeatureAccessible`） |

## 2. 現在ゲートされている箇所

### 2.1 ページレベル（404 を返却）

| パス | コンポーネント | 機能 |
|---|---|---|
| `/jobs/new` | `JobForm`（create） | 新規募集作成 |
| `/jobs/[jobCode]/edit` | `JobForm`（edit） | 募集編集（ATS連携+自動提出含む） |
| `/movie-seminar` | `MovieSeminar` | ムービーセミナー一覧 |
| `/movie-seminar/new` | `MovieSeminarForm`（create） | 新規セミナー作成 |
| `/movie-seminar/edit/[seminarId]` | `MovieSeminarForm`（edit） | セミナー編集 |
| `/movie-seminar/copy/[seminarId]` | `MovieSeminarForm`（copy） | セミナー複製 |
| `/movie-seminar/report/[seminarId]` | `MovieSeminarReport` | セミナーレポート |

### 2.2 UI レベル（コンポーネント内で非表示）

| ファイル | 行 | 機能 |
|---|---|---|
| `components/contents/job-list/job-list.tsx` | L98 | 「新規募集作成」Dropdown |
| 〃 | L132-133 | JobCard の `onDuplicate` / `onDelete` ハンドラー |
| `components/features/job-detail-sidebar/job-detail-sidebar.tsx` | L56 | サイドバー「アジェンダ」ナビ項目 |
| 〃 | L171 | 「AI面接募集設定」遷移ボタン |
| `components/features/interview-logs/interview-logs-drawer.tsx` | L112 | 「差し戻し」Dropdown |

## 3. 解放可否の整理

### 3.1 ✅ 即時解放可能（API・DB ともに完備）

実装が完結しており、ガードを外せばそのまま動作する。PR #1207 でまとめて対応。

- [ ] 募集の新規作成 — `POST /api/companies/[companyCode]/jobs`
- [ ] 募集の編集（基本項目: `title` / `description` / `isActive` / `interviewLimit` / `usagePeriod`） — `PUT /api/companies/[companyCode]/jobs/[jobCode]`
- [ ] 募集の複製 — `POST /api/companies/[companyCode]/jobs/[jobCode]/duplicate`
- [ ] 募集の削除（ソフトデリート） — `DELETE /api/companies/[companyCode]/jobs/[jobCode]`
- [ ] 「AI面接募集設定」ボタン（編集画面遷移）
- [ ] レポート差し戻し — `PATCH /api/interview-sessions/[sessionId]/interview-report/submission-state`

### 3.2 ⚠️ 募集編集画面の中で部分的に隠蔽が必要

`/jobs/[jobCode]/edit`（および `/jobs/new`）のページガードは外せるが、画面内の `AtsIntegration` セクションは依然として非表示にする必要がある。

#### 自動提出設定 — UI 未配線（最優先で対応）

DB スキーマ（`JobAtsConfig`）と PUT API（`route.ts` L82-97）は実装済みだが、フォームから値が送信されていない。

- [ ] `AtsIntegration` を controlled 化（`autoSubmitMaxDays` / `autoSubmitNormalDays` を props 化） — `components/features/ats-integration/ats-integration.tsx` L20-21
- [ ] 親 `JobForm` に値を伝播させ、`atsConfig` ペイロードを組み立て — `components/features/job-form/job-form.tsx` L101, L261
- [ ] `JobData` 型に `atsConfig` を追加 — `components/features/job-form/hooks/use-job.hook.ts` L5-14
- [ ] 編集時の初期値展開を実装 — `JobForm` の `useState` 群
- [ ] `POST /jobs`（新規作成）側で `atsConfig` 受領＋作成ロジックを追加 — `app/api/companies/[companyCode]/jobs/route.ts`
- [ ] UI バリデーション（0以上整数）の `isError` 表示

要件: `services/company-web/docs/requirements/20260204-auto-submission-settings-requirements.md`

#### ATS連携 セレクト — Job 単位の永続化先がない

`Company.ats_integration` は Company 粒度で持っているが、Job 単位の `ats_type` カラムは存在しない。要件書では「企業の `ats_integration` から自動表示（読み取り専用）」となっており、現状の selectable な UI と乖離している。

- [ ] ATS連携セレクトを Company.ats_integration からの read-only 表示に置換

→ 当面の処置として `AtsIntegration` セクションごと `useFeatureAccessible` でラップして隠蔽する（PR #1207 で実施）。

- [ ] PR #1207 で `AtsIntegration` セクションを `useFeatureAccessible` でラップ（隠蔽継続）

### 3.3 ❌ 解放不可（backend / 周辺実装待ち）

#### アジェンダ全般

待ち: `ilink-ai-backend` Step 2 — `GET /api/v1/interview-config/{job_code}` 実装、`DialogueManager._resolve_interview_config()` 実装。詳細は `.claude/work/20260421-agenda-feature-status.md`（PR #1184）。

- [ ] `ilink-ai-backend` Step 2 完了
- [ ] サイドバーのアジェンダタブ（`job-detail-sidebar.tsx` L56）のガード除去

#### ムービーセミナー一式

- [ ] backend 側の対応完了
- [ ] `/movie-seminar/**` の page-level ガード除去（5ページ）

## 4. 段階的解放プラン

各 PR がマージされたらチェックを入れる。

- [ ] **PR #1206** 解放状況の文書化（本ドキュメント）
- [ ] **PR #1207** 募集一覧の作成/複製/削除 + 編集の基本項目 + 差し戻し のガード除去。`AtsIntegration` セクションは `useFeatureAccessible` で再ラップして隠蔽継続
- [ ] **PR #?** 自動提出設定 UI 配線（`AtsIntegration` の controlled 化、`JobData` 型拡張、`POST /jobs` 受領追加、編集時初期値展開）
- [ ] **PR #?** ATS連携セレクトを `Company.ats_integration` からの read-only 表示に変更
- [ ] **PR #?** 自動提出 + ATS セクションの隠蔽解除（前2件マージ後）
- [ ] **PR #?** アジェンダのガード解除（`ilink-ai-backend` Step 2 完了後）
- [ ] **PR #?** ムービーセミナーのガード解除（backend 反映完了後）

## 5. 関連ドキュメント

- `services/company-web/docs/requirements/20260204-auto-submission-settings-requirements.md` — 自動提出設定 要件
- `.claude/work/20260421-agenda-feature-status.md` — アジェンダ Step 2 残対応
- `ilink-frontend/docs/requirements/20260204-interview-flow-settings-requirements.md` — アジェンダ要件正本（参考）
