# 外部連携API 応募者登録時の 登録通知・受験URL 送付 設計検討

作成日: 2026-08-22
最終更新: 2026-08-30
ステータス: 計画中

サンプル社Cから応募者が登録されたタイミングで、応募者へ**登録通知と受験用 URL** を SMS とメールで送る。
送信は自前で Twilio / SendGrid を叩かず、共通配信基盤 **Message Platform**（`jsontyper-message-platform`）の内部 API を利用する。

本書は着手前の調査と設計案である。実装は **3 つの Phase に分けて段階的に進め、Phase ごとに動作を確認してから次へ進む**。

## ファイル構成

| ファイル | 内容 |
|---|---|
| README.md（本ファイル） | 入口。全体像・Phase の依存関係・全 Phase に効く前提・横断的な未決事項 |
| [1-changelog.md](./1-changelog.md) | 変更履歴 |
| [2-references.md](./2-references.md) | 参照資料と、記述の裏取り結果 |
| [3-phase-a-sms.md](./3-phase-a-sms.md) | **Phase A**: 電話番号を受け取り SMS を送る（検証・永続化なし） |
| [4-phase-b-email.md](./4-phase-b-email.md) | **Phase B**: メールアドレスでメールを送る（検証・永続化なし） |
| [5-phase-d-interview-url.md](./5-phase-d-interview-url.md) | **Phase D**: 受験用 URL の到達性 |
| [6-persistence.md](./6-persistence.md) | **永続化フェーズ**: 配信台帳と連携項目の保存 |
| [7-phase-c-additional-info.md](./7-phase-c-additional-info.md) | **Phase C**: 残りの連携項目と、店舗・職種による分岐 |

ファイル番号は**実行順**、`a` / `b` / `c` / `d` は**チャネルと機能の区分**（a=SMS、b=メール、c=その他項目、d=受験 URL）である。
永続化フェーズはチャネルを横断するため letter を持たない。

---

## 1. 背景と要件

要件の出所はサンプル社87様向け提案資料
（wing-frontend `docs/requirements/custom/20260723-customer-a/ap-ai-interviewer-proposal.md`。以下「提案資料」）。

- 4・6 ページの業務フロー図は、サンプル社Cの「登録」→「URL送付」に続けて **「SMS・メール送付」** の箱を置き、そこから応募者の「条件確認」へ矢印を伸ばしている
- 5 ページ「連携項目の一覧」は、**電話番号の用途を「SMS送信・履歴書・連絡先確認」、メールアドレスの用途を「メール送信・履歴書転記」**と定義している

したがって **SMS とメールは併送**であり、メールは付属の検討対象ではない。

