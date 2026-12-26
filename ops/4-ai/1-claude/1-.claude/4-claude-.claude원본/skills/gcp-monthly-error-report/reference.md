# gcp-monthly-error-report リファレンス

確定情報のみを置く。推測は SKILL.md 側の手順で扱う。初回確定: 2026-09-16（harutaka-live-interview-prod / 2026-08 分）、事前チェック・モード判定追加: 2026-09-17。

## 0. 必要な権限（preflight.sh が確認する）

| 対象 | 用途 | IAM ロール | NG 時にユーザーへ出す依頼文 |
|---|---|---|---|
| ローカル gcloud | すべて | （ログイン）| `gcloud auth login` を実行してから再実行 |
| `jsontyper-logging-platform-prod` | BigQuery raw_logs へのクエリ | `roles/bigquery.user`（プロジェクト）+ `roles/bigquery.dataViewer`（logging_app / logging_db / logging_audit） | 「IDE に GCP: jsontyper-logging-platform-prod の BQ へのクエリ権限（roles/bigquery.user + roles/bigquery.dataViewer）を付与してもらうように依頼してください」 |
| 対象 GCP プロジェクト | アラートポリシー一覧・メトリクス時系列 | `roles/monitoring.viewer` | 「IDE に <対象GCP名> へのアラート閲覧権限（roles/monitoring.viewer）を付与してもらうように依頼してください」 |
| 対象 GCP プロジェクト（任意） | 30 日以内の前後行の深掘り・リビジョン一覧 | `roles/logging.viewer` / `roles/run.viewer` | 無くても集計は可能。深掘りだけ省く |

developer Google グループには logging-platform 側で `roles/bigquery.user` + `roles/bigquery.dataViewer` が付与済み
（jsontyper-logging-platform リポジトリ `iam_group_developer_add`）。個人で NG になる場合はグループ未所属を疑う。

## 0.1 集計モード

| MODE | 条件（`scripts/check_alert_mode.sh`） | 区分 | 発生回数 |
|---|---|---|---|
| alert | ログベース指標 `*_error_count` か `log_entry_count` を条件に持つポリシーが 1 つ以上 | A / B / C | 推定発報回数 |
| simple | 上記ポリシーが無い（アラート未整備） | S（監査ログ由来は C） | 発生日数 |

取得先はどちらのモードでも `jsontyper-logging-platform-prod` の BigQuery 固定。BigQuery に対象 PJ の行が無い場合は
Cloud Logging で代替せず、sink 未設定として停止・報告する。

## 1. データソース

| 目的 | 場所 | 備考 |
|---|---|---|
| Cloud Run svc/job のアプリログ | `jsontyper-logging-platform-prod.logging_app.raw_logs` | `gcp_pj_id` で絞る。PARTITION `event_timestamp` / CLUSTER `gcp_pj_id, service_name, severity`。severity>=INFO が入る |
| AlloyDB / Cloud SQL ログ | `jsontyper-logging-platform-prod.logging_db.raw_logs` | **`gcp_pj_id` が空**（2026-09-16 時点の ETL 仕様）。`JSON_VALUE(json_raw,'$.logName') LIKE 'projects/<PJ>/logs/%'` で絞る。service_name = instance_id |
| GCP 監査ログ（data_access / activity） | `jsontyper-logging-platform-prod.logging_audit.raw_logs` | `gcp_pj_id` で絞れる。GCS 403/404、Vertex AI 429/504、コンソール権限不足がここに出る |
| sink の自動作成テーブル | 同 dataset 内 `run_googleapis_com_stderr` 等 | raw_logs ETL の元。スキーマが日々変わり UNION で不一致を起こすので **raw_logs を使う** |
| 前後行の深掘り（集計には使わない） | `gcloud logging read --project=<PJ>` | `_Default` 保持 30 日。代替集計にも使わない（BigQuery 固定） |
| アラート定義 | `gcloud alpha monitoring policies list --project=<PJ> --format=json` | 45 ポリシー前後 |
| ログベース指標 | `gcloud logging metrics list --project=<PJ>` | `cr_<svc>_asia-northeast1_svc_error_count` / `cr_<job>_asia-northeast1_job_error_count`（severity>=ERROR） |
| 実受信履歴 | Cloud Run `alert-notifier-prod` の stderr `INFO:app.main:Received monitoring alert` | Pub/Sub チャネル経由。ポリシー名は無い。live-interview-prod は 2026-08-18 稼働開始 |

