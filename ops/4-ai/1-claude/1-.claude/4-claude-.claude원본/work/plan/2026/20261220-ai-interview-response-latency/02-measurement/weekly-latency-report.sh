#!/usr/bin/env bash
#
# AI 面接の応答時間を週ごとに集計する。
#
# 使い方:
#   weekly-latency-report.sh                                     直前の週（月曜〜日曜、日本時間）
#   weekly-latency-report.sh --from 2026-12-07 --to 2026-12-20   期間を指定（1 週 1 行）
#   weekly-latency-report.sh --write                             baseline.md の表にも書く
#   weekly-latency-report.sh --dry-run                           SQL の検証だけ（読むデータ量を表示）
#
#   --from / --to は、その日を含む週（月曜〜日曜）に広げて集計する。
#   --write は、同じ週の行が表にあれば置き換え、なければ表の末尾に足す。
#   付けなければ、標準出力に Markdown の表の行を出すだけでファイルは変えない。
#   全体の表の「10 秒超」「20 秒超」は、件数と、その週の発話数に対する割合を「145（0.87%）」の形で出す。
#
# データ元:
#   受験画面が送る操作ログ（/api/action-logs → Cloud Logging → BigQuery の日次の表）。
#   action_type = 'vh-dialogue-event' の行を使う。
#
# 測る区間:
#   始点  user_speech_end    画面が「応募者の発話が終わった」と確定した時刻
#   終点  vh_speaking_start  画面が面接官の発話を始めた時刻
#   時刻はどちらも受験画面の時計（jsonPayload.metadata.timestamp）。
#   どの週に入れるかは、終点の行が Cloud Logging に届いた時刻（日本時間）で決める。
#
#   KPI の区間（言い終わり → 音が鳴る）より短い。始点・終点とも内側にずれている。
#   - 始点: 言い終わりの時刻も、音声認識の「発話終了の検知」の時刻も操作ログには無い。
#     面接ごとに取れる最も手前の時刻が user_speech_end。音声認識を使う画面では、
#     確定した文字起こしが届き、話し直しがないかを待ったあとに出る。
#     つまり「無音の判定」「① 確定した文字起こしを待つ」「② 話し直しがないか待つ」は入らない。
#   - 終点: 「⑦ 音が鳴り始める」（うなづきの動きが終わるのを待つ時間）は入らない。
#
# 数える対象:
#   全企業の面接の、応募者の発話に対する返答すべて（チュートリアルは除く）。
#   1 ターン = 面接官の発話 1 回（vh_speaking_start）と、その直前の応募者の発話。
#   前の面接官の発話からの間に user_speech_end が複数あれば（言い切っていないと
#   判定されて話し足した場合など）、最後の 1 つを始点にする。
#   同じ行が二重に届いたものは 1 件に数える。
#
# 数えないターン（件数は「集計から外した件数」に出す）:
#   始点なし        面接官の発話の前に user_speech_end が無い。冒頭の挨拶、最初の質問、
#                   応募者が何も話さないときの促しのほか、user_speech_end を送らない
#                   スマートフォン用の画面のターンがすべてここに入る
#   終点なし        応募者の発話のあと、面接官の発話が記録されていない（途中で離脱した面接など）
#   再読み込みあり  始点と終点の間で画面を読み込み直している（面接開始からの経過時間が巻き戻る）
#   負の値          終点が始点より前（端末の時計が途中で変わった場合）
#   長すぎる        MAX_VALID_SECONDS を超える。画面を裏に回した・端末がスリープしたなど、
#                   返答の待ちではない中断とみなす
#
# 内訳:
#   LLM のモデル別・プロンプトの版別
#                   操作ログにモデルも版も入っていないので出せない
#
# 環境変数（既定値は下の変数）:
#   LATENCY_BQ_PROJECT / LATENCY_BQ_DATASET / LATENCY_BQ_TABLE_PREFIX  操作ログの表の場所
#   LATENCY_BQ_BILLING_PROJECT                                         クエリを実行するプロジェクト
#   LATENCY_MAX_VALID_SECONDS                                          「長すぎる」の境目（秒）
#   LATENCY_BASELINE_FILE                                              --write の書き込み先

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

BQ_PROJECT="${LATENCY_BQ_PROJECT:-terras-entry-interview-prod}"
BQ_DATASET="${LATENCY_BQ_DATASET:-terras_entry_interview_action_logs}"
BQ_TABLE_PREFIX="${LATENCY_BQ_TABLE_PREFIX:-run_googleapis_com_stdout_}"
BQ_BILLING_PROJECT="${LATENCY_BQ_BILLING_PROJECT:-$BQ_PROJECT}"
MAX_VALID_SECONDS="${LATENCY_MAX_VALID_SECONDS:-120}"
BASELINE_FILE="${LATENCY_BASELINE_FILE:-$SCRIPT_DIR/baseline.md}"

