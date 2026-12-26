---
allowed-tools: Bash(git status), Bash(git diff:*), Bash(git log:*), Bash(git branch:*), Bash(git show:*), Bash(gh pr view:*), Bash(gh pr diff:*), Read, Glob
description: 現在のブランチの差分をレビューする
---

# コードレビュー

現在のブランチとベースブランチ（main）との差分をレビューします。

## 1. PRの確認とベースブランチの特定

```bash
# 現在のブランチに関連するPRを確認
gh pr view --json title,body,state,baseRefName,headRefName,additions,deletions,changedFiles,url 2>/dev/null || echo "PRなし"

# ベースブランチを特定（PRから取得、なければorigin/HEAD、最終フォールバックはmain）
BASE_BRANCH=$(gh pr view --json baseRefName -q '.baseRefName' 2>/dev/null || git symbolic-ref refs/remotes/origin/HEAD 2>/dev/null | sed 's@^refs/remotes/origin/@@' || echo "main")
```

- PRが存在する場合 → PRの概要とベースブランチを把握
- PRが存在しない場合 → ローカルの差分をレビュー対象とし、デフォルトブランチをベースとする

## 2. 差分の確認

```bash
# 現在のブランチを確認
git branch --show-current

# gitステータスを確認
git status

# ベースブランチとの差分があるコミット一覧
git log ${BASE_BRANCH}..HEAD --oneline

# ベースブランチとの差分を取得（ファイル一覧）
git diff ${BASE_BRANCH}...HEAD --stat

# ベースブランチとの差分を取得（詳細）
git diff ${BASE_BRANCH}...HEAD
```

差分が大きい場合は、ファイルごとに分割して確認：

```bash
git diff ${BASE_BRANCH}...HEAD -- path/to/file
```

## 3. 該当スキルの読み込み（必須）

**差分を確認した後、レビューを開始する前に、変更内容に該当するスキルファイルを必ず読み込む。**

規約を知らなければ、規約に準拠しているかレビューできない。「たぶん知っている」で省略しない。

| 変更内容 | 読み込むファイル |
|---------|----------------|
| コンポーネント・hooks | `.claude/skills/frontend/SKILL.md`, `conventions.md` |
| テストコード | `.claude/skills/frontend/testing.md` |
| DB・Prisma | `.claude/skills/schema-sync/SKILL.md`, `.claude/skills/nextjs-api/conventions.md`（Prisma クエリ規約） |

```bash
# 例: フロントエンドの変更をレビューする場合
# Glob で該当スキルのファイル一覧を確認し、Read で読み込む
```

該当スキルに `lessons-learned.md` がある場合はそれも読み、過去の教訓に違反していないか確認する。

## 4. レビュー観点

以下の観点でコードをレビューする。

### チェック項目
- [ ] ディレクトリ構造・アーキテクチャ
- [ ] ファイル命名規約
- [ ] TypeScript規約
- [ ] Reactコンポーネント規約
- [ ] Hooks規約（テスト必須）
- [ ] Styling規約（Tailwind CSS、デザイントークン）
- [ ] Storybook規約
- [ ] エラーハンドリング・アクセシビリティ
- [ ] セキュリティ

### 変更理由の混ざり

差分の変更理由が 1 つかを、[pr-splitting.md](../skills/pr/pr-splitting.md) の「1.2 機能単位で切る」に照らして確認する。
混ざっていたら「改善が必要な点」に、どの変更が別理由かと分け方を書く。

## 5. 仕様照合

差分が work（`.claude/work/` の作業文書）の仕様どおりかを確かめる。§4 の規約レビューとは別に行い、結果も別の欄に出す。

### 照合する work を探す

次の順で探す。

1. コマンドの引数 `$ARGUMENTS` で渡されたパス（PR 作成前のセルフレビューで使う）
2. PR 本文の「仕様」欄（§1 で取得した body）

どちらも無い、または「なし」なら仕様照合を飛ばし、結果の「仕様照合」欄に「照合なし」と書く。

見つかった work は型（research / discussion / plan / bug）を問わず全部読み、全部を照合する。

### 照合の仕方

| 型 | 照合する内容 |
|---|---|
| plan | §設計・§TODO の項目 |
| discussion | §一覧で「決定」になっている論点 |
| research / bug | 記載内容 |

- plan・discussion は項目ごとに「実装済み／未実装」を判定する。差分のうち work のどの項目にも当たらない変更は「work にない変更」として挙げる
- research・bug は記載内容と差分の食い違いがあれば挙げる

## 6. レビュー結果の出力

レビュー結果を以下の形式で報告：

### 総合評価
- 承認（Approve）: 問題なし、マージ可能
- 要修正（Request Changes）: 修正が必要
- コメント（Comment）: 議論が必要

### 概要
- 変更の目的と概要を簡潔に説明

### 改善が必要な点
各項目について：
- **ファイル**: `path/to/file:行番号`
- **問題**: 問題の説明
- **推奨**: 改善案

### 仕様照合
- 照合した work のパス（照合しなかった場合は「照合なし」）
- plan・discussion の項目ごとの結果:

| work | 項目 | 結果 |
|---|---|---|
| `plan/YYYY/YYYYMMDD-slug.md` | §TODO Step 1: 〜 | 実装済み／未実装／work にない変更 |

- research・bug との食い違い（無ければ「なし」）

### 質問・確認事項
- 意図が不明な実装について質問

## ガイドライン

- 建設的なフィードバックを心がける
- 「なぜ」問題なのかを説明する
- 具体的な改善案を提示する
- 些細なスタイルの問題より、ロジックや設計に注目する
- 良い実装は積極的に褒める