logging-platform に sink している PJ（2026-08 raw_logs 実績）: terras-entry-interview-prod / ilink-offerbox-prod /
harutaka-live-interview-prod / harutaka-workspace-prod / jsontyper-idp-platform-prod / ilink-mirai-prod / jsontyper-message-platform-prod。
ETL は JST 01:00 日次（preset 3）。当日分は翌日以降。

### 1.1 json_raw の主なパス（BigQuery JSON 型）

```sql
JSON_VALUE(json_raw,'$.textPayload')
TO_JSON_STRING(JSON_QUERY(json_raw,'$.jsonPayload'))          -- 無いときは文字列 "null"
JSON_VALUE(json_raw,'$.httpRequest.status') / '$.httpRequest.requestUrl' / '$.httpRequest.latency'
JSON_VALUE(json_raw,'$.resource.labels.revision_name') / '$.resource.labels.job_name' / '$.resource.labels.instance_id'
JSON_VALUE(json_raw,'$.logName')                               -- .../logs/run.googleapis.com%2Fstderr など
JSON_VALUE(json_raw,'$.protopayload_auditlog.methodName')
JSON_VALUE(json_raw,'$.protopayload_auditlog.authenticationInfo.principalEmail')
JSON_VALUE(json_raw,'$.protopayload_auditlog.status.code') / '$.protopayload_auditlog.status.message'
JSON_VALUE(json_raw,'$.protopayload_auditlog.resourceName')
JSON_VALUE(json_raw,'$.protopayload_auditlog.requestMetadata.callerSuppliedUserAgent')
```

jsonPayload は sink の自動スキーマ（全フィールドの和集合）なので `null` だらけ。アプリの本文は
`message` / `msg` / `error` / `exception`（Python traceback）に入る。

## 2. アラートの構成（live-interview-prod の例。他 PJ も同 Terraform モジュールで同型）

| 種別 | ポリシー名の型 | 条件 |
|---|---|---|
| ログ件数 | `[prod] Cloud Run/svc/<svc>@asia-northeast1 \| WARN \| ERROR logs count high` | ログベース指標 > 1 / 300s |
| ログ件数（DB） | `[prod] AlloyDB/<cluster>/<instance>@asia-northeast1 \| WARN \| ERROR logs count high` | `logging.googleapis.com/log_entry_count` severity ERROR/CRITICAL/ALERT/EMERGENCY > 10 / 300s |
| 5xx | `... \| 5xx rate high` | 5xx / 全リクエスト > 1% / 300s |
| リソース | `... \| CPU p95 high` / `Memory p95 high` / `p95 latency high` | 75% / 70% / 800ms |
| ジョブ | `[prod] Cloud Run/job/<job>@... \| Job failed executions` | failed > 0 |
| 疎通 | `<name>-uptime-check-... - Alert` | check_passed |

通知チャネル: Slack `#z_zen_live_interview_alert`、Pub/Sub `alert-notifier-prod`、PagerDuty `cloud-ace-bre`。

発報回数の推定（`scripts/eval_alert_policies.py`）: 条件の aggregation で `timeSeries.list` を取り、
threshold 超えが duration 分続いた区間を 1 インシデントとして数える。連続窓は 1 つに束ねるため
「5 分窓の超過回数」より少なくなる。DISTRIBUTION 指標（latency / utilization）は percentile aligner を
そのまま渡せる。ratio 条件（5xx）は denominatorFilter を別取得して割る。

**注意（2026-09-16 判明）**: AlloyDB の `ERROR logs count high` は `perSeriesAligner=ALIGN_COUNT` で
`log_entry_count` を集計している。ALIGN_COUNT は 5 分窓内の**データ点数**（1 分に 1 点 × severity 系列数）を数える
ため、ログが何百件出ても値は 10 前後にしかならず、実質ほとんど発報しない可能性が高い。`eval_alert_policies.py`
の結果でこの条件が 0 件でも「発報しなかった」と断定せず、ALIGN_SUM での再集計値を備考に書く。
逆に Cloud Run 側の `cr_*_error_count` は ALIGN_SUM（または ALIGN_DELTA）なので件数どおりに数えられる。

