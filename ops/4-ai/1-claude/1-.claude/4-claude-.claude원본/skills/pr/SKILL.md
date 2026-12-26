---
name: pr
description: 現在の差分からプルリクエストを作成するスキル。base の決定は `sh/pr-base.sh`、品質ゲート（差分の規約検査と、変更サービスに応じた format / lint / test / Python style）は `sh/quality-gate.sh` が一括実行する。「/pr」コマンドで手動呼び出し。「PRを作成」「プルリクエスト」「プルリク」「pull request を出す」等で発動。
allowed-tools: Bash(git status), Bash(git diff:*), Bash(git log:*), Bash(git branch:*), Bash(git checkout:*), Bash(gh:*), Bash(bash .claude/skills/pr/sh/quality-gate.sh:*), Bash(bash .claude/skills/pr/sh/pr-base.sh:*), Bash(bash .claude/skills/pr/sh/pr-report.sh:*)
---

# pr

現在の差分からプルリクエストを作成する。
品質ゲートの実行順・fail-fast・対象サービス判定は決定的なため `sh/quality-gate.sh` に集約し、
このスキルは「ブランチ名・コミット単位・PR タイトル / 本文」の判断に専念する。

## 手順

### 1. 差分を確認する

```bash
git status
git diff
git diff --cached
```

変更が無ければユーザーに通知して停止する。

差分が PR の単位として適切かを、[pr-splitting.md](pr-splitting.md) の原則に照らして上から順に確認する。
分割案を出すときの順番の型・マージ条件・層（API と画面）で切る条件も同じファイルにある。

1. **単体で成立する** — この PR だけが base に入っても type-check・lint・test・build が通り、既存の画面と API が今までどおり動く
2. **機能単位** — 「一言で言える 1 つの振る舞い」で、変更理由が 1 つ
3. **大きさ** — 実装ファイルが 5 つ以下（品質ゲートの検査 6 が数える）

どれかを満たさなければ、分割案を表（順番・タイトル・単体で成立する理由・base・QA の要否）で示してユーザーに確認する。
確認が取れるまで分割も PR 作成も進めない。
実装ファイルが 5 つを超えたまま出すと合意した場合は、PR 本文の「備考」に理由を書く。
前提 PR・後続 PR がある場合は、PR 本文に「前提PR / 後続PR」を書く。

### 2. base を決める

**`--base` を省略した PR は main に作られる。** 本番に出る変更が main に入ると
`release/YYYYMMDD` の QA を飛ばすため、base は毎回明示して決める。

| 変更内容 | base |
|---|---|
| `*.md` / `docs/` / `.claude/` / `.github/`（GitHub Actions）/ テスト（`*.test.*` `*.spec.*` `src/e2e/`）/ `*.stories.*` **のみ** | `main` |
| 上記以外（`services/**/src`・`prisma/`・`infra/`・依存やビルド設定など**本番に出るもの**） | `release/YYYYMMDD`（QA 必須） |

```bash
bash .claude/skills/pr/sh/pr-base.sh --base <予定の base>
```

終了コード `2` なら base が不適切。`0` になるまで base を決め直す
（判断の根拠とブランチの流れは [release-strategy](../release-strategy/SKILL.md)）。
どの release に載せるかが依頼から決まらない場合は、**候補を 1 行で示してユーザーに確認**してから作成する。
作業ブランチは base と同じブランチから切る。

### 3. 品質ゲートを実行する

```bash
bash .claude/skills/pr/sh/quality-gate.sh
```

最初に差分そのものを検査し（diff-inspect）、続いて変更のあったサービスを検出して
そのサービスの CI と同じチェックを実行する
（company-web → `pnpm run format` / `pnpm run lint` / 変更ファイルに関係する vitest、external-api → black / isort / ruff）。
**失敗したら PR 作成に進まず、内容を修正して再実行する。**

format でファイルが書き換わった場合は、その差分もコミットに含める。

diff-inspect が表示する一覧と警告（検査 3〜6）は終了コードに影響しないが、
**PR を作る前に必ず目を通す**。見るべき観点は各行に添えて出力される。

### 4. ブランチを作成してコミットする

main 上で作業していた場合は、変更内容に応じたブランチを作成する。

| 種別 | ブランチ名 |
|---|---|
| 機能追加 | `feature/機能名` |
| バグ修正 | `fix/修正内容` |
| リファクタリング | `refactor/対象` |

コミットは [commit-push](../commit-push/SKILL.md) skill（`/cm`）を使うと、
選択的 add・ガードレール込みで push まで実行できる。

### 5. PR を作成する

`.github/pull_request_template.md` を読み、テンプレートの構造に沿って本文を作成する。

```bash
gh pr create --draft --base <base> --title "<タイトル>" --body "<テンプレートに沿った内容>"
```

- **必ず `--draft`** で作成する
- **必ず `--base` を明示する**（省略した `gh pr create` は PreToolUse hook が拒否する）
- タイトル・本文は日本語。タイトルは簡潔に（50〜70文字）
- 「何を」ではなく「なぜ」に焦点を当てる。関連 issue は `#番号` で参照
- テンプレートの各セクションを埋め、該当しないセクションは「なし」と記載
- **「仕様」欄は必ず埋める。** 関連する work（`.claude/work/` の research / discussion / plan / bug）のパスを全部書く。work ファイルが無い PR は「なし」と書く
- 共同著者表記・ツール帰属は書かない

