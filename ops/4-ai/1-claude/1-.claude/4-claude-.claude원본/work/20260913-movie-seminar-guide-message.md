# 動画説明会ステップの案内文 永続化 実装作業記録

作成日: 2026-09-13
最終更新: 2026-09-13
ステータス: 実装完了（PR レビュー待ち）

## 概要

採用フロー「動画説明会」ステップのエディタにある案内文カード（既定「このサイトは他人には
共有しないでください。…」）は保存 API を持たない mock で、編集して保存してもリロードすると
既定文言に戻っていた。企業から「編集できるのに変えられない状態で問題ないか」という
問い合わせがあり、実際に変更できるようにする依頼を受けた。

企業側の保存と、応募者側での反映の両方を実装した。

## 調査結果

### 問題の構造

| 側 | 実装 | 状態 |
|---|---|---|
| 企業（company-web） | `movie-seminar-content.tsx` の `DEFAULT_MESSAGE_CONTENT` | ローカル state のみ。保存 API 無し |
| 応募者（ilink-frontend） | `movie-seminar-mobile.tsx` の `VIDEO_CAUTION_MESSAGE` | ハードコード |

既存 issue: #1958（案内文・「次へ進む」文言が全ステップで mock）。

### 転用できた既存の仕組み

診断ステップ（`entryManagementSurvey`）が同じ問題を解決済みだった。

- 保存先: `job_entry_movie_configs` の `intro_message` / `ending_message`
- ステップの行（`job_route_urls.id` = `jobRouteUrlId`）単位に束縛（`@unique`）
- 企業側: `use-entry-management-survey-messages.hook.ts`（GET → 既存なら PUT / 無ければ POST）
- 応募者側: `libs/lmi/entry-management-survey.server.ts` の `getEntryManagementSurveyMessages`

「終わりに」ステップ（#2179 / PR #2200）も同じ経路で `endingMessage` を保存している。

スキーマ変更は不要。`SeminarInfo` には案内文を置ける列が無く（`seminarOverview` は
`public/` 経路専用で意味が違う / #1944 参照）、ilink-frontend 側での migration も避けられた。

### 設計判断

1. **案内文は 1 つに固定した。** 応募者画面は動画一覧の上に 1 文出すだけで、複数メッセージを
   動画の間に挟む表現先が無い。エディタ側の追加・複製・削除・並べ替えを残すと「保存したのに
   反映されない」が別の形で残るため廃止し、診断ステップと同じ固定カードにした。
2. **既定文言は応募者側の文言を正とした。** エディタ側 mock は「スマートフォン**でも**動画視聴は」、
   応募者側は「スマートフォン**での**動画視聴は」で 1 文字違っていた。応募者が現に見ている方を
   共有既定値にしないと、未保存の全募集で表示が変わってしまう。
3. **`ENTRY_MOVIE_CONFIG_FLOW_STEP_TYPES` に `movieSeminar` を追加した。** 従来は
   「設定は SeminarInfo が持つ」として除外されていたが、案内文は動画の設定ではなく表示文。
4. **空欄保存は弾く。** 空で保存すると応募者側が既定文言へ倒れ、消したつもりの文言が残るため。
5. **応募者側は既存の汎用ヘルパを使わず、行スコープの取得関数を新設した。**
   `libs/job-entry-movie-config.server.ts` の `getJobEntryMovieConfigMessages(jobId, flowStepType)` は
   JSDoc のとおり**「1 募集 1 つに限られる種別が対象」**で、`flowStepType` だけで `findFirst` する。
   動画説明会は 1 募集に複数置けるため、これを使うと 2 つ目のステップが 1 つ目と同じ案内文を出す。
   診断ステップ（`entry-management-survey.server.ts`）と同じ `jobRouteUrlId` 単位の取得にした。

### 落とし穴

- config 保存 API は**全置換契約**。案内文だけ保存する場合も config 全項目を送る必要がある
  （`DEFAULT_CONFIG_FIELDS`）。ただし `syncAdditionalInfoConfigs` は空配列で early return、
  `syncQuestions` は当該 config スコープのみなので、他ステップを巻き込まない。
- PUT は `/job-entry-movie-configs/{configId}`（`updateJobEntryMovieConfigById`）を使う。
  `/job-entry-movie-configs` 直下の PUT（`putJobEntryMovieConfig`）は **Job 本体の title を
  書き換える**ため使ってはいけない。
