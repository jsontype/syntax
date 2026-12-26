# r-4-co（ライトプラン 3 募集）QA 調査

作成日: 2026-08-22
最終更新: 2026-08-23
ステータス: 実装中（E2E 実行済み・不具合 3 件を検出）

## 概要

QA で挙がった `r-4-co` の 3 募集（通称「詳細 / 標準 / 簡易」）の設定が正しいかを確認する。

**要件そのものは `docs/setting/r-4-co/README.md`**（恒久ドキュメント）。
本ファイルは調査の経緯・確認観点・進捗だけを持つ。

3 募集はライトプラン専用の**アルバイト向けフローテンプレート 3 種**から作られており、
テンプレート定義（`types/recruitment-flow/base.ts` と `part-time/template-content.ts`）が
要件の正。外部の要件資料は存在しない。

3 テンプレートは募集設定・フォーム設問・AI面接アジェンダを共有し、**差はステップ構成だけ**。

## TODO管理

### Phase 1: 要件整理

- [x] 「詳細 / 標準 / 簡易」の正体を特定（テンプレート 3 種）
- [x] `docs/setting/r-4-co/README.md` に要件を整理（PR #2316）

### Phase 2: 管理画面側の E2E（読み取り専用）

- [x] リーダーを `flows/default/` へ汎用化（PR #2317・マージ済み）
- [x] 募集設定・ステップ構成・AI面接ステップの行（PR #2318）
- [x] 応募フォーム 6 問（PR #2319）
- [x] AI面接アジェンダ 4 項目（PR #2320）
- [x] 動画説明会・応募者情報の中身（PR #2321）
- [x] 上記 5 本を main へマージ（2026-08-22）。main 上で 18 テスト認識・baito-mynavi の 15 テストも維持
- [x] 生存マスター検証を追加（PR #2330。#2328 は別作業のファイルを巻き込んだため close）
- [x] **dev で実行（2026-08-23）: 13 passed / 8 failed** → 結果は下記
- [ ] 検出した 3 件を修正する
  - [ ] `holiday_work` の v3 参照を生存世代へ張り替える（dev の 3 募集 + 本番の 3 募集）
  - [ ] `JOB_SELECT` に `enableSmartphoneSupport` を追加する
  - [ ] 動画説明会に動画を登録する（運用作業）

### Phase 3: 応募者側

- [x] 面接シーンの案内文とアジェンダの食い違い（観点 3）→ デッドコードで実害なしと確定
- [x] スマホ受験の経路（観点 4）→ 到達可・404 なし。PC レイアウトが出る点は UX 課題
- [ ] スマホ実機で v1 面接画面の見た目を確認する（レスポンシブ未対応）
- [ ] 応募者側 E2E の要否を判断する（wing-frontend 側。本番では実施しない）

### Phase 4: 波及の確認（今回の 3 募集の外）

- [ ] 面接シーン未設定の募集がスマホで 404 になる問題（観点 4）の影響範囲を洗う
- [ ] AP v2 モバイルのアジェンダ項目ハードコード（観点 4）を起票するか判断する
- [ ] 論理削除された v3 マスターを指すアジェンダが他社の募集に無いか確認する（観点 2）

## E2E 実行結果（2026-08-23・dev）

21 テストを実行して **13 passed / 8 failed**。失敗は 3 種類。

### (1) `holiday_work` が論理削除済みの v3 を指している（3 募集すべて）★実在の不具合

保存されているアジェンダ（3 募集で同一）:

```
["greeting@v1","strength@v4","parttime_experience@v4","holiday_work@v3","long_vacation@v2","closing@v1"]
```

`holiday_work` だけ **v3** を指しており、v3 は 2026-08-22 に論理削除された。生存世代は v2 / v4。

- 管理画面には「休日出勤について」が表示される（アジェンダ 4 項目のテストは **PASS** した）
- ai-backend は `master.deleted` を読み飛ばすため、**面接でこの質問が出ない**
- 固定枠（`greeting@v1` / `closing@v1`）は生存しているので、設問が余分に削られる二次被害は無い

観点 2 で予測した「管理画面では見えるのに面接で消える」が、そのまま起きていた。

### (2) 動画説明会に動画が 0 件（標準版・詳細版）★設定漏れ

テンプレートは動画を登録しないため、公開前の手動登録が必要。0 件だと応募者側で視聴完了に
できず「次へ進む」が活性化しないため、**フローが進まない**。

### (3) `enableSmartphoneSupport` が GET API に含まれない（3 募集すべて）★API の不備

