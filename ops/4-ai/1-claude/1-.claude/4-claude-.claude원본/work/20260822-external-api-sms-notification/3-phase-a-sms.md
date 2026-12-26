# Phase A: 電話番号を受け取り SMS を送る（検証・永続化なし）

[← README](./README.md)

ステータス: 計画中

## 1. 目的とスコープ

**受け取った電話番号で SMS が実際に端末へ届き、本文に受験用 URL が表示されることを検証する。**

Phase A が完了すると、`POST /api/v1/oauths/job_candidates` に `additional_info.phone_number` を含めて登録したとき、
その番号の端末に「本文 ＋ 受験用 URL」の SMS が着信する。ここで確かめたいのは次の 4 点である。

1. external-api から Message Platform へ**接続できる**（VPC egress / PSC / `roles/run.invoker` / `audience` / ID トークンの `email` クレーム）
2. `POST /sms-messages` が **200 を返し、実機に着信する**
3. **本文と URL が欠けずに表示され、140 文字に収まっている**
4. 冪等な事前登録 API に送信を**結線しても既存の登録フローを壊さない**

### この Phase が担保しないこと

> **URL をサンプル社3して受検画面に到達できることは、Phase A の完了条件に含まない。**
>
> Phase A は「送信経路が通ること」と「本文が意図どおり組み立てられること」までを担保する。
> **URL そのものの扱い（形・到達性）は [Phase D](./5-phase-d-interview-url.md) の責務**である。

### やること / やらないこと

| | 内容 |
|---|---|
| **やる** | `additional_info` の受け口を追加する（§2.1） |
| **やる** | Message Platform クライアント（SMS のみ）を新設する。**Phase B と共有する土台になる** |
| **やる** | 受験用 URL を含む本文を組み立て、**140 文字を検証して**送る（§2.2・§2.3） |
| **やる** | 送信結果を**構造化ログに記録する**（電話番号は出さない。§2.4） |
| **やらない** | **電話番号の永続化**（保存先カラム・テーブルの新設） |
| **やらない** | **Prisma マイグレーション**（新テーブル・新カラム・制約追加のいずれも無し） |
| **やらない** | **配信台帳**（`delivery_request_id` の恒久的な保存先） |
| **やらない** | **URL の形と到達性**（[Phase D](./5-phase-d-interview-url.md)） |
| **やらない** | 配信結果のポーリング（`POST /deliveries`）・再送 |
| **やらない** | 企業単位の送信設定（Phase A は環境変数 1 本で全体 ON/OFF。§2.5） |
| **やらない** | 本番文面の確定（企業名・応募店舗・職種の差し込み） |
| **やらない** | メール送信（[Phase B](./4-phase-b-email.md)）、`phone_number` 以外の 4 キーの利用（[Phase C](./7-phase-c-additional-info.md)） |

**Phase A の変更は `wing` リポジトリのみに閉じる。wing-frontend の変更はゼロである。**

> **Phase A の成果物は本番投入しない。** 検証は dev（ダミー送信）と stg（実送信・自分たちの端末宛）で行う。
> 台帳が無い状態で応募者へ送ると「誰に送ったか」を後から追えず、URL も未到達であるため、
> prod への投入は [永続化フェーズ](./6-persistence.md) と [Phase D](./5-phase-d-interview-url.md) の完了後とする。

---

## 2. 設計上の答え

Phase A のスコープを絞ったことで決めるべきになった 6 点。**いずれも本 Phase で決着させ、未決には残さない。**

### 2.1 `extra: forbid` と仕様書 5 キーの整合

電話番号を受け取るには `JobCandidateCreateRequest` の変更が要る。
現状は `client_entry_id` / `job_code` / `email` / `name` の 4 項目に `model_config = {"extra": "forbid"}` が付いており
（`services/external-api/app/api/v1/oauths/job_candidates.py:39-47`）、`additional_info` を送ると 422 になる。

一方、仕様書は `additional_info` を**必須**とし、その配下に 5 キー（`phone_number` / `birth_date` / `gender` /
`store_code` / `job_type`）を**すべて必須**と定義している（仕様書 :176, :180-186）。
`phone_number` だけを許可して他 4 キーを拒否すると、仕様書どおりに送るサンプル社C側はまた 422 になる。

