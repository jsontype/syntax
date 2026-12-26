# 「終わりに」ステップの不具合修正 作業記録

作成日: 2026-09-13
最終更新: 2026-09-13
ステータス: 実装完了（PR レビュー待ち・ブラウザ未検証）

## 概要

ユーザーから 3 点の依頼を受けた。

1. 「終わりに」の本文をリッチテキスト対応にする
2. 「終わりに」も保存できるようにする
3. 「終わりに」の文言が応募者側に見えていないので直す

調査の結果、**2 と 3 はどちらも実在するバグ**で原因を特定できた。1 は企業側が既に対応済みで、応募者側の一部だけが未対応だった。

## 調査結果

### 1. リッチテキスト対応 — 企業側は対応済み

企業側は #2477 で `RichTextField` + `RichText` へ移行済み（`release/20260915`）。保存形式は独自のミニ記法（`**太字**` / `*斜体*` / `++下線++` / `~~打消し~~` / `[ラベル](URL)`）を埋め込んだ生文字列。

応募者側は**既定の着地画面だけ**が対応済みだった（動画説明会の案内文対応で `RichText` 化された）。残る完了画面は記法が記号のまま見えていた。

| 着地画面の選択肢 | コンポーネント |
|---|---|
| `/interview-results/complete/{sessionId}` | `ResultPlain` |
| `/interview-results/history/{sessionId}` | `ResultSimple` |
| `/interview-results/report/{sessionId}` | `ResultWithReport` |
| `/interview-results/submission/{sessionId}` | `ResultWithSubmission` |

加えて `Result`（`/interview/result/[sessionId]` などが使用）も同じ状態。

### 2. 保存できない — 409 が着地画面の変更ごと捨てていた

`use-ending-step-content.hook.ts` が `configId` を**レンダー時点の値**で見て POST / PUT を分けていた。一度も保存していないステップでは、

1. 1 回目の保存 → POST で config 行が作られる
2. 再取得が返る前に 2 回目の保存 → `configId` はまだ null → **再び POST** → `job_route_url_id` の unique 違反で 409

さらにこのフックは **config（本文）→ job-route-urls（着地画面）の順**で保存する。config が 409 で落ちると**着地画面の PATCH に到達しない**。つまり「本文を保存 → 着地画面を変更」の操作で、エラートーストが出て着地画面の変更が丸ごと失われる。

同じ欠陥が `use-entry-management-survey-messages.hook.ts`（診断ステップ）にもあった。

### 3. 応募者側に出ない — 削除済みステップの残骸を読んでいた

`getEndingStepBodyText` が `jobId` + `flowStepType='ending'` だけで `findFirst`、`orderBy: { id: 'asc' }` で**最古 1 件**を引いていた。

一方 `deleteJobRouteUrl`（`libs/job-route-urls.server.ts:507`）は **`job_route_urls` の行だけを論理削除し、`job_entry_movie_configs` には触れない**（同じ関数で SeminarInfo は削除している非対称）。

結果、「終わりに」を削除して追加し直すと、古い config が `deleted=false` のまま残り、新しい config より id が小さいので**応募者側は必ず残骸を読む**。新しく保存した本文は永久に出ない。残骸の本文が null なら既定文言へ倒れ、「見えていない」状態になる。

「終わりに」の削除は #2486 で可能になっており到達可能（公開中のみ #2489 で禁止）。

## 技術的意思決定

### 読み取りは 2 段にした（一度は 1 段で行きかけた）

読み取りを生きているステップ行（`jobRouteUrl: { deleted: false }`）に束縛すると、**`job_route_url_id IS NULL` の
config が候補から外れる**（関連フィルタは NULL 束縛の行にマッチしない）。

当初は以下の監査から「NULL 束縛の `ending` config は構造上生まれない」と判断し、フォールバック無しで
進めかけた。

- seed に `ending` の config を作る記述は無い
- `use-recruitment-flow-step.hook.ts` の `FLOW_STEP_TYPE.ENDING` は `createRouteUrl`（行の作成）で config は作らない
- POST で `ending` の config を作るのは「終わりに」の保存フックだけで、必ず `jobRouteUrlId` を送る
- ローカル DB の `ending` config は 0 件（NULL 束縛も 0 件）

**最終的には 2 段にした。** 上の監査は company-web の作成経路だけを見たもので、手動の DB 操作や
データ移行で作られた行までは否定できない。NULL 束縛の config 自体はローカルに 23 件実在し
（form / personalInfo / chat / 種別なし。`ending` は 0 件）、関連フィルタにマッチするのは 0 件であることを
実クエリで確認した。`ending` で同じ形の行が本番に無い保証が無い以上、保険の価値がある。

