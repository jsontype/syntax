# 採用フロー（recruitment-flow）保存処理の調査と対応TODO

対象画面: 募集ダッシュボード > アジェンダ > 採用フロー
`/(entry)/jobs/[jobCode]/dashboard/agenda/recruitment-flow`（西松屋 `nishimatsuya-ap-v3` 向けアジェンダ）

対象の4ステップ: **動画セミナー / チャット / フォーム / 個人情報**

参照する基準画面（「正しい保存挙動」のお手本）:

- 動画セミナー → `/(entry)/movie-seminar/edit/[seminarId]`
- チャット / フォーム / 個人情報 → `/(entry-movie)/entry-movie/jobs/[jobId]/edit`（録画選考設定）

---

## 1. 進捗サマリ（2026-07-03 時点）

API 層と、動画セミナー・個人情報の hook 層はマージ済み。残りはチャット/フォームの hook と、
4ステップの結線（component 層・mock 置換）。

| ステップ | 保存hook | 結線（mock置換） |
| --- | --- | --- |
| 動画セミナー | ✅ #1551（`use-seminar.hook.ts` に GET+保存を統合） | ⏳ PR3 #1553（OPEN・統合hook使用済み） |
| チャット | ⏳ PR5 #1554（OPEN・統合リワーク済み） | ⏳ PR6 #1557（OPEN） |
| フォーム | ⏳ PR7 #1556（OPEN・**要リワーク**） | ⏳ PR8 #1558（OPEN） |
| 個人情報 | ✅ #1552（`use-personal-info.hook.ts` に GET+保存を統合） | ⏳ PR10 #1555（OPEN・**要リワーク**） |

共通基盤（マージ済み）:

- ✅ PR1 #1549 動画セミナー GET 応答に seminarId（数値 id）を追加
- ✅ PR4 #1550 config 保存 API（`POST` / `PUT [configId]`）を新設
- ✅ #1559 ルート/lib を `.../entry-movie` → `.../job-entry-movie-configs` にリネーム（本書のパス表記は現行に更新済み）

---

## 2. データモデルの全体像（実装確認済み）

```
募集（Job: nishimatsuya-ap-v3）
├─ SeminarInfo（動画セミナー）……… 別リソース。job に紐づくセミナー1件 ＋ 動画 MovieInfo[]
│
├─ JobEntryMovieConfig（録画選考設定）… (jobId, flowStepType) ごとに最大1件（@@unique([jobId, flowStepType])）
│   ├─ flowStepType = 'chat' の config → questions（EntryMovieQuestion[]）… チャット設問
│   ├─ flowStepType = 'form' の config → questions … フォーム設問
│   └─ flowStepType = 'personalInfo' の config → enableApplicantInfo（機能ON/OFF）のみを持つ
│
└─ JobApplicantAdditionalInfoConfig（応募者基本情報の項目設定）… jobId 単位（27項目・masterId で upsert・削除なし）
```

ポイント:

- **チャットとフォームは別々の config**（`flowStepType` で区別）。1つの config の questions は保存時に
  全置換される（`syncQuestions`: payload に無い既存設問は論理削除）。別 config の設問には影響しない。
- **【旧版からの訂正】個人情報の項目設定（additionalInfoConfigs）は config の属性ではなく jobId 単位**。
  `syncAdditionalInfoConfigs(tx, jobId, ...)` / `buildAdditionalInfoConfigs(jobId)` は jobId をキーにしており、
  config 属性なのは `enableApplicantInfo`（機能ON/OFF）だけ。帰結:
  - 採用フローの個人情報保存は、録画選考編集画面（`/entry-movie/jobs/[jobId]/edit`）の項目設定と
    **同一レコードを共有**する（masterId upsert のみ・削除なしのため消失はしない）。
  - personalInfo config 未作成の間は GET（`?flowStepType=personalInfo`）が 404 → 画面は空。job に既存の
    項目設定があっても、初回保存で config を作るまで表示されない。
