# アジェンダ（採用フロー）テンプレートが選べない問題 — 要件整理

作成日: 2026-09-11
最終更新: 2026-09-13
ステータス: **完了**（実装は `release/20260929` まで到達・E2E 追随と Issue 整理も 2026-09-13 に実施。`main` / 本番には未反映）

## 現在地（2026-09-13 実測・`origin/release/20260929` = `f1d9cb78`）

D1〜D5 の実装は 6 PR すべて `release/20260929` に入っている。コードで確認した実体:

| 決定 | 実体 | 場所 |
|---|---|---|
| D1 はじめに追加 | `INTRODUCTION: 'introduction'`・追加メニュー先頭・単一インスタンス・URL `['/introduction']` | `types/recruitment-flow/base.ts:17,68,88,163` |
| D2 終わりに削除可 | `isDeletingEndingStep` + 公開中ガード `isDeleteBlocked` | `contents/recruitment-flow/recruitment-flow.tsx:209,211` |
| D3 初期フロー廃止 | `createInitialJobRouteUrls` / `buildInitialRouteUrlRows` が `job-route-urls.server.ts` から消滅 | grep 0 件 |
| D4/D5 公開チェック | `validateJobPublishable` / `hasEndingFlowStep` / `isJobPublished` | `libs/recruitment-flow.server.ts`・`libs/jobs.server.ts`・`types/recruitment-flow/index.ts` |
| 作成時は非公開固定 | `POST /jobs` が `body.isActive === true` を弾く | `api/companies/[companyCode]/jobs/route.ts:292` |
| 着地画面欠落の警告 | 「「終わりに」がないと、この募集は公開できません。」 | `recruitment-flow.tsx:207,539-542` |

**`main` には入っていない**（6 PR とも base が `release/20260915`）。本番反映はリリース時。

### この 4 PR のあとに入った採用フロー関連の変更

| PR | 内容 | 本件との関係 |
|---|---|---|
| #2493 | 動画説明会ステップの作成時に公開中の空セミナーを用意する | 別件（#2035 系の再発防止） |
| #2497 | 「マイページ」ステップを先頭固定にする | **論点 8 の一部を消化**。`isMyPageFlowStep` を `isEndingFlowStep` の隣に追加し、同じ構造で先頭固定 |
| #2500 | 応募者情報ステップの追加時に項目の既定値を保存する | 別件 |
| #2501 | AI面接ステップの導線を採用フロー専用の画面に向ける | 別件 |
| #2542 | 採用フローのステップ操作後に RSC を取り直す | 別件（Next16 の戻る挙動） |

`recruitment-flow.tsx:511` のコメントが「「終わりに」は末尾固定・「マイページ」は先頭固定」になっており、
**はじめに（introduction）の先頭固定は入っていない**（論点 8 のとおり #2422 側へ送った状態のまま）。

## 概要

採用フロー設定画面（`/jobs/{jobCode}/dashboard/agenda/recruitment-flow`）で
**「アジェンダの作成」モーダル（フローテンプレート選択）が実運用では一度も表示されない**。

- 表示条件が「ステップ 0 件」のみ（`recruitment-flow.tsx:199`）
- 新規募集には初期フロー 3 ステップが必ず投入される（`job-route-urls.server.ts:361-420`）
- 「終わりに」は削除できない（`recruitment-flow.tsx:553` / `use-recruitment-flow-step.hook.ts:444`）
  → **ステップ数は絶対に 0 にならない**

関連 Issue: #2422（OPEN・「終わりに」固定化の要求元）/ #2035・#2037（CLOSED・公開ブロックの前例）/ #2031（OPEN・応募者側の縮退なし）

## 決定事項（2026-09-11 合意）

スコープは以下 5 点。#2035（セミナー未解決の公開ブロック）は**今回のスコープ外**。

| # | 決定 | 対応する要件 |
|---|---|---|
| D1 | 「はじめに」をステップ追加メニューから追加できるようにする | R4 案 A |
| D2 | 「終わりに」を削除できるようにする（#2422 の「固定化」要求は更新する） | R2 |
| D3 | 募集作成時の初期フロー投入をやめる | R1 |
| D4 | 公開時、アジェンダ v2 の募集は **ステップ 0 件なら公開不可** | R3-1 |
| D5 | 公開時、アジェンダ v2 の募集は **「終わりに」が無いと公開不可** | R3-2 |

既存募集の扱い:

