# 지원자 리포트: 1문 1답 섹션의 컴피턴시 평가 비표시 대응

## 개요

지원자용 피드백 리포트(`/feedback-report/[sessionId]`)에서, 1문 1답 형식의 섹션(건강 상태·내정 취득 상황)은 컴피턴시 평가 표시를 억제한다.

## 배경·과제

- 1문 1답 섹션은 여러 질문을 전제로 한 컴피턴시 평가 로직에 맞지 않아, 평가가 거의 D가 된다
- 「건강 상태」「내정 취득 상황」 같은 단답·확인형 질문에 컴피턴시 평가(구체성·평가 축)를 내면 지원자·기업 모두에게 혼란을 준다
- 해당 섹션을 쓰는 면접 구성(company33·company31)이 등장했으므로, 지원자 리포트 쪽에서 비표시화가 필요

## 영향을 받는 지원자

| 기업                 | 해당 섹션                                                                 | 설정 출처                                                            |
| -------------------- | ------------------------------------------------------------------------------ | ----------------------------------------------------------------- |
| company33 (`company33`) | `health_condition`(건강 상태에 대해), `offer_status`(내정 취득 상황에 대해) | `app1-ai-backend/app/yaml/interviews/custom/config.company33.yaml`   |
| company31 (`company31`) | `health_condition`(건강 상태에 대해)                                         | `app1-ai-backend/app/yaml/interviews/custom/config.company31.yaml` |

두 회사 모두 `feedback-custom-report` 미등록이므로, default의 `FeedbackReport` 컴포넌트를 사용.

## 설계 판단(결정 완료)

| 논점                                       | 결정                                                                                         | 이유                                                                                                                                                           |
| ------------------------------------------ | -------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 구현 위치                                   | default `FeedbackReport` 안에 분기를 넣는다                                                    | 커스텀 리포트 전체를 만드는 것은 과하다. 차분이 작다                                                                                                       |
| 판정 키                                   | 섹션 `name`(일본어 표시명)                                                            | 기존 company2 방식을 답습. 탭의 실체(`SessionEvaluation.state`)가 일본어명                                                                                |
| 판정 입도                                 | 섹션 단위(기업 코드가 아니라)                                                         | 섹션의 성격이 「1문 1답」인지가 본질. 타사가 채택해도 자동 적용된다                                                                                         |
| 1문 1답 시의 표시 사양(최종)                 | 구체성·특성 박스 비표시／컴피턴시 평가 바 비표시／`CompetencyExplanation`은 표시 | 실기 확인 후, 빈 박스(`-` 표시)를 남기기보다 묶음째 비표시하는 편이 지원자 경험으로서 자연스럽다고 판단                                                   |
| 구현 방식                                   | `CompetencyReport`에 새 prop `isLightVersion`을 추가                                         | 기존 `hideConcretnessOnly`/`hideRatingScales`는 company10 커스텀이 사용 중이므로 그대로 보존. 1문 1답 동작은 의미상 별도 prop으로 표현하는 편이 읽기 쉽다 |
| 공통 상수의 저장 위치                         | `src/types/report-light-sections.ts`                                                         | types 레이어는 최하위라 상수 보관 장소로 적절                                                                                                                   |
| 공통 상수에 포함할 값                         | `'健康状態について'`(건강 상태에 대해), `'内定取得状況について'`(내정 취득 상황에 대해)만                                          | 당장 필요한 2건만. `'転勤の可否について'`(전근 가능 여부에 대해)는 company2 전용 커스텀 리포트 안의 하드코딩으로 완결되어 있어 불필요                                               |
| company2 리팩터링                  | 하지 않음                                                                                     | 최소 차분. company2 전용 컴포넌트의 하드코딩 배열은 그대로                                                                                          |
| app1 쪽(`services/web`)으로의 동기화 | 하지 않음                                                                                     | app1 쪽은 기업 리포트만 있고 지원자 리포트가 없다                                                                                                           |

## 검토한 대안(미채택)

- **B: 커스텀 리포트로 `feedback-custom-report/{company33,company31}/`를 신규 작성** — 코드 중복이 크고, default 수정으로 끝나는 내용치고는 과하다
- **B': 기존 default 리포트에 기업 코드 분기를 넣는다** — 섹션의 성격으로 판정하는 편이 합리적이고, 신규 기업 추가 시의 유지보수 부담도 작다
- **B'': DB에 1문 1답 플래그 컬럼을 추가** — 스키마·마이그레이션·API·관리 화면·양쪽 프런트까지 영향 범위가 넓고, 동적 변경 요구도 없으므로 과하다

## 구현 절차

### Phase 1: 공통 상수 작성