送信対象を「特定の設定をしている企業」に限るかどうかは、提案資料からは決まらない（[永続化フェーズ §4.2](./6-persistence.md#42-企業設定の持ち方)）。

基盤側の利用条件は `jsontyper-message-platform/docs/00_利用ガイド/`（U001 共通事項 / U002 メール送信 / U003 SMS送信）が正。
本書の記述は 2026-08-30 時点の同ガイドと wing / wing-frontend のコードに基づく。

---

## 2. Phase 一覧と依存関係

```mermaid
flowchart LR
    infra["インフラ（並行先行）<br/>VPC / PSC / run.invoker"]
    A["Phase A<br/>電話番号 → SMS<br/>（検証・永続化なし）"]
    B["Phase B<br/>メールアドレス → メール<br/>（検証・永続化なし）"]
    P["永続化フェーズ<br/>配信台帳・永続化・本番文面"]
    D["Phase D<br/>受験用 URL の到達性"]
    C["Phase C<br/>残り 4 項目 ＋ 店舗・職種の分岐"]
    prod["prod 投入可能"]

    infra -.-> A
    A --> B
    B --> P
    A --> C
    P --> prod
    D --> prod
```

| # | Phase | 目的 | マイグレーション | 主なリポジトリ | 依存 |
|---:|---|---|---|---|---|
| 1 | **A**（SMS） | **SMS が端末へ届くことを検証する** | **無し** | wing のみ | インフラ（§4.1） |
| 2 | **B**（メール） | **メールが受信箱へ届くことを検証する** | **無し** | wing のみ | Phase A（クライアントを共有） |
| 3 | **D**（受験 URL） | **URL から受検を開始できるようにする** | あり | wing-frontend 中心 | **なし（並行可）** |
| 4 | **永続化** | 配信台帳・永続化・本番文面。本番運用の土台 | あり | 両方 | Phase A・B |
| 5 | **C**（その他項目） | 残り 4 項目を受け、店舗・職種で分岐する | あり | 両方 | Phase A |

### A と B は対になる「送信経路が通ることの検証」

どちらも**電話番号もメールアドレスも永続化せず、配信台帳も作らず、Prisma マイグレーションを伴わない**。
変更は `wing` リポジトリのみに閉じ、**wing-frontend の変更はゼロ**になる。
そのぶん本番投入はできない（[Phase A §1](./3-phase-a-sms.md#1-目的とスコープ)）。

**A と B は本文に受験用 URL を載せる**が、**URL の形と、サンプル社3して受検画面へ到達できることは
[Phase D](./5-phase-d-interview-url.md) の責務**であり、
A と B は「送信経路が通ること」と「本文に URL が表示されること」までを担保する。
URL は既存の `_generate_interview_url()`（`services/external-api/app/services/job_candidates/main.py:281`）が
返すものをそのまま使い、**A と B で扱いを揃えている**（新しい URL 体系は作らない）。

なお **SMS には 140 文字の上限があり、URL が長いほど本文に書ける内容が減る。**
現状の URL 長では最小の文面しか収まらないため、本文テンプレートは URL 長を変数として検証する形にしてある
（[Phase A §2.2](./3-phase-a-sms.md#22-本文テンプレートは-url-長を変数として設計する)）。

### 依存関係で押さえる点

- **A → B。** Message Platform クライアント・ID トークン取得・エラーハンドリング・URL 生成・ログ方針・結線位置を
  A が作り、B はそれに `send_mail()` とメール本文テンプレートを足すだけになる
  （[Phase B §2.1](./4-phase-b-email.md#21-phase-b-で本当に必要な実装)）。
  **並行させることもできるが、共有部分が競合するため直列を推す**（着手順の見解は §2.1）
- **Phase D は誰にも依存せず、初日から並行できる。** 主に wing-frontend の作業であり、
  Message Platform を呼ばないためインフラにも依存しない。
  ただし **D が終わるまで「応募者が実際に受検を開始できる」状態にはならない**
- **永続化フェーズは A と B に依存する。** 記録する対象（送信）が先に要るため。
  **Phase D には依存しない**が、本番 SMS 文面の確定だけは D の URL 長確定を待つ
  （[永続化フェーズ §4.4](./6-persistence.md#44-本番文面)）
- **Phase C は Phase A にのみ依存する。** `additional_info` の受け口さえあればよく、
  自身のマイグレーションは永続化フェーズのものと独立であるため**並行して進められる**
- **prod 投入には永続化フェーズと Phase D の両方が要る。**
  前者が「誰に何を送ったかを追える」、後者が「応募者が受検を開始できる」をそれぞれ担保する

インフラ（§4.1）は wing 内で閉じず、リードタイムが読めない。**Phase A の着手と同時に先行して依頼を出す。**

### 2.1 A と B のどちらから着手するか

**Phase A（SMS）を先に推す。**理由は 3 つ。

1. **A にはブロッカーが無い。** 未決 0 件で、インフラが通れば着手できる。
   一方 **B は差出人（`from`）の判断にブロックされる** — 基盤側に既定差出人が未設定の環境では
   `500` `MAIL_FROM_NOT_CONFIGURED` になり 1 通も送れない（[Phase B §2.2](./4-phase-b-email.md#22-差出人は-phase-b-をブロックする)）
2. **制約が厳しいほうを先に通せる。** SMS には 140 文字・国内携帯のみ・`carrier_accepted` という第 4 のステータスがある。
   厳しいほうで経路を固めれば、B は緩和した形で乗るだけになる。逆順だと A で本文設計をやり直す risk がある
3. **stg での実送信リスクが低い。** SMS は `POST /mock/sms-messages` で実送信なしの疎通確認ができるが、
   **メールにはモック専用エンドポイントが無く stg は必ず実送信**である（[Phase B §3.8](./4-phase-b-email.md#38-環境ごとの送信経路が-sms-と違う)）。
   bounce は送信ドメインのレピュテーションを毀損するため、先に SMS で経路を固めておけばメールの実送信は少ない回数で済む

**Phase D は A / B と別リポジトリなので、担当が分かれるなら初日から並行して着手してよい。**

---

## 3. 全 Phase に効く前提

各 Phase のファイルからはここを参照する。

### 3.1 呼び出し元の現状

wing には SendGrid / Twilio を直接叩く実装は無い。Message Platform の呼び出し元としては新規である。

応募者事前登録の入口は `services/external-api/app/api/v1/oauths/job_candidates.py:71` の `create_job_candidate`。
処理は `services/external-api/app/services/job_candidates/main.py:59` の `create_pre_registered_candidate` に委譲され、
`temporary_ats_sessions` へ `registration_type='pre_registered'` で INSERT する。

同一の（`company_code` × `ats_integration` × `client_entry_id`）が既にあれば既存を返す**冪等**な API である
（`services/external-api/app/services/job_candidates/main.py:96-104`）。
この冪等性が通知の再送設計に効く（[永続化フェーズ §4.3](./6-persistence.md#43-冪等性と再送の噛み合わせ)）。
**Phase A は「新規登録時のみ送る・再送しない」で固定する**（[Phase A §2.5](./3-phase-a-sms.md#25-冪等な事前登録-api-との関係)）。

### 3.2 仕様書どおりのボディは現状 422 で拒否される

サンプル社C様向け仕様書 `services/external-api/docs/api-spec/partner-c/20260716_AI面接_外部連携API_登録.md` は
`additional_info` を**必須**とし（同ファイル :176）、その配下に 5 キーを定義している（同 :180-186）。

しかし実装側のリクエストスキーマ
`JobCandidateCreateRequest`（`services/external-api/app/api/v1/oauths/job_candidates.py:39-47`）は
`client_entry_id` / `job_code` / `email` / `name` の 4 項目のみで、`additional_info` を持たない。
さらに同スキーマは `model_config = {"extra": "forbid"}` を指定している（同 :47）。

**結果として、仕様書どおりのボディを送ると 422 で拒否される。電話番号は現状 API に到達しない。**
`additional_info` の受け口の実装は Phase A に含める。
**5 キーすべてを宣言して `phone_number` のみ必須にする**ことで、仕様書どおりのボディを Phase A から 200 で通す
（[Phase A §2.1](./3-phase-a-sms.md#21-extra-forbid-と仕様書-5-キーの整合)。キーの全体像は
[Phase C §1](./7-phase-c-additional-info.md#1-連携-8-項目の現在地)）。

**この API は AOL と共用である。** `ats_integration = "aol"` がハードコードされており（同 `:96`）、
partner-c 専用のルートは存在しない。現行の AOL 連携は `additional_info` を送っていないため、
**`additional_info` を必須にすると既存の AOL 登録がすべて 422 になる。**トップレベルでは任意にする。

> 経緯: `additional_info` は 2026-07 にドキュメント側のみ追加され（コミット `8d9b8877`）、コード側の追随が無い。

### 3.3 現在の `interview_url` はリンクとして機能しない

`_generate_interview_url()`（`services/external-api/app/services/job_candidates/main.py:281`）が返すのは次の形。

```
https://app.entry-interview.tsubasa.example/aol?company_code=X&job_code=Y
```

しかし応募者側（wing-frontend）の `src/app/(ats)/aol/route.ts:21` は `export async function POST` のみで、
**GET ハンドラを持たない**。body で `client_entry_id` を受け取る前提の POST 専用ルートである。
App Router は GET ハンドラの無い `route.ts` への GET に **405 Method Not Allowed** を返すため、
サンプル社3しても受検画面には遷移しない。

リンクのサンプル社3は SMS でもメールでも GET であるため、**このURLはどちらのチャネルに載せても動作しない。**
この URL は API のレスポンス `job_candidate.interview_url` としても ATS へ返っており、
ATS 側がそれを応募者へ転送する運用になっていれば同じ理由で機能しない
（レスポンスの扱いは [Phase D §3.1](./5-phase-d-interview-url.md#31-レスポンスの-interview_url-をどうするか)）。

短縮 URL エンドポイントの新設で解く。設計は
[Phase D §2.2](./5-phase-d-interview-url.md#22-短縮リンク用の-get-エンドポイントを新設する)。
**Phase A・B は本文に受験 URL を載せる**が、**URL の形と、サンプル社3して受検画面へ到達できることは
[Phase D](./5-phase-d-interview-url.md) の責務**であり、A・B の完了条件には含めない。

### 3.4 マイグレーションは wing-frontend 側が正

DB スキーマの変更はすべて wing-frontend 先行になる。company-web 側の `prisma/schema.prisma` は同期されたコピーである。

`temporary_ats_sessions`（wing-frontend `prisma/schema.prisma:516` ／ `services/company-web/prisma/schema.prisma:510`）が持つ
事前登録用フィールドは `registration_code` / `email` / `name` / `language` / `registration_type` のみである。

Message Platform は宛先も本文も保持しない（U001 §1.2）。
「この宛先に何を送ったか」は呼び出し元が記録する責務であるため、wing 側に配信台帳が要る
（[永続化フェーズ §3.1](./6-persistence.md#31-配信台帳テーブル)）。
**Phase A は台帳を持たず、構造化ログのみで検証する**（[Phase A §2.4](./3-phase-a-sms.md#24-台帳を作らない場合の追跡可能性)）。

### 3.5 企業単位の設定を置く場所が無い

`Company`（`services/company-web/prisma/schema.prisma:61`）が持つのは
`atsIntegration` / `featurePlan` / `companyPackage` / `enableCandidateAdditionalInfo` 等で、
SMS / メール送信可否のフラグは存在しない。送信対象を企業単位で絞るなら、それを表現する器を新設する必要がある
（[永続化フェーズ §4.2](./6-persistence.md#42-企業設定の持ち方)）。
**Phase A は環境変数 1 本**（`APPLICANT_SMS_ENABLED`）で全体を ON/OFF し、企業単位の器は作らない。

### 3.6 Message Platform への接続の前提

```
呼び出し元 Cloud Run → PSC → Internal HTTPS LB → message-api（message.internal）
```

- ID トークンの取得はメタデータサーバから行うが、**`&format=full` を必ず付ける**。
  これが無いと `email` クレームが入らず、`401 SERVICE_NAME_UNRESOLVED` で拒否される（U001 §2.3）。
  `google-auth` を使わずメタデータサーバを直接叩くほうが、このパラメータを確実に制御できる。トークンは有効期限内でキャッシュする
- `tenant_id` には `company_code` を渡す（基盤側の SMS 送信 API 仕様が「AI は `company_code`」としている。
  `jsontyper-message-platform/docs/03_システム詳細/api/endpoints/002-sms-send.md:27`）
- `httpx` は既に `services/external-api/requirements.txt` にあるため、追加ライブラリは不要（`httpx==0.28.1`）

クライアントの実装は Phase A で行う（[Phase A §3.1](./3-phase-a-sms.md#32-追加するモジュールと変更点)）。

### 3.7 external-api の CI はテストを実行していない

`.github/workflows/api-test.yaml:47-49` の `Run tests` ステップは
`echo "テストの設定が完了していないため、テストをスキップします。"` に置き換えられており、
`pytest` はコメントアウトされている。`services/external-api/tests/` にテストは存在するが CI では走らない。

外部 API を叩く処理を入れるにあたり、ここは有効化しておきたい。Phase A の着手前が望ましい。

---

## 4. 横断的な未決事項

Phase をまたいでブロックする、またはどの Phase にも属さない未決。
Phase 固有の未決は各 Phase のファイルに置いた（[§5](#5-未決事項の一覧)）。

### 4.1 インフラ

別リポ・他チーム依存であり、wing 内で閉じない。リードタイムが読めないため先行着手が要る。
**Phase A・B の送信をブロックする**（B・永続化フェーズも同じ経路・同じ SA を使うため、追加の依頼は不要）。
[Phase D](./5-phase-d-interview-url.md) は Message Platform を呼ばないため**依存しない**。
**Phase A に残る唯一のブロッカーがこれである。**

| 必要な作業 | 担当 |
|---|---|
| external-api の Cloud Run に VPC egress（共有 VPC）を設定 | wing-gcp-infra |
| `message.internal` への PSC 経路 | jsontyper-network-platform |
| external-api の SA に `roles/run.invoker` を dev / stg / prod それぞれで付与 | **Message Platform チームへ依頼**（U001 §2.2） |
| ID トークンの `audience` に何を指定するか | Message Platform チームへ確認（Internal HTTPS LB 前段のため要確認） |
| wing の dev / staging / production と Message Platform の dev / stg / prod の対応付け | 要決定 |

`roles/run.invoker` の付与依頼は他の判断を待たずに出せるため、先に投げておくと後半で詰まらない。

なお external-api の Terraform は本リポジトリに無く（`infra/environments` に該当定義が見当たらない）、
`services/external-api/cloudbuild.yaml` の `gcloud run deploy` も VPC 設定を指定していない。
現在の VPC 設定の実態は**未確認**。

### 4.2 ATS 種別の値をどうするか

`partner-c` を新設するか `aol` を流用するかの判断。
`services/external-api/app/api/v1/oauths/job_candidates.py:96` で `ats_integration = "aol"` が固定されている
（コメントに「現時点ではAOL専用なので'aol'を固定」）。
サンプル社C経由の登録を AOL とは別種別として扱うなら、ここは `Company.atsIntegration` 等から解決する必要がある。

**`partner-c` を新設する場合、wing-frontend 側が未対応であることに注意する。**
`/loginless?ats_integration=partner-c` は**未知の値としてエラーにならず、sonar のエンドポイントへ黙ってフォールバックする。**

| 事実 | 根拠 |
|---|---|
| ATS 種別の定数は 5 つのみで `partner-c` が無い（`sonar` / `i-web` / `aol` / `rpm` / `kanrikun`） | wing-frontend `src/types/ats-integration.ts:5-9` |
| `src/app/(ats)/partner-c` が存在しない（`aol` / `i-web` / `kanrikun` / `rpm` / `sonar` / `test` のみ） | wing-frontend `src/app/(ats)/` |
| 未知の `ats_integration` は既定値（＝ sonar のエンドポイント）にフォールバックする | wing-frontend `src/components/contents/loginless-entry/loginless-entry.tsx:28`（`DEFAULT_LOGINLESS_SESSION_ENDPOINT = SONAR_LOGINLESS_SESSION_ENDPOINT`）・同 `:87` |

**黙って別 ATS の経路に流れる**ため、失敗が表に出ない。
`partner-c` を新設するなら、定数・ルート・ログインレスセッションのエンドポイント対応表を揃えるところまでが一式になる。
`aol` を流用するなら wing-frontend 側の変更は不要だが、`temporary_ats_sessions.ats_integration` で
AOL 経由とサンプル社C経由を区別できなくなる。

短縮 URL（[Phase D §2.2](./5-phase-d-interview-url.md#22-短縮リンク用の-get-エンドポイントを新設する)）は
`/loginless?ats_integration=..` へリダイレクトする設計であるため、この判断が効く。
受験 URL の到達性を [Phase D](./5-phase-d-interview-url.md) へ切り出したことで、
**この未決は Phase A・B をブロックしなくなり、Phase D のブロッカーになった。**

### 4.3 保留中

| # | 内容 | 状態 |
|---:|---|---|
| 1 | PR #2324 のタイトルが「SMS送信」のままで、本文（SMS ＋ メール併送）とずれている | 未回答 |
| 2 | [永続化フェーズ §4.4](./6-persistence.md#44-本番文面) の本文案に具体的な企業名（サンプル社32）を使っている。汎用表記に置き換えるべきか | 未回答 |

---

## 5. 未決事項の一覧

全 13 件 ＋ 横断 2 件。詳細は各リンク先。

| # | 未決 | 置き場所 |
|---:|---|---|
| 1 | **メールの差出人（`from`）** | [Phase B §5.1](./4-phase-b-email.md#51-メールの差出人) — **B をブロックする** |
| 2 | レスポンスの `interview_url` をどうするか | [Phase D §3.1](./5-phase-d-interview-url.md#31-レスポンスの-interview_url-をどうするか) |
| 3 | SMS とメールで同じ短縮コードを使うか | [Phase D §3.2](./5-phase-d-interview-url.md#32-sms-とメールで同じ短縮コードを使うか) |
| 4 | 配信結果を追うか（送りっぱなし vs ポーリング基盤の新設） | [永続化フェーズ §4.1](./6-persistence.md#41-配信結果を追うか) |
| 5 | 企業設定の持ち方（**チャネル別 ON/OFF を含む**） | [永続化フェーズ §4.2](./6-persistence.md#42-企業設定の持ち方) |
| 6 | 冪等性と再送の噛み合わせ（チャネルごとに独立） | [永続化フェーズ §4.3](./6-persistence.md#43-冪等性と再送の噛み合わせ) |
| 7 | 本番文面（SMS の 140 文字との両立 / メール本文 / 企業ごとの可変） | [永続化フェーズ §4.4](./6-persistence.md#44-本番文面) |
| 8 | 送信を同期にするか非同期にするか | [永続化フェーズ §4.5](./6-persistence.md#45-送信を同期にするか非同期にするか) |
| 9 | メールの返信先（reply-to） | [永続化フェーズ §4.6](./6-persistence.md#46-メールの返信先) |
| 10 | 連携項目の保存先と PII の扱い | [永続化フェーズ §4.7](./6-persistence.md#47-連携項目の保存先と-pii-の扱い) |
| 11 | 応募店舗・職種と `job_code` の対応 | [Phase C §4.1](./7-phase-c-additional-info.md#41-応募店舗と職種と-job_code-の対応) |
| 12 | 連携 8 項目の受け皿と「履歴書転記」の経路 | [Phase C §4.2](./7-phase-c-additional-info.md#42-8-項目の保存先と履歴書転記の経路) |
| 13 | URL の形とコード長（短縮 URL 案を採るか別案か） | [Phase D §2.2](./5-phase-d-interview-url.md#22-短縮リンク用の-get-エンドポイントを新設する)・[§2.3](./5-phase-d-interview-url.md#23-コード長と-url-長) |
| 横断 | インフラ（VPC / PSC / `run.invoker` / audience / 環境対応付け） | **README §4.1** — A・B をブロックする |
| 横断 | ATS 種別の値（`partner-c` 新設か `aol` 流用か） | **README §4.2** — D をブロックする |

### Phase ごとの内訳

| Phase | 未決 | 着手前に要る判断 |
|---|---:|---|
| **A** | **0 件** | **インフラ（§4.1）のみ** |
| **B** | 1 件（#1） | #1（差出人）。**これが決まらないと 1 通も送れない可能性がある** |
| **D** | 3 件（#2・#3・#13） | #3・#13 と ATS 種別（§4.2）。#2 は後から決められる |
| **永続化** | 7 件（#4〜#10） | #5・#10 と #7 のメール部分。SMS 本番文面は D の URL 長確定を待つ |
| **C** | 2 件（#11・#12） | #11。**外部確認が要るため最も長い。先に投げる** |

**Phase A の未決を 0 にしたのが要点である。**
[Phase A §2](./3-phase-a-sms.md#2-設計上の答え) で 6 点（`extra: forbid` との整合 / 本文テンプレートの設計 /
固定部 / 台帳なしの追跡 / 冪等 API との関係 / 同期か非同期か）を決着させ、
本番運用の判断はすべて後続へ送った。**インフラさえ通れば Phase A は始められる。**

提案資料で決まったのは「送付チャネル ＝ SMS ＋ メールの併送」と「送る中身 ＝ 登録通知 ＋ 受験 URL」の 2 点だけで、
**上表はいずれも未解消**である。

未決は実装量とテーブル設計を変える。**その Phase をブロックする未決が決まるまで、その Phase には着手できない**
（何が揃っていれば着手できるかは各 Phase の「前提条件」に書いた）。
ただし未決は Phase をまたがないよう配ってあるため、**先行 Phase の未決が片付けばその Phase は始められる。**