募集設定の他 4 項目（`interviewLimit=1` / `interviewEndUrl=/interview-results/complete` /
`interviewScene=part_time` / `interviewUrl=/interview/trial-part-time`）は**すべて正しい**。
`enableSmartphoneSupport` だけ `undefined` が返った。

原因は `JOB_SELECT`（`libs/jobs.server.ts`）に `enableSmartphoneSupport` が無いこと。
**PUT は受け取って保存するのに GET は返さない。**

**募集編集画面には影響しない。** `job-edit.tsx` は `JOB_SELECT` を使わず、Server Component で
独自の select を書いてこの項目を取得しているため、画面表示は元から正しい。影響を受けるのは
BFF API の利用者（今回の E2E など）だけ。→ PR #2331 で `JOB_SELECT` と `Job` 型に追加した。

同じく `enableTutorial` / `enableAgenda` も `JOB_SELECT` に無い。こちらは API 利用者側で
必要になった実例がまだ無いため未対応。

### PASS した 13 件

ステップ構成 / AI面接ステップの 3 行 / 応募フォーム 6 問 / AI面接アジェンダ 4 項目 /
応募者情報の項目。**テンプレート適用そのものは正しく動いている。**

## 確認観点

コード上の既知の未修正・注意点。dev の実データとの照合で優先して確認する。

### 1. 募集設定のプラン制限が未マージ

PR #2275〜#2279（5 本）が OPEN のまま。2026-08-17 に本番ライトプラン企業のデモ募集で出た
指摘 2 件が未修正。

- 制限導入前に作られた募集は `interviewLimit = null` が残り、表示は「無制限」で
  実際に無制限で受験できる（応募者側は null を無制限として通す）
- 募集編集の着地画面 URL の選択肢に `report` / `submission` が出る

テンプレート適用は `interviewLimit: 1` を明示的に PUT するため、**テンプレートから作った募集は
この穴を踏まない**想定。テンプレート適用後に募集編集画面を開いて保存した場合の挙動は要確認
（フォームは初期値と同値のキーを送らない）。

詳細は memory の `reference-job-setting-plan-enforcement-gaps`。

### 2. AI面接セクションマスターの世代（promptVersion）

`buildInterviewSectionPayloads`（`types/agenda.ts`）は **`code` 一致で見つかった最初の 1 件**を
採用し、`promptVersion` を考慮しない（`libs/section-master-versions.ts` の
`pickRepresentativeSectionMasters` は一覧表示用で、テンプレート適用はこれを通らない）。
マスター一覧 API の `orderBy` は `category` → `code` のため同一 code 内の順序は不定。

#### 混在そのものは設計上正常（2026-08-23 調査済み）

ai-backend は**セクションごとに独立して** `app/yaml/sections/{code}/config.{prompt_version}.yaml`
を引く（`interview_config_resolver.py:245-256` でセクション毎に `master.prompt_version` を載せ、
`section_transition_manager.py:274-292` でそれぞれ読む）。面接全体の版
（`/interview/trial-part-time` はフロントで `promptVersion="v1"` 固定）とセクションの版は別系統で、
突き合わせ検証も存在しない。DB の unique 制約も `(code, company_code, prompt_version)` に
変更されており、世代並存は意図された設計。

よって **PR #2320 の annotation は assertion に上げない**。混在で変わるのは面接の口調・深掘り挙動
（世代ごとにモデルが違う）で、機能は落ちない。

#### 危険なのは「YAML が無い世代」と「論理削除された世代」

**(a) YAML が無い世代を指すと面接全体が 500。** `section_transition_manager.py:274-292` は
try/except なしで YAML を読み、`FileNotFoundError` が `interview_response.py` まで素通りして
HTTP 500 になる。面接開始時の最初のリクエストで落ちるため、そもそも面接が始まらない。
該当セクションだけスキップする fallback は無い。過去に実際に起きている
（ai-backend の `863a9ae9` が「一問一答セクション4件に v3 設定を追加し面接開始時の500を解消」）。

ai-backend の YAML 実在状況（対象 4 code）:

| code | 実在する config |
| --- | --- |
| `strength` | v1 / v2 / v3 / v4 ほか |
| `parttime_experience` | **v4 のみ**（+ plenus）。v1 / v2 / v3 は無い |
| `holiday_work` | v2 / v3 / v4（v1 無し） |
| `long_vacation` | v2 / v3 / v4（v1 無し） |

**(b) 論理削除された世代を指すと、質問が黙って消える。** これが今いちばん危ない。