- **公開中の既存募集は対象外**（触らない・強制非公開もしない）。
- **未公開の既存募集は D2 + D3/D4/D5 で救済される**: 「終わりに」も含めて全ステップを削除できるようになるため 0 件にでき、そこでテンプレート選択モーダルが自動表示されて組み直せる。壊れた状態のまま公開しようとすれば D4/D5 が弾く。

## 実装前に確定が必要な点（C1 は決定済み）

| # | 論点 | 推奨 |
|---|---|---|
| C1 | ~~募集作成と同時に公開できる現行仕様~~ | **決定（2026-09-11）: 作成時は非公開固定**。作成フォームの公開ラジオを非活性にし「採用フロー設定後に公開できます」と注記する。作成 API 側でも `isActive=true` を弾く（画面を迂回した場合の保険）。**募集期間は公開モードと結合しているため、作成時には設定できなくなる** — 作成後の編集で設定する運用になる点は CS へ周知が要る |
| C2 | **「アジェンダ v2 の募集」の定義**。`Company.agendaVersion === 'v2'` だけか、`Job.enableAgenda` も見るか | `agendaVersion === 'v2' && enableAgenda === true` を対象にする。`enableAgenda=false` の募集は旧導線（`interviewSetupUrl` / 直接面接）が正なので、0 件でも公開できて良い |
| C3 | **「終わりに」の判定方法**。既存募集には `flowStepType=null` + ステップ名「終わりに」の行が残っており（PR #2397 の DB 更新が未適用）、**リネームされていると `isEndingFlowStep` で拾えず、未公開の既存募集が誤って公開ブロックされる** | 判定は「末尾のステップが `isEndingFlowStep` を満たす」＋「代表行の `url` が `/interview-results/` 始まり」の **or** にして取りこぼしを防ぐ。あるいは PR #2397 の SQL を先に流す |
| C4 | **「はじめに」ステップの仕様**（下記 R4 に詳細） | 1 募集 1 つまで・編集 UI なし・テンプレートには含めない、を推奨 |

## 追加で入れることを推奨（安価・事故防止）

- **「終わりに」削除の確認モーダルに警告文言**を入れる。「公開中の既存募集は対象外」は*過去分*の話で、D4/D5 を通して公開した募集から後で「終わりに」を消せば同じ事故（応募者が最終ステップ完了後に前のステップへ押し戻される）が起きる。公開状態の再チェックまでは要らないが、削除時の一言は入れておく。
- 「終わりに」が無いフローの採用フロー画面に警告表示（公開できない理由を公開操作の前に見せる）。

## 事実確認（コード根拠）

> 以下は **2026-09-11・実装前**のスナップショット。#2484〜#2489 で 2・3・5・10 は変わっている
> （初期フロー投入は廃止、「終わりに」は削除可、`enableAgenda=false` の裏技は不要、「はじめに」は追加メニューにある）。
> 現在の実体は冒頭「現在地」の表を見ること。

| # | 事実 | 根拠 |
|---|---|---|
| 1 | モーダルの表示条件は `isEditable && steps.length === 0 && !dismissed` | `src/components/contents/recruitment-flow/recruitment-flow.tsx:199` |
| 2 | v2 企業 × `enableAgenda=true` の新規募集に初期フロー（はじめに / AI面接 / 終わりに）を投入 | `src/app/api/companies/[companyCode]/jobs/route.ts:328-338`、`src/libs/job-route-urls.server.ts:361-420` |
| 3 | 「終わりに」は UI から削除メニューを出さず、フックでも弾く | `recruitment-flow.tsx:553`、`use-recruitment-flow-step.hook.ts:54,444` |
| 4 | サーバー側（`DELETE /job-route-urls/{id}`）に「終わりに」ガードは無い（クライアントのみ） | `src/app/api/.../job-route-urls/[id]/route.ts` |
| 5 | 現状モーダルに到達する唯一の方法は「[CS用]アジェンダ機能を有効にする」を **OFF** で募集を作ること | `src/e2e/specs/flows/default/light-plan/template-apply.spec.ts:51-77` |
| 6 | `enableAgenda=false` はサイドバーの「アジェンダ」メニューを隠す | `src/components/features/job-detail-sidebar/job-detail-sidebar.tsx:75` |
| 7 | → 実運用では **ライトプランのアルバイトテンプレ 3 種も含め、全テンプレートが到達不能** | 5 と 6 の合成 |
| 8 | 「終わりに」の本文は行に束縛された `job_entry_movie_configs.endingMessage`、着地画面は行の `url` | `ending-step-content/hooks/use-ending-step-content.hook.ts:64-140` |
| 9 | 「終わりに」は追加メニューに存在し、消えても再追加できる（末尾固定） | `types/recruitment-flow/base.ts:71`、`use-recruitment-flow-step.hook.ts:520-545` |
| 10 | 初期フローの「はじめに」は `flowStepType=null`。追加メニューにもテンプレートにも無く、消すと二度と作れない | `job-route-urls.server.ts:366-377`、`base.ts:64-72` |
| 11 | 「はじめに」は右カラムが `EndScreenContent`（空表示）になり編集できない | `recruitment-flow/recruitment-flow-content.tsx:42` |
| 12 | 募集の複製は `isActive:false` 固定で `job_route_urls` をコピーする（複製経路は安全） | `.../jobs/[jobCode]/duplicate/route.ts:65,102-108` |
| 13 | 募集作成フォームは作成と同時に公開（`isActive=true`）できる | `features/job-form/job-form.tsx:497,526` |

