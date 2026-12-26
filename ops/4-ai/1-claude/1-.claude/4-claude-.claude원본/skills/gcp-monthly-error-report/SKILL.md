---
name: gcp-monthly-error-report
description: >-
  GCP プロジェクトの月次エラー集約レポート（CSV）を作る。jsontyper-logging-platform-prod の
  BigQuery エクスポートから対象月の ERROR ログを全件取得し、Cloud Monitoring の
  アラート単位・同一原因ごとに「エラータイトル / 要約 / 顧客影響 / 原因 / 対策」を整理する。
  MANDATORY TRIGGERS: 「月次エラー集約」「エラーログの月次レポート」「◯月のERRORログを集計して」
  「アラート単位でエラーをまとめて」。
  DO NOT TRIGGER: 特定インシデントの単発調査（prod-error-triage / sentry-error-investigation）、
  harutaka-production-1（旧 GKE 系。本 skill は logging-platform に sink している大工事系 PJ 専用）。
effort: high
---

# GCP 月次エラー集約レポート（gcp-monthly-error-report）

対象 GCP プロジェクトの 1 か月分の ERROR ログを、**発報するアラート（Cloud Monitoring ポリシー）単位 →
同一原因ごと** に集約し、運用レビュー用の CSV を作成する skill。
初回実装は harutaka-live-interview-prod の 2026-08 分（`/home/kenta_oba_jsontyper_jp/チェック用フォルダ/`）。

> データソース・JSON パス・既知エラーパターン・CSV 仕様・必要 IAM の確定情報は [reference.md](./reference.md)。
> スクリプトは `scripts/`、行データの雛形は `templates/rows.example.json`（2 行）と
> `templates/rows.harutaka-live-interview-prod.202608.json`（2026-08 の完成版 23 行）。

## TRIGGER

- 起動: `/gcp-monthly-error-report` または「◯月のエラーログを集計して月次レポートにして」
- 引数付き: `/gcp-monthly-error-report harutaka-live-interview-prod 202608 /path/to/outdir`
  （3 つ揃っていれば Step 1 の質問は省略する。Step 0 の事前チェックは省略しない）
- SKIP: 1 件のエラーの深掘り（`prod-error-triage` / `sentry-error-investigation`）、
  コスト集計（`gcp-budget-monitoring`）

## Why

- Cloud Logging の `_Default` は **保持 30 日**。月次で全件を見るには logging-platform の
  BigQuery エクスポート（`jsontyper-logging-platform-prod`）が唯一の完全なソース。
  **集計の取得先はこの BigQuery に固定**（ユーザー指示 2026-09-16 / 09-17）。Cloud Logging は
  30 日以内の前後行の深掘りにだけ使い、集計には使わない
- 同じ原因のエラーが毎日発報して件数だけ膨らむため、「アラート単位 × 同一原因」で束ねないと
  レビューが回らない。ユーザーが読む単位は **発報したアラート** であって生ログではない
- 権限不足で途中停止すると調査が無駄になるため、**最初に gcloud / BigQuery / アラート閲覧の
  3 点を確認し、足りなければ依頼文を出して止まる**
- 可読性のため CSV の列順・並び順は固定（顧客影響「有」→ 優先度 高→中→低）

## ワークフロー

```text
Step 0  事前チェック(1)(2): gcloud 利用可否 → logging-platform BQ クエリ可否（NG なら依頼文を出して停止）
  ↓
Step 1  入力: 対象GCP（1〜8 の番号選択）/ 対象年月 / 出力先
  ↓
Step 2  事前チェック(3): 対象GCP のアラート閲覧可否（NG なら依頼文を出して停止）
        → OK なら集計モード判定: アラート発報で集計できる? ──Yes→ alert モード / ──No→ simple モード
  ↓
Step 3  データ取得（BigQuery 固定）: scripts/fetch_bq_errors.sh → app.json / db.json / audit.json
  ↓
Step 4  [alert モードのみ] 発報回数推定: scripts/eval_alert_policies.py（+ alert-notifier 受信時刻）
  ↓
Step 5  機械グルーピング: scripts/group_errors.py → groups.md / groups.json
  ↓
Step 6  原因分析（Claude）: グループ → アラート紐付け（alert）/ サービス×原因（simple）→ 原因・顧客影響・対策
  ↓
Step 7  rows.json 作成 → scripts/write_csv.py で検証付き CSV 出力
  ↓
Step 8  ユーザー報告（主要因・要確認事項・推定の注意）
```

