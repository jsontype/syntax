# 지원자 요약 범용화 실행 계획

작성일: 2026-08-30
최종 갱신: 2026-09-05
상태: 구현 완료(코드는 모두 머지 완료. DB 투입과 실기기 확인이 남음)

## 이 파일의 역할

**결정된 사항에 따른 작업과 착수 순서**를 적는다. 논점 자체·결정 경위·조사 사실은 적지 않는다.

- **논점과 결정 경위** → [20260830-applicant-summary-generalization-discussion-points.md](docs/work/discussion/2026/20260830-applicant-summary-generalization-discussion-points.md)
- **현황 사실(G / P / C 번호의 실체)** → [20260830-applicant-summary-generalization-research.md](docs/work/research/2026/20260830-applicant-summary-generalization-research.md)
- 결정된 설계 자체 → `docs/requirements/20260830_applicant-summary-generalization.md`

## 1. 전제

대상은 **`work_history`(직무 경력) 섹션만**이다. 다른 AI 면접 항목에는 영향이 없도록 한다. 요약은
**LLM을 거치지 않는 사실 블록만** 사용한다.

**설정은 DB화한다.** 이번에 만드는 것은 **설정 테이블과 조회 진입점**(해석 순서 `DB 행 → FE config → 기본값`)까지이며,
**관리 화면은 만들지 않는다**. 쓰기는 seed / SQL로 운용한다. 기존 18개사는 DB 행이 없으므로 해석 순서에 따라 기존대로
FE config로 떨어진다.

**요약의 응시 단위는 통합 플로우 세션(`user_recruitment_flow_sessions`)에 맞춘다.** 다만
**이 작업은 #5201(진행 상황 기록)의 머지가 전제**다. #5198(테이블)·#5200(API)은 머지 완료지만,
#5201과 #5203(중간 재개)은 OPEN이며, **진행 상황 기록이 아직 동작하지 않으므로 이번에는 착수할 수 없다**(→ §8 향후 7).
이번에는 `enableExamHistory`를 쓰지 않고 **1 사용자 1 요약 운용**으로 진행한다. **폐지 방향인 `user_form_sessions`에
의존하는 구현은 늘리지 않는다.**

## 2. 착수 순서

**영향 범위가 작은 것부터 순서대로 main에 넣는다.** 지원자의 화면·면접 동작이 바뀌는 것은 release 브랜치에 실어야
하므로 마지막에 두고, 그때까지 검증 기반을 갖춰 둔다.

| Phase | 내용                                     | 영향 범위                                 | 반영처      | PR                                            |
| ----- | ---------------------------------------- | ---------------------------------------- | ----------- | --------------------------------------------- |
| **0** | ER 다이어그램 / 동작을 바꾸지 않는 리팩터링    | **없음**(문서와 내부 구조만)   | main / release      | #5376 / ai-backend #2121                  |
| **1** | 동작 검증 기반(dev 설정·데이터 투입) | **dev의 대상 모집만**                   | release/20260915    | #5379(DB 실행은 아직)                  |
| **2** | AP 면접 라우트 배선                      | **없음**(쿼리가 없으면 기존대로)   | main                | #5377                                     |
| **3** | 설정 DB화와 사실 블록 생성         | **없음**(설정 행이 없으면 기존대로)   | main / release      | #5378 → #5380 / ai-backend #2123          |
| **4** | 면접 프롬프트와 운영 플로우 반영       | **지원자에게 보인다. 면접 동작이 바뀐다**   | main / release      | ai-backend #2122 / #5412(운영 seed)     |

**코드는 모두 머지 완료.** 남은 것은 DB 투입과 실기기 확인뿐이다(§10).

**Phase 0~3은 기존 동작을 바꾸지 않는다.** 각각 「행이 없음 / 쿼리가 없음 / 설정이 없음」인 경우에 기존대로인 것이
인수 조건이 된다. 실제로 면접이 보이는 방식이 바뀌는 것은 Phase 4뿐이며, 그 부분만 신중하게 다룬다.

**Phase 2를 Phase 3보다 앞에 두는 이유**: 배선이 없으면 Phase 3을 만들어도 하나도 면접에 전달되지 않는다(research C1~C3).
반대로 배선만 먼저 넣어 두면 이후에는 요약을 만들면 자동으로 전달된다.

