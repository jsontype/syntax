---
name: backmerge
description: main 브랜치의 변경을 release/* 브랜치에 날짜순으로 연쇄 머지하고 원격에 push 하는 스킬. `sh/backmerge.sh` 가 연쇄·push·충돌 감지를 일괄 실행한다. 「/backmerge」 커맨드로 수동 호출. 「백머지」「backmerge」「release 브랜치에 main 반영」「릴리스 브랜치 연쇄 머지」 등으로 발동.
---

# backmerge

`main` 의 변경을 `release/*` 브랜치에 날짜순으로 연쇄 머지하고, 진행된 브랜치만 push 한다.

```
main(origin) → release/가장 오래된 것 → … → release/최신
```

## GitHub Actions 에 의한 자동 실행

`.github/workflows/backmerge.yaml` 이 `main` / `release/**` 에 push 할 때마다 같은 `sh/backmerge.sh` 를 실행한다.
충돌이 없는 backmerge 는 손으로 실행하지 않아도 된다.
워크플로의 push(`GITHUB_TOKEN`)로는 `test.yaml` 이 기동되지 않으므로, push 한 브랜치 가운데 `test.yaml` 의 대상 경로에 차이가 있는 것은
워크플로가 `test.yaml` 을 수동 기동(`workflow_dispatch`)한다.
이 워크플로 자체가 실패했을 때(충돌·push 실패·`test.yaml` 기동 실패·타임아웃)와, 기동한 `test.yaml` 이 실패했을 때는
`notify-release-test-failure.yaml` 이 Slack(시크릿 `SLACK_WEBHOOK_URL` 의 Incoming Webhook)에 알린다.

이 스킬을 손으로 실행하는 것은 워크플로가 실패했을 때이다.

- **충돌**: 자동 해결은 하지 않고 연쇄를 멈추며 잡이 실패한다. 충돌한 브랜치·파일과 미처리 브랜치는
  job summary 에 나온다. 로컬에서 이 스킬을 실행하고 아래 「종료 코드와 Claude 의 대응」의 `3` 에 따라 해결한다
- **push 실패**: 이유는 잡 로그에 나온다
- **`test.yaml` 기동 실패**: backmerge 자체는 완료됐으므로 로컬에서 이 스킬을 실행해도 아무 일도 일어나지 않고 `test.yaml` 도 기동되지 않는다.
  job summary 의 「기동 실패」에 나온 브랜치마다 `gh workflow run test.yaml --ref <branch>` 를 손으로 실행한다

## 실행

```bash
bash .claude/skills/backmerge/sh/backmerge.sh
```

이 스크립트 하나로 「사전 확인 → fetch → stale 로컬 브랜치 청소 → 연쇄 머지 → push → 원래 브랜치 복귀 → 리포트」까지 완결된다. 동작 사양은 스크립트 본체의 헤더 주석을 참조(구현이 진실).

환경 변수로 덮어쓰기 가능(선택): `MAIN_BRANCH`(기본 `main`) / `REMOTE`(기본 `origin`).

## 종료 코드와 Claude 의 대응

| 종료 코드 | 의미 | Claude 의 대응 |
|---|---|---|
| `0` | 정상 종료 | 스크립트 출력의 「push 완료／차이 없음」을 그대로 사용자에게 보고한다 |
| `1` | 전제 에러(커밋하지 않은 변경·release 브랜치 없음 등) | 에러 내용을 전하고 해소 방법(stash 등)을 안내한다 |
| `3` | 충돌로 중단(머지 진행 중인 상태로 정지)／원격에 fast-forward 불가로 중단 | 스크립트가 출력한 충돌 파일과 계속 절차를 사용자에게 전한다. **자동 해결은 하지 않는다** |

## 파일 구성

```
.claude/skills/backmerge/
├── SKILL.md                              # 이 파일(사용법)
└── sh/
    ├── backmerge.sh                      # 연쇄 백머지 본체(사양은 헤더 주석 참조)
    └── cleanup-stale-release-branches.sh # stale 로컬 release/* 청소 헬퍼
```
