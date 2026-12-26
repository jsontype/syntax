# 塩尻市レポート セクションのデフォルト表示化 実装計画

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** city-shiojiri（塩尻市）の企業レポートの各セクション内容をデフォルト表示（コンピテンシー評価表＋要約等）に戻し、評価表を表示する。

**Architecture:** フロントエンド（services/company-web）のみの変更。`CompanySectionReport` に渡している `companyCode="city-shiojiri"` を外すことで、デフォルトの `SectionSummaryReport`（評価表あり）が使われるようにする。あわせて未使用になる city-shiojiri 専用セクションコンポーネントと `get-company-component` の登録を削除する。ページ枠（見出し・タブ・動画連携）は変更しない。

**Tech Stack:** Next.js 16 (App Router), React 19, TypeScript 5, jsontyper-component

> **補足（TDD非適用の理由）:** 本変更は既存コンポーネントの削除・分岐解除が中心で、変更対象（`get-company-component.ts`・`custom-report-city-shiojiri.tsx`）には既存のユニットテスト/Storybookが無い。新規テスト追加は YAGNI のため行わず、検証は型チェック・lint・実画面での目視確認とする（既存パターンに準拠）。

> **コミット方針（重要）:** 本リポジトリのルール（CLAUDE.md）では「コミット/プッシュはユーザーが明示的に要求した時のみ」。計画末尾のコミットステップは、ユーザーの実行承認を得てから行う。

---

### Task 0: 作業ブランチの準備

**Files:** なし（git 操作のみ）

- [ ] **Step 1: main から作業ブランチを作成**

現在のブランチ（feature/viewer-only-header-nav）とは別の作業のため、main を起点に新ブランチを切る。

Run:
```bash
git -C /Users/tatsuroide/vh/ilink fetch origin
git -C /Users/tatsuroide/vh/ilink checkout -b feature/city-shiojiri-report-default-section origin/main
```
Expected: 新ブランチ `feature/city-shiojiri-report-default-section` に切り替わる。

- [ ] **Step 2: 設計ドキュメントを新ブランチに取り込む**

設計ドキュメント（`services/company-web/docs/requirements/20260701_city-shiojiri-report-default-section.md`）と本計画（`.claude/work/20260701-city-shiojiri-report-default-section.md`）が新ブランチ上に存在することを確認する。無ければ作業ツリーから取り込む。

Run:
```bash
ls services/company-web/docs/requirements/20260701_city-shiojiri-report-default-section.md .claude/work/20260701-city-shiojiri-report-default-section.md
```
Expected: 両ファイルが存在する。

---

### Task 1: `CompanySectionReport` から `companyCode="city-shiojiri"` を外す

**Files:**
- Modify: `services/company-web/src/components/features/company-report/custom/city-shiojiri/custom-report-city-shiojiri.tsx`（78-86行付近）

- [ ] **Step 1: companyCode 指定を削除**

変更前（78-86行付近）:
```tsx
{tabs.map((tab) => (
  <CompanySectionReport
    key={tab}
    sessionId={sessionId}
    sectionName={tab}
    companyCode="city-shiojiri"
  />
))}
```

変更後:
```tsx
{tabs.map((tab) => (
  <CompanySectionReport key={tab} sessionId={sessionId} sectionName={tab} />
))}
```

これにより `CompanySectionReport` は `companyCode` 未指定となり、`isComponentLoading` が `false`、`CustomComponent` が `null` のままデフォルトの `SectionSummaryReport` を使用する。

- [ ] **Step 2: 型チェックで参照崩れがないことを確認**

Run: `cd services/company-web && npm run type-check`
Expected: エラーなし（`companyCode` は任意 prop のため削除しても型エラーは出ない）。

---

### Task 2: `get-company-component.ts` から city-shiojiri の登録を削除

**Files:**
- Modify: `services/company-web/src/components/shared/section-summary-report/get-company-component.ts`

- [ ] **Step 1: `getCityShiojiriComponent` 関数を削除**

以下の関数定義（インポート部直後にある）を丸ごと削除する:
```ts
const getCityShiojiriComponent = async (): Promise<ComponentType<SectionSummaryReportProps>> => {
  const { SectionCustomSummaryReportCityShioji } = await import('./custom/city-shiojiri');
  return SectionCustomSummaryReportCityShioji;
};
```

- [ ] **Step 2: switch 文の city-shiojiri ケースを削除**

