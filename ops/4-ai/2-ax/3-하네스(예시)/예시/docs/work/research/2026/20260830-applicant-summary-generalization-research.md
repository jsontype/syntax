# 지원자 요약 범용화 현황 조사

작성일: 2026-08-30
최종 갱신: 2026-09-05
상태: 조사 완료

## 개요

- 목적: **기업을 늘릴 때마다 코드를 쓰지 않아도 되는 형태로 만들기** 위해, 현재 무엇이 범용화를 가로막고 있는지 확정한다.
  설계 방침(→ `docs/requirements/20260830_applicant-summary-generalization.md`)과 논점(→ 아래 discussion-points)의 판단 재료를 갖춘다
- 범위: **만드는 쪽**(사전 답변 → 읽기 → 가공 → (필요하면 LLM 추출) → `summary_data`에 저장)과
  **소비하는 쪽**(`applicantSummaryId`를 면접 요청에 실어 프롬프트의 `{applicant_info}`에 전개하기까지).
  app1-frontend / app1-ai-backend / app1(web)의 3개 리포지토리 횡단·읽기 전용
- 표기법: 사실에는 `file:line`을 덧붙인다. 근거 확인이 안 된 것은 부록 「미확인·확인 방법」에 모은다
- 구체적인 예로 지원자 정보(personal-info)가 시작점인 안건을 쓰지만, **사실은 기업에 의존하지 않는 말로 쓴다**

### 기업별 조사 기록(이 문서에서는 다루지 않음)

이 문서는 "2건을 횡단해 범용화 관점에서 확정한 사실"을 모으는 위치에 있다. 기업별 데이터 모델·문항 구성·
플로 실물은 아래에 있으며 **이 문서에 다시 싣지 않는다**.

| 기록 | 무엇이 적혀 있는가 |
| --- | --- |
| [20260830-company2-personal-info-applicant-summary-research.md](docs/work/research/2026/20260830-company2-personal-info-applicant-summary-research.md) | personal-info의 데이터 모델(§A)·요약 쪽의 수용부(§B)·플로에 끼워 넣을 수 있는지(§C)·23행/32행의 해결 전망(§D) |
| [20260830-company8-resume-applicant-summary-research.md](docs/work/research/2026/20260830-company8-resume-applicant-summary-research.md) | 3단 파이프라인의 전체상(§1~§2)·동선 2방식(§3)·config 횡단표와 전체 18개 config 비교(§4)·신규 기업의 비용 감각(§5)·범용화의 장애(§6) |
| [20260827-company15-questionnaire-deepdive.md](docs/work/plan/2026/20260827-company15-questionnaire-deepdive.md) | 같은 형태의 파이프라인을 신규 구축한 실시 기록 |

### 짝이 되는 문서

- 논점과 결론 → [20260830-applicant-summary-generalization-discussion-points.md](docs/work/discussion/2026/20260830-applicant-summary-generalization-discussion-points.md)
- 작업 → [20260830-applicant-summary-generalization-plan.md](docs/work/plan/2026/20260830-applicant-summary-generalization-plan.md)
- 결정된 설계 자체 → `docs/requirements/20260830_applicant-summary-generalization.md`
- 이 기능의 기존 요건 → `docs/requirements/20260107_resume-upload-and-applicant-summary.md`
- 같은 형태의 마이그레이션(YAML → DB + 관리 화면) 선례 → `docs/requirements/20260204-interview-flow-settings-requirements.md`

## 조사 논점

| #   | 논점                                                 | 무엇에 영향을 주는가                       |
| --- | ---------------------------------------------------- | -------------------------------- |
| 1   | 사전 답변은 어디에 들어가는가(답변 저장소의 계통)           | 데이터 소스 추상화의 형태           |
| 2   | 이미 범용적으로 작동하는 자산은 무엇인가                       | 깨뜨려서는 안 되는 범위             |
| 3   | 만드는 쪽에서 범용화를 가로막는 것                       | 입력을 늘릴 때의 공수           |
| 4   | 소비하는 쪽에서 범용화를 가로막는 것                   | 출력을 모든 라우트에 전달할 때의 공수 |
| 5   | 만드는 쪽과 소비하는 쪽 중 어느 쪽이 본체인가                   | 착수 순서                           |
| 6   | "LLM을 거치지 않는" 경로는 현재 비용 0인가             | 사실 블록 방식의 구현량         |
| 7   | 플로에 스텝 삽입과 seed 반영의 제약             | 관리 화면 없이 투입 가능한지             |

---

## 논점 1. 답변 저장소는 3계통이 있다

**결론**: 사전 답변이 들어가는 테이블은 3계통이며, 요약이 읽을 수 있는 것은 그중 1계통(`user_form_responses`)뿐이다.
나머지 2계통은 ai-backend 쪽에 SQLAlchemy 모델조차 존재하지 않는다.

### 사실