### 6. 作成後に報告する

```bash
bash .claude/skills/pr/sh/pr-report.sh
```

出力の行をそのまま報告に貼る。

```
[#2557](https://github.com/jsontyper/ilink/pull/2557) Draft / base: release/20260915 ← fix/xxx / fix(security): 〜
```

- base を間違えていたら作り直さず付け替える（`gh pr edit --base` は Projects(classic) エラーで失敗する）。ただし、後の release から切った（または取り込んだ）ブランチを日付が手前の release へ移すときは付け替えずに、移す先の release から切り直して cherry-pick する（手順は [release-strategy](../release-strategy/SKILL.md) の「PR の base を決める」）

## PR に言及するときは、番号を URL のリンクにする

`#2557` と書くところは、必ず `[#2557](https://github.com/jsontyper/ilink/pull/2557)` の形にする。
番号だけの参照は開けず、どのリポジトリの番号かも判別できない。

このルールは **作成直後の報告に限らない**。過去に作った PR・他リポジトリの PR・
一覧や表の中の PR も同じ。対象は PR だけで、issue（`#1802` など）にリンクは要らない。

**生の URL を行に裸で置かない。** 直後に `（Draft）`・`**`・全角括弧・和文・句読点が続くと、
それらまで URL の一部として解釈されて 404 になる。Markdown のリンクなら URL が `)` で閉じるので、
後ろに何が続いても壊れず、報告も 1 行で済む。

番号から報告行を作るには、番号を渡して `pr-report.sh` を実行する。

```bash
bash .claude/skills/pr/sh/pr-report.sh 2557 2558
bash .claude/skills/pr/sh/pr-report.sh --repo jsontyper/ilink-frontend 5610
```

### Stop hook が強制する

`.claude/hooks/pr-mention-guard.sh`（Stop hook）が、報告した本文を GitHub の実物と
突き合わせる。当たったら Stop をブロックし、直す内容を提示して言い直させる。

