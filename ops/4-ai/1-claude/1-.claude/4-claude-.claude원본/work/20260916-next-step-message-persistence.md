# 採用フロー「次へ進む」文言・案内文の永続化 実装作業記録

作成日: 2026-09-16
最終更新: 2026-09-17
ステータス: 実装完了（DB 適用待ち / 一部 PR レビュー待ち）

## 概要

採用フロー設定画面で mock のままだった文言を永続化する。

- 対象 issue: #1958（案内文・「次へ進む」文言が全ステップで mock）/ #1688（「次へ進む」ラベル保存と最終ステップ非表示）
- 親 issue: #1648

## 保存先の調査結果

### `ending_message` はステップ行単位なら使える

`job_entry_movie_configs` は 8 種別のステップが共有する。`job_route_url_id` が unique なので
ステップ 1 行につき config 1 行。チャット / フォーム / 応募者情報のステップ行では `ending_message` は
**常に null** だった。エディタが全置換 payload で毎回 null を送って潰していたため。

- `recruitment-flow-contents/hooks/use-step-config-questions.hook.ts` の `DEFAULT_CONFIG_FIELDS`
- `personal-info-content/hooks/use-personal-info.hook.ts` の `buildPersonalInfoConfigPayload`

読み手を全て確認し、衝突が無いことを確認した。

| 読み手（ilink-frontend） | 絞り込み | 衝突 |
|---|---|---|
| `getEndingStepBodyText` | `flowStepType='ending'` | なし |
| `getMovieSeminarMessages` | `jobRouteUrlId` 一致 | なし |
| `lmi/entry-management-survey.server.ts` | `jobRouteUrlId` 一致 | なし |
| `entry-movie-question.server.ts` の募集横断集約 | 絞り込み無しだが `introMessage` のみ | なし |

企業側では録画選考の募集編集・プレビューが読むが、`getJobEntryMovieConfig` は種別無指定のとき
`flowStepType` nulls-first で募集単位行を先頭に固定するため、ステップ行は掴まない。

**`intro_message` は使わない。** `entry-movie-question.server.ts:256` が `flowStepType` 無しで
募集横断集約し `configs.find((c) => c.introMessage)` で拾うため、他ステップの文言が
録画選考の開始画面 overview に漏れる経路がある。

### 学歴 / 職歴の案内文には保存先が無かった

グループ単位の説明を入れるカラムがどこにも無い。応募者側は
`personal-info/mobile/hooks/use-personal-info-form.hook.ts` の `SECTION_DESCRIPTION` に
フロントで持たせている（コメントに「グループマスタに説明カラムが無いためフロントで補う」）。

スキーマ変更なしの案: `job_applicant_additional_info_configs` に**グループ単位の行**を作る。

- `user_additional_info_group_master_id` を入れ、`user_additional_info_master_id` は null（両方 nullable・FK あり）
- `remarks` = 案内文 / `is_enabled` = 表示 / 非表示
- 既存の読み出しはほぼ全て `userAdditionalInfoMasterId: { not: null }` で絞っており混ざらない
- 例外は ilink-frontend `src/libs/jobs.server.ts` の `enableCandidateAdditionalInfo` 判定。同じ絞りを足す必要がある
- 書き込みは `syncAdditionalInfoConfigs` が masterId キーでしか upsert しないため分岐追加が必要

**グループ行案は不採用。カラム追加（新テーブル）で進める。**

理由: 項目テーブルの読み手には `userAdditionalInfoMasterId` で絞っていないクエリが
**既に 1 つ見つかっている**（ilink-frontend `src/libs/jobs.server.ts` の `enableCandidateAdditionalInfo`）。
1 つ見つかるなら、BI や手書き SQL を含めて追いきれていないものがある前提で考えるべき。
「絞り込み不足のクエリが想定外の行を拾う」構造の不具合を直した直後に、同じ罠を新設しない。

採用した形: 新テーブル `job_applicant_additional_info_group_configs`（募集 × グループで 1 件）。
`guide_text` が案内文、`is_enabled` が表示 / 非表示。項目設定と同じ募集スコープに揃えたため、
1 募集に応募者情報ステップが 2 つあると案内文を共有する（項目設定も同じ挙動）。