### Step 0 — 事前チェック (1)(2)（必ず最初に実行。引数付き起動でも省略しない）

```bash
SKILL=.claude/skills/gcp-monthly-error-report
bash $SKILL/scripts/preflight.sh        # (1) gcloud (2) BigQuery
```

| # | 確認内容 | NG 時の動作（スクリプトが出力する。**そのまま表示して停止**） |
|---|---|---|
| (1) | gcloud が使えるか（アクティブアカウントとアクセストークン） | `gcloud auth login`（必要なら `gcloud config set account <account>`）を表示して停止 |
| (2) | `jsontyper-logging-platform-prod` の BigQuery にクエリできるか（`logging_app.raw_logs` へ dry-run） | 「IDE に GCP: jsontyper-logging-platform-prod の BQ へのクエリ権限（`roles/bigquery.user` + `roles/bigquery.dataViewer`）を付与してもらうように依頼してください」を表示して停止 |

停止した場合は、ユーザーが権限を得た後に **Step 0 からやり直す**。途中の Step から再開しない。

### Step 1 — 入力の収集（必須）

引数で 3 つ揃っていない場合、**チャットで次の番号付きリストを表示し、1 回の返答で 3 項目をもらう**
（AskUserQuestion は選択肢が 4 つまでのため、対象GCP の 8 択は番号選択で行う）。
勝手に「前月」「チェック用フォルダ」と決めない。

```text
■ 対象GCP を番号で選んでください
  1. live      (harutaka-live-interview-prod)
  2. idp       (jsontyper-idp-platform-prod)
  3. workspace (harutaka-workspace-prod)
  4. message   (jsontyper-message-platform-prod)
  5. mirai     (ilink-mirai-prod)
  6. offerbox  (ilink-offerbox-prod)
  7. terras    (terras-entry-interview-prod)
  8. その他    （GCP プロジェクト ID を自由記述）
■ 対象年月（YYYYMM）: 例 202608   ※前月なら <TZ=Asia/Tokyo で計算した実値> です
■ 出力先ディレクトリ: 既定 /home/kenta_oba_jsontyper_jp/チェック用フォルダ（Enter で既定）
```

- 1〜7 は括弧内のプロジェクト ID を対象にする。8 は入力された ID をそのまま使う
- 対象年月が **当月** の場合: ETL は JST 01:00 の日次なので前日分までしか揃わない旨を伝える
- 出力ファイル名は固定: `<対象GCP名>_エラー月次集約_<YYYYMM>.csv`（UTF-8 BOM 付き）。
  既存ファイルがある場合は上書き前に一言確認する

### Step 2 — 事前チェック (3) と集計モード判定

```bash
bash $SKILL/scripts/preflight.sh --alerts-only <PJ>     # (3) アラート閲覧権限
WORK=<scratchpad>/monthly-error-report/<PJ>_<YYYYMM>
bash $SKILL/scripts/check_alert_mode.sh <PJ> $WORK      # → policies.json / log_metrics.txt / MODE=alert|simple
```

| # | 確認内容 | NG 時の動作 |
|---|---|---|
| (3) | 対象 GCP のアラートポリシーを取得できるか | 「IDE に <対象GCP名> へのアラート閲覧権限（`roles/monitoring.viewer`）を付与してもらうように依頼してください」を表示して停止 |

権限が OK なら **集計モード** を決める（`check_alert_mode.sh` の最終行）:

| MODE | 判定 | 集計方法 |
|---|---|---|
| `alert` | ERROR ログ件数系のアラートポリシー（ログベース指標 `*_error_count` または `log_entry_count` を条件に持つ）が 1 つ以上ある | 現行のアラート単位集計（区分 A/B/C、Step 4 の発報推定あり） |
| `simple` | 上記ポリシーが無い（アラート未整備 PJ） | 単純な ERROR ログ集計。サービス × 同一原因で行を作り、区分は `S. ERRORログ集計（アラート未整備）`、アラート名は `―（アラート未整備）`、発生回数は **発生日数**。Step 4 は飛ばす |