| 논리명           | 테이블                                            | 무슨 답변인가                                       | ai-backend의 모델                      |
| ---------------- | --------------------------------------------------- | ------------------------------------------------ | ---------------------------------------- |
| `interviewForm`  | `user_form_responses`                               | interview-forms(company8 / company15 등)        | 있음(`app/models/user_form_response.py`) |
| `personalInfo`   | `user_entry_movie_additional_answers`(+ `..._groups`) | personal-info(기본 정보·학력·경력)         | **없음**                                 |
| `entryMovieForm` | `user_entry_movie_answers`                          | chat-interview / entry-movie 폼            | **없음**                                 |

- ai-backend의 `app/models/`에 뒤의 2개 모델은 존재하지 않는다(`app/models/`를 ls로 확인)
- 한편 app1-frontend에는 personal-info를 **선택지 라벨까지 해석해 읽는** server lib가 이미 있다.
  `src/libs/entry-movie-additional-answer.server.ts`의 `getPersonalInfoForm`(group 마스터·항목 마스터·
  `choices.optionContent`·모집 설정·기존 답변을 1회에 취득한다)
- 스키마는 `prisma/schema.prisma:628-651`(`user_applicant_summaries`) / `:1145-1238`·`:1396-1451`(추가 정보 마스터·답변)

**입력 저장소는 기업 수처럼 늘어나지 않는다.** 현재 3계통에서 멈춰 있으며, 범용화의 목적은 "기업을 늘릴 때마다 코드를
쓰지 않는 것"이지 "입력 저장소를 늘릴 때마다 코드를 쓰지 않는 것"이 아니다.

---

## 논점 2. 이미 범용적으로 작동하는 자산

**결론**: **만드는 쪽의 "타입 교체"와 소비하는 쪽의 "값 운반"은 이미 범용화되어 있다.** 깨뜨려서는 안 되는 자산이다.

```
        ┌──────────────── 만드는 쪽 ─────────────┐  ┌─── 소비하는 쪽 ───┐

  사전 답변        dataSources         LLM 추출       applicantSummaryId      {applicant_info}
  ┌────────┐     ┌────────────┐     ┌──────────┐    ┌────────────────┐    ┌──────────────┐
  │ 3계통  │ ──▶ │ 2종뿐      │ ──▶ │ YAML 1개 │ ─▶ │ 면접 라우트 배선│ ─▶ │ 프롬프트     │
  │ (논점1)│     │ form/trans │     │ 로 교체  │    │ 139개 중 2개만 │    │ company8 뿐  │
  └────────┘     └────────────┘     └──────────┘    └────────────────┘    └──────────────┘
       ↑              ↑ 벽1              ✓범용             ↑ 벽2                 ↑ 벽3
   2계통은 못 읽음                                    mobile/AP는 0개     타사는 선언 없음
```

### 사실

| #   | 작동하는 것                                                                     | 근거                                                                                                                                                                                                                    |
| --- | ---------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| G1  | 요약 타입의 교체는 **YAML 1개 파일**. Python에 기업 맵도 enum도 if 분기도 없다 | `app/yaml/applicant_summary/{v1,company8-v1,company17-v1,company15-v1}/episode_extraction.yaml`(각 1개 파일). `version`은 FE가 넘기는 문자열이 그대로 디렉터리명                                                     |
| G2  | `applicant_info`는 **모든 LLM 호출의 `input_data`에 항상 실린다**                    | `app/services/virtual_human_service/response_strategy/runtime/response_runtime.py:222-231`. 프롬프트 YAML의 `input_variables`에 `applicant_info`를 추가하고 `{applicant_info}`를 쓰기만 하면 참조할 수 있다(ai-backend 코드 변경 불필요) |
| G3  | 재응시·답변 교체는 이미 해결되어 있다                                               | `enableExamHistory` + `analyzed_content_hash` + 완주한 요약의 동결. `app/services/applicant_info_service/main.py:294-350`(resolve), `:352-435`(동결·복제), `:491-496`(해시 비교)                              |
| G4  | 플로에 스텝 삽입은 **데이터 변경만**으로 충분하다                                 | company8이 `routeUrls`에 `/generating-applicant-summary/...`를 가진 유일한 실례. web 쪽에 이 경로를 아는 코드는 없다                                                                                              |
| G5  | 쿼리는 면접 화면까지 자동으로 전달된다                                                     | `src/hooks/use-navigation-with-query.ts:29-31`이 현재 URL의 쿼리를 전부 이어받는다. Route Plan(`/controller/next`)을 거쳐도 유지된다                                                                                 |

---

## 논점 3. 만드는 쪽에서 범용화를 가로막는 것(벽1)

**결론**: **데이터 소스의 종류가 2개로 고정**되어 있어 3계통 중 2계통은 1건도 읽을 수 없다. 확장점은 타입 위에만 있고 구현이 없다.

### 사실

