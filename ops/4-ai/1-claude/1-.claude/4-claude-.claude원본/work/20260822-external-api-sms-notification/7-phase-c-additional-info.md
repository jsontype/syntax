# Phase C: 残りの連携項目と、店舗・職種による分岐

[← README](./README.md)

ステータス: 計画中

## 1. 連携 8 項目の現在地

**Phase C の目的は、提案資料が挙げる 8 項目のうち Phase A・B で扱わなかった 4 項目
（`birth_date` / `gender` / `store_code` / `job_type`）を受け取り、店舗・職種による分岐を成立させることである。**

Phase C が完了すると、リクオプは仕様書どおりのボディを送れるようになり、
応募店舗・職種に応じて harutaka AI 面接とリクターへの振り分けが働く。

提案資料 5 ページの 8 項目に対し、仕様書・実装・DB の現在地は次のとおり（実装欄は **Phase A 着手前**の状態）。

| 提案資料の項目 | 提案資料が挙げる用途 | 仕様書のパラメータ | 実装が受けるか | 保存先（Prisma） | Phase |
|---|---|---|---|---|---|
| 氏名（漢字・カナ） | 応募者確認・履歴書 | `name`（単一文字列） | 受ける | `temporary_ats_sessions.name`（単一） | 既存（カナは C） |
| 生年月日 | 履歴書転記 | `additional_info.birth_date` | **受けない** | 事前登録側に無し | **C** |
| 性別 | 履歴書転記 | `additional_info.gender` | **受けない** | **無し** | **C** |
| 電話番号 | SMS送信・履歴書・連絡先確認 | `additional_info.phone_number` | **受けない** | **無し** | A（受け取り）／ 永続化（保存） |
| メールアドレス | メール送信・履歴書転記 | `email` | 受ける | `temporary_ats_sessions.email` | 既存（B が利用） |
| 管理番号ID | harutaka照会（店長検索）に必須 | `client_entry_id` | 受ける | `temporary_ats_sessions.compound_id` | 既存 |
| 応募店舗 | 条件確認チャットの振り分け／URL作成 | `additional_info.store_code` | **受けない** | **無し** | **C** |
| 職種（レギュラー・ラウンダー・短期） | 職種別チャット振り分けに必須 | `additional_info.job_type` | **受けない** | **無し** | **C** |

仕様書（`services/external-api/docs/api-spec/recop/20260716_AI面接_外部連携API_登録.md` :180-186）は
`additional_info` の 5 キーを**すべて必須**と定義している。

| キー | 型 | 必須 | 説明 |
|---|---|---|---|
| `phone_number` | string | ✓ | 電話番号 |
| `birth_date` | string | ✓ | 生年月日（`YYYY-MM-DD` 形式） |
| `gender` | string | ✓ | 性別（`male` / `female` / `other`） |
| `store_code` | string | ✓ | 応募店舗（店舗コード） |
| `job_type` | string | ✓ | 職種（`regular` / `rounder` / `short_term`） |

