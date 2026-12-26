---
name: release-strategy
description: ブランチ戦略（feature → release/YYYYMMDD → main → live_*）と PR の base 決定、リリース手順。PR を作る前の base 判断、「その変更はどのブランチに入っているか」の調査、backmerge・デプロイ・リリース計画で発動。
allowed-tools: Read, Grep, Glob, Bash(git:*), Bash(gh:*), Bash(bash .claude/skills/release-strategy/sh/branch-status.sh:*)
---

# Release Strategy Skill

このSkillは、`ilink`（company-web）における安全なリリース戦略、ブランチ運用のガイドラインを提供します。

> **DB の前提**: schema の真実源は `ilink-frontend` 側で、ここ（company-web）は同期コピーを持つだけ。
> ここで `prisma migrate` は書かない・実行しない。schema 変更は [schema-sync](../schema-sync/SKILL.md) skill（`pnpm run db:setup`）で取り込む。

## ブランチ戦略（実運用）

正本は [docs/branch_strategy.md](../../../docs/branch_strategy.md)（`ilink-frontend` と同じ内容）。**先にそちらを読む。**
ここでは正本に書かれていない実運用（`/backmerge` の向き・base の決め方・調べ方）と、
正本との差分（正本の表記は `releases/YYYYMMDD` だが実ブランチ名は `release/YYYYMMDD`）だけを示す。

| ブランチ | 役割 | 本番影響 |
|---|---|---|
| `feature/*` `fix/*` `refactor/*` | 作業ブランチ。**base と同じブランチから切る** | なし |
| `release/YYYYMMDD` | リリース列車。その日のリリースに載せる変更を集め、QA を通す | QA 後に本番へ |
| `main` | 統合ブランチ / QA 環境。リリース時に release からマージされる | `live_*` 経由で本番へ |
| `live_*`（`live_production*` / `live_staging`） | 本番・ステージング。直接コミット禁止 | あり |

### 変更が流れる向き

```
feature/* ──PR──▶ release/YYYYMMDD ──リリース時の PR──▶ main ──PR──▶ live_*
                        ▲                                 │
                        └────────── /backmerge ────────────┘
```

- `/backmerge`（[backmerge](../backmerge/SKILL.md)）は **main → 日付が手前の release → 後ろの release** の一方向連鎖。
- release に入れた変更が **main に戻るのはリリース時の PR のとき**。それまで main には存在しない。
- 連鎖の向きから:
  - 直近リリースに載せる変更は**日付が最も手前の release** に出す（後ろの release へは backmerge で伝わる）
  - 日付が後ろの release にだけ入れた変更は、手前の release には**伝わらない**。全リリースに要るなら列車ごとに PR を出す
  - 同じ変更を手前と後ろの両方に載せるときは、手前の release に先にマージする（後ろへは backmerge で伝わる）か、列車ごとにブランチを分ける。
    手前から切ったブランチを後ろの release へ先にマージしてから同じブランチで手前向けの PR を出すと、自分のコミットが「後ろの release にだけあるコミット」と判定され、Release branch guard が落ちる
- main / release への push のたびに GitHub Actions（`.github/workflows/backmerge.yaml`）が backmerge を実行して後続へ伝える。
  **ワークフローが失敗したとき（コンフリクト等）は `/backmerge` を手で実行する。**

### 「差分がない」と言う前に

main は各 release より数百コミット遅れていることがある。
**main だけを見て「未実装」「差分なし」「その修正は入っていない」と断定しない。**

```bash
bash .claude/skills/release-strategy/sh/branch-status.sh                  # 位置関係 / backmerge 未実施の検出
bash .claude/skills/release-strategy/sh/branch-status.sh <path> [<path>]  # そのパスの差分がどのブランチに在るか
bash .claude/skills/release-strategy/sh/branch-status.sh --grep <文字列>  # 実装がどのブランチに在るか
```

## PR の base を決める

**`gh pr create` には必ず `--base` を明示する。** 省略すると main に作られ、機能変更が QA を飛ばして
本番へ向かう（PreToolUse hook `.claude/hooks/pr-base-guard.sh` が `--base` 無しの `gh pr create` を拒否する）。

