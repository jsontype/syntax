---
name: commit-push
description: 바뀐 파일 중 이번 작업에 속하는 것만 골라 커밋하고 원격에 올린다. 사용자가 "커밋해줘", "푸시해줘", "올려줘" 라고 하거나 /cm 을 입력했을 때 쓴다. PR 을 만들거나 코드를 리뷰할 때는 쓰지 않는다.
allowed-tools: Bash(git status), Bash(git diff *), Bash(git log *), Bash(bash .claude/skills/commit-push/sh/commit-push.sh *)
---

# commit-push

바뀐 파일 중 이번 작업에 속하는 것만 골라 커밋하고 원격에 올린다.

순서와 안전장치는 `sh/commit-push.sh` 에 고정했다.
이 문서는 「어떤 파일을, 어떤 메시지로」 커밋할지만 정한다.

## 순서

1. `git status`, `git diff` 로 바뀐 내용을 본다.
2. 이번 작업에 속하는 파일만 고른다. 관계없는 변경, 임시 파일, `.env` 는 넣지 않는다.
3. 커밋 메시지를 정한다(아래 규칙).
4. 스크립트를 실행한다. git add, commit, push 를 직접 실행하지 않는다.

   ```bash
   bash .claude/skills/commit-push/sh/commit-push.sh -m "<메시지>" <파일> [<파일> ...]
   ```

5. 종료 코드를 보고 다음 행동을 정한다(아래 표).

## 커밋 메시지 규칙

- `종류: 내용` 한 줄, 50자 안팎. 종류는 feat, fix, docs, refactor, test, chore.
- 무엇을 바꿨는지보다 왜 바꿨는지를 적는다.
- 한 커밋에는 한 가지 변경만 넣는다.

## 종료 코드와 다음 행동

| 종료 코드 | 뜻 | 다음 행동 |
|---|---|---|
| 0 | 커밋과 푸시 완료 | 스크립트가 보여 준 커밋과 PR 정보를 사용자에게 알린다 |
| 1 | 안전장치에 걸림 | 스크립트가 적어 준 「다음 행동」을 사용자에게 전하고 지시를 기다린다 |
| 2 | git 명령 실패 | 출력을 읽고 원인을 알린다. `--no-verify` 로 넘어가지 않는다 |
| 64 | 사용법 오류 | 인자를 고쳐 다시 실행한다 |

0 이 아닌 종료 코드를 무시하고 git 명령을 직접 실행해 넘어가지 않는다.

## 시작하기 전에

같은 폴더의 [lessons-learned.md](lessons-learned.md) 를 읽고, 거기 적힌 규칙을 지킨다.