## 3. 작업

### Phase 0. ER 다이어그램과 리팩터링(영향 없음 / main)

**ER 다이어그램**(app1-frontend) — **완료**(#5376 머지 완료)

- [x] `prisma/README.md`의 **모집 설정**에 **지원자 요약 설정 ER 다이어그램**을 추가한다.
      새 테이블 `JobApplicantSummaryConfig`와 `Job` / `JobRouteUrl` / `UserApplicantSummary`의 관계를 나타낸다.
      README의 장 구분은 `Job*` = 모집 설정 / `User*` = 지원자의 답변·진행 상황으로 일관되어 있으며, 이 설정은 모집(스텝)별 행이므로 모집 설정에 들어간다
- [x] 기존의 지원자 요약을 포함한 ER 다이어그램(`UserApplicantSummary` / `UserFormSession`)과의 관계를 맞춘다.
      **`UserApplicantSummary.userFormSessionId`는 향후 `user_recruitment_flow_sessions`로 바꿔 연결하므로**(§8 향후 7),
      현재 관계대로 그리고, 연결 변경은 다이어그램에 앞당겨 반영하지 않는다
- [x] 기재 규칙은 `prisma/README.md`의 「ER図の記載ルール」(ER 다이어그램 기재 규칙)를 따른다(기능 도메인별 1장 / 호칭 통일 / 감사 컬럼은 쓰지 않음)
- [ ] 「채용 플로우 설정」 설명문에 있는 「스텝에 딸린 설정」 열거(동영상 세미나·녹화 전형)에 이 설정을 추가 기재한다(미착수)

**리팩터링**(app1-ai-backend)

- [x] **슬라이스 처리의 일원화**(`app/services/virtual_human_service/interview_context.py:162`와
      `app/services/virtual_human_service/main.py:1242`에 중복된 `get_applicant_info_for_section`을 하나로 통합한다).
      **동작은 바꾸지 않는다.** 통합 전후로 반환값이 일치하는 것을 확인한 뒤 다음으로 넘어간다
      → ai-backend #2121(리뷰 대기). 264개 시나리오에서 반환값·예외까지 일치함을 확인 완료
- [x] Pydantic(`app/api/v1/applicant_summary.py`)은 ai-backend #2123에서 `dataSources.personalInfo`를 배열화했다
- [ ] **FE 쪽 OpenAPI 타입을 재생성한다.** app1-frontend는 `src/types/applicant-summary.ts`에서
      `ApplicantSummaryCreateRequest` / `ApplicantSummaryDataSources`로 타입을 임시 보완해 두었으며,
      재생성 후 이 임시 보완을 제거한다

### Phase 1. 동작 검증 기반(dev만 / main)

**Phase 2 이후를 실기기에서 확인할 수 있는 상태를 먼저 만든다.** 지원자에 대한 영향은 dev의 대상 모집에 한정된다.

> **준비와 실행을 나눈다.** 파일(`jobs.json`)과 SQL 절차의 준비는 이 Phase에서 먼저 끝내지만,
> **DB 실행은 Phase 3의 조회 진입점이 들어간 뒤에** 한다. 설정을 해석할 수 없는 상태에서 `job_route_urls` 행만 넣으면
> 생성 페이지가 `summaryConfig`를 얻지 못해 「문제가 발생했습니다」에서 멈추고, **플로우가 막다른 길이 된다**
> (`generating-applicant-summary.tsx:43-51`. company2는 FE config가 없으므로 config로의 폴백도 동작하지 않는다).

- [x] **dev의 대상 모집에 넣을 `/generating-applicant-summary/...` 행을 준비한다.**
      `job_route_urls`에 `/personal-info/` 뒤·AI 면접 앞에 1행 삽입한다
      → #5379(리뷰 대기). SQL 절차는 `docs/work/plan/2026/20260905-applicant-summary-route-url-insert.md`
- [x] **`prisma/seeds/development/data/jobs.json`의 `routeUrls`를 고쳐도 dev에는 반영되지 않는다.**
      `seedCompanyJobDataFromJson()`(jobs.json 투입)을 호출하는 것은 `seedLocalOnly()`뿐이고, `seedDevOnly()`는
      `recruitment-flow.json` 계열만 호출한다(`prisma/seed.ts:45-52`, `:66-71`). **dev에는 DB 직접 INSERT로 넣는다**.
      jobs.json 갱신은 local과 정의 기록을 위해 별도로 한다.
      **`seedProductionCompanyJobDataFromJson()`은 어디에서도 호출되지 않으므로**, 운영도 마찬가지로 DB 직접 INSERT가 필요하다
- [x] company8과 같은 형태로 한다(`flowStep` / `flowStepType` / `stepTitle` / `stepDescription` / `durationLabel` / `stepDetail`은 **모두 `null`**. 스텝 제목에 표시하지 않는다)
- [x] **URL에 쿼리를 쓰지 않는다**·seed 실행 조건·SQL 직접 변경과의 충돌은 research 논점 7의 제약 표를 지킨다
- [ ] **【실행】** dev의 `job_route_urls`에 INSERT한다(**Phase 3의 조회 진입점이 들어간 뒤에**. 절차서의 SELECT로 대상을 확인한 후 실행)
- [ ] **【실행】** 대상 모집의 설정 행을 투입한다(**Phase 3의 테이블이 생긴 뒤에**. 쓰기는 SQL로 운용)
- [ ] `/generating-applicant-summary/`의 모바일 표시를 dev 실기기에서 확인한다(**대기 시간이 0이어도 이 페이지는 거친다**).
      모바일판 라우트 신설은 별개 사안이므로 이번에는 하지 않는다(→ §8 향후 6)

### Phase 2. AP 면접 라우트 배선(영향 없음 / main) — **완료**(#5377 머지 완료)

- [x] `src/app/v2/interview/ap/custom/[company]/[sessionId]/page.tsx` — searchParams 읽기와 prop 추가
- [x] `src/app/v2/interview/mobile/ap/custom/[company]/[sessionId]/page.tsx` — 위와 동일(PC판과 같은 형태)
- [x] `src/components/contents/interview-screen/v2/ap/interview-screen.tsx` — `vhOrchestratorConfig`에 추가(죽은 prop이 여기서 해소된다)
- [x] `src/components/contents/interview-screen/v2/mobile-ap/interview-screen-mobile-ap.tsx` — `vhOrchestratorConfig`에 추가
- [x] `src/components/contents/interview-screen/v2/mobile-ap/interview-screen-mobile-ap-client.tsx` — `type Props`에 `applicantSummaryId?: string;`를 추가
- [x] 이미 배선된 2개 라우트의 회귀 확인(`src/app/interview/custom/...` / `src/app/v2/interview/custom/...`는 건드리지 않는다)
- [x] **인수 조건**: URL에 `applicantSummaryId`가 없으면 기존대로 동작할 것

행 번호·참고 구현(`.../v2/stt/interview-screen.tsx:92`)·선택 사항인 +1 파일(AP trial)은 research 논점 4의 표에 있다.

### Phase 3. 설정 DB화와 사실 블록 생성(영향 없음 / main) — **구현 완료·리뷰 대기**(#5378 / #5380 / ai-backend #2123)

**app1-frontend(설정 DB화)**

- [x] **설정 테이블 신설과 마이그레이션**(`job_applicant_summary_configs` 1개만. 정의는 요건서 §3.6.
      **`job_route_url_id`를 UNIQUE로 하고 `job_id`는 유니크로 하지 않는다** = 분석 대상 스텝 단위)
- [x] **해석 순서 `DB 행 → FE config → 기본값`의 조회 진입점**(DB 행이 없는 모집은 기존대로 FE config에서 해석시킨다)
- [x] **`questionGroupId`의 쿼리 의존 제거**(설정을 DB 행에서 가져오므로, 쿼리 / 패스로 공급하는 경로는 만들지 않는다)
- [x] **인수 조건**: 설정 행을 만들지 않는 한 기존 18개사의 해석 결과가 바뀌지 않을 것(요건서 §3.5 N5).
      실재하는 20개의 config ID 전건을 테스트로 검증 완료

**app1-frontend(요약 생성 쪽)**

- [x] **설정 행의 스텝 유형에서 답변 스토어를 해석하는 구현**(`job_route_urls.flow_step_type` → 스토어 대응은 요건서 §3.1)
- [x] `DataSourceConfig`에 지원자 답변 스토어를 추가(`src/configs/applicant-summary/types.ts`).
      설정 쪽은 스텝을 가리키기만 하고 스토어명은 다루지 않지만, 해석 후의 내부 표현으로는 필요하다
- [x] **유효한 설정을 가진 모든 스텝분을 하나의 `summary_data`로 모은다**(요건서 §3.6.
      `applicantSummaryId`는 모집당 하나로 유지하고, 면접 라우트의 배선을 늘리지 않는다)
- [x] `dataSources` 조립 분기 추가(`use-generate-applicant-summary.hook.ts:102-122`)
- [x] **삽입 질문은 OFF**(DB 경로는 `enable_embedded_q`의 기본값이 `false`·요건서 §3.6 / §3.5 N7.
      FE config 경로의 기본값 `true`는 바꾸지 않는다. ON인 채로는 기업별 질문 YAML이 없어 면접 중에 500이 된다)

**app1-ai-backend(조회와 정형)**

- [x] `personalInfo` 데이터 소스 구현(SQLAlchemy 모델 **5개**. 그룹 마스터가 1개 늘어난다 =
      `applicant_facts`의 키에 쓰는 섹션의 `code`와 제목의 `name`이 거기에만 있기 때문)
- [x] **반복 인스턴스를 뭉개지 않는 정형**(「1번째 회사: 기업명 / 재직 기간 / …」 형태. 선택지는 `inputType`으로 분기해 choice 라벨을 JOIN).
      직무 경력 항목은 `job_title` = `1`(선택식·선택지 14건) / `company_name` = `0` / `employment_period` = `4`로 **섞여 있으므로**
      분기가 필요하다. `job_title`에 자유 기술 폴백은 두지 않는다
- [x] **LLM을 호출하지 않는 생성 분기** 신설(`needs_llm_summary`에 해당하는 입력으로 `ApplicantAnalyzer` 생성 자체를 건너뛴다).
      `__init__`에서 빼서 지연 생성 property로 만들었다(생성만으로 YAML을 읽으므로 호출을 생략하는 것만으로는 부족하다)

**확인(dev)**

- [ ] Phase 1에서 넣은 dev 모집에서, 요약이 생성되어 면접에 전달되는 데까지 통과시킨다
- [ ] 기존 기업의 회귀 확인(요건서 §3.5의 대표 3개 패턴을 dev에서 1번씩 통과시킨다)

### Phase 4. 프롬프트와 운영 플로우 반영(지원자에게 보인다 / release) — **프롬프트만 구현 완료**(ai-backend #2122)

**여기만이 면접 동작을 바꾼다.** release 브랜치에 싣고 릴리스 단위로 확인한다.

- [x] `work_history_start` / `work_history_ing`의 status 프롬프트 재작성(내용은 §5)
      → ai-backend #2122(리뷰 대기). 나열 순서 수정 5곳 모두 반영 완료
- [x] `prisma/seeds/production/data/jobs.json`에 운영 행을 기록한다(#5412. #5383에서 실수로 main에 넣어,
      #5411로 취소한 뒤 release에 다시 넣었다)
- [ ] **【실행】** 운영의 `job_route_urls`에 INSERT한다(DB 직접. 절차서는 #5379)
- [ ] 운영의 대상 모집에 설정 행을 투입한다
- [ ] §4의 완료 판정 3개 항목을 실기기에서 확인한다
- [ ] **롤백 수단을 준비해 둔다.** `is_enabled`를 내리는 것만으로는 되돌아가지 않는다.
      설정 행이 0건이 되면 해석 순서가 FE config로 떨어지지만, **company2는 FE config가 없으므로 해석 결과가 `null`이 되어
      생성 페이지가 「문제가 발생했습니다」에서 멈춘다**(`applicant-summary-config.server.ts`의 `resolveApplicantSummaryConfig`).
      **롤백은 `job_route_urls`의 생성 페이지 행을 삭제한다**(절차는 `docs/work/plan/2026/20260905-applicant-summary-route-url-insert.md`의
      롤백 2개 패턴). 설정 행 무효화와 함께 사용한다

## 4. 완료 판정(Phase 4의 인수)

| #   | 충족할 것                                                                               |
| --- | ---------------------------------------------------------------------------------------- |
| 1   | 면접관이 **회사명을 제시하며** 말을 꺼낸다. 지원자가 근무처를 스스로 떠올려 열거할 필요가 없다 |
| 2   | 제시하는 순서가 **최근 것부터**(`employment_period`의 종료 연월 내림차순)                       |
| 3   | 재직 기간·직종은 사전 정보에서 제시되며 **다시 묻지 않는다**. **퇴직 사유만** 면접에서 묻는다     |

## 5. 면접 프롬프트 변경 내용(app1-ai-backend)

`applicant_info`는 모든 LLM 호출의 `input_data`에 항상 실리므로(research G2), **ai-backend의 코드 변경은 불필요하며
YAML만 고치면 된다**. 대상은 2개뿐이고, `input_variables`에 `applicant_info`를 선언한 것만 영향을 받으므로
같은 모집의 나머지 11개의 동작은 바뀌지 않는다. 구현 예시는 `app/yaml/prompts/ja/status/*.company8.yaml`.

| #   | 파일                                                          | 현행                                                                                                                                            | 변경                                                                       |
| --- | ----------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------- |
| 1   | `app/yaml/prompts/ja/status/work_history_start.company2-ap_v2.yaml` | `input_variables`는 `chat_history` / `input` / `applicant_family_name`의 3개(`:2-5`). **고정된 일괄 질문**(근무처별 재직 기간·업무·퇴직 사유를 한꺼번에 묻는다)을 **한 글자도 바꾸지 않고** 출력한다(`:13`, 제약은 `:21`) | `applicant_info`를 선언하고, 사전 정보에서 **1개 회사를 제시하며 말을 꺼내는** 형태로 |
| 2   | `app/yaml/prompts/ja/status/work_history_ing.company2-ap_v2.yaml`   | `input_variables`는 4개(`:2-6`). 아래 표의 6개 항목                                                                                            | `applicant_info`를 선언하고 아래 표대로 재작성                            |

**`work_history_ing`의 변경점**

| #   | 현행                                                                                   | 변경                                                                                                  | 행                                                            |
| --- | -------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------- | ------------------------------------------------------------- |
| a   | 절차 1 「**대화 이력과 직전 답변에서** 지원자가 언급한 근무처를 모두 적어낸다」 = 구두 진술이 유일한 정보원 | 사전 정보의 직무 경력 목록을 정보원으로 한다                                                            | `:18`                                                         |
| b   | 절차 3 「남은 근무처를 **재직 기간이 짧은 순**으로 나열한다. 불명확한 근무처는 맨 앞」                | 「**최근 것부터**」(`employment_period`의 종료 연월 내림차순)로 변경                                        | `:25`                                                         |
| c   | 같은 나열 순서에 대한 언급이 그 밖에도 있다                                                         | **총 5곳**의 수정이 필요                                                                         | `:25` / `:40`(보완 시에도 같은 순서) / `:49`·`:58`(예 1·예 2) / `:147`(출력 직전 재검토) |
| d   | 현직 제외를 대화 이력으로 판단                                                           | `employment_status`(재직 중 / 퇴직)로 판정할 수 있다                                                      | `:24`                                                         |
| e   | 재직 기간·업무 내용·퇴직 사유 3개 항목을 모두 구두로 확인                                | 재직 기간·업무 내용은 사전 정보로 확인 완료 처리하고, **사실상 「퇴직 사유」만 묻는** 흐름으로 한다(3개사 이상에서 퇴직 사유를 우선하는 기존 로직 `:37-40`과 정합) | `:11-13`                            |
| f   | 문형 고정이 3개(재직 기간 / 업무 내용 / 퇴직 사유)                                      | 재직 기간·업무 내용의 2개 문형은 쓰지 않게 된다. **퇴직 사유 문형(`:119`, `:131-136`)은 그대로 남긴다**   | `:117-120`                                                    |

**미입력 항목의 처리**: 분기 구현은 하지 않고 프롬프트 안에서 해결한다. 현행 프롬프트는 이미 「미확인이면 묻는다 /
한 번 물었으면 Good으로 한다」를 YAML 안에서 처리하고 있어(`:90-93`, `:146-150`), 사전 정보로 채워진 항목을 「확인 완료」로
취급하는 기술을 추가하는 것만으로 충분할 전망이다.

## 6. 이번에 해결할 수 있는 범위(QA 과제로 되돌리는 방법)

**32행은 해결. 23행은 부분 대응에 그친다.** QA 과제 관리 시트로 되돌릴 때는 이 구분이 필요하다.

| 면접 섹션            | 사전 답변과의 중복                                            | 출처              | 이번           | 상태                                             |
| ------------------------- | ----------------------------------------------------------- | ----------------- | -------------- | ------------------------------------------------ |
| ❻ `work_history`          | 재직 기간·기업명·직종이 중복(퇴직 사유만 미취득)          | personal-info     | **대응한다**   | **부분 해결**(퇴직 사유는 계속 면접에서 묻는다)     |
| ❸ `commute`               | **완전 중복**(통근 수단·편도 소요 시간)                      | entry-movie 폼 | 대응하지 않음  | **미대응인 채로 남는다**                             |
| ❹ `commute_fare_info`     | 내용 중복(교통비 확인 사항을 이미 읽음 처리로 취득 완료)                  | entry-movie 폼 | 대응하지 않음  | **미대응인 채로 남는다**                             |
| ❺ `employment_dual_work`  | 부분적으로 도출 가능(`employment_status = 在職中`(재직 중)인 직무 경력이 있는가) | personal-info  | 대응하지 않음     | **미대응인 채로 남는다**                             |

- **32행(직무 경력의 입사 월·퇴직 월을 바탕으로 질문)**: §4의 완료 판정을 충족하면 **해결**
- **23행(답변 완료 사항의 재질문)**: ❻의 중복만 해소. **❸❹❺는 손대지 않음**. 전면 해결에는 `entryMovieForm` 데이터 소스
  추가(§8 향후 2)가 필요

## 7. 하지 않는 것

- 섹션별 슬라이스의 **동작 수정**(형제 키 이월. 이번에는 발생하지 않으므로 불필요·research 논점 6). **중복의 일원화는 한다**
- 미입력 항목의 분기 구현·밸리데이션·UI 변경
- 면접 시간 추산
- 지원자용 설명 추가
- `entryMovieForm` 데이터 소스 추가
- 관리 화면(DB화는 하지만 쓰기는 seed / SQL 운용)
- `questionGroupId`의 임시 공급(패스로의 폴백·화면 전환 시 쿼리 부여)
- `user_form_sessions`에 의존하는 응시 이력 구축(`enableExamHistory`)

## 8. 향후(이번에는 하지 않는다)

| #      | 내용                                                                                   | 무엇이 동작하게 되는가                                                                        |
| ------ | -------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------- |
| 향후 1  | 배선을 **최하류에서의 쿼리 직접 읽기**로 맞춘다                                               | interview page 139개 모두에 효과가 있다. AP 이외의 새 라우트에도 자동으로 효과가 있다. **착수 전에 `useSearchParams`의 미확인 사항을 해소할 것** |
| 향후 2  | **`entryMovieForm` 데이터 소스 추가**                                                | ❸`commute` / ❹`commute_fare_info`의 중복이 해소되고 **23행이 전면 해결**된다                   |
| 향후 3  | 파일 입력(이력서·ES)을 다루고 `applicant_summary` 쪽(LLM 추출)을 사용한다             | 자유 기술의 요약이 필요한 기업에 대응할 수 있다. **이때 슬라이스 수정(형제 키 이월)이 필수가 된다**. 생성 대기가 다시 생긴다 |
| 향후 4  | **관리 화면 UI**(요건서 §4) = DB화의 **단계 ②**. 배치 위치는 「분석 대상 스텝 쪽」으로 재검토가 필요 | 기업이 직접 설정을 작성할 수 있게 된다                                                            |
| 향후 5  | 기존 config의 DB 이관 = DB화의 **단계 ③**                                              | 설정이 한 곳에 집약된다. `src/configs/applicant-summary/`를 제거할 수 있다                          |
| 향후 6  | **`/generating-applicant-summary`의 모바일판 라우트**를 만든다                           | 모바일 지원자가 PC판 레이아웃의 대기 화면을 거치지 않게 된다. **별개 사안으로 진행한다**                |
| 향후 7  | **요약의 응시 단위를 통합 플로우 세션에 맞춘다**(`UserApplicantSummary.user_form_session_id` 연결 변경) | `user_form_sessions` 폐지를 따라갈 수 있고, 설정(`job_route_url_id`)과 요약의 단위가 맞춰진다. **전제: #5201(진행 상황 기록)의 머지**. 교체 재응시의 표현은 미확인(research 부록 미확인 11) |

## 10. 남은 작업

코드는 모두 머지 완료이며, 여기서부터는 DB 조작과 실기기 확인이다.

| # | 작업 | 전제 / 주의 |
| --- | --- | --- |
| 1 | **DB 아젠다 확인** | `job_interview_configs` 행과 `job_interview_sections`가 1건 이상 있으면 YAML의 중간 섹션이 DB 쪽으로 교체된다. 섹션 마스터에 `company2-ap` 계열 행은 1건도 없으므로, **DB 아젠다가 유효하면 `work_history`를 `prompt_version: company2-ap_v2`로 선택할 수 없어 프롬프트 변경이 실행 경로에 반영되지 않는다**. 다른 작업보다 먼저 확인한다 |
| 2 | dev의 `job_route_urls`에 INSERT | 절차서는 `docs/work/plan/2026/20260905-applicant-summary-route-url-insert.md` |
| 3 | dev의 설정 행 투입 | 쓰기는 SQL로 운용 |
| 4 | dev에서 전체 흐름 확인 | 요약 생성 → 면접에 전달 / 생성 페이지의 모바일 표시 / 기존 기업의 회귀 3개 패턴 |
| 5 | 운영의 `job_route_urls`에 INSERT와 설정 행 투입 | dev에서 통과한 뒤 |
| 6 | 운영에서 §4의 완료 판정 3개 항목 확인 | 면접관의 발화를 눈으로 확인한다 |
| 7 | FE 쪽 OpenAPI 타입 재생성 | `src/types/applicant-summary.ts`의 임시 보완 타입을 제거한다 |
| 8 | `prisma/README.md`의 「채용 플로우 설정」에 이 설정을 추가 기재 | ER 다이어그램 자체는 #5376에서 추가 완료 |
| 9 | **app1(web)에 schema를 동기화한다** | `JobApplicantSummaryConfig`가 web의 `schema.prisma`에 없다. prisma 스킬의 체크리스트 항목. app1 쪽의 `schema-sync` 스킬로 한다 |
| 10 | ~~프록시에서 생성 API의 `userId` / `jobId`를 세션에 바인딩하고 트라이얼을 거부한다~~ | **완료**(#5413, release/20260915). 3개 경로 모두에 바인딩. `main` 반영은 release → main 흐름에서 확인한다 |
| 11 | ~~사실 블록 경로는 항상 재생성한다~~ | **완료**(ai-backend #2139). 기본 정보의 기본 제외도 같은 PR |
| 12 | ~~`merge_sections`를 `instance_index` 키로 묶는다~~ | **완료**(ai-backend #2140) |
| 13 | `docs/requirements/20250920-case-interview-api.md`의 `dataSources` 기술 갱신 | 생성 API의 계약이 바뀌어 낡은 내용이 되었다 |
| 14 | **면접 시작 API에서 `applicantSummaryId`의 소유자를 검증한다** | ai-backend `interview_response.py`는 받은 ID를 검증 없이 사용한다. 프록시의 바인딩(#5413)은 VPC 내부에서의 호출에는 효과가 없으므로 backend 쪽 계층이 필요하다 |
| 15 | ai-backend의 Cloud Run을 `allUsers`에서 IAM 인증으로(인프라 과제·별도 등록) | `modules/run-backend`가 `roles/run.invoker`를 `allUsers`에 부여. 네트워크 경계만이 방어가 되고 있다. 이 기능에 한정되지 않는다 |

**롤백은 `job_route_urls`의 행을 삭제한다.** `is_enabled`를 내리는 것만으로는 해석 순서가 config로 떨어진 데다
company2는 config가 없으므로 `null`이 되어, 생성 페이지가 「문제가 발생했습니다」에서 멈춘다.

## 9. 참조

- PR company1/app1-frontend#5309(이 4개 문서)
- 변경하는 리포지토리: **app1-frontend**(배선·설정 테이블과 조회 진입점·seed) / **app1-ai-backend**(데이터 소스·생성 분기·프롬프트).
  **app1(web)** 은 이번에는 변경하지 않는다(향후 관리 화면에서 대상이 된다)
- 사고 선례: company17 #5083(`enableEmbeddedQuestions`의 기본값 때문에 면접 중 500) / #4659(mobile page의 전달 누락)