- **`configId` はレンダー時点の値を使ってはいけない。** 新規作成（POST）の直後、再取得が返る前に
  もう一度保存すると 2 度目も POST になり `job_route_url_id` の unique 違反で 409 になる。
  保存直前に `queryClient.getQueryData` から読み、POST のレスポンスが返す id を
  `setQueryData` で即座に入れる。**診断ステップと「終わりに」には同じ穴が残っている**
  （どちらもレンダー時点の `data.configId` を見ている / 本対応では触っていない）。
- GET に `jobRouteUrlId` を付け忘れると募集単位の config へフォールバックし、別ステップの
  設定を掴む。掴んだまま PUT すると上書きするので、クエリは必ず付ける。
- 行の `flowStepType` と body の値が一致しないと 404。文言は "Job route url not found" で、
  種別不一致が原因だとは読み取れない。
- `movie-seminar-content.test.tsx` は #2458（画面全体の保存ボタン廃止）に追随しておらず、
  base の時点で 6 件すべて失敗していた。現行仕様へ書き直した。
- **E2E も同じ理由で base から壊れていた。** `movie-seminar-content.spec.ts` の `content.save()` を
  使う 5 ケース（M-2 ×2 / M-4 / M-5 / M-7）が保存フッター前提のまま。`src/e2e` は lint も
  型チェックも掛からないため自動では気づけない。現行 UI へ追随させた（Playwright は未実行）。
- #2458 以降、**セミナーは動画を登録したときにしか作られない**。動画登録には実ファイルの
  アップロード（GCS 直 PUT）が要るため、セミナーの作成・更新・削除を伴う E2E は書けない。
  該当ケースは理由付きで `test.fixme` にした。

## PR

| リポジトリ | PR | base | 内容 |
|---|---|---|---|
| ilink | #2564 | release/20260915 | 企業側の保存（config の `intro_message`） |
| ilink-frontend | #5489 | release/20260915 | 応募者側の表示（保存値を読む） |

未保存時は両方とも既定文言へ倒れるため、**マージ順の依存は無い**。

## 残件

- 同じ画面の「次へ進む」ブロックの文言（`DEFAULT_NEXT_LABEL`）は mock のまま。応募者側に
  この文言を出す場所が現状無く、表示するか自体が仕様判断のため見送った（#1688 / #1958）。
- 動画一覧の見出し「業務内容を紹介する動画をご覧いただけます。」もハードコードのまま。
- `public/` 経路（`movie-seminar-header.tsx`）の同文言は未対応。採用フローの応募者は通らない。
- 両 PR マージ後に release/20260929・release/20261027 へ backmerge が必要。

### backmerge で 1 行コンフリクトする（解決方法まで確定済み）

`ENTRY_MOVIE_CONFIG_FLOW_STEP_TYPES` は release ごとに中身が違う。

| ブランチ | 配列の中身 |
|---|---|
| main / release/20260915 | chat / form / personalInfo / myPage / ending / entryManagementSurvey |
| release/20260929 / 20261027 | 上記に **`entryMovie`** を form の次へ挿入済み |

本対応は 20260915 側で末尾に `movieSeminar` を足すため、配列そのものは行が違い自動マージされる。
一方 `job-entry-movie-configs.server.test.ts` の `INVALID_FLOW_STEP_TYPE_ERROR` は**同一行を両側が
編集する**ためコンフリクトする。正しい解決は両方を配列順どおりに含めた次の文字列。

```
'flowStepType must be one of chat / form / entryMovie / personalInfo / myPage / ending / entryManagementSurvey / movieSeminar'
```

片側を採るとテストが落ちるので気づける（silent failure にはならない）。

## 動作確認

ローカル自動テストのみ実施。ブラウザでの確認は未実施。

- company-web: `movie-seminar-content.test.tsx` 11 件 / `use-movie-seminar-guide-message.hook.test.ts` 11 件 /
  `job-entry-movie-configs.server.test.ts` 91 件 すべて通過。lint / format も通過。
- **E2E（Playwright）は未実行。** CI で走らず、エージェント環境では `next/font/google` が外部へ
  到達できず全ページ 500 になるため（[[reference-e2e-blocked-by-google-fonts-sandbox]]）。
  型チェック（tsc 直接）と Prettier のみ通している。
- ilink-frontend: `movie-seminar-messages.server.test.ts` 7 件 を追加し、`src/libs` と
  `src/components/contents/recruitment-flow` の 631 件が通過。lint / format / tsc も通過。
