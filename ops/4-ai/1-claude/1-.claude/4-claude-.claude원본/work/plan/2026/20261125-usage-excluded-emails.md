# AI面接実施者数から除外するメールアドレス 実装計画

作成日: 2026-11-25
最終更新: 2026-11-26
ステータス: 完了（release/20261202 に入り、各環境に migration 適用済み）

## このファイルの役割

- workspace に返す AI面接実施者数から、企業ごとに登録したメールアドレスで受験した応募者を除外する機能の設計と実装 TODO を置く。
- 正本は ilink。ilink-frontend の変更（migration）は TODO にリポジトリ名と PR を書く。
- 手本にする既存実装: 企業ごとのメールアドレス ブラックリスト（[`plan/2026/20261016-company-email-blacklist.md`](20261016-company-email-blacklist.md)）。

## 概要

- 対象: `GET /api/companies/[companyCode]/ai-interview-usage`（集計は `services/company-web/src/libs/ai-interview-usage.server.ts`）。workspace が企業の AI面接実施者数を取得する。
- 企業の担当者が自分の個人メールアドレスでデモ受験すると、実施者数に数えられてしまう。これを企業ごとに登録したメールアドレスで除外する。

## 設計

### 決定事項

| 項目 | 決定 |
| --- | --- |
| 登録の単位 | メールアドレス単位のみ。ドメインでは登録しない |
| 照合 | ブラックリストと同じ照合キー（`email_key`）で比べる。小文字化・`+` 以降の除去・Gmail（`gmail.com` / `googlemail.com`）のローカル部の `.` 除去 |
| 登録・削除できる人 | JSONTYPER のみ。`canManageCompanyRegistration`（SUPER_ADMIN か特権ログイン中） |
| 画面 | 企業設定画面 `/companies/[companyCode]/edit`（access_code 付き、`components/contents/company-edit`）に欄を足す |
| 効く環境 | 各環境の DB に登録したものがその環境で効く。本番に限定しない |
| 効き目 | 実施者数の集計だけ。企業画面の一覧などの表示は変えない |
| 一覧の表示 | メールアドレスとメモだけ。登録日時・登録者は出さない（`created_by_*` / `created_at` は DB に残し、監査用） |
| 既存のドメイン除外 | `configs/ai-interview-usage` のドメイン除外（本番のみ）はそのまま残し、今回の除外と併用する |

### テーブル `company_usage_excluded_emails`（モデル `CompanyUsageExcludedEmail`）

`company_blacklist_emails` と同じ形にする。Company 側のリレーション名は `usageExcludedEmails`。migration は ilink-frontend で作り、ilink はスキーマ同期で取り込む。

| 列 | 型 | 内容 |
| --- | --- | --- |
| `id` | varchar(191) | uuid |
| `company_id` | varchar(191) | `companies.id` |
| `email` | varchar(255) | 登録したとおりのメールアドレス（表示用） |
| `email_key` | varchar(255) | 照合キー（ブラックリストと同じ正規化） |
| `memo` | text, null 可 | メモ |
| `created_by_uid` | varchar(128) | 登録した人の uid |
| `created_by_email` | varchar(255) | 登録した人のメールアドレス |
| `created_at` | timestamptz | 登録日時 |
| `deleted_at` | timestamptz, null 可 | 論理削除 |

- 有効な行（`deleted_at IS NULL`）に限った `(company_id, email_key)` の partial unique index `company_usage_excluded_emails_company_id_email_key_active_key` を raw SQL で作る（ブラックリストと同じ方式）。
- 検索用に通常の index `(company_id, email_key)` を置く。
- `email_key` はブラックリストの照合キー（`services/company-web/src/utils/company-blacklist/email-key.ts` の `toBlacklistEmailKey`）と同じ正規化で作る。小文字化・`+` 以降の除去・Gmail のローカル部の `.` 除去。

### API

| メソッド | パス | 内容 |
| --- | --- | --- |
| GET | `/api/companies/[companyCode]/usage-excluded-emails` | 有効な登録を新しい順に返す |
| POST | 同上 | メールアドレスを追加する。照合キーが同じ有効な登録があるものは追加しない |
| DELETE | `/api/companies/[companyCode]/usage-excluded-emails/[id]` | 論理削除する |

- 権限は route で `canManageCompanyRegistration(session.role, session.isPrivilegedLogin)` を見る。特権ログインは level で表せないため、`API_CAPABILITY_RULES` ではなく `PATCH /api/companies/[companyCode]` と同じく route 内で判定する。
- `withAuditLog` で包む。POST はボディにメールアドレス（個人情報）が入るため `skipBodyParams: true`。
- 配置は `services/company-web/src/libs/README.md` に従う。行の読み書き（サーバー）は `libs/resources/company-usage-excluded-emails/company-usage-excluded-emails.server.ts`、画面から API を呼ぶ処理（ブラウザ）は `libs/company-usage-excluded-emails.ts`（`libs/company-blacklist.ts` と同じ置き方）。

### 集計での除外

