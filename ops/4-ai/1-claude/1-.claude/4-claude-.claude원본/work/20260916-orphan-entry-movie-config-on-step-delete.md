# 採用フローのステップ削除で job_entry_movie_configs が残る問題 作業記録

作成日: 2026-09-16
最終更新: 2026-09-16
ステータス: 実装中（PR 3 本。バックフィルは未実行）

## 概要

採用フローのステップを削除しても、その行に束縛された `job_entry_movie_configs` が論理削除されず残る。
同じ削除処理で動画セミナー（`seminar_infos`）は道連れに削除されているため、設定だけが取り残される非対称な状態だった。

- 関連 issue: #2571
- 読み取り側の回避（「終わりに」本文）: ilink-frontend #5500 で対応済み
- 本記録の対象: 原因側（削除時に config を消す）と、既に溜まった残骸の掃除

## 調査結果

### ai-backend は無関係

`job_entry_movie_configs` / `entry_movie_questions` / `entry_movie_question_choices` /
`user_entry_movie_answers` / `job_route_urls` を全ブランチで grep して 0 件。
`applicant_summary.py` の docstring に `job_route_urls.step_access_uid` が出るが、DB は引いていない。

### 応募者側 (ilink-frontend)

回答テーブルは誰も削除しないため行は残る。描画は「設問を引いて回答をぶら下げる」向きなので、
config を消すと削除済みステップの画面は 0 件になるが、**ステップ行が消えている時点でその画面には到達できない**。

`getEntryMovieQuestions` は `jobRouteUrlId` 未指定時に jobId + flowStepType だけで設問を引く。
残骸の設問が生きているステップの画面に混ざり得るため、config を消すとこちらは改善する。

`getEntryMovieDashboard` / `getEntryMovieStartConfig` は生きた config が 1 件も無いと 404 になるが、
どちらも flowStepType を問わない jobId 単位なので、募集単位 config（`flow_step_type IS NULL`）が残っていれば踏まない。

### 企業側 (company-web) — 先に直す必要がある箇所

面談ログ詳細の**チャットログ・フォーム・履歴書**の 3 タブが、行ではなく**種別**で config を引いている。

- `session-detail-tabs/components/chat-log-tab/hooks/use-get-chat-log.hook.ts`
- `session-detail-tabs/components/form-detail-tab/hooks/use-get-form-detail.hook.ts`
- `session-detail-tabs/components/resume-detail-tab/hooks/use-get-resume.hook.ts`

サーバ側 `getJobEntryMovieConfig` は `orderBy id asc` で最古の 1 件だけを返し、
回答は user×job で別に取るため、**設問一覧に無い回答は黙って捨てられる**。

ここは選考担当が応募者の提出済み回答を読む画面なので、config を消すと以下の退行が出る。

| 募集の状態 | 対処前 | config だけ消した場合 |
|---|---|---|
| チャット 1 つ・削除歴なし | 正常 | 変化なし |
| チャット削除 → 作り直した | 残骸を掴み、新ステップの回答が消える | 生きたステップを掴む（改善） |
| チャット削除 → 作り直していない | 残骸を掴むので旧回答は見える | 404 → タブが黙って空になる（**退行**） |
| 生きたチャットが 2 つ | 古い方だけ表示（既に壊れている） | 変化なし |

`chat` / `form` は単一インスタンス制限の対象外（`STANDARD_SINGLE_INSTANCE_FLOW_STEP_TYPES` は
aiInterview / personalInfo / ending のみ）なので、**この 3 タブは残骸が無くても既に壊れている**。

そのため**読み取り側の耐性化を先に入れる**（PR 1）。種別スコープ読みを
「その種別の config を論理削除済みも含めて全件束ね、設問を連結して返す」形に変え、
閲覧側は `isDeleted` を見て「削除済み由来かつ回答が無い設問」を落とす。

「回答起点にする」案は単独では成立しない。未回答の設問が出せなくなるため
（チャットログは未回答でも AI 発言を出す仕様、フォームは未回答行を出す仕様）。
「論理削除済みも含める」だけの最小案も、最古 1 件を掴む挙動が残るので
削除して作り直した募集で削除済みの方を掴み、PR 2 と矛盾する。

この経路を変えても保存側には当たらない。**編集画面は全て `?jobRouteUrlId=` の行スコープ読み**で、
`?flowStepType=` を使っているのはこの 3 タブだけであることを確認済み。

### 募集複製

`cloneEntryMovieConfigsForJob` は jobId で config を引くが、`routeUrlIdMap` に無い行はスキップするため
残骸はコピーされない。

**`job_route_url_id` を null に戻してはいけない。** セミナー削除（`seminars.server.ts`）は unique 制約回避のため
null にしているが、config で同じことをすると募集単位 config と区別できなくなり、複製でコピーされるようになる。
行 id は再採番されないので config 側は null 化不要。

## 実装

### PR 1: 読み取り側の耐性化

`getJobEntryMovieConfig` の種別スコープ読みを全 config 統合へ変更し、設問に `isDeleted` を持たせる。
設問・選択肢も `deleted` で絞らない（選択肢を絞ると選択式の回答がラベルを解決できず空欄になる）。

設計上の決めごと（PR 1）:

