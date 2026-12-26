# 企業ごとのメールアドレス ブラックリスト 実装計画

作成日: 2026-10-16
最終更新: 2026-10-17
ステータス: 計画中

## このファイルの役割

- 要件・仕様・決定事項は [`docs/20261016-company-email-blacklist-requirements.md`](../../../../docs/20261016-company-email-blacklist-requirements.md) を正とする。
- 本書は docs に載せない実装の進め方（PR の分け方・順序）と進捗を置く。

## PR の分け方

| 順 | リポジトリ | 内容 |
| --- | --- | --- |
| 1 | ilink-frontend | ifr [#5899](https://github.com/jsontyper/ilink-frontend/pull/5899)：migration（`company_blacklist_emails` / `company_blacklist_block_logs` と部分 unique・index） |
| 2 | ilink | schema の同期、照合キーと判定・記録の libs、company-web の API 4 本 |
| 3 | ilink | ブラックリストの画面（メールアドレス・追加モーダル・ブロックした記録）。リンクは置かない |
| 4 | ilink | 担当者の「新規応募者登録」と internal API（workspace からの応募者登録）の照合 |
| 5 | ilink-frontend | 公開応募 `/ov/`・招待のメール登録 `/i/`・ログインして応募・応募の行を足す入口の照合（応募者向けの文言は足さない） |
| 6 | ilink（external-api） | AOL の候補者登録 `POST /api/v1/oauths/job_candidates` の照合と 409 の応答 |

- 2 以降は 1 の migration が適用されてから。
- 2〜6 は本番に出る変更なので、base は `release/YYYYMMDD`（列車は着手時に決める）。

## TODO

### 1. migration（ilink-frontend）
- [ ] テーブル 2 枚を追加
- [ ] 部分 unique `(company_id, email_key) WHERE deleted_at IS NULL` を raw SQL で追加
- [ ] index `(company_id, created_at)`・`(blacklist_email_id, created_at)`・`(company_id, email_key)` を追加

### 2. schema 同期・libs・API（ilink）
- [ ] schema-sync skill で schema を取り込む
- [ ] 照合キーを作る関数と単体テスト（大文字小文字・`+` 拡張・Gmail のドットと googlemail.com）
- [ ] 判定と記録の lib（記録の失敗では判定を失敗させない・読み取り失敗は登録も失敗）
- [ ] GET / POST `blacklist-emails`、DELETE `blacklist-emails/[id]`、GET `blacklist-block-logs`
- [ ] `API_CAPABILITY_RULES` に HR_MANAGER の行（GET を含む）
- [ ] POST / DELETE を `withAuditLog` で包む

### 3. 画面（ilink）
- [ ] `/companies/[companyCode]/blacklist` のタブ 2 つと追加モーダル
- [ ] 導線を置かないことを確認

### 4. 担当者登録・internal API（ilink）
- [ ] 新規応募者登録で 409「このメールアドレスは登録できません」
- [ ] internal API の応募者登録で 409 `{ error: "blocked_email" }`
- [ ] workspace 側と 409 の扱いを合わせる

### 5. 応募者側の入口（ilink-frontend）
- [ ] `/ov/`: 受付応答のまま、メールを送らない
- [ ] `/i/`・ログインして応募: いまのログイン失敗と同じ表示
- [ ] ログイン済みで応募の行を足す入口

### 6. AOL（external-api）
- [ ] 候補者登録で 409 の業務エラー
- [ ] AOL へ新しい応答として連絡