from_date=""
to_date=""
should_write=false
is_dry_run=false

print_usage() {
  sed -n '2,14p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
}

fail() {
  echo "エラー: $*" >&2
  exit 1
}

while [ $# -gt 0 ]; do
  case "$1" in
    --from)
      [ $# -ge 2 ] || fail "--from に日付がありません"
      from_date="$2"
      shift 2
      ;;
    --to)
      [ $# -ge 2 ] || fail "--to に日付がありません"
      to_date="$2"
      shift 2
      ;;
    --write)
      should_write=true
      shift
      ;;
    --dry-run)
      is_dry_run=true
      shift
      ;;
    -h | --help)
      print_usage
      exit 0
      ;;
    *)
      fail "不明な引数: $1（--help で使い方を表示）"
      ;;
  esac
done

date_pattern='^[0-9]{4}-[0-9]{2}-[0-9]{2}$'
identifier_pattern='^[A-Za-z0-9_-]+$'

if [ -n "$from_date" ] || [ -n "$to_date" ]; then
  [ -n "$from_date" ] && [ -n "$to_date" ] || fail "--from と --to は両方指定してください"
  [[ "$from_date" =~ $date_pattern ]] || fail "--from は YYYY-MM-DD で指定してください: $from_date"
  [[ "$to_date" =~ $date_pattern ]] || fail "--to は YYYY-MM-DD で指定してください: $to_date"
  [[ ! "$from_date" > "$to_date" ]] || fail "--from が --to より後です"
  from_sql="DATE_TRUNC(DATE '$from_date', WEEK(MONDAY))"
  to_sql="DATE_ADD(DATE_TRUNC(DATE '$to_date', WEEK(MONDAY)), INTERVAL 6 DAY)"
else
  from_sql="DATE_SUB(DATE_TRUNC(CURRENT_DATE('Asia/Tokyo'), WEEK(MONDAY)), INTERVAL 7 DAY)"
  to_sql="DATE_SUB(DATE_TRUNC(CURRENT_DATE('Asia/Tokyo'), WEEK(MONDAY)), INTERVAL 1 DAY)"
fi

for identifier in "$BQ_PROJECT" "$BQ_DATASET" "$BQ_TABLE_PREFIX" "$BQ_BILLING_PROJECT"; do
  [[ "$identifier" =~ $identifier_pattern ]] || fail "表の場所に使えない文字があります: $identifier"
done
[[ "$MAX_VALID_SECONDS" =~ ^[0-9]+$ ]] || fail "LATENCY_MAX_VALID_SECONDS は整数で指定してください: $MAX_VALID_SECONDS"

command -v bq > /dev/null || fail "bq コマンドが見つかりません"

if $should_write && ! $is_dry_run; then
  [ -f "$BASELINE_FILE" ] || fail "書き込み先がありません: $BASELINE_FILE"
  grep -q '^|' "$BASELINE_FILE" || fail "書き込み先に表がありません: $BASELINE_FILE"
fi

