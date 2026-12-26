# チャットのセクション対応（質問追加セレクター / 単一選択の遷移先）実装作業記録

作成日: 2026-09-18
最終更新: 2026-09-18
ステータス: 計画中（調査のみ完了・実装未着手）

## 概要

採用フロー「チャット」ステップに対して、以下の 3 点を実現するための調査と実装計画。

1. 「質問を追加」ボタンをセレクター化し、「質問を追加」「セクションを追加」を選べるようにする
2. 応募者情報で使われているセクション表現を、チャットでも追加できるようにする
3. 単一選択の選択肢にある「次に進む」の選択肢として、セクションを指定できるようにする

関連 issue: 未起票

## 現状調査

### チャットの質問追加 UI

アジェンダ v2 の入口は `services/company-web/src/app/(entry)/jobs/[jobCode]/dashboard/agenda/recruitment-flow/page.tsx`。
選択したステップ種別に応じて `recruitment-flow/recruitment-flow-content.tsx` が `ChatContent` / `PersonalInfoContent` などを切り替える。

- `recruitment-flow-contents/chat-content/chat-question-editor.tsx:39`
  - 設問をフラットな `ChatQuestion[]` で保持する
  - 末尾の「質問を追加」は通常の `Button`
  - `handleAdd()` は `createChatQuestion('message')` を末尾に足すだけで、セクションの概念が無い
- `recruitment-flow-contents/chat-content/chat-question.ts:13`
  - 選択肢の遷移は `next` と `reject` の 2 種類のみ
- `recruitment-flow-contents/chat-content/chat-question-card.tsx:69`
  - 単一選択・複数選択の両方で、各選択肢に「次に進む / 選考終了」の `Select` を表示する
- `recruitment-flow-contents/chat-content/chat-content.tsx:24`
  - GET 応答の `choice.disqualifies` を `reject`、それ以外を一律 `next` として復元する
  - `choice.nextGroupUid` は読み捨てている

セレクター UI はフォーム側に近い実装がある。

- `recruitment-flow-contents/form-content/form-editor.tsx:183` の `AddQuestionDropdown`
  - 「質問を追加」をドロップダウンで出すため、表示・操作パターンとして再利用できる
- Git 履歴 `3b1a7de0` に、現在は削除済みの `form-section.tsx` とセクション CRUD の mock 実装がある
  - セクションタイトル・並べ替え・削除・配下への質問追加を持っていたが、現行 API には結線されていない

### 応募者情報のセクション

`recruitment-flow-contents/personal-info-content/personal-info-content.tsx:37` の `SectionConfig` と `SECTIONS` が表示を定義している。

- `SECTIONS` は「基本情報 / 学歴 / 職歴」等をソースコードに固定した配列
- セクション見出し UI は `personal-info-content.tsx:260`
- ユーザーが任意のセクションを追加・削除・名称変更する機能は無い
- 項目の所属先は `UserAdditionalInfoGroupMaster` で決まり、募集別の表示・必須設定は `JobApplicantAdditionalInfoConfig` に保存する
- `JobApplicantAdditionalInfoGroupConfig` はセクションそのものではなく、学歴・職歴グループの案内文と表示状態を保存するもの
  - `services/company-web/prisma/schema.prisma:1332`
  - `personal-info-content/hooks/use-personal-info-group-guides.hook.ts:39`

したがって、応募者情報の DB エンティティをチャットへ直接流用するのは不適切。
**再利用するのはセクション見出しの見た目・操作部品まで**とし、チャットの永続化には既存の `EntryMovieQuestionGroup` を使う。

### 単一選択の「次に進む」

現在 UI が指定できる遷移は 2 種類のみ。

- `next`: 通常の順送り
- `reject`: `EntryMovieQuestionChoice.disqualifies = true` として保存し、選考 NG メッセージを表示

保存時は `chat-content/hooks/use-chat-questions.hook.ts:88` の `toChoicePayloads()` が、すべての選択肢に
`nextQuestionUid: null` を設定する。`nextGroupUid` は payload 型にも存在しない。

一方、DB と読取処理にはセクション遷移の仕組みがすでにある。

