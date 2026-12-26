---
allowed-tools: Bash(gh pr list:*), Bash(gh pr view:*), Bash(gh pr diff:*), Bash(gh issue view:*), Bash(gh search:*), Bash(git fetch:*), Bash(git log:*), Bash(git show:*), Bash(git grep:*), Bash(python3:*), Read, Write, Edit, Grep, Glob
description: 停滞PRを1本判定して状態ファイルを更新する（/loop で反復する前提の1周分）
---

# PR棚卸しループ（1周 = 1 PR の判定）

停滞しているオープンPRを1周につき1本だけ調査し、close推奨/要リベース/要作者確認などの判定を状態ファイルに記録する。
**`/loop /pr-triage` で反復運転する前提**。単発で `/pr-triage` を実行した場合は1本判定して終了する。

引数: `$ARGUMENTS` に日数を渡すと「停滞」とみなす経過日数を上書きできる（例: `/pr-triage 7` → 7日以上更新なしを対象）。未指定は 14 日。

## 原則（毎周共通）

- **GitHub への書き込みは一切しない**。close・コメント・edit・push は禁止（判定の実行はユーザーが状態ファイルを見て行う）。調査は読み取り専用コマンドのみ。
- 1周で判定するのは **1本だけ**。判定したら状態ファイルを更新して周を終える。
- 判定根拠は「後継/マージ済みPRの検索」「origin/main の現行実装の確認」の両方で裏取りする。PR body の記述だけで結論しない。

## 1. 状態ファイルの読み込み

`.claude/work/pr-triage-state.md` を読む。無ければ空のテーブルで新規作成する。

- 「判定済み」テーブル: PR番号・判定・判定日・根拠1行
- 「スキップ」リスト: ユーザーが対象外と明示したPR

## 2. 候補の選定（優先順）

```bash
git fetch origin main --quiet
gh pr list --state open --limit 100 --json number,title,author,isDraft,baseRefName,headRefName,updatedAt \
  --template '{{range .}}#{{.number}}\t{{.updatedAt}}\t{{.author.login}}\t{{if .isDraft}}draft{{else}}open{{end}}\t{{.headRefName}}\t{{.title}}{{"\n"}}{{end}}'
```

除外: `release/*` ブランチのPR（リリースPR）、スキップリスト掲載分。

優先順で **最初の1本** を選ぶ:

1. **dependabot PR** で未判定のもの（起票直後でも対象）
2. **再判定**: 判定済みだが、PR の `updatedAt` が判定日より新しいもの（作者が動かした → 判定を更新する）
3. **停滞PR**: 最終更新から **14日以上**（引数で上書き可）経過していて未判定のもの（古い順）

候補が1本も無ければ「候補なし」と報告して終了する。**/loop 運転中なら、ここでループを終了する**（次周をスケジュールしない）。

## 3. 調査（候補の種類別レシピ)

### 3-a. dependabot PR の場合

タイトルから パッケージ名 と bump先バージョン を読み取り、main の lockfile と突き合わせる:

```bash
git show origin/main:pnpm-lock.yaml | grep -nE "^  '?<パッケージ名>'?@" 
```

- 現行バージョン >= bump先 → **close推奨（obsolete）**。理由に現行バージョンと達成経路（audit fix 等）を書く。
- 現行バージョン < bump先 → changelog・依存の種類（直接/推移）・breaking の有無を確認して **継続（マージ可）** か **要検証** を判定。ローカル検証が必要なら判定を「要検証」とし、検証内容を根拠欄に書く（検証自体は別途）。

### 3-b. 通常の停滞PRの場合

```bash
gh pr view <N> --json title,body,author,isDraft,baseRefName,headRefName,createdAt,updatedAt,mergeable,mergeStateStatus,files,reviews
```

以下を裏取りする:

1. **後継の有無**: body/タイトルの issue 番号・キーワードで `gh pr list --state merged --search "..." --limit 10`。関連 issue の open/closed も確認。
2. **main の現行実装**: 主要変更ファイルを `git log --oneline -5 origin/main -- <path>` と Grep で確認し、同等機能が別実装されていないか・前提が変わっていないか見る。
3. **base の生死**: base が main 以外なら base ブランチのPRの状態も判定材料にする（スタックは子→親の順で close する注意を根拠欄に書く）。

判定基準:

| 判定 | 条件 |
|---|---|
| close推奨 | 後継実装がmainにマージ済み / baseが死んでいる / 前提が消滅 |
| 継続（レビュー待ち/マージ可） | 今も有効でコンフリクトなし。承認済みなら「マージ可」と明記 |
| 要リベース/再着手 | 問題は未解決で価値が残るが、差分が現行mainと衝突・陳腐化 |
| 要作者確認 | 作者本人にしか判断できない事情が残る（外部回答待ち・方針選択など） |

セキュリティ系は安易に close推奨としない（未解決指摘の記録が失われる場合は issue 化を先に、と根拠欄に書く）。

## 4. 状態ファイルの更新

`.claude/work/pr-triage-state.md` を更新する:

1. 「判定済み」テーブルに行を追加（再判定なら既存行を更新し、旧判定を根拠欄に併記）
2. 詳細（目的 / 現状の裏取り / 判定 / 理由 のフォーマット）をファイル末尾の「## 判定詳細ログ」に追記

## 5. 周の終了報告

その周の結果を1〜3行で報告する: 「#NNNN を判定: <判定>。<根拠の要旨>。残候補 <概数> 本」。

/loop 運転時: 候補がまだ残っていれば短い間隔で次周をスケジュールし、候補ゼロならループを終了する。
