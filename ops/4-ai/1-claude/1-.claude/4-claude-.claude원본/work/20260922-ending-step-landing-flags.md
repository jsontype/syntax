# 「終わりに」着地画面のフラグ化 実装作業記録

作成日: 2026-09-22
最終更新: 2026-09-22
ステータス: 計画中（R1 / R2 まで決定済み）

## 概要

採用フロー（アジェンダ v2）の「終わりに」ステップから**着地画面のパス選択をなくす**。
着地先は `/interview-results/thank-you` の固定値 1 本にし、応募者に何をさせるかは
**提出させるか** / **レポートを見せるか** の 2 フラグだけで決める。

- 画面イメージ（管理画面 5 状態・着地画面 4 パターン・現行 5 画面）:
  `.claude/work/20260922-ending-step-landing-screens.html`（artifact: https://claude.ai/artifact/Aq5ZxmHYc63Hky26DoGwn8 ）
- 発端は 2026-09-10 の設計相談（「着地画面を path ではなくユーザーにわかりやすい形に整理したい」）。
  当時の調査結果はこのファイルの「前提」に統合した。
- 関連 issue: 未起票（Phase 0 で起票する）

## 決定事項

| 論点 | 決定 | 実装上の帰結 |
|---|---|---|
| 提出の軸 | **2 値**（させる / させない） | 旧 `history` の「表示するが操作させない」は残さない |
| レポート | **ライトプランはトグルを出さない**（非活性ではなく非表示）。通常プランは「応募者にレポートを見せる」 | 判定は `COMPANY_FEATURE_FLAGS_BY_PLAN[plan].feedbackReport` の 1 箇所 |
| 着地パス | `/interview-results/thank-you` 固定。Select 廃止 | `{sessionId}` を要求しないので AI面接の有無・PC/SP を問わない |
| フラグの置き場所 | **Job（job settings）が正本**。ただし **config 行に値があればそちらを優先**し、無ければ Job、それも無ければ url から読み替え | 2 層のフォールバック。**両方 nullable が必須**（下記） |
| 旧導線 | 募集設定の `interviewEndUrl` と旧 4 画面は**当面そのまま** | AI面接単体で受ける経路は変更しない |
| 既存募集 | **移行 SQL は流さない。新規募集だけ新方式** | フラグ未設定の募集は url を読み替えて現状維持 |
| AI面接なしフロー | 2 つとも UI に出さず、サーバーでも false を強制 | どちらのフラグも面接レポートの存在が前提 |
| 旧募集の管理画面 | **Select を残す**。さらに Select は **feature guard（[CS用]）として常設** | 旧募集では Select が主 UI。新方式の募集では `access_code` 付きのときだけ出す |
| 提出の操作 | **選択＋一括提出を新方式にも持ち込む** | 行ごとの提出ボタンではなく、ラジオで 1 件選んで下のボタンで提出。`FeedbackReportList` を再利用できる |

### nullable が必須な理由（重要）

`job_entry_movie_configs` の既存 Boolean 列（`require_play_intro` 等）は `@default(false)` の NOT NULL だが、
今回の 2 列は **`false`（明示的に出さない）と `null`（未設定＝下の層に委ねる）を区別する必要がある**。
NOT NULL default false にすると、

- 既存募集がすべて「提出なし・レポートなし」と解釈され、**移行していないのに応募者の画面が変わる**
- config → Job の優先順が成立しない（config が常に値を持つことになり Job が死ぬ）

ため、`Boolean?` で追加し、スキーマにこの理由をコメントで残す。

### 着手前に確認する

1. **履歴リストの取得元**: いまの `thank-you` は `useGetInterviewSessions` でレポート生成済みだけを出す。
   再利用したい `FeedbackReportList`（`ilink-frontend/src/components/features/feedback-report-list/`）は内側に
   `useGetFeedbackHistory` を持つ。コンポーネントごと使うと取得経路が変わるので、履歴の件数・並びが変わらないか実データで確認する。
2. **旧募集の個別移行の窓口**: Job のフラグに値が入った時点でその募集は新方式になる。[CS用] ゲート内に
   Job フラグの UI を置けば 1 募集ずつ移行できる。置かないなら旧募集は作り直すまで旧方式のまま。

## 前提（release/20260929 で確認した実装）

### company-web