# 結果は section, week, label と値の列を持つ 1 つの表で返す。
#   overall    全体（baseline.md の列）
#   excluded   集計から外した件数（label が理由、turn_count が件数）
IFS= read -r -d '' sql << 'SQL' || true
WITH
  raw_events AS (
    SELECT
      jsonPayload.metadata.session_id AS session_id,
      jsonPayload.metadata.event_type AS event_type,
      SAFE_CAST(jsonPayload.metadata.timestamp AS TIMESTAMP) AS client_at,
      SAFE_CAST(jsonPayload.metadata.interview_elapsed_ms AS FLOAT64) AS elapsed_ms,
      MIN(timestamp) AS received_at
    FROM `__PROJECT__.__DATASET__.__TABLE_PREFIX__*`
    WHERE
      _TABLE_SUFFIX BETWEEN FORMAT_DATE('%Y%m%d', DATE_SUB(__FROM__, INTERVAL 2 DAY))
        AND FORMAT_DATE('%Y%m%d', DATE_ADD(__TO__, INTERVAL 2 DAY))
      AND timestamp >= TIMESTAMP(DATE_SUB(__FROM__, INTERVAL 1 DAY), 'Asia/Tokyo')
      AND timestamp < TIMESTAMP(DATE_ADD(__TO__, INTERVAL 2 DAY), 'Asia/Tokyo')
      AND jsonPayload.type = 'user-action'
      AND jsonPayload.action_type = 'vh-dialogue-event'
      AND jsonPayload.metadata.event_type IN ('user_speech_end', 'vh_speaking_start')
      AND jsonPayload.metadata.session_id IS NOT NULL
      AND NOT REGEXP_CONTAINS(IFNULL(jsonPayload.path, ''), r'/tutorial(/|$)')
    GROUP BY session_id, event_type, client_at, elapsed_ms
  ),

  -- reply_index = その行より前にある面接官の発話の数。
  -- 同じ値の行が「前の面接官の発話のあと 〜 次の面接官の発話まで」の 1 ターンになる
  sequenced_events AS (
    SELECT
      *,
      IFNULL(
        COUNTIF(event_type = 'vh_speaking_start') OVER (
          PARTITION BY session_id
          ORDER BY client_at, IF(event_type = 'vh_speaking_start', 1, 0)
          ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING
        ),
        0
      ) AS reply_index
    FROM raw_events
    WHERE client_at IS NOT NULL
  ),

  events_with_start AS (
    SELECT
      *,
      MAX(IF(event_type = 'user_speech_end', client_at, NULL)) OVER (
        PARTITION BY session_id, reply_index
      ) AS start_at
    FROM sequenced_events
  ),

  turns AS (
    SELECT
      session_id,
      reply_index,
      ANY_VALUE(start_at) AS start_at,
      MAX(IF(event_type = 'user_speech_end' AND client_at = start_at, elapsed_ms, NULL)) AS start_elapsed_ms,
      MAX(IF(event_type = 'user_speech_end' AND client_at = start_at, received_at, NULL)) AS start_received_at,
      MAX(IF(event_type = 'vh_speaking_start', client_at, NULL)) AS end_at,
      MAX(IF(event_type = 'vh_speaking_start', elapsed_ms, NULL)) AS end_elapsed_ms,
      MAX(IF(event_type = 'vh_speaking_start', received_at, NULL)) AS end_received_at
    FROM events_with_start
    GROUP BY session_id, reply_index
  ),

  classified_turns AS (
    SELECT
      session_id,
      DATE(IFNULL(end_received_at, start_received_at), 'Asia/Tokyo') AS jst_date,
      TIMESTAMP_DIFF(end_at, start_at, MILLISECOND) / 1000 AS seconds,
      CASE
        WHEN start_at IS NULL THEN '始点なし'
        WHEN end_at IS NULL THEN '終点なし'
        WHEN end_elapsed_ms < start_elapsed_ms THEN '再読み込みあり'
        WHEN end_at < start_at THEN '負の値'
        WHEN TIMESTAMP_DIFF(end_at, start_at, MILLISECOND) > __MAX_VALID_SECONDS__ * 1000 THEN '長すぎる'
        ELSE 'ok'
      END AS status
    FROM turns
    WHERE start_at IS NOT NULL OR end_at IS NOT NULL
  ),

  turns_in_period AS (
    SELECT *, DATE_TRUNC(jst_date, WEEK(MONDAY)) AS week
    FROM classified_turns
    WHERE jst_date BETWEEN __FROM__ AND __TO__
  ),

  measured AS (
    SELECT 'overall' AS section, week, '' AS label, session_id, seconds
    FROM turns_in_period
    WHERE status = 'ok'
  ),

  measured_with_percentiles AS (
    SELECT
      *,
      PERCENTILE_CONT(seconds, 0.5) OVER (PARTITION BY section, week, label) AS p50,
      PERCENTILE_CONT(seconds, 0.9) OVER (PARTITION BY section, week, label) AS p90,
      PERCENTILE_CONT(seconds, 0.95) OVER (PARTITION BY section, week, label) AS p95,
      PERCENTILE_CONT(seconds, 0.99) OVER (PARTITION BY section, week, label) AS p99
    FROM measured
  )

SELECT
  section,
  FORMAT_DATE('%Y-%m-%d', week) AS week,
  label,
  COUNT(DISTINCT session_id) AS interview_count,
  COUNT(*) AS turn_count,
  FORMAT('%.2f', ANY_VALUE(p50)) AS p50,
  FORMAT('%.2f', ANY_VALUE(p90)) AS p90,
  FORMAT('%.2f', ANY_VALUE(p95)) AS p95,
  FORMAT('%.2f', ANY_VALUE(p99)) AS p99,
  FORMAT('%.2f', MAX(seconds)) AS max_seconds,
  COUNTIF(seconds > 10) AS over_10_count,
  COUNTIF(seconds > 20) AS over_20_count
FROM measured_with_percentiles
GROUP BY section, week, label
UNION ALL
SELECT
  'excluded' AS section,
  FORMAT_DATE('%Y-%m-%d', week) AS week,
  status AS label,
  COUNT(DISTINCT session_id) AS interview_count,
  COUNT(*) AS turn_count,
  '' AS p50,
  '' AS p90,
  '' AS p95,
  '' AS p99,
  '' AS max_seconds,
  0 AS over_10_count,
  0 AS over_20_count
