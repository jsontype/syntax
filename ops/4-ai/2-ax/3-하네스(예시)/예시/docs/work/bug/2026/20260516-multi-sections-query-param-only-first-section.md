# sections 쿼리 파라미터로 여러 섹션을 지정하면 첫 섹션만으로 면접이 종료된다

쿼리 파라미터 `sections`에 여러 섹션(예: `gakuchika,strength`나 `gakuchika,strength,self_pr`)을 지정하면 기대한 전체 섹션으로 면접이 진행되지 않고 첫 섹션(`gakuchika`)만으로 면접이 종료된다. 1개 섹션을 지정하면 정상 동작한다.

- **발견일**: 2026-05-16
- **발견자**: QA 팀
- **대상 PR**: L388(쿼리 파라미터로 섹션을 제어할 수 있게 하는 대응) ※PR 번호는 미확정
- **반영 대상 브랜치**: `release/20260518`
- **환경**: development(QA 환경)
- **재현 URL**:
  - 2개 섹션: `https://app.development.app2.app0-dev.example/?company_code=qa_test_company&job_code=qa_job_no_config&interview_scene=selected&interview_url=/v2/interview/selected&sections=gakuchika,strength`
  - 3개 섹션 중 면접 중 URL: `https://app.development.app2.app0-dev.example/v2/interview/selected/7d0d0530-fb31-4896-a3b3-ce3[…]Fselected&sections=gakuchika%2Cstrength%2Cself_pr`
- **대상 기업**: qa_test_company(`qa_test_company`) / 잡 코드: `qa_job_no_config`
- **디바이스**: 기재 없음
- **표시 에러/증상**: 여러 섹션을 지정해도 첫 섹션(학창 시절 주력 활동)이 끝나면서 면접 전체가 종료된다

---

## 1. QA 관점/기대값/실제 동작

### 1.1 QA 시트 행(원문)

> 항목: L388(쿼리 파라미터로 섹션을 제어할 수 있게 하는 대응)
>
> QA 확인 관점:
> ▪️ 환경
> ·development(QA 환경)
>
> ▪️ 관점
> ·쿼리 파라미터로 지정한 전체 섹션(예: gakuchika, strength, self_pr)으로 면접이 진행된다
>
> ▪️ URL
> ·QA 환경(2개 섹션): https://app.development.app2.app0-dev.example/?company_code=qa_test_company&job_code=qa_job_no_config&interview_scene=selected&interview_url=/v2/interview/selected&sections=gakuchika,strength
> ·QA 환경(3개 섹션 중 면접 중 URL): https://app.development.app2.app0-dev.example/v2/interview/selected/7d0d0530-fb31-4896-a3b3-ce3[…]Fselected&sections=gakuchika%2Cstrength%2Cself_pr
>
> PR: L388(PR 링크·번호는 미확정)

결함 내용(원문):
> 1개 섹션인 경우는 문제없어 보이지만, 2개 이상의 섹션을 지정하면 첫 섹션(학창 시절 주력 활동)만으로 면접이 끝나 버린다.
>
> - 재현 URL(2개 섹션): 학창 시절 주력 활동 + 강점 설정인데 학창 시절 주력 활동만으로 면접 종료
> - 재현 URL(3개 섹션 중 면접 중 URL): 학창 시절 주력 활동 + 강점 + 자기 PR 설정인데 학창 시절 주력 활동만으로 면접 종료

관련 정보(원문):
> - 관련 PR: L388(쿼리 파라미터로 섹션을 제어하는 대응)
> - 관련 E2E 테스트: `src/e2e/specs/flows/companies/qa-test-company/multi-sections`
> - 환경: development(QA 환경)
> - 보고처: QA 팀

QA 시트 정보(원문):
> - 항목: L388
> - 기대값: 쿼리 파라미터로 지정한 전체 섹션(예: gakuchika, strength, self_pr)으로 면접이 진행된다
> - 실제 동작: 쿼리 파라미터로 여러 섹션을 지정하면 첫 섹션(gakuchika)만으로 면접이 종료

### 1.2 기대값과 실제 동작 대비