### スキーマの状態（重要）

**ilink-frontend #5528 はマージ済み。ただし DB へは未適用。**

- `release/20260929` にはマイグレーションが入っている
- `release/20261027` には未到達
- **どの環境の DB にもテーブルは存在しない**

適用前に実装 PR（ilink #2615 / ilink-frontend #5532）をマージすると、モデルはあるのにテーブルが無い
状態になり落ちる。

**マージ済みになったことで、適用漏れに気づきにくくなっている。** PR が open のうちは「未適用」が
目に入るが、マージ後はリリースブランチに静かに乗っているだけになる。リリース前に
`prisma migrate deploy` の実施を確認すること。

### 案内文の要否をめぐる取り違え（2026-09-17）

案内文は一度「不要」と判断されて #5528 が close されたが、**取り違えによる誤判断**で、再オープンのうえ
マージされた。

原因: **同じ画面に 2 種類の文言があり、どちらも「案内文」と呼べてしまう**。

| 呼び分け | 位置 | 実体 | 要否 |
|---|---|---|---|
| セクション案内文 | フォーム途中（学歴・職歴の見出し下） | `job_applicant_additional_info_group_configs.guide_text` | **必要** |
| 「次へ進む」文言 | 最下部（ボタンの上） | `job_entry_movie_configs.ending_message` | **未確定** |

ユーザーの「応募者情報の最下部の表示は不要」という指示は後者を指していたが、前者（#5528）と
取り違えて close された。画面図で確認して判明。

**再発防止: 位置で区別して呼ぶ（フォーム途中 / 最下部）。**「案内文」だけでは通じない。

## 未保存時の扱い（最重要）

判断基準は「**今、応募者画面に実際に描画されているか**」。企業側エディタの mock 文言を既定値にすると、
既存の全募集で企業が書いた覚えのない文言が新規出現する（仕様追加になってしまう）。

| 文言 | 応募者側に今出ているか | 未保存時 |
|---|---|---|
| チャットの「次へ進む」上 | 出ている（`chat-interview-mobile.tsx` → `WORK_CONDITION_FINAL_MESSAGE`） | その実文言を既定値に |
| フォームの同上 | 出ていない | 何も描画しない |
| 応募者情報の同上 | 出ていない | 何も描画しない |
| AI面接の同上 | 「次へ進む」ボタン自体が無い | 対象外 |
| 学歴の案内文 | 出ている（`SECTION_DESCRIPTION.education`） | その実文言を既定値に |
| 職歴の案内文 | 出ていない（`work_history` キーが無い） | 何も描画しない |

企業側 mock は「…下のボタンを押して**ください**。」、応募者側の実文言は
「…下のボタンを押して**お進みください**。」で別物。既定値には応募者側の実文言を採用した。

## 「次へ進む」文言の要否は未確定

**最下部の「次へ進む」文言（`ending_message`）が必要かどうかは、2026-09-17 時点で未確定。**
ユーザーへ確認中。

#2604 はマージ済みだが、**未保存なら応募者側に何も描画しない**実装のため実害は無い
（チャットのみ既定値を持つが、それは元から出ていた文言）。外す判断になった場合は改めて対応する。

## 最終ステップ非表示

- 企業側: `contents/recruitment-flow/recruitment-flow.tsx` の `steps` は順序付き。
  `steps[steps.length - 1]?.id === selectedStep.id` で判定し `RecruitmentFlowContent` 経由で各ステップへ渡す
- 応募者側: `JobRouteUrl.order` がそれ以上の行が無ければ文言を描画しない（`getNextStepMessage`）。
  **「次へ進む」ボタン自体は残す**。ボタンは回答の保存を兼ねており、消すと保存手段が無くなる

応募者側は最終ステップで「次へ進む」を押すと `peekNext() === null` で同じ画面へ差し戻される
（`use-next-controller.hook.ts`）。この差し戻しループ自体は本対応の範囲外。

## 実装漏れ: 動画説明会に最終ステップ判定が渡っていなかった（2026-09-17 発覚）

### 症状