- `ai-interview-usage.server.ts` で、その企業の有効な登録の `email_key`（`findCompanyUsageExcludedEmailKeys`）に、応募者（`users.email`）の照合キーが一致する受験を数えない。
- 応募者側も登録時と同じ正規化で照合キーにしてから比べる。`users.email` そのものとの比較（`mode: 'insensitive'` を含む）では `+` 付きや Gmail の `.` 違いが漏れる。
  - Prisma の where では正規化した値と比べられないため、受験の取得時に `users.email` も取り、アプリ側で `toBlacklistEmailKey` に通して除く。
- 既存の `getFilteredEmailDomainCondition`・`getUsageExcludedEmailDomainCondition` は where に残し、その結果からさらに除く。

## PR の分け方

| 順 | リポジトリ | 内容 | PR | 状態 |
| --- | --- | --- | --- | --- |
| 1 | ilink | 計画メモ（本ファイル） | [#3882](https://github.com/jsontyper/ilink/pull/3882) | release/20261202 にマージ済み |
| 2 | ilink | 企業設定画面に欄の枠だけ | [#3883](https://github.com/jsontyper/ilink/pull/3883) | クローズ。中身は [#3891](https://github.com/jsontyper/ilink/pull/3891) で release/20261202 に取り込み済み |
| 3 | ilink-frontend | migration（テーブル・partial unique・index） | [ilink-frontend#6427](https://github.com/jsontyper/ilink-frontend/pull/6427) | main にマージ済み（release/20261202 にも反映） |
| 4 | ilink | スキーマ同期 | [#3887](https://github.com/jsontyper/ilink/pull/3887) | release/20261202 にマージ済み |
| 5a | ilink | resources lib（一覧・追加・論理削除） | [#3888](https://github.com/jsontyper/ilink/pull/3888) | release/20261202 にマージ済み |
| 5b | ilink | 一覧・登録・削除 API（権限・監査ログ） | [#3889](https://github.com/jsontyper/ilink/pull/3889) | release/20261202 にマージ済み |
| 6a | ilink | 画面から API を呼ぶ処理 | [#3890](https://github.com/jsontyper/ilink/pull/3890) | release/20261202 にマージ済み |
| 6b | ilink | 欄に登録済みの一覧を表示 | [#3891](https://github.com/jsontyper/ilink/pull/3891) | release/20261202 にマージ済み |
| 6c | ilink | 追加のモーダル・削除の確認のモーダル | [#3892](https://github.com/jsontyper/ilink/pull/3892) | release/20261202 にマージ済み |
| 7 | ilink | 集計で除外する | [#3893](https://github.com/jsontyper/ilink/pull/3893) | release/20261202 にマージ済み |

- 3 の migration は各環境に適用済み。

## TODO

### 1. 計画メモ（ilink）
- [x] 本ファイルを追加

### 2. 欄の枠（ilink）
- [x] `canManageCompanyRegistration` のときだけ企業設定画面に欄を出す（page で session から判定して props で渡す。コンポーネントは `components/features/company-usage-excluded-emails` の `CompanyUsageExcludedEmails`）
- [x] 見出し・説明文・空状態・「追加」ボタン
- [x] stories

### 3. migration（ilink-frontend）
- [x] `company_usage_excluded_emails` を追加（モデル `CompanyUsageExcludedEmail`、Company のリレーション `usageExcludedEmails`）
- [x] partial unique `company_usage_excluded_emails_company_id_email_key_active_key`（`(company_id, email_key) WHERE deleted_at IS NULL`）を raw SQL で追加
- [x] index `(company_id, email_key)`
- [x] ilink-frontend の release/20261202 に入れ、各環境に migration を当てる

### 4. スキーマ同期（ilink）
- [x] schema-sync skill で schema を取り込む

### 5. lib と API（ilink）
- [x] resources lib（一覧・追加・論理削除）と単体テスト。`email_key` は `toBlacklistEmailKey` で作る
- [x] GET / POST `usage-excluded-emails`、DELETE `usage-excluded-emails/[id]`
- [x] route で `canManageCompanyRegistration` を判定
- [x] `AUDIT_LOG` に定義を足し、`withAuditLog` で包む

### 6. 画面の登録・削除（ilink）
- [x] 一覧の取得と表示（列はメールアドレス・メモ・削除ボタン。登録日時・登録者は出さない）
- [x] 追加（メールアドレスとメモ）・削除の確認
- [x] 「追加」ボタンを押せるようにする

### 7. 集計で除外（ilink）
- [x] `ai-interview-usage.server.ts` に除外条件を足す
- [x] テスト（大文字小文字違い・`+` 付き・Gmail の `.` 違いでも一致・論理削除した登録は効かない・他社の登録は効かない）

## 今回やらないこと

- workspace に登録された管理者（members）のメールアドレスの除外。workspace が呼び出し時に管理者のメールアドレスを渡し、iLink が今回と同じ除外条件に合流させる想定。API の受け口の形は workspace と合わせて決める。