Phase A は 5 キーすべてを**宣言**するが、必須にするのは `phone_number` だけで、残り 4 キーは受け取っても使わない
（[Phase A §2.1](./3-phase-a-sms.md#21-extra-forbid-と仕様書-5-キーの整合)）。
Phase C は 4 キーを `Optional` から必須へ格上げし、値の妥当性検証と保存を足す。
**仕様書と実装が完全に一致するのは Phase C の完了時点**である。

リクオプ側の契約は Phase をまたいで変わらない。**仕様書どおりのボディは Phase A から一貫して 200 で通る。**

読み取れることが 3 つある。

1. **8 項目のうち Phase A 着手前の実装が受けられるのは 3 項目**（氏名・メールアドレス・管理番号ID）。
   残り 5 項目は `extra: "forbid"` により 422 で弾かれる
   （[README §3.2](./README.md#32-仕様書どおりのボディは現状-422-で拒否される)）。
2. **氏名はカナが落ちる。** 提案資料は「氏名（漢字・カナ）」だが、仕様書・実装・DB とも `name` の単一文字列である。
   `users` 側は `name_kanji` / `name_kana` に分かれている（ilink-frontend `prisma/schema.prisma:14-15`）ため、
   受け口の側だけが分離していない。仕様書の改訂を伴うため未決（§4.2）。
3. **`job_code` は 8 項目に無い。** 提案資料では 応募店舗（`store_code`）と 職種（`job_type`）が
   「条件確認チャットの振り分け／URL作成」「職種別チャット振り分け」の根拠とされ、
   6 ページの注釈では店舗／職種によって harutaka AI 面接とリクターに分岐するとされている。
   一方、現在の API は `job_code` を直接受け取り、それで求人を引いている
   （`services/external-api/app/services/job_candidates/main.py:90`）。**未決**（§4.1）。

### 1.1 保存先が無い項目がある

`temporary_ats_sessions`（ilink-frontend `prisma/schema.prisma:516`）が持つ事前登録用フィールドは
`registration_code` / `email` / `name` / `language` / `registration_type` のみで、
**性別・応募店舗・職種のカラムは無い**。
ilink-frontend の Prisma スキーマ全体を検索しても
`gender`、`storeCode` / `store_code` は **いずれも 0 件**である（2026-08-30 再確認）。

生年月日だけは `users.birth_date`（ilink-frontend `prisma/schema.prisma:18`）に存在するが、
事前登録の受け皿としては使われていない。

電話番号（`phoneNumber` / `phone_number`）も 0 件である。Phase A は電話番号を**永続化しない**ため、
保存先は [永続化フェーズ](./6-persistence.md) が用意する
（[永続化フェーズ §3.3](./6-persistence.md#33-連携項目の保存先)）。
**Phase C は残り 4 項目の保存先を決める**（§4.2）。永続化フェーズが別テーブル案（B）を採っていれば、Phase C はその器に相乗りできる。

マイグレーションは ilink-frontend 側が正であるため、スキーマ変更は ilink-frontend 先行になる
（[README §3.4](./README.md#34-マイグレーションは-ilink-frontend-側が正)）。

---

## 2. 事前登録で受けた値は、応募者レコードに転記されていない

提案資料は氏名・生年月日・性別・電話番号・メールアドレスの用途に「履歴書」「履歴書転記」を挙げている。
しかし現状、事前登録で受けた `email` / `name` は `temporary_ats_sessions` に留まり、`users` へ渡っていない。

AOL のログインレスセッション発行
（ilink-frontend `src/app/api/ats/aol/loginless/session/route.ts:44-58`）の `findOrCreateUser` は、
`{client_entry_id}@aol.loginless.com` を合成したメールアドレスで `users` を upsert し、
`nameKanji` / `nameKana` に**空文字を入れている**（同 :53-54）。事前登録時の氏名もメールアドレスも参照していない。

つまり **8 項目を受け取れるようにするだけでは「履歴書転記」は成立しない。**
受け口とは別に、**事前登録 → 応募者レコードへの転記経路**が要る。

転記先が採用フローの「基本情報の入力」（`/personal-info`。ilink-frontend
`src/libs/entry-movie-additional-answer.server.ts:601` のコメントに `flowStepType=personalInfo` として記載）なのか、
`users` なのかは**未確認**。未決（§4.2）。

---

## 3. 変更点と完了条件

### 3.1 前提条件

**[Phase A](./3-phase-a-sms.md) が完了していること。** 具体的には次が揃っていること。

- [ ] `JobCandidateCreateRequest` に `AdditionalInfo` の受け口が存在する（Phase A で 5 キーを宣言済み。`phone_number` のみ必須）。
      Phase C は 4 キーを必須へ格上げし、値の検証と保存を足す形になる
- [ ] `extra: "forbid"` の下で、仕様書どおりの 5 キー入りボディが 200 で通ることが確認できている

**[永続化フェーズ](./6-persistence.md) の完了は要らない。**
Phase C が足すマイグレーションは永続化フェーズのものと独立であるため、並行して進められる。
ただし保存先の器を永続化フェーズと揃えたい場合は、[永続化フェーズ §3.3](./6-persistence.md#33-連携項目の保存先) の決定を先に見ておくとよい（§4.2）。

[Phase B](./4-phase-b-email.md) とは**独立**であり、順序を入れ替えても、並行して進めてもよい。
ただし店舗・職種を SMS / メールの本文に載せたい場合は、**本番文面の決定（[永続化フェーズ §4.4](./6-persistence.md#44-本番文面)）が Phase C 完了後に再訪される**。

送信そのものを行わないため、**インフラ（[README §4.1](./README.md#41-インフラ)）には依存しない。**

あわせて未決 §4.1（応募店舗・職種と `job_code` の対応）に方針が出ていること。**これが出るまで Phase C は着手できない。**
リクオプ側の運用も未確定であるため（§4.1）、**外部への確認が最も長いリードタイムになる可能性が高い。先に投げる。**

### 3.2 変更点

§4.1 の決定によって規模が大きく変わる。以下は「リクオプが `job_code` を送り続ける」案（§4.1 の前者）を前提とした最小構成。

| # | リポジトリ | 変更 |
|---:|---|---|
| 1 | ilink | `services/external-api/app/api/v1/oauths/job_candidates.py`: `additional_info` に `birth_date` / `gender` / `store_code` / `job_type` を追加。値の妥当性検証（`gender` は `male`/`female`/`other`、`job_type` は `regular`/`rounder`/`short_term`、`birth_date` は `YYYY-MM-DD`） |
| 2 | ilink-frontend | `prisma/schema.prisma` ＋ マイグレーション: 4 項目（＋ §4.2 の決定次第で氏名カナ）の保存先を追加。電話番号は [永続化フェーズ](./6-persistence.md) が担当する |
| 3 | ilink | `services/external-api/app/models/temporary_ats_session.py`: 追加カラムに追随 |
| 4 | ilink | `create_pre_registered_candidate` で受けた値を保存 |
| 5 | ilink | （§4.1 が後者の場合）(`store_code`, `job_type`) → `job_code` の解決ロジックと対応表 |
| 6 | ilink-frontend | （§4.1 が後者の場合）対応表の器（新規テーブル）と、company-web からの管理手段 |
| 7 | ilink / ilink-frontend | （§4.2 の決定次第）事前登録 → 応募者レコードへの転記経路 |
| 8 | ilink | 仕様書 `.../recop/20260716_AI面接_外部連携API_登録.md` を実装に追随（氏名カナの扱いを含む） |
| 9 | ilink | （任意）SMS / メール本文に応募店舗・職種を差し込む。**SMS は 140 文字の再検証が要る**（[永続化フェーズ §4.4](./6-persistence.md#44-本番文面) の C 案は 32 文字コードでは超過する） |

### 3.3 完了条件と確認方法

確認手順は [Phase A §4.3](./3-phase-a-sms.md#42-完了条件と確認方法) と同じ流れで、ボディを**仕様書どおり**にする。

```bash
ACCESS_TOKEN="xxxxxxxx"
curl -X POST "https://developers.entry-interview.harutaka.jp/api/v1/oauths/job_candidates" \
  -H "Authorization: Bearer ${ACCESS_TOKEN}" \
  -H "Content-Type: application/json" \
  -d '{
    "client_entry_id": "test-recop-applicant-002",
    "job_code": "<job_code>",
    "email": "test@example.com",
    "name": "山田 太郎",
    "additional_info": {
      "phone_number": "090xxxxxxxx",
      "birth_date": "1998-04-01",
      "gender": "male",
      "store_code": "store001",
      "job_type": "regular"
    }
  }' | jq
```

**完了条件**

- [ ] 仕様書のリクエスト例（同ファイル :192-205）をそのまま送って `200` が返る
- [ ] `birth_date` / `gender` / `store_code` / `job_type` が DB に保存されている
- [ ] `gender` に `male`/`female`/`other` 以外、`job_type` に `regular`/`rounder`/`short_term` 以外、
      `birth_date` に `YYYY-MM-DD` 以外を渡すと `422` で弾かれる
- [ ] `additional_info` に未定義のキーを混ぜると `422` で弾かれる（`extra: "forbid"` が入れ子にも効いていること）
- [ ] 店舗・職種の組み合わせで、**harutaka AI 面接へ誘導される店舗／リクターへ誘導される店舗**が意図どおりに分かれる（§4.1 の決定に従う）
- [ ] （§4.1 が後者の場合）対応表に無い (`store_code`, `job_type`) を渡したときの挙動が定義どおりである（404 か、既定の `job_code` か）
- [ ] （§4.2 の決定次第）面接入場後、応募者レコードに氏名・生年月日・性別が転記されている
      （現状は `nameKanji` / `nameKana` が空文字。§2）
- [ ] （§3.2 の 9 を実施した場合）店舗名を含む SMS 本文が **140 文字を超えない**。
      店舗名は可変長のため、最長の店舗名で検証すること（[永続化フェーズ §4.4](./6-persistence.md#44-本番文面)）
- [ ] Phase A の完了条件が引き続き満たされている（**`additional_info` を送らない AOL 形式が 200 で通ること**を含む）
- [ ] （B・D・永続化フェーズが済んでいる場合）それぞれの完了条件も引き続き満たされている

---

## 4. Phase C をブロックする未決事項

### 4.1 応募店舗と職種と job_code の対応

**Phase C の着手をブロックする最大の未決。**

提案資料 6 ページは、店舗／職種によって harutaka AI 面接とリクターに分岐すると書き、
「リクターへの誘導URLの数」「リクオプでの現在の設定方法」「複数URLが存在する場合の運用の想定」を確認事項として挙げている。
つまり**資料の時点でリクオプ側の運用が未確定**である。

ilink 側で決めるべきは、**リクオプが `job_code` を送るのか、(`store_code`, `job_type`) から harutaka 側で `job_code` を解決するのか**。

| 案 | 内容 | 実装量 |
|---|---|---|
| 前者 | リクオプが `job_code` を送り続ける。`store_code` / `job_type` は記録用の付随情報になる | §3.2 の 1〜4・8 のみ |
| 後者 | (`store_code`, `job_type`) → `job_code` の対応表を harutaka 側に持つ。ilink-frontend の Prisma スキーマに `storeCode` / `store_code` は存在しないため（§1.1）、器の新設から始まる | §3.2 の 5・6 が加わる |

仕様書は `job_code` と `additional_info.store_code` / `job_type` を**両方必須**にしており、どちらの解釈とも読める。

**リクオプ側への確認が要る。外部依存でリードタイムが読めないため、Phase A の着手と同時に投げておく。**

### 4.2 8 項目の保存先と履歴書転記の経路

`additional_info` を実装すれば 8 項目は API に到達するが、そこから先が決まっていない。

- **保存先。** `temporary_ats_sessions` にカラムを足すのか、別テーブルにするのか。
  電話番号については [永続化フェーズ §3.3](./6-persistence.md#33-連携項目の保存先) が先に同じ選択をするため、器を揃えるかを決める
  （永続化フェーズの配信台帳には `destination` として載るが、それは配信の記録であって応募者情報ではない）
- **「履歴書転記」の転記先と転記の契機。** §2 のとおり、現状は事前登録の氏名・メールアドレスすら `users` に渡っていない。
  転記先が `/personal-info` の採用フローステップなのか `users` なのかは未確認
- **氏名のカナをどう受けるか**（§1 の 2）。`name` を分割するのか、`additional_info` にキーを足すのか。**仕様書の改訂を伴う**

なお、生年月日・性別を保存するなら **PII の保持期間とアクセス制御の検討**も要る
（[永続化フェーズ §4.7](./6-persistence.md#47-連携項目の保存先と-pii-の扱い) と同じ論点）。