| 変更内容 | base |
|---|---|
| `*.md` / `docs/` / `.claude/` / `.github/`（GitHub Actions）/ テスト（`*.test.*` `*.spec.*` `src/e2e/`）/ `*.stories.*` **のみ** | `main` |
| 上記以外（`services/**/src`・`prisma/`・`infra/`・依存やビルド設定など**本番に出るもの**） | `release/YYYYMMDD`（QA 必須） |

どの release を選ぶか:

1. ユーザー / issue がリリース日を指定していればそれに従う
2. 既存不具合の修正は、**修正対象のコードが存在する最も手前のブランチ**（release にしか無い実装を main 向けに直しても当たらない）
3. 指定が無ければ**日付が最も手前の open な release** を候補として提示し、1 行で確認を取る

```bash
bash .claude/skills/pr/sh/pr-base.sh --base <予定の base>   # 分類と推奨 base。不適切なら終了コード 2
gh pr create --draft --base <base> --title "..." --body "..."
bash .claude/skills/pr/sh/pr-report.sh                      # 作成後に base と URL を確認し、出力を報告に貼る
```

base を間違えた PR は作り直さず付け替える。ただし、後の release から切った（または取り込んだ）ブランチを日付が手前の release へ移すときは付け替えずに、移す先の release から切り直して cherry-pick する（付け替えると後の release のコミットが混ざり、Release branch guard が落ちて approve が取り消される）。

付け替えは次のとおり（`gh pr edit --base` は Projects(classic) エラーで失敗するため `gh api` を使う）:

```bash
gh api -X PATCH repos/jsontyper/ilink/pulls/<番号> -f base=<正しいブランチ>
```

日付が手前の release へ移すときの切り直しは次のとおり。同じ手順（混ざったコミットと cherry-pick する SHA を含む）は、Release branch guard が落ちたときのログと Actions の Summary にも出る:

```bash
git fetch origin
git checkout -b <ブランチ>-<移す先の日付> origin/release/<移す先の日付>
git cherry-pick <自分の変更の SHA>   # マージコミットは除く。複数あれば古い順
git push -u origin <ブランチ>-<移す先の日付>
gh pr create --draft --base release/<移す先の日付> --title "..." --body "..."
gh pr close <古い PR の番号>
```

新しい PR で改めてレビューを受ける。

## リリース手順

1. **開発**: `release/YYYYMMDD` から作業ブランチを切り、PR を `release/YYYYMMDD` へ出す
2. **QA**: release ブランチで QA を実施する。QA 指摘の修正も同じ release へ PR を出す
3. **伝播**: release にマージするたび GitHub Actions が backmerge を実行し、main と手前の release を後続の release へ取り込む（失敗したら `/backmerge` を手で実行する）
4. **リリース**: `release/YYYYMMDD` → `main` の PR をマージし、`main` → `live_*` の PR で本番へ反映する
5. **リリース後**: main が残りの release へ backmerge されたことを確かめ、マージ済みの release ブランチを掃除する
   （`bash .claude/skills/backmerge/sh/cleanup-stale-release-branches.sh`）

※ 実際の DB マイグレーション適用は真実源の `ilink-frontend` 側で行われる。company-web では実行しない。

## ロールバック計画

問題が起きたら、原因の PR を revert して切り戻す。
後続 PR がマージ済みの PR を戻すときは、後続から順に revert する。

- **schema 同期**: `schema.prisma` は同期コピー。revert すれば生成される Prisma Client も前の schema に戻る（実 DB は ilink-frontend 管理）
- **新規コード**: 使用されていないので、revertしても影響なし
- **既存コード変更**: このPRだけrevertすれば元の動作に戻る
- **Seed/設定値**: マスタCSVを戻す／DBの値を無効化することで元に戻せる

## 詳細ガイドライン

- [lessons-learned.md](lessons-learned.md) - 過去の失敗と再発防止策（実装時に必ず確認）

## ファイル構成

```
.claude/skills/release-strategy/
├── SKILL.md              # 本ファイル（ブランチ戦略・base 決定・リリース手順）
├── lessons-learned.md    # 過去の失敗と再発防止策
└── sh/
    └── branch-status.sh  # 長命ブランチの位置関係と、パス・文字列の所在
```