## 応募者側（ilink-frontend）の実挙動 — 設計の制約条件

company-web の設定ミスがそのまま応募者事故になる。要件はこの挙動に合わせる必要がある。

| company-web 側の状態 | 応募者側の結果 | 根拠（ilink-frontend） |
|---|---|---|
| `job_route_urls` **0 件** | 導線制御 OFF。`interviewSetupUrl` があればそこへ、無ければ `/interview-setup/enter-name` から **従来の直接面接導線で受験できてしまう**（404 にはならない） | `route-urls-extension.ts:159-161` / `middleware/interview-setup-redirect.ts:69-95` / `use-entry-controller.hook.ts:142-144` |
| **末尾に着地画面（終わりに）が無い** | 最終ステップ完了 → `/controller/next` が次を引けず、**直前ステップの入口 URL へ replace で押し戻される**（「面接を終えたのに氏名入力へ戻る」ループ）。URL 未解決時のみ `/not-found` | `use-next-controller.hook.ts:66-86`（テストで意図固定: `use-next-controller.hook.test.tsx:221-263`） |
| `{seminar_access_uid}` 未解決の行が 1 件でもある | 募集全体が `routeControlEnabled:false` になり legacy 導線へサイレント縮退（#2031 / #2035 と同じ） | `route-urls-extension.ts:96-105,154` |

補足（要件の言い回しに効く事実）:

- 応募者側は **`flowStepType='ending'` を routing で特別扱いしていない**。終端判定はすべて **位置ベース（配列末尾 / order 最大）**。
  → 公開チェックの条件は「ending 種別のステップが存在すること」ではなく **「末尾のステップが着地画面であること」** が正しい。
- 進行は **order 昇順の配列 index ±1**。`flowStep` は表示専用（ステッパーの n/m）。
- 途中再開は sessionStorage（`route_control_state`）のみ。タブが変われば `routes[0]` から作り直す。
  → 公開中の募集のフローを編集すると、受験途中の応募者は次のタブ起動で先頭からになる（既存の性質。今回の変更で悪化はしない）。
- `jobRoutePatternType`（レガシー列）が入っている募集は 0 件でも master 経由で導線が動く。company-web はこの列を読み書きしていないため v2 募集では通常 null。**dev / 本番に値が入った募集が無いかは要確認**。

## 根本課題と方針

**根本課題**: 「テンプレートの入口が『ステップ 0 件』という*状態*に隠れている」こと。
初期フロー投入と「終わりに」削除禁止は、その状態に到達させない 2 つの蓋。

方針は「蓋を外す（R1・R2）」＋「外して露出するリスクを公開時に止める（R3）」＋「初期フローが担っていた役割を移す（R4・R5）」の 4 点セット。
**R1 を単独で入れると「0 件のまま公開＝旧導線で受験できてしまう」穴が開く**ため、R1 と R3 は同時リリースが必須。

## 要件

### R1. 募集作成時の初期フロー投入を廃止する（D3）

- v2 企業 × `enableAgenda=true` の新規募集でも `job_route_urls` を作らない（`createInitialJobRouteUrls` の呼び出しを削除）。
- 採用フロー画面を開くと「アジェンダの作成」モーダルが自動表示され、テンプレートが正規の入口になる。
- 受け入れ条件
  - [x] 新規募集の採用フロー画面初回表示でモーダルが出る（`recruitment-flow.tsx:204` の `steps.length === 0` 条件に、初期フロー廃止で到達するようになった）
  - [x] モーダルを閉じても空状態から「ステップを追加」で組める（現行どおり）
  - [ ] ライトプラン企業ではアルバイト 3 種が、標準プランでは AI面接/録画選考が出る（**E2E 未実行のため未検証**）
  - [x] `enableAgenda=false` で作る現行の裏技（e2e）は不要になり、e2e は `enableAgenda=true` で書き換える（`src/e2e` の `enableAgenda: false` は 0 件）