| | 기대값(QA 관점) | 실제 동작(QA에서 관측) |
|---|---|---|
| 결과(2개 섹션: `gakuchika,strength`) | 학창 시절 주력 활동 → 강점 순으로 2개 섹션을 실시하고 면접 종료 | 학창 시절 주력 활동만 실시하고 면접이 종료 |
| 결과(3개 섹션: `gakuchika,strength,self_pr`) | 학창 시절 주력 활동 → 강점 → 자기 PR 순으로 3개 섹션을 실시하고 면접 종료 | 학창 시절 주력 활동만 실시하고 면접이 종료 |
| 결과(1개 섹션) | 지정 섹션만으로 면접이 종료 | 기대대로 동작(문제없어 보임) |
| 표시/상태 | 각 섹션 전환이 발생한다 | 첫 섹션 완료와 함께 면접 종료 상태로 전환 |
| 후속 동작 | 전체 섹션 완료 후에만 종료 처리 | 1개 섹션 완료로 종료 처리가 실행됨 |

---

## 2. 재현 절차·재현성

### 2.1 재현 절차

#### 케이스 A: 2개 섹션 지정

1. 아래 재현 URL에 접속
   ```
   https://app.development.app2.app0-dev.example/?company_code=qa_test_company&job_code=qa_job_no_config&interview_scene=selected&interview_url=/v2/interview/selected&sections=gakuchika,strength
   ```
2. 면접 플로를 시작한다
3. 학창 시절 주력 활동 섹션을 실시·완료한다
4. 강점 섹션으로 넘어가지 않고 면접이 종료되는 것을 관측한다

#### 케이스 B: 3개 섹션 지정(면접 중 URL에서 재개)

1. 아래 재현 URL에 접속(`sections=gakuchika,strength,self_pr`을 포함한 면접 중 URL)
   ```
   https://app.development.app2.app0-dev.example/v2/interview/selected/7d0d0530-fb31-4896-a3b3-ce3[…]Fselected&sections=gakuchika%2Cstrength%2Cself_pr
   ```
2. 학창 시절 주력 활동 섹션을 실시·완료한다
3. 강점·자기 PR 섹션으로 넘어가지 않고 면접이 종료되는 것을 관측한다

### 2.2 재현성·커버리지

| 시도 조건 | 결과 |
|---|---|
| 1개 섹션 지정(`sections=gakuchika` 등) | ✅(문제없어 보인다는 보고) |
| 2개 섹션 지정(`sections=gakuchika,strength`) | ❌(학창 시절 주력 활동만으로 면접 종료) |
| 3개 섹션 지정(`sections=gakuchika,strength,self_pr`) | ❌(학창 시절 주력 활동만으로 면접 종료) |
| 면접 톱 URL에서 시작하는 플로(케이스 A) | ❌ |
| 면접 중 URL에서 재개하는 플로(케이스 B) | ❌ |
| PC / Chrome | 미검증(QA 디바이스 정보 기재 없음) |
| 모바일 / iOS Safari | 미검증 |
| 다른 기업 코드 | 미검증(`qa_test_company`만) |
| 다른 `interview_scene` / `interview_url` 조합 | 미검증(`selected` / `/v2/interview/selected`만) |

### 2.3 첨부 자료

- 동영상: 미제공
- 스크린샷: 미제공
- 브라우저 콘솔 로그: 미제공
- 관련 E2E 테스트: `src/e2e/specs/flows/companies/qa-test-company/multi-sections`(QA에서 언급. 내용은 본 페이즈에서는 읽지 않음)

---

## 보충: 미확정 정보(Phase 2 이후 확인이 필요한 사항)