| 事実 | 参照 |
|---|---|
| 着地画面の選択肢は `label` に URL をそのまま入れている（日本語ラベルは存在しない） | `src/types/recruitment-flow/base.ts:120-140` |
| 既定値の定数は既に `/interview-results/thank-you` | 同 `base.ts:124`（`ENDING_STEP_DEFAULT_LANDING_URL`） |
| 選択肢 5 つは「募集設定の `interviewEndUrl` 4 つ ＋ thank-you」を並べただけ | 同 `base.ts:129` |
| 画面は Select（着地画面）＋ RichTextField（本文）。画面全体の保存ボタンは無く変更ごとに即保存 | `src/components/features/agenda/recruitment-flow-contents/ending-step-content/ending-step-content.tsx:96-150` |
| 保存は **config（本文）→ job-route-urls（着地画面）の 2 本・非アトミック**。config 保存 API は**全置換契約** | `.../hooks/use-ending-step-content.hook.ts:17-35,60-75` |
| レポート提供可否のプラン判定 | `src/types/company-feature-plan.ts`（`COMPANY_FEATURE_FLAGS_BY_PLAN[plan].feedbackReport`）/ `src/utils/interview-end-url.ts:60-70` |
| 旧導線側のレポート導線定義（**history が実装と逆**） | `src/utils/interview-end-url.ts:17-21` |
| config テーブル（`ending_message` と同型の Boolean 列が既に並ぶ） | `prisma/schema.prisma:1313-1353` |
| **このリポジトリでは migration を書かない。Prisma schema は ilink-frontend が正** | `.claude/skills/schema-sync/SKILL.md` |
| feature guard の作法（`access_code` で [CS用] 項目を出す） | `src/hooks/use-feature-accessible.hook.ts` / `src/components/features/job-form/job-form.tsx:801,950`（**募集フォームには既に `[CS用]着地画面のURL` がゲート配下にある**） |

### ilink-frontend

| 事実 | 参照 |
|---|---|
| `thank-you` は本文・フロー位置をサーバーで解決してクライアントへ渡す | `src/components/contents/interview-results/thank-you/thank-you-content.tsx` |
| 本文は生きたステップ行に束縛された config を優先して読む（2 段） | `src/libs/job-entry-movie-config.server.ts`（`getEndingStepBodyText`） |
| 画面は 本文 → 面接履歴（行ごとに提出ボタン）→ やり直し導線。履歴はレポート生成済みのみ・履歴が 0 件ならやり直し導線も出ない | `.../thank-you-client.tsx:140-180` / `.../components/interview-history-section/interview-history-section.tsx` |
| 旧 4 画面のレポート導線は `showReportLink` 既定 `true`。`history` はこれで出てしまう | `src/components/shared/history-row/history-row.tsx:49,225-245` |
| 選択＋一括提出の実体。`HistoryRow` を radio / tag / reportLink の props で出し分ける | `src/components/features/feedback-report-list/feedback-report-list.tsx`（取得は `useGetFeedbackHistory`） |
| **AI面接は全画面が Route Plan に `sessionId` を渡すようになった**（2026-09-10 時点の「AP スマホだけ」は解消済み） | `src/components/contents/interview-screen/hooks/use-interview-completion-redirect.hook.ts:52` |
| 残る穴は AI面接が無いフロー。解決できないと「遷移先URLの解決に失敗しました」で停止（404 でもない） | `src/components/contents/controller/next/hooks/use-next-controller.hook.ts:97` |

## データモデル

```
job（job settings）           requires_submission: Boolean?   shows_feedback_report: Boolean?   ← 募集単位の正本／既定
job_entry_movie_configs      requires_submission: Boolean?   shows_feedback_report: Boolean?   ← ステップ行単位の上書き
job_route_urls.url           '/interview-results/thank-you' 固定
```

**解決順（応募者側）**

1. 生きた「終わりに」行に束縛された config のフラグ（non-null なら採用）
2. Job のフラグ（non-null なら採用）
3. どちらも null → `job_route_urls.url` のパスから読み替え（旧募集の互換。挙動はいまと同じ）

いずれの層でも、**プランゲート**（`feedbackReport` が false なら `shows_feedback_report` を false に落とす）と
**AI面接ゲート**（フローに AI面接ステップが無ければ両方 false）を最後に通す。

**書き込み**