### R2. 「終わりに」ステップを削除可能にする（D2 / #2422 の要求を更新する）

- 3 点メニューに「削除」を出し、`deleteStep` のガードを外す。
- 削除は**警告付き**にする。応募者影響が重いため無警告では出さない。
  - 削除確認モーダルに「受験完了画面の本文・着地先の設定が失われる」「公開中の募集では応募者が最終ステップ完了後に前のステップへ戻される」を明示する。
  - 「終わりに」が無い状態の採用フロー画面には**恒常的な警告**（バナー等）を出し、追加導線を置く（追加メニューには既に存在し、必ず末尾に入る＝ #2397 の制御は維持）。
- 受け入れ条件
  - [x] 「終わりに」を削除でき、再追加できる（末尾固定・重複不可は維持）。**ただし #2489 で公開中の募集は削除不可**
  - [x] 削除すると本文・着地先はリセットされる（行に束縛されているため。仕様として明記）
  - [x] 「終わりに」の無いフローでは画面に警告が出る（`recruitment-flow.tsx:207,539-542`。0 件のときはモーダルが出るので警告は重ねない）
  - [x] サーバー側の DELETE は現状ガードが無いため実装変更なし（クライアントのガードを外すだけ）。**公開中ガードもサーバーには無い**ので API 直叩きでは今も削除できる

### R3. 公開時の最終チェック（D4・D5 / R1 とセット）

**「公開」= `Job.isActive` を true にする操作**（募集編集の公開ラジオ）。**募集作成は非公開固定にするため、作成時に公開は選べない**（C1）。

- 対象: v2 企業 × `enableAgenda=true` の募集のみ。v1・アジェンダ無効の募集は対象外。
- 判定項目（すべて満たさないと公開不可）
  1. **ステップが 1 件以上ある** — 0 件公開は旧導線で受験できてしまうため
  2. **末尾のステップが着地画面（終わりに）である** — 欠けると押し戻しループ
  3. ~~`{seminar_access_uid}` を含む行がすべて解決できる~~ → **今回はスコープ外**（#2035 は方針見直しで close 済み。同じ「公開前チェック」基盤に後から載せられるよう、判定関数は項目を足せる形にしておく）
- 実装レイヤー
  - サーバー: `PUT /api/companies/{companyCode}/jobs/{jobCode}` で `isActive=true` のとき検証し、**400** で弾く（401 は使わない。セッション切れ専用のため画面がリロードされる）。`POST /api/companies/{companyCode}/jobs` は `isActive=true` を一律 400 で弾く（作成時は必ず 0 件のため）。
  - クライアント: 募集**編集**フォームの保存前チェック＋エラー表示。文言に採用フロー画面への導線を含める。募集**作成**フォームは公開ラジオを非活性＋注記にする。
  - 複製（`POST /jobs/{jobCode}/duplicate`）は常に `isActive:false` で作るため対象外。
- 公開中に不整合になった場合（「終わりに」を消す・セミナーが非公開/期間切れになる）
  - **強制的に非公開にはしない**（受験途中の応募者を巻き込むため）。採用フロー画面と募集編集画面に警告を出すに留める。
  - 一度非公開にすると、直すまで再公開できない（=上のチェックが効く）。
- 判定ロジックの置き場所
  - 1・2 は `job_route_urls` を読むサーバー関数 1 本に集約し、API とクライアント（採用フロー画面の警告）で共用する。
  - 対象募集の判定は C2 のとおり `agendaVersion === 'v2' && enableAgenda === true`。
  - 「終わりに」の判定は C3 の取りこぼし対策を入れる（末尾ステップが `isEndingFlowStep` を満たす **or** 代表行の `url` が `/interview-results/` 始まり）。
  - 将来 #2035 を載せる場合、条件は応募者側 `getPublishedSeminarInfoByJobId` と同一にする必要がある（`calcOpenStatus(...) === OPEN` と境界含め等価であることは検証済み。再実装しない）。
