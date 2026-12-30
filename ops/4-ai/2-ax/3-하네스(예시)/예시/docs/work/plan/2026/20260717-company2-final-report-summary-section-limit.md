# company2 최종 면접용 리포트: 요약 아래 항목을 줄여 1페이지에 담기

- 작성일: 2026-07-17
- 브랜치: `feature/company2-final-report-fit-one-page`(`main`에서 생성)
- 관련 PR: #4775(머지 완료. final 탭을 요약만으로 좁히는 변경. 이 작업은 그 후속)

## 배경·목적

- PR #4775에서 company2의 최종 면접용(final) 탭을 「요약」 블록만으로 좁혔지만, **QA 환경에서 확인하면 PDF 1페이지에 들어가지 않는다**.
- 요건은 「이력서와 함께 읽는 것을 전제로 final 리포트를 1페이지에 담는다」.
- 대책으로 **요약 블록 아래에 표시되는 항목(`### 항목명`)의 수를 줄여** 1페이지에 담는다.

## 전제가 되는 구조(파악 결과)

### final 탭의 리포트 계층

```
최종 면접용(final) 탭
├─ 취업 활동의 축에 대해     ← TAB_ORDER.final[0](프론트에서 고정)
│    └─ 【요약】 블록
│         ├─ ### 취업 활동의 축 개요 ┐
│         ├─ ### 중시하는 가치관     │ interview_summary의
│         ├─ ### 축을 갖게 된 배경   │  「### 항목명」
│         └─ ### 기업 선택 기준      ┘  ← 여기가 「요약 아래의 섹션」
└─ 지속 경험에 대해          ← TAB_ORDER.final[1](프론트에서 고정)
     └─ 【요약】 블록
          ├─ ### 〇〇 개요
          ├─ ### 구체적인 활동
          └─ ### 배운 점 …
```

- final 탭: 상위 2개 섹션(취업 활동의 축 / 지속 경험) + 각 섹션의 「요약」 블록만 표시.
- 「요약」 블록의 내용은 `interview_summary`(DB `InterviewSummary.summaryContent`)를
  `parsecompany2Summary`가 `### 항목명` 단위로 분할해 `SummarySection`으로 렌더링.
- **이번에 줄이는 대상 = 이 `### 항목명`(= 요약 내 항목)**.

### 요약 아래의 항목은 「고정 목록이 아니다」

- `### 항목명`은 AI 백엔드(`app1-ai-backend`)의 company2 전용 프롬프트
  `app/yaml/interview_summary/custom/company2/summary.yaml`(gpt-4o-mini)이
  **면접 테마마다 동적으로 생성**한다. 프롬프트는 항목명을 「예」로 제시할 뿐이라 실제 출력은 변동한다.
- 변형(`company2` / `company2_v2` / `company2-ap`)을 확인했으나 모두 항목명은 AI 생성이며,
  고정된 항목 정의(aspects.yaml 상당)는 존재하지 않는다.

프롬프트가 드는 항목명의 「예」:

| 상위 섹션 | 요약 아래의 `### 항목명`(프롬프트의 예) |
| ---------------- | ------------------------------------------------------------------------------------------------------- |
| 취업 활동의 축에 대해 | 취업 활동의 축 개요 / 중시하는 가치관 / 축을 갖게 된 배경 / 기업 선택 기준 |
| 지속 경험에 대해 | (전용 예 없음. 학창 시절 주력 활동/좌절 경험의 예를 따라) 〇〇 개요 / 구체적인 활동 / 유의한 점 / 배운 점 등 |

- 수는 대략 3~4항목/섹션. 상위 2개 × 각 3~4항목 × 글머리 기호가 1페이지를 넘기는 주원인.

### 중요한 공통 제약

- **`interview_summary`는 recruiter 탭과 final 탭이 동일한 데이터를 공유**한다
  (`CompanySectionReport`가 sessionId + sectionName으로 가져오는 같은 레코드를 `variant`로 표시만 나눈다).
- → **백엔드에서 항목 자체를 줄이면 recruiter 탭(전 항목 표시·회귀 없음이 요건)까지 깎이므로 불가**.
  줄이기는 반드시 **프론트의 표시 필터**로 한다.

## 검토한 줄이기 방식

### 방식 A: 수로 줄이기(앞에서 N개 항목) 【채택】

`section-custom-summary-report-company2.tsx`에서 `isFinalReport`일 때 `summarySections`를
`.slice(0, N)` 한다. 화면 렌더링과 클립보드용 `generateMarkdown()` 양쪽에 적용.

- 수정 범위: 프론트 파일 1개(+ 상수 N). 백엔드 불필요.
- 장점: 항목명이 AI 생성이어도 **이름에 의존하지 않고 확실히 동작**. 회귀 위험 극소.
- 단점: 어떤 항목이 남을지는 제어 불가(앞에서부터). 중요 항목이 뒤에 있으면 잘린다.
- 공수: **소(~0.5일)**.

### 방식 B1: 프론트에서만 항목명 화이트리스트 【미채택】

표시하고 싶은 `### 항목명`을 배열로 지정해 `filter` 한다.