- `EntryMovieQuestionChoice.nextGroupUid` / `EntryMovieQuestion.nextGroupUid` / `EntryMovieQuestionGroup.uid`
- `services/company-web/src/utils/entry-movie-branching.ts:75` の `resolveVisibleQuestionIds()`
  - 単一選択の回答にある `choice.nextGroupUid` から遷移先セクションを解決する
  - 複数選択は分岐対象外
  - 条件付きセクションは通常の順送りではスキップし、明示的に参照された場合だけ表示する

つまり **実行時の分岐モデルは存在し、管理画面の保存経路だけが未対応**。

### DB スキーマと API

既存モデルは `services/company-web/prisma/schema.prisma:1396` 以降。

- `JobEntryMovieConfig`: チャットステップの `JobRouteUrl` と `jobRouteUrlId` で 1 対 0/1
- `EntryMovieQuestionGroup`: config に属するセクション。`uid` / `name` / `position` を持つ
- `EntryMovieQuestion`: `entryMovieQuestionGroupId` でグループに所属できる
- `EntryMovieQuestionChoice`: `nextGroupUid` で遷移先グループを論理参照する

`nextGroupUid` は外部キーではなく、同一 config 内の `EntryMovieQuestionGroup.uid` を参照する文字列。

GET（`services/company-web/src/libs/job-entry-movie-configs.server.ts:1360`）は各質問に `groupUid` / `groupName`、
各選択肢に `nextGroupUid` を返すが、**グループの配列は返さないため空セクションを表現できない**。

PUT / POST は未対応。

- `ChoiceInput` に `nextGroupUid` が無い
- `QuestionInput` に所属グループが無い
- `validatePutJobEntryMovieConfigInput()`（`job-entry-movie-configs.server.ts:587`）はグループを検証しない
- `syncQuestions()`（同 `:907`）は `entryMovieQuestionGroupId` を更新しない
- `syncChoices()`（同 `:969`）は `nextGroupUid` を保存しない

募集複製・削除はすでに設問グループを扱っている。

- `cloneEntryMovieQuestions()`（同 `:2340`）
- `softDeleteEntryMovieAssetsByConfigId()`（同 `:2494`）

## 方針

- UI は応募者情報のセクション見出しから見た目・操作部品だけを共通化する
- 永続化は既存の `EntryMovieQuestionGroup` / `nextGroupUid` を使い、新規テーブルは作らない
- セクション遷移先の指定は単一選択のみに出す（複数選択は従来どおり「次に進む / 選考終了」）

## TODO管理

### Phase 1: API 契約とサーバー実装

- [ ] `EntryMovieJobDetail` に `questionGroups: [{ uid, name, position }]` を追加（GET）
- [ ] `QuestionInput` に `groupUid: string | null` を追加
- [ ] `ChoiceInput` に `nextGroupUid: string | null` を追加
- [ ] `validatePutJobEntryMovieConfigInput()` にグループ検証を追加
- [ ] `syncQuestions()` で `entryMovieQuestionGroupId` を更新
- [ ] `syncChoices()` で `nextGroupUid` を保存
- [ ] payload から消えたグループの論理削除を既存トランザクション内で実施

### Phase 2: セレクター UI

- [ ] `chat-question-editor.tsx` の「質問を追加」`Button` を、`AddQuestionDropdown` と同様の `Dropdown` に変更
- [ ] メニュー項目を「質問を追加」「セクションを追加」の 2 つにする
- [ ] 質問数上限 80 件は質問のみを数え、セクション数は別の上限・バリデーションとして扱う
- [ ] 編集中・保存中の操作ガードをセクション追加 / 並べ替え / 削除にも適用

### Phase 3: セクション追加 UI

- [ ] チャット編集状態を `ChatQuestion[]` から、`uid` / タイトル / 順序 / 配下設問を持つ `ChatSection[]` に拡張
- [ ] 応募者情報のセクション見出し表示を共通表示コンポーネントへ抽出（表示切替・グループマスター処理は共通化しない）
- [ ] チャット側にセクションタイトル編集・並べ替え・削除を追加
- [ ] セクション削除時の確認モーダルと保存前検証（配下質問と遷移参照の扱いを確定後）
- [ ] GET 応答のグループ配列と `groupUid` から `ChatSection[]` を復元
- [ ] 既存のグループ未所属質問の互換表示（暗黙の先頭セクション / セクション外のいずれか）

### Phase 4: 単一選択の遷移先

