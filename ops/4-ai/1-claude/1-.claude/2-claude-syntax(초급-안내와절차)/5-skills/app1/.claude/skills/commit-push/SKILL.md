---
name: commit-push
description: 바뀐 파일 중 이번 작업에 속하는 것만 골라 커밋하고 원격에 올린다. 사용자가 "커밋해줘", "푸시해줘", "올려줘" 라고 하거나 /cm 을 입력했을 때 쓴다. PR 을 만들거나 코드를 리뷰할 때는 쓰지 않는다.
allowed-tools: Bash(git status), Bash(git diff *), Bash(git log *), Bash(git add *), Bash(git commit *), Bash(git push *)
---

# commit-push

바뀐 파일 중 이번 작업에 속하는 것만 골라 커밋하고 원격에 올린다.

## 순서

1. `git status`, `git diff` 로 바뀐 내용을 본다.
2. 이번 작업에 속하는 파일만 고른다. 관계없는 변경, 임시 파일, `.env` 는 넣지 않는다.
3. 커밋 메시지를 정한다(아래 규칙).
4. 고른 파일만 `git add -- <파일>` 한다. `git add -A`, `git add .` 는 쓰지 않는다.
5. `git commit -m "<메시지>"` 다음에 `git push origin <지금 브랜치>` 를 한다.

## 커밋 메시지 규칙

- `종류: 내용` 한 줄, 50자 안팎. 종류는 feat, fix, docs, refactor, test, chore.
- 무엇을 바꿨는지보다 왜 바꿨는지를 적는다.
- 한 커밋에는 한 가지 변경만 넣는다.

## 하지 않는 것

- main 에 직접 커밋하지 않는다. main 이면 멈추고 작업 브랜치를 만들지 묻는다.
- `--no-verify`, `--amend`, `push --force` 를 쓰지 않는다.
