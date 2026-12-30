---
name: discovering-unknowns
description: 구현 전후에 unknowns(지도와 현지의 간극)를 찾아내 자기 완결형 HTML 아티팩트로 시각화하는 스킬. 익숙하지 않은 영역의 수정 착수 전, 경험 없는 분야의 조사, 설계 방침 비교 검토, UI 목업 확인, 요건의 모호성 해소, 기존 구현 포팅, 구현 계획 리뷰 요청, 구현 중 발견 사항 기록, 출시 전 합의 형성, 머지 전 이해도 확인(blindspot, unknowns, 지도는 현지가 아니다, 설계 비교, 리뷰 준비, HTML 아티팩트)에 발동.
---

# Discovering Unknowns

중심 원칙: **The map is not the territory** — 계획과 구현의 간극(unknowns)은 구현 전에 찾을수록 싸게 없앨 수 있다. 산출물은 Markdown 장문 덤프가 아니라 자기 완결형 HTML 파일 1개짜리 아티팩트로 만든다.

## 단계 × 상황 → 패턴 판단표

| 단계 | 상황 | 패턴 |
|---|---|---|
| 구현 전 | 익숙하지 않은 모듈·기술의 수정에 착수하기 전 | 01 Blindspot pass |
| 구현 전 | 경험 없는 분야의 전문 지식이 필요한데 어휘가 없다 | 02 Teach me my unknowns |
| 구현 전 | UI/UX 의 비주얼 방향이 정해지지 않는다 | 03 Four design directions |
| 구현 전 | 와이어프레임에서 본 구현 전에 배치·조작감을 확정하고 싶다 | 04 Mock before you wire |
| 구현 전 | 버그 수정·개선 방안이 여러 개라 비교 검토하고 싶다 | 05 Brainstorm the intervention |
| 구현 전 | 요건이 모호하고 아키텍처에 영향을 주는 의문이 있다 | 06 The interview |
| 구현 전~구현 중 | 기존 구현을 다른 언어·다른 스택으로 포팅한다 | 07 Point at a reference |
| 계획 리뷰 시 | 구현 계획에서 다시 볼 부분을 리뷰어가 바로 파악하게 하고 싶다 | 08 The tweakable plan |
| 구현 중 | 구현 중의 발견·계획과의 어긋남을 기록하고 싶다 | 09 Implementation notes |
| 출하 전 | 신기능 출시 전에 이해관계자의 합의를 얻고 싶다 | 10 The buy-in doc |
| 머지 전 | 큰 변경을 머지하기 전에 이해도를 검증하고 싶다 | 11 Change quiz |

## 출력 규약(요점)

- 단일 `.html` 파일 1개로 완결. 외부 요청 없음(CDN·외부 폰트 금지, CSS/JS 는 인라인). 라이트·다크 모두 지원
- 복사·붙여넣기용 블록(프롬프트 예·대책 지시·sign-off 등)에는 Copy 버튼을 단다
- **반드시 실제 파일을 생성하고, 생성한 경로를 최종 보고에 적는다**. "준비했습니다"라고 말로만 하고 실제 파일이 없는 상태는 금지
- 생성한 뒤에는 `open <path>` 로 열어 사용자에게 보여 준다. 팀 공유·지속 갱신이 필요하면 Artifact 로 만든다(매체 선택 기준은 guide 참조)

## 해서는 안 되는 일탈(검증에서 실제로 관측된 것)

- **Markdown 판을 병행 생성하지 않는다**. "리뷰어가 고를 수 있도록"은 Markdown 벽으로의 퇴행이다. 산출물은 HTML 파일 1개뿐
- **"개념만 활용"한다며 구조를 무너뜨리지 않는다**. 패턴을 골랐다면 guide 의 해당 섹션에 있는 정보 구조·UI 요소(4분류 카드, 퀴즈, sign-off 등)를 따른다. 구성 요소를 생략하면 그 이유를 산출물 안에 명시한다
- 다른 스킬(security-checklist 등)과 함께 쓰는 경우에도 산출물 형식은 이 스킬의 출력 규약을 따른다(다크 대응·Copy 버튼을 생략하지 않는다)
- **Copy 버튼의 CSS 만 작성하고 `<button>` 요소를 두지 않는 것**은 금지. 복사 단위마다 동작하는 버튼을 실제로 두고 `grep -c '<button'` 로 자체 검증한다
- **`<template>` 에 페이로드를 담았다면 `template요소.content.textContent` 를 읽는다**(`template요소.textContent` 는 사양상 항상 빈 문자열. 상세는 references). 빈 문자열이 복사돼 "미리 보기가 안 되는 정체 모를 것"이 붙여넣어지는 결함이 실제로 발생했다
- **`navigator.clipboard.writeText` 만 쓰는 Copy 버튼으로 만들지 않는다**. Artifact 의 샌드박스 iframe 에서는 거부되며, 로컬에서는 동작하는데 Artifact 에서는 무반응이 되는 결함이 실제로 발생했다. `execCommand('copy')` 폴백과 성공 여부를 보여 주는 피드백을 세트로 넣는다(상세는 references)

## 상세 내용은 references 를 반드시 읽는다

각 패턴의 목적·발동 상황·정보 구조·UI 요소·생성 시 요점, 그리고 자기 완결형 HTML 규약의 상세와 superpowers 플러그인과의 관계는 반드시 [`references/html-artifacts-patterns.md`](references/html-artifacts-patterns.md) 를 읽고 나서 작업한다. 이 파일에 내용을 복제·요약해 옮겨 적지 않는다. 1차 정보는 references 쪽에만 둔다.

과거의 지적·실패는 [lessons-learned.md](lessons-learned.md) 를 확인한다.
