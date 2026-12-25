#!/usr/bin/env bash
# quality-gate.sh — PR 을 만들기 전에 돌리는 품질 게이트.
#
# 사람도, AI 도, 커밋 훅도, CI 도 이 스크립트 하나를 돌린다. 검사 기준이 한 곳에만 있다.
#
#   1. 문법 검사 : 저장소의 .js 파일을 node --check 로 검사한다
#   2. 금지 표시 : 테스트 파일에 .only / .skip 이 남아 있으면 실패
#   3. 테스트    : node --test
#
# 실제 프로젝트에서는 1번을 lint 와 타입 검사(npm run lint, tsc --noEmit)로,
# 3번을 npm test 로 바꾼다. 순서와 종료 코드는 그대로 둔다.
#
# 사용법:
#   bash .claude/skills/pr/sh/quality-gate.sh
#
# 종료 코드:
#   0   전부 통과 → 다음 단계로 간다
#   1   문법 검사 실패
#   2   금지 표시(.only / .skip) 발견
#   3   테스트 실패
#   64  git 저장소 밖에서 실행함

set -uo pipefail

log() { printf '[gate] %s\n' "$*"; }
fail() { printf '[gate:실패] %s\n' "$*" >&2; }

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  fail "git 저장소 안이 아니다."
  exit 64
fi
cd "$(git rev-parse --show-toplevel)" || exit 64

# 추적 중인 파일 + 아직 추적하지 않는 새 파일(.gitignore 에 걸린 것은 뺀다)
JS_FILES=()
while IFS= read -r f; do
  [[ -f "$f" ]] && JS_FILES+=("$f")
done < <(git ls-files -co --exclude-standard -- '*.js')

log "1/3 문법 검사 (${#JS_FILES[@]}개 파일)"
if [[ "${#JS_FILES[@]}" -gt 0 ]]; then
  for f in "${JS_FILES[@]}"; do
    if ! node --check "$f"; then
      fail "문법 오류: $f"
      exit 1
    fi
  done
fi

log "2/3 금지 표시 검사 (.only / .skip)"
found=0
if [[ "${#JS_FILES[@]}" -gt 0 ]]; then
  for f in "${JS_FILES[@]}"; do
    case "$f" in
      *.test.js) ;;
      *) continue ;;
    esac
    if grep -nE '(^|[^A-Za-z0-9_])(test|it|describe)\.(only|skip)\(' "$f"; then
      fail "하나만 돌리거나 건너뛰는 표시가 남아 있다: $f"
      found=1
    fi
  done
fi
if [[ "$found" -ne 0 ]]; then
  exit 2
fi

log "3/3 테스트"
if ! node --test; then
  fail "테스트 실패. 위 출력을 읽고 코드를 고친다(테스트를 지우거나 건너뛰지 않는다)."
  exit 3
fi

log "통과"
