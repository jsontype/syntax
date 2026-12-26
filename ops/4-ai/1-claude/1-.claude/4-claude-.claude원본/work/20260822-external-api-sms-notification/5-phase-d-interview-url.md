# Phase D: 受験用 URL の到達性

[← README](./README.md)

ステータス: 計画中

## 1. 目的とスコープ

**SMS / メールに載せた受験用 URL をサンプル社3して、応募者が受検を開始できる状態にする。**

[Phase A](./3-phase-a-sms.md) と [Phase B](./4-phase-b-email.md) は「送信経路が通ること」までを担保し、
本文に載せる URL は**ダミー**（`/e/` ルートが未実装で 404）である。
**Phase D が終わるまで、応募者は受検を開始できない。**

Phase D が完了すると、A / B が送った URL がそのまま生きた URL になり、
サンプル社3 → `/e/{code}` → `/loginless?...` → 面接という導線が通る。

### 前提: 現在の URL はリンクとして機能しない

`_generate_interview_url()`（`services/external-api/app/services/job_candidates/main.py:281`）が返すのは次の形。

```
https://app.entry-interview.tsubasa.example/aol?company_code=X&job_code=Y
```

しかし応募者側（wing-frontend）の `src/app/(ats)/aol/route.ts:21` は `export async function POST` のみで、
**GET ハンドラを持たない**。body で `client_entry_id` を受け取る前提の POST 専用ルートである。
App Router は GET ハンドラの無い `route.ts` への GET に **405 Method Not Allowed** を返す。
つまりサンプル社3してもリダイレクトも 404 も起きず、**405 で止まる**。

**リンクのサンプル社3は SMS でもメールでも GET であるため、この URL はどちらのチャネルに載せても動作しない。**
この URL は API のレスポンス `job_candidate.interview_url` としても ATS へ返っており、
ATS 側がそれを応募者へ転送する運用になっていれば同じ理由で機能しない（§3.1）。

### やること / やらないこと

