---
name: release-strategy
description: 브랜치 전략(feature → release/YYYYMMDD → main → live_*)과 PR 의 base 결정, 릴리스 절차, PR 분할 가이드라인. PR 을 만들기 전 base 판단, 「그 변경은 어느 브랜치에 들어 있는가」 조사, backmerge·배포·릴리스 계획 때 발동.
allowed-tools: Read, Grep, Glob, Bash(git:*), Bash(gh:*), Bash(bash .claude/skills/release-strategy/sh/branch-status.sh:*)
---

# Release Strategy Skill

이 Skill 은 app1-frontend 프로젝트의 안전한 릴리스 전략, PR 분할 사고방식, 브랜치 운용 가이드라인을 제공한다.

## 브랜치 전략(실제 운용)

정본은 [docs/branch_strategy.md](../../../docs/branch_strategy.md). **먼저 그쪽을 읽는다.**
여기서는 정본에 없는 실제 운용(`/backmerge` 의 방향·base 정하는 법·조사 방법)과
정본과의 차이(정본 표기는 `releases/YYYYMMDD` 지만 실제 브랜치명은 `release/YYYYMMDD`)만 적는다.

| 브랜치 | 역할 | 운영 영향 |
|---|---|---|
| `feature/*` `fix/*` `refactor/*` | 작업 브랜치. **base 와 같은 브랜치에서 딴다** | 없음 |
| `release/YYYYMMDD` | 릴리스 열차. 그날 릴리스에 싣는 변경을 모아 QA 를 통과시킨다 | QA 후 운영으로 |
| `main` | 통합 브랜치 / QA 환경. 릴리스 때 release 에서 머지된다 | `live_*` 를 거쳐 운영으로 |
| `live_production*`(`_service1` `_service2` `_entry_interview` 등 테넌트별 포함) / `live_stg_*` | 운영·스테이징. 직접 커밋 금지 | 있음 |

### 변경이 흐르는 방향

```
feature/* ──PR──▶ release/YYYYMMDD ──릴리스 때의 PR──▶ main ──PR──▶ live_*
                        ▲                                 │
                        └────────── /backmerge ────────────┘
```

- `/backmerge`([backmerge](../backmerge/SKILL.md))는 **main → 날짜가 앞선 release → 뒤의 release** 로 가는 한 방향 연쇄.
- release 에 넣은 변경이 **main 으로 돌아오는 것은 릴리스 PR 때**. 그때까지 main 에는 없다.
- 연쇄 방향에서 보면:
  - 직전 릴리스에 싣는 변경은 **날짜가 가장 앞선 release** 에 올린다(뒤의 release 에는 backmerge 로 전파된다)
  - 날짜가 뒤인 release 에만 넣은 변경은 앞선 release 에 **전파되지 않는다**. 모든 릴리스에 필요하면 열차별로 PR 을 올린다
- main / release 에 push 할 때마다 GitHub Actions(`.github/workflows/backmerge.yaml`)가 backmerge 를 실행해 후속에 전파한다.
  **워크플로가 실패했을 때(충돌 등)는 `/backmerge` 를 수동으로 실행한다.**
- `app1`(web)과는 릴리스 날짜(`release/YYYYMMDD`)를 공유한다. 두 저장소에 걸치는 변경은 **같은 날짜의 release** 에 맞춘다.

### 「차이가 없다」고 말하기 전에

main 은 각 release 보다 수백 커밋 뒤처져 있을 때가 있다.
**main 만 보고 「미구현」「차이 없음」「그 수정은 안 들어갔다」고 단정하지 않는다.**

```bash
bash .claude/skills/release-strategy/sh/branch-status.sh                  # 위치 관계 / backmerge 미실시 검출
bash .claude/skills/release-strategy/sh/branch-status.sh <path> [<path>]  # 해당 경로의 차이가 어느 브랜치에 있는지
bash .claude/skills/release-strategy/sh/branch-status.sh --grep <문자열>  # 구현이 어느 브랜치에 있는지
```

## PR 의 base 를 정한다