- 動画セミナー（SeminarInfo）は録画選考とは完全に別系統。

---

## 3. 確立した設計（マージ済みの決定事項）

- **保存先の特定**: 更新は config id 指定 `PUT .../job-entry-movie-configs/[configId]`（当該 job/会社所属を
  検証してから update）。初回作成は `POST .../job-entry-movie-configs`（body の `flowStepType` で作成。
  `@@unique([jobId, flowStepType])` 衝突は 409）。#1550
- **個人情報は専用 config `flowStepType='personalInfo'`**。#1552
- **保存(mutation) hook は対応する GET hook と同一ファイル・同一 hook に統合する**（別ファイル・別 hook に
  しない）。保存先 id（configId / seminarId）は hook 内部で query データから解決し、呼び出し側に渡させない。
  例: `use-seminar.hook.ts`（`useSeminar` = GET+create+update）、`use-personal-info.hook.ts`
  （`usePersonalInfo` = GET+save）。
- **エラートースト**: mutation 失敗時はサーバの `error` メッセージをそのまま表示する
  （`onError: (error) => addToast({ message: error.message, state: 'error' })`）。
- **CSRF / キャッシュ**: 保存は `fetchWithCsrf`。成功時に該当 query key を `invalidateQueries`
  （`['entry-movie', companyCode, jobCode, 'chat'|'form'|'personal-info']`、`['seminar', companyCode, jobCode]`）。
- **body 契約**: config 保存 API の検証は録画選考 config 共通（`validatePutJobEntryMovieConfigInput`）のため、
  編集しないステップでも `title`・各フラグ・`reapplyWaitingPeriodDays`・`questions`・`additionalInfoConfigs` が
  必須。各 hook は最小の妥当値で固定して送る（title は検証用途のみで、config 更新時に DB へは着弾しない）。

---

## 4. 残TODO（PR単位）

マージ順の目安: PR5 → PR6 ／ PR7（リワーク）→ PR8 ／ PR3・PR10 は独立して進められる。

### PR3 #1553 動画セミナー component: 保存UI 結線

- [ ] `toMovieRows`/`MovieRow` 拡張（既存動画メタ保持: filename/sortPosition/duration/size/thumbnail）
- [ ] 新規動画 ID を負値 → `movieId:null` 採番
- [ ] 対象応募(jobId)未選択バリデーション
- [ ] `useSeminar`（#1551）を結線し `handleSave` の mock を置換／アップロードUI 接続
- 統合済み `useSeminar` を使用していることは確認済み（リワーク不要）

### PR5 #1554 チャット hook: 保存＋設問変換util

- [x] 保存hookを `use-chat-questions.hook.ts` に統合（別ファイル `use-save-chat-questions.hook.ts` を廃止）
- [ ] レビュー・マージ

### PR6 #1557 チャット component: QuestionAddPanel 拡張＋結線

- [ ] `QuestionAddPanel` に保存用 props を追加（form と共用の共通保存基盤）
- [ ] PR5 の統合 hook の最終形に合わせて結線（旧 `useSaveChatQuestions` 参照が残っていないか確認）

### PR7 #1556 フォーム hook: 保存（**要リワーク**）

- [ ] **`use-save-form-questions.hook.ts` を廃止し、`use-form-questions.hook.ts` に保存を統合**（PR5 と同型に）
- [ ] answerType int 5〜10（image/resume/schedule/date_range/time_range/boolean）の DB 永続化対応状況を確認
  （未対応ならサーバ/UI 調整は別 PR に切り出す）

### PR8 #1558 フォーム component: 結線

- [ ] PR7 リワーク後の hook 形状に合わせて結線（PR6 で拡張した `QuestionAddPanel` を再利用）

### PR10 #1555 個人情報 component: 結線（**要リワーク**）

- [ ] **削除済みの `use-save-personal-info.hook.ts` への参照を除去**し、`usePersonalInfo()` が返す
  `savePersonalInfo(value)` を使う形に変更（configId の受け渡しは不要になった）
