---
name: pr
description: 지금 브랜치의 변경으로 PR(풀 리퀘스트)을 만든다. 사용자가 "PR 만들어줘", "PR 올려줘" 라고 하거나 /pr 을 입력했을 때 쓴다. 커밋만 할 때는 commit-push 스킬을 쓴다.
allowed-tools: Bash(git status), Bash(git diff *), Bash(git log *), Bash(git branch *), Bash(bash .claude/skills/pr/sh/quality-gate.sh), Bash(gh pr create *), Bash(gh pr view *)
---

# pr

품질 게이트를 통과한 변경만 PR 로 올린다.

## 순서

1. 게이트를 돌린다.

   ```bash
   bash .claude/skills/pr/sh/quality-gate.sh
   ```

2. 종료 코드를 보고 다음 행동을 정한다(아래 표). 0 이 아니면 PR 을 만들지 않는다.
3. 기준 브랜치(base)를 정한다. 모르면 사용자에게 한 줄로 묻는다. 짐작으로 정하지 않는다.
4. `git log <base>..HEAD --oneline`, `git diff <base>...HEAD --stat` 으로 무엇이 바뀌었는지 정리한다.
5. PR 을 만든다. `--base` 는 반드시 적는다.

   ```bash
   gh pr create --base <base> --title "<제목>" --body "<본문>"
   ```

6. 만든 PR 의 주소를 사용자에게 알린다.

## 종료 코드와 다음 행동

| 종료 코드 | 뜻 | 다음 행동 |
|---|---|---|
| 0 | 전부 통과 | 3번으로 간다 |
| 1 | 문법 검사 실패 | 출력에 나온 파일을 고치고 게이트를 다시 돌린다 |
| 2 | `.only` / `.skip` 이 남아 있음 | 표시를 지운다. 테스트를 살릴 수 없으면 멈추고 사용자에게 묻는다 |
| 3 | 테스트 실패 | 코드를 고친다. 테스트를 고쳐서 통과시키지 않는다 |
| 64 | git 저장소 밖 | 저장소 안에서 다시 실행한다 |

같은 종료 코드로 두 번 연속 실패하면 멈추고, 무엇을 시도했는지 사용자에게 보고한다.

## PR 본문 형식

```
## 왜
(이 변경이 필요한 이유 1~3줄)

## 무엇을
- (바뀐 점)

## 확인한 것
- 품질 게이트 통과
- (손으로 확인한 것이 있으면 적는다)
```

## 하지 않는 것

- 게이트를 건너뛰지 않는다. 게이트가 틀렸다고 생각하면 멈추고 사용자에게 알린다.
- PR 을 머지하지 않는다. 머지는 사람이 한다.