動画説明会ステップを最後尾に置くと、企業側の「次へ進む」ブロックが出たままになり、
応募者側にも保存済みの文言が出ていた。他 3 種別（チャット / フォーム / 応募者情報）では非表示になる。

### 原因: 判定を後から足したときの配線漏れ

| 変更 | 日付 |
|---|---|
| 動画説明会の「次へ進む」文言対応（#2574） | 2026-09-13 |
| 最終ステップ非表示の判定を追加（#2604） | 2026-09-16 |

動画説明会の文言ブロックが**先に**入っていた。あとから `isLastStep` を追加したとき、**そのとき触っていた
3 種別にしか渡さなかった。** 動画説明会は既に自前のブロックを持っていたため、追加の対象から漏れた。

`RecruitmentFlowContent` の `switch` で `MOVIE_SEMINAR` だけ `isLastStep` を渡していない、という形。
**型チェックでもテストでも検出できない**（prop が optional で、渡さなくても既定値で動くため）。

### どう見つかったか

**QA 項目書の担当が実装を読んで発見した。** 自動検出できない種類の漏れなので、記録に残す。

### 再発防止の観点

- **横断的な prop を後から足すときは、その prop を使う全種別を洗い出す。** 「今触っているファイル」を
  起点にすると、同種の機能を既に持つ他の種別が漏れる
- `RecruitmentFlowContent` の `switch` は種別ごとに prop が違うため、**渡し漏れが目視でしか分からない**。
  横断的な prop を増やすときはここを一覧で確認する

### 対応

- ilink #2624: 企業側。`MOVIE_SEMINAR` 分岐へ `isLastStep` を渡し、最終ステップではブロックを非表示
- ilink-frontend #5534: 応募者側。後続ステップ有無の判定を `hasNextStep` に切り出し、
  `getMovieSeminarMessages` の `next` も同じ判定を通す。案内文（`guide`）は動画の見方の説明なので
  最終ステップでもそのまま出す

**ボタンは他 3 種別と揃えて残した。** 動画説明会のボタンは `goToNext()` を呼ぶだけで保存を兼ねていない
（`use-job-content-confirm.hook.ts`）ため消しても保存は失われないが、ここだけ挙動を変えると
種別ごとの差異が増えるため。

## AI面接ステップ

### 当初の状態

- 最下部のブロックは CLOSING セクションの `content`（= 面接の最後に AI 面接官が話す内容）を表示していた
- しかし `saveNextLabel` はローカル state を更新するだけで mutation を呼ばず、**編集が黙って捨てられていた**
- AI面接ステップは `ENTRY_MOVIE_CONFIG_FLOW_STEP_TYPES` から除外されており config 行を持たない
- 応募者側にこのステップの「次へ進む」ボタンも案内文も無い（面接完了で自動遷移）

### 経緯

1. 当初は「結線 + ラベル修正」で進めた（保存できるようにする方向）
2. **ユーザー判断で結線を取りやめ、表示のみに変更**（2026-09-17）。ラベル修正とボタンプレビュー削除は維持

### 最終決定: 表示のみ（編集させない）

編集導線（✎・編集状態・保存）を削除し、見出し「締めのあいさつ」と補足だけ残す。
「次へ進む」ボタンのプレビューも削除したまま。

**次にここを触る人へ: なぜ表示のみなのか**

1. AI面接のセクション本文は**どの項目も UI から編集できない**のが既存仕様。この欄だけが例外だった
2. 表示のみ化で**失われる機能は無い**。元の保存はローカル state の更新だけで mutation を呼んでおらず、
   リマウントで消えていた
3. ここに出ているのは応募者画面のフッター文言ではなく**面接官の発話**。「次へ進む」の見出しのまま
   保存へ結線すると、フッターを直したつもりで発話が変わる

編集できるようにするなら、まず 1 の既存仕様（本文を編集させない方針）ごと見直す必要がある。
この欄だけ編集可能に戻すと、また唯一の例外になる。

### 調査で分かったこと

**AI面接のセクション本文は、どの項目も UI から編集できない仕様だった。** 編集フォームの質問内容の
入力欄が両画面とも固定 disabled。

