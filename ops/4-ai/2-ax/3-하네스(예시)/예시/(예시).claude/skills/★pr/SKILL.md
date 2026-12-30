---
name: pr
description: 현재 차이로 풀 리퀘스트를 만드는 스킬. base 결정은 `sh/pr-base.sh`, 품질 게이트(차이의 규약 검사 / format / type-check / lint / test)는 `sh/quality-gate.sh`가 일괄 실행한다. 「/pr」 커맨드로 수동 호출. 「PR 만들어 줘」「풀 리퀘스트」「풀리퀘」「pull request 올려 줘」 등으로 발동.
---

# pr

현재 차이(커밋하지 않은 변경)로 풀 리퀘스트를 만든다.
품질 게이트는 결정적인 절차이므로 `sh/quality-gate.sh`에 모으고,
이 스킬은 판단(대상 파일·브랜치 이름·커밋 구성·PR 본문)에 전념한다.

## 절차

### 1. 차이 확인

```bash
git rev-parse --show-toplevel   # 이후의 경로는 git 루트 기준 상대 경로로 다룬다
git status
git diff --cached
git diff
```

- 변경이 없으면 사용자에게 알리고 중단한다
- 차이의 변경 이유가 1가지인지 [release-strategy](../release-strategy/SKILL.md)의 「PR의 단위」에 비추어 확인한다.
  이유가 여러 개면 나누는 방법을 제안해 사용자에게 확인한다. 확인을 받기 전에는 분할도 PR 생성도 진행하지 않는다

### 2. base를 정한다

**`--base`를 생략한 PR은 main으로 만들어진다.** 운영에 나가는 변경이 main에 들어가면
`release/YYYYMMDD`의 QA를 건너뛰게 되므로 base는 매번 명시해서 정한다.

| 변경 내용 | base |
|---|---|
| `*.md` / `docs/` / `.claude/` / `.github/`(GitHub Actions) / 테스트(`*.test.*` `*.spec.*` `src/e2e/`) / `*.stories.*` **만** | `main` |
| 위 이외(`src/`·`prisma/`·`public/`·`dbt/`·의존성이나 빌드 설정 등 **운영에 나가는 것**) | `release/YYYYMMDD`(QA 필수) |

```bash
bash .claude/skills/pr/sh/pr-base.sh --base <예정 base>
```

종료 코드가 `2`면 base가 부적절하다. `0`이 될 때까지 base를 다시 정한다
(판단 근거와 브랜치 흐름은 [release-strategy](../release-strategy/SKILL.md)).
어느 release에 실을지 요청만으로 정해지지 않으면 **후보를 1줄로 제시해 사용자에게 확인**한 뒤 만든다.
작업 브랜치는 base와 같은 브랜치에서 딴다.

### 3. 최종 품질 게이트

```bash
bash .claude/skills/pr/sh/quality-gate.sh
```

스크립트가 `diff-inspect → format → type-check → lint → test`를
**이 순서로 한 번만** 실행하며, 하나라도 실패하면 0이 아닌 값으로 중단한다
(어느 스테이지에서 떨어졌는지 보고한다).

test는 전체가 아니라 `src/`의 변경 파일(삭제한 것은 제외)을 `vitest related <files> --run --passWithNoTests`에 넘겨,
import를 따라 관련된 테스트만 실행한다.
`package.json` / `pnpm-lock.yaml` / `.node-version` / `vitest.config.ts` / `vitest.setup.ts` / `vitest.server-only-stub.ts` /
`.github/workflows/test.yaml`을 바꿨을 때는 전체를 실행하고, `src/`에도 이 파일들에도 변경이 없으면 실행하지 않는다.
vitest는 pnpm을 거치지 않고 `node_modules/.bin/vitest`를 직접 호출한다. 워커 기동 실패(종료 코드 0인 채로 파일이 빠지는 경우)도 실패로 취급한다.
`vitest related`는 import를 따라 테스트를 고르므로, 테스트가 fs로 읽는 fixture(CSV·JSON 등)만 바꿨을 때는 아무것도 선택되지 않는다. 그 경우에는 해당 테스트를 `vitest run <테스트 파일>`로 실행한다.

| 종료 코드 | 의미 | Claude의 대응 |
|---|---|---|
| `0` | 전체 스테이지 성공 | PR 생성으로 진행한다. format으로 생긴 차이가 있으면 커밋에 포함한다 |
| `0` 이외 | 스테이지 중 하나가 실패 | **PR 생성으로 진행하지 않고**, 실패 내용을 보고해 사용자 또는 task-manager에게 되돌린다 |

`--skip-inspect`를 붙이면 diff-inspect를 건너뛰고 format 이후만 실행한다. `--all`을 붙이면 변경 검출 없이 test를 전부 실행한다(CI에서는 붙이지 않아도 이렇게 돈다).

#### diff-inspect(차이의 규약 검사)

lint로는 잡지 못하는 규약 위반을 차이에서 기계적으로 검출하는 첫 스테이지.
skill을 읽지 않은 위임 대상이 작성한 코드라도 PR 생성 경로에서 반드시 거치므로 검출할 수 있다.

검사 대상은 작업 트리(커밋하지 않은 것·추적하지 않는 것 포함)와 `origin/main`부터의
merge-base..HEAD의 합집합. 줄 단위 검사에는 `git diff`의 추가 줄을 사용한다.
`node_modules/`와 `dbt/.venv/`는 모든 검사의 대상 외.

**실패시키는 검사**(위반이 있으면 0이 아닌 값으로 중단. 기계 판정이 확실한 것만으로 좁혔다):