- **대상 PR 번호**: 「L388」은 QA 시트상의 항목 번호로 보이나 대응하는 GitHub PR 번호가 제시되지 않음
- ~~**반영 대상 브랜치**: `main`인지 `release/YYYYMMDD`인지 기재 없음~~ → `release/20260518`로 판명(2026-05-16 보완)
- **발생 디바이스**: QA에서 사용한 디바이스(OS / 브라우저)가 기재되지 않음
- **첨부 자료**: 재현 동영상·브라우저 콘솔 로그·녹화 등의 증적 미제공
- **다른 섹션 조합**: `strength,self_pr`처럼 `gakuchika`를 포함하지 않는 여러 섹션 지정 시의 동작은 미검증
- **URL 내 생략 부분**: 케이스 B의 재현 URL에 `7d0d0530-fb31-4896-a3b3-ce3[…]` 생략 있음. 실제 세션 ID 특정이 필요하면 전체 URL을 취득한다

---

## 3. 코드 조사 결과

조사 대상 브랜치:
- app1-frontend: `release/20260518`
- app1-ai-backend: `release/20260518`

조사 범위: 프론트엔드와 AI 백엔드 양쪽을 대상(쿼리 파라미터 해석부터 섹션 전환 로직까지 두 저장소에 걸쳐 있으므로).

### 3.1 L388 관련 PR 특정

QA 시트상의 「L388」은 **「여러 섹션 연결 면접」 기능**의 총칭이며, 설계 문서는 `docs/work/plan/2026/20260428-multi-section-interview-implementation.md` / `20260428-multi-section-interview-pr-checklist.md` / `20260428-multi-section-interview-release-plan.md` 3개가 있다. 10개 이상의 PR로 구성되며 `release/20260518`까지 머지된 주요 PR은 다음과 같다.

