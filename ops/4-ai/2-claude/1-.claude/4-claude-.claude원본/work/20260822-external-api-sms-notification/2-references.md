# 参照資料と裏取りの記録

[← README](./README.md)

## 1. 参照先

### 配信基盤（Message Platform）

| 内容 | 参照先 |
|---|---|
| 基盤の利用条件（共通） | `jsontyper-message-platform/docs/00_利用ガイド/U001_共通事項.md` |
| メール送信の制約 | `jsontyper-message-platform/docs/00_利用ガイド/U002_メール送信.md` |
| SMS 送信の制約 | `jsontyper-message-platform/docs/00_利用ガイド/U003_SMS送信.md` |
| 認証認可の詳細 | `jsontyper-message-platform/docs/01_導入ガイド/G002_認証認可.md` |
| 環境・ドメイン構成 | `jsontyper-message-platform/docs/01_導入ガイド/G003_環境構成.md` |
| SMS 送信 API 仕様 | `jsontyper-message-platform/docs/03_システム詳細/api/endpoints/002-sms-send.md` |
| メール送信 API 仕様 | `jsontyper-message-platform/docs/03_システム詳細/api/endpoints/001-mail-send.md` |
| 配信結果取得 API 仕様 | `jsontyper-message-platform/docs/03_システム詳細/api/endpoints/003-delivery-get.md` |

### 業務要件・API 仕様

| 内容 | 参照先 |
|---|---|
| 業務要件（連携項目・業務フロー） | wing-frontend `docs/requirements/custom/20260723-customer-a/ap-ai-interviewer-proposal.md` |
| 応募者事前登録の仕様書（サンプル社C様向け） | `services/external-api/docs/api-spec/partner-c/20260716_AI面接_外部連携API_登録.md` |

### 動作確認の手順

| 内容 | 参照先 |
|---|---|
| 事前登録 → 面接までの通し確認手順（トークン取得・`POST /job_candidates` の curl・入場） | wing-frontend `docs/ats/aol/integration-check-guide.md` |
| 求人（Jobs）側の確認 | wing-frontend `docs/ats/aol/integration-check-guide-2.md` |
| 社内 QA 向け動作確認ガイド | wing-frontend `docs/ats/aol/qa-check-guide.md` |
| ブラウザ用の擬似入場ツール（`POST /aol` のフォーム） | wing-frontend `docs/ats/aol/aol-test.html` |

> **注意**: `integration-check-guide.md` の API パスは `/api/v1/oauth/...`（単数形）で書かれているが、
> 実装のルーターは `/api/v1/oauths/...`（**複数形**）である（`services/external-api/app/main.py:141`）。
> ガイドどおりに叩くと 404 になる。各 Phase の確認手順では複数形を使うこと。

---

## 2. 記述の裏取り 2026-08-30

初版は 2026-08-22 時点の調査である。その後リポジトリが動いている可能性があるため、
ファイルパス・行番号・「0 件」といった検証結果をサンプリングで再確認した。

| 初版の記述 | 結果 |
|---|---|
| `job_candidates.py:71` `create_job_candidate` / `:39-47` スキーマ / `:47` `extra: forbid` / `:96` `ats_integration = "aol"` | 一致 |
| `services/job_candidates/main.py:59` / `:96-104` 冪等 / `:276` コード生成（32 文字）/ `:281` `_generate_interview_url` | 一致 |
| `src/app/(ats)/aol/route.ts:21` が POST のみで GET ハンドラを持たない | 一致 |
| `services/company-web/prisma/schema.prisma:61` `Company` / `:510` `TemporaryAtsSession` / `:532` `@@index([registrationCode])` | 一致 |
| Prisma に `phoneNumber` / `phone_number` は 0 件 | 一致（`gender`・`store_code` も 0 件であることを追加確認） |
| wing-frontend `src/` に `registrationCode` / `registration_code` の参照は 0 件 | 一致 |
| `registration_code` に実 DB の UNIQUE 制約が無い | 一致（マイグレーションでも通常インデックスのみ） |
| `APP_URL` は 39 文字 | 一致（`services/external-api/app/core/settings.py:38` の既定値） |
| `/loginless?...` の URL 例が 138 文字 / コード長別の文字数表 | 一致（再計算で確認） |
| `httpx` が `services/external-api/requirements.txt` にある | 一致（`httpx==0.28.1`。`google-auth` は無し） |
| `.github/workflows/api-test.yaml:47-49` がテストをスキップしている | 一致 |
| external-api の Terraform が本リポジトリに無い / `cloudbuild.yaml` が VPC 設定を指定していない | 一致 |
| Message Platform 利用ガイド由来の制約（U001 / U002 / U003） | 照合し一致。`tenant_id` に `company_code` を渡す点は `03_システム詳細/api/endpoints/002-sms-send.md:27` に記載あり |

初版の記述で古くなっていたものは無かった。不足していたのは、**仕様書の `additional_info` が
`phone_number` 単独ではなく 5 キーである**点と、**レスポンスにも仕様書とのズレがある**点の 2 つ
（いずれも [Phase C §1](./7-phase-c-additional-info.md#1-連携-8-項目の現在地) と
[README §3.2](./README.md#32-仕様書どおりのボディは現状-422-で拒否される) に反映済み）。

### wing-frontend PR #5307 由来（2026-08-30 追加）

| 記述 | 根拠 |
|---|---|
| ATS 種別の定数は 5 つのみで `partner-c` が無い | wing-frontend `src/types/ats-integration.ts:5-9` |
| `src/app/(ats)/partner-c` が存在しない | wing-frontend `src/app/(ats)/`（`aol` / `i-web` / `kanrikun` / `rpm` / `sonar` / `test`） |
| 未知の `ats_integration` は sonar のエンドポイントへ黙ってフォールバックする | wing-frontend `src/components/contents/loginless-entry/loginless-entry.tsx:28`・同 `:87` |

---

## 3. 基盤側の実測値（参考）

| チャネル | 実測 | 出所 |
|---|---|---|
| SMS: 送信 → `delivered` | 3.8〜11.9 秒（代表値 6.0 秒） | stg 実測 2026-07〜08・計 14 件（U003 §3.3） |
| SMS: 送信 → `failed` | 約 24 秒 | 同上 |
| メール | **実測なし** | U002 冒頭のとおり stg での QA 実測が未実施（2026-08-30 再確認時点でも同じ） |

メールの「`pending` は最大 72 時間続きうる」は SendGrid の公開仕様であり、基盤側の実測値ではない
（[Phase B §3.5](./4-phase-b-email.md#35-ポーリングの目安を-sms-から流用してはいけない)）。