FROM turns_in_period
WHERE status != 'ok'
GROUP BY week, status
ORDER BY section, week, label
SQL

sql="${sql//__PROJECT__/$BQ_PROJECT}"
sql="${sql//__DATASET__/$BQ_DATASET}"
sql="${sql//__TABLE_PREFIX__/$BQ_TABLE_PREFIX}"
sql="${sql//__FROM__/$from_sql}"
sql="${sql//__TO__/$to_sql}"
sql="${sql//__MAX_VALID_SECONDS__/$MAX_VALID_SECONDS}"

if $is_dry_run; then
  bq --project_id="$BQ_BILLING_PROJECT" query --use_legacy_sql=false --dry_run "$sql"
  exit 0
fi

work_dir="$(mktemp -d)"
trap 'rm -rf "$work_dir"' EXIT

result_csv="$work_dir/result.csv"
bq --quiet --format=csv --project_id="$BQ_BILLING_PROJECT" query \
  --use_legacy_sql=false --max_rows=100000 "$sql" > "$result_csv"

baseline_rows="$work_dir/baseline-rows.md"
excluded_rows="$work_dir/excluded-rows.md"

awk -F',' '
  function with_share(count, total) {
    return sprintf("%d（%.2f%%）", count, total > 0 ? count * 100 / total : 0)
  }
  NR > 1 && $1 == "overall" {
    printf "| %s | %s | %s | %s | %s | %s | %s | %s | %s | %s |\n",
      $2, $4, $5, $6, $7, $8, $9, $10, with_share($11, $5), with_share($12, $5)
  }
' "$result_csv" > "$baseline_rows"

awk -F',' 'NR > 1 && $1 == "excluded" {
  printf "| %s | %s | %s |\n", $2, $3, $5
}' "$result_csv" > "$excluded_rows"

echo "## 応答時間（全体） baseline.md"
echo "区間: user_speech_end → vh_speaking_start（秒）"
echo
echo "| 週（月曜） | 面接数 | 発話数 | 中央値 | 90% 点 | 95% 点 | 99% 点 | 最大 | 10 秒超 | 20 秒超 |"
echo "|---|---|---|---|---|---|---|---|---|---|"
cat "$baseline_rows"
echo
echo "## 集計から外した件数（${MAX_VALID_SECONDS} 秒を超えるものを「長すぎる」とした）"
echo
echo "| 週（月曜） | 理由 | 件数 |"
echo "|---|---|---|"
cat "$excluded_rows"

{
  echo
  echo "注意: LLM のモデル別（breakdown/llm-model.md）は、いまのログでは取れない（操作ログにモデルが入っていない）。"
  echo "注意: プロンプトの版別（breakdown/prompt-version.md）は、いまのログでは取れない（操作ログに版が入っていない）。"
} >&2

if [ ! -s "$baseline_rows" ]; then
  echo "注意: 期間内に集計できるターンがありませんでした。" >&2
  exit 0
fi

# 同じ週の行が表にあれば、その位置で新しい行に置き換える。なければ表の最後の行の直後に足す。
upsert_table_rows() {
  local target_file="$1"
  local rows_file="$2"
  local updated_file="$work_dir/updated.md"

  awk -v rows_file="$rows_file" '
    function week_of(row,   cells, week) {
      split(row, cells, "|")
      week = cells[2]
      gsub(/[ \t]/, "", week)
      return week
    }
    BEGIN {
      while ((getline row < rows_file) > 0) {
        new_rows[++new_count] = row
        new_row_weeks[new_count] = week_of(row)
        is_placed[week_of(row)] = 0
      }
    }
    {
      week = ($0 ~ /^\|/) ? week_of($0) : ""
      if (week != "" && (week in is_placed)) {
        if (is_placed[week] == 0) {
          for (i = 1; i <= new_count; i++) {
            if (new_row_weeks[i] == week) {
              lines[++line_count] = new_rows[i]
              last_table_line = line_count
            }
          }
          is_placed[week] = 1
        }
        next
      }
      lines[++line_count] = $0
      if ($0 ~ /^\|/) last_table_line = line_count
    }
    END {
      for (i = 1; i <= last_table_line; i++) print lines[i]
      for (i = 1; i <= new_count; i++) {
        if (is_placed[new_row_weeks[i]] == 0) print new_rows[i]
      }
      for (i = last_table_line + 1; i <= line_count; i++) print lines[i]
    }
  ' "$target_file" > "$updated_file"

  cat "$updated_file" > "$target_file"
}

if $should_write; then
  upsert_table_rows "$BASELINE_FILE" "$baseline_rows"
  echo "書き込みました: $BASELINE_FILE" >&2
fi