| 論点 | 決めたこと | 理由 |
|---|---|---|
| 新旧の設問が同じセッションに並ぶ | 両方出す。区別ラベルは付けない | 片方を隠すと「回答したはずのものが無い」か「設定したはずの設問が無い」のどちらかが起きる |
| 設問の並び順 | config を作成順（id 昇順）→ config 内は設問グループ位置 → グループ内位置 | 古いステップの設問から並び、応募者が通った順に近くなる。削除済みを後ろへ寄せると作り直した設問より後に古い回答が出て読みにくい |
| スカラー項目の代表 config | 生きた config を優先。全て削除済みならその中の最古 | 全滅時に 404 を返すと、ステップを消しただけで提出済みの回答が読めなくなる |
| E2E フィクスチャ | 追随不要 | 3 つとも `applyConfig` が POST / PUT に送るリクエストボディで、GET のレスポンスと突き合わせていない。型も `QuestionFixture` という別型 |

### PR 2: 原因側の修正

`deleteJobRouteUrl`（`services/company-web/src/libs/job-route-urls.server.ts`）で、行に束縛された config と
その配下（設問グループ・設問・選択肢）を**行の論理削除と同一トランザクションで**論理削除する。

片方だけ成功すると「生きているステップの設定が消える」ため、残骸が残るより悪い状態になる。
セミナー削除は GCS I/O を伴うためトランザクション外で先に実行し、失敗時はステップを残す（従来どおり）。

カスケード本体は `job-entry-movie-configs.server.ts` に `softDeleteEntryMovieAssetsByConfigId` として切り出し、
既存の `softDeleteEntryMovieAssetsByJobId` と共用する。設問グループはこれまでどの経路でも論理削除されていなかったため、
ここで併せて消すようにした。

`toBigIntId` は `job-entry-movie-configs.server.ts` が `job-route-urls.server.ts` から import しており、
逆向きの import を足すと libs に循環が生まれるため `src/utils/big-int-id.ts` へ出した（libs に既存の循環は無い）。

### PR 3: 再発防止

ステップ行に束縛されるテーブルを増やしたら削除にも足すこと、種別スコープ読みを保存対象の決定に使わないこと、
の 2 点を制約コメントとして残す。

## 既存残骸のバックフィル

**SQL は用意するが実行しない。本番適用は人が判断する。**
本番の件数は未確認。まず数えてから、提出済み回答が無いものだけを先に消す方針。

手順書と SQL: [20260916-orphan-entry-movie-config-backfill.sql](20260916-orphan-entry-movie-config-backfill.sql)

ローカル DB の実測（2026-09-16 時点）:

| 区分 | 件数 |
|---|---|
| 未削除の config 全件 | 291 |
| 生きたステップ行に束縛 | 262 |
| 募集単位（`job_route_url_id IS NULL`） | 23 |
| 残骸（削除済み行に束縛） | 6 |

残骸 6 件は chat 4 / personalInfo 2。うち**同種別の生きた config を持つ募集は 0 件**（＝乗っ取りは起きていない）、
**残骸配下の設問への提出済み回答も 0 件**（＝今バックフィルしても誰の画面からも何も消えない）。

## TODO管理

### Phase 1: 読み取り側の耐性化（PR 1）
- [x] 影響範囲の調査（ai-backend / 応募者側 / 企業側 / 募集複製 / トランザクション範囲）
- [x] 種別スコープ読みを全 config 統合へ変更し、設問に `isDeleted` を持たせる
- [x] チャットログ・フォームで「削除済み由来かつ回答が無い設問」を落とす
- [x] ユニットテスト（修正前のコードで落ちることを確認済み）
- [ ] QA

### Phase 2: 原因側の修正（PR 2）
- [x] `deleteJobRouteUrl` で config + 設問グループ + 設問 + 選択肢を同一トランザクションで論理削除
- [x] `libs` の循環を避けるため `toBigIntId` を `src/utils/big-int-id.ts` へ移動
- [x] ユニットテスト（修正前のコードで落ちることを確認済み）
- [ ] QA

### Phase 3: 再発防止（PR 3）
- [x] 制約コメント

### Phase 4: バックフィル
- [ ] 本番で件数を数える（残骸総数と、提出済み回答の有無による内訳）
- [ ] 回答 0 件の残骸を論理削除
- [ ] 回答がぶら下がる残骸の扱いを業務判断

### Phase 5: 別対応（この issue の範囲外）
- [x] `softDeleteEntryMovieAssetsByJobId` の `findFirst` 問題を issue 化（#2609）
- [ ] `lmi_entry_management_survey_configs` も同じ非対称を持つ（読み取りは全て行単位なので現時点では無害。ローカル残骸 0 件）
- [ ] #2609 `softDeleteEntryMovieAssetsByJobId` は `findFirst` で 1 件しか消さないため、募集削除時に他ステップの config が残る

## 調査時の注意

メインの作業ディレクトリは古い `ilink` ブランチ（8a8fec67）を指していることがある。
**調査は `origin/release/20260929` を明示して grep する。** 現在の main にも release にも存在しない
`chat-answers-section` / `form-answers-section` を調査対象にしてしまい、退行箇所を誤って報告した。

## 未検証

- 面談ログ詳細 3 タブの実画面での挙動
- E2E `src/e2e/specs/pages/recruitment-flow/form-content.spec.ts` の「ステップ削除 → 再追加（F-6）」は
  「設問 config は削除されない」を前提にコメントしている。アサーション自体は修正後も通る想定だが未実行
- 型チェックは実行済み。`origin/release/20260929` をそのまま置いた worktree と出力が完全一致（どちらも 8 件、`users/[userId]/route.ts` 7 件と `harutaka-logo.tsx` 1 件）で、3 本とも型エラーの増加は無い
