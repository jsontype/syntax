# 2026-02-07 本日のWork

## 進捗確認

以下のコマンドで本日の関連issue・PRのステータスを一括確認できる。

**現在の進捗率: 2/20 件完了 (10%)**
- CLOSED: #570 (マージ済み), #635 (8件に分割), #644 (PR #643)
- OPEN: #571, #572, #573, #574, #575, #593, #596, #597, #633, #636, #637, #645, #646, #647, #648, #649, #650, #651
- PRレビュー待ち: #581(→#574), #582(→#575), #601(→#596), #602(→#597)

```bash
# issue ステータス一括確認
gh issue list --repo jsontyper/ilink --state all --limit 200 --json number,title,state --jq '.[] | select(.number == 570 or .number == 571 or .number == 572 or .number == 573 or .number == 574 or .number == 575 or .number == 593 or .number == 596 or .number == 597 or .number == 633 or .number == 644 or .number == 645 or .number == 646 or .number == 647 or .number == 648 or .number == 649 or .number == 650 or .number == 651 or .number == 636 or .number == 637) | "  \(.state)\t#\(.number)\t\(.title)"' | sort

# 関連PR ステータス一括確認
gh pr list --repo jsontyper/ilink --state all --json number,title,state,reviewDecision --jq '.[] | select(.number == 578 or .number == 581 or .number == 582 or .number == 601 or .number == 602) | "  \(.state)\t#\(.number)\t[review: \(.reviewDecision)]\t\(.title)"' | sort
```

---

## 概要

AI面接企業管理画面の各機能について、既存issueの消化・PRレビューと新規issueの対応を行う。

---

## A. 既存issueの消化・PRレビュー

### 募集一覧 (#613)

| # | issue | PR | 対応 | 状態 |
|---|-------|----|------|------|
| #571 | メニューの表示（3点リーダー → 複製・削除ボタン） | — | 実装 | [ ] |
| #572 | 削除時の削除モーダル表示 | — | 実装 | [ ] |
| #573 | 削除・複製時の完了トースト | — | 実装 | [ ] |
| #574 | 削除時のhooks→バックエンド処理 | PR #581 | レビュー＆マージ | [ ] |
| #575 | 複製時のhooks→バックエンド処理 | PR #582 | レビュー＆マージ | [ ] |

### 新規募集作成・編集 (#611)

| # | issue | PR | 対応 | 状態 |
|---|-------|----|------|------|
| #570 | 新規募集作成ページの追加 | PR #578 | マージ済み | [x] |

### アジェンダ編集画面 (#591)

| # | issue | PR | 対応 | 状態 |
|---|-------|----|------|------|
| #596 | 保存・キャンセル動作の実装 | PR #601 | レビュー | [ ] |
| #597 | Hooks・API連携の実装 | PR #602 | レビュー | [ ] |

---

## B. 新規issue（作成済み 4件）

### ~~1. 募集編集画面：API繋ぎこみの確認・保存操作の動作確認~~ → 不要

> PR #578 マージ済み。POST API、共通フォーム（JobForm）、共通hook（useJob）が全てmainに入っている。

### 2. #633 ヘッダー：NavigationHeaderのサーバーコンポーネント化

- **親issue**: #618 (共通ヘッダー) ← sub-issue紐付け済み
- **内容**: `'use client'`削除、`companyName`をprops受け取りに変更、使用箇所3箇所の修正
- **対象ファイル**:
  - `src/components/features/navigation-header/navigation-header.tsx`
  - `src/app/(entry)/jobs/[jobCode]/dashboard/layout.tsx`
  - `src/components/contents/job-list/job-list.tsx`
  - `src/components/contents/job-edit/job-edit.tsx`

### 3. ~~#635~~ → 5件に分割済み（親: #619 アジェンダプレビュー）

| # | タイトル | 内容 |
|---|---------|------|
| #649 | 既存コンポーネントの精査 | ilink-frontend側の流用可能コンポーネント特定 |
| #650 | sync-ilink-frontend.shでの同期 | スキーマ・共有型定義の最新化 |
| #644 | プレビュー画面コンポーネントの作成 | UI仮実装（ダミーデータ表示） |
| #645 | データ取得hooksの作成 | hooks雛形＋ダミーデータ返却 |
| #646 | バックエンドAPIルートの作成 | external-api側のエンドポイント実装 |
| #647 | OpenAPI型定義の取り込み | `npm run generate-api` で型再生成 |
| #648 | hooksとAPIの繋ぎこみ | ダミー→実API接続 |
| #651 | プレビューページの作成 | page.tsx・ルーティング設定 |

### 4. #636 面談ログ一覧：ドロワー（サイド画面）の移植

- **親issue**: #614 (面談ログ 一覧) ← sub-issue紐付け済み
- **内容**: 現在応募者一覧(applicants.tsx)にあるDrawer表示ロジックを面談ログ一覧(interview-logs.tsx)側に移動
- **対象ファイル**:
  - `src/components/contents/applicants/applicants.tsx` (ドロワー削除)
  - `src/components/contents/interview-logs/interview-logs.tsx` (ドロワー追加)

### 5. #637 応募者一覧：ATS設定による表示切り替え

- **親issue**: #615 (応募者一覧) ← sub-issue紐付け済み
- **内容**: ATS設定有無に応じたUI表示の条件分岐を追加

---

## 参考情報

### 現在のオープンPR一覧（関連のみ）

| PR | タイトル | ブランチ | 状態 |
|----|---------|---------|------|
| #602 | feat: implement agenda hooks and API integration | claude/issue-597-20260206-2204 | open |
| #601 | feat(agenda): implement save/cancel functionality | claude/issue-596-20260206-2204 | open |
| #582 | feat: Add job duplication with hooks-based deletion | claude/issue-575-20260205-0355 | open |
| #581 | feat: 募集一覧の削除機能をhooks経由で実装 | claude/issue-574-20260205-0355 | open |
| #578 | feat: implement new job creation page | claude/issue-570-20260205-0329 | **merged** |
| #564 | セクションマスターAPIのエンドポイントリネーム | fix/rename-interview-section-masters-endpoint | open |

### 親issueマップ（Iteration 24）

| 親issue | タイトル | 子issue数 |
|---------|---------|-----------|
| #613 | 募集一覧 | 5件 (#571-#575) |
| #611 | 新規募集作成・募集編集 | 1件 (#570) |
| #591 | アジェンダ (編集画面) | 3件OPEN (#593, #596, #597) + 3件CLOSED |
| #618 | (共通) ヘッダー | 1件 (#633) |
| #619 | アジェンダ (プレビュー) | 8件 (#644-#651) ※#635は分割CLOSEd |
| #614 | 面談ログ (一覧) | 1件 (#636) |
| #615 | 応募者一覧 | 1件 (#637) |
| #612 | 面談ログ (サイド画面) | 0件 |
| #616 | アジェンダ (テンプレート作成) | 0件 |
| #620 | アジェンダ (テンプレート選択) | 0件 |