## 3. 既知パターン表（2026-08 harutaka-live-interview-prod で確定）

同じ署名が出たら原因・対策を再利用し、件数と日付だけ更新する。

| 署名（正規化後のメッセージ / 監査 methodName） | ソース | エラータイトル | 原因（確定） | 顧客影響 | 対策の骨子 |
|---|---|---|---|---|---|
| `Gemini GenAI OIDC モデルでの応答生成に失敗: ... 429 RESOURCE_EXHAUSTED` + requests 500 `/v1/harutaka-live-summary/generate` | ilink-ai-backend-prod | Gemini 2.5 Flash クォータ枯渇による面接サマリー生成失敗 | Vertex AI gemini-2.5-flash（asia-northeast1）の共有キャパシティ枯渇。asyncio.gather で複数ブロック並列要求 → 429 連鎖 → transient リトライ上限 | **有**（サマリー未生成。api-prod に `Summary generation max retries exceeded`） | Provisioned Throughput / global エンドポイント / バックオフ延長 / api-prod 側をジョブキュー化 |
| 同上 `504 DEADLINE_EXCEEDED`（requests latency ≒103s） | ilink-ai-backend-prod | Gemini 呼び出しタイムアウト | 長文入力（~70KB）で 100 秒タイムアウト超過 | **有** | タイムアウト/リトライ見直し、入力分割 |
| `AggregateError:` + 次行 `Failed to proxy https://o334526.ingest.us.sentry.io ... EHOSTUNREACH 34.160.81.0:443` + requests 500 `POST /monitoring` | web-prod | Sentry トンネル（/monitoring）の外部接続失敗 | VPC 経由外部通信で Sentry ingest に一時到達不能。IPv6 は常時 ENETUNREACH | なし（計測イベント欠落のみ） | 中継失敗を WARN + 204 に / Cloud NAT ログ確認 / トンネル廃止 |
| `Transcript regeneration background task failed` / `Summary generation max retries exceeded` / `iLink summary API connection failed for evaluation support` | api-prod | iLink サマリー API 連携失敗（上流 429/504 の波及） | ilink-ai-backend の 500 を受けた二次エラー | **有**（No.1 と同一） | 上流対策で解消。stdout/stderr 二重出力の整理 |
| `Client error '404 Not Found' for url '.../sora-trans-agent-prod.../api/v1/recovery/<N>'` | api-prod | 文字起こし再生成時に recovery API が 404 | sora-trans-agent 側に復旧対象データが無い | **有**（該当 history の再生成不可） | 404 を UI に明示、保持期間の整合 |
| `ConnectionResetError: [Errno 104]` + `connection was closed in the middle of operation` | api-prod | DB 接続リセットによる API 500 | AlloyDB Auth Proxy 経由の stale connection | なし（内部 API 1 回） | pool_pre_ping / pool_recycle |
| varlog `terminated: Application failed to start: The container may have exited abnormally.` | api-prod | コンテナ起動失敗 | コールドスタート時の異常終了（原因ログ無し） | ほぼ無し | 起動ログ追加、startup probe / min-instances |
| jsonPayload `message="hisui command failed"` stdout_tail `vpx_codec_decode() failed: error_code=5/7/2` | recording-composition-prod（job） | hisui 録画合成失敗 → ffmpeg 正規化後に再実行 | Sora 録画 WebM の破損フレーム・可変 fps。直後に `hisui first attempt failed, trying ffmpeg fallback` → 成功 | なし（数分遅延。Job failed executions 0） | 初回失敗を WARNING に格下げ、フォールバック後失敗のみ ERROR |
| `Failed to connect to database: ... 127.0.0.1 port 5432 Connection refused` | recording-composition-prod（job） | ジョブ起動時の DB 接続拒否 | Auth Proxy サイドカー起動前の接続レース | ほぼ無し | サイドカー依存順序、起動時リトライ |
| WARNING `Container terminated on signal 11` + 監査 `/Jobs.RunJob ... 0/1 tasks were a success` | sora-trans-agent-prod（job） | 文字起こしジョブの SIGSEGV | ネイティブライブラリのセグフォ | **有**（該当面接の文字起こし） | コアダンプ取得、依存固定、自動再実行 |
| postgres `duplicate key value violates unique constraint "uk_job_ilink_links_company_id_ilink_job_code"`（db=harutaka_workspace_prod） | AlloyDB prod | iLink 求人同期での一意制約違反バースト | harutaka-workspace-prod api-prod の `sync_ilink_jobs` 手動実行（リリース直後）が既存キーを再 INSERT | なし | ON CONFLICT DO NOTHING、リリース手順に明記 |
| postgres `duplicate key value violates unique constraint "ix_live_participants_connection_id_unique"`（db=harutaka_production） | AlloyDB prod | live_participants への重複 INSERT | Sora Webhook 重複配信を一意制約で弾く実装 | なし | ON CONFLICT DO NOTHING で DB ログ抑止 |
| postgres ALERT `FATAL: the database system is starting up`（db=alloydbadmin）+ `terminating walreceiver process` + `could not connect to the primary server`、月曜 00:00 JST 台 | AlloyDB prod | AlloyDB 定期メンテナンスによるプライマリ再起動 | maintenanceWindows SUNDAY 15:00 UTC の計画再起動（ユーザー操作の監査ログ無し） | なし（深夜 2 分） | メンテ由来を DB ログ件数アラートから除外、メンテ通知の Slack 連携 |
| postgres `column ... does not exist` / `syntax error at or near` with `user=app_readonly` | AlloyDB prod / readpool | BigQuery Federated Query からの SQL エラー | dbt / アドホッククエリのミス | なし | dbt 側修正、指標フィルタで user=app_readonly を除外 |
| 監査 `storage.buckets.get` by `sora-cloud-use@...`（UA MinIO） | GCS datalake | Sora Cloud 録画アップロード SA の権限不足 | MinIO の BucketExists に必要な `storage.buckets.get` 未付与 | なし | legacyBucketReader 付与 |
| 監査 `storage.objects.get` `No such object: .../app`（gcsfuse）/ `composed_<ID>.mp4` / `tmp/<ID>.wav` | GCS | 存在確認の 404（正常フロー） | stat の NotFound が data_access に ERROR で残る仕様 | なし | 対応不要。集計フィルタで除外 |
| 監査 `storage.objects.list` Anonymous（UA Palo Alto Networks） | GCS datalake | 外部スキャナの匿名アクセス拒否 | 公開バケット探索 | なし | 対応不要 |
| 監査 cloudquotas / storagetransfer / errorreporting / databasecenter `Permission ... denied`（principal 無し） | 各 API | コンソール操作時の権限不足 | 閲覧者ロールでの画面表示 | なし | 必要ならロール追加 |
| 監査 `Docker-HeadBlob generic::not_found` / `GenerateIdToken ... getOpenIdToken denied`（cloudbuild-sa） | Artifact Registry / IAM | リリース時のビルド関連エラー | HeadBlob はレイヤー確認の正常挙動、ID トークンは権限不足 | なし | 使うなら openIdTokenCreator 付与 |

