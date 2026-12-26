# 募集フォームのシーン必須化と面接URL直接指定（トグル方式）

作成日: 2026-07-30
関連 PR: #2055（先行実装・マージ済み）/ #2080（本対応）

## 背景・症状

socio-future の募集で `interviewUrl` に `/interview/custom/socio-future?stt_ver=v2&tts_ver=v2-streaming` が
設定されていたのに、応募者の面接画面が既定の `/interview/trial` になっていた。
`interviewScene` に `student` を入れると意図通りカスタム面接に遷移した。

| カラム | 値 |
|---|---|
| interview_scene | （空） |
| interview_url | /interview/custom/socio-future?stt_ver=v2&tts_ver=v2-streaming |

## 原因

### 応募者側の契約

`ilink-frontend/src/hooks/use-interview-config.ts`:

```ts
const jobConfig: InterviewConfig | null =
  jobScene && jobUrl && INTERVIEW_SCENE_TYPE_LIST.includes(jobScene)
    ? { interviewScene: jobScene, interviewUrl: jobUrl }
    : null;
```

`interviewScene` が空だと **`interviewUrl` が設定済みでも募集設定を丸ごと破棄**し、
環境変数 → 既定値（`/interview/trial`）にフォールバックする。scene と url はペアで揃う必要がある。

### 管理画面側に残っていた穴（#2055 の設計）

#2055 でシーンセレクターに「カスタム」を追加し、面接URLの直接指定（自由入力）を可能にした。
ただしその実装は次の方針だった:

```ts
// 「カスタム」は UI 専用値のため interviewScene としては送らず、interviewUrl を直接指定する
interviewScene: isSelectableInterviewScene(interviewScene) ? interviewScene : null,
interviewUrl: interviewScene === CUSTOM_SCENE ? trimmedInterviewUrl : null,
```

シーンセレクターが「新卒 / 中途 / アルバイト・パート / **カスタム**」の**排他選択**であり、
カスタムを選ぶと `interviewScene` を設定する手段が構造的に存在しない。

- 新規作成時: `interviewScene: null` + カスタムURL → **生成直後から不整合**
- 編集時: scene を送らず url だけ更新 → 既存 scene が空なら空のまま

`getDefaultCustomInterviewUrl()` の既定値が socio-future の `interview_url` と完全一致することから、
**当該データは DB 直接投入ではなく #2055 の UI から作られた**と判断できる。

## 方針

シーン（応募者側の質問内容・organization ラベルの判定に使う）と、面接ページのURL は直交する概念なので、
1つの排他セレクターに混ぜるのをやめる。

- シーンセレクターは 新卒 / 中途 / アルバイト・パート に戻し、**シーンを必須**にする
- 面接URLの直接指定は独立した**トグル**にする（自由入力は維持）
- 応募者側（ilink-frontend）は変更しない

## 実装内容

### `src/utils/interview-scene.ts`

- `CUSTOM_SCENE` / `SceneSelectValue` / `SCENE_OPTIONS_WITH_CUSTOM` を撤去
- `isValidCustomInterviewUrl` は維持（`/` 始まり・`//` 拒否のみ）。
  **パスのホワイトリストは設けない** — backend 側の実装に合わせて `/interview/form` などを
  指定する可能性があるため
- `isCustomInterviewUrlPair` は維持し、トグルの初期状態判定に用途を変更
- `validateInterviewScenePair(scene, url)` を追加。「面接URLあり + シーン未設定」を弾く。
  フォームと API で同じ判定を使う

### `job-form.tsx`

- シーンセレクターは `SCENE_OPTIONS`（カスタムを含まない）＋ **必須 Tag**。
  未選択で保存するとエラー表示（`isFeatureAccessible` が false のユーザーは選択手段がないため必須にしない）
- 「[CS用]面接URLを直接指定する」トグルを追加。ON で自由入力欄、OFF でシーン既定URLを表示
- トグル ON 時、URL 未入力なら `getDefaultCustomInterviewUrl(companyCode)` をプリセット（保存済み値は上書きしない）
- 保存済み URL がシーン既定URLと異なる募集は、トグル ON の状態で開く
- 送信は最終状態で差分判定する。トグルを OFF に戻したときもシーン既定URLを明示送信し、
  カスタムURLが残らないようにする

