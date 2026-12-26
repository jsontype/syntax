# 永続化フェーズ: 配信台帳と連携項目の保存

[← README](./README.md)

ステータス: 計画中

> **このフェーズには letter を振っていない。**
> `a` / `b` / `c` / `d` は送信チャネルと機能の区分（a=SMS、b=メール、c=その他項目、d=受験 URL）であり、
> 本フェーズは**それらに横断する「本番運用の土台」**であるため。
> 当初は SMS 専用の「Phase A-2」として構想したが、[Phase B](./4-phase-b-email.md) も検証のみになったことで
> **両チャネル共通の 1 フェーズに統合した。**

## 1. 目的とスコープ

**Phase A / B で「届く」ことを確かめた SMS とメールを、本番運用できる形にする。**

[Phase A](./3-phase-a-sms.md) と [Phase B](./4-phase-b-email.md) は検証に徹し、永続化を一切行わなかった。
そのため次が欠けている。

| A / B に無いもの | 無いと何が起きるか |
|---|---|
| 配信台帳 | **誰に何を送ったかを後から追えない。**Message Platform は宛先も本文も保持しない（U001 §1.2） |
| `delivery_request_id` の恒久的な保存先 | 配信結果を照会する唯一のキーを失う（U001 §3.2）。障害調査ができない |
| 送信済み判定 | 冪等な API で「もう送ったか」が分からない。再送の設計が成立しない |
| 電話番号の保存先 | 応募者情報として電話番号を持てない。履歴書・連絡先確認の用途（提案資料 5 ページ）に使えない |
| 企業単位の送信設定 | 環境変数 1 本の全体 ON/OFF しかなく、企業ごとに送る／送らないを切り替えられない |
| 本番文面 | 検証用の固定文言のままで、業務要件（登録通知 ＋ 受験用 URL）を満たさない |

**本フェーズと [Phase D](./5-phase-d-interview-url.md) の両方が完了して、はじめて prod へ投入できる。**
（本フェーズは「誰に何を送ったかを追える」、Phase D は「応募者が受検を開始できる」をそれぞれ担保する。）

### やること

- 配信台帳 `ApplicantNotificationDelivery` の新設（**SMS とメールの両方**を 1 テーブルで記録。§3.1）
- `additional_info.phone_number` の永続化（保存先の設計とマイグレーション。§3.3）
- 企業単位の送信設定（Phase A / B の環境変数を置き換える。§4.2）
- 冪等性と再送の設計（**チャネルごとに独立**。§4.3）
- 本文を本番文面（登録通知 ＋ 受験 URL）に差し替える（SMS / メール両方。§4.4）
- PII の保持期間・アクセス制御の整理（§4.7）

> **スコープの線引き。** 本フェーズの中核は**配信台帳・電話番号の永続化・PII の保持**である。
> それに加えて、**A / B が検証用の仮実装で済ませたもの**（環境変数による ON/OFF → 企業設定、
> 新規登録時のみ送る → 冪等と再送、検証用の固定文言 → 本番文面、同期送信の暫定採用）も本フェーズで本番化する。
> これらは「本番運用に必要だが A / B の検証には不要」という同じ理由で先送りされたものであり、
> 置き場所を分けても着手条件が変わらないため 1 フェーズにまとめている。
> **受験 URL の到達性だけは別リポジトリ・別ブロッカーであるため [Phase D](./5-phase-d-interview-url.md) に分けた。**

### やらないこと

| 扱わないもの | どこで扱うか |
|---|---|
| 受験 URL の到達性（短縮 GET 入口・`registration_code` の UNIQUE 制約） | [Phase D](./5-phase-d-interview-url.md) |
| `birth_date` / `gender` / `store_code` / `job_type` の保存と利用 | [Phase C](./7-phase-c-additional-info.md) |
| 店舗・職種による分岐、本文への店舗・職種の記載 | [Phase C](./7-phase-c-additional-info.md) |

---

## 2. 利用ガイドの制約と実装での対応

