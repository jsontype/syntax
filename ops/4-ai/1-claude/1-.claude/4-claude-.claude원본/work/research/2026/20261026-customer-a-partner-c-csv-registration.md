# サンプル社87 サンプル社C CSV からの応募者登録 情報整理

作成日: 2026-10-26
最終更新: 2026-10-26
ステータス: 完了

## このファイルの役割

サンプル社87様がサンプル社C（ATS）から出力した応募者 CSV を、既存の応募者事前登録と同じように登録する件について、現状の事実を置く。判断・提案は置かない（論点と決定は [discussion](../../discussion/2026/20261026-customer-a-partner-c-csv-registration.md)、設計と TODO は [plan](../../plan/2026/20261026-customer-a-partner-c-csv-registration.md)）。

根拠は 2026-10-26 時点の `origin/release/20261215`（wing・wing-frontend とも）。

## 既存の応募者事前登録

- `POST /api/v1/oauths/job_candidates`（external-api）が JSON で 1 件ずつ受ける。ファイルを受ける口は external-api・company-web のどちらにも無い
- 項目は `client_entry_id` / `job_code` / `email` / `name` / `additional_info`（`phone_number` / `birth_date` / `gender` / `store_code` / `job_type`）/ `send_notification`（`services/external-api/app/api/v1/oauths/job_candidates.py:45-55`、`app/schemas/job_candidate.py`）
- 受験案内の SMS・メールは `send_notification=true` のときだけ送る。SMS の宛先は `additional_info.phone_number`（`app/services/job_candidates/main.py:192`）
- 同じ 企業 × ATS 種別 × `client_entry_id` が登録済みなら既存データを返す（冪等）
- 作るのは `temporary_ats_sessions` だけで、`job_applicants` は応募者が受検導線に入った時点で wing-frontend が作る
- `additional_info` の `phone_number` 以外は検証を通るだけで保存されない
- サンプル社C様向けの仕様書は `services/external-api/docs/api-spec/partner-c/20260716_AI面接_外部連携API_登録.md`

## ATS 種別 partner-c の有無

- external-api: 事前登録を受け付ける ATS 種別は `aol` だけ（`app/services/job_candidates/main.py:73-77` の `ALLOWED_PRE_REGISTRATION_ATS_INTEGRATIONS`）。それ以外の企業は 403
- company-web: `src/types/ats-integration.ts` に partner-c が無い
- wing-frontend: `src/types/ats-integration.ts` に partner-c が無い。受検入口 `src/app/(ats)/aol/route.ts`、セッション発行 `src/app/api/ats/aol/loginless/session/route.ts`（`loginless-entry.tsx:26` の対応表）、結果送信 `use-ats-integration.hook.ts:155`・`auto-submission.ts:539` の分岐がそれぞれ ATS 種別ごとにある
- wing-frontend `docs/ats/partner-c/partner-c-test.html` には「サンプル社C連携は未実装」「受検入口 `/partner-c` は存在しない」と書かれており、AOL の口を流用して検証する前提

## 募集と店舗・職種

- `jobs` に店舗・職種の列は無い（external-api `app/models/job.py`、Prisma schema）
- 店舗・職種と募集の対応を持つテーブルは無い
- 募集ラベルがある（`company_job_labels` が定義、`job_labels` が募集への付与、`job_label_logs` が履歴）。ラベル名は前後の空白を除いて保存し、削除されていない行で企業内一意（partial unique index `company_job_labels_company_id_name_active_key`）。付け外しは募集の編集画面
- external-api には募集ラベルのモデルが無い

## サンプル社Cの応募者 CSV（`.claude/logs/応募者CSV出力.csv` のサンプル）

- 文字コードは Shift_JIS（cp932）。ヘッダー 1 行＋14 行。全項目がダブルクォートで囲まれ、セル内に改行がある
- 75 列。登録に使える列: 管理番号・氏名・メールアドレス1・電話番号1・生年月日（`YYYY-MM-DD`）・性別（男性 等）・店舗（`9999 飾東店` の形）・職種
- 募集コードの列は無い
- 職種の値は「店舗スタッフ」「（ラウンダー）店舗スタッフ」の 2 種類。短期の表記はサンプルに無い
- 選考状況には「未対応」「不採用（12）面接キャンセル・連絡有」「登録NG」「店舗送付済」などが入る
- サンプルでは 14 行中 13 行の氏名が `*****`、メール・電話番号が空。本番の出力では入る（2026-10-26 ユーザー確認）
