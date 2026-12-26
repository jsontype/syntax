# 回答後のチャット構成ロックと面談ログの削除

作成日: 2026-09-22
最終更新: 2026-09-22
ステータス: 実装完了（未対応の論点あり）

## 概要

応募者が回答した後にチャットステップの構成を変えると、保存済みの回答と設問の対応が崩れる。
これを防ぐロックを入れ、ロックが邪魔になる「設定中のテスト受験」を解くために面談ログの削除を用意した。
対象はすべて `release/20260929`。

## 完了したもの

| PR | 内容 |
|---|---|
| ilink #2717 | チャットの構成変更ロック（サーバー側・ホワイトリスト方式） |
| ilink #2718 | ロック中の注意文言（`NotificationInline` warning） |
| ilink #2730 | 注意文言の言い回し修正 |
| ilink #2734 | 保存失敗時に画面を取得済みの内容へ戻す |
| ilink #2721 | 面談ログ削除 API（応募者 × 募集） |
| ilink #2722 | 同 UI（応募者一覧の 3 点ボタン） |
| ilink #2731 | 面談ログ削除 API（応募者 × 実施回数目） |
| ilink #2733 | 同 UI（ドロワーの 3 点リーダー） |
| ilink-frontend #5612 | 分岐で通らなくなった設問の回答を論理削除 |

ilink #2719（チャット回答をステップ単位で削除）は、削除単位が①②と直交して
「何が消えたか分からない」という理由で close。

## 決めた仕様と根拠

### ロックのホワイトリスト

許可するのは **文言と末尾への追加だけ**。

- config: `introMessage` / `endingMessage`
- 設問: `content` / `disqualifyMessage`
- セクション: `name`
- 設問とセクションの**新規追加**

それ以外（並び順・種別・所属セクション・削除、選択肢の全操作、セクションの削除と並べ替え）は
409 `chat_step_locked_by_applicant_answers`。判定は `updateJobEntryMovieConfigById` の transaction 前で、
**種別は payload ではなく DB の config 行から読む**ので偽装できない。

選択肢の `content` を許可しなかったのは、「はい/いいえ」を別の意味に書き換えると
過去の回答の意味が変わるため。

### 削除の単位

**「応募者」と「応募者 × 実施回数目」の 2 つだけ。** ステップ単位は使う側が混乱するため採らない。

| | 単位 | 入口 | API |
|---|---|---|---|
| ① | 応募者 × 募集 | 応募者一覧の「詳細」右横の 3 点ボタン | `DELETE .../jobs/[jobCode]/users/[userId]` |
| ② | 応募者 × 実施回数目 | ドロワーの 3 点リーダー最下段 | `DELETE .../users/[userId]/interview-sessions/[sessionId]` |

階層は **企業 > 募集 > 応募者 > 実施回数目**。
既存の `jobs/[jobCode]/interview-sessions/[sessionId]` は応募者を飛ばしていて構造が誤りなので踏襲しない。

「実施回数目」の実体は `InterviewSession`。`UserRecruitmentFlowSession` は
partial unique index `user_recruitment_flow_sessions_active_user_job_key` により
「応募者 × 募集」に有効行 1 本しか持てず、回数の単位にならない。

すべて論理削除、GCS の実体は残す、権限は HR_MANAGER のみ（`deleteApplicantData` capability を新設）。
`canAccessApiPath` は DELETE を一律 HR_STAFF で判定するため、このパス専用の判定を
DELETE の分岐より前に置いている。

### ②で回答を消す条件

回答は実施回ごとに保存されていない（`UserEntryMovieAnswer` のキーは
`(userId, jobId, entryMovieQuestionId)`、再受験は同じ行を上書き）。
そのため **最後の 1 件を消すときだけ回答も消す**。残り回数があるうちに消すと
他の回の回答まで失われる。この規則により「回答だけ残る」状態が発生しない。

### 削除対象（①）

`InterviewSession` / `FeedbackReport` / `InterviewReport` /
`UserEntryMovieAnswer` + 添付 / `UserRecordingAnswer` / `UserRecruitmentFlowStep` /
`UserApplicantSummary`。`JobApplicant` と `User` は残す。

`UserApplicantSummary` は `InterviewSession` から `onDelete: Restrict` で参照されるため論理削除で回避。
②では他の生きたセッションが参照していないときだけ消す。

## 既知の制約（UI に出していない）

- **追加は実質「末尾限定」。** 設問の position は配列順で決まるので、最後以外に足すと
  後続の既存設問の position が動き、ロックが「並べ替え」とみなして 409 になる。
  注意文言は「末尾への追加はできる」と書いてあるため、途中に足すと仕様どおりでも不具合に見える。
- **セクションを持たないチャットに、回答が付いた後からセクションを導入できない**（既存設問の所属変更になる）。
- `questionUid` はロックの比較対象から外している。編集画面が 1 回目は `local-N`、
  2 回目以降は DB の uuid を送るため、比較すると公開後の文言修正が永久に弾かれる。
  分岐は `nextQuestionUid` を比較して守っている。
- `inputPrefix` / `inputSuffix` はホワイトリストに挙げたが保存 API の契約に無く、実質 no-op。
- ステップ自体の削除はロック対象外＝作り直しが逃げ道。

## 未対応の論点

- **「次へ進む」の文言保存だけロールバックしない。** `chat-question-editor.tsx` の
  `onSaveNextMessage` → `chat-content.tsx` の `handleSaveNextMessage` は失敗カウンタを増やさないため、
  保存に失敗しても `MessageCard` の下書きが画面に残る。
- **ラベルの見直し。** 「面談ログ」より「フローログ」が実態に近い。変えるなら追加 PR。
- `use-reset-interview-count.hook.test.ts` の 3 件が `// @vitest-environment happy-dom` 欠落で失敗する。
  今回とは無関係だが、切り分けの手間が毎回出る。1 行で直る。
- **ラベル変更の影響範囲。** `release/20260929` と `release/20261027` の両方に入っているため、
  文言を変えるなら 2 本とも追随させる（ilink に `release/20261001` は無い）。

## 環境面の申し送り

**テストは worktree ではなく本体のチェックアウトで回す。**
本体に差分が反映されていない場合は、worktree を作らずに反映を待つ。

worktree で pnpm を実行すると、本体と共有している
`services/company-web/node_modules/@prisma/client` の symlink が worktree 側の未 generate な
ストアに張り替わり、本体の型チェックが偽エラーで埋まる。このセッションで 3 回発生した。

復旧: 本体で `node_modules/.package-map.json` と `node_modules/.pnpm-workspace-state-v1.json` を
削除 → `pnpm install --frozen-lockfile`（node 24）→ `readlink` で本体自身のストアを指すことを確認。

実装を別ブランチの worktree で行う場合も、その worktree では pnpm を使わずローカル bin を
直叩きし、検証は本体へ持ってくる。
