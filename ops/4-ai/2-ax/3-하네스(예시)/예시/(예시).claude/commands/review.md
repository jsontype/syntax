---
allowed-tools: Bash(git status), Bash(git diff:*), Bash(git log:*), Bash(git branch:*), Bash(git show:*), Bash(gh pr view:*), Bash(gh pr diff:*), Read, Glob
description: 현재 브랜치의 차이를 리뷰한다
---

# 코드 리뷰

현재 브랜치와 베이스 브랜치(main)의 차이를 리뷰합니다.

## 1. PR 확인과 베이스 브랜치 특정

```bash
# 현재 브랜치에 관련된 PR 확인
gh pr view --json title,body,state,baseRefName,headRefName,additions,deletions,changedFiles,url 2>/dev/null || echo "PR 없음"

# 베이스 브랜치 특정(PR 에서 취득, 없으면 origin/HEAD, 최종 fallback 은 main)
BASE_BRANCH=$(gh pr view --json baseRefName -q '.baseRefName' 2>/dev/null || git symbolic-ref refs/remotes/origin/HEAD 2>/dev/null | sed 's@^refs/remotes/origin/@@' || echo "main")
```

- PR 이 있는 경우 → PR 개요와 베이스 브랜치를 파악
- PR 이 없는 경우 → 로컬 차이를 리뷰 대상으로 하고 기본 브랜치를 베이스로 한다

## 2. 차이 확인

```bash
# 현재 브랜치 확인
git branch --show-current

# git 상태 확인
git status

# 베이스 브랜치와 차이가 있는 커밋 목록
git log ${BASE_BRANCH}..HEAD --oneline

# 베이스 브랜치와의 차이 취득(파일 목록)
git diff ${BASE_BRANCH}...HEAD --stat

# 베이스 브랜치와의 차이 취득(상세)
git diff ${BASE_BRANCH}...HEAD
```

차이가 크면 파일별로 나눠 확인:

```bash
git diff ${BASE_BRANCH}...HEAD -- path/to/file
```

## 3. 해당 스킬 읽기(필수)

**차이를 확인한 뒤 리뷰를 시작하기 전에, 변경 내용에 해당하는 스킬 파일을 반드시 읽는다.**

규약을 모르면 규약을 준수하는지 리뷰할 수 없다. 「아마 알고 있다」로 생략하지 않는다.

| 변경 내용 | 읽을 파일 |
|---------|----------------|
| 컴포넌트·hooks | `.claude/skills/frontend/SKILL.md`, `conventions.md` |
| 테스트 코드 | `.claude/skills/frontend/testing.md` |
| DB·Prisma | `.claude/skills/prisma/SKILL.md`, `conventions.md` |
| dbt·SQL | `.claude/skills/dbt/SKILL.md`, `conventions.md` |

```bash
# 예: 프런트엔드 변경을 리뷰하는 경우
# Glob 으로 해당 스킬의 파일 목록을 확인하고 Read 로 읽는다
```

해당 스킬에 `lessons-learned.md` 가 있으면 그것도 읽고, 과거의 교훈을 어기지 않았는지 확인한다.

## 4. 리뷰 관점

다음 관점에서 코드를 리뷰한다.

### 점검 항목
- [ ] 디렉터리 구조·아키텍처
- [ ] 파일 명명 규약
- [ ] TypeScript 규약
- [ ] React 컴포넌트 규약
- [ ] Hooks 규약(테스트 필수)
- [ ] Styling 규약(Tailwind CSS, 디자인 토큰)
- [ ] Storybook 규약
- [ ] 에러 처리·접근성
- [ ] 보안

### 변경 이유의 혼재

차이의 변경 이유가 1개인지를 [release-strategy](../skills/release-strategy/SKILL.md) 의 「PR 의 단위」에 비춰 확인한다.
섞여 있으면 「개선이 필요한 점」에 어느 변경이 다른 이유인지와 나누는 방법을 적는다.

## 5. 사양 대조

차이가 work(`docs/work/` 의 작업 문서)의 사양대로인지 확인한다. §4 의 규약 리뷰와는 별도로 수행하고 결과도 별도 란에 낸다.

### 대조할 work 를 찾는다

다음 순서로 찾는다.

1. 커맨드 인수 `$ARGUMENTS` 로 넘겨진 경로(PR 작성 전 셀프 리뷰에서 사용)
2. PR 본문의 「사양」 란(§1 에서 취득한 body)

둘 다 없거나 「없음」이면 사양 대조를 건너뛰고 결과의 「사양 대조」 란에 「대조 없음」이라고 적는다.

찾은 work 는 유형(research / discussion / plan / bug)에 상관없이 전부 읽고 전부 대조한다.

### 대조 방법

| 유형 | 대조할 내용 |
|---|---|
| plan | §설계·§TODO 의 항목 |
| discussion | §목록에서 「결정」으로 되어 있는 논점 |
| research / bug | 기재 내용 |

- plan·discussion 은 항목별로 「구현 완료/미구현」을 판정한다. 차이 가운데 work 의 어느 항목에도 해당하지 않는 변경은 「work 에 없는 변경」으로 든다
- research·bug 는 기재 내용과 차이의 불일치가 있으면 든다

## 6. 리뷰 결과 출력

리뷰 결과를 다음 형식으로 보고:

### 종합 평가
- 승인(Approve): 문제 없음, 머지 가능
- 수정 필요(Request Changes): 수정이 필요
- 코멘트(Comment): 논의가 필요

### 개요
- 변경의 목적과 개요를 간결하게 설명

### 개선이 필요한 점
각 항목마다:
- **파일**: `path/to/file:행 번호`
- **문제**: 문제 설명
- **권장**: 개선안

### 사양 대조
- 대조한 work 의 경로(대조하지 않은 경우는 「대조 없음」)
- plan·discussion 의 항목별 결과:

| work | 항목 | 결과 |
|---|---|---|
| `plan/YYYY/YYYYMMDD-slug.md` | §TODO Step 1: ~ | 구현 완료/미구현/work 에 없는 변경 |

- research·bug 와의 불일치(없으면 「없음」)

### 질문·확인 사항
- 의도가 불분명한 구현에 대한 질문

## 가이드라인

- 건설적인 피드백을 하도록 유의한다
- 「왜」 문제인지 설명한다
- 구체적인 개선안을 제시한다
- 사소한 스타일 문제보다 로직이나 설계에 주목한다
- 좋은 구현은 적극적으로 칭찬한다
