---
allowed-tools: Bash(pwd), Bash(git rev-parse:*), Bash(git status), Bash(git fetch:*), Bash(git branch:*), Bash(git checkout:*), Bash(git merge *), Bash(git merge:*), Bash(git push:*), Bash(git pull:*), Bash(git add:*), Bash(git diff:*), Bash(git log:*), Bash(gh pr view:*), Read, Glob, Grep
description: PR 브랜치에 main 을 머지해 충돌을 해결한다
---

# PR 브랜치에 main 머지 & 충돌 해결

PR 브랜치에 `origin/main` 을 머지하고, 충돌이 발생한 경우는 내용을 분석해 해결합니다.

**인수**: `$ARGUMENTS` — PR 번호 또는 PR URL

## 1. 사전 확인

작업 디렉터리와 git 상태를 확인:

```bash
# 현재 디렉터리 확인
pwd

# git 리포지터리의 루트 확인
git rev-parse --show-toplevel

# 현재 브랜치를 기록(작업 완료 후 돌아오기 위해)
git branch --show-current

# 커밋하지 않은 변경이 있는지 확인
git status --porcelain
```

**중요**: 커밋하지 않은 변경이 있으면 stash 하거나 먼저 커밋하도록 안내하고 처리를 중단한다.

## 2. PR 정보 취득

```bash
gh pr view $ARGUMENTS --json headRefName,state,title,number,url
```

다음을 확인:
- PR 이 열려 있는 상태일 것(closed 나 merged 이면 경고하고 중단)
- 브랜치 이름(`headRefName`)을 취득

취득한 정보를 사용자에게 보고:
- PR 번호, 제목, 브랜치 이름을 표시
- main 머지를 실행한다는 것을 알림

## 3. 원격 최신 정보 취득과 브랜치 준비

```bash
# 원격의 최신 정보를 취득
git fetch origin

# PR 브랜치로 체크아웃
git checkout <branch-name>

# 원격의 최신 상태를 취득
git pull origin <branch-name>
```

**중요**: main 브랜치에는 checkout 하지 않는다. `origin/main` 을 직접 머지한다.

## 4. main 머지 실행

```bash
git merge origin/main --no-edit
```

### 충돌이 없는 경우

머지가 성공하면 **단계 6(푸시 전 확인)** 으로 진행한다.

### 충돌이 발생한 경우

**단계 5(충돌 해결)** 로 진행한다.

## 5. 충돌 해결

### 5-1. 충돌 파일 목록 취득

```bash
git diff --name-only --diff-filter=U
```

충돌이 난 파일 목록을 사용자에게 보고한다.

### 5-2. 각 파일의 분석과 해결

충돌 파일을 하나씩 처리한다. 각 파일마다:

1. **Read 도구로 파일 전체를 읽는다**(충돌 마커를 포함한 상태)
2. **두 브랜치의 변경 의도를 분석한다**:
   - `<<<<<<< HEAD` 쪽: PR 브랜치의 변경
   - `=======` 이후 `>>>>>>> origin/main` 쪽: main 브랜치의 변경
3. **필요에 따라 추가 조사한다**:
   - `git log --oneline -5 origin/main -- <file>` 로 main 쪽 변경 이력 확인
   - `git log --oneline -5 HEAD -- <file>` 로 PR 브랜치 쪽 변경 이력 확인
   - Grep/Glob 으로 관련 파일의 의존 관계 확인

### 5-3. 해결 방침 판단

충돌 종류에 따라 대응을 나눈다:

#### 자동 해결 가능(해결 내용 보고만)

다음 경우는 해결한 뒤 사용자에게 보고한다:
- **import 문 추가**: 양쪽 import 를 통합(중복 제거, 알파벳순 정렬)
- **인접한 행의 독립적인 변경**: 두 변경이 서로 영향을 주지 않으면 둘 다 채택
- **주석이나 포맷 차이**: 더 새롭고 적절한 쪽을 채택

#### 사용자 확인 필요

다음 경우는 해결안을 제시하고 사용자의 승인을 받은 뒤 해결한다:
- **같은 로직의 경합**: 같은 함수·조건 분기·처리 흐름에 대한 서로 다른 변경
- **타입 정의·인터페이스 변경**: TypeScript 타입, Prisma 스키마 등
- **설정 파일 경합**: `tsconfig.json`, `package.json`, `tailwind.config.*` 등
- **테스트 경합**: 테스트 케이스의 추가·변경이 경합하는 경우

#### lock 계열 파일

`package-lock.json`, `yarn.lock`, `pnpm-lock.yaml` 등의 lock 파일:
- main 쪽을 채택하는 안을 사용자에게 제안한다
- 승인되면 main 쪽을 채택하고, 머지 후 `pnpm install` 실행을 권장한다

### 5-4. 해결 적용

각 파일을 해결한 뒤:

```bash
# 해결한 파일을 스테이징
git add <resolved-file>
```

모든 충돌을 해결했으면:

```bash
# 머지 커밋을 완료
git commit --no-edit
```

## 6. 푸시 전 확인

머지 결과를 사용자에게 보고하고 푸시 승인을 요청한다:

```bash
# 머지 커밋 내용 확인
git log --oneline -3

# main 과의 차이 파일 목록
git diff --stat origin/main
```

보고 내용:
- 머지가 성공했다는 것(충돌이 있었으면 해결 내용 요약)
- 커밋 로그
- 푸시해도 되는지 확인

**중요**: 사용자 승인 없이 푸시하지 않는다.

## 7. 푸시와 후처리

사용자 승인 후:

```bash
# 원격에 푸시
git push origin <branch-name>

# 원래 브랜치로 돌아감
git checkout <original-branch>
```

## 8. 결과 리포트

처리 완료 후 다음을 보고:

- **PR 정보**: PR 번호, 제목, URL
- **머지 결과**: 성공 / 충돌 해결 완료
- **충돌 해결 상세**(해당하는 경우):
  - 자동 해결한 파일과 내용
  - 사용자 확인을 거쳐 해결한 파일과 내용
- **푸시 결과**: 성공 / 실패

## 가이드라인

- main 브랜치에는 checkout 하지 않는다(`origin/main` 을 직접 머지)
- 충돌 해결은 내용을 이해한 뒤 수행한다(기계적으로 한쪽을 고르지 않는다)
- 해결 내용은 모두 사용자에게 보고한다
- 푸시 전에 반드시 사용자의 승인을 받는다
- 처리 중에는 어느 단계에 있는지 수시로 보고한다

## 금지 사항

- `git push --force` 사용
- `git reset --hard` 사용
- main 브랜치로의 checkout 이나 변경
- `--ours` / `--theirs` 의 무조건 적용(사용자 승인 없이 한쪽을 전부 채택하지 않는다)
- 충돌 마커(`<<<<<<<`, `=======`, `>>>>>>>`)가 남은 상태의 커밋
- 충돌 내용을 확인하지 않고 해결하는 것