- [ ] `ChatOptionAction` を `next | reject` から、遷移種別と対象 UID を表現できる型へ変更
- [ ] 単一選択の選択肢セレクトに「次に進む」「各セクション名」「選考終了」を表示
- [ ] セクション指定時は `nextGroupUid` に対象 `uid` を保存
- [ ] `disqualifies=true` と `nextGroupUid` の同時指定を禁止
- [ ] GET 復元時の優先順を `disqualifies` → `nextGroupUid` → 通常の次へ、とする
- [ ] 面談ログ（`session-detail-tabs/components/chat-log-tab/hooks/use-get-chat-log.hook.ts:50`）も
      `resolveVisibleQuestionIds()` を使い、分岐で表示されなかった未回答質問をログに出さない

### Phase 5: データ整備（ilink-frontend 側）

- [ ] `EntryMovieQuestionGroup.uid IS NULL` の既存グループへ、config 内で一意な UID をバックフィル
- [ ] 重複 UID が存在しないことを検査
- [ ] 必要に応じて `(job_entry_movie_config_id, uid)` の複合 unique 制約を追加
- [ ] `uid NOT NULL` 化は互換性確認後に別段階で実施

## 実装詳細

### 変更ファイル一覧（予定）

フロントエンド:

- `services/company-web/src/components/features/agenda/recruitment-flow-contents/chat-content/chat-question-editor.tsx` - 追加セレクター・セクション描画
- `services/company-web/src/components/features/agenda/recruitment-flow-contents/chat-content/chat-question.ts` - `ChatSection` / `ChatOptionAction` 型の拡張
- `services/company-web/src/components/features/agenda/recruitment-flow-contents/chat-content/chat-question-card.tsx` - 単一選択の遷移先セレクト
- `services/company-web/src/components/features/agenda/recruitment-flow-contents/chat-content/chat-content.tsx` - GET からの復元
- `services/company-web/src/components/features/agenda/recruitment-flow-contents/chat-content/to-save-questions.ts` - 保存 payload
- `services/company-web/src/components/features/agenda/recruitment-flow-contents/chat-content/hooks/use-chat-questions.hook.ts` - `toChoicePayloads()` の拡張
- `services/company-web/src/components/features/agenda/recruitment-flow-contents/personal-info-content/personal-info-content.tsx` - セクション見出しの共通化
- 新規候補: `chat-section-card.tsx` または shared の `question-section-header.tsx`

バックエンド:

- `services/company-web/src/types/entry-movie.ts`
- `services/company-web/src/libs/job-entry-movie-configs.server.ts`
- `services/company-web/src/app/api/companies/[companyCode]/jobs/[jobCode]/job-entry-movie-configs/route.ts`
- `services/company-web/src/app/api/companies/[companyCode]/jobs/[jobCode]/job-entry-movie-configs/[configId]/route.ts`
- `services/company-web/src/components/features/agenda/recruitment-flow-contents/hooks/use-step-config-questions.hook.ts`

### 保存処理の順序

1. グループを `uid` 基準で差分同期
2. `groupUid → EntryMovieQuestionGroup.id` の対応表を作成
3. 質問を同期し、`entryMovieQuestionGroupId` を対応する ID へ設定
4. 選択肢を同期し、`nextGroupUid` を保存
5. payload から消えたグループを論理削除
6. 全処理を既存の config 更新トランザクション内で実行

### バリデーション

- グループ `uid` と `position` は config 内で一意
- タイトルは空不可・255 文字以下
- `question.groupUid` と `choice.nextGroupUid` は同じ config の生存グループを参照する
- `disqualifies=true` と `nextGroupUid != null` は排他
- 複数選択設問では `nextGroupUid` を拒否する
- 削除対象グループへの参照が残っていれば 400 にするか、UI 側で解除してから送る

保存 API は全置換型で複数ステップから共用されるため、`questionGroups` は当面 optional とし、
**省略時は既存グループを維持**する契約にする。空配列を「全削除」と解釈すると、未対応クライアントの保存で既存グループが消える。

### スキーマ / マイグレーション

既存テーブル・カラムだけで要件を表現できるため、新規テーブル・新規カラムは不要。
ただし `EntryMovieQuestionGroup.uid` は nullable で一意制約が無いため、Phase 5 のデータ整備が必要。