- 受け入れ条件
  - [x] ステップ 0 件の募集を公開しようとすると保存できず、理由と導線が出る（`validateJobPublishable`）
  - [x] 「終わりに」の無いフローの募集を公開しようとすると保存できない
  - [~] 公開中の募集から「終わりに」を消しても保存はでき、警告が出る（自動で非公開にはならない）→ **#2489 で方針変更**。公開中は画面から削除できなくなった（サーバーは素通し）
  - [x] サーバー直叩きでも 400 で弾かれる（`POST /jobs` は `body.isActive === true` を一律 400・`jobs/route.ts:292`）

### R4. 「はじめに」をステップ種別として正式化する（D1）

現状の「はじめに」は初期フロー専用の `flowStepType=null` 行で、追加メニューにもテンプレートにも無い。D3 で初期フローを止めると作る手段が消えるため、種別 `introduction` として正式化する。

応募者側の仕様（確認済み）:

- `/introduction` は**固定 URL・募集ごとの設定を持たない**。企業名・募集名・フローの表示ステップ一覧から画面を組み立てる（`ilink-frontend/src/app/(entry)/introduction/page.tsx`）。
  → company-web 側に**設定 UI は不要**。右カラムは説明のみの読み取り専用で良い（config 行も作らない）。
- 「採用フローの先頭に一度だけ出る導入画面」として作られている。

実装内容:

- `STANDARD_FLOW_STEP_TYPE.INTRODUCTION = 'introduction'` を追加し、以下に登録する（`types/recruitment-flow/base.ts`）
  - タグ表示名「はじめに」／タグ色／`NEW_STEP_TITLE`（既存初期フローと同じ「はじめに」）
  - `STANDARD_FLOW_STEP_URL_TEMPLATES.introduction = ['/introduction']`
  - `STANDARD_CAN_CONFIGURE_REEDIT_BY_TYPE.introduction = false`（回答を持たない）
  - `STANDARD_SINGLE_INSTANCE_FLOW_STEP_TYPES` に追加（**推奨**。URL が固定のため 2 つ置いても同じ画面になる）
  - `ADDABLE_FLOW_STEP_TYPES` に追加
- サーバー側の `flowStepType` バリデーションは `FLOW_STEP_TYPES` 経由で自動的に通る（`libs/job-route-urls.server.ts:32,139`）
- 右カラム: `recruitment-flow-content.tsx` に `case INTRODUCTION` を足す（設定なしの説明表示）。現状 `type === null` は `EndScreenContent`（空表示）に落ちている
- config は作らない（`CONFIG_BACKED_FLOW_STEP_TYPES` / `ENTRY_MOVIE_CONFIG_FLOW_STEP_TYPES` に追加しない）

決めること:

- **先頭固定にするか**（応募者側は位置ベースで進むため、途中に置いても動くが意味が壊れる）。#2422 は「マイページを常に先頭」「はじめにとマイページは排他」も要求しており、**先頭固定・排他制御は #2422 側でまとめて扱う**のが整合的
- **テンプレートの `steps` に含めるか** → 推奨は含めない（テンプレートは AI面接 / 録画選考の本体構成に集中させ、はじめには任意追加）
- 既存募集に残る `flowStepType=null` の「はじめに」行は**触らない**（表示は現状どおり空表示のまま）

### R5. テンプレート導線を「0 件」依存から外す（今回スコープ外）

R1 は新規募集にしか効かない。既存募集は全ステップを削除しない限りテンプレートに到達できないが、**D2（「終わりに」の削除可）によって未公開の既存募集は 0 件にできる**ため、今回は R5 を入れなくても救済経路が成立する。以下は将来の改善案として残す。

- 案 A（最小）: 現状維持（0 件のときだけ自動表示）。既存募集は手で組み直す。
- 案 B（推奨）: 採用フロー画面に「テンプレートから作成」を常設し、既存ステップがある場合は**全置換の確認**を挟む。テンプレート適用は募集設定（面接シーン等）も上書きするため、その旨も確認文言に含める。

## 論点（決着済み / 残り）