- seed CSV の **v3 行はすべて `deletedAt=2026-08-22`**（`strength` / `holiday_work` /
  `long_vacation` を含む多数）。v3 は一括で論理削除された
- company-web の `getInterviewConfig` は `jobInterviewSections` に `deleted: false` を掛けるが、
  join した `sectionMaster` の deleted は見ない → **管理画面には 4 項目そのまま表示される**
- ai-backend は `master.deleted` で `continue` する（`interview_config_resolver.py:236-243`。
  例外ではなく skip）→ **面接からその質問が消える**
- さらに `db_sections[1:-1]` で先頭・末尾を固定枠とみなして落とすため、greeting / closing の
  master が消えていると**本物の質問が 1 件余分に削られる**

つまり **管理画面の E2E では検出できない**。アジェンダの各項目が
「生存しているマスター」を指しているかを別途見る必要がある（→ 対応する E2E を追加した）。

なお memory の `ap-section-masters-missing` にある「`parttime_experience` の行が無い」は
2026-08-07 時点の情報で、seed には 4 code すべて共通行がある。

#### `busy_season_availability`

ai-backend に YAML が一切存在しない。company-web の seed には残っているが
`deletedAt=2026-07-30` で論理削除済み。生きた master 行が残っていれば確実に 500 になる。

### 3. 面接シーンの案内文とアジェンダの不一致 → 実害なし（2026-08-23 調査済み）

`part_time` シーンの案内文（`types/interview-scene.ts` の `INTERVIEW_QUESTIONS`）は項目を
「過去のご経験」「健康状態」・約 10 分と定義しており、テンプレートのアジェンダ 4 項目と食い違う。

**が、この定数は両リポジトリで完全な未使用コードだった。**

- company-web: 定義行（`src/types/interview-scene.ts:35`）以外に参照が 0 件
- wing-frontend: 参照は `interview-sidebar` / `interview-sidebar-plain` の 2 コンポーネントだけで、
  そのどちらも**どこからも import / mount されていない**。最後の描画箇所（`presentation-screen.tsx`）
  からは 2025-09-15 の `415b1ba01` で削除済み
- ai-backend の挨拶（`greeting_part_time_start.yaml`）も設問項目を読み上げない

同じファイルの `ORGANIZATION_TYPE_LABEL` は `/interview-setup/enter-name/` で実際に使われているため、
ファイル全体が死んでいるわけではなく `INTERVIEW_QUESTIONS` だけがデッドコード。

**応募者にも運用者にも表示されないため、不具合ではない。** 要件定義にも書かない。

### 4. スマホ受験の経路（2026-08-23 調査済み）

テンプレートは `enableSmartphoneSupport: true` を設定する。`src/e2e/README.md` に
「モバイル UA だと AI 面接の redirect 先が未実装で 404」との記述があったため確認した。

#### 結論: part-time テンプレートの募集はスマホから面接に到達できる（404 にならない）

- `mobileInterviewRedirect`（`src/middleware/mobile-interview-redirect.ts:92-177`）の振り替え規則に
  `/interview/trial-part-time` が無いため、どの規則にも一致せず素通りする
- `mobileRedirect`（`src/middleware/mobile-redirect.ts:71-78`）は
  `enableSmartphoneSupport === true` なら通過（false なら `/mobile-info` 行き）
- route_urls の URL はそのまま開かれる。応募者側にモバイル書き換えは無く、
  振り替えるのは上記 middleware だけ

**ただし着地するのは PC 用の v1 面接画面**（`interview-screen/v1/{stt,vad}`）。
レスポンシブクラス（`sm:` / `md:` / `lg:` / `xl:`）の出現数が **0** で、サイドバー 384px 固定の
横並びレイアウト。モバイル専用の part-time 画面は存在しない
（`/interview/mobile/trial-part-time` も `/v2/interview/mobile/` 配下にも無い）。
→ 機能はするが、スマホ縦画面での実用性は疑わしい（実機未確認）。**UX の課題として残る。**

#### 別リスク: 面接シーンを設定していない募集はスマホで 404

- AI面接ステップの既定 URL は `/v2/interview/custom/{companyCode}`
  （`DEFAULT_INTERVIEW_SCREEN_URL_TEMPLATE`）
- middleware（`mobile-interview-redirect.ts:139-144`）はこれを
  `/v2/interview/mobile/custom/{company}` へ振り替えるが、**その page は 2025-12-11 の
  `56137d1b8` で削除されたまま**（PC 版だけ 2026-07-07 の `e1a64fa2e` で再追加）→ 404
