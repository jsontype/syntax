---
name: cleanup-branches
description: 머지 / 클로즈된 PR 의 브랜치와 worktree 를 정리하는 스킬. fetch → PR 상태 판정 → worktree remove → 브랜치 삭제 절차와 보호 조건(main / release/* / OPEN 인 PR / PR 없음 / 커밋하지 않은 변경은 건드리지 않음)을 `sh/cleanup-branches.sh` 가 일괄 실행한다. 「/cleanup-branches」 커맨드로 수동 호출. 「머지했어요」「브랜치 지워 줘」「worktree 정리해 줘」「already checked out 이라 checkout 이 안 돼」 등으로 발동.
allowed-tools: Bash(git worktree list:*), Bash(git status), Bash(git branch:*), Bash(gh pr list:*), Bash(gh pr view:*), Bash(bash .claude/skills/cleanup-branches/sh/cleanup-branches.sh:*)
---

# cleanup-branches

머지 / 클로즈된 PR 에 대응하는 **worktree 와 로컬 브랜치**를 정리한다.
판정 조건과 보호 조건은 결정적이므로 `sh/cleanup-branches.sh` 에 모으고,
이 스킬은 「언제 실행할지」「삭제 후 무엇을 고칠지」의 판단에 전념한다.

worktree 를 방치하면 「브랜치를 붙잡은 채로 있어 사용자의 `git checkout` 이 `already checked out` 으로 실패하는」 형태로
실제 피해가 난다. 규칙으로 적어 두는 것만으로는 지켜지지 않음이 실증되었으므로 절차를 스크립트로 고정했다.

## 절차

### 1. 대상을 확인한다(삭제하지 않음)

```bash
bash .claude/skills/cleanup-branches/sh/cleanup-branches.sh --dry-run
```

삭제 대상과, 건너뛰는 대상 및 그 이유가 목록으로 나온다.
사용자가 「지워」라고 명시한 경우는 이 확인을 생략하고 2 로 진행해도 된다.

### 2. 실행한다

```bash
bash .claude/skills/cleanup-branches/sh/cleanup-branches.sh
```

`git fetch --prune` → PR 상태 판정 → `git worktree remove` → `git branch -d` 를 순서대로 실행하고,
마지막에 「삭제한 worktree / 삭제한 브랜치 / 건너뛴 대상과 이유」를 낸다.

원격 브랜치도 지우는 경우에만 `--remote` 를 붙인다(기본은 지우지 않는다).

### 3. 요약을 사용자에게 보고한다

건너뛰기는 실패가 아니라 **보호가 작동한 기록**이므로 이유까지 그대로 전한다.
「커밋하지 않은 변경 있음」「-d 가 거부」는 사람의 판단이 필요하므로 대처안(내용 확인 / `git pull` 후 재실행)을 덧붙인다.

## 「merge 했습니다」라고 들었을 때의 운용

사용자의 머지 알림은 뒷정리까지 포함한 의뢰로 다룬다.

1. `git fetch origin main` 해서 머지된 내용을 로컬에 반영한다(주 작업 트리가 `main` 이면 `git pull`)
2. `bash .claude/skills/cleanup-branches/sh/cleanup-branches.sh` 를 실행해 worktree 와 브랜치를 정리한다
3. **머지된 PR 을 base 로 삼고 있던 의존 PR 의 base 를 `main`(또는 머지 대상)으로 바꿔 단다**
   - 대상 추려 내기: `gh pr list --state open --json number,baseRefName,headRefName`
   - 바꿔 달기: `gh pr edit <번호> --base main`
     - `gh pr edit` 가 Projects (classic) 유래 에러로 실패하는 경우가 있다(app1 에서 발생 실적 있음).
       그 경우는 `gh api -X PATCH repos/company1/app1-frontend/pulls/<번호> -f base=main` 을 사용한다
   - base 를 바꿔 단 뒤 차이가 올바르게 됐는지 `gh pr view <번호> --json baseRefName,mergeable` 로 확인한다
4. 의존 PR 에 main 반영이 필요하면 그쪽 브랜치에서 `git merge origin/main` 한다(`git rebase` 는 쓰지 않는다)

## 종료 코드와 Claude 의 대응

| 종료 코드 | 의미 | Claude 의 대응 |
|---|---|---|
| `0` | 정상 종료(삭제 대상 0건·개별 건너뛰기 포함) | 요약을 그대로 보고한다. 건너뛴 이유는 생략하지 않는다 |
| `1` | 중단(인수 미비·`gh` / `jq` 미설치·git 리포지터리 밖·`git fetch` 실패·PR 상태 취득 실패) | 에러 내용을 전한다. `gh auth status` 확인을 안내하고, 마음대로 수동 `git branch -D` 로 전환하지 않는다 |

## 가드레일(스크립트가 강제)

삭제 조건은 「**PR 이 MERGED 또는 CLOSED**」뿐이다. 다음은 삭제하지 않는다.

- `main` / `master` / `release/*`(릴리스 계열은 PR 유무에 상관없이 보호. 이 리포지터리는 release 브랜치가 상시 3개 안팎 있고, backmerge 대상으로 장기간 계속 살아 있다)
- 현재 checkout 중인 브랜치 / 주 작업 트리에서 checkout 중인 브랜치
- PR 이 OPEN 인 브랜치
- **PR 이 1건도 없는 브랜치**(push 하지 않은 작업 브랜치를 지우는 사고를 막는다. 「push 하지 않았으니 지워도 된다」는 틀렸다)
- 커밋하지 않은 변경이 있는 worktree(건너뛰고 이유를 보고)

그 밖:

- `git branch -D` 는 쓰지 않는다. `-d` 가 거부된 경우는 **반영 대상(`origin/main` / `origin/release/*`)을 HEAD 로 한 임시 worktree 에서 `-d` 를 다시 실행한다**. 그래도 거부되면 건너뛰고 보고한다
  - `-d` 는 「현재 HEAD 에 반영되어 있는가」로 판정하므로, release 브랜치에 머지된 브랜치는 주 작업 트리의 위치에 따라 미머지로 보인다. 이 방식이면 판정 기준을 반영 대상으로 옮길 수 있으므로 강제 삭제에 의존하지 않아도 된다
  - 임시 worktree 는 `--no-checkout` 으로 만들므로 파일을 펼치지 않는다(큰 리포지터리에서도 순식간). 철거에는 `--force` 가 필요하지만(index 가 전체 파일 삭제 상태로 보이기 때문), **스크립트가 직접 만든 임시 worktree 에 한한다**
- `git worktree remove --force` 는 사용자의 worktree 에는 쓰지 않는다
- 원격 브랜치는 `--remote` 를 지정했을 때만 삭제한다
- 원격은 사라졌는데 로컬에 남는 추적 브랜치(stale)는 **보고만** 하고 자동 삭제하지 않는다
- 스크립트가 건드리지 않은 대상을 Claude 가 개별 커맨드로 수동 삭제하지 않는다(보호 조건을 우회하게 된다)

## Stop hook 과의 관계

`.claude/hooks/worktree-hygiene.sh`(Stop hook)가 `origin/main` 에 반영 완료된 브랜치를 붙잡은
worktree 건수를 1행으로 알린다. **보고만 하며 detach 도 삭제도 하지 않는다**.
실제로 정리하는 것은 사용자가 `/cleanup-branches` 를 입력했을 때뿐이다.

## 옛 스크립트와의 관계

`/cleanup-branches` 는 이전에 `.claude/scripts/cleanup-merged-branches.sh`(`origin/main` 에 머지 완료된 브랜치를
`git branch -d` 한다)를 호출했다. 판정이 「머지 완료 여부」뿐이었기 때문에, PR 이 없는 브랜치나 worktree 가
붙잡고 있는 브랜치를 다루지 못했다. 현재는 이 스킬이 후속이며 옛 스크립트는 호출되지 않는다.
옛 스크립트가 갖고 있던 stale 추적 브랜치 보고는 `sh/cleanup-branches.sh` 로 이어받았다.

## 파일 구성

```
.claude/skills/cleanup-branches/
├── SKILL.md                 # 이 파일(판단·운용)
└── sh/
    └── cleanup-branches.sh  # 정리 본체(사양은 헤더 주석 참조)
```