| # | 검사 내용 | 근거 |
|---|---|---|
| 1 | `src/types/` 아래에서 `@/components`를 import하고 있다 | 타입이 components에 의존하는 레이어 역의존 |
| 2 | `src/` 아래의 `use-*.ts` / `use-*.hook.ts`가 `hooks/` 바깥에 있다 | hooks 배치 규약 |

**목록 표시만 하는 검사**(종료 코드에 영향 없음. 기계 판정이 불가능해 사람이 읽고 판단한다):

| # | 표시 내용 | 확인 관점 |
|---|---|---|
| 3 | 추가된 주석 줄(TypeScript / JavaScript의 `//` `/*` ` *`, dbt SQL의 `--`) | 경위·태스크 번호·자명한 설명을 적지 않았는가 |
| 4 | 추가된 env / 플래그로 보이는 정의(`process.env.` / `NEXT_PUBLIC_` / `_ENABLED`) | 요청되지 않은 설정값·플래그가 아닌가 |
| 5 | `git diff --stat` 요약 | 요청에 없는 파일이 포함되지 않았는가 |

3·4는 「그럴듯한 것」을 주워 담는 거친 검사라서 무관한 줄이 섞일 수 있다.
**자동으로 삭제·수정하지 않는다**(표시만). 판단과 수정은 사람이 한다.

**알려진 예외**: 검사 2에 해당하는 기존 파일이 2건 있다.

```
src/components/shared/video-box/hook/use-voice-capture-and-recognition.ts
src/components/shared/video-box/hook/use-voice-capture-and-recognition.test.ts
```

디렉터리 이름이 단수형 `hook/`으로 되어 있다. 차이 기반 검사라 평소에는 떨어지지 않지만,
**이 2개 파일을 편집하는 PR은 검사 2에서 중단된다**. 그 경우에는 `hooks/`로 이름을 바꿔야 한다.

### 4. 새 브랜치 생성

변경 내용에 맞는 적절한 브랜치 이름을 정한다:

- 기능 추가: `feature/기능명`
- 버그 수정: `fix/수정내용`
- 리팩터링: `refactor/대상`

```bash
git checkout -b feature/적절한 브랜치명 origin/<base>   # base와 같은 브랜치에서 딴다
```

### 5. 변경을 커밋

PR에 포함해야 할 파일만 골라 스테이징:

```bash
git add '파일1' '파일2' ...
git commit -m "커밋 메시지"
```

- **`git add -A` / `git add .`는 사용하지 않는다** — 항상 개별 파일을 지정
- `[` `]` `(` `)`를 포함하는 경로는 **작은따옴표로 감싼다**(예: `'src/app/(entry)/page.tsx'`)
- 임시 파일·무관한 변경·기밀 파일(`.env` 등)은 포함하지 않는다

### 6. 리모트에 푸시

```bash
git push -u origin $(git branch --show-current)
```

### 7. 풀 리퀘스트 생성

먼저 `.github/pull_request_template.md`를 읽어 템플릿 구조를 확인한다.
각 섹션에 이번 변경 내용에 맞는 적절한 내용을 적고 gh CLI로 만든다:

```bash
gh pr create --draft --base <base> --title "PR 제목" --body "템플릿에 맞춘 내용"
```

- 항상 `--draft`로 만든다
- **반드시 `--base`를 명시한다**(생략한 `gh pr create`는 PreToolUse hook이 거부한다)
- 템플릿의 섹션 구조를 따르고, 해당 없는 섹션은 빈칸 또는 「없음」
- **「사양」 칸은 반드시 채운다.** 관련 work(`docs/work/`의 research / discussion / plan / bug)의 경로를 모두 적는다. work 파일이 없는 PR은 「없음」이라고 적는다
- 제목·본문은 일본어로 작성한다

### 8. 생성 후

```bash
bash .claude/skills/pr/sh/pr-report.sh
```

출력된 2줄을 그대로 보고에 붙인다.

```
#5461 Draft / base: release/20260915 ← fix/xxx / fix: 〜
https://github.com/company1/app1-frontend/pull/5461
```

- **URL은 줄 끝에 단독으로 둔다.** 바로 뒤에 `（Draft）` `**` 전각 괄호·일본어 문장·구두점을 붙이면
  그것들이 URL의 일부로 해석되어 404가 된다. 상태·base·제목은 URL의 **앞줄**에 적는다
- 번호만(`#5461`) 쓰고 끝내지 않는다. 여러 PR을 보고할 때도 하나씩 URL을 붙인다
- base를 잘못 정했으면 다시 만들지 말고 바꿔 단다. 다만 뒤의 release에서 딴(또는 반영한) 브랜치를 날짜가 앞선 release로 옮길 때는 바꿔 달지 말고, 옮길 release에서 다시 따서 cherry-pick한다(절차는 [release-strategy](../release-strategy/SKILL.md)의 「PR의 base를 정한다」)

```bash
gh api -X PATCH repos/company1/app1-frontend/pulls/<번호> -f base=<올바른 브랜치>
```

## 가이드라인

- 제목은 간결하게(50~70자)
- 설명은 「무엇을」이 아니라 「왜」에 초점을 맞춘다
- 관련 이슈가 있으면 `#번호`로 참조한다
- 커밋이나 풀 리퀘스트에 공동 저자 표기·도구 귀속을 기재하지 않는다

## 파일 구성

```
.claude/skills/pr/
├── SKILL.md              # 이 파일 (판단·절차)
└── sh/
    ├── pr-base.sh        # base 판정 (차이를 운영 영향 유무로 분류해 권장 base를 출력)
    ├── quality-gate.sh   # 품질 게이트 본체 (사양은 헤더 주석 참조)
    └── pr-report.sh      # 생성 후 보고 줄 (URL을 줄 끝에 단독으로 출력)
```