| 検査 | 内容 |
|---|---|
| リンク | 本文にそのリポジトリの `/pull/<番号>` が無い PR 参照 |
| 状態 | 「未マージ」「マージ済み」の言明が `gh` の実際の状態と食い違っている |
| 片付け | マージ / クローズ済みの PR のブランチがローカルに残っている（実行中のリポジトリの PR のみ。main / master / release/* は対象外） |

- リンク / URL の PR は URL のリポジトリで照合する。リポジトリを書かない `#123` は実行中のリポジトリと
  見なすが、本文に同じ番号の URL が他リポジトリにだけあるならそちらと見なす

- 番号が PR か issue かは `gh` で判定し、issue は対象外にする
  （種別は変わらないのでキャッシュする。状態は変わるので毎回取り直す）
- `gh` が無い / 未認証 / 番号を解決できない場合は黙って通す。作業は止めない
- ブロックは 1 ターンにつき 1 回だけ（`stop_hook_active` を見てループを避ける）
- 一時的に切るなら `PR_MENTION_GUARD=off`

## 過去の PR に言及する前に、状態を取り直す

**「あの PR はまだマージされていない」を記憶で書かない。** 別の作業で作った PR ほど、
その後の状況を知らないまま古い記憶で書いてしまう。数分前のマージでも入れ違いになり、
受け取る側からは検証しようがない誤りになる。

言及する前に `pr-report.sh` を通す。状態・マージ日時・リンクが 1 回で揃う。

```
[#2712](https://github.com/jsontyper/ilink/pull/2712) MERGED 2026-09-20 15:39 JST / base: release/20260929 ← fix/xxx / fix(company-web): 〜
```

- 状態は `OPEN` / `Draft`（OPEN かつ draft）/ `MERGED` / `CLOSED` をそのまま書く。
  マージ日時が出ているなら「マージ済み」と書いてよい
- `release/*` に入っているかは PR の状態と別問題。ブランチへの取り込みを言うときは
  [release-strategy](../release-strategy/SKILL.md) の `branch-status.sh` で確かめる

### マージ済みを見つけたら、その場で片付ける

`pr-report.sh` は、MERGED / CLOSED なのにローカルにブランチや worktree が残っている PR を
最後に一覧で出す。**見つけたらその場で片付ける**（放置すると、ブランチを掴んだ worktree が
ユーザーの `git checkout` を `already checked out` で失敗させる）。

```bash
bash .claude/skills/cleanup-branches/sh/cleanup-branches.sh
```

保護条件と削除されなかった対象の扱いは [cleanup-branches](../cleanup-branches/SKILL.md) を参照する。

```bash
gh api -X PATCH repos/jsontyper/ilink/pulls/<番号> -f base=<正しいブランチ>
```

## 終了コードと Claude の対応

| 終了コード | 意味 | Claude の対応 |
|---|---|---|
| `0` | 全ステージ成功（実行対象が無かった場合を含む） | PR 作成に進む |
| 非`0` | いずれかのステージが失敗 | **PR を作らず**、失敗したステージと内容を報告して修正する |

## 品質ゲートの中身（モノレポ対応）

リポジトリルートに npm scripts は無いため、pnpm 系は `services/company-web` で実行する。

| 変更対象 | 実行されるゲート |
|---|---|
| すべての変更（サービス変更の有無に関わらず） | diff-inspect（差分の規約検査） |
| `services/company-web/**` | `pnpm run format` → `pnpm run lint` → `vitest related <変更ファイル> --run --passWithNoTests` |
| `services/external-api/**` | `black --check` → `isort --check` → `ruff check` |
| それ以外のみ（docs / .claude / infra） | diff-inspect のみ実行して正常終了 |

company-web のテストは、変更したコードファイル（削除したものを除く）を `vitest related` に渡し、import をたどって関係するテストだけを実行する。
依存（`package.json` / lockfile / `pnpm-workspace.yaml` / `.node-version`）・`vitest.config.*`・Prisma schema・`.github/workflows/test.yaml` を変えたときは全件を実行する。
vitest は pnpm を通さず `services/company-web/node_modules/.bin/vitest` を直接呼ぶ。ワーカーの起動失敗（終了コード 0 のままファイルが欠ける）も失敗として扱う。
`vitest related` は import をたどってテストを選ぶため、テストが fs で読む fixture（CSV・JSON など）だけを変えたときは何も選ばれない。その場合は該当テストを `vitest run <テストファイル>` で実行する。

`--all` を付けると検出を行わず両サービスのゲートを実行する（company-web のテストは全件）。
このとき diff-inspect の配置検査（検査 1・2）も差分ではなくリポジトリ全体を対象にする。
`--skip-inspect` を付けると diff-inspect を飛ばし、format / lint 等だけを実行する。

### diff-inspect（差分の規約検査）

サービスの lint では拾えない規約違反を、差分から機械的に検出する。
skill を読んでいない委譲先が書いたコードでも、PR 作成の経路上で必ず通るため検出できる。

検査対象の差分は既存のゲートと同じ考え方（作業ツリー ＋ `origin/main` からの
merge-base..HEAD）で求め、行単位の検査には `git diff` の追加行を使う。

**失敗させる検査**（違反があれば exit 1。機械判定が確実なものだけに絞っている）:

| # | 検査内容 | 根拠 |
|---|---|---|
| 1 | `services/company-web/src/types/` 配下が `@/components` を import している | CLAUDE.md「types ← libs ← components」のレイヤー逆依存 |
| 2 | `services/company-web/src/` 配下の `use-*.ts` / `use-*.hook.ts` が `hooks/` の外にある | hook（`use-*.ts`）は同じ階層の `hooks/` 配下に置く規約 |

**一覧表示のみの検査**（exit 0 のまま。機械判定できないため人が読んで判断する）:

| # | 表示内容 | 確認する観点 |
|---|---|---|
| 3 | 追加されたコメント行（TypeScript / Python） | [code-comments](../code-comments/SKILL.md) の禁止リスト（経緯・タスク番号・自明な説明）に当たらないか |
| 4 | 追加された env / フラグらしき定義 | 要求されていない設定値・フラグではないか |
| 5 | `git diff --stat` の要約 | 依頼に無いファイルが含まれていないか |

3・4 は「らしきもの」を拾う粗い検査なので、無関係な行が混ざることがある。
**自動で削除・修正はしない**（表示のみ）。判断と修正は人が行う。

**警告を出す検査**（exit 0 のまま。PR 作成は止めない）:

| # | 検査内容 | 警告が出たら |
|---|---|---|
| 6 | 実装ファイル数が 5 を超えている | 分割するか、超えたまま出す理由を PR 本文に書く（[pr-splitting.md](pr-splitting.md)） |

6 は、作業ブランチに最も近い長命ブランチ（`origin/main` / `origin/release/*`）からの差分を数える。
本番に出ないファイル（`pr-base.sh` の分類と同じ。external-api の `tests/` を含む）・自動生成物・lock ファイルは数えない。
`--all` を付けても差分を対象にする。

**実行しないもの**:
- 型チェック — CI の Type Check ジョブ（`.github/workflows/type-check.yaml`）が担う。
  ローカルで先に確認したい場合は `services/company-web` で `pnpm run type-check` を実行する
- external-api のテスト（pytest）— CI の api-test 側が現状スキップ設定

## ファイル構成

```
.claude/skills/pr/
├── SKILL.md              # 本ファイル（判断・使い方）
├── pr-splitting.md       # PR の分け方（原則・大きさの目安・分ける順番の型・分割案の手順）
└── sh/
    ├── pr-base.sh        # base の判定（差分を本番影響の有無で分類し推奨 base を出す）
    ├── quality-gate.sh   # 品質ゲート本体（仕様はヘッダコメント参照）
    └── pr-report.sh      # 報告行（番号を URL のリンクにし、状態・マージ日時・ローカルの残骸を出す）
```