- [ ] `src/types/report-light-sections.ts`를 신규 작성
  - `LIGHT_VERSION_SECTIONS: readonly string[]`를 정의
  - 초기값: `'健康状態について'`(건강 상태에 대해), `'内定取得状況について'`(내정 취득 상황에 대해)
  - `isLightVersionSection(sectionName: string): boolean` 헬퍼 함수를 export

### Phase 2: `CompetencyReport`에 `isLightVersion` prop 추가

- [ ] `src/components/features/competency-report/competency-report.tsx`를 수정
  - Props에 `isLightVersion?: boolean`을 추가
  - `isLightVersion === true`일 때:
    - `concretenessRatings` 블록(구체성·특성) 비표시
    - `ratingScales` 섹션(평가 축 바) 비표시
  - `CompetencyExplanation`(설명 카드) 부분은 변경 없음(그대로 표시)
  - 기존 `hideConcretnessOnly` / `hideRatingScales` props는 변경 없음(company10 커스텀 리포트가 사용하고 있으므로)

### Phase 3: 지원자 리포트(PC판) 수정

- [ ] `src/components/contents/feedback-report/feedback-report.tsx`를 수정
  - `isLightVersionSection`을 import
  - 각 탭의 `<CompetencyReport>` 호출에 `isLightVersion={isLightVersionSection(tab)}`를 추가

### Phase 4: 지원자 리포트(모바일판) 수정

- [ ] `src/components/contents/feedback-report/mobile/feedback-report-mobile.tsx`를 수정
  - 마찬가지로 `isLightVersionSection`을 import하고 `isLightVersion` prop을 추가
  - 기존 `isMobile` prop은 유지

### Phase 5: 동작 확인

- [ ] `npm run format`
- [ ] `npm run type-check`
- [ ] `npm run lint`
- [ ] `npm run test`
- [ ] 개발 서버에서 지원자 리포트를 표시해 다음을 육안 확인
  - 1문 1답 섹션(`'健康状態について'`(건강 상태에 대해), `'内定取得状況について'`(내정 취득 상황에 대해)) 탭: 구체성·특성 블록 비표시, 컴피턴시 평가 바 비표시, 설명 카드는 잔존
  - 그 밖의 섹션: 기존대로 표시(구체성 A/B/C/D 등, 평가 바, 설명 카드)
  - 모바일/PC 모두 기대대로 동작

### Phase 6: PR 작성

- [ ] 신규 브랜치 작성(현재 `feature/company20-applicant-id-scene-rules-v2`이므로 전환 필요)
- [ ] 커밋
- [ ] PR 작성

## 영향 범위

### 직접 영향

- company33 지원자: `health_condition`, `offer_status` 탭에서 컴피턴시 평가 비표시
- company31 지원자: `health_condition` 탭에서 컴피턴시 평가 비표시

### 간접 영향

- default `FeedbackReport`를 쓰는 타사에 `'健康状態について'`(건강 상태에 대해), `'内定取得状況について'`(내정 취득 상황에 대해)라는 섹션명의 탭이 있으면 마찬가지로 비표시가 된다
- 다만 CSV `interview-section-masters`를 보는 한, 이 2개 섹션은 1문 1답 전제의 질문이므로 비표시가 바람직한 동작

### 비영향

- company2 등 feedback-custom-report 등록 완료 기업: 별도 컴포넌트를 쓰므로 변경 없음
- 기업 리포트(채용 담당자용): 변경 없음
- 완료 화면(`Result` / `CustomResultCompany31` 등): 컴피턴시 표시 없음, 변경 없음

## 미확정 사항(구현 후 판단)

- [ ] `LIGHT_VERSION_SECTIONS`에 다른 섹션을 추가해야 하는지
  - 후보: `'転勤の可否について'`(전근 가능 여부에 대해), `'海外転勤の可否について'`(해외 전근 가능 여부에 대해), `'選考状況について'`(전형 상황에 대해), `'勤務地について'`(근무지에 대해), `'交通手段について'`(교통수단에 대해) 등
  - 실운용에서 평가 결과를 보면서 차례로 추가

## 설계 변경(2026-06-04): 범용 리포트 분기 → 커스텀 리포트화

당초에는 default `FeedbackReport` 안에서 `isLightVersionSection(tab)`을 판정해 비표시했으나,
방침을 변경해 **1문 1답 섹션의 비표시를 전용 커스텀 리포트로 분리**했다.

### 변경 이유

- 범용 리포트에 섹션 고유의 비표시 로직을 두면 책임이 섞여 향후 유지보수가 어렵다
- 커스텀 리포트는 기업별로 독립해서 갖는 기존 패턴(company10 등)에 맞춘다

### 라우팅 조사(커스텀화의 전제 확인)

커스텀 리포트는 `/feedback-report/custom/[company]/[sessionId]`에서만 쓰인다.
company33 / company31의 지원자 동선을 추적한 결과, 두 회사 모두 `generateFeedbackReportPath(companyCode, sessionId)`를 거쳐 리포트에 도달하는 것을 확인:

- **company33**: 면접 종료 `/interview-results/report/{sessionId}`(`ResultWithReport`) → `FeedbackReportList` → `HistoryRow` → `generateFeedbackReportPath('company33', …)`
- **company31**: `CustomResultCompany31` → 「피드백 이력」 → `/feedback-history` → `FeedbackReportList` → `HistoryRow` → `generateFeedbackReportPath('company31', …)`

`generateFeedbackReportPath`는 `isCustomReportEnabled(companyCode, 'feedback-report')`가 true면 custom 경로를 반환하므로,
**`CUSTOM_COMPANIES_CONFIG`에 두 회사를 등록하면 지원자 동선이 자동으로 custom 라우트를 탄다(Backend 변경 불필요)**.

### 구현 내용(최종: 기업별로 독립된 커스텀 리포트)

기존 `custom-result` / `feedback-custom-report` 레지스트리와 마찬가지로, **기업 코드마다 컴포넌트 1개를 개별 등록**하는 구성으로 했다.
현시점에서는 1문 1답 섹션의 비표시를 넣지 않고, **내용은 범용 리포트(default `FeedbackReport`)의 전체 복사본**으로 한다(기업 고유의 표시 조정은 향후 각 컴포넌트 안에서 대응).

| 파일 | 변경 |
|---|---|
| `feedback-report/feedback-report.tsx`, `mobile/feedback-report-mobile.tsx` | `isLightVersion` 배선을 **삭제**하고 순수한 범용 리포트로 되돌림 |
| `feedback-custom-report/company33/feedback-custom-report-company33.tsx`(신규) | company33 전용. default 리포트의 전체 복사본(비표시 없음) |
| `feedback-custom-report/company31/feedback-custom-report-company31.tsx`(신규) | company31 전용. default 리포트의 전체 복사본(비표시 없음) |
| `feedback-custom-report/get-company-component.ts` | `company33` / `company31`을 **개별 case**로 각 전용 컴포넌트에 할당 |
| `utils/company-custom-helper.ts` | `CUSTOM_COMPANIES_CONFIG`에 `company33` / `company31`을 등록(`feedback-report: true`, 다른 플래그는 미등록 시 기본값과 일치시켜 동작 중립) |
| `competency-report.tsx`의 `isLightVersion` prop / `types/report-light-sections.ts`(+test) | **삭제**(비표시를 넣지 않으므로 미사용. 회사마다 비표시 규칙이 달라〔company33: 건강 상태＋내정 취득 상황 / company31: 건강 상태만〕 공유 목록은 부적합) |

- 당초에는 공통 컴포넌트＋fall-through로 공유했으나, 기존 패턴(회사별 1컴포넌트)에 맞추기 위해 개별화
- 등록의 동작 중립성: `isChatSidebarVisible`만 미등록 시 기본값이 `true`이고, 다른 플래그는 `false`. 여기에 맞춰 면접·결과 화면의 동작을 바꾸지 않는다
- 1문 1답 섹션의 비표시는 앞으로 각 회사 컴포넌트 안에서 개별 구현한다(기업마다 대상 섹션이 다름)

## 변경 이력

| 날짜       | 변경 내용                                                                                                                                                                                                                                                                      |
| ---------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 2026-05-28 | 초판 작성                                                                                                                                                                                                                                                                      |
| 2026-05-29 | 실기 확인 후, 표시 사양을 「구체성·특성은 표시하되 값을 `-`로, 평가 바는 비표시, 설명 카드는 표시」로 변경. 구현 방식을 `hideConcretnessOnly`+`hideRatingScales`에서 새 prop `isLightVersion`으로 변경. 시드 데이터(`session-company33-001` / `session-company31-001`)를 추가(미커밋) |
| 2026-05-29 | 재검토 결과, 구체성·특성 블록을 `-` 표시로 남기기보다 비표시하는 편이 자연스럽다고 판단. `isLightVersion` 구현을 `subValues` 덮어쓰기에서 「블록 자체를 비표시」로 간소화                                                                                                           |
| 2026-06-04 | 범용 리포트 안의 분기를 그만두고, `company33` / `company31` 전용 커스텀 피드백 리포트(공통 컴포넌트)로 분리. `CUSTOM_COMPANIES_CONFIG` 등록으로 custom 라우트에 동선 연결. 범용 리포트에서 `isLightVersion` 배선 삭제                                                          |
| 2026-06-04 | 기존 패턴에 맞춰 공통 컴포넌트를 없애고 `company33` / `company31` 각각 독립 컴포넌트로 다시 작성. 내용은 범용 리포트의 전체 복사본(1문 1답 비표시는 일단 넣지 않음). 미사용이 된 `isLightVersion` prop과 `report-light-sections.ts`(+test)를 삭제                  |