| # | 論点 | 決着 |
|---|---|---|
| 1 | #2422「終わりには削除できない仕様（固定化）」との衝突 | **D2 で削除可にする**。#2422 の当該記述を更新し、代わりに公開時チェック（D5）で担保する旨をコメントする。**#2422 は 2026-09-13 時点で OPEN のまま**で、このコメントは未投稿 |
| 2 | 募集作成と同時に公開できる現行仕様 | **作成時は非公開固定**（2026-09-11 決定）。募集期間の作成時設定も不可になる |
| 3 | 「終わりに」欠落は公開ブロックか警告か | **D5 でブロック**。加えて画面上の警告も出す |
| 4 | #2035（セミナー未解決）を同じ枠組みに載せるか | **今回スコープ外**。判定関数は項目を足せる形にしておく |
| 5 | 既存募集の初期フロー行の扱い | **触らない**。公開中は対象外、未公開は D2 で救済 |
| 6 | `jobRoutePatternType` が入った v2 募集の有無 | 要調査（入っていると 0 件でも master 経由で導線が動く。company-web はこの列を読み書きしていない） |
| 7 | 募集ステータスの 3 値化（未設定/公開/非公開）と衝突しないか | **当面は影響なし**（2026-09-13 実測）。`origin/release/20260929` の `prisma/schema.prisma:76` は `isActive Boolean @default(true)` のままで nullable 化されていない。「公開＝`isActive=true` への遷移」という D4/D5 の前提は生きている。workspace からの nullable 化依頼が動くときに再確認する |
| 8 | 「はじめに」の先頭固定・マイページとの排他 | **マイページの先頭固定だけ #2497 で入った**（`isMyPageFlowStep`。`isEndingFlowStep` と同じ構造）。**「はじめに」の先頭固定と両者の排他は未実装**で、#2422 側に残っている |

## Issue / PR（2026-09-13 時点）

Issue 3 本・PR 6 本。**すべて `release/20260915` 基点**で、同一リリースで本番へ同時反映する前提。
PR を分けたことで生じる中間状態（0 件のまま公開できる／「終わりに」を消したまま公開できる）は
release ブランチ上にしか存在せず、本番には露出しない。