- 採用フロー画面のトグル → **config 行**（本文と同じ API・同じ行なので 1 往復で保存できる）
- Job のフラグ → 募集作成時に既定値を入れる（[CS用] ゲートに UI を置くなら、そこからも）
- パスの Select → **feature guard（[CS用]）配下に残す**。旧募集では主 UI、新方式の募集では `access_code` 付きのときだけ出す

**新方式かどうかの判定**は「Job のフラグが non-null か」。旧募集は null のままなので Select を出す。
[CS用] で Job にフラグを入れれば、その募集だけ新方式へ移る。

**url からの読み替え表（③ で使う）**

| url | requires_submission | shows_feedback_report |
|---|---|---|
| `/interview-results/thank-you` | true | false |
| `/interview-results/complete/{sessionId}` | false | false |
| `/interview-results/history/{sessionId}` | false | true |
| `/interview-results/report/{sessionId}` | true | true |
| `/interview-results/submission/{sessionId}` | true | false |

## TODO管理

### Phase 0: 起票と裏取り
- [ ] issue を起票（管理画面 / 応募者側 / スキーマ で 3 本、または親 1 + 子 3）
- [ ] 着手前に `gh pr list --search "<番号> in:body"` で既存 PR が無いか確認
- [ ] dev / 本番の `job_route_urls`（flowStepType=ending・deleted=false）を url 別に集計し、企業の featurePlan を突き合わせる
  - [ ] `history` / `submission` に利用実績があるか
  - [ ] ライトプラン企業にレポート導線付きの値（`history` / `report`）が残っていないか
  - [ ] AI面接ステップを含まないフローに `{sessionId}` 付きの値が残っていないか
- [ ] 「着手前に確認する」1〜2 を確定させる

### Phase 1: スキーマ（ilink-frontend が正）
- [ ] ilink-frontend 側で `Job` / `JobEntryMovieConfig` に `requires_submission` / `shows_feedback_report`（`Boolean?`）を追加し migration を作る
- [ ] nullable の理由をスキーマコメントに書く（false と未設定の区別が優先順の前提）
- [ ] company-web に schema を同期（`.claude/skills/schema-sync`）し `prisma generate`
- [ ] ローカル DB を `migrate deploy` で追随させる

### Phase 2: company-web 管理画面
- [ ] `ENDING_STEP_LANDING_URL_DEFINITIONS` / `..._OPTIONS` / `isValidEndingStepLandingUrl` を撤去（url は固定値のみ許可）
- [ ] `ending-step-content.tsx` の Select を Toggle 2 つに置き換え
  - [ ] 「応募者に面接内容を提出してもらう」
  - [ ] 「応募者にフィードバックレポートを見せる」（プランが false なら**要素自体を描画しない**）
  - [ ] フローに AI面接ステップが無ければ 2 つとも描画せず、理由を注記で出す
- [ ] `use-ending-step-content.hook.ts` の保存を本文＋フラグの 1 回にまとめる（config 全置換契約なので `DEFAULT_CONFIG_FIELDS` に 2 列を追加）
  - [ ] `configId` は `queryClient.getQueryData` から読む現行の作法を維持（409 回避）
- [ ] **旧募集（Job のフラグが null）では Select を出す**（トグルは出さない。触っても移行しない）
- [ ] **Select を feature guard 配下に常設**（`useFeatureAccessible()` が true のときだけ描画。見出しは `[CS用]着地画面のURL` に揃える）
  - [ ] ゲート内の Select は新方式の募集でも選択肢 5 つを保持する（旧募集の修理用）
  - [ ] ゲート外（通常の企業担当者）にはトグルだけを見せる
- [ ] e2e のページオブジェクトを追随（`src/e2e/pages/recruitment-flow/ending-step-content.page.ts:60-90` が Select と `li[data-id]` に依存。**Select は残るが出現条件が `access_code` 付きに変わる**）

### Phase 3: company-web API・新規募集
- [ ] `job-entry-movie-configs` の POST / PUT で 2 列を受理（zod スキーマ・型・テストの「全種別を網羅する」テストを更新）
- [ ] 「終わりに」行の作成時に url を固定値で入れる（テンプレ適用・ステップ追加の両方）
- [ ] 募集作成時に Job のフラグへ既定値を入れる（`requires_submission=true` / `shows_feedback_report=false`）
  - [ ] `PUT /api/companies/{companyCode}/jobs/{jobCode}` が部分更新を許すか確認（募集フォームは初期値と同値のキーを送らない実装）