[Phase A §3.3](./3-phase-a-sms.md#33-利用ガイドの制約と実装での対応) に加えて効くもの。台帳とポーリングに関わる制約である。

| ガイドの制約 | 本フェーズでの対応 |
|---|---|
| U001 §3.2 `delivery_request_id` は必ず保存 | 配信台帳に保存する。基盤は宛先で検索できないため、これが唯一の照会キー |
| U001 §1.2 本文・宛先は基盤が保持しない | wing 側に配信台帳を持つ（§3.1） |
| U001 §4.3 再送の根拠は 5xx のみ | `pending` / `carrier_accepted` の滞留を根拠に再送しない |
| U001 §4.3 `failed` 起点の自動再送禁止 | 自動リトライを実装しない（§4.3） |
| U001 §3.3 `POST /deliveries` は 1〜100 件 | 照会はまとめて投げる（§4.1 が B の場合） |
| U001 §3.4 `delivered` は後から `failed` に上書きされうる | `delivered` を到達確定として即座に閉じない |
| U001 §3.5 指定した ID が返らないことがある | リクエストとレスポンスの件数一致を仮定しない |
| U003 §3.1 `carrier_accepted` は成功でも失敗でもない | ポーリング継続の対象として扱う（§4.1 が B の場合） |

メール固有の制約（`delivered` の弱さ・`pending` 72 時間・`failed` の見え方・レピュテーション）は
[Phase B §3.4〜§3.9](./4-phase-b-email.md#34-delivered-の保証が-sms-より弱い) にある。**ポーリングと再送の設計ではこちらも参照すること。**

---

## 3. 実装像

### 3.1 配信台帳テーブル

wing-frontend の Prisma マイグレーションとして追加する。
**SMS とメールを 1 テーブルで扱い、`channel` 列で区別する。**

```prisma
model ApplicantNotificationDelivery {
  id                    BigInt    @id @default(autoincrement())
  temporaryAtsSessionId String    @member-12("temporary_ats_session_id") @member-11VarChar(255)
  companyCode           String    @member-12("company_code") @member-11VarChar(191)
  jobCode               String    @member-12("job_code") @member-11VarChar(191)
  clientEntryId         String    @member-12("client_entry_id") @member-11VarChar(255)
  channel               String    @member-11VarChar(10)                        // "sms" | "mail"
  destination           String    @member-11VarChar(255)                       // SMS は E.164、メールはアドレス
  purpose               String    @member-11VarChar(50)
  deliveryRequestId     String?   @member-12("delivery_request_id") @member-11Uuid   // 5xx 時は null
  status                String    @member-11VarChar(30)
  errorCode             String?   @member-12("error_code") @member-11VarChar(100)
  sentAt                DateTime? @member-12("sent_at")
}
```

**1 登録につき SMS とメールで 2 行が立つ。**チャネル別の行にしておくことで、
片方だけ成功した状態を表現でき、再送の判定を行単位で行える（§4.3）。

`status` の取りうる値はチャネルで異なる（`carrier_accepted` は SMS のみ。U001 §3.3）ため、
列の制約ではなくアプリ側で解釈する。

`temporary_ats_sessions` にカラムを追加する案もあるが、独立テーブルを推す。
1 登録に対して送信が複数回ありうること、および基盤が宛先・本文を持たない以上こちらが配信台帳になる必要があることによる。

台帳が入ると、[Phase A §2.4](./3-phase-a-sms.md#24-台帳を作らない場合の追跡可能性) の構造化ログは
**恒久的な記録手段から台帳の補助へ降格する**。ログの PII 方針（電話番号・メールアドレスを出さない）はそのまま維持する。

### 3.2 送信フロー（併送 ＋ 台帳）

[Phase A §3.1](./3-phase-a-sms.md#31-送信フロー) に Phase B の `opt` ブロックが 1 つ増え、
記録先が構造化ログから配信台帳に置き換わった形になる。

```mermaid
sequenceDiagram
    participant ats as ATS（サンプル社C）
    participant api as external-api
    participant db as wing DB
    participant mp as message-api

    ats->>api: POST /job_candidates<br/>(+ additional_info)
    api->>db: 求人検索・企業設定取得
    api->>db: 既存事前登録セッションを検索
    alt 既存あり（冪等）
        api->>db: 配信台帳に成功行があるか確認（§4.3）
        api-->>ats: 200（既存を返す）
    else 新規
        api->>db: temporary_ats_sessions INSERT + commit
        opt 送信対象 かつ phone_number あり
            api->>mp: POST /sms-messages<br/>(ID Token, tenant_id=company_code)
            mp-->>api: 200 delivery_request_id
            api->>db: 配信台帳へ記録（channel=sms）
        end
        opt 送信対象 かつ email あり
            api->>mp: POST /mail-messages<br/>(ID Token, tenant_id=company_code)
            mp-->>api: 200 delivery_request_id
            api->>db: 配信台帳へ記録（channel=mail）
        end
        api-->>ats: 200
    end
```

**SMS とメールは必ず別リクエストになる。** 基盤には一括送信もテンプレート管理も無い（U001 §1.2）ため、
**1 登録につき送信 2 回・`delivery_request_id` 2 本**になり、本文は呼び出し元で組み立てる。

**片方が失敗しても他方は送る。** 片方だけ成功した状態を配信台帳で表現できるようにしておく（§3.1）。
再送の判断もチャネルごとに独立させる（§4.3）。

Phase A / B と同じく、**登録の commit を先に確定させ、送信の失敗で登録をロールバックしない。**

### 3.3 連携項目の保存先

配信台帳の `destination` には宛先として電話番号（またはメールアドレス）が入るが、
**それは配信の記録であって応募者情報ではない**。
提案資料は電話番号の用途に「履歴書・連絡先確認」を挙げており（5 ページ）、応募者情報としての保持が別途要る。

`temporary_ats_sessions` に電話番号カラムは無い。
wing-frontend の Prisma スキーマ全体を検索しても `phoneNumber` / `phone_number` は **0 件**である（2026-08-30 再確認）。
（メールアドレスは `temporary_ats_sessions.email` に既に保存されている。`main.py:119`。）

保存先の案は 2 つ。**どちらを採るかは未決**（§4.7）。

| 案 | 内容 | 評価 |
|---|---|---|
| A | `temporary_ats_sessions` にカラムを追加 | 最小。既存の `email` / `name` と同じ扱いになる |
| B | 連携項目用の別テーブルを新設 | [Phase C](./7-phase-c-additional-info.md) の 4 項目も同じ器に載る。PII を 1 テーブルに閉じ込められる |

B は [Phase C §4.2](./7-phase-c-additional-info.md#42-8-項目の保存先と履歴書転記の経路) と地続きであるため、
**Phase C の判断を先取りしないよう、本フェーズでは A で進めて Phase C で見直す**という選び方もありうる。

---

## 4. 永続化フェーズをブロックする未決事項

### 4.1 配信結果を追うか

`services/external-api` は同期 API のみのサービスで、**ジョブ実行基盤を持たない**。
`services/company-web` には `cloudbuild.batch.yaml` があるが、external-api には無い。ポーリングの置き場所が無い。

| 案 | 内容 | 評価 |
|---|---|---|
| A | 送りっぱなし。`delivery_request_id` のみ保存し `POST /deliveries` を叩かない | 実装が最小。障害時は手動照会 |
| B | Cloud Run Job + Cloud Scheduler を新設し、未確定行を 100 件ずつ照会 | 状態を持てるが基盤の新設が必要 |

B を選ぶ場合、U001 §3.4 のとおり**タイムアウトと「保留」状態の設計**まで含める必要がある
（`pending` のまま永久に解決しないことがある）。

**B を選ぶ場合はチャネルごとにタイムアウトを分ける。**確定までの時間感覚が桁で違うためである。

| チャネル | 目安 |
|---|---|
| SMS | 送信 → `delivered` 3.8〜11.9 秒（代表値 6.0 秒）、`failed` 約 24 秒。**5 秒間隔で開始しタイムアウト 60 秒以上**（stg 実測。U003 §3.3） |
| メール | **実測なし。**`pending` が数時間続くことがありうる（最大 72 時間。[Phase B §3.5](./4-phase-b-email.md#35-ポーリングの目安を-sms-から流用してはいけない)） |

`failed` は `delivered` より遅れて確定する傾向があるため、タイムアウトを短くすると失敗を取りこぼす。

「通知が届かなかった応募者を管理画面で見たい」という要件があれば B、無ければ A から始めるのを推す。

### 4.2 企業設定の持ち方

Phase A / B は環境変数（`APPLICANT_SMS_ENABLED` / `APPLICANT_MAIL_ENABLED`）で全体を ON/OFF していた。
本番ではこれを置き換える。

`Company`（`services/company-web/prisma/schema.prisma:61`）が持つのは
`atsIntegration` / `featurePlan` / `companyPackage` / `enableCandidateAdditionalInfo` 等で、
SMS / メール送信可否のフラグは存在しない（[README §3.5](./README.md#35-企業単位の設定を置く場所が無い)）。

| 案 | 内容 |
|---|---|
| A | `Company` に boolean を持たせる。本文テンプレートはコード内定数 |
| B | 専用テーブル（有効フラグ＋本文テンプレート）。企業ごとに文面を変えられる |
| C | 募集（`Job`）単位 |

あわせて次の 3 点を決める必要がある。

- **そもそも企業単位で絞るのか**（登録された応募者には常に送るのか）。提案資料からは決まらない
- **company-web の管理画面から編集できる必要があるか**（画面実装の有無）。DB 直投入で足りるなら A が最小
- **SMS / メールを個別に ON/OFF できる必要があるか。** 片方だけ送る企業がありうるならフラグは 1 本では足りない。
  A 案で boolean 1 本にすると後から作り直しになるため、**本フェーズの時点で決める**

### 4.3 冪等性と再送の噛み合わせ

現在の POST は「既に登録済みなら既存を返す」冪等実装である
（`services/external-api/app/services/job_candidates/main.py:96-104`）。

Phase A / B は台帳が無いため「新規登録時のみ送る・再送しない」で固定した
（[Phase A §2.5](./3-phase-a-sms.md#25-冪等な事前登録-api-との関係)）。その結果、次の欠点が残っている。

- 2 回目以降の呼び出しでは送らない（二重送信しない）— 望ましい
- **1 回目の送信が失敗すると、以後二度と送られない** — 問題

台帳が入る本フェーズで、これを解く。
「登録済みでも配信台帳に成功行が無ければ送る」設計にできるが、
U001 §4.3 の「`failed` を根拠にした自動再送は禁止」と衝突させないため、
**送信そのものが 5xx で落ちた場合のみ再試行対象**とする切り分けが要る。
配信結果が `failed` の場合は自動再送しない。

**この判定はチャネルごとに独立させる。**
SMS が成功しメールが 5xx で落ちた場合、再送対象はメールだけである。
配信台帳をチャネル別の行にしたのは（§3.1）、この判定を行単位で行えるようにするためでもある。

メールでは再送の被害範囲が SMS より広い（bounce の積み上げ → 送信ドメインのレピュテーション毀損が
**全テナントに波及**する。[Phase B §3.7](./4-phase-b-email.md#37-failed-起点の自動再送は-sms-より影響範囲が広い)）。
再送の上限回数はチャネルごとに変えることも検討する。

### 4.4 本番文面

業務要件は「登録通知」と「受験用 URL」の送付であり、URL だけを送るのではない。
Phase A / B は検証用の固定文言で送っていたため、ここで本番文面に差し替える。

#### SMS

**140 文字の制約があるため、載せられる内容は URL 長に依存する。**
固定部の候補と現状の URL 長（既存の `_generate_interview_url()` を使った場合の 88〜116 文字）での可否は
[Phase A §2.2](./3-phase-a-sms.md#22-本文テンプレートは-url-長を変数として設計する) のとおりで、
**収まるのは最小の文面（D 案）だけ**である。

[Phase D](./5-phase-d-interview-url.md) が URL を短縮した場合の余裕は次のようになる
（URL 長の内訳は [Phase D §2.3](./5-phase-d-interview-url.md#23-コード長と-url-長)）。

| 固定部の案 | 固定部の文字数 | URL 74 文字 | URL 64 文字 | URL 58 文字 |
|---|---:|---:|---:|---:|
| A 企業名＋用件＋導線 | 56 | 131 | 121 | 115 |
| B A ＋ 応募店舗 | 61 | 136 | 126 | 120 |
| C A ＋ 応募店舗 ＋ 職種 | 68 | **143（超過）** | 133 | 127 |
| D 最小（企業名＋用件のみ） | 35 | 110 | 100 | 94 |

上表は店舗名を「○○店」（3 文字）として試算している。**店舗名は可変長であるため、実際の店舗名が長ければ超過幅は広がる。**
文面を確定させる際は、**最長の店舗名で 140 文字を検証すること**。

**企業名・応募店舗・職種まで載せる文面は、URL が短くならない限り成立しない。**
したがって**本フェーズの SMS 文面の確定は Phase D の URL 長確定に依存する**（それ以外は依存しない）。

なお店舗・職種を受け取れるのは [Phase C](./7-phase-c-additional-info.md) 以降であるため、
Phase C より前に本番化する場合の文面は A 案か D 案の系統になる。

#### メール

メールには 140 文字の制約が無い（[Phase B §3.1](./4-phase-b-email.md#31-入力制約が-sms-と大きく異なる)）。
決めるべきは次の 3 点。

- `subject` / `text_body` に何を載せるか
- **SMS の詳細版とするか、別内容にするか。**登録通知の詳細をメールに寄せ、SMS は最小限＋URL に寄せる役割分担が取りうる
- `html_body` を出すか、`text_body` だけにするか

#### 共通

- 文面を企業ごとに変えられる必要があるか（§4.2 の B 案の前提になる）
- **文面は業務側の判断であり、実装側では決められない**

### 4.5 送信を同期にするか非同期にするか

Phase A / B は同期で固定した（[Phase A §2.6](./3-phase-a-sms.md#26-送信を同期にするか)）。本番でどちらを採るかを決める。

| 案 | 内容 | 懸念 |
|---|---|---|
| 同期 | レスポンス返却前に送信 | レスポンスが延びる。**併送では送信 2 回ぶん延びる** |
| 非同期（`BackgroundTasks`） | レスポンス後に送信 | Cloud Run が CPU always allocated でない場合、レスポンス後に CPU が絞られて送信が不安定になる |

同期＋短いタイムアウト＋送信失敗でも登録は 200 で返す、が扱いやすいと考える。
external-api の Cloud Run が CPU always allocated かどうかは**未確認**。

併送で送信が 2 回になるため、**2 回を直列にするか並行にするか**もあわせて決める。

### 4.6 メールの返信先

[Phase B §5.1](./4-phase-b-email.md#51-メールの差出人) で差出人（`from`）は決着している前提で、返信先を決める。

応募者が返信したときの宛先をどうするか。
**U002 のリクエストボディに `reply_to` は無く、返信先を指定する手段は確認できていない**
（[Phase B §3.1](./4-phase-b-email.md#31-入力制約が-sms-と大きく異なる)）。
指定できないなら、本文に問い合わせ先を書く等の代替が要る（§4.4 の文面と一緒に決める）。

基盤チームへの確認事項でもある。

### 4.7 連携項目の保存先と PII の扱い

§3.3 の A 案（`temporary_ats_sessions` にカラム追加）と B 案（別テーブル）のどちらを採るか。

あわせて、**電話番号を保存するため PII の取り扱いを決める必要がある。**

- **保持期間。** `temporary_ats_sessions` の有効期限は 1 年（`main.py:107`）だが、配信台帳の行をいつまで残すか
- **アクセス制御。** company-web の管理画面から見えるようにするか、見えるとして誰に見せるか
- Phase A / B で採ったログの PII 方針（**電話番号・メールアドレスをログに出さない**。
  [Phase A §2.4](./3-phase-a-sms.md#24-台帳を作らない場合の追跡可能性)）を台帳導入後も維持すること

[Phase C §4.2](./7-phase-c-additional-info.md#42-8-項目の保存先と履歴書転記の経路) と地続きの論点であるため、
Phase C の判断と揃えるか、本フェーズで先に決めて Phase C がそれに乗るかを決める。

---

## 5. 変更点と完了条件

### 5.1 前提条件

**[Phase A](./3-phase-a-sms.md) と [Phase B](./4-phase-b-email.md) が完了していること。**
具体的には次が揃っていること。

- [ ] `JobCandidateCreateRequest` に `AdditionalInfo`（`phone_number` 必須・残り 4 キーは宣言のみ）の受け口がある
- [ ] `message_platform.py` が存在し、**実機への SMS 着信と受信箱へのメール到達が確認できている**
- [ ] `applicant_notifications/` に本文組み立て（SMS は 140 文字検証つき）・構造化ログがある
- [ ] `create_pre_registered_candidate` からの結線が SMS・メールの 2 ブロックで入っている
- [ ] インフラ（[README §4.1](./README.md#41-インフラ)）が通っている。A / B と同じ経路・同じ SA を使うため追加の依頼は不要

**着手前に方針が要る未決**

- [ ] §4.2（企業設定の持ち方。**チャネル別 ON/OFF を含む**）— スキーマが変わる
- [ ] §4.7（連携項目の保存先と PII）— スキーマが変わる
- [ ] §4.4 のうち**メールの文面**（SMS の文面は Phase D の URL 長確定を待ってよい）

§4.1（配信結果を追うか）・§4.3（再送）・§4.5（同期 / 非同期）・§4.6（返信先）は、
最小の形から始めて後から寄せられるため、着手のブロッカーにはしなくてよい。

**[Phase D](./5-phase-d-interview-url.md) には依存しない。**
ただし §4.4 の SMS 本番文面だけは Phase D の URL 長確定を待つ。台帳・永続化・企業設定は Phase D と無関係に進められる。

### 5.2 変更点

| # | リポジトリ | 変更 |
|---:|---|---|
| 1 | wing-frontend | `prisma/schema.prisma` ＋ マイグレーション: `ApplicantNotificationDelivery` を追加（§3.1） |
| 2 | wing-frontend | `prisma/schema.prisma` ＋ マイグレーション: 電話番号の保存先を追加（§3.3・§4.7 の決定に従う） |
| 3 | wing | `services/external-api/app/models/temporary_ats_session.py`: 追加カラムに追随 |
| 4 | wing | `create_pre_registered_candidate` で電話番号を保存 |
| 5 | wing | `applicant_notifications`: 構造化ログのみだった記録を**配信台帳への INSERT に置き換える**（ログは補助として残す） |
| 6 | wing | 本文テンプレートを本番文面へ差し替え（§4.4）。SMS は 140 文字を実寸で再検証 |
| 7 | wing | 企業設定の器を追加し、`APPLICANT_SMS_ENABLED` / `APPLICANT_MAIL_ENABLED` を置き換える（§4.2） |
| 8 | wing | 冪等性と再送の実装（§4.3）。既存返却時でも台帳に成功行が無ければ送る。**チャネルごとに独立** |
| 9 | wing | （§4.1 が B の場合）配信結果のポーリング基盤。**チャネルごとにタイムアウトを分ける** |
| 10 | wing | 仕様書を実装に追随 |

1〜2 は wing-frontend 先行である（[README §3.4](./README.md#34-マイグレーションは-wing-frontend-側が正)）。

### 5.3 完了条件と確認方法

確認手順は [Phase A §4.2](./3-phase-a-sms.md#42-完了条件と確認方法) と同じ（トークン取得 → `POST /api/v1/oauths/job_candidates`）。

**完了条件**

永続化・台帳

- [ ] `temporary_ats_sessions` に行が入り、`registration_code` が採番されている
- [ ] `ApplicantNotificationDelivery` に `channel='sms'` と `channel='mail'` の**2 行**が入り、それぞれ別の `delivery_request_id` を持つ
- [ ] 電話番号が §4.7 で決めた保存先に入っている
- [ ] 送信が 5xx で落ちたとき、`delivery_request_id` が null の行が立ち、`error_code` が入っている（U001 §4.2）
- [ ] 片方だけ成功した状態が配信台帳で区別できる（成功行と失敗行が別々に立つ）
- [ ] **ログに電話番号もメールアドレスも出ていない**（A / B の方針を維持。§4.7）

冪等・再送

- [ ] 同じ `client_entry_id` で 2 回目を POST しても SMS もメールも二重に届かない
- [ ] **1 回目の送信が 5xx で落ちた後、同じ `client_entry_id` で再度 POST すると送信が再試行される**（A / B では送られなかったケース。§4.3）
- [ ] 再送判定がチャネルごとに独立している（SMS 成功・メール 5xx のとき、再送対象がメールだけになる）
- [ ] 配信結果が `failed` の宛先へ自動再送されない（U001 §4.3）

設定・文面

- [ ] 企業設定の OFF で送信されず、登録だけ成功する（§4.2）
- [ ] チャネル別 ON/OFF が §4.2 の決定どおりに動く
- [ ] 本番文面で送信され、**SMS が 140 文字を超えない**（実際の URL 長で検証。§4.4）
- [ ] A / B の環境変数が撤去されている、または企業設定の上位スイッチとして役割が整理されている

リグレッション

- [ ] Phase A・B の完了条件がすべて引き続き満たされている
      （特に **`additional_info` を送らない AOL 形式が 200 で通ること**）

**本フェーズと [Phase D](./5-phase-d-interview-url.md) の両方が完了して、prod へ投入できる。**
