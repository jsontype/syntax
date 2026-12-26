---
name: cleanup-branches
description: マージ / クローズ済み PR のブランチと worktree を片付けるスキル。fetch → PR 状態判定 → worktree remove → ブランチ削除の手続きと保護条件（main / release/* / OPEN な PR / PR 無し / 未コミット変更は触らない）を `sh/cleanup-branches.sh` が一括実行する。origin のどこにも無いコミットを持つブランチは `--discard-local` で削除する。「/cleanup-branches」コマンドで手動呼び出し。「マージしました」「PR をクローズしました」「ブランチを消して」「worktree を片付けて」「already checked out で checkout できない」等で発動。
allowed-tools: Bash(git worktree list:*), Bash(git status), Bash(git branch:*), Bash(gh pr list:*), Bash(gh pr view:*), Bash(bash .claude/skills/cleanup-branches/sh/cleanup-branches.sh:*)
---

# cleanup-branches

マージ / クローズ済みの PR に対応する **worktree とローカルブランチ** を片付ける。
判定条件と保護条件は決定的なため `sh/cleanup-branches.sh` に集約し、
このスキルは「いつ実行するか」「削除後に何を直すか」の判断に専念する。

worktree の放置は「ブランチを掴んだままユーザーの `git checkout` が `already checked out` で失敗する」形で
実害が出る。ルールとして書くだけでは守れないことが実証済みのため、手続きをスクリプトに固定している。

## 手順

### 1. 対象を確認する（削除しない）

```bash
bash .claude/skills/cleanup-branches/sh/cleanup-branches.sh --dry-run
```

削除対象と、スキップされる対象とその理由が一覧で出る。
ユーザーが「消して」と明示している場合はこの確認を省いて 2 に進んでよい。

### 2. 実行する

```bash
bash .claude/skills/cleanup-branches/sh/cleanup-branches.sh
```

`git fetch --prune` → PR 状態の判定 → `git worktree remove` → `git branch -d` を順に実行し、
最後に「削除した worktree / 削除したブランチ / スキップした対象と理由」を出す。

main に入っていないブランチも、`release/*` 等 origin のどこかに取り込まれていれば
upstream をそこへ向けて `-d` する（`-D` は使わない）。

リモートブランチも消す場合のみ `--remote` を付ける（既定では消さない）。

### 3. サマリをユーザーへ報告する

スキップは失敗ではなく**保護が効いた記録**なので、理由ごとそのまま伝える。
「未コミット変更あり」「-d が拒否」は人間の判断が要るため、対処案（内容確認 / `git pull` 後に再実行）を添える。

## `-d` が拒否するブランチと `--discard-local`

`git branch -d` は「**HEAD か upstream に取り込まれているか**」で判定する。
このリポジトリの流れは feature → `release/YYYYMMDD` → main なので、
**release に入った直後のブランチは main にまだ無く、素の `-d` では消せない**。
スタック PR の枝（base が別の作業ブランチだったもの）も同じ。
`-d` を main 基準でしか試さない運用では、こうしたブランチが片付け対象に挙がりながら
毎回削除に失敗し、ローカルに残り続ける。

そこでスクリプトは、main に無いブランチについて **消しても内容が GitHub に残るか**を調べ、
残るならその ref を upstream に設定してから `-d` する。**取り込みの検証は git 自身が行う**ので、
`-D` は使わない。

| 探す順 | 見つかったときの upstream |
|---|---|
| `origin/main` に取り込まれている | `origin/main` |
| 新しい `release/*` に取り込まれている | その release |
| その他の origin の ref から辿れる（スタックの土台・同名のリモートブランチ） | その ref |
| tip が PR の head と同じ | `refs/pull/<番号>/head`（ブランチを消した後も GitHub に残る） |
| どれにも当たらない | スキップして報告（`--discard-local` のときだけ `-D`） |

`refs/pull/<番号>/head` は GitHub がマージ後もクローズ後も保持するため、ここに残っていれば
`git fetch origin refs/pull/<番号>/head` でいつでも取り戻せる。
`-d` に検証させるために一時的に remote-tracking へ取り込み、片付けの最後に消す。

```
feature/applicant-id-ats [#2720 MERGED] ← origin/release/20260929 に取り込み済み
feature/il-1766-chat-log-api [#1780 MERGED] ← GitHub の pull/1780 に残っている
fix/chat-log-bubble-layout: PR #2533 MERGED（PR の head とも違い、origin のどこにも無いコミット 1 件・
  tip 7c1d0c4b）。捨ててよければ --discard-local を付けて再実行
```

最後のものは「PR がマージされた後にローカルで足したコミットがある」場合に出る。
**消すとそのコミットは GitHub 側にも残らない**ので、中身を確認して捨ててよいか判断してから
`--discard-local` を付ける。マージコミットだけなら失うものは無い。

```bash
bash .claude/skills/cleanup-branches/sh/cleanup-branches.sh --discard-local
```

削除前の SHA を出すので、取り違えたら `git branch <名前> <SHA>` で戻せる（reflog が残っている間）。

**そのブランチをまだ使うなら残す。** 別の OPEN な PR が base にしているブランチは、
`--discard-local` を付けても削除せずスキップする。それ以外の「他でも使う」事情
（これから作り直す・スタックの土台にする等）はスクリプトからは分からないので、
残すべきものがあればユーザーに確認する。

リモートブランチは PR をクローズしても GitHub 側では消えない。残っていれば
サマリに `origin/<branch>` として出るので、不要なら `--remote` を足して消す。

## 「mergeしました」と言われた時の運用

ユーザーからのマージ通知は、後片付けまでを含む依頼として扱う。

1. `git fetch origin main` して、マージされた内容をローカルに反映する（主作業ツリーが `main` なら `git pull`）
2. `bash .claude/skills/cleanup-branches/sh/cleanup-branches.sh` を実行して worktree とブランチを片付ける
3. **マージされた PR を base にしていた依存 PR の base を `main`（またはマージ先）へ付け替える**
   - 対象の洗い出し: `gh pr list --state open --json number,baseRefName,headRefName`
   - 付け替え: `gh pr edit <番号> --base main`
     - このリポジトリでは `gh pr edit` が Projects (classic) 由来のエラーで失敗することがある。
       その場合は `gh api -X PATCH repos/jsontyper/ilink/pulls/<番号> -f base=main` を使う
   - base を付け替えたら差分が正しくなったか `gh pr view <番号> --json baseRefName,mergeable` で確認する
4. 依存 PR に main 取り込みが必要なら、そちらのブランチで `git merge origin/main` する（`git rebase` は使わない）

## 終了コードと Claude の対応

| 終了コード | 意味 | Claude の対応 |
|---|---|---|
| `0` | 正常終了（削除対象 0 件・個別スキップを含む） | サマリをそのまま報告する。スキップ理由は省略しない |
| `1` | 中断（引数不備・`gh` / `jq` 未インストール・git リポジトリ外・`git fetch` 失敗・PR 状態の取得失敗） | エラー内容を伝える。`gh auth status` の確認を案内し、勝手に手動 `git branch -D` へ切り替えない |

## ガードレール（スクリプトが強制）

削除の条件は「**PR が MERGED または CLOSED**」のみ。以下は削除しない。

- `main` / `master` / `release/*`（リリース系は PR の有無に関わらず保護）
- 現在 checkout 中のブランチ / 主作業ツリーで checkout 中のブランチ
- PR が OPEN のブランチ
- **PR が 1 件も存在しないブランチ**（未 push の作業ブランチを消す事故を防ぐ。「未 push だから消してよい」は誤り）
- 未コミット変更を含む worktree（スキップして理由を報告）
- **中に別の worktree を抱えている worktree**（作業用クローンの配下に worktree を並べる形。
  親を消すと内側がまとめて壊れるが、`git worktree remove` はこの入れ子を検知しない）
- origin のどの ref からも辿れないコミットを持つブランチ（`--discard-local` を付けたときだけ削除する）
- 別の OPEN な PR が base にしているブランチ（`--discard-local` を付けても削除しない）

その他:

- `git worktree remove --force` は使わない
- `git branch -D` は `--discard-local` を付けたときに限る。
  それ以外で `-d` が拒否したらスキップして報告する
- リモートブランチは `--remote` を指定した時だけ削除する
- スクリプトが触らなかった対象を、Claude が個別コマンドで手動削除しない（保護条件を迂回することになる）

## Stop hook との関係

`.claude/hooks/worktree-hygiene.sh`（Stop hook）が、`origin/main` に取り込み済みのブランチを掴んだ
worktree の件数を 1 行で知らせる。**報告のみで detach も削除もしない**。
実際に片付けるのはユーザーが `/cleanup-branches` を打った時だけ。

## ファイル構成

```
.claude/skills/cleanup-branches/
├── SKILL.md                 # 本ファイル（判断・運用）
└── sh/
    └── cleanup-branches.sh  # 片付け本体（仕様はヘッダコメント参照）
```