- [ ] サーバー側でもプランゲート・AI面接ゲートを強制（管理画面の非表示だけに頼らない）
- [ ] 募集複製（`POST /jobs/{jobCode}/duplicate`）でフラグを引き継ぐ／落とすかを決めて実装

### Phase 4: ilink-frontend 応募者側
- [ ] 解決順（config → Job → url 読み替え）を 1 関数に実装し、`thank-you-content.tsx` から呼ぶ
  - [ ] 本文（`getEndingStepBodyText`）と同じ 1 回の取得で済ませる
- [ ] `thank-you-client.tsx` をフラグでセクション出し入れ（**提出は選択＋一括提出**）
  - [ ] `requires_submission=true` → 履歴の各行にラジオを出し、下に「選択した面接レポートを提出する」＋確認モーダル＋自動送信の注記
  - [ ] `requires_submission=false` → ラジオと提出ボタンを出さない（履歴だけ。レポートも false なら履歴ごと出さない＝P1）
  - [ ] `shows_feedback_report=true` → 行にレポート導線を出す（`history-row` の既定 true に頼らず**明示的に渡す**）
  - [ ] `FeedbackReportList` を再利用するか、いまの取得のままラジオ＋提出ボタンを足すかを確認 1 の結果で決める
- [ ] 履歴が 0 件のときの表示（現行はやり直し導線も出ない）を 4 パターンで確認
- [ ] 旧 4 画面（`result-*`）は触らない（旧導線として残す決定）

### Phase 5: 検証
- [ ] ローカルで 4 パターン（提出 × レポート）を実際に着地させて確認
- [ ] AI面接なしフロー（はじめに → フォーム → 終わりに）で最後まで到達できることを確認（現行は解決失敗で停止する）
- [ ] ライトプラン企業でトグルが出ない／応募者にレポートが出ないことを確認
- [ ] 旧募集（フラグ未設定）の着地画面が変わっていないことを確認
- [ ] e2e を実走（`src/e2e/specs/pages/recruitment-flow/ending-step-content.spec.ts` の 409 回帰テストを壊さない）
- [ ] QA 項目書に観点を追加（`/qa-review`）

## PR 分割案

| # | 内容 | リポジトリ | base |
|---|---|---|---|
| 1 | schema に 2 列追加（migration） | ilink-frontend | 判定は `bash .claude/skills/pr/sh/pr-base.sh --base <予定>` |
| 2 | schema 同期 | ilink | 同上 |
| 3 | 管理画面のトグル化＋保存 | ilink | 本番に出るので `release/YYYYMMDD` |
| 4 | API の受理・既定値・ゲート | ilink | 同上 |
| 5 | 応募者側の解決順とセクション出し入れ | ilink-frontend | 同上 |
| 6 | e2e 追随 | ilink | `release/YYYYMMDD`（main だと走らない） |

3 → 5 の順にマージする（管理画面で値を入れられるようになってから応募者側を切り替える）。
2 フラグは nullable なので、5 が先に入っても旧挙動（③ の url 読み替え）で動く。

## リスク・注意

- **プラン変更で残った true**: ライトプランへ落とした企業に `shows_feedback_report=true` が残る可能性がある。
  読み取り時もプランゲートを通す（保存値を信用しない）。
- **保存の非アトミック性**: いまは config と job-route-urls の 2 本に分かれている。url を固定値にすれば
  「終わりに」の保存は config 1 本になり、この穴が閉じる（ついでの改善）。
- **`showsFeedbackReport` の定義ズレ**（`history` が危険側）は旧導線に残る。旧 4 画面を残す決定なので
  今回は直さないが、ライトプラン企業に `history` が残っていた場合は実害があるため Phase 0 の集計で確認する。
- **e2e の陳腐化**: `ending-step-content` の e2e は Select 前提。Select 自体は feature guard 配下に残るので、
  テストは `access_code` 付きで開く形に直す（409 回帰テストの意図は維持する）。
- **2 系統の UI が残る**: 旧募集＝Select、新方式＝トグル＋[CS用] Select。画面内の分岐が増えるので、
  「どちらが出ているか」をステータス表示や注記で運用者に分かるようにする。
