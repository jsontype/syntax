#!/usr/bin/env bash
# 事前チェック。失敗した段階で理由と依頼文を表示して exit 1 する（以降の処理に進まない）。
#   usage: preflight.sh                 # (1) gcloud 認証 (2) logging-platform BQ クエリ権限
#          preflight.sh <PROJECT_ID>    # (1)(2) に加えて (3) 対象 GCP のアラート閲覧権限
#          preflight.sh --alerts-only <PROJECT_ID>   # (3) だけ
set -uo pipefail
BQP=${LOGGING_BQ_PROJECT:-jsontyper-logging-platform-prod}
ONLY_ALERTS=0
if [[ "${1:-}" == "--alerts-only" ]]; then ONLY_ALERTS=1; shift; fi
PROJECT=${1:-}

ok()   { echo "  [OK]   $*"; }
fail() { echo "  [NG]   $*"; }

if [[ $ONLY_ALERTS -eq 0 ]]; then
  echo "== (1) gcloud コマンドの利用可否"
  if ! command -v gcloud >/dev/null 2>&1; then
    fail "gcloud コマンドが見つかりません。Google Cloud SDK をインストールしてください。"; exit 1
  fi
  ACCOUNT=$(gcloud auth list --filter=status:ACTIVE --format="value(account)" 2>/dev/null | head -1)
  if [[ -z "$ACCOUNT" ]] || ! gcloud auth print-access-token >/dev/null 2>&1; then
    fail "gcloud にログインしていません（有効なアカウントがありません）。"
    cat <<MSG
  次のコマンドでログインしてから再実行してください:
    gcloud auth login
  複数アカウントがある場合は使用アカウントを指定:
    gcloud config set account <your-account>@jsontyper.jp
MSG
    exit 1
  fi
  ok "gcloud 利用可（アカウント: $ACCOUNT）"

  echo "== (2) $BQP の BigQuery へのクエリ実行可否"
  BQ_ERR=$(bq query --project_id="$BQP" --use_legacy_sql=false --dry_run --format=none \
    "SELECT 1 FROM \`$BQP.logging_app.raw_logs\` WHERE event_timestamp >= TIMESTAMP_SUB(CURRENT_TIMESTAMP(), INTERVAL 1 DAY) LIMIT 1" 2>&1 >/dev/null)
  if [[ $? -ne 0 ]]; then
    fail "BigQuery（$BQP）へクエリを実行できません。"
    echo "  エラー: $(echo "$BQ_ERR" | grep -v '^$' | tail -2 | tr '\n' ' ')"
    cat <<MSG
  IDE に GCP: $BQP の BQ へのクエリ権限を付与してもらうように依頼してください。
    必要な IAM ロール:
      - roles/bigquery.user        （プロジェクト $BQP：クエリ Job の実行）
      - roles/bigquery.dataViewer  （データセット logging_app / logging_db / logging_audit：SELECT）
    ※ developer Google グループに付与済みのロールと同じ構成（jsontyper-logging-platform リポジトリ iam_group_developer_add）
MSG
    exit 1
  fi
  ok "BigQuery クエリ実行可（$BQP.logging_app.raw_logs に dry-run 成功）"
fi

if [[ -n "$PROJECT" ]]; then
  echo "== (3) 対象 GCP「$PROJECT」のアラート情報の取得可否"
  POL_ERR=$(gcloud alpha monitoring policies list --project="$PROJECT" --limit=1 --format="value(name)" 2>&1 >/dev/null)
  if [[ $? -ne 0 ]]; then
    fail "対象 GCP「$PROJECT」のアラートポリシーを取得できません。"
    echo "  エラー: $(echo "$POL_ERR" | grep -v '^$' | tail -2 | tr '\n' ' ')"
    cat <<MSG
  IDE に <$PROJECT> へのアラート閲覧権限を付与してもらうように依頼してください。
    必要な IAM ロール:
      - roles/monitoring.viewer  （プロジェクト $PROJECT：アラートポリシー一覧・メトリクス時系列の閲覧）
    ※ 発生回数の推定（Monitoring API timeSeries.list）にも同ロールが必要
MSG
    exit 1
  fi
  ok "アラートポリシー取得可（$PROJECT）"
fi
echo "preflight: すべて OK"
