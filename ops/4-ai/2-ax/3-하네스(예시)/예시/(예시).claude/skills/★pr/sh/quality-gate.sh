#!/usr/bin/env bash
# quality-gate.sh — PR 을 만들기 전의 최종 품질 게이트.
#
# 아래 스테이지를 「이 순서로」「한 번만」 실행하고, 하나라도 실패하면 거기서 멈춘다.
#
#   diff-inspect → format → type-check → lint → test
#
# 실행 순서·fail-fast·테스트 대상의 판정을 매번 프롬프트로 해석하게 하면
# 「lint 를 건너뛴다」「테스트를 일부만 돌리고 통과했다고 보고한다」 같은 사고가 일어나므로,
# 결정적인 스크립트로 고정한다.
# AI(pr 스킬), 사람, 커밋 훅(.githooks/pre-commit), CI(.github/workflows/ci.yml)가 이 스크립트 하나를 부른다.
#
# 사용법:
#   bash .claude/skills/pr/sh/quality-gate.sh
#
# 옵션:
#   --all           변경 검출 없이 test 를 전부 실행한다.
#                   CI(환경변수 CI=true)에서는 붙이지 않아도 이렇게 돈다
#   --skip-inspect  diff-inspect 를 실행하지 않는다(format 이후만 돌리고 싶을 때)
#   -h, --help      이 도움말을 표시한다
#
# 종료 코드:
#   0   전체 스테이지 성공(PR 생성으로 진행해도 된다)
#   1   어느 한 스테이지가 실패(PR 생성으로 진행하지 않고, 실패 내용을 보고해 되돌린다)
#
# 스테이지:
#   diff-inspect  차이의 규약 검사(아래 「diff-inspect 의 내역」)
#   format        pnpm format      파일을 고쳐 쓰는 경우가 있다. 차이가 생기면 커밋에 포함할 것
#                                  (이 스크립트는 format 실행만 담당하고 git add 는 하지 않는다).
#                                  CI 에서는 format 이 파일을 고치면 실패로 본다(format 을 안 돌리고 올린 것)
#   type-check    pnpm type-check
#   lint          pnpm lint
#   test          vitest           변경 파일에 관련된 테스트만 실행한다(아래 「test 의 대상」)
#
# test 의 대상:
#   - src/ 의 변경 파일(삭제한 것은 제외)을 vitest related <files> --run --passWithNoTests 에 넘겨,
#     import 를 따라 관련된 테스트만 실행한다.
#   - package.json / pnpm-lock.yaml / .node-version / vitest.config.ts / vitest.setup.ts /
#     vitest.server-only-stub.ts / .github/workflows/test.yaml 을 바꿨을 때는 전체를 실행한다.
#   - src/ 에도 위 파일들에도 변경이 없으면 실행하지 않는다.
#   - vitest 는 pnpm 을 거치지 않고 node_modules/.bin/vitest 를 직접 호출한다. CI 와 같은 TZ=Asia/Tokyo 로 돌린다.
#   - vitest 의 워커가 기동에 실패하면 종료 코드 0 인 채로 일부 파일이 실행되지 않는 일이 있으므로,
#     그 출력이 나오면 실패로 취급한다.
#   - vitest related 는 import 를 따라 테스트를 고른다. 테스트가 fs 로 읽는 fixture(CSV·JSON 등)만 바꿨을 때는
#     아무것도 선택되지 않으므로, 해당 테스트를 vitest run <테스트 파일> 로 따로 실행한다.
#
# diff-inspect 의 내역:
#   검사 대상은 작업 트리(커밋하지 않은 것·추적하지 않는 것 포함)와 origin/main 부터의 merge-base..HEAD 의 합집합.
#   줄 단위 검사에는 git diff 의 추가 줄을 쓴다. node_modules/ 와 dbt/.venv/ 는 모든 검사의 대상 외.
#   실패시키는 검사(기계 판정이 확실한 규약 위반만)
#     1. src/types/ 아래가 @/components 를 import 하고 있다(타입이 components 에 의존하는 레이어 역의존)
#     2. src/ 아래의 use-*.ts / use-*.hook.ts 가 hooks/ 밖에 있다(hooks 배치 규약)
#   목록 표시만 하는 검사(종료 코드에 영향 없음. 사람이 읽고 판단한다. 자동으로 지우거나 고치지 않는다)
#     3. 추가된 주석 줄(TypeScript / JavaScript 의 // 와 /* 와 * , dbt SQL 의 --)
#     4. 추가된 env / 플래그로 보이는 정의(process.env. / NEXT_PUBLIC_ / _ENABLED)
#     5. git diff --stat 의 요약

set -uo pipefail

RUN_ALL=false
RUN_INSPECT=true
IN_CI=false
if [[ "${CI:-}" == "true" ]]; then
  IN_CI=true
  RUN_ALL=true
