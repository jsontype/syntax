# workspace 統合 ATS API — iLink 側依頼対応 実装作業記録

作成日: 2026-09-08
最終更新: 2026-09-13
ステータス: 実装中（依頼 6 件中 3 件が `release/20260929` まで到達・#6 は対応中・#1b は方針決着待ち・1 件は撤回）

## 概要

harutaka-workspace 側から届いた申し送り（`docs/roadmap/ilink統合_ilink側への申し送り事項.md` @ `feature/2609-1/vh-integration`）
の iLink 側対応。依頼項目ごとに 1 PR で用意する。

- 申し送り: https://github.com/jsontyper/harutaka-workspace/blob/feature/2609-1/vh-integration/docs/roadmap/ilink%E7%B5%B1%E5%90%88_ilink%E5%81%B4%E3%81%B8%E3%81%AE%E7%94%B3%E3%81%97%E9%80%81%E3%82%8A%E4%BA%8B%E9%A0%85.md
- iLink 側で用意する API の仕様: harutaka-workspace `docs/api/310-external-api-ilink-workspace-integration-request.md`
- iLink 側から呼ぶ workspace API の仕様: harutaka-workspace `docs/api/031-internal-api-webhooks-ilink-integration.md`
- #6 の詳細: harutaka-workspace `docs/roadmap/ilink実装依頼_harutakaライブ作成トグル.md`
- 対象リリース: workspace 2609-1

## 依頼項目と PR 対応表（2026-09-13 時点）

| 依頼 | 内容 | リポジトリ | PR | 状態 |
|---|---|---|---|---|
| #1a | `POST /api/internal/.../job_candidates` 本体 | ilink | #2290 / #2359 / #2360 | マージ済み（対応不要） |
| #1b | 同 API のレスポンスに `interview_status` を追加 | ilink | #2445（draft）/ **#2472（別実装・OPEN）** | **未着地・方針が二重化**（下記「#1b の二重実装」） |
| #2 | `PATCH /api/internal/companies/{companyCode}/jobs/{jobCode}` 新設（allowlist に title のみ） | ilink | #2446 | **本番反映済み**（main 2026-09-10 → `live_production_entry_interview`） |
| #3 | 308 §4.1 への `interview_status` 追加 | — | — | workspace 側で撤回済み（対応不要） |
| #4 | 募集名編集時に workspace へ webhook 通知 | ilink | #2447 | **本番反映済み**（main 2026-09-08 → `live_production_entry_interview`） |
| #5 | 応募者 Email 登録時に workspace へ webhook 通知 | **ilink-frontend** | ilink-frontend#5401 | **マージ済み**（2026-09-11・base=`release/20260929`） |
| #6 | 「harutaka ライブを作成」トグル + 募集ID 表示 | ilink | #2448 | **対応中**（2026-09-13 時点で draft・`main` とコンフリクトあり） |

到達状況の実測（`git branch -r --contains <merge commit>`）:

| PR | main | release/20260915 | release/20260929 | live_production_entry_interview |
|---|:--:|:--:|:--:|:--:|
| #2446 | ○ | ○ | ○ | ○ |
| #2447 | ○ | ○ | ○ | ○ |

`live_production_entry_interview` の先頭は #2467「Release/AI面接（管理画面）」（2026-09-10）。

## #1b の二重実装（2026-09-13 に判明・要決着）

同じエンドポイントのレスポンスに `interview_status` を足す PR が **2 本並行して存在し、値の扱いが真逆**。

| | #2445 | #2472 |
|---|---|---|
| base | `main` | `release/20260915` |
| 状態 | draft（MERGEABLE / BLOCKED）・最終コミット 2026-09-08 | OPEN（レビュー可能）・2026-09-10 作成 |
| 値域 | **旧 harutaka の値域へ変換**（未着手→5 / 途中→1 / 完了→2 / 想定外→5） | **`user_entry_movie_sessions.interview_status` の生値をそのまま返す**（0/1/2・変換も enum 化もしない） |
| 追加ファイル | `src/utils/harutaka-interview-status.{ts,test.ts}` | なし |
| 起点 | ws 申し送り #1b | #2290 のリファクタ（`d88f787`）で項目が抜けた回帰の修復 |

変更ファイルは以下 5 件が完全に一致する（#2445 は変換 util 2 件を追加で持つ）。

```
docs/internal-api/20260816-company-web-internal-design.md
src/app/api/internal/companies/[companyCode]/jobs/[jobCode]/job_candidates/route.ts
src/app/api/internal/companies/[companyCode]/jobs/[jobCode]/job_candidates/__tests__/route.test.ts
src/libs/user-entry-movie-sessions.server.ts
src/libs/__tests__/user-entry-movie-sessions.server.test.ts
```

`origin/release/20260929` に `interview_status` は**まだ入っていない**（当該 2 ファイルへの grep が 0 件）。
どちらもマージされていないため実害は出ていないが、**先にマージされた方が残りをコンフリクトさせる**。

決着に必要な判断は「workspace 側が受け取る値域をどちらに合わせるか」の 1 点:

- #2445 の前提は「workspace 仕様書 310 §5.1 の表は旧 harutaka の実 enum と一致しておらず、生値を渡すと完了（2）が ATS 上『回答中』に見える」。
- #2472 の前提は「iLink は生値を返し、解釈は呼び出し側の責務」。

→ **workspace 側の受け取り実装を確認してから片方を close する。** 変換を iLink 側に置くなら #2472 を #2445 に寄せ、
呼び出し側に置くなら #2445 の util を落として #2472 に寄せる。

## 調査結果

### 接続先の環境変数

iLink → workspace の呼び出し（#4 / #5 / #6）はいずれも workspace API の VPC 内部到達 URL を使う。
環境変数は `WORKSPACE_API_BASE_URL`（既存の `HARUTAKA_API_BASE_URL` / `LMI_ENTRY_MANAGEMENT_API_BASE_URL` の命名に揃えた）。

| 環境 | 値 |
|---|---|
| development | https://api-dev-227749573504.asia-northeast1.run.app |
| staging | https://api-stg-545919237917.asia-northeast1.run.app |
| production | https://api-prod-48171751646.asia-northeast1.run.app |
| local | 空（VPC 内部に到達できない） |

company-web は `.env.{env}.template` に実値を置けば cloudbuild が env.yaml 化して Cloud Run に渡す（#2447 で設定済み。
`origin/release/20260929` の `.env.local/.development/.staging/.production.template` と `README.md` に存在）。
ilink-frontend は `.env.example` が例示のみで実値は infra リポジトリ側の設定が必要。
未設定時は通知をスキップしてログに残すだけ（#6 の proxy のみ 503）。

workspace → iLink の呼び出し（#1b / #2）は既存の `company-web-internal`（ingress=INTERNAL_ONLY）。
`/api/internal/` 配下はパス prefix 判定のみで出し分けており（`src/middleware/internal-namespace-guard.ts`）、
**新ルートを足すときに allowlist へ追加登録する必要はない**。

### #4 の発火点（`Job.title` が UI 由来で更新される経路）

| 経路 | 場所 |
|---|---|
| AI面接 募集編集の保存 | `PUT /api/companies/[companyCode]/jobs/[jobCode]` |
| 録画選考の部分更新 | `libs/job-entry-movie-configs.server.ts` `patchJobEntryMovieConfig` |
| 録画選考の全置換更新 | 同ファイル PUT 実装 |

workspace → iLink 方向（#2 の PATCH）からは発火させない（無限ループ防止）。
通知の実体は `src/libs/workspace/internal-api.server.ts`（`origin/release/20260929` に存在）。

### #5 の対象ケース（2026-09-10 に確定・実装方針を変更）

登録は company-web の内部 API `POST /api/internal/.../job_candidates` から行われ、招待段階で Email 未取得だと
workspace は `{client_entry_id}@example.com` のダミーを送る → `users.email` がダミーで残る。
招待 URL のログインは `users.email` との照合のみで書き込まないため、ダミー登録の応募者は
`job.skipEmailLogin = true` 前提。実 Email を名乗る場所は応募者基本情報フォームだけ。

→ フォームの値を **`users.email` に反映してから** workspace へ通知する（反映しないとダミーが残り続け、
招待 URL の Email 照合も永久に通らない）。ダミーのときだけ差し替え、unique 衝突時は更新せず通知のみ。
名寄せ（`job_applicants` の付け替え）はスコープ外。

⚠️ `JobApplicant` の ATS 識別子カラムは 2 本ある（`applicantId` = ilink-frontend のサインイン経路 /
`clientEntryId` = company-web の workspace 中継登録）。`clientEntryId` ガードは workspace 由来の判定として正しい。

### #5 が ilink-frontend 側になる理由

応募者が Email を入力する画面は ilink-frontend にしか無い。company-web の `(entry-movie)` は企業向け管理画面のみ。

- workspace 由来の判定は `JobApplicant.clientEntryId` が非 null かどうか（iLink 独自登録では null）
- 応募者基本情報フォーム（personal-info）の PUT が保存するのは
  `UserEntryMovieAdditionalAnswer.textValue`（`UserAdditionalInfoMaster.code = 'email'`）であって `User.email` ではない

### #5 の着地点（2026-09-13 実測・当初想定と変わった）

計画時点では「招待 URL（`/v/[invitationCode]`）のログインモーダルの Email 入力は mock（API 未実装）」で、
実 Email を名乗る場所は応募者基本情報フォームだけ、という前提だった。
**ilink-frontend#5401 がマージされた `origin/release/20260929` では、その招待 URL 入場側が実装されていて、
通知もそこに結線されている。**

- `src/libs/auth-options.server.ts:27` が `notifyWorkspaceCandidateEmailRegistered` を import
- 同 `:569-570` — `registerInvitationEntryEmail` で `users` に Email を保存したあと、
  **`entry.clientEntryId !== null` のときだけ**通知する。送るのは入力値ではなく `users` の保存値