| Issue | PR | 内容 | 状態 |
|---|---|---|---|
| #2481 | [#2485](https://github.com/jsontyper/ilink/pull/2485) | 「はじめに」をステップ種別 `introduction` として追加できるようにする | マージ済み（2026-09-10） |
| #2482 | [#2484](https://github.com/jsontyper/ilink/pull/2484) | 募集作成時の初期フロー投入を廃止する | マージ済み（2026-09-10） |
| #2482 | [#2487](https://github.com/jsontyper/ilink/pull/2487) | 公開時チェック（0 件 / 末尾が着地画面でない）＋ 募集作成は非公開固定 | マージ済み（2026-09-10） |
| #2483 | [#2486](https://github.com/jsontyper/ilink/pull/2486) | 「終わりに」を削除可能にする＋削除時の警告・フロー画面の警告 | マージ済み（2026-09-10） |
| — | [#2488](https://github.com/jsontyper/ilink/pull/2488) | 着地画面が無いフローの警告の配置・文面調整 | マージ済み（2026-09-10） |
| — | [#2489](https://github.com/jsontyper/ilink/pull/2489) | 公開中は「終わりに」を削除できないようにする | マージ済み（2026-09-10） |

到達状況（`git branch -r --contains <merge commit>` で実測）:
**6 PR とも `release/20260915` と `release/20260929` にのみ存在。`main` にも `live_production_entry_interview` にも入っていない。**

Issue #2481 / #2482 / #2483 は PR の base が `release/20260915`（既定ブランチではない）のため
`Closes #...` が自動発火せず OPEN のまま残っていたが、**2026-09-13 に実装内容と「`main` 未反映」を明記して手動 close 済み**。

`release/20260915` の先頭 `208632c2` で統合状態を実測（2026-09-11）:
**tsc 10 件 / vitest 6 files・24 tests failed（147 files・2156 tests 中）**。失敗はいずれも本件と無関係な既存分
（company-report / interview-logs / pdf-download / ai-interview-content / csv-export / use-navigation-with-query）。
4 機能の共存も確認済み（`introduction` 種別と `ENDING_STEP_URL_PREFIX` の同居、`jobs/route.ts` から初期フロー投入が消えて公開バリデーションが入っている、`validateJobPublishable`、「終わりに」の削除可と警告表示）。

### 追補（2026-09-11・マージ後の調整）の中身

| PR | 内容 |
|---|---|
| [#2488](https://github.com/jsontyper/ilink/pull/2488) | 着地画面が無いフローの警告を「ステップを追加」の下へ移動・背景色なしのテキスト化・「「終わりに」を追加」ボタン削除・文面を「「終わりに」がないと、この募集は公開できません。「終わりに」を追加してください。」へ |
| [#2489](https://github.com/jsontyper/ilink/pull/2489) | 削除確認モーダルの注意文 2 行を削除。**公開中は「終わりに」を削除できない**（「公開中の募集では、削除できません」＋削除ボタン非活性）。`libs/jobs.server.ts` に `isJobPublished` を追加し `isPublished` を画面へ渡す |

両方マージ後の `release/20260915`（`32711281`）で実測: **tsc 10 件 / eslint クリーン / vitest 6 files・24 tests failed（既存分のみ）**。

**#2489 の意図的なスコープ外**（未対応・要判断）:
- 削除制限は「終わりに」だけ。公開中に他種別を消せる状態は変えていない
- サーバー（`DELETE .../job-route-urls/{id}`）に公開中ガードは無い。API 直叩きでは削除できる

### 既知のコンフリクト（すべて両取りで解消可）

| ファイル | PR |
|---|---|
| `types/recruitment-flow/base.ts` | #2485（種別追加）× #2487（`ENDING_STEP_URL_PREFIX` 追加） |
| `types/recruitment-flow/index.ts` | #2486（`hasEndingFlowStep` 追加）× #2487（同ファイルの export 追加） |
| `types/recruitment-flow/index.test.ts` | #2485 × #2486（どちらもケース追記） |
| `jobs/route.ts` / `jobs/__tests__/route.test.ts` | #2484（初期フロー投入の削除）× #2487（`isActive` 検証の追加） |

**推奨マージ順: #2485 → #2484 → #2487 → #2486。**

### 残課題（2026-09-13 にすべて対応）

| 課題 | 状況 |
|---|---|
| `happy-dom` が依存に無い | **解消**（#2522・2026-09-12）。`services/company-web/package.json:81` に `"happy-dom": "^20.14.0"`、ルート `pnpm-lock.yaml` にも解決済みで入っている。`// @vitest-environment happy-dom` を使うテストは現在 36 ファイル |
| `job-lifecycle.spec.ts` が初期フロー 3 ステップを仕様として固定 | **解消**（PR #2561）。J-1 を「0 件 + モーダル自動表示」、J-2 を「テンプレート適用後の構成」に分離した |
| `recruitment-flow.spec.ts` の `ADDABLE_STEP_TYPES` が 5 件 | **解消**（PR #2561）。8 件へ更新し、`openDefaultJob` もテンプレート適用に変更した |
| `duplicateJob()` が存在しない `options` を参照 | **解消**（PR #2561） |
| （新たに判明）`agenda-depth.spec.ts` / `question-count.spec.ts` が `selectStep('AI面接')` に依存 | **解消**（PR #2561）。0 件フローでは成立しないため、AI面接ステップを 1 件だけ作る共通ヘルパー `createJobWithAiInterviewStep()` を経由させた |

`src/e2e` が `enableAgenda: false` を使う箇所は 0 件になっている（#2484 の範囲は反映済み）。

**根本原因の再発防止も PR #2561 に入れた。** 本体の `tsconfig.json` は `src/e2e/**` を exclude しており
Next のビルドにも乗らないため、E2E の型エラーは誰にも検出されていなかった
（`duplicateJob()` の未定義参照がまさにそれ）。`tsconfig.e2e.json` と `type-check:e2e` を足し、
Type Check ワークフローから実行するようにした。ゲート化の前提として既存の型エラー 5 件も解消している。

⚠️ **E2E 自体はまだ流せていない。** エージェント環境では `next/font/google` が `fonts.gstatic.com` へ
到達できず company-web の全ページが 500 になるため、Playwright を実行できない。
PR #2561 の期待値は実行結果ではなく `RECRUITMENT_FLOW_TEMPLATES` / `ADDABLE_FLOW_STEP_TYPES` /
`NEW_STEP_TITLE` の定義から導いている。**マージ前にローカルで一度流す必要がある。**

## 開発環境の注意（今回判明・恒久）

- **Node は v24.19.0**（`engines.node` が `>=24.19.0 <25` かつ `engineStrict: true`）。v22 では `pnpm run format` が `ERR_PNPM_UNSUPPORTED_ENGINE` で落ちる。
- **worktree で `git commit` すると本体の `node_modules` が壊れる**。lefthook の pre-commit が `pnpm run format` / `pnpm run lint` を呼び、pnpm の依存検証が worktree ルートで `pnpm install` を発火し、`services/company-web/node_modules` の symlink をたどって本体の top-level リンク 53 本を worktree のストアへ張り替えるため。
  **回避: `npm_config_verify_deps_before_run=false` を付けて commit / quality-gate を実行する。**
- **Prisma Client が未生成だと tsc のエラー件数が桁違いに水増しされる**。実測で **221 件 → 13 件**。ベースラインを語る前に生成状態を確認する。
- 修復後のベースライン（`fix/2455_ai_interview_option_list_design` = release/20260915 マージ済みで実測）: **tsc 13 件 / vitest 6 files・24 tests failed（145 files・2110 tests 中）**。失敗はいずれも company-report / interview-logs / pdf-download / ai-interview-content の既存分で、本件とは無関係。
- ⚠️ **上の tsc ベースラインは 2026-09-12 に無効化された。** #2538 で `.github/workflows/type-check.yaml` が追加され、
  型チェックが PR の CI ゲートになった（同 PR で既存の型エラー 9 件も解消済み）。
  型エラーは「既知の残件」ではなく**落とすべきもの**になっているので、以後は 0 件を前提にする。
  スクリプトは `type-check`（= `next typegen && tsc --noEmit`）。`next typegen` を省くと gitignore された型が無くて `TS2307` になる。

## 影響範囲

### コード

- `services/company-web/src/app/api/companies/[companyCode]/jobs/route.ts` — 初期フロー投入の削除、作成時の公開チェック
- `services/company-web/src/libs/job-route-urls.server.ts` — `buildInitialRouteUrlRows` / `createInitialJobRouteUrls` の削除
- `services/company-web/src/app/api/companies/[companyCode]/jobs/[jobCode]/route.ts` — `isActive=true` の公開チェック
- `services/company-web/src/libs/recruitment-flow.server.ts`（or 新規 `libs/`）— 公開可否判定の共通関数
- `services/company-web/src/components/features/job-form/job-form.tsx` — 公開ラジオの事前チェック・エラー表示
- `services/company-web/src/components/contents/recruitment-flow/recruitment-flow.tsx` — 「終わりに」の `canDelete`、警告バナー、（R5 なら）テンプレート常設導線
- `services/company-web/src/components/contents/recruitment-flow/hooks/use-recruitment-flow-step.hook.ts` — `DELETE_ENDING_ERROR_MESSAGE` ガードの撤去

### テスト

- ユニット: `jobs/__tests__/route.test.ts`（初期フロー投入の検証がまるごと不要になる）、`libs/__tests__/job-route-urls.server.test.ts`、`use-recruitment-flow-step.hook.test.ts`
- E2E: `enableAgenda=false` 前提の `template-apply.spec.ts` / `recruitment-flow.spec.ts` / `job-lifecycle.flow.ts`、初期フロー 3 ステップ前提の各 spec

## 片付けの記録（2026-09-13）

| やったこと | 結果 |
|---|---|
| E2E を実態へ追随させる | **PR #2561**（base=`release/20260915`）。spec 4 本 + Page Object 2 本 + 共通フロー 1 本。`src/e2e` の型チェックも追加 |
| Issue #2481 / #2482 / #2483 を閉じる | 実装内容と「`main` 未反映」を明記して close |
| #2422 へのコメント | 「終わりに」固定化の要求を D2 + #2489（公開中は削除不可）+ D5（公開時チェック）の形へ更新した旨と、残る要求（「はじめに」の先頭固定・マイページとの排他）を明記 |

## 次にやること

1. **PR #2561 をローカルで一度流す**（エージェント環境では Playwright を実行できないため未検証）。
2. 論点 6（`jobRoutePatternType` が入った v2 募集が dev / 本番にいないか）の調査。
3. R5（テンプレート導線の常設化）を入れるかの判断。未公開の既存募集は D2 で救済できるので急がない。
4. #2422 に残した「はじめに」の先頭固定・マイページとの排他。

## 参照

- 表示条件: `services/company-web/src/components/contents/recruitment-flow/recruitment-flow.tsx:204`（旧 199）
- 初期フロー: 廃止済み（`services/company-web/src/libs/job-route-urls.server.ts` から `createInitialJobRouteUrls` / `buildInitialRouteUrlRows` を削除）
- 公開可否判定: `services/company-web/src/libs/recruitment-flow.server.ts`（`validateJobPublishable`）/ `services/company-web/src/libs/jobs.server.ts`（`isJobPublished`）
- 削除ガード: 撤去済み（公開中のみ `recruitment-flow.tsx:211` の `isDeleteBlocked` で止める）
- 応募者側の終端フォールバック: `ilink-frontend/src/components/contents/controller/next/hooks/use-next-controller.hook.ts:66-86`
- 応募者側の legacy フォールバック: `ilink-frontend/src/components/contents/controller/entry/hooks/use-entry-controller.hook.ts:116-144`
- Issue: #2422（終わりに固定化・初めに追加・マイページ排他）/ #2035・#2037（公開ブロックの前例・close）/ #2031（応募者側の縮退）/ #1648（親）