- 수정은 프론트 파일 1개만(공수 소).
- ✕ **AI가 생성한 이름과 완전 일치하지 않으면 항목이 사라진다**(「취업 활동의 축 개요」↔「축의 개요」 같은 흔들림으로 빈 화면이 될 위험).
  지속 경험은 전용 프롬프트 예조차 없어 이름이 특히 불안정. 신뢰성이 낮아 미채택.

### 방식 B2: 백엔드에서 항목명 고정 + 프론트에서 화이트리스트 【미채택(향후 검토)】

`app1-ai-backend`의 `summary.yaml`을 수정해 테마별로 `### 항목명`을 고정 출력하게 하고,
프론트에서 이름 일치 필터.

- 「어느 항목을 남길지」를 엄밀하게 제어할 수 있다.
- ✕ 다른 저장소의 수정 + 배포가 필요. 프롬프트 고정이 AI에 먹힐지는 프롬프트 나름.
  기존 DB의 요약은 옛 이름 그대로라, 과거 데이터는 재생성하지 않으면 화이트리스트에 걸리지 않는다.
- 공수: **중~대(1~2일 + 백엔드 PR/배포/데이터 관점)**. 크로스 저장소.
- 「표시 항목을 엄밀하게 지정하고 싶다」는 요건이 강해진 경우에만 향후 검토한다.

### 방식 비교 정리

| 방식 | 수정 범위 | 신뢰성 | 남는 항목 제어 | 공수 | 채택 여부 |
| ------------------------ | ---------------------- | -------------------- | -------------------- | ------------- | -------- |
| A: 수로 줄이기 | 프론트 파일 1개 | ◎ 이름에 의존하지 않고 확실 | △ 앞에서부터만 | 소(~0.5일) | **채택** |
| B1: 프론트에서만 이름 지정 | 프론트 파일 1개 | ✕ 이름 흔들림으로 빈 화면 | ◎ | 소 | 미채택 |
| B2: BE 고정 + 이름 지정 | 프론트+BE(별도 repo) | ○ 고정이 먹히면 안정 | ◎ | 중~대 | 향후 검토 |

### 1페이지 보장 관점(보충)

- 항목 「수」를 줄이는 것이 주 지렛대지만, 항목당 글머리 기호의 분량은 면접 내용에 따라 변동하므로,
  수 필터만으로는 1페이지를 엄밀히 보장할 수 없다.
- 최종적으로 들어맞게 하려면 방식 A와 함께 print/PDF 쪽의 여백·폰트 조정으로도 맞춰 가는 것이 전제(별도).

## 구현 방침(방식 A)

대상 파일: `src/components/shared/section-custom-summary-report/company2/section-custom-summary-report-company2.tsx`

- final(`variant === 'final'`)일 때만 `summarySections`를 앞의 N개 항목으로 좁힌다.
- 화면 렌더링(JSX의 `SummarySection`)과 클립보드용 `generateMarkdown()` **양쪽**에 같은 줄이기를 적용(표시와 복사 내용을 일치시킨다).
- N은 상수로 명시(예: `FINAL_SUMMARY_SECTION_LIMIT`). recruiter / transcript에는 영향을 주지 않는다.

```ts
// 이미지
const FINAL_SUMMARY_SECTION_LIMIT = /* QA에서 결정 */;
const displaySummarySections = isFinalReport
  ? summarySections.slice(0, FINAL_SUMMARY_SECTION_LIMIT)
  : summarySections;
```

## TODO

- [x] `section-custom-summary-report-company2.tsx`에 final 한정 항목 수 줄이기를 구현(`limitSummarySections` / `FINAL_SUMMARY_SECTION_LIMIT = 2`)
- [x] 화면 렌더링·`generateMarkdown()`(클립보드) 양쪽에 적용(`displaySummarySections`를 양쪽에서 사용)
- [x] recruiter 탭이 전 항목 표시 그대로(회귀 없음)인지 확인(`isFinalReport`일 때만 줄임)
- [x] 회귀 테스트 추가(final은 N개 항목으로 좁혀짐 / recruiter는 전 항목 / 상한 이하는 전건 / 빈 배열)
- [x] `npm run format` → type-check → lint → test
- [ ] **N 확정**: QA 실데이터로 「섹션당 몇 항목이면 1페이지에 들어가는지」를 확인하고, 필요하면 `FINAL_SUMMARY_SECTION_LIMIT`(잠정 2)을 조정
- [ ] Storybook / QA에서 final이 1페이지에 들어가는지 확인(print/PDF 조정은 필요에 따라 별도 대응)

## 참고

- 프론트: `src/components/shared/section-custom-summary-report/company2/section-custom-summary-report-company2.tsx`
- 상위: `src/components/contents/company-custom-report/company2/company-custom-report-company2.tsx`(`TAB_ORDER.final`)
- 렌더링: `src/components/shared/summary-section/summary-section.tsx`
- 데이터 취득: `src/app/api/interview-report/[sessionId]/interview-summary/route.ts`
- 백엔드 프롬프트: `app1-ai-backend/app/yaml/interview_summary/custom/company2/summary.yaml`
- 조사 기록: `docs/work/research/2025/20250816-interview-summaries-comprehensive-investigation.md`