#### 決定

**`additional_info` を「トップレベルでは任意」「配下は 5 キーすべてを宣言し、`phone_number` のみ必須」「未知キーは拒否」で定義する。**

```python
class AdditionalInfo(BaseModel):
    """追加情報。Phase A で利用するのは phone_number のみ。
    残り 4 キーは仕様書どおりのボディを 422 にしないために宣言だけしている（Phase C で利用する）。"""

    phone_number: str
    birth_date: Optional[str] = None
    gender: Optional[str] = None
    store_code: Optional[str] = None
    job_type: Optional[str] = None

    model_config = {"extra": "forbid"}


class JobCandidateCreateRequest(BaseModel):
    client_entry_id: str
    job_code: str
    email: EmailStr
    name: str
    additional_info: Optional[AdditionalInfo] = None   # ← 追加。任意

    model_config = {"extra": "forbid"}
```

これで通る形は次のとおり。

| リクエスト | Phase A での結果 |
|---|---|
| 仕様書どおり（5 キーすべて） | **200**。`phone_number` で SMS を送り、他 4 キーは受け取るだけで使わない |
| `additional_info` に `phone_number` のみ | **200**。SMS を送る |
| `additional_info` 自体を送らない（**現行の AOL 連携**） | **200**。SMS は送らず、登録だけ行う |
| `additional_info` はあるが `phone_number` が無い | **422**（`phone_number` は必須） |
| `additional_info` に未定義のキーが混じる | **422**（`extra: "forbid"`） |

#### なぜこの形か

- **`additional_info` を必須にできない。** このエンドポイントは AOL と共用である。
  `ats_integration = "aol"` がハードコードされており（同 `:96`）、partner-c 専用のルートは存在しない
  （`services/external-api/app/` に `partner-c` の実装は無い）。
  現行の AOL 連携は `additional_info` を送っていない
  （wing-frontend `docs/ats/aol/integration-check-guide.md` のリクエスト例は 4 項目）。
  **必須にすると既存の AOL 登録がすべて 422 になる。**
- **5 キーを宣言だけしておくと、サンプル社C側の契約が Phase をまたいで変わらない。**
  仕様書どおりのボディが Phase A から Phase C まで一貫して 200 で通る。
  Phase C は 4 キーを `Optional` から必須へ格上げし、値の妥当性検証と保存を足すだけで済む。
- **配下も `extra: "forbid"` にする。** キー名の打ち間違い（`phone` / `phoneNumber` 等）を黙って無視すると、
  SMS が送られない理由が分からなくなる。**「送っているのに届かない」より「422 で弾かれた」のほうが原因に辿り着ける。**
  仕様書がトップレベルにしか forbid を明記していない点との差分であるため、サンプル社C側に周知が要る。
- 4 キーの**値**の妥当性（`gender` の列挙、`birth_date` の形式など）は Phase A では検証しない。
  Phase A の関心は `phone_number` だけであり、他キーの検証仕様を先に固定すると Phase C の判断を縛るため。

#### 仕様書には手を入れない

**Phase A では先方向け仕様書（`services/external-api/docs/api-spec/partner-c/20260716_AI面接_外部連携API_登録.md`）を更新しない。**
ユーザー判断により、実装から仕様書への注記を外したためである。
したがって Phase A の完了時点では、次の食い違いが**意図的に残る**。

| 項目 | 仕様書 | Phase A の実装 |
|---|---|---|
| `additional_info` | 必須 | **任意**（§2.1。AOL と共用のため必須にできない） |
| `birth_date` / `gender` / `store_code` / `job_type` | 必須 | 宣言のみ。**受け取るが未使用で、値の妥当性も検証しない** |
| `additional_info` 配下の未定義キー | 記載なし（トップレベルのみ 422 と明記） | **422**（`extra: "forbid"`） |