1. 生きているステップ行に束縛された config を優先（`jobRouteUrl: { deleted: false }` / `orderBy: { jobRouteUrl: { order: 'desc' } }`）
2. 見つからなければ**募集単位の config だけ**へ倒す（`jobRouteUrlId: null` / `id` 昇順）

**フォールバックを「従来の引き方」にしたままだと別の不具合が出る。** 素の `jobId` + `flowStepType` で倒すと、
**「終わりに」を削除したまま追加し直さない募集で、削除済みステップの本文が復活する**（残骸を拾うため）。
応募者は `interviewEndUrl` 経由で完了画面に到達できるので実際に見える。今回直している不具合そのものなので、
フォールバックの対象を `jobRouteUrlId IS NULL` の行だけに絞った。

| 募集が持つ config | 結果 |
|---|---|
| 生きた行に束縛された config がある | その本文（本来の修正） |
| 行に束縛されていない募集単位の config だけ | 従来の本文を維持 |
| 残骸しか無い | ヒットせず既定文言（正しい） |

優先分を行の並び順で後ろから採るのは、「終わりに」が万一複数あった場合に応募者が実際に到達するのが
フロー最後の行だから。リレーション越しの `orderBy` は実行時に落ちる書き方があるため、実クエリで
通ることを確認済み。

### 2 つの絞り込みが排他かつ網羅であることを実データで確認した

```
未削除の config 全件            291
  生きた行に束縛（優先分）      262
  募集単位（フォールバック）     23
  残骸（どちらにも掛からない）    6
```

262 + 23 + 6 = 291 で一致。重なりは 0 件。**残骸 6 件はローカルに実在した**（chat 4 / personalInfo 2。
`ending` は 0）。ending 以外でも既に発生しており、読み取りが行単位なので表面化していないだけ。

### テストがモックのせいで何も検証していなかった

`mockResolvedValueOnce` を積むだけのモックは `where` を無視するため、**絞り込みを外しても戻り値のテストが
通ってしまっていた**（落ちるのは引数アサーションだけ）。`where` を実際に適用する簡易 DB に置き換えたところ、
絞り込みを外すと期待どおり落ちるようになった。最終的に 19 件。

なお `getJobEntryMovieConfigMessages`（種別だけで 1 件引く汎用関数）は、その前提自体がこの不具合の原因であり他に利用者も無かったため削除した。

### 直さず報告にとどめたもの

- **保存の非アトミック性**: config と job-route-urls の 2 本に分かれているため、config が成功して job-route-urls が失敗すると、トーストは失敗でも本文は保存済みになる。API を 1 本化しないと直らない
- **残骸 config そのもの**: 読み取り側の回避だけ入れた。削除処理の修正はデータ削除を伴うため #2571 として起票
- **完了画面 2 つ**: `/interview-results/thank-you/{sessionId}`（`SimpleResult`）と `/interview-results/custom/{company}/{sessionId}` は本文を受け取る口が無い。どちらも「終わりに」の着地画面の選択肢ではなく、面接後の `interviewEndUrl` の行き先のためスコープ外

## PR

| リポジトリ | PR | base | 内容 |
|---|---|---|---|
| ilink | #2570 | release/20260915 | 409 の修正（「終わりに」＋診断） |
| ilink-frontend | #5500 | release/20260915 | 応募者側の読み取りを生きた行へ束縛 |
| ilink-frontend | #5501 | release/20260915 | 完了画面 4 種 + `Result` のリッチテキスト描画 |

3 本に依存関係は無い。関連 issue: #2571

## 動作確認

**ブラウザでの確認は 3 本とも未実施。**

- #2570: vitest 22 件成功。**追加した回帰テストが修正前のコードで失敗することを確認済み**（`expected 'POST' to be 'PUT'`）
- #5500: vitest 19 件成功。**ローカル DB に `ending` の config が 1 件も無く、データからの再現はできていない**。根拠はコードリーディングのみ
- #5501: vitest 54 件成功。対象コンポーネントに story が無く story でも未確認

いずれも tsc / eslint / prettier は通過。

### QA で見てほしい操作

1. 「終わりに」を削除 → 追加し直す → 本文を保存 → 応募者側に反映されること（#5500）
2. 本文に太字・下線・リンクを入れ、着地画面を 4 つそれぞれに切り替えて表示を確認（#5501）
3. 一度も保存していない「終わりに」で、本文を保存した直後に着地画面を変更 → 両方保存されること（#2570）

**#5500 は本番稼働中の募集の完了画面の文言を変え得る**（残骸を読んでいた募集が正しい本文を出すようになる）。意図した修正だが、変化が出たらこの PR を疑うこと。
