---
allowed-tools: Bash(pwd), Bash(git rev-parse:*), Bash(git status), Bash(git fetch:*), Bash(git branch:*), Bash(git checkout:*), Bash(git merge *), Bash(git merge:*), Bash(git push:*), Bash(git pull:*), Bash(git add:*), Bash(git diff:*), Bash(git log:*), Bash(gh pr view:*), Read, Glob, Grep
description: PRブランチにmainをマージしてコンフリクトを解決する
---

# PR ブランチへの main マージ & コンフリクト解決

PRブランチに `origin/main` をマージし、コンフリクトが発生した場合は内容を分析して解決します。

**引数**: `$ARGUMENTS` — PR番号またはPR URL

## 1. 事前確認

作業ディレクトリとgitの状態を確認：

```bash
# 現在のディレクトリを確認
pwd

# gitリポジトリのルートを確認
git rev-parse --show-toplevel

# 現在のブランチを記録（作業完了後に戻るため）
git branch --show-current

# 未コミットの変更があるか確認
git status --porcelain
```

**重要**: 未コミットの変更がある場合は、stashするか先にコミットするよう促し、処理を中断する。

## 2. PR情報の取得

```bash
gh pr view $ARGUMENTS --json headRefName,state,title,number,url
```

以下を確認：
- PRがオープン状態であること（closedやmergedの場合は警告して中断）
- ブランチ名（`headRefName`）を取得

取得した情報をユーザーに報告：
- PR番号、タイトル、ブランチ名を表示
- mainマージを実行する旨を伝える

## 3. リモート最新情報の取得とブランチ準備

```bash
# リモートの最新情報を取得
git fetch origin

# PRブランチにチェックアウト
git checkout <branch-name>

# リモートの最新を取得
git pull origin <branch-name>
```

**重要**: mainブランチにはcheckoutしない。`origin/main` を直接マージする。

## 4. mainマージの実行

```bash
git merge origin/main --no-edit
```

### コンフリクトなしの場合

マージが成功した場合は、**ステップ6（プッシュ前確認）** に進む。

### コンフリクト発生時の場合

**ステップ5（コンフリクト解決）** に進む。

## 5. コンフリクト解決

### 5-1. コンフリクトファイルの一覧取得

```bash
git diff --name-only --diff-filter=U
```

コンフリクトしているファイルの一覧をユーザーに報告する。

### 5-2. 各ファイルの分析と解決

コンフリクトファイルを1つずつ処理する。各ファイルについて：

1. **Readツールでファイル全体を読み込む**（コンフリクトマーカーを含む状態）
2. **両ブランチの変更意図を分析する**:
   - `<<<<<<< HEAD` 側: PRブランチの変更
   - `=======` 以降 `>>>>>>> origin/main` 側: mainブランチの変更
3. **必要に応じて追加調査する**:
   - `git log --oneline -5 origin/main -- <file>` でmain側の変更履歴を確認
   - `git log --oneline -5 HEAD -- <file>` でPRブランチ側の変更履歴を確認
   - Grep/Globで関連ファイルの依存関係を確認

### 5-3. 解決方針の判断

コンフリクトの種類に応じて対応を分ける：

#### 自動解決可能（解決内容を報告のみ）

以下のケースは解決してユーザーに報告する：
- **import文の追加**: 両方のimportを統合（重複除去、アルファベット順ソート）
- **隣接行の独立した変更**: 両方の変更が互いに影響しない場合、両方を採用
- **コメントやフォーマットの差異**: より新しい・適切な方を採用

#### ユーザー確認が必要

以下のケースは解決案を提示し、ユーザーの承認を得てから解決する：
- **同一ロジックの競合**: 同じ関数・条件分岐・処理フローに対する異なる変更
- **型定義・インターフェースの変更**: TypeScriptの型、Prismaスキーマなど
- **設定ファイルの競合**: `tsconfig.json`, `package.json`, `tailwind.config.*` など
- **テストの競合**: テストケースの追加・変更が競合する場合

#### lock系ファイル

`package-lock.json`, `yarn.lock`, `pnpm-lock.yaml` などのlockファイル：
- main側を採用する案をユーザーに提案する
- 承認されたら main側を採用し、マージ後に `pnpm install` の実行を推奨する

### 5-4. 解決の適用

各ファイルの解決後：

```bash
# 解決済みファイルをステージング
git add <resolved-file>
```

すべてのコンフリクトを解決したら：

```bash
# マージコミットを完了
git commit --no-edit
```

## 6. プッシュ前確認

マージ結果をユーザーに報告し、プッシュの承認を求める：

```bash
# マージコミットの内容を確認
git log --oneline -3

# mainとの差分ファイル一覧
git diff --stat origin/main
```

報告内容：
- マージが成功したこと（コンフリクトがあった場合は解決内容のサマリー）
- コミットログ
- プッシュしてよいかの確認

**重要**: ユーザーの承認なしにプッシュしない。

## 7. プッシュと後処理

ユーザーの承認後：

```bash
# リモートにプッシュ
git push origin <branch-name>

# 元のブランチに戻る
git checkout <original-branch>
```

## 8. 結果レポート

処理完了後、以下を報告：

- **PR情報**: PR番号、タイトル、URL
- **マージ結果**: 成功 / コンフリクト解決済み
- **コンフリクト解決の詳細**（該当する場合）:
  - 自動解決したファイルと内容
  - ユーザー確認を経て解決したファイルと内容
- **プッシュ結果**: 成功 / 失敗

## ガイドライン

- mainブランチにはcheckoutしない（`origin/main` を直接マージ）
- コンフリクト解決は内容を理解した上で行う（機械的に片方を選ばない）
- 解決内容はすべてユーザーに報告する
- プッシュ前に必ずユーザーの承認を得る
- 処理中はどのステップにいるか逐次報告する

## 禁止事項

- `git push --force` の使用
- `git reset --hard` の使用
- mainブランチへのcheckoutや変更
- `--ours` / `--theirs` の無条件適用（ユーザー承認なしに片方を全採用しない）
- コンフリクトマーカー（`<<<<<<<`, `=======`, `>>>>>>>`）が残った状態でのコミット
- コンフリクト内容を確認せずに解決すること