権限 NG（(3) 失敗）は停止であり、simple モードへの切替ではない。simple は「権限はあるがアラートが無い」場合だけ。

### Step 3 — データ取得（BigQuery 固定）

```bash
bash $SKILL/scripts/fetch_bq_errors.sh <PJ> <YYYYMM> $WORK
```

生成物: `app.json`（Cloud Run svc/job の ERROR 以上）、`db.json`（AlloyDB/Cloud SQL の ERROR/ALERT）、
`audit.json`（監査ログ data_access/activity の ERROR）、`counts.txt`。
`logging_db.raw_logs` は `gcp_pj_id` が空のため `logName` で絞っている（reference.md 参照）。

`counts.txt` で `app` が 0 件なら、対象 PJ が logging-platform へ sink していない可能性が高い
（`gcloud logging sinks list --project=<PJ>` で確認）。**Cloud Logging での代替集計はしない**。
その旨をユーザーに伝えて停止し、sink 追加（`logging-sink-rollout` の知見）を提案する。

### Step 4 — 発報回数の推定（alert モードのみ）

```bash
python3 $SKILL/scripts/eval_alert_policies.py <PJ> <YYYYMM> $WORK/policies.json $WORK/policy_eval.json
```

- Cloud Monitoring に **発報履歴を返す API は無い**。各ポリシー条件（filter / aggregation / threshold /
  duration）を対象月の時系列に当て直して発報区間を推定する。CSV では「推定」であることを備考に残す
- `alert-notifier-<env>` Cloud Run がある PJ では、その stderr の `Received monitoring alert` 行の時刻が
  実受信履歴になる（ポリシー名は記録されない）。推定と突き合わせて日付の裏取りに使う
- ログ件数アラートの実体はログベース指標 `cr_<svc>_<region>_svc_error_count`（閾値 >1/5分）と
  AlloyDB の `log_entry_count`（>10/5分）。**閾値未達のグループは「発報 0」として区分 A に残す**
- スクリプトが `!! ALIGN_COUNT` 警告を出した条件は、実際にはログ件数を数えていない（reference.md §2）。
  その旨を該当行の対策・備考に書く

### Step 5 — 機械グルーピング

```bash
python3 $SKILL/scripts/group_errors.py $WORK      # → groups.md / groups.json
```

`groups.md` を読み、ソース × サービス × 正規化メッセージごとの件数・日別分布・サンプルを把握する。
数字（UUID / ULID / 数値 / タイムスタンプ）は `<N>` 等に丸めてあるので、同一原因の判定はここから始める。

### Step 6 — 原因分析（Claude の判断部分）

alert モードは **アラート単位 → 同一原因**、simple モードは **サービス → 同一原因** に束ね、行ごとに確定する。
判断材料の優先順:

1. [reference.md](./reference.md) の **既知パターン表** に一致するか（確定済みの原因を再利用）
2. `groups.md` のサンプル本文・例外の末尾行・HTTP ステータス/URL
3. **30 日以内なら** Cloud Logging で前後行を読む（`gcloud logging read` を ±1〜2 分の窓で。
   例: web-prod の `AggregateError` は次の行に `Failed to proxy https://...sentry.io ... EHOSTUNREACH` があった）
4. リリースとの相関: `gcloud run revisions list --service=<svc> --region=asia-northeast1 --project=<PJ>` の
   作成時刻と発生時刻を比べる
5. 別 PJ 起因の疑い（AlloyDB を共有する harutaka-workspace-prod など）は、その PJ の同時刻ログを 1 クエリだけ見る

探索は **1 グループにつき Cloud Logging 2 クエリまで**。それで特定できなければ「要確認」として
原因欄に仮説と確認方法を書き、止まらずに先へ進む。

顧客影響・優先度・区分の判定基準は下記「記載ルール」に従う。

### Step 7 — rows.json → CSV

`templates/rows.example.json` の形式で `$WORK/rows.json` を書き、検証付きで出力する。

```bash
python3 $SKILL/scripts/write_csv.py $WORK/rows.json "<出力先>/<PJ>_エラー月次集約_<YYYYMM>.csv"
```

