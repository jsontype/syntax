---
name: work-logging
description: |
  docs/work/에 작업 문서(조사·논의 포인트·설계와 구현 TODO·버그)를 만들 때의 분류 담당.
  작업 문서를 새로 만들거나, 어느 유형(research / discussion / plan / bug)인지 헷갈리거나, 저장 위치·파일명을 질문받았거나,
  조사 결과나 구현 계획을 파일로 남기고 싶은 상황에서 발동.
allowed-tools: Read, Grep, Glob, Write, Edit
---

# Work Logging Skill - 작업 문서 분류

`docs/work/`의 작업 문서는 4가지 유형. 규칙 전문은 [`docs/work/README.md`](../../work/README.md), 서식은 `docs/work/_template/<유형>.md`.

## 유형 고르기

| 유형         | 두는 것                                                           | 시작점이 되는가 |
| ---------- | ------------------------------------------------------------------ | ------------ |
| research   | 현재 상태가 어떤지에 대한 사실. 판단·제안은 쓰지 않는다                 | 된다         |
| discussion | 결정해야 할 논점, 선택지, 결정과 이유                                 | 되지 않는다     |
| plan       | 결정에 기반한 설계와, 설계에서 도출하는 구현 TODO                          | 되지 않는다     |
| bug        | 어느 환경에서 무엇이 일어났는지, 원인, 수정 필요 여부. 수정 설계는 쓰지 않는다     | 된다         |

논의 또는 설계 판단이 필요한 일만 문서를 만든다. 단순한 기능 추가·수정은 쓰지 않는다. bug의 코드 수정은 규모에 관계없이 discussion → plan을 만든다.

## 저장 위치와 파일명

`docs/work/<유형>/<YYYY>/YYYYMMDD-slug.md`

- 날짜와 연도는 작성일. slug는 ASCII kebab-case
- 같은 테마는 같은 slug(bug는 증상, 그 외는 테마. bug를 시작점으로 하는 discussion / plan은 bug의 slug를 이어받는다)
- 유형은 디렉터리로 나타낸다. 접미사는 붙이지 않는다

## 작성하기

1. `docs/work/_template/<유형>.md`를 복사해 저장 위치에 만든다
2. 제목 바로 아래의 주석에 따라 채운다. 채운 절의 주석만 지운다
3. 헤더의 「이 파일의 역할」에 상류·하류 링크를 쓴다
