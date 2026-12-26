#!/bin/bash
# Backend log fetcher for interview bug investigation
# Usage: ./fetch_backend_logs.sh <START_TIME> <END_TIME> [LOG_TYPE] [ENV]
#
# Examples:
#   ./fetch_backend_logs.sh "2025-01-08T10:00:00+09:00" "2025-01-08T11:00:00+09:00"
#   ./fetch_backend_logs.sh "2025-01-08T10:00:00+09:00" "2025-01-08T11:00:00+09:00" all production
#
# LOG_TYPE: interview_response (default), synthesize_speech, tokenize_text, all
# ENV: production (default), development

set -e

START_TIME="${1:?Error: START_TIME required (e.g., 2025-01-08T10:00:00+09:00)}"
END_TIME="${2:?Error: END_TIME required (e.g., 2025-01-08T11:00:00+09:00)}"
LOG_TYPE="${3:-interview_response}"
ENV="${4:-production}"

# Determine service name based on environment
if [ "$ENV" = "production" ]; then
  SERVICE_NAME="api-entry-interview-production"
  PROJECT="terras-entry-interview-prod"
elif [ "$ENV" = "development" ]; then
  SERVICE_NAME="api-terras-development"
  PROJECT="terras-development"
else
  echo "Error: ENV must be 'production' or 'development'"
  exit 1
fi

# Create output directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../../../../.." && pwd)"
OUTPUT_DIR="${PROJECT_ROOT}/.claude/logs"
mkdir -p "$OUTPUT_DIR"

DATE=$(date +%Y%m%d%H%M%S)

# Build filter based on log type
case "$LOG_TYPE" in
  interview_response)
    FILTER='textPayload:"interview_response params:" AND textPayload:"params"'
    ;;
  synthesize_speech)
    FILTER='textPayload:"synthesize_speech"'
    ;;
  tokenize_text)
    FILTER='textPayload:"tokenize_text"'
    ;;
  all)
    FILTER='(textPayload:"interview_response" OR textPayload:"synthesize_speech" OR textPayload:"tokenize_text")'
    ;;
  *)
    echo "Error: LOG_TYPE must be interview_response, synthesize_speech, tokenize_text, or all"
    exit 1
    ;;
esac

OUTPUT_FILE="${OUTPUT_DIR}/${DATE}_${ENV}_${LOG_TYPE}.log"

echo "Fetching logs..."
echo "  Project: $PROJECT"
echo "  Service: $SERVICE_NAME"
echo "  Time range: $START_TIME ~ $END_TIME"
echo "  Log type: $LOG_TYPE"
echo "  Output: $OUTPUT_FILE"

# Check if gcloud is configured for the right project
CURRENT_PROJECT=$(gcloud config get-value project 2>/dev/null)
if [ "$CURRENT_PROJECT" != "$PROJECT" ]; then
  echo ""
  echo "Warning: Current project is '$CURRENT_PROJECT', switching to '$PROJECT'..."
  gcloud config set project "$PROJECT"
fi

gcloud logging read \
  "resource.type=\"cloud_run_revision\" AND \
   resource.labels.service_name=\"${SERVICE_NAME}\" AND \
   resource.labels.location=\"asia-northeast1\" AND \
   severity>=DEFAULT AND \
   ${FILTER} AND \
   timestamp >= \"${START_TIME}\" AND \
   timestamp <= \"${END_TIME}\"" \
   --limit=500 \
   --order=asc \
   --format="csv(timestamp, severity, textPayload, jsonPayload)" \
   > "${OUTPUT_FILE}"

LINE_COUNT=$(wc -l < "$OUTPUT_FILE" | tr -d ' ')
echo ""
echo "Done! Fetched $LINE_COUNT lines to $OUTPUT_FILE"