**`gh pr create` 에는 반드시 `--base` 를 명시한다.** 생략하면 main 으로 만들어져 기능 변경이 QA 를 건너뛰고
운영으로 향한다(PreToolUse hook `.claude/hooks/pr-base-guard.sh` 가 `--base` 없는 `gh pr create` 를 거부한다).

| 변경 내용 | base |
|---|---|
| `*.md` / `docs/` / `.claude/` / `.github/`(GitHub Actions) / 테스트(`*.test.*` `*.spec.*` `src/e2e/`) / `*.stories.*` **만** | `main` |
| 위 이외(`src/`·`prisma/`·`public/`·`dbt/`·`cloudbuild/`·의존성이나 빌드 설정 등 **운영에 나가는 것**) | `release/YYYYMMDD`(QA 필수) |

어느 release 를 고를지:

1. 사용자 / issue 가 릴리스 날짜를 지정했으면 따른다
2. 기존 결함 수정은 **수정 대상 코드가 존재하는 가장 앞선 브랜치**(release 에만 있는 구현을 main 대상으로 고쳐도 반영되지 않는다)
3. 지정이 없으면 **날짜가 가장 앞선 open 상태의 release** 를 후보로 제시하고 1줄로 확인받는다

```bash
bash .claude/skills/pr/sh/pr-base.sh --base <예정 base>   # 분류와 권장 base. 부적절하면 종료 코드 2
gh pr create --draft --base <base> --title "..." --body "..."
bash .claude/skills/pr/sh/pr-report.sh                      # 생성 후 base 와 URL 을 확인하고 출력을 보고에 붙인다
```

base 를 잘못 잡은 PR 은 새로 만들지 말고 base 를 바꾼다. 단, 뒤의 release 에서 딴(또는 반영한) 브랜치를 날짜가 앞선 release 로 옮길 때는 base 를 바꾸지 말고 옮길 release 에서 다시 따서 cherry-pick 한다(base 만 바꾸면 뒤의 release 커밋이 섞여 release branch guard 가 실패하고 approve 가 취소된다).

base 교체는 다음과 같다(`gh pr edit --base` 가 Projects(classic) 에러로 실패하면 `gh api` 를 쓴다):

```bash
gh api -X PATCH repos/company1/app1-frontend/pulls/<번호> -f base=<올바른 브랜치>
```

날짜가 앞선 release 로 옮길 때 다시 따는 방법은 다음과 같다. 같은 절차(섞인 커밋과 cherry-pick 할 SHA 포함)는 Release branch guard 가 실패했을 때의 로그와 Actions 의 Summary 에도 나온다:

```bash
git fetch origin
git checkout -b <브랜치>-<날짜> origin/<옮길 release>
git cherry-pick <내 변경의 SHA>   # 머지 커밋은 제외. 여러 개면 오래된 순
git push -u origin <브랜치>-<날짜>
gh pr create --base <옮길 release> --title "..." --body "..."
gh pr close <이전 PR 번호>
```

새 PR 에서 다시 리뷰를 받는다.

## PR 분할 원칙: 영향 범위를 최소화한다

### 사고방식

하나의 기능 구현을 **리스크 수준별로 분할**해 단계적으로 머지한다.
「안전한 추가」를 먼저 머지하고 「기존 변경」은 검증 후 머지해,
문제 발생 시 롤백 범위를 최소화한다.

### 분할 판단 기준

| 리스크 수준 | 내용 | 머지 조건 |
|------------|------|----------|
| **하: DB 스키마 추가** | nullable 컬럼 추가, 새 테이블 생성 | 리뷰 통과 시 즉시 머지 가능 |
| **하: 새 파일 추가** | 새 서비스, 새 API 라우트, 새 hook, 테스트 | 기존 코드를 전혀 건드리지 않으면 즉시 머지 가능 |
| **하: Seed 데이터 추가** | 새 필드 값 설정, 테스트용 데이터 | 리뷰 통과 시 즉시 머지 가능 |
| **중: 기존 코드 변경** | import 변경, hook 교체, 분기 추가 | QA 환경 회귀 테스트 후 머지 |
| **상: 기존 로직 변경** | 조건 분기 변경, 흐름 변경 | QA 환경 포괄 테스트 후 머지 |