**app1-frontend(`release/20260518` 반영 완료)**
- PR-3 (#3828) `feature/multi-section-query-parser` — `parseSectionsQuery()` 추가(`src/utils/query-params.ts`)
- PR-8 (#3864) `feature/multi-section-entry-page` — `/v2/interview/selected/{[sessionId],check-job-state,layout,page}.tsx` 추가
- PR-9 (#3865) `feature/multi-section-dialogue-flow` — v1/v2의 `use-get-dialogue-request.hook.ts`를 selected scene 대응으로 변경(`searchParams.get('sections')` → API 페이로드의 `sections`)
- 관련 E2E (#3881, #3890, #3926) — E2E spec 추가·정리

**app1-ai-backend(`release/20260518` 반영 완료)**
- PR-1 상당 (#1554) `feature/multi-section-selected-yaml` — `app/yaml/interviews/selected/config.v2.yaml` 추가(`num_sections: 1`, `options: []`로 기동)
- PR-2 상당 (#1555) `feature/multi-section-transition-filter` — `SectionTransitionManager`에 `requested_sections` 필터 추가
- (#1562) `feature/multi-section-resolver-selected-options` — `InterviewConfigResolver._build_selected_options()`에서 SELECTED_AVAILABLE_SECTIONS로부터 options[]를 동적 주입
- (#1576) `feature/multi-section-dialogue-wiring` — DialogueManager에 `requested_sections` 인자 추가
- (#1582) `fix/multi-section-dialogue-config-resolver` — DialogueManager가 resolver를 경유해 config를 가져오도록 수정

**app1-frontend에서 `release/20260518`에 반영되지 않은 PR**(PR 체크리스트에는 있으나 미머지):
- PR-4 multi-section용 Jotai atom(`requestedSectionsAtom` / `completedSectionsAtom` / `sectionProgressAtom`) → `interview-screen-atoms.ts`에 해당 atom이 없는 것으로 확인 완료
- PR-7 middleware의 `saveQueryParams`에 `sections` 추가 → `src/middleware.ts`의 `saveQueryParams([...])`에 `sections`가 포함되지 않은 것으로 확인 완료
- PR-10 진행 표시기·종료 화면의 multi-section 대응

### 3.2 `sections` 쿼리 파라미터 처리 위치

#### 3.2.1 서버 컴포넌트(페이지)에서의 해석

`src/app/v2/interview/selected/[sessionId]/page.tsx:24-28`

```ts
const sectionsParam = typeof searchParams.sections === 'string' ? searchParams.sections : null;
const sections = parseSectionsQuery(sectionsParam);
if (sections.length === 0) {
  redirect('/home');
}
```

- `sections` 쿼리의 존재 확인·빈 배열 가드(비어 있으면 `/home`으로 리다이렉트).
- 그러나 **이 `sections` 변수는 `InterviewComponent`(`InterviewScreenV1STT` / `InterviewScreenV1VAD`)에 props로 전달되지 않는다**(같은 파일 `42-58행`의 `<InterviewComponent ... />` 호출 참조). `sceneType="selected"`만 전달한다.

#### 3.2.2 클라이언트 컴포넌트(dialogue hook)에서의 재취득

`src/components/features/engine1-viewer/hooks/use-get-dialogue-request.hook.ts:93-103`(v1)  
`src/components/features/v2/engine1-viewer/hooks/use-get-dialogue-request.hook.ts`(v2, 동등한 수정)

```ts
let interviewType: string | null;
let sections: string[];
if (sceneType === SELECTED_SCENE_TYPE) {
  interviewType = null;
  sections = parseSectionsQuery(searchParams?.get('sections') ?? null);
} else {
  const interviewUrl = Cookies.get('interview_url') || null;
  const parsed = parseInterviewUrl(interviewUrl);
  interviewType = parsed.interviewType;
  sections = parsed.sections;
}
```

- selected scene인 경우 `useSearchParams()`로 URL 쿼리에서 `sections`를 다시 가져온다(페이지 계층에서 props로 전달받는 것이 아니라 hook이 직접 `useSearchParams`를 사용).
- 취득한 `sections` 배열을 `requestData.sections`에 담아 `POST /api/interview_response`로 AI 백엔드에 전송.

#### 3.2.3 AI 백엔드 측의 수신

`app1-ai-backend/app/api/v1/interview_response.py` → `DialogueManager(requested_sections=request.sections, ...)` → `SectionTransitionManager(requested_sections=requested_sections, ...)`

`app1-ai-backend/app/services/section_transition_manager.py:148-186`의 `_filter_options_by_requested_sections()`에서 `options[]`를 `requested_sections`로 **필터하면서 지정 순서로 재정렬**한다(구현은 올바름).

### 3.3 섹션 전환 로직(확정 사실 B를 설명할 수 있는 동작)

**해당 코드**: `app1-ai-backend/app/services/section_transition_manager.py:46-57` 및 `253-256`

`SectionTransitionManager.__init__()`:

```python
self.config_yaml = config_yaml

self.num_sections = config_yaml["num_sections"]   # ← (A) YAML 값 그대로
self.section_fixed_opening = config_yaml["sections"]["fixed_opening"]
self.section_fixed_closing = config_yaml["sections"]["fixed_closing"]
self.section_options = self._validate_and_normalize_orders(
    self._filter_options_by_requested_sections(   # ← (B) options만 필터
        config_yaml["sections"]["options"],
        requested_sections,
    )
)
```

`get_next_section()`(253-256행):

```python
# 지금까지 한 질문이 num_sections에 도달했으면 closing으로 전환한다
if len(self.asked_questions) >= self.num_sections:
    closing_section_name = self.section_fixed_closing[0]["name"]
    return self.section_status_list[closing_section_name]
```

`app1-ai-backend/app/yaml/interviews/selected/config.v2.yaml:1-12`:

```yaml
label: selected

# num_sections는 런타임에 request.sections의 길이로 덮어써진다
num_sections: 1
...
sections:
  fixed_opening:
    - name: initial
      ...
  fixed_closing:
    - name: closing
      ...
  options: []
```

**사실 B를 설명할 수 있는 동작**(추측의 근거도 명시):

- YAML 주석에는 「`num_sections`는 런타임에 `request.sections`의 길이로 덮어써진다」고 명기되어 있으나, **`SectionTransitionManager.__init__`의 코드상 그 덮어쓰기 처리가 존재하지 않는다**. `requested_sections`로 필터하는 것은 `section_options`뿐이고, `self.num_sections`에는 `config_yaml["num_sections"]`(=1)가 그대로 대입된다.
- 결과적으로 `requested_sections=['gakuchika','strength']`든 `requested_sections=['gakuchika','strength','self_pr']`든 `num_sections = 1` 그대로다.
- `get_next_section()`은 `len(self.asked_questions) >= 1`이면 closing으로 분기하므로, **첫 options 섹션(gakuchika)이 `asked_questions`에 append된 다음 호출에서 즉시 closing용 status_list를 반환한다**.
- closing status_list가 소비되면 AI 응답에 `is_finished=true`가 포함되어 프론트 쪽(후술 3.4)에서 면접 전체가 종료된다.
- **1개 섹션 지정 시 정상 동작하는 이유**: `requested_sections=['gakuchika']`일 때는 `num_sections=1`과 일치하므로, 우연히 「1개 섹션 완료로 closing」이 기대 동작(=1개 섹션 면접의 올바른 동작)과 구별되지 않아 QA에서도 문제로 인식되지 않는다.

이는 확정 사실 A(1개 섹션에서는 정상), 확정 사실 B(2개 섹션 이상에서는 첫 섹션 완료 시 면접 종료)를 모두 모순 없이 설명한다.

**뒷받침**: YAML 주석 자체가 「`num_sections`는 런타임에 덮어써진다」고 명언하고 있으므로 이는 **구현 누락**(코드상 덮어쓰기의 결락)으로 읽힌다. AI 백엔드 쪽 어딘가에서 `num_sections`를 갱신할 생각이었으나 그 구현이 SectionTransitionManager / DialogueManager / InterviewConfigResolver 어디에도 들어가 있지 않다. `InterviewConfigResolver._resolve_from_yaml()` 및 `_set_interview_config()`(192-355행)를 전 행 확인했으나 `num_sections`를 바꾸는 행은 없다.

#### 3.3.1 프론트엔드 측의 종료 판정

`src/components/features/engine1-viewer/engine1-viewer.tsx:198-204`（v1）:

```ts
request.onEnded = () => {
  if (request.is_finished) {
    transition('INTERVIEW_FINISHED');
  } else {
    transition('VH_STOPS_SPEAKING');
  }
};
```

`src/components/features/v2/engine1-viewer/components/vh-orchestrator.tsx:138-145`（v2）:

```ts
createResponse(userSendMessageRequest, turn, (isFinished) => {
  const transition = store.get(transitionScreenAtom);
  if (isFinished) {
    transition?.('INTERVIEW_FINISHED');
  } else {
    transition?.('VH_STOPS_SPEAKING');
  }
})
```

- 프론트는 AI 응답의 `is_finished`를 **면접 전체의 종료**로 직접 취급한다.
- 멀티 섹션을 고려한 「전체 섹션이 완료될 때까지 `is_finished`를 보류하는」 처리는 없다.
- 다만 AI 쪽에서 `num_sections`가 올바르게 갱신되면 AI는 「전체 섹션 완료 후에만 `is_finished=true`」를 반환할 것이므로 프론트 쪽 현재 구현으로도 정합한다.
- 바꿔 말하면 **이번 증상의 주원인은 AI 백엔드의 `num_sections` 미갱신**이며, 프론트엔드의 종료 판정 로직 자체에서는 결함이 확인되지 않는다.

### 3.4 영향 범위

#### 3.4.1 해당 코드의 호출원·호출 대상

**app1-ai-backend 측**:
- 해당: `app/services/section_transition_manager.py:46-57`(`__init__`의 `num_sections` 대입)
- 호출원: `app/services/dialogue_manager.py:91-94`(`SectionTransitionManager(config_yaml=..., requested_sections=...)`)
- num_sections 사용 위치: 같은 파일 253-256(`get_next_section`의 closing 분기)
- DialogueManager의 호출원: `app/api/v1/interview_response.py:143`(`interview_response`, `is_finished`, `post_section`, `post_sub_status` 생성 경로 전체)

**app1-frontend 측**:
- 해당(증상의 전파 경로): `src/components/features/engine1-viewer/engine1-viewer.tsx:198-204` 및 `src/components/features/v2/engine1-viewer/components/vh-orchestrator.tsx:138-145`
- `is_finished`의 공급원: `src/components/features/engine1-viewer/hooks/use-get-dialogue-request.hook.ts:131` 및 v2 버전의 동등한 위치
- 페이지 계층: `src/app/v2/interview/selected/[sessionId]/page.tsx`(sections를 해석하지만 InterviewComponent에 전달하지 않음. dialogue hook이 `useSearchParams`로 별도 취득하는 형태)

#### 3.4.2 파급되는 기능

- **기존 scene에는 영향 없음**: `requested_sections`는 selected scene에서만 전송되고, 그 외 scene(trial / focused / custom)에서는 Cookie 경유의 `parseInterviewUrl` 루트를 탄다. AI 쪽에서도 `requested_sections=None`일 때 `_filter_options_by_requested_sections`는 `options`를 그대로 반환하므로 `num_sections`도 기존 YAML 값으로 동작한다(기존 scene의 YAML은 `num_sections >= 2`).
- **multi-section의 모든 패턴에 영향**: 2개 섹션 / 3개 섹션 / 그 외, `gakuchika` 포함 여부와 관계없이 `requested_sections` 길이가 2 이상이면 모두 첫 섹션만으로 종료될 것이다(사실 B의 「3개 섹션 지정 시에도 첫 섹션 종료」와 정합).
- **「`gakuchika`를 포함하지 않는 여러 섹션 지정」(보충의 미검증 항목)도 같은 증상이 될** 것으로 추측된다(`num_sections=1` 고정값이 원인이므로 처음 선택된 1개 섹션에서 closing한다).

### 3.5 E2E 테스트와 QA의 차이

`src/e2e/specs/flows/companies/qa-test-company/multi-sections/qa-job-no-config-2sections-gakuchika-strength.spec.ts:62-89`:

- 테스트 내용: `runSelectedSetup → runSelectedInterview → runSelectedPostInterview`를 실행하고 `console.log`로 결과를 출력할 뿐이다.
- **assertion이 약하다**: 「2개 섹션 분량의 턴이 실행됐는가」, 「`section_event`가 gakuchika → strength 순으로 관측됐는가」와 같은 **섹션 수에 대한 assert가 없다**.
- 플로 구현 쪽 `src/e2e/flows/default/interview.flow.ts:319-329`는 「AI가 closing/is_finished를 반환하면 조기 종료」하는 사양이다. 첫 섹션 종료에서 is_finished=true가 반환되면 E2E는 「정상 완료」로 취급한다.
- 포스트 인터뷰 `runSelectedPostInterview`도 「is_finished 이후의 `/interview/result/[sessionId]` 도착」을 관측할 뿐 섹션 이력은 검증하지 않는다.
- 결과적으로 **현재의 SectionTransitionManager 버그가 있어도 E2E는 PASS하는** 것이 구조상 가능하다.

E2E가 통과하는데도 QA에서 재현되는 이유는 **E2E 테스트가 「섹션 수의 진행」을 assert하지 않는 검증 갭**에 있다.

### 3.6 추측과 확인의 분리(재게재)

- **확인 완료 사실**:
  - `release/20260518`의 `SectionTransitionManager.__init__`에서 `num_sections`는 YAML 값(=1)에서 갱신되지 않는다.
  - YAML 주석에 「런타임에 덮어써진다」고 명기되어 있으나 코드상 덮어쓰기 처리는 존재하지 않는다.
  - `get_next_section()`은 `len(asked_questions) >= num_sections`이면 closing으로 전환한다.
  - 프론트엔드의 dialogue hook은 selected scene일 때 `sections` 쿼리를 API에 올바르게 전송한다.
  - 프론트엔드의 종료 판정은 `is_finished=true`를 즉시 「면접 종료」로 취급하는 구현이며, multi-section을 고려한 분기는 없다.
  - middleware의 `saveQueryParams`에는 `sections`가 포함되어 있지 않다(PR-7 미머지).
  - 프론트엔드의 multi-section용 Jotai atom(PR-4)은 미추가.
  - 진행 표시기·종료 화면의 multi-section 대응(PR-10)은 미머지.
  - E2E spec은 섹션 수를 assert하지 않는다.

- **강한 추측(근거 있음, 최종 판단은 호출원)**:
  - 주원인은 AI 백엔드의 `num_sections` 미갱신(사실 B를 완전히 설명할 수 있는 동작이 코드상에 존재).
  - YAML 주석의 「런타임에 덮어써진다」는 기술로 보아, 구현자는 **의도는 했으나** **코드화를 빠뜨린** 것이다.
  - PR-4·PR-7·PR-10의 미머지는 「다음 섹션이 있을 때 `is_finished=true`를 보류한다」, 「진행 상황을 UI에 표시한다」 같은 기능이 없다는 뜻이지만, **AI 쪽에서 `num_sections`가 올바르게 갱신되면 프론트의 현재 로직으로도 2개 섹션 이상이 완주한다**(is_finished는 전체 섹션 완료 후에만 켜지므로). 따라서 **필수 수정 범위는 AI 백엔드의 SectionTransitionManager**(또는 DialogueManager / InterviewConfigResolver 중 한 곳에서 `num_sections = len(requested_sections)` 상당의 갱신을 넣는 것)가 될 가능성이 높다. 다만 최종 판정은 호출원의 책임이다.

- **미해명 사항(추가 조사 필요)**:
  - 구현 계획서 PR-2(SectionTransitionManager에 requested_sections 필터 추가)의 본래 의도에 `num_sections` 덮어쓰기가 포함되어 있었는가. 리뷰 지적으로 빠졌는가, 처음부터 누락되었는가.
  - 「`num_sections = len(requested_sections)`」의 단순 갱신으로 충분한가, 아니면 `fixed_opening` / `fixed_closing` 수도 감안해야 하는가(`get_next_section`의 로직은 options 부분의 연결 수를 보므로 전자로 충분하다고 추측되나 확인 필요).
  - 프론트 쪽에서 `is_finished=true`를 보류할 필요가 있는가(AI 쪽 수정만으로 완결되는가)에 대한 최종 확인.
  - 1개 섹션 지정 시의 동작은 우연히 움직이는 것일 뿐이므로, AI 쪽 수정 후 「단독 섹션 면접」이 깨지지 않는지 회귀 확인 필요.
  - QA에서 보고된 「면접 중 URL에서 재개」 케이스(케이스 B)의 Cookie 부재 경로(middleware에 sections 미추가)가 재개 시 무엇을 읽으러 가는지 추가 조사.

### 3.7 README 갱신 제안

`app1-frontend/README.md`에는 이번과 같은 multi-section 아키텍처(`/v2/interview/selected/{...}` 진입점·dialogue hook이 `useSearchParams`에서 직접 읽는 구조)에 대한 언급이 없다. 이번 같은 조사에서 저장소 초심자가 **어디서부터 읽기 시작해야 할지 실마리가 없다**. `src/app/v2/interview/selected/`의 진입 page와 그것이 호출하는 dialogue hook의 대응 관계(및 app1-ai-backend `SectionTransitionManager` / `InterviewConfigResolver`와의 연동)를 보충하는 절을 README 또는 `.claude/skills/frontend/` 아래에 추가할 것을 권장. 이번에는 제안에 그친다.

---

## 4. 수정 방침

### 4.1 채택 방침: 후보 A(app1-ai-backend 측)

**파일**: `app1-ai-backend/app/services/section_transition_manager.py`

**변경 내용**: `__init__`에서 `section_options`를 구성한 직후, `requested_sections`가 비어 있지 않을 때만 `self.num_sections = len(self.section_options)`로 덮어쓴다.

```python
self.section_options = self._validate_and_normalize_orders(
    self._filter_options_by_requested_sections(
        config_yaml["sections"]["options"],
        requested_sections,
    )
)

# requested_sections가 지정된 경우 필터 후 options 수로 num_sections를 덮어쓴다
# (selected scene 등에서 섹션 수가 동적으로 정해지는 케이스에 대응)
if requested_sections:
    self.num_sections = len(self.section_options)
```

### 4.2 채택 이유

- **책임의 국소성**: `num_sections`는 `SectionTransitionManager`의 내부 상태이며, 갱신 책임도 이 클래스 안에 닫는 것이 자연스럽다
- **부작용 최소화**: 후보 B(`DialogueManager` 경유로 config_yaml을 mutate)는 config_yaml에 부작용을 남기므로 피한다
- **기존 동작 유지**: `requested_sections`가 `None`이거나 빈 기존 루트(trial / focused / custom)는 분기에 들어가지 않고 `config_yaml["num_sections"]` 그대로 동작하므로 기존 scene에 영향 없음
- **YAML 주석과의 정합**: `selected/config.v2.yaml:3`의 주석 「`num_sections`는 런타임에 request.sections의 길이로 덮어써진다」를 구현으로 표현한다

### 4.3 회귀 테스트 관점(test-implementer에게 전달)

**app1-ai-backend 측(필수)**: `tests/services/test_section_transition_manager.py`(또는 동등한 테스트 파일)

- ✅ `requested_sections=['gakuchika', 'strength']`를 전달하면 `num_sections == 2`가 된다
- ✅ `requested_sections=['gakuchika', 'strength', 'self_pr']`를 전달하면 `num_sections == 3`이 된다
- ✅ `requested_sections=['gakuchika']`(1개 섹션)에서도 `num_sections == 1`로 정상 동작(기존 동작 유지)
- ✅ `requested_sections=None`(기존 scene 상정)일 때는 `config_yaml["num_sections"]` 값이 그대로 사용된다(기존 scene의 YAML이 num_sections >= 2인 채로 동작)
- ✅ `requested_sections=[]`(빈 배열)일 때도 기존 `num_sections`가 사용된다(또는 `_filter_options_by_requested_sections`의 동작과 정합하는 형태)
- ✅ `get_next_section()`이 `len(asked_questions) < num_sections`인 동안은 options를 반환하고, `>= num_sections`이면 closing으로 전환한다(경계값 테스트)

**app1-frontend 측(권장)**: `src/e2e/specs/flows/companies/qa-test-company/multi-sections/*.spec.ts`

- ⚠️ 현황: 섹션 수의 진행을 assert하지 않아 AI 쪽 버그가 빠져나간 구조
- 추가: 2개 섹션·3개 섹션 케이스에서 「섹션 전환 이벤트가 지정한 순서·횟수로 발생했는가」를 assert한다. 예: `section_event` 이벤트를 기록하고 테스트 종료 시 length와 name 순서를 verify
- 다만 본 QA 결함의 주원인 수정은 app1-ai-backend 쪽에서 완결되므로 frontend E2E 강화는 **병행이 아니라 후속**으로도 가능(본 결함의 해결 자체는 막지 않음)

### 4.4 영향 범위·기존 동작에 대한 배려

- **selected scene의 1개 섹션 지정(기존 QA 미보고 케이스)**: 수정 후 `requested_sections=['gakuchika']`일 때 `num_sections = 1`이 되어 현재의 「우연히 동작하는」 상태와 같은 동작이 된다. 회귀하지 않음
- **trial / focused / custom scene**: `requested_sections=None`으로 `SectionTransitionManager`에 전달되므로 덮어쓰기 분기에 들어가지 않는다. 회귀하지 않음
- **`section_event`의 발화 타이밍**: `get_next_section()`의 로직은 건드리지 않으므로 API 응답의 `post_section` / `is_finished` 타이밍은 num_sections 값 변경에 연동해 자연히 올바르게 된다(추가 조정 불필요)

### 4.5 수정 진행 방법

1. **app1-ai-backend**: task-manager로 test-implementer → fix-implementer 순으로 구현
   - test-implementer: 4.3의 테스트 케이스를 `pytest`로 먼저 구현하고 현재 코드에서 FAIL하는 것을 확인
   - fix-implementer: 4.1의 수정을 구현하고 테스트가 PASS하는 것을 확인
2. **app1-frontend**: E2E spec의 assert 강화는 app1-ai-backend 수정이 머지된 후 추가 PR로 대응(본 결함의 주원인 수정 PR과는 분리)