### API

- POST `jobs`: `interviewUrl` の直接指定があれば優先し、無指定ならシーン定義から導出。
  **シーン + カスタムURL の組み合わせが保存できるようになった**（従来は scene があると既定URLで上書きされた）
- PUT `jobs/[jobCode]`: 更新ルールを再定義
  - どちらも未送信 → 何も更新しない（既存データの不整合が他項目の編集を妨げない）
  - `interviewUrl` 送信 → その値を使う（カスタム指定・既定URLへの復帰の両方）
  - `interviewUrl` 未送信 + `interviewScene` 送信 → シーン既定URLを導出
  - 最終状態が「URLあり + シーン未設定」なら 400。空文字 scene は `null` に正規化
- 「シーン必須」は UI 側で担保する。API で全面必須にすると、scene 空で運用中の既存募集の
  更新（他項目のみの編集）が一律 400 になるため

### テスト

`src/utils/interview-scene.test.ts`（新規・13ケース）。
socio-future の実データと `/interview/form` を含め、URL検証・トグル初期状態・ペア整合を網羅。

## 検証

| ゲート | 結果 |
|---|---|
| `npm run format` | 通過 |
| `npm run lint` | エラー 0 |
| 新規テスト | 13 passed |
| `npx tsc --noEmit` | 変更前後で既存エラー 27 行のまま増減なし |
| `npx vitest run` | 変更前後で既存失敗 20 件のまま（passed が +13） |

## レビュー対応（Codex review）

### P1: シーン変更でカスタムURLが失われる（修正済み）

不整合データ（シーン空 + カスタムURL）を開いてシーンを選ぶという**本対応の主要ユースケースが壊れていた**。

- フォーム: `nextInterviewUrl === initial.interviewUrl` のため `interviewUrl` を送らない
- PUT: `body.interviewUrl === undefined` かつ scene 送信 → シーン既定 URL を導出
- 結果: カスタムURL が `/interview/trial` に上書きされる

修正は 2 層で行った。

- フォーム: 直接指定 ON のときはシーン変更だけでも `interviewUrl` を送る
- PUT: `interviewUrl` 未送信なら**既存 URL を維持**する。シーンだけ変えたときにカスタムURL が
  シーン既定 URL へ書き換わらないようにした（カスタムURL 運用では scene と url が
  1:1 対応しないため、scene からの強制導出はそもそも成り立たない）

### P2: `{ interviewScene: 'student', interviewUrl: null }` で URL が消える（修正済み）

`null !== undefined` のため `body.interviewUrl || null` が `null` を採用し、
`validateInterviewScenePair` はシーンのみの状態を許容するため、
シーンだけ入って URL が空のレコードが保存されていた。POST および
`use-job.hook.ts` のコメント（null はサーバー側で導出する意味）と矛盾していた。

`resolveInterviewUrl(scene, requestedUrl)` を追加して URL 決定の契約を 1 箇所に集約し、
POST / PUT の両方から使うようにした。

- 非空文字列 → その値を採用
- null / 空文字 / 未指定 → シーン既定 URL を導出

## 申し送り

- 応募者側 `useInterviewConfig` のフォールバック挙動自体は未変更
- **既存の不整合データの棚卸しが必要**: `interview_scene` が空かつ `interview_url` が NOT NULL の募集。
  #2055 マージ（2026-07-29）以降にカスタム面接を設定した募集が該当しうる
- 複製 API（`duplicate`）は「原本の忠実なコピー」という既存方針を維持し変更していない

## 反省（作業手順）

初回の実装を `42602b44` という古いコミット上で行い、前日にマージ済みの #2055 を認識しないまま
重複実装した。結果として自由入力をホワイトリスト選択式に後退させる差分を作ってしまった。
**着手前に `git fetch` して origin/main との関係（`git merge-base --is-ancestor`）を確認する。**