`getCompanyComponent` の switch から以下を削除する:
```ts
    case 'city-shiojiri':
      return getCityShiojiriComponent();
```
削除後、city-shiojiri は `default:` に落ち、`null` が返る（＝デフォルトの `SectionSummaryReport` が使われる）。

- [ ] **Step 3: 型チェック**

Run: `cd services/company-web && npm run type-check`
Expected: エラーなし。

---

### Task 3: 未使用の city-shiojiri 専用セクションコンポーネントを削除

**Files:**
- Delete: `services/company-web/src/components/shared/section-summary-report/custom/city-shiojiri/section-custom-summary-report-city-shiojiri.tsx`
- Delete: `services/company-web/src/components/shared/section-summary-report/custom/city-shiojiri/index.ts`

- [ ] **Step 1: ディレクトリを削除**

Run:
```bash
rm -r services/company-web/src/components/shared/section-summary-report/custom/city-shiojiri
```

- [ ] **Step 2: 参照が残っていないことを確認**

Run:
```bash
cd services/company-web && grep -rn "SectionCustomSummaryReportCityShioji\|section-summary-report/custom/city-shiojiri" src
```
Expected: 出力なし（参照ゼロ）。

---

### Task 4: 検証

**Files:** なし（コマンド実行のみ）

- [ ] **Step 1: フォーマット（最優先）**

Run: `cd services/company-web && npm run format`
Expected: 変更ファイルが整形される。

- [ ] **Step 2: 型チェック**

Run: `cd services/company-web && npm run type-check`
Expected: エラーなし。

- [ ] **Step 3: Lint**

Run: `cd services/company-web && npm run lint`
Expected: エラーなし。

- [ ] **Step 4: テスト（回帰確認）**

Run: `cd services/company-web && npx vitest run`
Expected: 既存テストがすべてパス（本変更対象に直接のテストは無いが、全体の回帰がないことを確認）。

- [ ] **Step 5: 開発サーバーで目視確認**

Run: `cd services/company-web && npm run dev`
塩尻市レポート（`/company-report/custom/city-shiojiri/<sessionId>?company_code=city-shiojiri&job_code=...`、および管理画面ダッシュボードのドロワー）を開く。
Expected: 各セクションに評価表（具体性・評価軸）がデータ付きで表示される。要約・追加見極め内容・よかった点・選考基本情報も表示される。「発言からの印象」は消える。

> ローカルで実データ表示が難しい場合は、ステージングへデプロイ後に同様の目視確認を行う。

---

### Task 5: コミット（ユーザーの実行承認後に実施）

**Files:** なし（git 操作のみ）

- [ ] **Step 1: 変更ファイルを明示指定して add（`git add .` は禁止）**

Run:
```bash
git -C /Users/tatsuroide/vh/ilink add \
  services/company-web/src/components/features/company-report/custom/city-shiojiri/custom-report-city-shiojiri.tsx \
  services/company-web/src/components/shared/section-summary-report/get-company-component.ts \
  services/company-web/docs/requirements/20260701_city-shiojiri-report-default-section.md
git -C /Users/tatsuroide/vh/ilink add -A services/company-web/src/components/shared/section-summary-report/custom/city-shiojiri
```
（最後の `add -A <path>` は削除されたディレクトリのステージング用。対象パスを限定しているため `git add .` には当たらない。）

- [ ] **Step 2: コミット**

Run:
```bash
git -C /Users/tatsuroide/vh/ilink commit -m "fix(company-web): 塩尻市レポートのセクションをデフォルト表示に戻し評価表を表示" \
  --trailer "Reported-by:塩尻市"
```
Expected: lefthook の pre-commit（lint/format）が通り、コミットが作成される。

- [ ] **Step 3: プッシュ（ユーザー承認後）**

Run:
```bash
git -C /Users/tatsuroide/vh/ilink push -u origin feature/city-shiojiri-report-default-section
```

---

## Self-Review

- **Spec coverage:** 設計ドキュメントの「変更内容」3項目（companyCode削除／get-company-component削除／ディレクトリ削除）はそれぞれ Task 1／Task 2／Task 3 に対応。検証（format/type-check/lint/目視）は Task 4 に対応。✓
- **Placeholder scan:** TBD/TODO・曖昧な指示なし。各コードステップに実コードを記載。✓
- **Type consistency:** `companyCode` は `CompanySectionReportProps` の任意 prop、`getCityShiojiriComponent` / `SectionCustomSummaryReportCityShioji` の削除は参照元（switch・custom/city-shiojiri のみ）と整合。✓
- **スコープ:** `console.log` の除去はスコープ外として除外（設計ドキュメントに明記済み）。✓