- [ ] `personal-info-content.tsx` の `handleSave` の mock を置換

### 各PR共通の検証（マージ前 QA）

- [ ] 保存後に GET で往復し、値が消えない/化けないこと
- [ ] データ消失リグレッション: chat 保存で form 設問（別 config）に着弾・消失しないこと
- [ ] 個人情報: 項目設定は jobId 単位のため、採用フロー側の保存が録画選考編集画面の項目設定にも反映される
  （同一レコード共有）ことを仕様として確認。personalInfo config 未作成時は画面が空で、初回保存後に
  job 単位の設定が表示される挙動も確認
- [ ] 既存「録画選考編集画面」(`/entry-movie/jobs/[jobId]/edit`) は `findFirst(jobId)` で config を引くため、
  flowStepType 付き config を新規作成しても表示対象が変わらないか確認

### 後続（任意・本実装と独立）

- [ ] 複数 config 前提で `softDeleteEntryMovieAssetsByJobId` 等 `findFirst({ where: { jobId } })` 系が
  「最初の1件」しか扱わない点の見直し
- [ ] config 保存 API に個人情報 config 専用の軽量バリデーション（title 等を不要にする）を切り出すか検討

---

## 5. 参考: API契約 早見表（現行パス）

### 動画セミナー（SeminarInfo）

- `GET  .../jobs/[jobCode]/seminars` … job 紐づきセミナー1件（未設定なら null）。`id`(=seminarId) を含む（#1549）
- `PUT  .../jobs/[jobCode]/seminars/[seminarId]` … 全置換（含まれない動画は論理削除）
- `PATCH .../seminars/[seminarId]` … 公開設定のみ（編集保存の対象外）
- PUT body: `{ seminarTitle, seminarOverview, jobId, movies: [{ movieId(null=新規), movieTitle, movieFilename,
  movieSortPosition, movieDuration, movieSize, movieDescription, thumbnailFilename }] }`

### 録画選考 config（JobEntryMovieConfig）

- `GET  .../jobs/[jobCode]/job-entry-movie-configs[?flowStepType=chat|form|personalInfo]`
  … flowStepType 指定で該当 config に絞込（無ければ 404）。未指定は「最初の config」（録画選考編集画面用）。
- `POST .../jobs/[jobCode]/job-entry-movie-configs` … body の `flowStepType` で config 新規作成（重複は 409）。#1550
- `PUT  .../jobs/[jobCode]/job-entry-movie-configs/[configId]` … 指定 config の全置換
  （job/会社所属を検証。flowStepType は変更しない。Job 本体・公募関連・他 config には触れない）。#1550
- PUT/POST body 主要: `{ title, description, introMessage, endingMessage, ..., requirePlayIntro, canEditResult,
  showSelfAnswer, enableApplicantInfo, reapplyWaitingPeriodDays, questions: [{ id(null=新規), content,
  answerType(int), position, maxAnswerLength, answerRequiredFlag, oneShotRecording, allowVideoUploadingFlag,
  acceptHashtagFlag, includeResumeFlag, videoStorageId, questionUid, nextQuestionUid,
  choices: [{ id, content, point, position, nextQuestionUid }] }],
  additionalInfoConfigs: [{ masterId, isEnabled, isRequired, remarks }] }`
  - questions は ID 一致 diff 同期（payload に無い既存設問は論理削除）
  - additionalInfoConfigs は **jobId 単位に** masterId で upsert（削除なし）
- configId なしの `PUT` / `PATCH .../job-entry-movie-configs` … 既存の録画選考編集画面用。
  「最初の config」に着弾するため採用フロー保存では使わない。

### answerType int 対応

`text:0, video:1, single_choice:2, multiple_choice:3, date_ymd:4, image:5, resume:6, schedule:7,
date_range:8, time_range:9, boolean:10`（5〜10 は DB 永続化が全部は対応していない旨のコメントあり・PR7 で要確認）