- v1（旧アジェンダ画面）: `src/components/features/agenda-item-form/agenda-item-form.tsx:250`
- v2（採用フロー）: `.../ai-interview-content/agenda-item-edit-form.tsx:161-164`

つまり**編集できるように見えるのはこの欄だけで、それが唯一の例外**だった。表示のみにすることで
他の全セクションと同じ扱いに揃う。

クロージングの編集導線を経路ごとに確認した結果:

| 経路 | 状況 |
|---|---|
| v2（採用フロー）| 項目カードとして描画されない（`SECTION_CATEGORY.CLOSING ? null :`） |
| v1（旧アジェンダ画面）| カードは描画されるが ✎ / 複製 / 削除 / 並べ替えが `isFixedSection` で全て無効 |
| 編集フォーム | 質問内容の入力欄が両画面とも disabled |
| テンプレート適用 | `initialQuestion` を送らないためマスタ既定値に戻るだけ（`src/types/agenda.ts:409`） |
| セクション選択 | クロージングのマスタは全ピッカーから除外され、追加もできない |

**結論: 製品 UI からクロージングの発話を変更する手段は無い。** ただし表示のみ化が奪ったものではなく、
元から編集は保存されていなかった。初期値はマスタ CSV 由来
（`prisma/seeds/master/csv/interview-section-masters.csv:3`）。

### 残る論点（未対応・報告のみ）

**サーバー側にカテゴリのガードが無い。** `PUT .../interview-config/{sectionId}` に `initialQuestion` を
直接投げるとクロージングの発話を書き換えられる（`[sectionId]/route.ts:45-47`）。
`POST .../sections` と全置換の `PUT .../interview-config` も同様。画面からは到達しない。

**ガードを足す場合は影響範囲の確認が要る。** 募集の複製とテンプレート適用が同じ経路を使っているため、
カテゴリで弾くとそれらが壊れる可能性がある。今回は事実の報告にとどめ、issue 化は別途判断とした。

**募集の複製はクロージングの `initialQuestion` をそのままコピーする**
（`interview-config.server.ts:370-388`）。複製由来の募集には非 null の値が入っている可能性があり、
表示のみの画面はマスタ既定値ではなくその値を出す。**挙動としては正しい**（その募集の実際の発話がその値）。
「既定値と違う文言が出ている」という報告が来たときの原因になるため記録しておく。

## PR

| PR | repo | base | 内容 |
|---|---|---|---|
| #2603 | ilink | `release/20260929` | 文言カードを採用フロー共通へ切り出す（**マージ済み**） |
| #2604 | ilink | #2603 にスタック | 「次へ進む」文言の永続化＋最終ステップ非表示（**マージ済み**） |
| #2610 | ilink | `release/20260929` | AI面接の締めのあいさつを表示のみにする（**未マージ**） |
| #2624 | ilink | `release/20260929` | 動画説明会にも最終ステップ判定を渡す（**未マージ**） |
| #2607 | ilink | `main` | 本作業記録（**未マージ**） |
| ilink-frontend #5527 | ilink-frontend | `release/20260929` | 応募者側で保存値を描画（**マージ済み**） |
| #2615 | ilink | `release/20260929` | 企業側のセクション案内文の永続化（**DB 適用後にマージ**） |
| ilink-frontend #5528 | ilink-frontend | `release/20260929` | グループ案内文のスキーマ追加（**マージ済み・DB 未適用**） |
| ilink-frontend #5532 | ilink-frontend | `release/20260929` | 応募者側でセクション案内文を DB から出す（**DB 適用後にマージ**） |
| ilink-frontend #5534 | ilink-frontend | `release/20260929` | 動画説明会も最終ステップでは文言を出さない（**未マージ**） |

残りのマージ順: #2610 と #2607 はいつでも可。#2615 / #5532 は **DB 適用後**。

## TODO管理

### Phase 1: 「次へ進む」文言（完了）
- [x] 動画説明会の最終ステップ判定の漏れを修正（#2624 / ilink-frontend #5534）
- [x] 保存先の調査と衝突確認
- [x] MessageCard の共通化
- [x] チャット / フォーム / 応募者情報の永続化
- [x] 最終ステップ非表示（企業側・応募者側）
- [x] 応募者側の描画