**この食い違いは Phase C の完了時点で解消する。**
仕様書の追随は [Phase C §3.2](./7-phase-c-additional-info.md#32-変更点) の項目 8 に作業として置いてあり、
一致する時期は [Phase C §1](./7-phase-c-additional-info.md#1-連携-8-項目の現在地) に記録している（本書では重複して持たない）。

解消までのあいだ、**サンプル社C側が仕様書どおりのボディを送って 200 で通ることは Phase A の完了条件で担保する**（§4.2）。
一方、配下の未知キーが 422 になる点は仕様書に書かれていないため、**サンプル社C側への周知が要る。**

### 2.2 本文テンプレートは URL 長を変数として設計する

**SMS 本文には受験用 URL を載せる。** SMS の本文上限は 140 文字（U003 §2）であるため、
**URL が長いほど本文に書ける内容が減る。**

URL の長さは `company_code` / `job_code` によって変わり、実装時まで確定しない。
そのため本文テンプレートは、**URL を入力として受け取り、140 文字に収まるかを検証する関数**として設計する。

```
本文 ＝ 固定部 ＋ 改行 ＋ URL
制約 ＝ len(固定部) + 1 + len(URL) ≤ 140
→ 固定部に使える文字数 ＝ 139 − len(URL)
```

```python
SMS_MAX_LENGTH = 140

def build_sms_body(url: str) -> str:
    """本文を組み立て、140 文字を超える場合は送信前に例外を投げる。
    URL 長は company_code / job_code によって変わるため、固定値で持たない。"""
    body = f"{SMS_FIXED_PART}\n{url}"
    if len(body) > SMS_MAX_LENGTH:
        raise SmsBodyTooLongError(len(body))
    return body
```

単体テストは URL 長をパラメータにして書く（§4.2 の完了条件）。

#### 固定部の案と、URL 長ごとの可否

URL は既存の `_generate_interview_url()`（`services/external-api/app/services/job_candidates/main.py:281`）が返すものを使う。
形は `{APP_URL}/{ats_integration}?company_code=..&job_code=..` で、`APP_URL` が 39 文字
（`services/external-api/app/core/settings.py:38`）、残りは企業コードと求人コードの長さで決まる。実測は次のとおり。

| `company_code` / `job_code` の例 | URL 長 | 固定部に使える文字数 |
|---|---:|---:|
| `example-company` / `job001` | 88 | 51 |
| `customer-a-ap` / `customer-a-ap-v3` | 100 | 39 |
| `mynavi` / `mynavi-9e92f825-…`（`docs/ats/aol/integration-check-guide.md` の実例） | 116 | 23 |

固定部の候補ごとの合計は次のようになる。

| 固定部の案 | 固定部の文字数 | URL 88 文字 | URL 100 文字 | URL 116 文字 |
|---|---:|---:|---:|---:|
| A 企業名＋用件＋導線 | 56 | **145（超過）** | **157（超過）** | **173（超過）** |
| B A ＋ 応募店舗 | 61 | **150（超過）** | **162（超過）** | **178（超過）** |
| C A ＋ 応募店舗 ＋ 職種 | 68 | **157（超過）** | **169（超過）** | **185（超過）** |
| D 最小（企業名＋用件のみ） | 35 | 124 | 136 | **152（超過）** |

- A: `【サンプル社32】アルバイト応募を受け付けました。下記URLから条件確認・履歴書登録・AI面接にお進みください。`
- B: A の「アルバイト応募」を「○○店へのアルバイト応募」に置き換えたもの
- C: B の店舗名に「（レギュラー）」を足したもの
- D: `【サンプル社32】応募を受け付けました。下記URLからお進みください。`

**読み取れること。**

- **現状の URL 長では、収まるのは最小の文面（D）だけで、しかも URL が 103 文字を超えると D も入らない。**
  実運用の `company_code` / `job_code` は上表の範囲に収まらないこともありうる
- したがって **Phase A の固定部は短くする必要がある**（§2.3）。
  企業名・応募店舗・職種まで載せる本番文面は、URL が短くならない限り成立しない
- **本文長の検証は組み立て時に必ず行う。** 140 文字超過は基盤側で `422` `string_too_long` として弾かれる（U003 §2。
  上限判定は前後の空白を除去してから行われる）。**`company_code` / `job_code` の長さ次第でたまたま超える**という壊れ方をするため、
  テンプレート側で長さ検証を持たないと本番で初めて露見する

**URL 長を短くできるかどうかは [Phase D](./5-phase-d-interview-url.md) の論点である。**
Phase A は URL を与えられた前提で本文長を検証するところまでを担う。

**本番の文面（企業名・応募店舗・職種をどこまで載せるか）は Phase A では決めない。**
Phase A の固定部は §2.3 の検証用文面を使い、本番文面は
[永続化フェーズ §4.4](./6-persistence.md#44-本番文面) で決める。

### 2.3 Phase A の固定部

```
【tsubasa】面接のご案内です。下記URLからお進みください。
```

- 検証用の文面とし、企業名は入れない（本番文面は業務判断であるため。[永続化フェーズ §4.4](./6-persistence.md#44-本番文面)）
- 上記は **28 文字**。改行 1 文字を含めると、**URL が 111 文字までなら 140 文字に収まる**
- §2.2 の実測（URL 88 / 100 / 116 文字）のうち、**116 文字のケースだけは超過する**。
  その場合は送信前に `SmsBodyTooLongError` で落ちる（§2.2）。**Phase A の検証では、まず短い `job_code` の求人で確認する**
- **§2.2 の検証関数はこの固定部でも通す。**本番文面に切り替えたときに効く

### 2.4 台帳を作らない場合の追跡可能性

Message Platform は宛先も本文も保持しない（U001 §1.2）。台帳を作らないと `delivery_request_id` の記録先が無くなる。

#### 決定

**検証フェーズに限り、構造化ログのみで許容する。ただし電話番号はログに一切出さない。**

追跡の主キーは `client_entry_id` とする。これで「どの登録に対する送信か」は特定でき、
その登録の内容は `temporary_ats_sessions`（`compound_id` で引ける）に残っているため、**電話番号をログに残す必要が無い**。

| 契機 | ログに出す | ログに出さない |
|---|---|---|
| 送信成功 | `event=applicant_sms_sent` / `company_code` / `job_code` / `client_entry_id` / `channel=sms` / `delivery_request_id` | 電話番号、本文 |
| 送信失敗 | `event=applicant_sms_failed` / 同上 / `http_status` / `code`（`detail[0].code or detail[0].type`） | 電話番号、本文、`detail.payload` |
| スキップ | `event=applicant_sms_skipped` / 同上 / `reason`（`no_phone_number` / `disabled` / `existing_session`） | — |

PII を出さないための具体策。

- **電話番号を含む変数をログ引数に渡さない。** 送信サービスの外へ番号を持ち出さず、
  クライアント関数の引数として渡したらそのまま基盤へ送る。
- **`detail.payload` を出力しない。** ここには宛先が混じる（U001 §1.2）。
  エラー時に記録するのは HTTP ステータスと `detail[0].code or detail[0].type` だけにする。
- **リクエストボディ全体をダンプしない。** 例外ハンドラで `request` や `payload` を `repr` するログを追加しない。
  既存の `job_candidates.py` にボディをそのまま出すログが無いことを、結線時に確認する。
- 番号単位での突合が将来必要になった場合は、生の番号ではなく HMAC-SHA256（pepper は Secret Manager）の
  先頭 16 hex を出す。**Phase A ではその必要が無いため実装しない。**

#### 許容の条件

- **dev / stg でのみ実行する。prod へは投入しない**（§1 の注記）。ログの保持期間（Cloud Logging 既定 30 日）内に検証を終える
- [永続化フェーズ](./6-persistence.md) で配信台帳が入った時点で、ログは「台帳の補助」に降格する。**ログを恒久的な記録手段にしない**

この方針は [Phase B](./4-phase-b-email.md) と共通である（`channel=mail` になり、宛先がメールアドレスになるだけ）。

### 2.5 冪等な事前登録 API との関係

現在の POST は「既に登録済みなら既存を返す」冪等実装で、既存があれば INSERT せずに返す
（`services/external-api/app/services/job_candidates/main.py:96-104`）。

#### 決定

**Phase A は新規登録時のみ送る。既存セッションが返るケースでは送らない。再送も行わない。**

理由は、**台帳が無い Phase A には「既に送ったか」を判定する材料が無い**ことに尽きる。

| 選択 | 帰結 |
|---|---|
| 既存返却時にも送る | 同じ `client_entry_id` で POST が繰り返されるたびに応募者へ SMS が届く。**実害がある** |
| **既存返却時は送らない（採用）** | 二重送信は起きない。ただし 1 回目の送信が失敗すると、Phase A では二度と送られない |

後者の欠点は Phase A では**受け入れる**。検証フェーズであり、失敗したら手で `client_entry_id` を変えて再実行できる。
本番運用でこれを解くには配信台帳が要るため、[永続化フェーズ §4.3](./6-persistence.md#43-冪等性と再送の噛み合わせ) の未決とした。

送信対象の絞り込みは、Phase A では**環境変数 1 本**（`APPLICANT_SMS_ENABLED`）で全体を ON/OFF する。
企業単位の器はマイグレーションを伴うため永続化フェーズへ送った
（[永続化フェーズ §4.2](./6-persistence.md#42-企業設定の持ち方)）。

### 2.6 送信を同期にするか

**Phase A は同期で実装する。** レスポンスが延びることは検証フェーズでは許容できる。
非同期（`BackgroundTasks`）は Cloud Run が CPU always allocated でない場合にレスポンス後の送信が不安定になるが、
external-api がそうかどうかは**未確認**である。本番でどちらを採るかは
[永続化フェーズ §4.5](./6-persistence.md#45-送信を同期にするか非同期にするか) で決める。

送信が失敗しても**登録は 200 で返す**（§3.1）。

---

## 3. 実装像

### 3.1 送信フロー

```mermaid
sequenceDiagram
    participant ats as ATS（サンプル社C）
    participant api as external-api
    participant db as wing DB
    participant mp as message-api

    ats->>api: POST /job_candidates<br/>(+ additional_info.phone_number)
    api->>db: 求人検索
    api->>db: 既存事前登録セッションを検索
    alt 既存あり（冪等）
        api-->>ats: 200（既存を返す。SMS は送らない。§2.6）
    else 新規
        api->>db: temporary_ats_sessions INSERT + commit
        opt APPLICANT_SMS_ENABLED かつ phone_number あり
            api->>api: URL 組み立て ＋ 本文 140 文字検証（§2.2）
            api->>mp: POST /sms-messages<br/>(ID Token, tenant_id=company_code)
            mp-->>api: 200 delivery_request_id
            api->>api: 構造化ログへ記録（電話番号は出さない。§2.5）
        end
        api-->>ats: 200
    end
```

**登録の commit を先に確定させ、送信の失敗で登録をロールバックしない。**
逆順にすると「通知が落ちたので応募者が登録されていない」という状態が生まれ、実害が大きい。

[Phase B](./4-phase-b-email.md) でメール送信の `opt` ブロックが 1 つ増え、
[永続化フェーズ](./6-persistence.md) で「構造化ログへ記録」が「配信台帳へ INSERT」に置き換わる。
基盤には一括送信もテンプレート管理も無い（U001 §1.2）ため、併送時は 1 登録につき送信 2 回になり、本文は呼び出し元で組み立てる。

### 3.2 追加するモジュールと変更点

**すべて `wing` リポジトリ。wing-frontend の変更もマイグレーションも無い。**

```
services/external-api/app/core/message_platform.py             Message Platform クライアント（★ Phase B と共有）
services/external-api/app/services/applicant_notifications/    URL 組み立て・本文組み立て・140 文字検証・送信・構造化ログ
services/external-api/app/core/settings.py                     接続先・APPLICANT_SMS_ENABLED を追加
```

接続の前提（ID トークンの `&format=full`・`tenant_id` に `company_code`・`httpx` が既にあること）は
[README §3.6](./README.md#36-message-platform-への接続の前提)。

| # | 変更 | Phase B と共有 | インフラ待ち |
|---:|---|---|---|
| 1 | `job_candidates.py`: `AdditionalInfo` を追加し `JobCandidateCreateRequest` に任意項目として持たせる（§2.1） | — | 不要 |
| 2 | `message_platform.py` を新設。ID トークン取得（`&format=full`・期限内キャッシュ）・エラー応答 2 形式の吸収・IAM 層の非 JSON 応答への対応・`POST /sms-messages`。local / dev はダミー送信 | **★ 共有**（`POST /mail-messages` は Phase B が足す） | 要 |
| 3 | `applicant_notifications/`: `build_sms_body()`（§2.2）・送信・構造化ログ（§2.4）。**URL は既存の `_generate_interview_url()`（`main.py:281`）が返すものをそのまま使い、新しい URL 体系は作らない** | **★ 共有**（ログ方針・送信サービスの骨格） | 要 |
| 4 | `settings.py`: 接続先ホスト・`audience`・`APPLICANT_SMS_ENABLED` を追加 | **★ 共有**（接続先・`audience`） | 要 |
| 5 | `create_pre_registered_candidate` から送信を呼ぶ結線。**新規登録時のみ**（§2.5・§3.1） | **★ 共有**（呼び出し位置） | 要 |

**先方向け仕様書（`docs/api-spec/partner-c/...`）は Phase A では更新しない**（§2.1「仕様書には手を入れない」）。
そのため Phase A の変更は上記 5 項目に閉じ、`docs/api-spec/` の差分はゼロになる。

**★ の 4 つが Phase B の土台になる。**Phase A を先に通せば、Phase B の実装は
`send_mail()` の追加・メール本文テンプレート・設定 1 つ・結線 1 ブロックだけになる
（[Phase B §2.1](./4-phase-b-email.md#21-phase-b-で本当に必要な実装)）。

### 3.3 利用ガイドの制約と実装での対応

Phase A で効くものだけを挙げる。台帳・ポーリングに関わる制約は
[永続化フェーズ §2](./6-persistence.md#2-利用ガイドの制約と実装での対応) にある。

| ガイドの制約 | Phase A での対応 |
|---|---|
| U001 §2.3 `email` クレーム必須 | メタデータ取得 URL に `&format=full` を付ける |
| U001 §4.1 エラー応答が 2 形式 | `detail[0].code or detail[0].type` で吸収する |
| U001 §4.1 IAM 層の 401/403 | **JSON とは限らない**。ボディを JSON 決め打ちでパースしない |
| U001 §4.2 エラー時は ID が返らない | エラー時も HTTP ステータスと `code` を構造化ログに記録する（§2.4） |
| U001 §1.2 `detail.payload` に宛先が混じる | 自サービスのログへ出力しない（PII。§2.4） |
| U001 §1.2 一括送信・テンプレート管理は無い | 本文は呼び出し元で組み立てる |
| U001 §3.2 `delivery_request_id` は必ず保存 | **Phase A ではログに出すのみ。**恒久的な保存先は永続化フェーズの配信台帳（§2.4） |
| U003 §2 本文 140 文字 | `build_sms_body()` で組み立て時に検証する（§2.2） |
| U003 §2 宛先は国内携帯のみ | 固定電話・海外番号は `400` で弾かれる。ハイフン区切りは基盤側で E.164 に正規化される |
| U003 §5 dev / stg にモック送信がある | 疎通だけなら `POST /mock/sms-messages`。実機着信の確認は stg の通常送信（実送信・課金あり） |

メール固有の制約は [Phase B §3](./4-phase-b-email.md#3-メール固有の制約) にある。

---

## 4. 変更点と完了条件

### 4.1 前提条件

Phase A は先行 Phase を持たない。**未決事項も無い**（§2 ですべて決着させた）。
着手前に揃っている必要があるのは 1 つだけである。

- [ ] **インフラ**（[README §4.1](./README.md#41-インフラ)）が dev で通っていること。
      VPC egress / PSC 経路 / `roles/run.invoker` の付与 / `audience` の確定。
      **リードタイムが読めないため、実装の着手と同時に依頼を出す**（§3.2 の 1 はインフラを待たずに進められる）
      → **未達**。dev は事前登録の手前（アクセストークン取得）で `Invalid client credentials` になり、
      本番は事前登録が `200` まで通ったが SMS が本文長で送られなかったため、
      **配信基盤への到達（`audience` / PSC 経路）はまだ一度も確認できていない**

あわせて [README §3.7](./README.md#37-external-api-の-ci-はテストを実行していない) のとおり
external-api の CI がテストを実行していないため、着手前に有効化しておきたい。

なお [README §4.2](./README.md#42-ats-種別の値をどうするか)（ATS 種別を `partner-c` にするか `aol` を流用するか）は、
URL の形と到達性を [Phase D](./5-phase-d-interview-url.md) へ切り出したことで **Phase A をブロックしない**。

### 4.2 完了条件と確認方法

通しの手順は wing-frontend `docs/ats/aol/integration-check-guide.md` に沿う。
ただし**同ガイドの API パスは `/api/v1/oauth/...`（単数形）で古い**。実装のルーターは `/api/v1/oauths/...`（複数形）である
（`services/external-api/app/main.py:141`）。以下は複数形で記す。

**Step 1. アクセストークンを取得する**

```bash
CLIENT_ID="xxxxxxxx"
CLIENT_SECRET="xxxxxxxx"
curl -s -X GET "https://developers.entry-interview.tsubasa.example/api/v1/oauths/authorizations?client_id=${CLIENT_ID}&client_secret=${CLIENT_SECRET}"
```

`CLIENT_ID` / `CLIENT_SECRET` は tsubasa の「企業情報編集 > システム連携 > API・システム連携 > API認証情報の取得」から取得する。

**Step 2. `additional_info.phone_number` つきで事前登録する**

```bash
ACCESS_TOKEN="xxxxxxxx"
curl -X POST "https://developers.entry-interview.tsubasa.example/api/v1/oauths/job_candidates" \
  -H "Authorization: Bearer ${ACCESS_TOKEN}" \
  -H "Content-Type: application/json" \
  -d '{
    "client_entry_id": "test-partner-c-applicant-001",
    "job_code": "<job_code>",
    "email": "mail@example.com",
    "name": "テスト太郎",
    "additional_info": { "phone_number": "090xxxxxxxx" }
  }' | jq
```

**完了条件**

記号は `[x]` 達成済み / `[ ]` 未達。設計変更で取り下げた条件は取り消し線で残す。
単体テストは #2401 で追加したもので、`services/external-api/tests/` 配下にある。

契約（§2.1 の表に対応）

- [x] 上記が `200` を返す（Phase A 着手前は `extra: "forbid"` により **422** になる。[README §3.2](./README.md#32-仕様書どおりのボディは現状-422-で拒否される)）
      — 本番で実測。単体は `api/v1/oauths/test_job_candidates.py::test_phone_number_のみは通る`
- [x] **仕様書どおりの 5 キー入りボディ**（仕様書 :192-205 のリクエスト例）も `200` を返す
      — `test_仕様書どおりの5キーは通る`
- [x] **`additional_info` を送らない現行の AOL 形式**（4 項目のみ）が引き続き `200` を返し、SMS は送られない — **既存連携のリグレッション確認**
      — `test_additional_info_省略は通る` / `test_additional_info_なしは_None_を渡す` /
      `services/applicant_notifications/test_main.py::test_電話番号なしなら送信せず_skipped_no_phone_number`
- [x] `additional_info` はあるが `phone_number` が無いボディが `422` になる
      — `test_phone_number_が無いとエラー`
- [x] `additional_info` に未定義のキー（例: `phoneNumber`）を混ぜたボディが `422` になる
      — `test_additional_info_配下の未定義キーはエラー`

送信

- [ ] **実機の携帯に SMS が着信する**（stg の通常送信。実送信・課金あり）。これが Phase A の主目的
      → **未達**。本番の初回試行は `code=sms_body_too_long` で送信されなかった
      （`job_code` が 48 文字で受験用 URL が 124 文字になり、固定部 34 文字と合わせて 159 文字）。
      本文から URL を外したため、次の試行は固定部だけが着信する見込み
- ~~dev で `POST /mock/sms-messages` 経由の疎通が通り、`delivery_request_id` が返る（U003 §5）~~
      → **取り下げ**。送信先パスは `app/core/message_platform.py:21` の定数で `/sms-messages` に固定し、
      環境変数で切り替える手段を持たない
- ~~**本文と受験用 URL が両方とも欠けずに着信する**（日本語は複数セグメントに分割されるが端末で結合される。U003 §2）~~
      → **[Phase D](./5-phase-d-interview-url.md) へ移す**。本文から URL を外したため Phase A では確認できない
- [ ] 固定電話番号を渡すと基盤が `400` `PHONE_NUMBER_NOT_MOBILE` を返し、**登録は 200 のまま成功する**（送信失敗で登録をロールバックしない。§3.1）
      → 単体では担保済み（`test_基盤エラーは例外を投げず_failed_に記録する`）。実機は未確認

本文の長さ（§2.2）

- [ ] `build_sms_body()` の単体テストが **URL 長をパラメータとして**通る。少なくとも 88 / 100 / 116 文字の URL で検証する（§2.2 の実測値）
      → テストは 85 / 88 / 100 文字で追加済みだが、本文から URL を外したことで
      **`TestBuildSmsBody` の 5 メソッドと `test_本文超過なら送信せず_failed_sms_body_too_long` が失敗する**。
      URL を戻す時に揃える
- [ ] 140 文字を超える組み合わせで `SmsBodyTooLongError` が上がり、**送信されない**
      → 検証コードは残っているが、固定部 34 文字のみでは発火しない。同上

冪等・結線

- [x] **同じ `client_entry_id` で 2 回目を POST しても SMS が届かない**（既存返却時は送らない。§2.5）
      — `app/services/job_candidates/main.py` の早期 return、`services/job_candidates/test_main.py::test_既存セッションでは送信しない`
- ~~`APPLICANT_SMS_ENABLED=false` で送信されず、登録だけ成功する~~
      → **取り下げ**。送信可否のフラグは持たない判断にした

ログ（§2.4）

- [x] 成功時に `delivery_request_id` と `client_entry_id` がログに残る
      — `test_正常時は基盤へ渡す内容とログ`
- [x] 失敗時に HTTP ステータスと `code` がログに残る
      — `test_基盤エラーは例外を投げず_failed_に記録する`
- [ ] **ログのどこにも電話番号が出ていない**（`grep` で確認する）
      → **未達**。`app/services/applicant_notifications/main.py:122-126` の `except Exception` が
      `exc_info=True` 付きで記録するため、例外メッセージに電話番号が含まれる場合はトレースバックに乗る。
      既存テストは `record.getMessage()` と `json_fields` だけを検証しており、トレースバックは見ていない
- [x] `detail.payload` がログに出力されていない
      — `_extract_error_code`（`app/core/message_platform.py`）は `detail[0]` の `code` / `type` のみを取り出す

**確認の目安**: SMS は送信から `delivered` まで 3.8〜11.9 秒（代表値 6.0 秒）、`failed` まで約 24 秒
（stg 実測 2026-07〜08・計 14 件。U003 §3.3）。Phase A は配信結果を追わないため、着信は端末で目視する。

### 4.3 完了条件に含めないこと

**明示的に対象外**とする。Phase A が通ってもこれらは未達である。

| 含めないこと | どこで担保するか |
|---|---|
| **URL をサンプル社3して受検画面に到達できること** | [Phase D](./5-phase-d-interview-url.md) |
| 本番の文面（企業名・応募店舗・職種の差し込み） | [永続化フェーズ §4.4](./6-persistence.md#44-本番文面) |
| 送信失敗後に再送できること | [永続化フェーズ §4.3](./6-persistence.md#43-冪等性と再送の噛み合わせ) |
| 誰に何を送ったかを後から追えること | [永続化フェーズ §1](./6-persistence.md#1-目的とスコープ) |
| 配信結果（`delivered` / `failed`）の遷移 | [永続化フェーズ §4.1](./6-persistence.md#41-配信結果を追うか) |
| 電話番号が応募者情報として保存されること | [永続化フェーズ §3.3](./6-persistence.md#33-連携項目の保存先) |

---

## 5. 未決事項

**なし。** §2 で 6 点すべてを決着させた。Phase A のブロッカーはインフラ（[README §4.1](./README.md#41-インフラ)）のみである。

Phase A から外した未決は [Phase D §3](./5-phase-d-interview-url.md#3-phase-d-をブロックする未決事項) と
[永続化フェーズ §4](./6-persistence.md#4-永続化フェーズをブロックする未決事項) にある。
