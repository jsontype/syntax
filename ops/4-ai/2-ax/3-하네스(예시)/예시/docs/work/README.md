# docs/work/

논의나 설계 판단이 필요한 작업의 문서를 둔다. 단순한 기능 추가·수정에는 쓰지 않는다.
단, bug의 코드 수정은 규모와 관계없이 discussion → plan을 만든다.
리뷰가 끝나 영구 보관할 문서(요건·설계·운영 절차)는 `docs/`의 해당 폴더(`docs/design`, `docs/operations` 등)에 둔다.

## 구성

```
docs/work/
├ README.md
├ _template/        research.md / discussion.md / plan.md / bug.md
├ research/YYYY/    조사. 사실만 둔다
├ discussion/YYYY/  논의 포인트. 논점과 그 결정·경위
├ plan/YYYY/        설계와 거기서 도출한 구현 TODO
└ bug/YYYY/         버그. 환경·증상·원인·수정 필요 여부(·사후 대응)
```

## 유형 고르기

| 유형       | 두는 것                                                                         | 두지 않는 것                            | 시작점이 될 수 있는가 |
| ---------- | ------------------------------------------------------------------------------- | --------------------------------------- | --------------------- |
| research   | 현재 상태가 어떤지에 대한 사실. 근거는 `file:line`·로그·SQL 결과                | 판단·제안(→ discussion)                 | 된다                  |
| discussion | 결정해야 할 논점, 선택지, 결정과 그 이유                                        | 사실의 재게재(→ research), 설계(→ plan) | 안 된다               |
| plan       | 결정에 따른 설계와, 설계에서 도출한 구현 TODO                                   | 결정의 경위(→ discussion)               | 안 된다               |
| bug        | 어떤 환경에서 무슨 일이 일어났고, 원인은 무엇이며 수정이 필요한지. 사후 대응 보고 | 수정 설계(→ discussion → plan)          | 된다                  |

## 경계 판정

- 1 파일 1 책임. 사실이 판단의 근거라도 판단하는 문장은 research에 쓰지 않는다
- bug는 「발생한 증상」의 기록이다. 특정 결함을 전제하지 않는 현황 파악은 research
- plan에는 기존 코드의 근거를 다시 싣지 않는다. research / bug의 해당 절로 링크한다
- 결정자의 판단을 구한 선택만 discussion에 둔다. 담당자가 정해도 되는 설계상의 선택은 plan의 §설계에 한 줄로 남긴다
- bug의 §사후 대응에는 이미 한 연락·보고와 그 결과를 쓴다. 앞으로의 기술 대책은 discussion → plan
- bug 조사가 증상과 무관한 횡단 조사로 번지면 research를 새로 만들고 bug에서 링크한다

## 네 유형에 넣지 않는 것

- QA / PR 체크리스트, 진행표 → plan의 TODO에 넣는다. 별도 파일로 만들지 않는다
- 운영 SQL·절차 → `docs/operations` 또는 해당 skill
- 외부에 제출하는 답변서(보안 체크 등) → `docs/` 또는 해당 skill의 references
- 회의록은 만들지 않는다. 논점은 discussion, 사실은 research로 나눈다

## 연쇄

시작점은 bug와 research.

- research → discussion → plan → 구현 PR
- bug → 수정이 필요 없으면 bug에서 끝난다. 수정한다면 discussion → plan → 구현 PR. bug에서 곧바로 PR로 가지 않는다
- 문구만 바꾸는 수정은 bug 파일을 만들지 않는다
- 자명한 최소 수정이라도 discussion은 만든다. 논점 1건에 「검토한 대안 없음」과 「수정하지 않을 경우의 영향」을 쓴다
- discussion 없는 plan은 만들지 않는다
- 원인을 특정하지 못할 때의 로그 추가는 조사의 연장이다. bug의 §미확정 사항에 적고, 로그 추가 PR은 bug에서 링크한다. 원인이 확정되면 §원인을 갱신하고 discussion으로 넘어간다

같은 주제의 문서는 slug를 맞추고, 각 파일의 「이 파일의 역할」에서 상류·하류를 링크한다.

## 이름 짓기

`<유형>/<YYYY>/YYYYMMDD-slug.md`

- 날짜는 작성일. 연도 디렉터리는 작성일의 연도
- slug는 ASCII kebab-case. 같은 주제는 같은 slug
- slug는 bug라면 증상(`feedback-report-500`), 그 밖에는 주제(`login-methods`). bug에서 시작한 discussion / plan은 bug의 slug를 이어받는다
- 같은 유형·같은 주제·같은 날짜로 문서를 늘리지 않는다. 기존 파일을 갱신한다
- 같은 증상의 재발·파생은 새 bug를 만들지 않고 기존 bug에 덧붙인다
- 만든 뒤에는 파일을 옮기거나 이름을 바꾸지 않는다(링크가 끊기지 않도록)
- 해를 넘기는 연쇄는 각각 작성한 해의 디렉터리에 둔다. 링크는 `work/` 아래의 경로로 쓴다
- 유형은 디렉터리로 나타낸다. `-investigation`, `-plan` 같은 접미사는 붙이지 않는다
- bug의 사후 대응(고객용 경위서·사내 리포트)은 bug 파일의 §사후 대응에 쓴다. 별도 파일로 만들지 않는다

## 공통 헤더

모든 유형에서 맨 앞에 둔다.

```
작성일: YYYY-MM-DD
최종 갱신: YYYY-MM-DD
상태: 진행 중 | 완료 | 보류 | 취소
```

이어서 `## 이 파일의 역할`에 무엇을 두고 무엇을 두지 않는지 1~2줄과 상류·하류·관련 링크를 쓴다.

## 완료 조건

- research: 목적의 질문에 답이 나왔다
- discussion: 모든 논점이 결정 또는 미채택이 되었다
- plan: 모든 Step이 `[x]`이고 PR 번호가 적혀 있다. 멈춘 Step에는 이유가 적혀 있다
- bug: 수정 필요 여부가 정해졌다. 수정이 필요하면 plan이 완료되어 PR 번호가 옮겨 적혀 있다
