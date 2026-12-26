---
name: commit-push
description: 指定ファイルをコミットしてリモートに push するスキル。format → 選択的 add → commit → push → PR 表示の手続きとガードレール（add -A 拒否・ステージ済み混入中断・main 直コミット中断）を `sh/commit-push.sh` が一括実行する。「/cm」コマンドで手動呼び出し。「コミットして」「コミットしてプッシュ」「変更を push して」等で発動。
allowed-tools: Bash(git status), Bash(git diff:*), Bash(git log:*), Bash(bash .claude/skills/commit-push/sh/commit-push.sh:*)
---

# commit-push

指定したファイルをコミットしてリモートにプッシュする。
手続きとガードレールは決定的なため `sh/commit-push.sh` に集約し、
このスキルは「何を・どんなメッセージでコミットするか」の判断に専念する。

## 手順

### 1. 差分を確認して対象ファイルを決める

```bash
git status
git diff
git log --oneline -10   # メッセージのスタイル参考
```

- ユーザーが具体的なファイルを指定した場合は**そのファイルのみ**を対象にする
- 一時ファイル・無関係な変更・機密ファイル（`.env` 等）は含めない
- パスは**リポジトリルートからの相対パス**で指定する（例: `services/company-web/src/...`）

### 2. コミットメッセージを決める

- 日本語・簡潔（50〜70文字程度）
- 「何を」ではなく「なぜ」に焦点。動詞で始める（追加 / 修正 / 更新 / リファクタリング / 削除）
- 関連 issue があれば `#番号` を参照
- 共同著者表記・ツール帰属は書かない

例:
- `面接回数制限のエッジケース処理を修正`
- `募集設定用の企業境界チェックを追加`

### 3. スクリプトで実行

```bash
bash .claude/skills/commit-push/sh/commit-push.sh -m "<コミットメッセージ>" <file> [<file> ...]
```

スクリプトが「format → 指定ファイルのみ add → commit → push → PR 表示」を決定的に実行する。
挙動の仕様はスクリプト本体のヘッダコメントを参照（実装が真実）。

**特殊文字を含むパス**（`[session_id]` / `(entry)` 等）はシングルクォートで囲む:

```bash
bash .claude/skills/commit-push/sh/commit-push.sh -m "メッセージ" \
  'services/company-web/src/app/(entry)/jobs/[jobCode]/page.tsx'
```

## 終了コードと Claude の対応

| 終了コード | 意味 | Claude の対応 |
|---|---|---|
| `0` | コミット & push 完了 | スクリプトが表示したコミット・PR 情報をユーザーへ報告する |
| 非`0` | 中断（引数不備・ステージ済み混入・保護ブランチ・git 失敗 等） | エラー内容を伝え、解消方法（ステージ解除・ブランチ作成 等）を案内する |

## ガードレール（スクリプトが強制）

- `git add -A` / `git add .` / `-A` / `--all` は拒否（引数で渡しても弾く）
- **実行前にステージ済みの変更が残っていたら中断**（指定ファイル以外の巻き込み防止。先にコミットするか `git restore --staged` で外す）
- `main` / `master` への直コミットは中断（意図的なら `--allow-main`）。detached HEAD も中断
- `--no-verify` / `git push --force` / `git reset --hard` は使わない
- 1 コミット = 1 論理変更。大きい変更は複数コミットに分割を検討する
- pre-commit フックでエラーが出たら、修正して**新しいコミット**を作る（`--amend` しない）

## モノレポでのフォーマット

リポジトリルートに npm scripts は無い。`services/company-web/` 配下の変更が対象に含まれる場合のみ、
そのディレクトリで `pnpm run format` を実行する。`services/external-api/`（Python）の整形チェックは
lefthook / CI が担当するため、このスクリプトでは実行しない。

## ファイル構成

```
.claude/skills/commit-push/
├── SKILL.md              # 本ファイル（判断・使い方）
└── sh/
    └── commit-push.sh    # コミット & プッシュ本体（仕様はヘッダコメント参照）
```