fi

usage() {
  awk 'NR==1 { next } /^#/ { sub(/^# ?/, ""); print; next } { exit }' "$0"
  exit "${1:-0}"
}

log() { printf '\033[1;34m[quality-gate]\033[0m %s\n' "$*"; }
err() { printf '\033[1;31m[quality-gate:error]\033[0m %s\n' "$*" >&2; }

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h | --help) usage 0 ;;
    --all) RUN_ALL=true ;;
    --skip-inspect) RUN_INSPECT=false ;;
    "") ;;
    *)
      err "알 수 없는 인수: $1"
      usage 1
      ;;
  esac
  shift
done

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  err "git 리포지터리 밖에서 실행했습니다."
  exit 1
fi
cd "$(git rev-parse --show-toplevel)" || exit 1

# 한글 등이 들어간 경로를 \nnn 으로 바꾸지 않고 그대로 받는다.
g() { git -c core.quotepath=false "$@"; }

# 모든 검사에서 빼는 경로
EXCLUDE_RE='(^|/)node_modules/|^dbt/\.venv/'

# origin/main 에서 분기한 지점. origin/main 이 없으면 빈 문자열.
base_commit() {
  if git rev-parse --verify -q origin/main >/dev/null 2>&1; then
    git merge-base HEAD origin/main 2>/dev/null || true
  fi
}

# 변경 파일: 작업 트리(커밋하지 않은 것·추적하지 않는 것 포함)와
# origin/main 에서 분기한 뒤의 커밋분의 합집합.
collect_changed_files() {
  local base
  base="$(base_commit)"
  {
    g diff --name-only HEAD
    g diff --name-only --cached
    # 새로 만든 파일은 git diff 에 나오지 않으므로 추적하지 않는 파일도 대상으로 한다
    g ls-files --others --exclude-standard
    if [[ -n "$base" ]]; then
      g diff --name-only "$base"..HEAD
    fi
  } 2>/dev/null | grep -vE "$EXCLUDE_RE" | sort -u
}

# ---------------------------------------------------------------------------
# diff-inspect: 차이 자체를 검사하는 스테이지
# ---------------------------------------------------------------------------