`write_csv.py` は列順・並び順・整数チェック・優先度/区分の値域を検証し、No を採番し直す。
検証エラーが出たら rows.json を直して再実行する（CSV を手で直さない）。

### Step 8 — 報告

チャットには次だけを書く（CSV の内容を全部繰り返さない）:

- 出力パスと行数、区分別の件数、集計モード（alert / simple）
- 顧客影響「有」の行の 1 行要約
- 発生回数が推定である旨と、「要確認」を付けた行
- BigQuery に無い期間・ETL 未反映（当月分）があればその範囲

## 記載ルール（CSV の各列）

列順は固定（`write_csv.py` が強制）:
`No / 優先度 / 顧客影響有無 / 発生回数 / エラータイトル / 要約 / 顧客影響詳細 / 対象リソース / 原因 / 対策 / 初回発生日（JST）/ 区分 / アラート名（Cloud Monitoring ポリシー）/ 備考/根拠`

| 列 | ルール |
|---|---|
| 優先度 | `高` / `中` / `低` の 3 値のみ。高 = 顧客影響が継続的 or 運用ノイズ最大（毎日発報）。中 = 顧客影響あり単発 or 恒常ノイズ。低 = 影響なし・単発・要確認 |
| 顧客影響有無 | 実際にエンドユーザー/顧客企業の機能・データに影響した（サマリー未生成、文字起こし失敗、再生成失敗 等）なら `有`、それ以外は **空欄**。数分の遅延・内部 API の 1 回失敗・ログ欠落は空欄 |
| 発生回数 | **整数のみ**（ソート可能に）。alert モード = 集約後の推定発報回数（範囲推定なら上限値、注記は備考へ。閾値未達は `0`、区分 C は `0`）。simple モード = 発生日数 |
| エラータイトル | 「何が」「どう失敗したか」を 1 行。エラー文字列・エラーコードを括弧で添える |
| 要約 | 発生の仕組みを 2〜3 文。時間帯・件数の集中があれば書く |
| 顧客影響詳細 | 影響を受けた機能・対象（tenant / interview_id / history_id 等が分かれば書く）。「なし（理由）」も明記 |
| 対象リソース | `Cloud Run: <svc>` / `Cloud Run Job: <job>` / `AlloyDB: <instance>（DB: <db>）` / `GCS: <bucket>` |
| 原因 | 確定した根本原因。未確定なら「〜の疑い」と確認方法 |
| 対策 | 番号付きで 2〜4 個。アラートの実効性（WARN 格下げ・二重発報整理・集計方法の誤り）も対策に含める |
| 初回発生日（JST） | `YYYY/MM/DD`。発生日の一覧は備考へ |
| 区分 | alert モード: `A. ログ件数アラート（発報）` / `A. ログ件数アラート（発報相当）` / `A. ログ件数アラート（閾値未達・参考）` / `B. メトリクスアラート（推定発報）` / `C. アラート対象外（監査ログ ERROR・参考）`。simple モード: `S. ERRORログ集計（アラート未整備）`（監査ログ由来は C のまま） |
| アラート名 | ポリシーの displayName をそのまま。区分 C は `―（監査ログのためアラート対象外）`、区分 S は `―（アラート未整備）` |
| 備考/根拠 | `発生回数: <注記>` / `ログ件数: <ソース別件数>` / `発生日: <一覧>` / 根拠となるログ文言・監査ログの methodName 等を ` / ` 区切りで |

並び順: 顧客影響「有」→ 優先度（高→中→低）→ 初回発生日。No はこの順で採番。

**他行への参照は No ではなくエラータイトル（短縮可）で書く**（例:「Gemini 429 行の対策で解消」）。
No は `write_csv.py` が並び替え後に採番し直すため、番号参照は行追加のたびにずれる。

## 既存 skill との関係

- `prod-error-triage` / `sentry-error-investigation` は単一エラーの深掘り。本 skill の Step 6 から委任してよい
- `gcp-budget-monitoring` と同じく「対象月をユーザーに確認してから動く」流儀に揃えている
- 対象 PJ が logging-platform に sink していない場合の sink 追加は `logging-sink-rollout` の知見（メモリ）を参照