company-web では migration を管理しない（`services/company-web/README.md:93`）。
DDL / データマイグレーションは `ilink-frontend` で作成・適用し、その後 company-web へスキーマを同期する。

### エンティティの関係

```text
JobRouteUrl
    1 ── 0..1 JobEntryMovieConfig (flowStepType = chat)
                  ├── 0..N EntryMovieQuestionGroup
                  │          └── 0..N EntryMovieQuestion
                  └── 0..N EntryMovieQuestion
                             └── 0..N EntryMovieQuestionChoice
                                          └── nextGroupUid
                                              → EntryMovieQuestionGroup.uid
```

`UserAdditionalInfoGroupMaster` や `JobApplicantAdditionalInfoGroupConfig` とは DB 上で関連付けない。

## テスト・確認事項

対象テスト:

- `chat-question-editor.test.tsx`
- `chat-content.test.tsx`
- `to-save-questions.test.ts`
- `chat-content/hooks/use-chat-questions.hook.test.ts`
- `services/company-web/src/e2e/pages/recruitment-flow/chat-content.page.ts`
- `services/company-web/src/e2e/specs/pages/recruitment-flow/chat-content.spec.ts`

開発環境での確認:

- [ ] セクション追加 → 質問追加 → 保存 → 再読込で構造が保持される
- [ ] 単一選択でセクションを指定して保存し、応募者側で分岐が効く
- [ ] セクション削除時に参照している選択肢の扱いが仕様どおりになる
- [ ] 他ステップ（フォーム / 動画 / 応募者情報）の保存で既存グループが消えない

## リスク・懸念点

- 「応募者情報のセクション」と「設問グループ」は別概念。`UserAdditionalInfoGroupMaster` に結び付けると固定マスターと任意セクションが混在する
- 保存 API が全置換型かつ複数ステップ共用。`questionGroups` の省略と空配列を区別しないと、別画面からの保存でグループが消える
- 既存グループの `uid` が null だと遷移先にできない。実データ調査とバックフィル方針が必要
- グループ削除・UID 変更で残った `nextGroupUid` は壊れた参照になる。UID は作成後不変とし、削除時に参照検証が要る
- 現行バリデーションは質問の `position` を config 全体で一意にしているが、既存データにはグループごとに 1 から採番されたものがある。グローバル採番かグループ内採番かを統一する必要がある
- 応募者側の実行コードは company-web に無い。`resolveVisibleQuestionIds()` で既存仕様は確認できるが、`ilink-frontend` 側の表示・回答保存・戻る操作は別途確認とテストが必要
- 現在のチャットログは分岐を考慮せず全質問を表示する。更新しないと、応募者が通っていないセクションの質問がログに出る
- 循環するセクション遷移や前方・後方ジャンプを許可するかが未定。既存の分岐解決は訪問済みセクションでループを止めるが、管理画面で事前に弾く方が安全
- 空セクションの保存可否によって、GET API で明示的なグループ配列を返す必要性が変わる（本計画は空セクション対応を前提に明示配列を推奨）

## 確認事項（未決）

- 「応募者情報で使われているセクション」とは、見た目のセクション見出しか、`EntryMovieQuestionGroup` か
  - 推奨: UI のみ応募者情報から流用し、永続化は `EntryMovieQuestionGroup` を使う
- 既存のセクション未所属質問は、暗黙の先頭セクションへ移行するか、セクション外のまま表示するか
- 「質問を追加」は常に末尾セクションへ追加するか、選択中セクション / 任意位置へ追加するか
- セクションタイトルは必須か。空セクションの保存を許可するか
- セクション削除時は配下質問も削除するか、前後のセクションへ移動するか
- 削除セクションを参照している選択肢は、自動で「次に進む」へ戻すか、削除をブロックするか
- 遷移先セクションに現在のセクション自身や前方のセクションを指定できるか。循環遷移を禁止するか
- セクション指定は単一選択だけに限定し、複数選択では従来の「次に進む / 選考終了」のみでよいか
- 既存グループの null UID を全件バックフィルするか、新規作成されたチャットセクションだけを対象にするか
- 応募者画面を持つ `ilink-frontend` 側の改修・E2E も今回の実装スコープに含めるか

## 参照

- 調査は Codex（gpt-5.6-sol）で実施。リポジトリへの変更は無し