# 차이의 추가 줄을 "<path>\t<줄 번호>\t<내용>" 의 탭 구분으로 출력한다.
diff_added_lines() {
  local base
  base="$(base_commit)"

  {
    # base..작업 트리 의 차이(커밋한 것·스테이징한 것·스테이징하지 않은 것을 한 번에 포함한다)
    if [[ -n "$base" ]]; then
      g diff --no-color -U0 "$base" 2>/dev/null
    else
      g diff --no-color -U0 HEAD 2>/dev/null
    fi |
      awk '
        /^diff --git / { header = 1; file = ""; next }
        header && /^\+\+\+ / {
          p = $0
          if (sub(/^\+\+\+ b\//, "", p)) { file = p } else { file = "" }
          next
        }
        /^@@ / {
          header = 0
          if (match($0, /\+[0-9]+/)) { n = substr($0, RSTART + 1, RLENGTH - 1) + 0 }
          next
        }
        !header && /^\+/ {
          if (file != "") { print file "\t" n "\t" substr($0, 2) }
          n++
          next
        }
      '

    # 추적하지 않는 파일은 차이에 나오지 않으므로 모든 줄을 추가 줄로 취급한다
    while IFS= read -r f; do
      [[ -z "$f" ]] && continue
      [[ -f "$f" ]] || continue
      grep -Iq . "$f" 2>/dev/null || continue # 바이너리는 제외
      awk -v file="$f" '{ print file "\t" NR "\t" $0 }' "$f" 2>/dev/null
    done < <(g ls-files --others --exclude-standard 2>/dev/null)
  } | awk -F '\t' '$1 !~ /(^|\/)node_modules\// && $1 !~ /^dbt\/\.venv\//'
}

# "<path>\t<줄 번호>\t<내용>" 을 "path:줄 번호: 내용" 으로 다듬으면서 조건에 맞는 줄만 남긴다.
# $1: comment(주석 줄) / envflag(env·플래그로 보이는 정의)
filter_added_lines() {
  awk -v cond="$1" '
    {
      i = index($0, "\t"); if (i == 0) next
      path = substr($0, 1, i - 1); rest = substr($0, i + 1)
      j = index(rest, "\t"); if (j == 0) next
      lineno = substr(rest, 1, j - 1); content = substr(rest, j + 1)
      keep = 0
      if (cond == "comment") {
        if (path ~ /\.(ts|tsx|mts|cts|js|jsx|mjs|cjs)$/ && content ~ /^[[:space:]]*(\/\/|\/\*|\*)/) keep = 1
        else if (path ~ /^dbt\/.*\.sql$/ && content ~ /^[[:space:]]*--/) keep = 1
      } else if (cond == "envflag") {
        if (content ~ /process\.env\./) keep = 1
        else if (content ~ /NEXT_PUBLIC_/) keep = 1
        else if (content ~ /_ENABLED/) keep = 1
      }
      if (keep) { sub(/^[[:space:]]+/, "", content); print path ":" lineno ": " content }
    }
  '
}

# 건수와 앞쪽 LIMIT 건을 표시한다(표시만. 종료 코드에는 영향 없음).
print_head() {
  local title="$1" note="$2" body="$3" limit="${4:-10}" total
  if [[ -z "$body" ]]; then
    log "${title}: 0 건"
    return
  fi
  total="$(printf '%s\n' "$body" | wc -l | tr -d ' ')"
  log "${title}: ${total} 건(앞 ${limit} 건)"
  printf '%s\n' "$body" | head -n "$limit" | sed 's/^/    /'
  log "  ${note}"
}

run_diff_inspect() {
  log "==> diff-inspect: 차이의 규약 검사"

  local added_lines
  added_lines="$(diff_added_lines)"

  local layer_hits="" hooks_hits="" f hits h name
  while IFS= read -r f; do
    [[ -z "$f" ]] && continue
    [[ -f "$f" ]] || continue # 삭제한 파일은 대상 외

    # 검사 1: types 아래에서의 components 참조(레이어 역의존)
    if [[ "$f" == src/types/* ]]; then
      hits="$(grep -nE "(from|import|require)[[:space:]]*\(?[[:space:]]*[\"']@/components" "$f" 2>/dev/null)"
      if [[ -n "$hits" ]]; then
        while IFS= read -r h; do
          [[ -n "$h" ]] && layer_hits+="${f}:${h}"$'\n'
        done <<<"$hits"
      fi
    fi

    # 검사 2: hooks/ 밖에 있는 use-*.ts / use-*.hook.ts
    if [[ "$f" == src/* && "$f" != */hooks/* ]]; then
      name="${f##*/}"
      case "$name" in
        use-*.ts | use-*.hook.ts) hooks_hits+="${f}"$'\n' ;;
      esac
    fi
  done <<<"$CHANGED_FILES"

  local failed=false

  if [[ -n "$layer_hits" ]]; then
    failed=true
    err "검사 1 위반: src/types/ 아래가 @/components 를 import 하고 있습니다(타입이 components 에 의존하는 역의존)."
    printf '%s' "$layer_hits" | sed 's/^/    /' >&2
    err "  타입은 types/ 안에 두고, components 에 의존하지 않는 형태로 옮겨 주세요."
  else
    log "검사 1(types → components 역의존): 위반 없음"
  fi

  if [[ -n "$hooks_hits" ]]; then
    failed=true
    err "검사 2 위반: use-*.ts / use-*.hook.ts 가 hooks/ 디렉터리 밖에 있습니다."
    printf '%s' "$hooks_hits" | sed 's/^/    /' >&2
    err "  hook 은 같은 계층의 hooks/ 아래에 두는 규약입니다. hooks/ 로 옮겨 주세요."
  else
    log "검사 2(hooks 의 배치): 위반 없음"
  fi

  if [[ "$failed" == true ]]; then
    err "diff-inspect 에서 실패했습니다. PR 생성으로 진행하지 말고, 위 내용을 수정한 뒤 다시 실행해 주세요."
    exit 1
  fi

  # 여기부터는 표시만 한다. 사람이 읽고 판단한다(종료 코드에는 영향 없음).
  print_head "검사 3 추가된 주석 줄" \
    "경위·태스크 번호·자명한 설명을 적지 않았는지 확인한다." \
    "$(printf '%s\n' "$added_lines" | filter_added_lines comment)"

  print_head "검사 4 추가된 env / 플래그로 보이는 정의" \
    "요청되지 않은 설정값·플래그가 아닌지 확인한다." \
    "$(printf '%s\n' "$added_lines" | filter_added_lines envflag)"

  log "검사 5 변경 파일 요약: 요청에 없는 파일이 포함되지 않았는지 확인한다."
  local base
  base="$(base_commit)"
  if [[ -n "$base" ]]; then
    g diff --stat "$base" 2>/dev/null | sed 's/^/    /'
  else
    g diff --stat HEAD 2>/dev/null | sed 's/^/    /'
  fi
  local untracked
  untracked="$(g ls-files --others --exclude-standard 2>/dev/null | grep -vE "$EXCLUDE_RE")"
  if [[ -n "$untracked" ]]; then
    log "  추적하지 않는 파일:"
    printf '%s\n' "$untracked" | sed 's/^/    /'
  fi
}

# ---------------------------------------------------------------------------
# format / type-check / lint / test
# ---------------------------------------------------------------------------

# 스테이지를 실행하고, 실패하면 어느 스테이지에서 떨어졌는지 알린 뒤 바로 끝낸다.
run_stage() {
  local label="$1"
  shift
  log "==> ${label}: $*"
  if ! "$@"; then
    err "${label} 에서 실패했습니다. PR 생성으로 진행하지 말고, 내용을 수정한 뒤 다시 실행해 주세요."
    exit 1
  fi
}

# vitest 를 실행한다. 종료 코드에 더해, 워커 기동 실패(종료 코드 0 인 채로 파일이 빠진다)도 실패로 취급한다.
run_vitest() {
  local vitest_bin="./node_modules/.bin/vitest"
  if [[ ! -x "$vitest_bin" ]]; then
    err "${vitest_bin} 를 찾을 수 없습니다. pnpm install 로 node_modules 를 준비해 주세요."
    exit 1
  fi
  log "==> test: vitest $*"
  local output_file status
  output_file="$(mktemp)"
  TZ=Asia/Tokyo "$vitest_bin" "$@" 2>&1 | tee "$output_file"
  status=${PIPESTATUS[0]}
  if grep -qE 'Failed to start .*worker|Timeout waiting for worker' "$output_file"; then
    rm -f "$output_file"
    err "vitest 의 워커가 기동에 실패해 일부 테스트가 실행되지 않았습니다. node 버전을 확인해 주세요."
    exit 1
  fi
  rm -f "$output_file"
  if [[ "$status" -ne 0 ]]; then
    err "test 에서 실패했습니다. PR 생성으로 진행하지 말고, 내용을 수정한 뒤 다시 실행해 주세요."
    exit 1
  fi
}

# 변경 파일에 관련된 테스트를 실행한다.
# 테스트 전체의 결과를 바꿀 수 있는 파일(의존성·node 버전·vitest 설정·CI 의 테스트 정의)을 바꿨을 때는 전체를 실행한다.
run_tests() {
  local f run_all="$RUN_ALL"
  local -a targets=()
  if [[ "$run_all" != true ]]; then
    while IFS= read -r f; do
      [[ -z "$f" ]] && continue
      case "$f" in
        package.json | pnpm-lock.yaml | .node-version | vitest.config.ts | vitest.setup.ts | \
          vitest.server-only-stub.ts | .github/workflows/test.yaml)
          run_all=true
          ;;
        src/*)
          # 삭제한 파일은 related 에 넘길 수 없으므로 뺀다
          [[ -f "$f" ]] && targets+=("$f")
          ;;
      esac
    done <<<"$CHANGED_FILES"
  fi

  if [[ "$run_all" == true ]]; then
    run_vitest run
  elif [[ ${#targets[@]} -gt 0 ]]; then
    run_vitest related "${targets[@]}" --run --passWithNoTests
  else
    log "src/ 에도 테스트 전체에 영향을 주는 파일에도 변경이 없으므로 test 는 실행하지 않습니다."
  fi
}

# ---------------------------------------------------------------------------
# 본체
# ---------------------------------------------------------------------------

CHANGED_FILES="$(collect_changed_files)"

if [[ "$RUN_ALL" == true ]]; then
  if [[ "$IN_CI" == true ]]; then
    log "CI 에서 실행 중이므로 test 는 전체를 실행합니다."
  else
    log "--all 지정이므로 test 는 전체를 실행합니다."
  fi
fi

# 차이 검사는 다른 스테이지보다 먼저 실행한다.
if [[ "$RUN_INSPECT" == true ]]; then
  run_diff_inspect
else
  log "--skip-inspect 지정이므로 diff-inspect 를 실행하지 않습니다."
fi

if ! command -v pnpm >/dev/null 2>&1; then
  err "pnpm 을 찾을 수 없습니다. format / type-check / lint 는 pnpm 으로 실행합니다."
  exit 1
fi

run_stage "format" pnpm format
if [[ "$IN_CI" == true ]] && ! git diff --quiet; then
  err "format 이 파일을 고쳤습니다. 내 컴퓨터에서 pnpm format 을 돌린 뒤 그 차이를 커밋에 포함해 주세요."
  g diff --stat | sed 's/^/    /' >&2
  exit 1
fi
run_stage "type-check" pnpm type-check
run_stage "lint" pnpm lint
run_tests

log "전체 스테이지 성공. PR 생성으로 진행해도 되는 상태입니다."

# format 으로 생긴 차이가 남아 있으면 알린다(커밋에 빠뜨리지 않게)
if ! git diff --quiet; then
  log "주의: 커밋하지 않은 차이가 있습니다. format 이 고친 파일이면 커밋에 포함해 주세요."
fi