- part-time テンプレートは `interviewScene: 'part_time'` を設定するので
  `/interview/trial-part-time` になり、この穴は踏まない
- **テンプレートを使わずに作った募集・面接シーン未設定の募集が該当する。**
  r-4-co の 3 募集は対象外だが、影響範囲は広い

#### AP v2 モバイル経路のアジェンダ項目がハードコード（さらに別経路）

- `v2/ap/interview-screen.tsx:73` と `v2/mobile-ap/interview-screen-mobile-ap.tsx:59` に
  `fallbackItemLabels={['募集条件', '通勤方法', '時給・収入']}` のハードコードがある
- `src/app/v2/interview/mobile/ap/trial/[sessionId]/page.tsx:34-35` は `sceneType="trial"` のため
  `useCustomQuestionItems(null)` で items が空 → **常にこの 3 項目が表示される**（DB アジェンダと無関係）

#### iPad の懸念（未実機検証）

`use-screen-recording.hook.ts:19` の `isMobile()` は iPhone / Android 携帯のみ true で **iPad は false**。
一方 middleware は iPad をモバイル扱いして通す。iPad では `getDisplayMedia` を試すが
iPadOS Safari では未実装のため失敗し、`isRecording` が false のまま面接が開始されない可能性がある
（`interview-screen.tsx:337-340` を通らない）。

### 5. 3 募集間の差分がステップ構成だけであること

募集設定・フォーム設問・AI面接アジェンダは 3 募集とも同一になるのが要件。
どれかにズレがあれば、テンプレート適用後の手動編集か適用失敗を疑う。

## 実装詳細

### E2E の構成

| ファイル | 役割 |
| --- | --- |
| `src/e2e/flows/default/job-config.reader.ts` | 募集設定の汎用リーダー（`companyCode` 引数） |
| `src/e2e/flows/default/light-plan-template.fixture.ts` | テンプレート定義からの期待値 |
| `src/e2e/flows/default/recruitment-flow-steps.flow.ts` | ステップを種別タグで扱う手順 |
| `src/e2e/specs/flows/default/light-plan-template.reader.spec.ts` | 3 募集をテーブル駆動で検証（21 テスト。うち生存マスター検証 3 件は PR #2328） |

3 募集で共通の期待値を 1 組だけ持ち、同じ検証を当てる。動画説明会・応募者情報は
そのステップを持つ募集だけで実行する。

### 実行

```bash
cd services/company-web
npx playwright codegen --save-storage=src/e2e/.auth/state.json \
  "https://company.development.nest.tsubasa-dev.example/"

E2E_BASE_URL=https://company.development.nest.tsubasa-dev.example \
  npm run e2e -- src/e2e/specs/flows/default/light-plan-template.reader.spec.ts
```

## トラブルシューティング

### dev に到達できない（403 / 503）

**症状**: dev の管理画面・応募者側どちらも、VPN 外からだと HTML の `403 Forbidden`
または `503`（同じホストで日によって変わる）が返る。Cookie の有無に関係なく起きる。

**原因**: dev は IP 制限があり、VPN 外からは到達できない。加えて手元の Cookie
（`jsontyper_auth_session` / `privileged_login_status`）は 2026-08-13 に失効している。

**切り分け**: Cookie なしでトップを叩いて 403 / 503 なら VPN の問題。
`/login` へリダイレクトされるなら VPN は通っていて Cookie の問題。

**解決策**: VPN を繋いだ状態で codegen を回して `state.json` を取り直す。
VPN が切れた状態で codegen すると空の Cookie で上書きされるため、保存後に中身を確認する。

## 学習事項

- `hasOther` の設問は、末尾に `content: 'その他'` / `editable: true` の選択肢 1 件として保存される
  （`toChoicePayloads`）。GET 復元時は `editable` で `hasOther` へ戻す
- テンプレート適用はフォーム編集画面と同じ `toQuestionPayloads` を通るため、
  設問の保存形は手動作成と同じになる
- 固定枠（挨拶・クロージング）の判定は `category`（`opening` / `closing`）が本体の軸
  （`isFixedSection`）。code（`greeting` / `closing`）は企業固有マスターで揺れうる
- `interview-config` の GET は `depthMode` / `depthMin` / `depthMax` / `promptVersion` /
  `category` をすべて返す（`getInterviewConfig`）
- 繁忙期の項目に `busy_season_availability`（`long_vacation` と表示名が同じ）を選ぶと、
  wing-ai-backend に対応する YAML が無いため面接の初回リクエストが 500 になる。
  テンプレートが `long_vacation` を指定しているのはこのため
