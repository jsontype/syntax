#!/usr/bin/env bash
#
# migrate.sh - Prisma 마이그레이션 보조 스크립트(PostgreSQL / AlloyDB)
#
# prisma/schema.prisma 가 변경되었을 때, DATABASE_URL 을 설정하고
#   1. pnpm exec prisma generate
#   2. pnpm exec prisma migrate dev --name <migration_name>
# 를 실행해 마이그레이션 파일을 생성한다.
#
# Usage:
#   .claude/skills/prisma/migrate.sh <migration_name>
#
# Arguments:
#   <migration_name>   마이그레이션명(필수). 예: add_interview_limit_column
#
# DATABASE_URL(임의. 미설정인 경우 실행 시 입력을 요청):
#   PRISMA_POSTGRES_URL   PostgreSQL (AlloyDB) 용 접속 문자열(미설정 시 DATABASE_URL 을 참조)
#
# Examples:
#   .claude/skills/prisma/migrate.sh add_oauth_clients_table

set -euo pipefail

# --- 상수 정의 ---------------------------------------------------------------

readonly SCHEMA="prisma/schema.prisma"

# DATABASE_URL 은 환경 변수로 넘길 수 있다. 미설정인 경우 실행 시 사용자에게 입력을 요청한다.
POSTGRES_URL="${PRISMA_POSTGRES_URL:-${DATABASE_URL:-}}"
RESOLVED_URL=""

# --- 헬퍼 ---------------------------------------------------------------

usage() {
  # 셔뱅 다음부터, 맨 앞 주석 블록(연속하는 # 행)만 출력한다
  awk 'NR==1 { next } /^#/ { sub(/^# ?/, ""); print; next } { exit }' "$0"
  exit "${1:-0}"
}

log() {
  printf '\033[1;34m[migrate]\033[0m %s\n' "$*"
}

err() {
  printf '\033[1;31m[migrate:error]\033[0m %s\n' "$*" >&2
}

# DATABASE_URL 을 해석해 RESOLVED_URL 에 저장한다.
# 환경 변수로 넘어온 값이 있으면 그것을 사용하고, 없으면 사용자에게 입력을 요청한다.
resolve_db_url() {
  if [[ -n "$POSTGRES_URL" ]]; then
    RESOLVED_URL="$POSTGRES_URL"
    return 0
  fi

  read -r -p "PostgreSQL (AlloyDB) 의 DATABASE_URL 을 입력해 주세요: " RESOLVED_URL < /dev/tty
  if [[ -z "$RESOLVED_URL" ]]; then
    err "DATABASE_URL 이 입력되지 않았습니다"
    exit 1
  fi
}

# --- 인수 파싱 -------------------------------------------------------------

MIGRATION_NAME=""

for arg in "$@"; do
  case "$arg" in
    -h | --help) usage 0 ;;
    -*)
      err "알 수 없는 옵션: $arg"
      usage 1
      ;;
    *)
      if [[ -z "$MIGRATION_NAME" ]]; then
        MIGRATION_NAME="$arg"
      else
        err "인수가 너무 많습니다: $arg"
        usage 1
      fi
      ;;
  esac
done

if [[ -z "$MIGRATION_NAME" ]]; then
  err "migration_name 은 필수입니다"
  usage 1
fi

# --- 저장소 루트로 이동 -------------------------------------------------

REPO_ROOT="$(git rev-parse --show-toplevel)"
cd "$REPO_ROOT"

# --- 실행 -------------------------------------------------------------------

log "migration_name: ${MIGRATION_NAME}"
resolve_db_url

log "=== PostgreSQL (AlloyDB) ==="
log "DATABASE_URL=${RESOLVED_URL%%://*}://****  schema=${SCHEMA}"

DATABASE_URL="$RESOLVED_URL" pnpm exec prisma generate
DATABASE_URL="$RESOLVED_URL" pnpm exec prisma migrate dev --name "$MIGRATION_NAME"

log "마이그레이션을 작성했습니다"
log "완료했습니다"