| | 内容 |
|---|---|
| **やる** | 短縮 GET エンドポイント `GET /e/{code}` を wing-frontend に新設する（§2.2） |
| **やる** | `registration_code` に UNIQUE 制約を張る（§2.4。マイグレーション） |
| **やる** | SQLAlchemy 側の `unique=True` が実 DB と揃ったことを確認する |
| **やる** | URL の最終的な形とコード長を決める（§2.3）。**これが [Phase A §2.2](./3-phase-a-sms.md#22-本文テンプレートは-url-長を変数として設計する) の本文検証の入力になる** |
| **やらない** | 配信台帳・電話番号の永続化（[永続化フェーズ](./6-persistence.md)） |
| **やらない** | 本番文面の確定（[永続化フェーズ §4.4](./6-persistence.md#44-本番文面)） |
| **やらない** | SMS / メールの送信そのもの（[Phase A](./3-phase-a-sms.md) / [Phase B](./4-phase-b-email.md)） |

**Phase D は主に wing-frontend の変更である。** Phase A / B（wing）と**リポジトリが分かれるため、並行して進められる。**

> **なお、ユーザーから「別の形で URL を作成する」方針が示されている。**
> 本書の §2.2〜§2.4 は「`registration_code` を入口トークンにした短縮 URL」案を前提に整理したものであり、
> 別案を採る場合はここが差し替わる。**その場合でも、[Phase A §2.2](./3-phase-a-sms.md#22-本文テンプレートは-url-長を変数として設計する) の
> 本文テンプレートは URL 長を変数として設計してあるため、変えるのは URL 生成関数だけで済む。**

---

## 2. 設計

### 2.1 GET 入口は存在するが、140 文字に収まらない

AOL は GET 直リンクで遷移する設計になっている
（`wing-frontend/src/app/api/ats/aol/loginless/session/route.ts` のコメント:
「AOL は事前登録方式かつ GET の直接リンクで遷移するため一時セッション（temp_session_id Cookie）に依存しない」）。

その GET 入口は `/loginless` だが、文字数が破綻する。

```
https://app.entry-interview.tsubasa.example/loginless?ats_integration=aol&client_entry_id=test001&company_code=example-company&job_code=job001
```

**この例で 138 文字。** SMS の本文上限は 140 文字（U003 §2）であるため、**本文に使えるのは残り 2 文字**しかない。
実運用の `client_entry_id` / `company_code` / `job_code` は上例より長くなりうるため、URL だけで上限を超える。

**したがって短縮が要るのは SMS のためである。** メールには本文長の実質的な制約が無い
（[Phase B §3.1](./4-phase-b-email.md#31-入力制約が-sms-と大きく異なる)）ため、
メールだけなら `/loginless?...` をそのまま載せることもできる。
ただし A と B で URL を分けると導線と記録が二重になるため、**同じ URL を使う前提で設計する**（§3.2）。

### 2.2 短縮リンク用の GET エンドポイントを新設する

**応募者向けの短い GET エンドポイントを wing-frontend に新設する。**
（2026-08-30 時点で wing-frontend に `src/app/e/` は存在しない。）

入口トークンには、既に生成されているが**どこからも参照されていない** `registration_code` を充てる。
生成箇所は `services/external-api/app/services/job_candidates/main.py:276`（英数 32 文字）だが、
wing-frontend の `src/` を検索しても `registrationCode` / `registration_code` の参照は **0 件**である。

```
SMS / メール本文に載せる: https://app.entry-interview.tsubasa.example/e/{registration_code}

GET /e/{code}
  → temporary_ats_sessions を registration_code で引く
  → 有効期限・求人の利用期間をチェック
  → 302 で /loginless?ats_integration=..&client_entry_id=..&company_code=..&job_code=.. へ
```

リダイレクト先の `ats_integration` に何を載せるかは
[README §4.2](./README.md#42-ats-種別の値をどうするか)（横断的な未決）に依存する。
**未知の値は sonar のエンドポイントへ黙ってフォールバックする**ため、`partner-c` を渡すと失敗が表に出ないまま別 ATS の経路に流れる。
**この未決は Phase D のブロッカーである**（§3.3）。

### 2.3 コード長と URL 長

`APP_URL` は 39 文字（`services/external-api/app/core/settings.py:38` の既定値）。
`/e/` の 3 文字とコード長を足したものが URL 長になる。

| コード長 | URL 長 | 本文に使える文字数（140 − URL 長 − 改行 1） |
|---:|---:|---:|
| 32 文字（現状の生成長） | 74 | 65 |
| 22 文字 | 64 | 75 |
| 16 文字 | 58 | 81 |

**この URL 長が [Phase A §2.2](./3-phase-a-sms.md#22-本文テンプレートは-url-長を変数として設計する) の入力になる。**
Phase A の試算では、固定部に応募店舗と職種の両方を入れると URL 74 文字で 140 文字を超える。
**本番文面に店舗・職種を載せるなら、Phase D でコードを 22 文字以下に短縮する必要がある。**

コードを短くすると総当たりへの耐性が下がる。16 文字（英数 62 種）でも
62^16 ≒ 4.8×10^28 通りあり、有効期限（1 年。`main.py:107`）と組み合わせれば実用上は十分と考えるが、
**レート制限や試行回数の監視を `GET /e/{code}` に入れるかは実装時に判断する。**

### 2.4 `registration_code` に UNIQUE 制約を張る

`registration_code` の制約が 2 リポジトリで食い違っている。

| 定義 | 内容 |
|---|---|
| SQLAlchemy（`services/external-api/app/models/temporary_ats_session.py:40`） | `Column(String(100), unique=True, nullable=True)` |
| Prisma（`services/company-web/prisma/schema.prisma:532`） | `@@index([registrationCode])` — **UNIQUE ではない** |

DB の正は Prisma 側であるため、**実 DB には UNIQUE 制約が無い**。SQLAlchemy 側の `unique=True` は実態を反映していない。
マイグレーションを検索しても `registration_code` に張られているのは
`temporary_ats_sessions_registration_code_idx` という通常のインデックスだけである
（wing-frontend `prisma/migrations/20260124010733_extend_temporary_ats_sessions_for_pre_registration/migration.sql:9`）。

**このコードを受検の入口トークンとして使うため、実 DB に UNIQUE 制約を張る。**
UNIQUE でないと `GET /e/{code}` の検索が複数行に当たりうる（確率は無視できるほど小さいが、
入口トークンとしての正しさを制約で担保しておく）。

マイグレーションは wing-frontend 側が正である（[README §3.4](./README.md#34-マイグレーションは-wing-frontend-側が正)）。
既存行に `registration_code` の重複が無いことを、マイグレーション適用前に確認すること。

---

## 3. Phase D をブロックする未決事項

### 3.1 レスポンスの `interview_url` をどうするか

`POST /job_candidates` のレスポンスは `interview_url` を返すが、これは POST 専用ルート宛で、リンクとしては機能しない（§1）。
仕様書のレスポンス表にも載っていない（仕様書 :210-216 は `id` / `name` / `email` / `client_entry_id` の 4 項目、
実装は `services/external-api/app/api/v1/oauths/job_candidates.py:50-58` で `interview_url` と `interview_status` も返す）。
取りうる案は 3 つ。

| 案 | 内容 |
|---|---|
| A | §2.2 の短縮 URL に差し替える。ATS 側が応募者へ転送しても機能する |
| B | レスポンスから外す。送付は tsubasa 側の責務であることを明確にする |
| C | 現状のまま。ATS 側で使われていないことの確認が要る |

現在サンプル社Cがこの値を使っているかは**未確認**。ATS 側への確認が要る。
A 案は §2.2 の短縮 URL に依存するため、Phase D で決めるのが自然である。

**着手のブロッカーではない**（`GET /e/{code}` の実装とは独立に、後から決められる）。

### 3.2 SMS とメールで同じ短縮コードを使うか

同じコードなら受験導線と配信台帳の照会キーが 1 本に揃う。
チャネルごとに分ければ、どちらの経由で来たかを区別できる。
区別が業務上要るかどうかで決まる。

区別が要る場合でも、**コードを 2 本持つ必要は必ずしも無い。**
同じ `registration_code` にチャネルを表すクエリ（例: `/e/{code}?c=mail`）を足せば、
§2.2 の設計を変えずに済み、URL 長も数文字しか増えない
（[Phase A §2.2](./3-phase-a-sms.md#22-本文テンプレートは-url-長を変数として設計する) の本文検証には影響する）。
コード自体を分けるなら、`registration_code` は 1 セッションに 1 本であるため**コードの持ち方から見直しになる**。

**この違いがあるため、着手前に決めておきたい。**

### 3.3 ATS 種別の値（横断）

[README §4.2](./README.md#42-ats-種別の値をどうするか) を参照。
§2.2 のリダイレクト先 `/loginless?ats_integration=..` に何を渡すかが決まらないと実装できない。

**`partner-c` を渡すと、wing-frontend 側は未知の値としてエラーにせず、sonar のエンドポイントへ黙ってフォールバックする。**
失敗が表に出ないため、**Phase D の着手前に決める必要がある。**

---

## 4. 変更点と完了条件

### 4.1 前提条件

**先行 Phase に依存しない。** Phase A / B とは別リポジトリ（wing-frontend）の作業であるため、**並行して進められる。**
インフラ（[README §4.1](./README.md#41-インフラ)）にも依存しない（Message Platform を呼ばないため）。

着手前に揃っている必要があるもの。

- [ ] **§3.3（ATS 種別の値）** — `partner-c` を新設するか `aol` を流用するか。§2.2 のリダイレクト先に効く
- [ ] **§3.2（SMS とメールで同じ短縮コードを使うか）** — コードの持ち方が変わる
- [ ] URL の形（§2.2 の短縮 URL 案を採るか、別の形にするか）と**コード長**（§2.3）。
      コード長は [Phase A](./3-phase-a-sms.md) の本文設計の入力になるため、**A と B の本文確定より前に決まっているほうがよい**

### 4.2 変更点

| # | リポジトリ | 変更 |
|---:|---|---|
| 1 | wing-frontend | マイグレーション: `registration_code` に UNIQUE 制約を追加（§2.4）。適用前に既存行の重複を確認する |
| 2 | wing-frontend | `prisma/schema.prisma` を UNIQUE に追随 |
| 3 | wing-frontend | `src/app/e/[code]/route.ts` を新設（§2.2）。`registration_code` で引き、有効期限・求人の利用期間をチェックして `/loginless?...` へ 302 |
| 4 | wing | `services/external-api/app/models/temporary_ats_session.py`: `registration_code` の `unique=True` が実 DB と揃ったことを確認 |
| 5 | wing | （§2.3 でコード長を変える場合）`_generate_registration_code()` の `length` を変更（`main.py:276`） |
| 6 | wing | （§3.1 の決定次第）レスポンスの `interview_url` を差し替え／削除。仕様書も追随 |
| 7 | wing | （§2.3 でコード長を変えた場合）[Phase A](./3-phase-a-sms.md) の `build_sms_body()` の単体テストに新しい URL 長を追加 |

**1〜3 が本体である。**4 以降は追随・調整。

### 4.3 完了条件と確認方法

**完了条件**

- [ ] `registration_code` の UNIQUE 制約が実 DB に張られている
- [ ] マイグレーション適用前に既存行の重複が無いことを確認した
- [ ] **[Phase A](./3-phase-a-sms.md) が送った SMS の URL をサンプル社3して、`/e/{code}` → `/loginless?...` へ 302 で遷移し、面接に入場できる**
- [ ] **[Phase B](./4-phase-b-email.md) が送ったメールの URL をクリックして、同じく入場できる**
- [ ] 有効期限切れの `registration_code` で `/e/{code}` が適切に弾かれる（`not-found` 等へ）
- [ ] 求人の利用期間外で `/e/{code}` が適切に弾かれる
- [ ] 存在しない `registration_code` で `/e/{code}` が適切に弾かれる
- [ ] リダイレクト先の `ats_integration` が §3.3 の決定どおりで、**sonar のエンドポイントへフォールバックしていない**
      （wing-frontend `src/components/contents/loginless-entry/loginless-entry.tsx:87` の分岐で確認する）
- [ ] （コード長を変えた場合）新しい URL 長で [Phase A §2.2](./3-phase-a-sms.md#22-本文テンプレートは-url-長を変数として設計する) の
      本文が 140 文字に収まる

**Phase D の完了をもって、A / B が送った URL から受検を開始できるようになる。**
ただし本番投入にはさらに [永続化フェーズ](./6-persistence.md) が要る（誰に何を送ったかを追えないため）。
