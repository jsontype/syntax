# 受験案内 SMS / メール（配信基盤連携）本番検証手順

作成日: 2026-09-08
最終更新: 2026-09-13
ステータス: 実装は `release/20260929` / 本番まで到達済み。**SMS・メールとも本番での受信を確認済み**

## 0. 検証対象

PR [#2324](https://github.com/jsontyper/ilink/pull/2324) はドキュメントのみ（`.claude/work/20260822-external-api-sms-notification/` 8 ファイル、コード差分ゼロ）。
検証するのは、この設計に沿って入った実装 PR。

| Phase | PR | 内容 |
|---|---|---|
| A（SMS） | #2402 / #2403 / #2395 / #2401 / #2405 | `additional_info` 受け取り・配信基盤クライアント・SMS 送信・テスト・本文から URL 除去 |
| B（メール） | #2427 / #2428 / #2429 / #2430 / #2431 / #2432 | `POST /mail-messages`・メール送信結線・テスト・ログ整理 |
| 制御 | #2442 | `send_notification` フラグで送信を制御 |
| 接続先修正 | #2444 | `BASE_URL` 定数を廃止し接続先・audience を設定値から取る |

いずれも `main` / `release/20260915` / `release/20260929` / `live_production_entry_interview` に入っている
（`live_production_entry_interview` の先頭は #2467「Release/AI面接（管理画面）」2026-09-10）。

## 1. 事前確認

2026-09-08 の実測で **§1 の 5 項目のうち残っていた差分（接続先ホストと audience）は解消済み**（§7）。
**その後、本番で SMS・メールとも実際に届くことを確認済み**（2026-09-13 時点の報告）。
§1 の前提条件はすべて満たされており、以降は経路の切り分けではなく §6 の文面・導線の問題が残る。

```bash
gcloud auth login   # ローカルのトークンが切れている場合

gcloud run services describe developers-api-entry-interview-production \
  --region asia-northeast1 --project terras-entry-interview-prod \
  --format="yaml(status.latestReadyRevisionName, spec.template.spec.serviceAccountName, spec.template.metadata.annotations, spec.template.spec.containers[0].env)"
```

| # | 確認すること | 落ちたときの症状 | 2026-09-13 時点 |
|---:|---|---|---|
| 1 | 現行リビジョンが #2444 マージ後のイメージか | `send_notification` が未知キーで **422**（`extra: "forbid"`） | #2444 は #2467 で本番ブランチに到達済み |
| 2 | `MESSAGE_PLATFORM_BASE_URL` / `MESSAGE_PLATFORM_AUDIENCE` が設定済みか | **未設定だと接続先が `"/sms-messages"` になり必ず失敗**（既定値は空文字） | terras-gcp-infra #904 が本番ブランチに到達済み（§7） |
| 3 | VPC egress（共有 VPC）と PSC 経路 | 名前解決・接続失敗 → `applicant_sms_failed`（`http_status=None`） | **OK**（送信が通っている） |
| 4 | external-api の SA に配信基盤側で `roles/run.invoker` | **401 / 403**（IAM 層は非 JSON 応答） | **OK** |
| 5 | prod の既定差出人が基盤側で設定済みか | メールが **500 `MAIL_FROM_NOT_CONFIGURED`** で 1 通も出ない | **OK**（メールが届いている＝差出人は設定済み） |

接続設定の正は `jsontyper-network-platform` の `infra/environments/{env}/psc_list_{env}.json`（`host` / `header_value`）。
この方針は `services/external-api/README.md`「配信基盤（Message Platform）の接続設定」に恒久ドキュメントとして入っている。

## 2. データ準備

- 本番の検証用募集（`company_code` / `job_code`）。SMS 本文に URL は載らないので `job_code` の長さは無関係。メール本文には載る
- API 認証情報: harutaka 企業情報編集 > システム連携 > API・システム連携 > API認証情報の取得（`client_id` / `client_secret`）
- 宛先電話番号: **自分の実機の国内携帯**。固定電話は基盤が `400 PHONE_NUMBER_NOT_MOBILE`
- 宛先メール: **自分が受信確認できる実在アドレス**。実送信・課金あり。実在しない宛先は bounce で送信ドメインのレピュテーションを毀損する
- `client_entry_id` は毎ケース新しい値。既存があると冪等の早期 return で通知は送られない

> ⚠️ 取得した `client_secret` / `access_token` を**追跡下のファイルに貼らない**。
> 2026-09-13 に `sh/scan-hex-credentials.sh` が secret-scan CI に入り、32 桁以上の連続 hex は CI で落ちる（#2553）。

## 3. 実行手順

ホスト: `https://developers.entry-interview.harutaka.jp`（`/api/v1/oauths/...` 複数形。
ilink-frontend `docs/ats/aol/integration-check-guide.md` のパスは単数形で古い）

### Step 1. アクセストークン取得

```bash
CLIENT_ID="xxxx"; CLIENT_SECRET="xxxx"
ACCESS_TOKEN=$(curl -s "https://developers.entry-interview.harutaka.jp/api/v1/oauths/authorizations?client_id=${CLIENT_ID}&client_secret=${CLIENT_SECRET}" | jq -r .access_token)
```

### Step 2. 既存 AOL 連携のリグレッション（`send_notification` 省略）

```bash
curl -s -X POST "https://developers.entry-interview.harutaka.jp/api/v1/oauths/job_candidates" \
  -H "Authorization: Bearer ${ACCESS_TOKEN}" -H "Content-Type: application/json" \
  -d '{"client_entry_id":"prodtest-'$(date +%s)'","job_code":"<job_code>","email":"me@example.com","name":"テスト太郎"}' | jq
```

→ **200**。`send_notification` の既定は `false`（`app/api/v1/oauths/job_candidates.py:49`）で通知処理自体を呼ばないため、
SMS もメールも出ず、ログにも通知イベントが残らない。

### Step 3. 通知 ON（本番検証の主目的）

```bash
curl -s -X POST "https://developers.entry-interview.harutaka.jp/api/v1/oauths/job_candidates" \
  -H "Authorization: Bearer ${ACCESS_TOKEN}" -H "Content-Type: application/json" \
  -d '{
    "client_entry_id":"prodtest-sms-'$(date +%s)'",
    "job_code":"<job_code>",
    "email":"<自分のメール>",
    "name":"テスト太郎",
    "additional_info":{"phone_number":"090xxxxxxxx"},
    "send_notification":true
  }' | jq
```

→ 登録は **200**（通知が失敗しても 200 のまま。送信失敗で登録を巻き戻さない設計）。
実機に SMS 着信、受信箱にメール到着を目視。SMS は送信から `delivered` まで代表値 6.0 秒（stg 実測 14 件）。
**本番で SMS・メールとも到着を確認済み。**

### Step 4. 冪等

Step 3 と**同じ** `client_entry_id` で再 POST → 200 が返るが SMS もメールも届かないこと。

### Step 5. 電話番号なし

`additional_info` を省いて `send_notification:true` → メールだけ届き、SMS は `applicant_sms_skipped`（`reason=no_phone_number`）。

### Step 6. 固定電話番号

`phone_number` に固定電話 → 登録は 200、SMS は `applicant_sms_failed`（`http_status=400` `code=PHONE_NUMBER_NOT_MOBILE`）、メールは届く。
片方の失敗が他方を止めないことの確認。

## 4. ログ確認

```bash
gcloud logging read \
  'resource.type="cloud_run_revision" AND resource.labels.service_name="developers-api-entry-interview-production" AND jsonPayload.client_entry_id="<使った client_entry_id>"' \
  --project=terras-entry-interview-prod --limit=50 --format=json
```

| event | 見るフィールド |
|---|---|
| `applicant_sms_sent` / `applicant_mail_sent` | `delivery_request_id`（＝経路が通った証拠） |
| `applicant_sms_failed` / `applicant_mail_failed` | `http_status` / `code` |
| `applicant_sms_skipped` | `reason` |

PII が出ていないことも確認する（`detail.payload` は記録しない設計。失敗ログに `exc_info` は乗せない）。

```bash
gcloud logging read '... AND ("090xxxxxxxx" OR "<自分のメール>")' \
  --project=terras-entry-interview-prod --limit=10
```

→ **0 件**が期待値。

## 5. 合否判定

| 条件 | 2026-09-13 時点 |
|---|---|
| Step 3 で**実機に SMS が届く** | **OK**（本番で受信確認済み） |
| Step 3 で**受信箱にメールが届く** | **OK**（本番で受信確認済み） |
| Step 2 が 200（リグレッションなし） | 未確認 |
| Step 4 で二重送信なし | 未確認 |
| Step 5・6 で片方の失敗が他方を止めない | 未確認 |
| ログに PII なし | 未確認 |
| **対象外**: URL をタップして受検画面に到達できること（Phase D 未着手） | — |

**送信経路は通った。** 以下の未確認分は経路ではなく、冪等・部分失敗・ログ衛生の確認。

## 6. 既知の注意点（2026-09-13 再確認。いずれも未解消）

1. **SMS 本文に URL が入っていない（最優先）。** `app/services/applicant_notifications/main.py:62` の
   `# body = f"{SMS_FIXED_PART}\n{url}"` はコメントアウトされたままで、`:63` の `body = SMS_FIXED_PART` が生きている。
   固定部 34 文字（`【harutaka】面接のご案内です。下記URLからお進みください。`）だけを送る。
   **送信経路が通った今、「下記URL」と書いてあるのに URL が無い SMS が実際に応募者の端末へ届く。**
   本番の宛先・文面は業務側の合意を取ってから送る。文面を直すか URL を戻すかの判断が要る
2. **メール本文の URL はクリックしても受検できない。** `{APP_URL}/aol?company_code=..&job_code=..` を載せるが、
   ilink-frontend の `src/app/(ats)/aol/route.ts` は `origin/release/20260929` でも **`POST` のみで `GET` ハンドラが無い**ため
   クリック（GET）は 405。Phase D の担当範囲で、着手されていない
3. 設計書の完了条件に残る `APPLICANT_MAIL_ENABLED` / `POST /mock/sms-messages` は**実装に存在しない**（フラグは持たない判断、送信先パスは `SMS_PATH` / `MAIL_PATH` の定数固定）。#2442 の `send_notification` が実際の制御手段
4. dev はアクセストークン取得の段階で `Invalid client credentials` になるため、本番以外で経路を確認する手段が今も無い
5. `temporary_ats_sessions` に本番の PII（氏名・メール）行が残る。電話番号は保存されない。検証後に行の削除と検証用募集の非公開（`Job.isActive`）を行う
6. `MESSAGE_PLATFORM_BASE_URL` / `MESSAGE_PLATFORM_AUDIENCE` の**既定値は空文字**（`app/core/settings.py:56,60`）。
   未設定の環境では接続先が `"" + "/sms-messages"` になり、2026-09-08 と同じ `http_status=None` の失敗になる。
   **dev / stg の Cloud Run にこの 2 キーが入っているかは未確認**

## 7. 2026-09-08 の本番実測（`prodtest-20260908081732`）と、その後の対応

登録は 200。通知は **SMS・メールとも失敗**した。

```
23:17:33.319 WARNING event=applicant_sms_failed  client_entry_id=prodtest-20260908081732 http_status=None code=None
23:17:33.327 WARNING event=applicant_mail_failed client_entry_id=prodtest-20260908081732 http_status=None code=None
```

`http_status=None` は HTTP 応答を一度も得ていないことを意味する（`except (httpx.HTTPError, jwt.PyJWTError)`）。
登録から 95ms での失敗なのでタイムアウト（10 秒）ではなく**名前解決の失敗**。

### 原因: 接続先ホストが実在しない

当時の `app/core/message_platform.py:21` は `BASE_URL = "https://message.internal"` を定数で持っていたが、
**共有 VPC のプライベートゾーンに `message.internal` は存在しない**。実在するのは `internal.harutaka.ai` で、
message-api のレコードは配信基盤側の Terraform（`jsontyper-message-platform/infra/environments/production/main.tf:381`）と
Cloud DNS の実レコードの双方で次のとおり。

| 環境 | 接続先（**HTTP・ポート 80**） | audience（LB の host_rewrite 先） |
|---|---|---|
| dev | `http://jsontyper-message-platform-dev.message-api.internal.harutaka-dev.jp` | `https://message-api-dev-978584903313.asia-northeast1.run.app` |
| stg | `http://jsontyper-message-platform-stg.message-api.internal.harutaka-dev.jp` | `https://message-api-stg-211029713368.asia-northeast1.run.app` |
| prod | `http://jsontyper-message-platform-prod.message-api.internal.harutaka.ai` | `https://message-api-prod-1076128788871.asia-northeast1.run.app` |

出典は network-platform の `infra/environments/*/psc_list_*.json`（`origin/main`。ローカル checkout は 2026-07-15 で古い）。
PSC の内部 LB は `targetHttpProxies` で **80/HTTP**（`psc-lb-fw-rule-tokyo-prod` = 10.100.0.210:80）なので、
`https://` では接続できない。LB が Host を `header_value` の run.app ホストへ書き換える（`modules/lb_psc/main.tf:53`）ため、
ID トークンの `aud` はその run.app URL になる。

### 前提条件の実測結果（§1 の再判定・2026-09-08）

| # | 項目 | 結果 |
|---:|---|---|
| 1 | リビジョンが #2442 入り | **OK**（`developers-api-entry-interview-production-00043-z4g`。`send_notification` が 422 にならない） |
| 2 | `MESSAGE_PLATFORM_AUDIENCE` | **未設定**（env は 9 件で当該キー無し）→ 既定で `https://message.internal` が audience になる |
| 3 | VPC egress / PSC 経路 | **OK**（`shared-vpc-prod` / `run-tokyo-prod`、`vpc-access-egress: all-traffic`） |
| 4 | `roles/run.invoker` | **OK**（`cloudrun-sa@terras-entry-interview-prod` が `message-api-prod` の invoker） |
| 5 | メール既定差出人 | 未確認（ホストを直すまで到達しないため判定不能） |

インフラ側の依頼事項（3・4）は**すでに揃っていた**。残る差分は ilink 側の接続先定数と audience の 2 点だった。

### 必要だった変更と、その完了状況（2026-09-13 時点）

| # | 変更 | 状況 |
|---:|---|---|
| 1 | `BASE_URL` を環境別の値にする（スキームは `http`） | **完了**（#2444）。`message_platform.py:106,107` が `settings.MESSAGE_PLATFORM_BASE_URL` / `...AUDIENCE` を読む。定数は削除済み |
| 2 | `MESSAGE_PLATFORM_AUDIENCE` を各環境の run.app URL に設定する | **本番のみ完了**（terras-gcp-infra #904）。dev / stg は未確認 |
| 3 | パスは `/sms-messages` / `/mail-messages` のまま | **変更不要**（`SMS_PATH` / `MAIL_PATH` 定数。配信基盤の `message-api/app/main.py:104,107` はプレフィックス無し） |

### 配信基盤ドキュメントとの食い違い

`jsontyper-message-platform/README.md:48` と `docs/00_利用ガイド/U001_共通事項.md:101` は接続先を
`https://message.internal` と書いているが、**実インフラにそのゾーンは無い**（`gcloud dns managed-zones list` に該当なし）。
2026-09-08 に基盤チームが実態と異なることを確認し、正しい値を回答した（下表）。ドキュメントは基盤チーム側で修正予定。

| 環境 | 接続先（http・80） | audience |
|---|---|---|
| stg | `http://jsontyper-message-platform-stg.message-api.internal.harutaka-dev.jp` | `https://message-api-stg-211029713368.asia-northeast1.run.app` |
| prod | `http://jsontyper-message-platform-prod.message-api.internal.harutaka.ai` | `https://message-api-prod-1076128788871.asia-northeast1.run.app` |

内部 LB の IP は全サービス共通で Host ヘッダ振り分けのため、IP ではなくホスト名で呼ぶ。
（dev は回答に含まれず。値は `psc_list_dev.json` にある）
**PR #2444 / #904 に入れた値はこの回答と一致している。**

### 対応 PR と適用経路（2026-09-13 実測）

> **結果: SMS・メールとも本番で届くようになった。** 2026-09-08 の `applicant_sms_failed` / `applicant_mail_failed`
> （ともに `http_status=None`）は解消している。接続先ホストと audience の 2 点が原因だったことの裏付けでもある。


| リポジトリ | PR | 内容 | 本番適用ブランチへの到達 |
|---|---|---|---|
| ilink | [#2444](https://github.com/jsontyper/ilink/pull/2444) | 接続先と audience を設定値から取得（`BASE_URL` 定数を削除） | **到達済み**。`main` 2026-09-08 → #2467「Release/AI面接（管理画面）」で `live_production_entry_interview`（2026-09-10） |
| terras-gcp-infra | [#904](https://github.com/jsontyper/terras-gcp-infra/pull/904) | 本番 developers-api の `environment_variables` に 2 件追加 | **到達済み**。`main` 2026-09-08 → #905（main→live、2026-09-08 14:20 JST）。以降 #906 / #909 も適用 |

**両方が本番に届かないと通知は動かない**という前提条件は満たされた。
→ **本番での受信確認まで完了。残るのは §5 の他の条件と、§6 の文面・導線の問題。**

- terras-gcp-infra: apply は `live_production_entry_interview` への push で発火する（`terraform-production-entry-interview.yml`）
- ilink: prod は `live_production_entry_interview` からデプロイ（`setup_developers_api.tf` の `push_condition = "^live_production_entry_interview$"`）
- 本番の Cloud Run に実際に 2 キーが載っていることの直接確認（`gcloud run services describe`）は**このセッションでは未実施**

#### #904 の plan で見えた既存ドリフト（私の変更とは無関係）

`Plan: 0 to add, 7 to change, 0 to destroy` のうち 6 件は既存ドリフト。apply に同乗する。

| 対象 | 差分 | 影響 |
|---|---|---|
| 6 サービス | `client` / `client_version` = "gcloud" → null | メタデータのみ。リビジョンは作られない |
| company-web / company-web-internal | `image` が digest → `:latest` タグ | **template 変更なので新リビジョンが作られる**。2026-09-08 時点では `:latest` = `sha256:5913f85…` で稼働中と同一のため実質無影響 |

`:latest` は可変なので、**company-web のビルドが走った直後に apply すると意図しないイメージが prod に乗る**。apply は company-web のデプロイと重ならないタイミングで行う。

## 8. 残作業

- [x] **SMS・メールが本番で届くことの確認**（Step 3）。配信基盤への経路が通ったことの裏付け
- [ ] **SMS 本文の「下記URL」問題（§6-1）を業務側と決める**。文面を直すか URL を戻すか。
      経路が通った今は、送るたびに URL の無い案内が実際の端末へ届く
- [ ] Phase D（`(ats)/aol` の GET ハンドラ）の着手判断。未対応の間はメールの URL がクリックで 405 になる
- [ ] Step 4（冪等）/ Step 5（電話番号なし）/ Step 6（固定電話）と、§4 のログに PII が出ていないことの確認
- [ ] dev / stg の Cloud Run に `MESSAGE_PLATFORM_BASE_URL` / `MESSAGE_PLATFORM_AUDIENCE` が入っているか確認する
      （既定は空文字のため、未設定なら送信は必ず失敗する）