- 登録の transaction に HTTP を巻き込まないよう transaction の外で呼ぶ（失敗しても入場は成立させる）
- `notifyWorkspaceCandidateEmailRegistered` の呼び出しは `src/libs` 配下でこの 1 箇所のみ
  （＝**応募者基本情報フォーム側からは通知していない**）

→ 「Email 入力タイミングの認識合わせ」は、**招待 URL 入場時の 1 回**という実装で確定している。
personal-info フォームの更新で Email が変わるケースを通知に含めるかは、必要なら別途決める。

### #6 の未確定点

- トグルの配置。申し送りは「最下部・『自動提出設定』の下・『保存』ボタンの上」だが、募集編集画面
  （`/jobs/[jobCode]/edit` = `JobForm`）では「自動提出設定」は ATS 連携ブロック内で画面上寄りにあり、
  保存ボタンの直上ではない。→ 保存ボタン直上に新セクションとして置く方針で実装し、確認を依頼する
- disable 時の説明文が Figma 未確定（workspace 側から共有待ち）
- 「募集ID」は workspace GET の `workspace_job_id` を表示する仕様。iLink 側は #2325 で `Job.numericId` を
  保持する実装が進行中で、値の出所が二重化する可能性がある

## TODO

- [x] PR A: #1b interview_status（#2445）— **ただし #2472 と競合。どちらかを close する決着が未了**
- [x] PR B: #2 PATCH 募集名（#2446）— main マージ済み・本番反映済み
- [x] PR C: #4 募集名 webhook（#2447）— main マージ済み・本番反映済み
- [x] PR D: #5 Email webhook（ilink-frontend#5401）— `release/20260929` にマージ済み
- [ ] PR E: #6 ライブ作成トグル（#2448）— **対応中**。`main` とコンフリクト（DIRTY）しているので、仕上げるときに解消が要る

## レビューでの決定事項（2026-09-08）

### interview_status は iLink 側で旧 harutaka の値域へ変換して返す（#2445）

> ⚠️ 2026-09-13 追記: この決定は **#2472（生値を返す）と両立しない**。上記「#1b の二重実装」を参照。

`user_entry_movie_sessions.interview_status` を書くのは ilink-frontend で、値域は `0`=未着手 / `1`=途中 / `2`=完了
（`src/types/entry-movie/session.ts`。書き込みは `completeUserEntryMovieSession` の `2` のみで `1` は現状書かれない）。
workspace 仕様書 310 §5.1 の表（0=未ログイン / 1=未回答 / 2=回答中 / 5=回答済み …）は
旧 harutaka の実 enum（`HARUTAKA_Server/app/models/job_candidate.rb`: 0=email_unread / 1=uncompleted /
2=completed / 3=delivery_failed_email / 4=email_opened / 5=not_login / 6=unanswered / 7=unsent_email）と
一致していないため、そのまま実装すると完了（2）が ATS 上「回答中」になる。

→ iLink 側で `utils/harutaka-interview-status.ts` により変換（未着手→5 / 途中→1 / 完了→2 / 想定外→5）。
workspace 側には 310 §5.1 の表の訂正と「受け取った値をそのまま保存（二重変換しない）」を依頼する。

### 募集名同期 API はリソース単位の PATCH に作り直す（#2446）

`PATCH .../jobs/{jobCode}/name` はフィールド名をパスに出す形で REST 的に誤り。かつ
`.claude/skills/nextjs-api` の「1ルート = 1 Prisma モデル / 資源名はストレージに正直に」にも反する。
`/api/internal/` は無認証・パス prefix 判定のみのため、URL を細かく割っても攻撃面は減らない
（到達できる呼び出し元は `/api/internal/**` 全てに到達できる）→ 書ける範囲は allowlist で担保する。

→ `PATCH /api/internal/companies/{companyCode}/jobs/{jobCode}` + 更新可能キーの allowlist（今は title のみ・
未知キーは 400）・レスポンスは更新後のリソース表現 `{ code, title }`・監査ログは `INTERNAL_JOB.PATCH`。
workspace 側は呼び出し未着手なので、310 §4.2 の訂正を依頼する。

## 残作業

- **#1b の二重実装を決着させる**（#2445 と #2472 のどちらを残すか。workspace 側の受け取り実装を確認してから）
- **#2448（#6）は対応中**。仕上げのタイミングで `main` とのコンフリクトを解消する
- ilink-frontend 側の `WORKSPACE_API_BASE_URL` を infra リポジトリで Cloud Run 環境変数として設定する
  （company-web 側は #2447 で設定済み。ilink-frontend#5401 はマージ済みなので、**env 未設定のままだと通知が黙ってスキップされる**）
- #6 の確認事項 7 点（配置・保存ボタン活性・HR_MANAGER 限定・保存タイミング・未初期化の説明文・409 文言・募集ID の出所）を workspace 側と詰める
- #2325（`numeric_id` の保持と internal 募集一覧 API）の着地を待って、#6 の「募集ID」の出所を一本化する
- ilink-frontend#5401 は `release/20260929` 止まりで `main` に入っていない。
  main 起点の後続作業をするなら取り込み順に注意する