## 4. 深掘りコマンド（30 日以内）

```bash
# 前後行（±1 分）: 例 web-prod の AggregateError の直後の行を読む
gcloud logging read 'resource.type="cloud_run_revision" AND resource.labels.service_name="web-prod"
  AND timestamp>="2026-08-25T01:30:00Z" AND timestamp<"2026-08-25T01:31:30Z" AND NOT logName:"requests"' \
  --project=<PJ> --format=json --limit=300

# リリース時刻との相関
gcloud run revisions list --service=<svc> --region=asia-northeast1 --project=<PJ> \
  --format="table(metadata.name,metadata.creationTimestamp)"

# ジョブ実行の成否
gcloud run jobs executions list --job=<job> --region=asia-northeast1 --project=<PJ> \
  --format="csv(metadata.name,metadata.creationTimestamp,status.succeededCount,status.failedCount)"

# 別 PJ の同時刻ログ（AlloyDB 共有の workspace など）
gcloud logging read 'timestamp>="..." AND timestamp<"..." AND severity>=WARNING' --project=harutaka-workspace-prod --format=json --limit=100
```

## 5. 過去の出力

| 対象 | 出力 | 行数 |
|---|---|---|
| harutaka-live-interview-prod / 2026-08 | `/home/kenta_oba_jsontyper_jp/チェック用フォルダ/harutaka-live-interview-prod_エラー月次集約_202608.csv` | 23（A:14 / B:4 / C:5、顧客影響「有」5） |
