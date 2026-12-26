# 応募者登録 API を初期選考の募集全体へ広げる — 実装計画

作成日: 2026-10-01
ステータス: 計画中(要件定義の合意待ち)
要件: `docs/internal-api/20260816-company-web-internal-design.md`(2026-10-01 改訂)

## 経緯

初版(2026-08-16)の応募者登録 API は対象募集を E動画(録画選考)に限定していた。workspace 側の設計書「E動画向け応募者登録 API」を起点にすり合わせた際に対象を絞って読んだためで、PO の方針は当初から「初期選考の募集が有効であれば機能の組み合わせを問わず ATS から登録する」だった(#team-vh_dev_ds_qa 2026-09-17)。workspace 側も `jobs.has_ilink` だけで中継を判定し、初期選考のどの機能を使うかを持たない。

対象が広がることで、E動画専用の仕組みに依存していた 3 点を置き換える必要が出た。

| 項目 | 現行実装(main) | 要件 |
|---|---|---|
| 受付判定 | 募集本体の E動画 config が無ければ 404、あれば公開期間を判定 | 募集の有効フラグ・利用期間をすべて満たす。形式で分岐しない |
| 企業の初期選考 OFF | `includeInactive: true` で受け付ける | 403 |
| 招待コードと入場 URL | `user_entry_movie_sessions.invitation_code` に採番し `/entry-movie/v/{code}` を返す | `job_applicants.invitation_code` に採番し `/v/{code}` を返す |
| interview_status | `user_entry_movie_sessions.interview_status`(0/1/2)を旧 harutaka の値域へ変換(PR #2445) | 登録時は 0 固定。以後は採用フローの進行状況から導出 |

`/entry-movie/v/{code}` は ilink-frontend main にルートが無く、現行の entry_url は開けない。応募者側の入場 `/v/` は `job_applicants.invitation_code` だけを読む(ilink-frontend #5372)。ilink-frontend の統合計画(`.claude/work/plan/2026/20260901-login-methods-consolidation-plan.md`)の残作業 #3「採番側を job_applicants.invitation_code に寄せる」を本計画で消化する。

## 移行ステップ(company-web)

### Step 1: 受付判定の差し替え

- `libs/jobs.server.ts` に「募集が持つ設定をすべて満たすか」の判定を追加する。`is_active`、`usage_periods`(あれば期間内)
- route の `findCompanyOrError` から `includeInactive: true` を外す(`Company.isActive=false` は 403)
- `findAcceptingEntryMovieConfigOrError` は本 API から呼ばなくなる。他に利用箇所が無ければ削除

### Step 2: 招待コードの採番先と入場 URL

- `libs/resources/job-applicants/job-applicants.server.ts` の `createJobCandidate` で `invitation_code` を採番する。管理画面の手動登録(PR #2503、`createManualApplicant`)と同じ採番関数を使う
- 既存応募に `client_entry_id` を紐付ける経路(isUnlinked)でも、`invitation_code` が無ければ採番する
- entry_url は `libs/job-applicants.ts` の `/v/{code}` 組み立てに寄せる
- `ensureEntryMovieSession` / `buildEntryMovieInvitationUrl` は本 API から呼ばなくなる。他に利用箇所が無ければ `libs/user-entry-movie-sessions.server.ts` ごと削除

### Step 3: interview_status

- `utils/harutaka-interview-status.ts`(0/1/2 → 旧 harutaka 変換)を廃止し、登録 API は 0 を返す
- 採用フローの進行状況からの導出関数は、取得系 API / Webhook と共用する前提で `libs/` に置く。入場済み・回答あり・完了の判定材料は RecruitmentFlowSession の設計に合わせて実装時に確定する
- 導出元の `user_recruitment_flow_sessions` は採用フロー v2(`agendaVersion = v2` かつ `enableAgenda`)の募集でしか作られないため、当面は v2 の募集だけが正しいステータスを返せる。v1 の募集は登録後も 0 のまま止まる。v2 が既定になれば解消するので、要件には書かず実装側の前提として扱う

### Step 4: テスト

| 観点 | ケース |
|---|---|
| 受付判定 | 有効・期間内 → 201 / 無効 → 409 / 利用期間外 → 409 / 募集なし → 404 / 初期選考 OFF 企業 → 403 |
| 招待コード | 新規登録で採番される / 既存応募(コードなし)への紐付けで採番される / 既存応募(コードあり)は変えない |
| レスポンス | entry_url が `/v/{code}` / interview_status が 0 |
| 入場 | 発行した entry_url を ilink-frontend の `/v/` で開き、入場後の画面へ遷移できる(`enable_invitation_entry` on の企業) |
| dev 検証 | workspace dev から疎通(登録・冪等再送・403/404/409)。公開ドメインから `/api/internal/` が 404 |

## workspace 側との調整

| 種別 | 内容 | 状態 |
|---|---|---|
| 依頼 | 仕様書 310 の「404: E動画募集でない」の削除。004 §6.1 と 310 §5.1 の interview_status 値表を workspace 自身の enum 定義(`value_objects/interview_status.py`)に訂正 | 未依頼(9/28 の RPM スレッドで値定義の確認あり) |
| 確認 | ATS 経路の中継先が本 API(`ILINK_COMPANY_WEB_INTERNAL_HOST` 経由)に向いているか。統合ブランチには旧 `entry-movie-applicant` を呼ぶコードが残る | 未確認 |
| 共有 | workspace は iLink の 4xx を warning 扱いで成功応答を返す暫定運用。受付外の応募者が ATS には登録成功として返る | 共有のみ |
| 前提 | `client_entry_id` を別募集へ使い回さないこと、企業をまたいで衝突しないことは workspace が保証 | 2026-08 合意 |

## 旧 harutaka と workspace の面接ステータス

| 観点 | 旧 harutaka | workspace |
|---|---|---|
| 値定義 | 7/3/0/4/5/6/1/2 | 同じ。`value_objects/interview_status.py` |
| ATS 登録直後 | 5(未ログイン) | 0(メール未開封)固定 |
| 登録後の遷移 | メール Webhook・URL 到達・ログイン・回答・完了で更新 | 更新処理なし |

iLink 連携募集の初期値は workspace に合わせて 0 とした。以後の遷移は iLink 側で持ち、取得系 API / Webhook で workspace に反映する(後続)。

## 参照

- 初版の実装計画: `.claude/work/20260816-company-web-internal-implementation.md`(完了。PR #2290)
- 要件整理の過程: https://claude.ai/code/artifact/8d9ad032-7661-4cf3-84a7-44fe3f22fa9b
- 関連 PR: #2290(基盤)/ #2445(interview_status 変換。本計画で廃止)/ #2503(手動登録)/ ilink-frontend #5372(`/v/`)