### PR 분할의 구체적 예

예: ATS webhook 연동 기능 추가

```
PR 1: DB 스키마 변경(저리스크 → 즉시 머지)
  - migration + schema.prisma

PR 2: Seed 데이터 추가(저리스크 → 즉시 머지)
  - 새 필드 값 설정
  - 테스트용 엔드포인트

PR 3: 새 서비스·hook 추가(저리스크 → 즉시 머지)
  - 새 서비스 클래스
  - 새 API 라우트
  - 새 hook + 테스트
  ※ 기존 코드를 전혀 건드리지 않는다

PR 4: 기존 코드 교체(중리스크 → QA 후 머지)
  - 기존 hook 교체
  - 기존 배치 처리에 분기 추가
  ※ 회귀 테스트 필수
```

### 분할 시의 의존 관계

PR 은 의존 관계를 명확히 하고 머지 순서를 지킨다:

```
PR 1 (DB) → PR 2 (Seed) → PR 3 (새 코드) → PR 4 (기존 변경)
          ↑ 즉시 머지 가능 ↑              ↑ QA 필요 ↑
```

PR 설명문에 의존 관계를 명기한다:
- 「선행 PR: #XXX(먼저 머지 필요)」
- 「후속 PR: #YYY(QA 후 머지)」

## PR 의 크기: 1 PR = 1개의 변경 이유

의미가 다른 변경이 1 PR 에 섞이지 않게 한다. 크기는 **변경 이유의 수**로 정하며 줄 수 상한은 두지 않는다.

섞인 예:

- 기능 추가·버그 수정에 요청하지 않은 리팩터가 들어 있다
- 다른 결함의 수정이나 plan 의 다른 Step 이 들어 있다
- 동작을 바꾸는 변경과 바꾸지 않는 변경(이름 변경·이동·정형)이 같은 PR 에 들어 있다

위의 「PR 분할 원칙」의 리스크별 분할과는 다른 축이다. 리스크별로 나눈 각 PR 도 각각 1개의 변경 이유여야 한다.

## 릴리스 절차

1. **개발**: `release/YYYYMMDD` 에서 작업 브랜치를 따고 PR 을 `release/YYYYMMDD` 로 올린다
2. **QA**: release 브랜치에서 QA 를 실시한다. QA 지적 수정도 같은 release 로 PR 을 올린다
3. **전파**: release 에 머지할 때마다 GitHub Actions 가 backmerge 를 실행해 main 과 앞선 release 를 후속 release 에 반영한다(실패하면 `/backmerge` 를 수동으로 실행한다)
4. **릴리스**: `release/YYYYMMDD` → `main` PR 을 머지하고 `main` → `live_*` PR 로 운영에 반영한다
   (테넌트별 `live_production_*` 는 대상 테넌트 분만 반영한다)
5. **릴리스 후**: main 이 남은 release 에 backmerge 됐는지 확인하고 머지 완료된 release 브랜치를 정리한다

DB 마이그레이션은 이 저장소가 진실 공급원이다. 적용 시점은 [prisma](../prisma/SKILL.md) skill 을 따른다.

## 롤백 계획

PR 을 분할했으므로 문제 발생 시 롤백이 쉽다:

- **DB 스키마**: nullable 컬럼 추가뿐이면 코드를 revert 해도 DB 쪽은 그대로 둘 수 있다
- **새 코드**: 사용되지 않으므로 revert 해도 영향 없음
- **기존 코드 변경**: 이 PR 만 revert 하면 원래 동작으로 돌아간다
- **Seed/설정값**: DB 값을 NULL 로 되돌리기만 하면 무효화 가능

## 상세 가이드라인

- [lessons-learned.md](lessons-learned.md) - 과거의 실패와 재발 방지책(구현할 때 반드시 확인)

## 파일 구성

```
.claude/skills/release-strategy/
├── SKILL.md              # 이 파일(브랜치 전략·base 결정·릴리스 절차)
├── lessons-learned.md    # 과거의 실패와 재발 방지책
└── sh/
    └── branch-status.sh  # 장수 브랜치의 위치 관계와 경로·문자열의 소재
```
