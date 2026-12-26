---
name: backmerge
description: main ブランチの変更を release/* ブランチへ日付順に連鎖マージしてリモートに push するスキル。`sh/backmerge.sh` が連鎖・push・コンフリクト検知を一括実行する。「/backmerge」コマンドで手動呼び出し。「バックマージ」「backmerge」「release ブランチへ main を反映」「リリースブランチ連鎖マージ」等で発動。
allowed-tools: Bash(git status), Bash(git branch:*), Bash(git log:*), Bash(bash .claude/skills/backmerge/sh/backmerge.sh:*)
---

# backmerge

`main` の変更を `release/*` ブランチへ**日付順に連鎖マージ**し、進んだブランチだけ push する。

```
main → release/YYYYMMDD(最古) → release/YYYYMMDD → ... → release/YYYYMMDD(最新)
```

- 連鎖の起点は `origin/main`（ローカル main が遅れていても安全）
- 2 番目以降は**直前の release ブランチ**をマージ元にする
- 連鎖の性質上、途中でコンフリクトが出たらそこで停止し、以降は未処理になる

手続きは決定的なため `sh/backmerge.sh` に集約し、このスキルは実行と結果の報告・
コンフリクト時の案内に専念する。

## GitHub Actions による自動実行

`.github/workflows/backmerge.yaml` が、`main` / `release/**` への push のたびに同じ `sh/backmerge.sh` を実行する。
コンフリクトの無い backmerge は手で実行しなくてよい。
`GITHUB_TOKEN` による push では `test.yaml` が起動しないため、push したブランチのうち `test.yaml` の対象パスに差分があるものは、
ワークフローが `test.yaml` を手動起動（workflow_dispatch）する。起動・スキップしたブランチは job summary に出る。
このワークフロー自体が失敗したとき（コンフリクト・push の失敗・`test.yaml` の起動失敗など）と、起動した `test.yaml` が失敗したときは、
`notify-release-test-failure.yaml` が Slack（シークレット `SLACK_WEBHOOK_URL` の Incoming Webhook）に通知する。

このスキルを手で実行するのは、ワークフローが失敗したとき。

- **コンフリクト**: 自動解決はせず、連鎖を止めてジョブが失敗する。衝突したブランチ・ファイルと未処理のブランチは
  job summary に出る。手元でこのスキルを実行し、下記「コンフリクト時」の手順で解決する
- **push の失敗**: 理由はジョブのログに出る
- **`test.yaml` の起動失敗**: backmerge 自体は完了しているので、手元でこのスキルを実行しても何も起きず、`test.yaml` も起動しない。
  job summary の「起動失敗」に出たブランチごとに `gh workflow run test.yaml --ref <branch>` を手で実行する

## 手順

### 1. 前提を確認する

```bash
git status
```

追跡ファイルに未コミットの変更があるとスクリプトが中断する。先にコミットするか stash する。

### 2. スクリプトで実行する

```bash
bash .claude/skills/backmerge/sh/backmerge.sh
```

スクリプトが以下を実行する:

1. リモート同期（`git fetch --prune`）と、main にマージ済みで**リモートに存在しない**ローカル `release/*` の掃除
2. `origin/release/*` を日付順に列挙
3. 連鎖マージ（各ブランチで `git pull` → 直前ブランチ / `origin/main` を merge）
4. `origin` より進んでいるブランチのみ push（no-op push を避ける）
5. 元のブランチへ復帰し、結果をレポート

### 3. 結果を報告する

スクリプトの出力（push 済み / 差分なし の一覧）をユーザーに報告する。

## 終了コードと Claude の対応

| 終了コード | 意味 | Claude の対応 |
|---|---|---|
| `0` | 正常終了（マージ・push 完了、または取り込む差分なし） | 結果レポートをユーザーへ報告する |
| `1` | 前提エラー（git 外 / 未コミット変更あり / detached HEAD / push 失敗 等） | 原因を伝え、解消方法を案内する |
| `3` | **コンフリクトで連鎖を中断**（マージ進行中の状態で停止） | 下記の選択肢を提示し、**自動解決はしない** |

### コンフリクト時（終了コード `3`）

スクリプトはコンフリクトしたブランチ上でマージ進行中のまま停止する。ユーザーに選択肢を提示する:

- **解決して継続**: 手動で解決 → `git add <files>` → `git commit --no-edit` → `git push origin <branch>`
  → 再度 `backmerge.sh` を実行（**冪等**なので続きから進む）
- **中止**: `git merge --abort` して元のブランチへ戻る

コンフリクトしたブランチ以降は未処理である旨も併せて伝える。

## ガードレール

- `main` へは変更を加えない（読み取りのみ）
- **コンフリクトを自動解決しない**（`ours` / `theirs` 戦略の自動適用は禁止）
- `git push --force` / `git reset --hard` は使わない
- push は `origin` より進んでいる場合のみ

## 環境変数（任意）

| 変数 | 既定 | 用途 |
|---|---|---|
| `MAIN_BRANCH` | `main` | マージ元の main ブランチ名 |
| `REMOTE` | `origin` | リモート名 |

## ファイル構成

```
.claude/skills/backmerge/
├── SKILL.md                              # 本ファイル（判断・使い方）
└── sh/
    ├── backmerge.sh                      # 連鎖バックマージ本体
    └── cleanup-stale-release-branches.sh # リモート同期 + stale ローカル release/* 掃除
```