| #   | 요인                                                                       | 근거                                                                                                                                                                                                    | 영향 방식                                                                                                                          |
| --- | -------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------- |
| P1  | **데이터 소스의 종류가 2개로 고정**                                        | `src/configs/applicant-summary/types.ts:8-26`(`formResponses` / `transcription`). BE도 같은 2개 필드(`app/api/v1/applicant_summary.py:38,40,43`)                                                 | personal-info / entry-movie의 답변은 **1건도 읽을 수 없다**. 다른 용도로 옮겨 쓸 때 가장 큰 벽                                                          |
| P2  | 확장점이 **타입 위에만** 있고 구현이 없음                                     | `transcription.source`는 `'gcs' \| 'db' \| 'local'`이지만 구현은 gcs뿐(`app/services/applicant_info_service/data_sources/transcription_data_source.py:45,49-50`)                                      | "DB에서 읽는" 길은 준비되어 있지 않다                                                                                             |
| P3  | **기업별 config가 FE의 TS 파일로 필수**                                 | `src/configs/applicant-summary/index.ts:8`의 동적 `require`. 파일 추가만으로 등록되지만(index 편집 불필요) 추가 = 배포. 실제로 18개의 config가 존재하고 6개사 이상이 운영 가동 중(`src/configs/applicant-summary/configs/`) | 기업을 추가할 때마다 배포. DB / 관리 화면에서는 설정할 수 없음                                                                       |
| P4  | 추출 결과의 형태가 `{theme, episode}`의 **자유 텍스트 2개 필드로 고정**      | 모든 `episode_extraction.yaml`에 공통. 요소의 형태는 YAML로 바꿀 수 없음                                                                                                                                     | **날짜·기간을 구조로 가질 수 없다**                                                                                              |
| P5  | LLM 모델이 Python 상수로 고정·구조화 출력을 사용하지 않음                     | `app/services/applicant_info_service/applicant_analyzer.py:38`(`gemini-3-flash-preview-genai-oidc`). `response_schema` 사용은 0건, `json.loads` + 텍스트 추출 fallback(`:352-363`)           | JSON이 깨지면 500. 타입별로 모델을 고를 수 없음                                                                                   |
| P6  | `enableEmbeddedQuestions`의 기본값이 `true`                                  | `src/components/contents/generating-applicant-summary/hooks/use-generate-applicant-summary.hook.ts:148`(`!== false`)                                                                                   | backend에 `app/yaml/questions/custom/<company_code>`가 없는 신규 기업은 명시적으로 `false`를 지정하지 않으면 **면접 중에 500**(company17 #5083의 실적) |
| P7  | `questionGroupId` 공급이 쿼리에 의존                                       | `src/components/contents/generating-applicant-summary/generating-applicant-summary.tsx:21`. 한편 personal-info의 출구는 `goToNext()`를 **인자 없이** 호출한다(`.../personal-info/mobile/hooks/use-personal-info-form.hook.ts:982`). 대비: interview-forms는 `tryRoutePlanNext({ query: { questionGroupId } })`를 넘긴다 | personal-info가 시작점이면 빈 문자열로 API를 호출하게 됨                                                                                       |
| P8  | 요약 생성 API에 **인증이 없음**                                            | `POST /api/applicant_summary/applicant-summary/`의 의존성은 `db`뿐(`app/api/v1/applicant_summary.py:104-106`). `app/main.py:216-220`에도 `dependencies=`가 없고 미들웨어는 CORS와 로그뿐                                                             | `userId` / `jobId`는 요청에서 온 값. 이용 기업이 늘수록 노출이 늘어남                                                            |

**요약의 타입은 자유 입력으로 만들 수 없다**: 요약의 타입은 backend의 디렉터리 실체(`app/yaml/applicant_summary/<version>/`)와 1:1이며,
존재하지 않는 값을 지정하면 `app/utils/yaml_loader`가 `FileNotFoundError` → 500이 된다.

---

## 논점 4. 소비하는 쪽에서 범용화를 가로막는 것(벽2·벽3)

**결론**: **"면접 라우트별 배선"과 "기업별 프롬프트 YAML"이라는, 라우트 수·기업 수에 비례해 늘어나는 작업이 남아 있다.**

### 사실

| #   | 요인                                                                        | 근거                                                                                                                                                                                                                                                     | 영향 방식                                                                                     |
| --- | --------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------ |
| C1  | **`applicantSummaryId`의 배선이 2개 라우트에만 있음**                        | `find src/app -path '*interview*' -name 'page.tsx'` = 139개. 그중 `applicantSummaryId`를 가진 것은 `src/app/interview/custom/[company]/[sessionId]/page.tsx`와 `src/app/v2/interview/custom/[company]/[sessionId]/page.tsx:18,49`의 **2개뿐**            | 새 면접 라우트를 만들 때마다 배선이 누락됨                                                   |
| C2  | **mobile은 전멸**                                                           | 위 139개 중 `mobile`을 포함하는 것은 42개. `applicantSummaryId`를 포함하는 것은 **0개**                                                                                                                                                                   | 스마트폰으로 운용하는 모집에서는 요약 참조가 현재 불가능                                                 |
| C3  | **AP 계열은 데드 prop**                                                   | page는 읽지 않음(`src/app/v2/interview/ap/custom/[company]/[sessionId]/page.tsx` / `mobile/ap/...`도 마찬가지로 0건). client는 prop을 가지고 있지만(`src/components/contents/interview-screen/v2/ap/interview-screen-client.tsx:80,107`), `.../v2/ap/interview-screen.tsx:108-119`의 `vhOrchestratorConfig`에 포함하지 않음. 대비: `.../v2/stt/interview-screen.tsx:92`는 넘기고 있음 | **prop은 있지만 말단까지 닿지 않는다**. "받을 수 있으니 충분하다"고 오독하기 쉽다               |
| C4  | **섹션별 슬라이스 전환이 "명명 일치"라는 암묵적 계약**                | `app/services/virtual_human_service/interview_context.py:162-190`. 섹션명이 `applicant_summary`의 키에 있으면 해당 카테고리만, 없으면 전체. 선언적 플래그는 없음                                                                                     | company15는 "일부러 일치시키지 않는" 방식으로 전체 공유를 실현한다. 설정으로는 보이지 않음               |
| C5  | 같은 로직이 **2곳에 중복**                                              | `interview_context.py:162`와 `app/services/virtual_human_service/main.py:1242`                                                                                                                                                                          | 한쪽만 고치는 사고가 일어날 수 있음                                                                 |
| C6  | 프롬프트 쪽에서 `applicant_info`를 선언한 YAML은 **company8의 12개뿐**(타사 0) | `app/yaml/prompts/ja/status/`의 `grep -l applicant_info` = 12건, 모두 `*.company8.yaml`                                                                                                                                                | 소비 쪽은 현재 "기업별로 YAML을 작성하는" 것 외에 방법이 없다. **거꾸로, 선언하지 않으면 받아도 아무 일도 일어나지 않는다**(무영향의 담보가 됨) |
| C7  | **관리 화면에서 요약 생성 스텝을 추가할 수 없음**                                | 채용 플로의 스텝 종류는 닫힌 enum(`app1/services/web/src/types/recruitment-flow/base.ts:15-22`의 6종)이고 URL 템플릿도 고정(같은 파일 `:97-104`). `buildFlowStepUrls`(`src/types/recruitment-flow/index.ts:207`)는 종류별로 **고정 길이** 배열을 반환하며, `src/components/contents/recruitment-flow/hooks/use-recruitment-flow-step.hook.ts:200`이 이를 전제로 열거함 | routeUrls에 삽입하는 것은 DB 직접·seed뿐                                                      |
| C8  | `/generating-applicant-summary/`에 **모바일판 라우트가 없음**               | `src/middleware/mobile-interview-redirect.ts`에 해당 문자열 0건(`EXCLUDED_PATHS`는 `:6-19`의 12개 경로뿐). `/interview-forms`도 마찬가지로 나타나지 않음                                                                                                       | 스마트폰으로 운용하는 모집에서 PC용 레이아웃이 나옴                                                   |

**같은 형태의 전파 누락 선례**: `ttsVersion`에서 mobile page의 전파 누락이 실제로 발생했다(#4659. 본 조사에서는 재검증하지 않음).

**AP 계열을 배선할 때 편집이 필요한 5개 파일**(실제 코드로 확인 완료)

| #   | 파일                                                                                    | 변경 내용                                                                                                                                                        |
| --- | ------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1   | `src/app/v2/interview/ap/custom/[company]/[sessionId]/page.tsx`                             | searchParams 읽기(`:17` 부근)와 prop 추가(`:47` 부근). 현재는 `is_debug`(`:17`) / `ttsVersion`(`:20`) / `sttVersion`(`:21`)뿐                          |
| 2   | `src/app/v2/interview/mobile/ap/custom/[company]/[sessionId]/page.tsx`                      | 위와 같음(PC판과 완전히 같은 형태)                                                                                                                                        |
| 3   | `src/components/contents/interview-screen/v2/ap/interview-screen.tsx`                       | `vhOrchestratorConfig`(`:109-119`의 9개 key)에 추가. 타입은 `interview-screen-client.tsx:80`에 이미 있음(C3의 데드 prop이 여기서 해소됨)                          |
| 4   | `src/components/contents/interview-screen/v2/mobile-ap/interview-screen-mobile-ap.tsx`      | `vhOrchestratorConfig`(`:93-103`의 9개 key)에 추가                                                                                                               |
| 5   | `src/components/contents/interview-screen/v2/mobile-ap/interview-screen-mobile-ap-client.tsx` | `type Props`(`:73-88`)에 `applicantSummaryId?: string;`를 추가(`interview-screen-mobile-ap.tsx:19`가 `ComponentProps<typeof MobileApInterviewScreenV2Client>`를 상속하므로 타입 추가 필수) |

- `VirtualHumanViewerV2`의 하류(`vh-orchestrator.tsx:153` → `use-get-dialogue-request.hook.ts:128`)는 **이미 대응 완료라 추가 작업 불필요**
- 참고 구현은 `.../v2/stt/interview-screen.tsx:92`
- 선택적으로 +1: `src/app/v2/interview/mobile/ap/trial/[sessionId]/page.tsx`(trial도 통과시키는 경우)
- 생성 화면에서 넘어갈 때의 쿼리에 `stt: '1'`이 **하드코딩**되어 있다(`use-generate-applicant-summary.hook.ts:166-175`).
  AP 라우트는 STT 화면이 아니므로, 이 값이 해 없이 무시되는지는 **미확인**(부록)

---

## 논점 5. 만드는 쪽과 소비하는 쪽 중 어느 쪽이 본체인가

**결론**: **소비하는 쪽이다.**

만드는 쪽은 G1처럼 YAML 1개 파일로 타입을 교체할 수 있고, 기업별 분기가 코드에 없다. 반면 소비하는 쪽은 C1~C3·C6처럼
"면접 라우트별 배선"과 "기업별 프롬프트 YAML"이라는 **기업 수·라우트 수에 비례해 늘어나는 작업**이 남아 있다.

> 범용화의 우선순위는 "입력을 늘리는 것"보다 "출력을 모든 라우트에 전달하는 것"을 먼저 두어야 한다는 것이 조사 2건에서
> 읽어낼 수 있는 결론이다. 이것이 plan의 Phase 순서(배선을 맨 앞에 둠)의 근거가 되었다.

---

## 논점 6. "LLM을 거치지 않는" 경로는 현재 비용 0인가

**결론**: **비용 0이 아니다.** `ApplicantInfoService`는 LLM을 반드시 거치는 구조이며,
"LLM을 호출하지 않고 새 요약 행을 만드는" 경로는 존재하지 않는다. **대기 시간 0과 구현 비용 0은 별개**다.

### 사실

| #   | 사실                                                                                                                                | 근거                                                                                                                     |
| --- | ----------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------ |
| 1   | `ApplicantInfoService.__init__`이 `ApplicantAnalyzer`를 **무조건 생성**한다                                                        | `app/services/applicant_info_service/main.py:42`                                                                         |
| 2   | `ApplicantAnalyzer.__init__`이 **그 자리에서 YAML을 읽으므로**, `app/yaml/applicant_summary/<version>/episode_extraction.yaml`이 없으면 LLM을 호출하기 전에 실패한다 | `applicant_analyzer.py:116` → `:138` → `app/utils/yaml_loader/main.py:27-28`(`FileNotFoundError`)                       |
| 3   | 생성 본체도 **무조건** `generate_applicant_summary`를 호출한다. 건너뛰는 분기는 없다                                                      | `main.py:216`                                                                                                            |
| 4   | 생성을 건너뛸 수 있는 유일한 길은 캐시 경로(기존 행의 재사용·복제)이며, 새 사실 블록은 만들 수 없다                            | `main.py:326-337`                                                                                                        |
| 5   | 입력이 둘 다 비어 있으면 `ValueError("No content available for summary generation")`                                                         | `main.py:250-251`                                                                                                        |
| 6   | 생성 중 화면은 「최대 2~3분 정도 걸릴 수 있습니다」라고 표시한다                                                                        | `src/components/contents/generating-applicant-summary/generating-applicant-summary.tsx:88-89`                             |

**화면 자체는 대기가 0이어도 거치게 된다.** `applicantSummaryId`를 발급하는 것이 `/generating-applicant-summary/` 페이지이므로,
LLM을 거치지 않는 구성에서도 이 페이지는 통과한다(→ C8의 모바일 표시 확인이 필요해진다).

### 섹션별 슬라이스의 발동 조건(실제 코드로 확인 완료)

`get_applicant_info_for_section`(`app/services/virtual_human_service/interview_context.py:162-190`)은
`data.get("applicant_summary", {})`를 보고 분기한다.

```
section이 applicant_summary의 키에 있음 → {"applicant_summary": {section: [...]}}만 반환한다(형제 키는 사라진다)
section이 키에 없음                     → applicant_info를 그대로 반환한다(형제 키는 남는다)
```

- `applicant_summary`를 만들지 않고 사실 블록만 넣는 구성에서는 `summary`가 비게 되고, **슬라이스는 발동하지 않는다** = 사실 블록은 빠지지 않는다
- 반대로 **`applicant_summary`를 함께 쓰는 순간, 형제 키(사실 블록)가 아무 표시 없이 빠진다**.
  이 시점에서 "`applicant_summary` 이외의 최상위 키를 이어받는" 수정이 필수가 되며,
  같은 로직이 `.../main.py:1242`에도 중복되어 있으므로(C5) **양쪽을 동시에** 고쳐야 한다

### 구조화된 값은 이미 DB에 있다

- `employment_period`는 `"2016/04-2019/09"` 형식이며, 한쪽만 입력한 것은 저장 전에 형식 에러로 걸러진다
  (유효한 값이거나 행 자체가 없거나 둘 중 하나). 단위는 연월까지(일은 없음)
- 경력 항목은 모집 설정에 따라 **전 항목이 선택 입력**(`isRequired: false`)이 될 수 있다. 빈 값은 저장되지 않으므로
  미입력은 "행이 없음"으로 나타난다
- 선택형 항목의 값은 `toRawValue`가 `inputType`만으로 분기해 해석한다(`src/libs/entry-movie-additional-answer.server.ts:676-684`).
  가공 구현을 같은 분기에 맞추면, 자유 서술 → 선택형 전환에도 깨지지 않는다
- 퇴직 사유는 personal-info에 항목이 없고, **면접에서만 얻을 수 있다**

---

## 논점 7. 플로에 스텝 삽입과 seed 반영의 제약

**결론**: 관리 화면에서는 추가할 수 없지만(C7), **seed에 1행을 추가해 투입할 수 있다**. 선례와 반영 경로는 확인 완료.

### 사실

| #   | 사실                                                                                                                                                                     | 근거                                                                                                                                        |
| --- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------- |
| 1   | company8이 같은 형태의 중간 행을 가진다. `flowStep` / `flowStepType` / `stepTitle` / `stepDescription` / `durationLabel` / `stepDetail`은 **모두 `null`** = 스텝 제목에 노출하지 않음 | `prisma/seeds/development/data/jobs.json:864-867` / `prisma/seeds/production/data/jobs.json:1048-1057`                                       |
| 2   | **URL에 쿼리를 쓰면 안 된다.** `decideUrlSyncAction`은 경로명만 현재 pathname과 비교하므로, 쿼리를 붙여 등록하면 뒤로 가기 조작에서 plan의 행으로 인식되지 않게 된다  | `src/libs/route-plan-url-sync.ts:41`. company8도 쿼리 없이 등록되어 있음                                                                    |
| 3   | seed는 Cloud Build의 step `seed`에서 Cloud Run Job으로 적용된다. **`prisma/`에 차이가 있을 때만 발동**한다(`_FORCE_SEED: 'true'`로 강제 가능)                            | `cloudbuild/web.yaml:335,360-382`. 절차는 `prisma/README.md:1354-1365` / `docs/requirements/20260327_json-seed-release.md:74-89`             |
| 4   | `db-seed`는 JSON 전체를 다시 적용하므로, **같은 모집에 대한 SQL 직접 변경과 함께 쓰면 덮어쓰기 충돌**이 일어날 수 있다. seed나 SQL 중 한쪽으로 통일한다                                    | 위와 같음                                                                                                                                        |

**요약 설정과 URL 경로는 분리할 수 있다.** `summaryConfigId`(URL 경로)와 `questionGroupId`(API에 넘기는 값)는 별개의 값이며,
company15가 실례다(`completionUrl: '/generating-applicant-summary/company15-interview-v1'`에 대해 쿼리는 `company15-questionnaire-v1`).
현재는 폼 1개 : 요약 설정 N개를 바꿔 끼울 수 있는 구조다.

**관리 화면 쪽의 기존 자산**(나중에 UI를 만들 경우의 발판)

- 모집 대시보드의 왼쪽 사이드 내비: 면담 로그 / 지원자 목록 / **어젠다** / 시청 리포트(`app1/services/web/src/components/features/job-detail-sidebar/job-detail-sidebar.tsx:50-84`. `면담 가이드` / `설문` 주석 처리 칸 있음)
- 어젠다 v2 = 채용 플로 편집 화면(`/jobs/[jobCode]/dashboard/agenda/recruitment-flow`). 오른쪽 칼럼은 스텝 종류별 switch로 디스패치(`src/components/features/agenda/recruitment-flow/recruitment-flow-content.tsx:40-55`). 기존 `personal-info-content`가 본보기가 됨
- AI 면접 스텝은 이미 "이름 입력 / 카메라 확인 / 면접 화면"의 **3행이 1스텝**인 다행 구성(`src/libs/job-route-urls.server.ts:359-405`, 템플릿은 `src/types/recruitment-flow/base.ts:97-104`)
- 모집 설정 폼(`/jobs/[jobCode]/edit`)은 `[CS용]` 항목군이 늘어선 단일 폼(`src/components/features/job-form/job-form.tsx`)
- 역할은 `SUPER_ADMIN 100 / HR_MANAGER 80 / HR_STAFF 60 / EVALUATOR 40 / GUEST 20`(`src/types/role.ts:12-29`). 열람은 `canViewManagement`(`src/libs/role-permission.ts:37`), UI 편집 가능 여부는 `canEditManagementPage`(같은 파일 `:62`), API는 POST/PUT/PATCH/DELETE가 일률적으로 HR_STAFF 이상(같은 파일 `:142`)
- 요약 열람 API는 이미 있지만 UI에서의 참조는 0건(`src/app/api/companies/[companyCode]/jobs/[jobCode]/interview-sessions/[sessionId]/user-applicant-summary/route.ts`)
- 선례(`docs/requirements/20260204-interview-flow-settings-requirements.md`)는 "커스텀 섹션의 프롬프트는 사내 팀이 작성해 DB에 등록하고, 기업은 고르기만 한다"는 방식이며, 설정은 "DB 설정이 있으면 DB, 없으면 YAML fallback"이라는 해석 순서를 택한다

---

## 부록. 확인한 구현 위치

논점 본문에 흩어진 `file:line` 중 여러 논점에 걸친 것만 모은다(전건을 다시 싣지는 않는다).

### app1-frontend(이 리포지토리)

| 위치                                                                                                              | 무엇을 확인할 수 있는가                                             |
| ----------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------ |
| `src/configs/applicant-summary/{types.ts,index.ts,configs/}`                                                      | 데이터 소스 2종의 타입·동적 require 로더·기존 18개 config   |
| `src/components/contents/generating-applicant-summary/{generating-applicant-summary.tsx,hooks/use-generate-applicant-summary.hook.ts}` | 생성 화면. `questionGroupId`의 쿼리 의존·`enableEmbeddedQuestions`의 기본값·전환 쿼리 |
| `src/app/interview/custom/...` / `src/app/v2/interview/custom/...`                                                | `applicantSummaryId`를 배선 완료한 2개 라우트                   |
| `src/app/v2/interview/{ap,mobile/ap}/custom/[company]/[sessionId]/page.tsx`                                       | AP 계열. searchParams에 `applicantSummaryId`가 없음            |
| `src/components/contents/interview-screen/v2/{ap,mobile-ap,stt}/`                                                 | `vhOrchestratorConfig`의 조립(stt가 참고 구현)          |
| `src/hooks/use-navigation-with-query.ts` / `src/libs/route-plan-url-sync.ts` / `src/middleware/mobile-interview-redirect.ts` | 쿼리 이어받기·URL 동기 판정·모바일 제외 경로     |
| `src/libs/entry-movie-additional-answer.server.ts`                                                                | personal-info의 읽기·쓰기(선택지 라벨까지 해석 완료)         |
| `prisma/schema.prisma:628-651` / `:1145-1238` / `:1396-1451`                                                      | `user_applicant_summaries` / 추가 정보 마스터·답변            |

### app1-ai-backend

| 위치                                                                                                   | 무엇을 확인할 수 있는가                                          |
| ------------------------------------------------------------------------------------------------------ | --------------------------------------------------------- |
| `app/api/v1/applicant_summary.py`                                                                      | 입출력 스키마(2개 데이터 소스)·인증의 부재              |
| `app/services/applicant_info_service/{main.py,applicant_analyzer.py,data_sources/}`                    | 생성 본체·LLM 추출·응시 해석과 동결·data source의 구현 상황 |
| `app/services/virtual_human_service/{interview_context.py,main.py}` / `.../response_strategy/runtime/response_runtime.py` | 슬라이스 처리(2곳 중복)·`applicant_info` 상시 탑재 |
| `app/yaml/applicant_summary/{v1,company8-v1,company17-v1,company15-v1}/episode_extraction.yaml`          | 요약의 타입(YAML 1개 파일로 교체)                     |
| `app/yaml/prompts/ja/status/*.company8.yaml`                                                           | `applicant_info`를 참조하는 유일한 구현 예(12개)          |
| `app/models/`                                                                                          | `user_entry_movie_*` 모델이 없음을 확인             |

### app1 / services/web(관리 화면)

| 위치                                                                                                                     | 무엇을 확인할 수 있는가                             |
| ------------------------------------------------------------------------------------------------------------------------ | -------------------------------------------- |
| `src/components/features/agenda/recruitment-flow/recruitment-flow-content.tsx` / `.../recruitment-flow-contents/{ai-interview-content,personal-info-content}/` | 오른쪽 칼럼의 디스패치와 본보기     |
| `src/types/recruitment-flow/{base.ts,index.ts}` / `src/libs/{job-route-urls.server.ts,recruitment-flow.server.ts}`        | 스텝 종류 enum·URL 템플릿·고정 길이  |
| `src/types/role.ts` / `src/libs/role-permission.ts`                                                                      | 역할과 권한 판정                             |
| `src/app/api/.../user-applicant-summary/route.ts`                                                                        | 요약 열람 API(UI 참조는 0건)             |

## 부록. 미확인·확인 방법

기업별 미확인 사항은 각 조사 기록의 「미확인 사항」 절에 있다(personal-info 쪽 §미확인 사항 / company8 쪽 §9). 이 문서에서는
**범용화 판단에 영향을 주는 것만** 모은다.

> **확인 방법이 「확인 불필요」로 시작하는 항목**은 논점이 결론 나면서 확인할 필요가 없어진 것이다. **삭제하지 않고, 왜 불필요해졌는지를
> 덧붙여 남긴다**(나중에 경위를 따라갈 수 있도록). 당초의 확인 방법도 함께 적어 둔다.

| #   | 미확인 사항                                                                                                                                                                                                                                                                                                                                                                                                 | 확인 방법                                                                                                                                                                                                                   | 관련    |
| --- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------- |
| 1   | `use-get-dialogue-request.hook.ts`가 client hook으로서 `useSearchParams`를 안전하게 읽을 수 있는가(Suspense / SSR 경계)                                                                                                                                                                                                                                                                                         | 로컬에서 최하류가 쿼리를 직접 읽는 프로토타입을 두고, 면접 라우트에서 하이드레이션 에러가 나지 않는지 확인. 읽을 수 없으면 `VirtualHumanViewer`의 한 단계 위에서 해석해 config에 싣는다                                                                      | Q3      |
| 2   | 생성 화면에서 넘어갈 때의 쿼리 `stt: '1'`(하드코딩)이 AP 라우트에서 해 없이 무시되는가                                                                                                                                                                                                                                                                                                                        | dev의 AP 면접 URL에 `stt=1`을 붙여 연결 확인                                                                                                                                                                                 | Q3      |
| 3   | `questionGroupId`가 빈 문자열인 채로 생성 API를 호출했을 때의 실제 동작(500인지, 빈 요약으로 통과하는지)                                                                                                                                                                                                                                                                                                                  | **확인 불필요**(Q18이 (c)로 결론 나서 `questionGroupId`의 쿼리 의존 자체를 제거하기 때문). 당초의 확인 방법: `main.py:250-251`의 `ValueError`에 걸릴 가능성이 높음(추측). dev에서 `?questionGroupId=`를 빼고 실행         | Q18·P7 |
| 4   | `enableExamHistory`를 personal-info가 시작점인 플로에서 쓸 수 있는가(`questionGroupId`에 연결된 form session이 없는 상태에서의 `POST /api/user-form-sessions/resolve` 동작)                                                                                                                                                                                                                                        | **확인 불필요**(Q17이 총괄 플로 세션으로 모으는 결론이 되어 `user_form_sessions` 구조에 의존하지 않기 때문). **논점은 미확인11이 이어받았다.** 당초의 확인 방법: dev에서 `enableExamHistory: true`인 config를 적용해 실행 | Q17     |
| 5   | `/generating-applicant-summary/`를 모바일 실기기에서 열었을 때의 모습(로딩 카드 1장짜리 화면)                                                                                                                                                                                                                                                                                                       | dev를 스마트폰 실기기에서 연다                                                                                                                                                                                                     | Q22·C8 |
| 6   | `applicant_info`의 토큰량(2개 저장소 분량을 실었을 때의 프롬프트 팽창)                                                                                                                                                                                                                                                                                                                                    | dev에서 `summary_data` 크기와 LLM 입력 토큰을 실측                                                                                                                                                                    | Q19     |
| 7   | 직종명(`job_title`)의 Select화(선택형 마스터)가 **dev / prod의 DB에 적용 완료되었는가**. `app1`의 master CSV에서 `job_title`은 이미 `inputType=1`(선택형)이며, 선택지 마스터에도 14건이 등록 완료(`services/web/prisma/seeds/master/csv/user-additional-info-masters.csv` / `...-choice-masters.csv`). 같은 CSV에서 `company_name`은 `inputType=0`(자유 서술), `employment_period`는 `4`다 | CSV는 seed이므로 적용 완료라고 단정할 수 없어, dev / prod의 DB에서 `user_additional_info_masters`의 `input_type`과 선택지 행을 직접 확인한다                                                                                    | Q21     |
| 8   | `user_applicant_summaries`의 유니크 제약(`user_id, job_id, question_group_id`) 아래 "모집 1건에 요약 1건"으로 운용할 때의 재응시 동작                                                                                                                                                                                                                                                                                 | **확인 불필요**(마찬가지로 Q17의 결론에 따라 `user_form_sessions`를 단위로 한 재응시 운용을 택하지 않기 때문). **논점은 미확인11이 이어받았다.** 당초의 확인 방법: 실제 DB의 인덱스 정의와 재응시 2회차의 생성 결과를 확인        | Q17     |
| 9   | 사전 답변을 AI 면접관에게 넘기는 것이 기존 동의 문구·개인정보 처리방침으로 커버되는가                                                                                                                                                                                                                                                                                                                 | 지원자용 동의 문구와 약관의 실물을 확인(법무 관점)                                                                                                                                                                           | Q12     |
| 10  | LLM을 거치지 않는 구성으로 했을 때 지원자가 체감하는 대기가 실제로 0이 되는가                                                                                                                                                                                                                                                                                                                                       | dev에서 생성 화면의 체류 시간을 실측                                                                                                                                                                                             | Q6      |
| 11  | "**교체 재응시**"(답변을 다시 하면 이전 요약을 동결하고 다시 만든다)를 `UserRecruitmentFlowSession`으로 어떻게 표현할 것인가. 유효 행의 partial unique 때문에 **활성 세션은 사용자 1명·모집 1건당 1건**이므로, `UserFormSession` 때와 같은 형태(응시마다 행을 늘림)는 되지 않는다                                                                                                                  | 총괄 플로 세션의 재진입·다시 하기의 실제 동작을 확인한다(#5201 / #5203 머지 후). 아울러 `UserApplicantSummary.user_form_session_id`(`prisma/schema.prisma:642`)를 어디로 바꿔 연결할지 정한다                               | Q17     |
