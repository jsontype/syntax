# 面接官アバターの選択方式 設計メモ

作成日: 2026-09-16
最終更新: 2026-09-20（要件を6段階の進め方へ整理し、段階ごとの TODO を追加）
ステータス: 計画中（要件整理・未実装）
スコープ: **今回は[段階4](#進め方段階と-todo)まで**。背景設定（段階5）と企業ごとのカスタマイズ（段階6）は別途

## 概要

現在、面接官アバターは**応募者が面接直前の画面で選ぶ**方式になっている。これを次の2方針へ変える。

- **ミライ就活**: 練習メニューごとにアバターを固定し、応募者には選ばせない
- **企業向け AI 面接**: 企業担当者が管理画面で1体を指定し、応募者には選ばせない

前提として、**アバターが8体追加**される（4分類 × 男女）。

| 分類 | 人物像 | 女性 | 男性 |
|---|---|---|---|
| リクルーター面談 | 柔らかい若めのアバター | ● | ● |
| 1次面接 | 採用担当者っぽい話しやすい方 | ● | ● |
| 2次面接 | 専門職っぽい方 | ● | ● |
| 3次面接 | シニアな方 | ● | ● |

**「選考段階」はアバターの分類ラベルであって、システムの制御軸ではない。** 管理画面では8体を並べて1体を選ぶだけで、どの段階にどれを使うかは運用に委ねる（決定事項）。

以降は「何を作るか」を[要件](#要件)（R1〜R9）に、「どの順で作るか」を[進め方](#進め方段階と-todo)（段階1〜6）に分けて書く。

## 現状の実装（調査済み・すべてコードで裏取り）

### アバターの実体は2人しかいない

`wing-frontend/src/types/interviewers.ts:176-276` の `INTERVIEWERS` は9件あるが、中身は「田中 美咲（女）」「佐藤 健吾（男）」をシーン別に複製したもの＋英語1件。

| id | 表示名 | 音声フォルダ | 対象シーン |
|---|---|---|---|
| 1 / 2 | 田中 美咲 / 佐藤 健吾 | `/audios/female`, `/audios/male` | student, self_pr, presentation, selected |
| 3 | Misaki Tanaka | `/audios/en-female` | 英語（全シーン） |
| 4 / 5 | 田中 美咲 / 佐藤 健吾 | `/audios/female-career`, `/audios/male-career` | career |
| 6 / 7 | 田中 美咲 / 佐藤 健吾 | `/audios/female-public`, `/audios/male-public` | public |
| 8 / 9 | 田中 美咲 / 佐藤 健吾 | `/audios/female-part-time`, `/audios/male-part-time` | part_time |

3D モデルは `public/vrm/female-n1.vrm` と `public/vrm/male-n1.vrm` の**2つだけ**（`VRM_MODEL_URL`, `interviewers.ts:278-289`）。未使用の `non-binary-n1.vrm` も置かれている。

### 面接官 ID が4つの役割を兼ねている

1 つの ID が「見た目（VRM）」「声（TTS voiceName）」「挨拶テンプレート」「挨拶音声フォルダ」を同時に決めている。
そのため ID の軸は実質「性別 × 面接シーン」の掛け算になっており、**ここに分類4段を足すと 4 × 2 × 4 = 32 件**になって列挙が破綻する。

### 応募者の選択画面

- 実体: `src/components/contents/interview-setup/select-interviewer/select-interviewer.tsx`
- 選択肢は `CAN_SELECT_INTERVIEWER_IDS[言語][シーン]` で絞られ、**日本語は常に2件（＝女性か男性か）**（`interviewers.ts:159-174`）
- 静止画1枚＋ラジオボタンのみ。**音声プレビューも3Dプレビューも無い**
- 説明文は「選んだ担当者で内容が変わることはありませんのでご安心ください。」
- 既定選択は `canSelectInterviewerIds[0]`（常に1人目が選択済み）。スキップ導線は無い
- 保存先は **Redis**: `{hashedEmail}:{jobCode}:selectedInterviewer`（`src/libs/redis-keys.ts:7-8`）

同名フックの実体コピーが3本ある（`select-interviewer/hooks/`, `features/interview-sidebar/hooks/`, `features/interview-sidebar-plain/hooks/`）。フォールバック値が `['1','2']` と `[]` で食い違っている。

### 採用フロー（新導線）には、そもそも選択画面が無い

`wing/services/company-web/src/types/recruitment-flow/base.ts:165-174` の `STANDARD_FLOW_STEP_URL_TEMPLATES` を見ると、AI 面接ステップの応募者導線は次の5行。

```
aiInterview: [
  '/interview-setup/recruitment-flow/enter-name',
  '/interview-setup/recruitment-flow/config-check',
  '/interview-setup/recruitment-flow/browser-check',
  '/interview-setup/recruitment-flow/camera-check',
  '/v2/interview/custom/{companyCode}',
]
```

`select-interviewer` が入っていない。ここは `resolveDefaultInterviewerId(scene)`（`interviewers.ts:297-304`）というコード上の固定マップで決まり、**管理画面から変更する手段が無い**。
つまり「面接直前で応募者が選ぶ」のは旧導線の話で、新導線は既に固定・かつ変更不能という2つの状態が併存している。

### 管理画面は企業ごとに 2 種類あり、どちらにも設定項目が無い

**アジェンダ編集画面は `company.agendaVersion` で振り分けられる**（`services/company-web/src/utils/agenda-path.ts`）。サイドバーの「アジェンダ」は振り分けページ（`/jobs/{jobCode}/dashboard/agenda`）で、そこから下記へ飛ぶ。

| agendaVersion | 遷移先 | 画面構成 |
|---|---|---|
| `v1` | `dashboard/agenda/ai-interview` | 640px の 1 カラム。アジェンダ名＋項目カードのみ。**ステップの概念が無く、右ペインも無い** |
| `v2` | `dashboard/agenda/recruitment-flow` | ステップ一覧（384px）＋ 選択ステップの設定（右ペイン） |
| 未設定 | — | サイドバーに「アジェンダ」自体が出ない |

**この分岐が置き場所の判断を左右する。** 採用フローの AI面接ステップにアバター設定を置くと、v1 の企業は永久に設定できない。

共通の画面構成（`app/(entry)/jobs/[jobCode]/dashboard/layout.tsx`）:

- 左: `JobDetailSidebar`（240px・白）— 募集一覧に戻る／タグ［AI面接］［公開中］／募集タイトル・説明／募集URL＋コピー／**「AI面接募集設定」ボタン**（→ `/jobs/{jobCode}/edit`）／ナビ（面談ログ・応募者一覧・アジェンダ・視聴レポートは CS用）
- 右: `main`（`bg-uiBackground02Blue` = #F1F7FD）

v2 の採用フロー画面（`components/contents/recruitment-flow/recruitment-flow.tsx`）にあるのは、質問の追加・編集・並べ替え・複製・削除、深掘り回数タグ、「次へ進む」の文言編集、ヘッダーの「面接をプレビュー」と 3 点メニューだけ。**面接官・アバターに関する項目は一つも無い。** 保存フッターも無く、質問は 1 件ずつ即時保存される。

**募集編集フォーム**（`/jobs/{jobCode}/edit`・600px 1 カラム・タブ無し）で企業担当者に見えるのは **募集名・概要・募集期間・上限回数設定の 4 つだけ**。面接シーンの Select は `isFeatureAccessible`（URL クエリ `access_code` 一致）配下の **[CS用]** セクションにあり、通常の企業ユーザーには見えない。この画面は **v1 / v2 のどちらの企業からも同じように開ける唯一の設定画面**。

- DB に avatar / interviewer / character 相当のカラム・マスターテーブルは存在しない
- 企業別カスタム（名前変更・挨拶文差し替え）は `src/utils/company-custom-helper.ts` の `CUSTOM_COMPANIES_CONFIG` にハードコードされ、CS がコード修正＋デプロイで運用している（ana-group / jp-kpmg / east-ntt / city-city-a / palacehotel / solasto）
- `JobInterviewConfig.interviewSettings`（Json）が**未使用のまま空いている**（複製処理が値をコピーするだけ）

### 応募者側の面接画面は 2 系統あり、レイアウトが違う

3D アバターの画面と静止画の画面は別コンポーネントとして既に実装されている。**設定の見え方を確認するには、この 2 つの構成をそれぞれ見せる必要がある。**

**3D アバターの画面**（`v2/vad`・`v2/stt`／`/v2/interview/custom/{company}`）

```
bg-zinc-800 / h-svh
├ HeaderPanelManager（64px）
└ flex gap-3 p-6  h-[calc(100vh-64px)]
   ├ flex-1 relative  ← ステージ（rounded-lg・backgroundImage: BACKGROUND_IMAGE_URL）
   │   ├ VirtualHumanViewerV2（VRM Canvas）
   │   ├ OverlayUIManager（右上=経過時間 / 左下=面接官名チップ bg-black/60）
   │   └ VideoBoxVADManager（自分の映像）
   └ ChatSidebarManager（右のチャットサイドバー）
```

**静止画の画面（AP）**（`v2/ap`／`/v2/interview/ap/custom/{company}`）— 常に sound-only、VRM を読まない

```
h-svh / 画面全体に backgroundImage: BACKGROUND_IMAGE_URL
├ ApHeader（bg-uiBackground02Blue・会社名＋募集名＋「面接を終了」）
└ flex flex-1 gap-4 p-4  ← 3 カラム
   ├ w-80   AgendaManager（variant="apPcStepper"・白カード無しで背景に浮かせる）
   ├ flex-1 max-w-[556px] flex-col gap-3
   │   ├ ApInterviewerImage（aspect 4/3・radius 12・発話中は緑枠 3px #22c55e）
   │   └ ApUserCamera（aspect 4/3・自分のターンで緑枠・左下に名前チップ・右下に音声ビジュアライザ・鏡像）
   └ w-96   ConversationTranscript（bg-white/90 rounded-xl・会話の文字起こし）
```

スマホ（`v2/mobile-ap`）は `bg-uiBackground02Blue` に、ヘッダー＋アジェンダ／面接官 1:1 と自分 1:1 の 2 カラム／下部に文字起こし。

**重要な差**

| | 背景 | 人物 |
|---|---|---|
| 3D 画面 | ステージ 1 枚の `backgroundImage` | その上に VRM Canvas を重ねる |
| 3D 画面の sound-only | **ステージの `backgroundImage` が静止画に差し替わる** | VRM は `opacity-0` で隠れる |
| 静止画（AP）画面 | 画面全体の `backgroundImage` | **4:3 のカードとして別レイヤー** |

**静止画（AP）画面では、背景と人物が既に別レイヤーになっている。** ただしカードの中身（`interview_female_audio_only.png` / `interview_male_audio_only.png`）は人物と背景が焼き込まれた 1 枚なので、背景の中にもう一枚背景が写っている。ここを透過 PNG に差し替えれば、この構成のまま「背景を選ぶ」が成立する。
一方、**3D 画面の sound-only は背景画像そのものを差し替える実装**なので、こちらは背景と人物を分ける作り替えが要る。

### バックエンドはアバターを知らない

`wing-ai-backend` に `avatar` / `vrm` / `character` のヒットはゼロ。

| フィールド | 実際の用途 |
|---|---|
| `sceneType` | YAML config のパス（`interviews/{scene}/config.{prompt_version}.yaml`）を決める |
| `interviewerId` | **対話ログに焼くだけ**。分岐に一切使われない |
| `interviewerName` | 挨拶プロンプトの `{interviewer_name}` を埋めるだけ。既定値は `"田中美咲"` ハードコード |

TTS の話者はリクエストの `SpeechOptions.voiceName`（必須）で決まり、backend 側に固定値も環境変数も無い。
**アバター追加はフロント完結で実装できる**（backend は無改修）。

## 要件

### R1. アバターをシーンから独立したマスターにする（前提工事）

面接官 ID の「見た目・声」と「挨拶テンプレート」を分離する。

```ts
type AvatarId =
  | 'recruiter-f' | 'recruiter-m'
  | 'first-f'     | 'first-m'
  | 'expert-f'    | 'expert-m'
  | 'senior-f'    | 'senior-m';

interface Avatar {
  id: AvatarId;
  name: string;               // 表示名
  categoryLabel: string;      // 「リクルーター面談」等の分類ラベル
  description: string;        // 「柔らかい若めのアバター」等
  gender: 'female' | 'male';  // getVoiceKey の置き換え先
  vrmUrl: string;
  thumbnailUrl: string;
  audioOnlyImageUrl: string;
  voiceName: SpeechSynthesisOptions;
  audioDir: string;
}
```

挨拶文・挨拶音声は `(avatarId, interviewScene)` の2引数で解決する。既存の `getAudioUrls(interviewerId, ...)` / `getCustomGreetingText(interviewerId, ...)` はこの形へ移行する。

既存 ID `'1'`〜`'9'` は `INTERVIEWER_ID_TO_AVATAR` のサンプル社7リアスとして残し、Redis に残っている応募者の選択値と既存募集を壊さない。

### R2. ミライ就活 — 練習メニューごとにアバターを固定

メニュー構成は現行のまま、対応表だけを持つ（決定事項）。

| メニュー | 割り当てるアバター |
|---|---|
| 模擬面接（15〜20分） | 採用担当者っぽい方 |
| ピンポイント練習 / 一般質問 | 柔らかい若めのアバター |
| ピンポイント練習 / 業界別質問（金融・IT 等） | 専門職っぽい方 |

- 対応表は `src/configs/partner-b/configs/` に定数として置く（`questions.config.ts` の各項目に `avatarId` を併記するのが最小）
- `/try/interview-setup/select-interviewer` は**通さない**。`chat.tsx` が既に `interview_scene` / `interview_url` をクエリで渡しているので、そこに `avatar_id` を足して `config-check` で確定させる
- 男女の選択は無くなる。どちらを出すかは対応表で決める

### R3. 企業向け AI 面接 — 管理画面で面接官の見た目を決める

**入口**: 採用フロー（v2）の AI面接ステップ、右ペインのヘッダーに「担当者：◯◯」のチップを置く。左にアバターのサムネイル、押すと設定モーダルが開く。「面接をプレビュー」の左に並べる。

- 未設定は「担当者：未設定」＋破線枠で促す
- この画面には保存フッターが無く質問は 1 件ずつ即時保存されるため、モーダルの「設定する」で即時保存する
- **v1 の企業（`agendaVersion = v1`）には採用フロー画面が無いため、この入口は届かない**（[R4](#r4-v1-企業の扱い) 参照）

**モーダル**: 左に設定、右にプレビューの 2 カラム。既存の画像ライブラリ（`entry-movie-image-library-modal`・幅 1024）と `PersonaSelectionModal`（カード＋ラジオ）の作りに寄せる。

### R4. v1 企業の扱い

`agendaVersion = v1` の企業には採用フロー画面そのものが無い（[R3](#r3-企業向け-ai-面接--管理画面で面接官の見た目を決める)）。この設定を採用フローに置く以上、次のいずれかを決める必要がある。

- v1 企業はこの機能の対象外とし、シーン既定のアバターのまま運用する
- v1 企業を v2 へ移行してから提供する
- 募集編集フォーム（`/jobs/{jobCode}/edit`）にも同じ設定を出す（v1 / v2 の両方から開ける唯一の画面）

### R5. 表示タイプを 3 つ持つ

| 表示タイプ | 人物の実体 | VRM 読み込み |
|---|---|---|
| 3D アバター | VRM（8 体から選択） | 要（1 体 14MB） |
| 静止画 | 選んだアバターの立ち絵（透過 PNG） | 不要 |
| カスタム画像 | 企業がアップロードした透過 PNG | 不要 |

- 静止画とカスタム画像は VRM を読まないため、面接前の 14MB 先読みが不要になる。端末が重い応募者向けの選択肢にもなる
- カスタム画像は**表示名**をセットで持つ。挨拶文の `{name}`（「本日、面接を担当する◯◯です」）と管理画面の担当者名に使う
- カスタム画像はアバターを持たないため、**声（TTS voiceName）を別に選ばせる必要がある**（未決事項に記載）

### R6. 背景を選べるようにする

- 背景と人物を**別々に持ち、重ねて表示する**
- 静止画（AP）画面は既にこの構造（全画面背景＋4:3 カード）。カードの中身を透過 PNG にすれば成立する
- 3D 画面の sound-only は背景画像そのものを差し替える実装なので、**背景と人物の分離が必要**
- 現状は背景が 1 種類しかない（`/images/background_1920_1080_full_HD.jpg` を 3D 画面・AP 画面の両方で共有）。選択肢にするには背景のマスターを用意する
- 企業が独自の背景を追加できるようにするかは任意。まずは既定の数種から選ぶ形で足りる

### R7. プレビューを出す

モーダルの右カラムに、**応募者が実際に見る画面の構成そのまま**を縮小して表示する。表示タイプで構成が変わるため、プレビューも差し替える。

| 表示タイプ | プレビューの構成 |
|---|---|
| 3D アバター | 3D 画面（ステージ＋チャットサイドバー＋自分の映像＋名前チップ） |
| 静止画 / カスタム画像 | 静止画（AP）画面（全画面背景＋4:3 の面接官カード＋自分のカメラ＋文字起こし） |

透過されていない画像をアップロードすると 4:3 のカードが画像で埋まって背景が見えなくなるため、**プレビューがその唯一の気づき口**になる。

### R8. 移行と後方互換

`getInterviewSession`（`wing-frontend/src/libs/get-interview-session.ts:24-63`）が唯一の合流点なので、解決順序をここに集約する。

1. 募集の設定値（管理画面で指定されたアバター）— **最優先**
2. 応募者が Redis に保存した選択値 — 募集が未設定のときだけ有効（旧導線の後方互換。R9 で廃止する）
3. シーン既定（`resolveDefaultInterviewerId`）— どちらも無い場合

これにより、既存募集は設定するまで現行どおりの挙動を保つ。

### R9. 応募者による面接官選択（Redis）の廃止

**応募者に面接官を選ばせるのをやめる（決定事項）。** R2・R3 の「応募者には選ばせない」と同じ方向で、R8 の 2 の段を解決順序から外す。

ただし**アバター選択機能の実装とは別の PR で行う**。外した瞬間に影響が出るのは募集の設定を持たない導線（ミライ就活・チュートリアル・旧導線）だけで、アバター選択機能そのものは既に Redis に依存していないため。

#### 廃止対象

| 種別 | 場所 |
|---|---|
| キー定義 | `src/libs/redis-keys.ts:7-8` `buildSelectedInterviewerKey` |
| 書き込み | `select-interviewer.tsx:75`（開始）・`:102`（戻る）の2箇所のみ |
| 読み出し（サーバー） | `src/libs/get-interview-session.ts:41` |
| 読み出し（クライアント） | `src/hooks/use-interview-session.ts:49` |
| 選択画面のルート | `interview-setup/select-interviewer` / `interview-setup/tutorial/select-interviewer` / `(partner-b)/try/interview-setup/select-interviewer` の3本 |

#### 廃止後に面接官がどう決まるか

`resolveDefaultInterviewerId` の**シーン既定は7シーンすべて女性（ID 1 / 4 / 6 / 8 ＝ 田中 美咲）**。つまり男性面接官を選ぶ手段が消える。

| 導線 | 現状 | 廃止後 |
|---|---|---|
| 採用フロー v2（AI面接ステップ・AP） | **既に Redis を通らない** | 変化なし |
| 企業向けの旧導線（`interviewSetupUrl` 系） | 応募者が女性・男性から選ぶ | シーン既定（女性側）に固定 |
| ミライ就活（模擬面接・ピンポイント練習・/try 自己PR） | 同上 | `student` 既定の ID 1 に固定 |
| チュートリアル | 同上 | 募集のシーン既定に固定 |
| 英語トライアル | Redis を読むが未使用（ID 3 固定） | 変化なし |

企業別カスタム挨拶（`CUSTOM_COMPANIES_CONFIG`）は ID キーで定義されているため、既定 ID がそのペア（`1`/`2` または `4`/`5`）に含まれる限り文言は維持される。シーン設定とカスタムのキーがずれている企業は要確認。

#### 一緒に落ちるもの（廃止 PR で手当てが要る）

- **`{hashedEmail}:isSoundOnly` の唯一の書き手が消える**（`select-interviewer.tsx:78`）。タブレット受験の音声のみモードが旧導線で効かなくなり、常に VRM（14MB）を読み込む。端末判定を面接画面側か `getInterviewSession` へ移す必要がある
- **VRM の先読みの置き場が消える**（`use-interview-preload.hook.ts` の呼び出し元は選択画面の1箇所だけ）。camera-check / speaker-check など前段へ移す
- **モバイルの音声のみ判定が `selectedInterviewerId === '6'`**（`interview-screen-mobile.tsx` / `v2/mobile/interview-screen-mobile.tsx`）。`public` シーンの既定がちょうど ID 6 なので、廃止すると public シーンのモバイル受験が無条件に音声のみになる
- **Route Plan に `select-interviewer` を含む募集**（east-ntt / br-campus 等）は `job_route_urls` から行を外す必要がある
- `use-interview-session.ts:90` のローディング判定が `storedInterviewerId === null` に依存している

#### 廃止の前提

男性面接官を選べなくしてよいかは別途判断が要る。R2（ミライのメニュー別アバター固定）と R3（企業向けの管理画面指定）が入れば、どちらの導線も「運営が決める」形になるため、**R2 とセットで廃止するのが筋**。

## データモデル

表示タイプ・アバター・カスタム画像・背景をまとめて持つ必要があるため、`Job` に 1 カラムではなく設定のまとまりが要る。

```prisma
model Job {
  // ...
  interviewerDisplayType String? @member-12("interviewer_display_type") @member-11VarChar(20) // avatar3d | still | custom
  interviewerAvatarId    String? @member-12("interviewer_avatar_id")    @member-11VarChar(50)
  interviewerImageUrl    String? @member-12("interviewer_image_url")                    // カスタム画像（GCS）
  interviewerName        String? @member-12("interviewer_name")         @member-11VarChar(100)
  interviewBackgroundId  String? @member-12("interview_background_id")  @member-11VarChar(50)
}
```

- 応募者側は `/api/companies/{companyCode}/jobs/{jobCode}` の `job` select に足すだけで届く（`useInterviewConfig` / `getServerSideInterviewConfig` が既にこの経路を使っている）
- `JobInterviewConfig.interviewSettings`（Json・未使用）にまとめて入れる案もあるが、応募者側の取得に `include` が増え、キー検証も自前になるため見送り
- カスタム画像の保管は動画エントリーの画像ストレージ（`EntryMovieStorage` / GCS）と同じ仕組みに寄せられる
- **schema の正本は `wing-frontend`**。company-web は schema-sync で取り込む（migration は company-web では書かない）

## 影響範囲

### wing-frontend

| 対象 | 内容 |
|---|---|
| `src/types/interviewers.ts` | アバターマスター新設。`INTERVIEWERS` はサンプル社7リアスとして縮小 |
| `getVoiceKey()`（`:448`） | 戻り値が `'female' \| 'male'` 固定・判定が `voiceName.includes('Nanami')` という文字列一致。**14箇所**で `interviewerGender` として使われ、音声フォルダと音声のみモードの静止画を決めている。`Avatar.gender` 参照へ全面置換 |
| `select-interviewer` | 固定時はルートから外す。フックの実体コピー3本を1本に寄せる |
| `use-interview-preload.hook.ts` | 候補全件を prefetch する実装。固定なら1体だけ。静止画・カスタム画像なら prefetch 自体が不要 |
| 面接画面の背景描画 | 静止画（AP）画面は全画面背景＋4:3 カードで既に分離済み。**3D 画面の sound-only だけ**、背景画像そのものを静止画に差し替える実装のため作り替えが要る |
| `ApInterviewerImage` / `MobileApInterviewerImage` | 固定の `audioOnlyImageUrl` を、募集の設定値（アバターの立ち絵 or カスタム画像）から解決する形へ |
| `get-interview-session.ts` | 解決順序の集約点（R4） |
| 面接画面 6種＋チュートリアル | `interviewerGender` の参照元差し替え |

### wing（company-web）

| 対象 | 内容 |
|---|---|
| 採用フロー AI面接ステップ | ヘッダーの「担当者」チップと設定モーダル（表示タイプ・アバター・カスタム画像・背景・プレビュー）の追加 |
| 画像アップロード | カスタム画像の登録。`entry-movie-image-library-modal` と同じ作りに寄せられるが、**透過 PNG の判定は今どこにも無い**ため新規 |
| `src/types/interviewers.ts` | **wing-frontend と重複した 347 行のコピーが存在する**。マスター追加時に両方直す必要がある（分離するか、片方を正本にするかは別途） |
| API | 募集更新の PUT に `interviewerAvatarId` を追加 |

### wing-ai-backend

無改修。`interviewerId` はログ、`interviewerName` はプロンプト変数としてフロントから渡ってくる値をそのまま使う。

## 必要アセット

8体追加で必要になるもの。**ここが最大のコスト**。

| 種別 | 1体あたり | 8体合計 | 備考 |
|---|---|---|---|
| VRM モデル | 1（約14MB） | 8（約112MB） | 選択画面で候補を全件 prefetch する現行実装だと、8択を並べた瞬間に112MB を先読みする。固定なら1体で済む |
| 選択カード用サムネイル | 1 | 8 | 現行は `/images/interviewer_item_{index}.png` を ID から直に組み立てている |
| 音声のみモード用静止画 | 1 | 8 | 現行は `interview_{female\|male}_audio_only.png` の2枚のみ |
| 事前録音 | 15本 | **120本** | 内訳は下表 |

事前録音の内訳（1体あたり15本）:

| ファイル | 本数 | パス |
|---|---|---|
| 時間帯別の挨拶 | 3 | `/audios/shared/greeting/{key}/{morning,afternoon,evening}.wav` |
| 自己紹介 | 1 | `/audios/shared/intro/{key}.wav` |
| シーン別の最初の質問 | 5 | `/audios/shared/question/{key}/{student,career,public,name-only,high_school}.wav` |
| 相槌 | 2 | `{audioDir}/continue1.wav`, `continue2.wav` |
| フィラー | 3 | `{audioDir}/fillers1〜3.wav` |
| チュートリアル挨拶 | 1 | `{audioDir}/greeting-tutorial.wav` |

現在 `public/audios` 配下は全体で100ファイル・39MB。8体分で**ファイル数が2倍以上**になる。

**挨拶を TTS 生成に寄せる選択肢もあるが、面接冒頭は最も遅延が目立つ箇所**（過去に挨拶リピートの不具合が出ている箇所でもある）ため、事前録音の維持を前提に見積もっている。ここはコストと遅延のトレードオフとして別途判断が要る。

## 面接官マスタの命名と最終形

### 行の最終形

いまの 田中 美咲 / 佐藤 健吾 は**引退させる**。新しい 8 体は別人で、既存 2 体の差し替えではない。

| 時点 | 行数 | 内訳 |
|---|---|---|
| いま（段階3・4） | 2 | 既存 2 体 |
| 8 体投入後 | 10 | 既存 2 体（有効）＋ 新 8 体 |
| 移行完了後 | 10（稼働 8） | 既存 2 体は論理削除、新 8 体だけが選べる |

**行は消さない。** 過去の面接ログと募集の設定が参照先を失うため、引退は `deleted` / `deletedAt` の
論理削除だけで表現する（CSV の `deletedAt` 列に日付を入れれば seed で倒れる）。
有効／無効のフラグは持たない（`interview_section_masters` が `is_active` と `deleted` の 2 本を持ち、
片方だけ倒れた行で管理画面と面接が食い違う不具合を出しているため）。

### code の命名規則

`{見た目アーキタイプ}_{性別}` の snake_case。

```
office_female      田中 美咲（既存・引退予定）
office_male        佐藤 健吾（既存・引退予定）
young_female       柔らかい若手
young_male
specialist_female  専門職タイプ
specialist_male
senior_female      シニア
senior_male
...
```

- **人物名は使わない。** 表示名は企業ごとに差し替わる（`CUSTOM_COMPANIES_CONFIG`。ana 等で既にカスタム名がある）
- **選考段階（1次 / 2次）は使わない。** 選考段階はアバターの分類ラベルであって制御軸ではないと決めているため、
  code に焼くと運用上の意味が固定される
- **連番は使わない。** 旧面接官 ID（`'1'`〜`'9'`）は人物 × 面接シーン × 言語の合成値で、マスタの行と 1:1 ではない。
  数字を持たせると対応関係を誤解させる
- 他のマスタ（`interview_section_masters` の `greeting` / `closing`、`user_additional_info_masters` の
  `email` / `name_kana`）と同じ「意味スラッグ」の流儀に合わせる

### 8 体を入れる段階で捨てるもの

段階 3・4 の実装は**既存 2 体が居る間だけ成立する橋渡し**で、新アバター投入時に置き換える。

| 捨てるもの | 置き換え先 |
|---|---|
| `LEGACY_MASTER_CODE_VOICE_KEY`（マスタの code → 旧 2 体） | マスタの行をそのまま面接官として扱う |
| `resolveInterviewerIdByVoiceKey()`（人物 × シーン × 言語 → 旧 ID） | 面接画面が `voiceNameV1/V2` `audioPath` `vrmUrl` `stillImageUrl` をマスタから直読み |
| `CAN_SELECT_INTERVIEWER_IDS`（シーンごとの `[女性, 男性]` 2 枠） | 10 体は 2 枠に畳めないため表ごと不要になる |
| `INTERVIEWERS`（`'1'`〜`'9'` のハードコード） | マスタ。ただし過去ログの ID 解決用に読み取り経路は残す |

橋渡しの間は、**マスタに無い code（＝新アバター）を選んだ募集は「未設定」に落ちる**。
従来の解決順（練習メニュー → 応募者の選択 → シーン既定）に任せるので、黙って旧アバターが出ることはない。

### 8 体投入で必要になるアセット

各体につき VRM・サムネイル・静止画（音声のみモード用）・TTS 話者・事前録音。
事前録音はシーン別の挨拶を持つため **1 体あたり 5 シーン分**が要る
（`/audios/female-career/greeting.wav` の系統。相槌・フィラーは人物単位で 1 セット）。
10 体になると `/audios/{voiceKey}-{scene}/` の兄弟ディレクトリでは管理が破綻するため、
`/audios/{code}/greeting-{scene}.wav` へ寄せる（`getBaseAudioPath` の修正とセット）。

## 進め方（段階と TODO）

6段階に分け、**今回のスコープは段階4まで**。段階5・6は別途。

| 段階 | 内容 | 応募者から見た変化 | 今回 |
|---|---|---|---|
| 1 | リファクタリング（構造の整理） | 無し | ○ |
| 2 | ミライ就活のメニューごとにアバターを固定 | ミライで面接官選択画面が消える | ○ |
| 3 | 既存の設定をマスターデータ化＋CS向け管理画面 | 無し | ○ |
| 4 | 8体追加の準備＋募集ごとの選択 | 設定した募集だけ面接官が変わる | ○ |
| 5 | 背景設定 | 設定した募集だけ背景が変わる | — |
| 6 | 企業ごとのカスタマイズ | 企業が用意した画像・名前になる | — |

段階3と段階4は DB が連続する（同じマスタに行を足す）。段階2は段階1にだけ依存し、段階3・4とは独立に進められる。

### 段階1. リファクタリング

**目的**: 後続の段階が成立するよう、面接官まわりの構造を整理する。**応募者から見た挙動は一切変えない。**

いまの構造上の問題は「1つの面接官 ID が 見た目・声・挨拶テンプレート・挨拶音声フォルダ の4役を兼ねている」ことに集約される（[現状の実装](#面接官-id-が4つの役割を兼ねている)）。ID の軸が「性別 × 面接シーン」の掛け算なので、ここに分類4段を足すと 4 × 2 × 4 = 32 件になって列挙が破綻する。

TODO:

- [ ] **面接官 ID の役割を分離する**。見た目（アバター）を独立した型に切り出し、挨拶テンプレートはシーンから、挨拶音声フォルダは (性別, シーン) から解決する形にする。既存 ID `'1'`〜`'9'` はサンプル社7リアスとして残し、Redis の残存値と既存募集を壊さない
- [ ] **`getVoiceKey` の文字列一致をやめる**（`voiceName.v1.voiceName.includes('Nanami')`）。性別を明示的に持つ。**ID 3（英語・Misaki Tanaka）が `'male'` に落ちる既知の穴**があるため、挙動を変えないなら現状の値を明示的に持たせる判断が要る
- [ ] **立ち絵の出し分けを1箇所に集約する**。いま6ファイルで `getVoiceKey` → `interview_{female,male}_audio_only.png` の同じコピペになっている
- [ ] **音声のみモードの判定を1箇所に集約する**。いま3系統ある（Redis の `{hash}:isSoundOnly` / AP 画面は常に true / モバイルは `selectedInterviewerId === '6'` のハードコード）。段階2で選択画面を外すと Redis の書き手が消えるため、ここが先に要る
- [ ] **背景画像の定数を集約する**。`BACKGROUND_IMAGE_URL` が10ファイルにローカル定義で散在している。段階5の前提
- [ ] **`use-select-interviewer.hook.ts` の実体コピー3本を1本にする**。フォールバック値が `['1','2']` と `[]` で食い違っている
- [ ] **`src/types/interviewers.ts` の company-web 側コピーの扱いを決める**。同期対象なのに 347行 vs 564行で内容がズレている

完了条件: 既存の全導線（ミライ・旧導線・採用フロー v2・AP・チュートリアル・英語）で応募者の見え方が変わらないこと。

### 段階2. ミライ就活のメニューごとにアバターを固定

**目的**: ミライ就活で応募者に面接官を選ばせるのをやめ、練習メニューごとに運営が決める。

**粒度はメニュー単位**（面接シーン単位ではない）。ミライは模擬面接・ピンポイント練習とも `interview_scene='student'`、`/try` 自己PR が `self_pr` で、メニュー3つに対しシーンは2つしかないため。

| メニュー | 割り当てるアバター |
|---|---|
| 模擬面接（15〜20分） | 採用担当者っぽい方 |
| ピンポイント練習 / 一般質問 | 柔らかい若めのアバター |
| ピンポイント練習 / 業界別質問（金融・IT 等） | 専門職っぽい方 |

TODO:

- [ ] **メニュー → アバターの対応表を持つ**。`src/configs/partner-b/configs/questions.config.ts` の各項目に `avatarId` を併記するのが最小
- [ ] **`chat.tsx` / `questions.tsx` が avatar をクエリで渡す**。いま `interview_scene` / `interview_url` を渡しているのと同じ経路に足し、`config-check` で確定させる
- [ ] **ミライの導線で選択画面を通さない**。`/interview-setup/select-interviewer` と `(partner-b)/try/interview-setup/select-interviewer`
- [ ] **VRM の先読みの置き場を移す**。`use-interview-preload.hook.ts` の呼び出し元が選択画面の1箇所しかないため、選択画面を外すと先読みが消える。camera-check / speaker-check など前段へ
- [ ] **音声のみモードの書き込みを手当てする**。`{hash}:isSoundOnly` の唯一の書き手が選択画面（`:78`）。段階1で集約した判定に寄せる
- [ ] **ミライ分の Redis 読み出しを外す**（[R9](#r9-応募者による面接官選択redisの廃止) のミライ分）

注意: **段階1 の「音声のみモードの集約」と「VRM 先読みの移動」が前提。** この2つを飛ばすと、ミライでタブレット受験の音声のみモードが効かなくなり、面接冒頭で 14MB の VRM を読むことになる。

アセットが未投入の間は、3メニューとも既存2体のどちらかに割り当てて先に仕組みだけ入れる。

### 段階3. 既存の設定をマスターデータ化＋CS向け管理画面

**目的**: いまコードにハードコードされている面接官の設定を、マスターデータとして運用で足せるようにする。

**スコープは「今ある設定をそのままマスタへ移す」までで、8体・背景・企業別カスタマイズの設計は含めない。**

TODO:

- [ ] **`interviewer_avatar_masters` を作る**（DDL の正本は wing-frontend）。持つのは見た目と表示名（`code` / 表示名 / 性別 / VRM URL / サムネイル URL / 立ち絵 URL / 並び順）。引退は**論理削除1系統**（`is_active` と `deleted` の2本は持たない。`interview_section_masters` が2本持っていて、片方だけ倒れた行が管理画面と面接で食い違う不具合を出しているため）
- [ ] **ER図を `prisma/README.md` に追加する**（`main` 向けの別 PR）
- [ ] **既存の面接官をマスタへ投入する**。seed の正本は company-web の `prisma/seeds/master/csv/`（wing-frontend の migration に INSERT を書く前例はゼロ）
- [ ] **マスタ取得 API**（CS向け画面用・応募者側の読み出し用）
- [ ] **`INTERVIEWERS` のコード定義からマスタ参照へ切り替える**。段階1 のサンプル社7リアスを経由して既存 ID からマスタ行を引けるようにする
- [ ] **CS向けマスタ管理画面**。`isFeatureAccessible`（URL クエリ `access_code` 一致）配下に置く。一覧・追加・編集・引退（論理削除）
- [ ] **画面のルートを決める**。マスタは企業横断なので、募集配下（`/jobs/{jobCode}/...`）ではなく新しいルートが要る

完了条件: マスタの行を書き換えると応募者側の面接官の見た目が変わること。既存の行のままなら挙動が変わらないこと。

### 段階4. 8体追加の準備＋募集ごとの選択

**目的**: アバターを8体に増やし、募集ごとに1体を選べるようにする。

アバターの分類（[概要](#概要)の表）は**人物像のラベルであって、システムの制御軸ではない**。管理画面は8体を並べて1体選ぶだけで、どの選考段階に使うかは運用に委ねる。

TODO（アセット）:

- [ ] **VRM 8体**（1体 約14MB・計 約112MB）
- [ ] **立ち絵8枚。透過 PNG であること**。現行の `interview_{female,male}_audio_only.png` は人物と背景が焼き込まれた1枚で、そのまま使うと背景の中に背景が写る
- [ ] **選択カード用サムネイル8枚**
- [ ] **事前録音 120本**（1体15本 × 8体。時間帯別の挨拶3・自己紹介1・シーン別の最初の質問5・相槌2・フィラー3・チュートリアル挨拶1）

TODO（実装）:

- [ ] **マスタに8体を投入する**（段階3のマスタへ行を足すだけ）
- [ ] **募集ごとの設定テーブル `job_interview_avatars` を作る**。`job_interview_configs` の子（`job_interview_config_id` は一意）。面接官はアジェンダと一体の概念で、募集複製が面接設定ごとコピーされる経路にもそのまま乗る
- [ ] **取得・保存 API**。保存時に面接設定が無ければ作ってから紐付ける（面接セクションの追加と同じ扱い）
- [ ] **採用フローの AI面接ステップに担当者チップ＋選択モーダル**。未設定は「担当者：未設定」＋破線枠。この画面に保存フッターは無いため即時保存
- [ ] **応募者側の面接画面が募集の設定を反映する**。解決順は [R8](#r8-移行と後方互換) のとおり
- [ ] **VRM の先読みが8体全件を読まないようにする**。現行は候補全件を prefetch する実装なので、8択を並べた瞬間に 112MB を先読みする
- [ ] **v1 企業（`agendaVersion = v1`）の扱いを決める**（[R4](#r4-v1-企業の扱い)）。採用フロー画面が無いため、この入口が届かない

段階4で決める必要があるもの:

- **既存2体を8体に統合するか、10体にするか**（「1次面接＝採用担当者っぽい話しやすい方」が既存2体の置き換えかどうか）
- **カードの表示名を人名にするか分類名にするか**（挨拶文は `{name}` を人名で埋めるため、人名は別途必要）
- **英語面接官（ID 3）を8体体制のどこに置くか**
- **事前録音120本のコストと、挨拶を TTS 生成に寄せるかのトレードオフ**。面接冒頭は最も遅延が目立つ箇所のため、事前録音の維持を前提に見積もっている

### 段階5. 背景設定（今回のスコープ外）

[R6](#r6-背景を選べるようにする) の内容。背景のマスタと、募集ごとの背景の選択。

**3D 画面の音声のみモードだけ作り替えが要る。** 静止画（AP）画面は全画面背景＋4:3 カードで既に背景と人物が分離しているが、3D 画面は背景画像そのものを静止画に差し替える実装になっている。

### 段階6. 企業ごとのカスタマイズ（今回のスコープ外）

[R5](#r5-表示タイプを-3-つ持つ) のカスタム画像と、`CUSTOM_COMPANIES_CONFIG` のハードコード運用（名前・挨拶文・専用音声）の置き換え。

この段階で決める必要があるもの:

- **カスタム画像のときの声**（アバターに紐づく `voiceName` が使えない）
- **カスタム画像のときの挨拶音声**（事前録音がアバター単位のため TTS 生成に切り替わり、冒頭の遅延が増える）
- **実在の社員の写真を使えてしまうこと**への運用ルール（本人同意、退職時の差し替え）
- 透過 PNG かどうかの判定（現状どこにも無い）

## 未決事項

段階ごとの判断は各段階の TODO に移した。ここに残るのは段階をまたぐもの。

- **管理画面の設定を企業単位のマスタでも持つか**（全募集の既定値）。段階4は募集単位のみを前提にしている。企業単位を足すなら解決順が1段増える
- **応募者側で選択画面を消したあと、誰が面接官かを事前に知らせる画面を挟むか**。VRM の先読みのタイミングを確保する意味でも、カメラチェック後に1枚入れる案がある（段階2・段階4の両方に関わる）
- **`CUSTOM_COMPANIES_CONFIG` の企業別カスタム（名前・挨拶文・専用音声）をいつマスタへ寄せるか**。8体それぞれに企業別カスタムを持てるようにすると音声ファイル数が掛け算になる（段階3のマスタ設計と段階6の両方に関わる）

## 参照

- 画面イメージ: 別アーティファクト（本メモと対）
- 既存の関連メモ: `.claude/work/20260727-ai-interview-multi-step-design.md`, `.claude/work/20260725-recruitment-flow-step-identity-design.md`