### Phase 2: 応募者情報の案内文（DB 適用待ち）
- [x] 保存先の決定（新テーブル `job_applicant_additional_info_group_configs`）
- [x] スキーマ定義（ilink-frontend #5528・マージ済み）
- [x] 企業側エディタの案内文カードの永続化（#2615）
- [x] 応募者側で `SECTION_DESCRIPTION` を DB 由来へ（ilink-frontend #5532）
- [ ] **DB への適用（ユーザー判断待ち）。適用まで #2615 / #5532 はマージしない**

### Phase 3: AI面接（完了・デザイン確認待ち）
- [x] 編集導線を削除し表示のみにする（#2610）
- [x] 見出しを「締めのあいさつ」に変更し補足を添える
- [x] 「次へ進む」ボタンのプレビューを削除
- [ ] デザイン確認（Figma に定義が無く実装側の判断のため）
- [ ] （別途判断）クロージングの発話を変更する手段を用意するか
- [ ] （別途判断）サーバー側のカテゴリガード

## テスト・確認事項

### 実行したコマンド

```bash
# company-web（Node 24.19.0。vitest だけ 22.22.2）
node_modules/.bin/tsc --noEmit -p tsconfig.json
node_modules/.bin/vitest run src/components/features/agenda src/components/contents/recruitment-flow
bash .claude/skills/pr/sh/quality-gate.sh

# ilink-frontend（Node 22.23.2）
node scripts/run-prettier-on-tracked.mjs --write
node_modules/.bin/eslint src --max-warnings=0
node_modules/.bin/tsc --noEmit -p tsconfig.test.json
node_modules/.bin/vitest run src/libs/job-entry-movie-config.server.test.ts src/components/contents/recruitment-flow
```

### 新規テストが修正前に落ちることの確認

`origin/release/20260929` の worktree へテストだけコピーして実行して確認した。

| 対象 | 結果 |
|---|---|
| 「次へ進む」文言（#2604） | 8 件中 7 件が fail（残り 1 件は「null を送る」ケースで、修正前も常に null を送るため通る） |
| AI面接の締めのあいさつ（#2610・結線版） | 6 件中 4 件が fail |

#2610 はその後「表示のみ」へ作り直したため、テストも表示の検証（5 件）へ書き換えた。
表示のみ化は編集導線を消す変更なので「修正前に落ちる」検証は当てはまらない。

セクション案内文（#2615 / #5532）は新規テーブル・新規ファイルのため、修正前は import 自体が成立せず
「落ちることの確認」に意味が無い。代わりに、応募者側の既存テストが
**学歴の文言が消えない / 職歴に文言が出ない**を守り続けることで担保する
（`resolveGroupGuideText` の 14 件と、hook の説明文テスト）。

### 既存の失敗（本対応と無関係）

`release/20260929` 時点で company-web の vitest は 8 件 fail する。
`entry-management-survey-editor` 7 件・`use-interview-config.hook` 1 件。
pristine な worktree で同じ 8 件が落ちることを確認済み。

### 未検証

- 実ブラウザでの往復（保存 → リロード → 再表示）
- 応募者側の実表示

## トラブルシューティング

### 問題: 共有 node_modules の Prisma Client が消え tsc が 226 件失敗

**症状**: `Namespace '...'.Prisma' has no exported member 'JobEntryMovieConfigWhereInput'` が多発。
本体チェックアウト側でも同じく 225 件失敗した。

**原因**: worktree の `services/company-web/node_modules` を本体へ symlink した状態で pnpm 系コマンド
（`quality-gate.sh` の `pnpm run format`）を実行すると、pnpm が deps を再解決して
本体の `node_modules/@prisma/client` を別 worktree の `.pnpm` ストアへ張り替える。
複数エージェントが並行して pnpm を叩くと互いのストアを指し合う。

**解決策**: worktree 側で symlink をやめ、`pnpm install` + `pnpm exec prisma generate` を実行して
worktree 専用の node_modules を持たせた。以後は他エージェントの操作の影響を受けない。

**この手順を worktree 作業の標準とする**（symlink は使わない）。引き金が品質ゲート自身なので、
symlink のまま `quality-gate.sh` を流す限り再発する。
