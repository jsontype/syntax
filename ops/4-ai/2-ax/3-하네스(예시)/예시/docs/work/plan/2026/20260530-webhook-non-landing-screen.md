# AI 면접 커스터마이즈의 랜딩 화면 이외에서도 webhook을 발화시키는 대응

> 상태: 구현 완료·PR #4140 머지 완료(mergedAt 2026-05-30T02:16:14Z / mergeCommit b51d588 / CI 전체 통과)
> PR: https://github.com/company1/app1-frontend/pull/4140
> 관련 진행 관리: [20260530-progress-management.md](./20260530-progress-management.md)

## 개요

AI 면접 커스터마이즈에서 랜딩 화면(커스텀 결과 화면) 이외의 시점/화면에서도 ats2 webhook을 발화시키는 대응을 한다. 구체적으로는 기본 표준 결과 화면(`/interview/result/[sessionId]`)으로 흘러간 경우에도 ats2에 연동(webhook 발화)되도록 한다.

## 관련 자료

- [../bug/20260527-company4-ats2-submission-no-history.md](docs/work/bug/2026/20260527-company4-ats2-submission-no-history.md) — company4 계열에서 응시 후 app0 쪽은 「제출 완료」인데 ats2 쪽에 이력(webhook)이 반환되지 않는 현상의 버그 조사. 당일의 webhook URL 갱신에 기인한 별개 현상인지 과거 현상의 재발인지는 미확정.
- [./20260527-ats2-demo2-webhook-url-production-update.md](./20260527-ats2-demo2-webhook-url-production-update.md) — ats2-demo2(company4-demo2)의 `ats_webhook_url`을 운영 AlloyDB에서 stg103 계열로 갱신하는 작업 기록(확인→UPDATE→확인의 SQL 절차).

### 관련 자료에서 뽑은 요점(이번 현상과의 관계)

`20260527-company4-ats2-submission-no-history.md`는 **이번 요청과 거의 같은 현상을 근본 원인까지 확정 완료**했으며, 이 작업의 직접적인 동기·근거가 되었다.

- **§5.1 / §5.4**: 해당 job의 `jobs.interview_end_url`이 빈 문자열 `""`(또는 `null`)이면 `use-interview-end-url.ts`의 falsy 판정으로 Priority 3(기본값 `/interview/result`)으로 fallback되어, **커스텀 결과 화면(ats2 webhook의 유일한 발화 화면)에 도달하지 않는다** → webhook 미발화.
- **§5.1 끝부분**: 표준 결과 화면 라우트 `src/app/interview/result/[sessionId]/page.tsx` 및 `Result` 컴포넌트에는 webhook을 호출하는 코드가 **전혀 없다**(grep 0건으로 확인 완료).
- **§5.4 배경 원인 2(fail-silent 설계)**: 표준 화면에 webhook 호출이 없고, 또한 `company4/result.tsx` 쪽도 반환값을 검증하지 않으므로, 「제출 완료로 표시되는데 연동되지 않은」 상태를 아무도 감지할 수 없다.
- **§5.5 (2-b)**: 구조적 수정으로 「**표준 결과 화면에서도 ats 연동을 호출**」하는 안이 이미 제시되어 있다(이번 요청 그 자체). 「제출 UX·중복 전송 가드의 설계가 필요하므로 영향 범위가 넓다」 「도입 여부는 리뷰에서 판단」이라고 주기되어 있다.

## 배경·목적

### 사용자 요청(ats2 고객사 대상)

- 현재 ats2 webhook은 **「AI 면접 커스터마이즈의 랜딩 화면(커스텀 결과/랜딩 페이지)」에서만 발화**하며, **기본 표준 결과 화면에서는 연동되지 않는다**.
- 기본 표준 결과 화면으로 흘러간 경우에도 ats2 webhook이 제대로 발화·연동되도록 하고 싶다.
- 그 구현 방침을 정리한다(이 작업은 조사와 방침 제시까지. 구현은 별도).

### 왜 기본 화면에서는 발화하지 않는가(배경)

ats2 webhook의 발화 경로는 「커스텀 결과 화면의 제출 처리」로 한정되어 있다. `jobs.interview_end_url` 미설정(빈 문자열/null) 등의 이유로 면접 후 리다이렉트가 표준 결과 화면으로 fallback되면, webhook 경로 자체를 구조적으로 지나지 않는다([20260527 bug §5](docs/work/bug/2026/20260527-company4-ats2-submission-no-history.md)에서 확정). 이 때문에 「app0상으로는 제출 완료인데 ats2에 이력이 반환되지 않는」 현상이 발생한다.

## 조사·확인 사항

> 사실 기반·file:line 포함. 리포지토리: `app1-frontend`.

### 1. ats2 webhook의 발화 지점(전수)

중심 함수 `Ats2WebhookService.sendInterviewCompletedWebhook(sessionId, isCustom, version)`(`src/services/ats/ats2/webhook.ts:21`)의 호출 지점은 아래 **2개 경로뿐**:

- [x] **화면(제출 처리) 경유**: API Route `src/app/api/ats/ats2/webhook/route.ts:13`이 호출한다. 이 Route를 호출하는 것은 hook `sendInterviewSummaryResult`(`src/components/contents/custom-result/hooks/use-ats-integration.hook.ts:42` / `getWebhookEndpoint`에서 `ats2` → `/api/ats/ats2/webhook`, `src/.../use-ats-integration.hook.ts:151`). 그 hook을 호출하는 것은 **커스텀 결과 화면의 `handleSubmit`**뿐:
  - `src/components/contents/custom-result/company4/result.tsx:198` `await sendInterviewSummaryResult(selectedSessionId, true, company)`(ats2 = company4의 랜딩 화면)
  - 다른 커스텀 기업(company3 / company2 / ats1 등)도 같은 형태지만, 이들은 ats1용 hook 경유(`useAts1Integration`)이며 ats2가 아니다.
- [x] **자동 제출 배치 경유**: `src/services/batch/auto-submission.ts:464`(`processAts2Integration`)가 `sendInterviewCompletedWebhook`을 직접 호출한다. 발화 대상은 `scripts/batch/daily/auto-submission.ts`에 하드코딩된 job 설정(예: `company4-max-qa` / `company4-default-qa`에서 `integration:'ats2'`, `scripts/batch/daily/auto-submission.ts:382-404`)으로 한정된다.
- [x] **기본 표준 결과 화면(`Result`)에는 webhook 호출이 없다**: `src/components/contents/result/result.tsx`(전문 확인)에는 `sendInterviewSummaryResult` / `useAtsIntegration` 호출이 존재하지 않는다. 제출 버튼도 없고, 「응해 주셔서 감사합니다」 표시와 「다시 응시하기」만 있다. 표준 라우트 `src/app/interview/result/[sessionId]/page.tsx`도 `Result`를 렌더링할 뿐이다(5행).

> 주: `result/result-with-report` `result/result-with-submission`에는 webhook 호출이 있다(`result-with-report.tsx:199` / `result-with-submission.tsx:204`, 모두 `isCustom=true`·version=company). 다만 이들은 「기업 담당자용 리포트 제출 흐름」의 컴포넌트이며, 면접 후 지원자의 리다이렉트 목적지인 `Result`와는 별개다. 지원자의 표준 결과 화면(`Result`)에는 없다.

### 2. 커스텀/기본의 분기와 `isCustom`의 의미

- [x] **면접 후 리다이렉트 목적지 결정**: `src/hooks/use-interview-end-url.ts`의 `determineInterviewEndUrl`(`:66`). 우선순위는 (1) 쿼리 파라미터(`allowQueryOverride`일 때) → (2) `jobs.interview_end_url` → (3) 기본값 `process.env.NEXT_PUBLIC_INTERVIEW_END_URL || '/interview/result'`(`:70,:92`).
- [x] **fallback 조건(기본 화면으로 떨어지는 이유)**: `jobs.interview_end_url`이 빈 문자열/`null`(falsy)이면 `getInterviewEndUrl`(`:134-140`)에서 `jobConfig=undefined`가 되고, Priority 2를 건너뛰어 Priority 3의 기본값 `/interview/result`로 떨어진다([20260527 bug §5.1](docs/work/bug/2026/20260527-company4-ats2-submission-no-history.md)에서 확정).
- [x] **커스텀 결과 화면 라우팅**: `interview_end_url=/interview-results/custom/[company]` → `src/app/interview-results/custom/[company]/[sessionId]/page.tsx` → `getCompanyComponent`(`src/components/contents/custom-result/get-company-component.ts:13`)에서 기업별 컴포넌트를 해석. `default:`는 표준 `Result`로 fallback(`:39-41`).
- [x] **`isCustom` 인수의 의미**: webhook 발화 여부와는 **무관**. `src/services/ats/ats2/webhook.ts:90-92`에서 **report_url의 형태만 전환하는** 플래그.
  - `isCustom=true` → `${base}/company-report/custom/${version}/${sessionId}`
  - `isCustom=false` → `${base}/company-report/${sessionId}`
  - 현재 커스텀 화면에서의 호출은 항상 `isCustom=true`·`version=company`(`company4/result.tsx:198`). 배치도 `isCustom: true`·`version:'company4'`(`scripts/batch/daily/auto-submission.ts:390-391`).
- [x] **현재 기본 화면에서 발화하지 않는 이유(명기)**: webhook을 호출하는 코드가 커스텀 결과 화면의 `handleSubmit`에만 존재하고, 표준 `Result`(지원자가 fallback으로 도달하는 화면)에는 webhook 호출도 제출 UI도 없기 때문. `isCustom`의 참/거짓은 발화 가부를 바꾸지 않는다(발화 경로에 도달해야 비로소 쓰이는 인수).

### 3. 완료→결과/랜딩 화면 전환 흐름

- [x] 면접 종료 → `useInterviewEndUrl`의 결정 URL로 이동.
- [x] 커스텀 기업: `interview_end_url=/interview-results/custom/company4` 등 → 커스텀 결과 화면(랜딩 화면) → `handleSubmit`에서 webhook 발화.
- [x] 표준/fallback: `/interview/result/[sessionId]` → `Result`(webhook 없음).
- [x] `check-job-state.tsx`(`src/components/contents/interview-setup/check-job-state/check-job-state.tsx:87-115`)에서도 면접 횟수 도달 시 `customResultPath` 유무로 「표준 `/interview/result`」와 「커스텀 결과 화면」을 나눠 표시. `customResultPath`가 없으면 표준 화면으로(webhook 없음).

### 4. webhook 발화에 필요한 전제 데이터의 취득 가부(기본 화면 컨텍스트)

- [x] **webhook이 필요로 하는 데이터**(`src/services/ats/ats2/webhook.ts:32-101`): `sessionId`로 `interview_sessions`를 조회해 `atsIntegration`(`='ats2'` 판정) / `atsId`(client_entry_id) / `job.companyCode` / `job.code` / `company.atsWebhookUrl` / `report_url`(env `NEXT_PUBLIC_FRONTEND_BASE_URL` + sessionId로 생성)을 **서버 측에서 sessionId만으로 자기 완결적으로 취득**한다.
- [x] **결론: 표준 결과 화면의 컨텍스트에서도 `sessionId`만 넘기면 발화에 필요한 데이터는 모두 갖춰진다**. `Result`는 props로 `sessionId`를 받고 있다(`result.tsx:14-18`, 라우트 `interview/result/[sessionId]/page.tsx`에서 전달). `session.user`(NextAuth)에서 `job_id` 등도 취득할 수 있다. 프런트 쪽에서 추가 데이터를 모을 필요는 기본적으로 없다.

### 5. 관련 버그 조사와의 관계(재게재·확정 사항)

- [x] [20260527 bug](docs/work/bug/2026/20260527-company4-ats2-submission-no-history.md)는 「기본 화면으로 떨어져 ats2가 연동되지 않는」 현상을 **DB 사실+로그 사실+코드 근거**로 확정 완료했다. 근본 원인은 `jobs.interview_end_url` 빈 문자열화(관리 화면 = 이 리포지토리 밖의 버그) → 표준 화면 fallback → webhook 미발화.
- [x] 같은 문서 §5.5(2-b)가 이 작업의 「표준 화면에서도 연동」 안을 이미 방침으로 제시했다(영향 범위가 넓다는 주기 포함). 이 작업은 이 (2-b)를 구체화하는 것.

## 구현 방침(최종·PR #4140에서 채택)

> 당초 안(표준 `Result` 화면의 마운트 시에 자동 발화하는 안 A-1)은 **철거**. 지원자용 표준 `Result`는 손대지 않고, 제출 흐름을 가진 `feedback-history`를 발화점으로 하며, 영향 범위를 **ats2로 한정**하는 방침으로 확정·구현했다.

### 채택한 구현(최종 diff·merge-base 기준 7개 파일)

- **`src/components/contents/feedback-history/feedback-history.tsx`**: 제출(submitted) 시에 `useAtsIntegration.sendInterviewSummaryResult(sessionId, isCustomReportEnabled(companyCode, 'company-report'), companyCode)`를 호출해 ATS webhook을 발화. 제출 상태 변경은 통일 핸들러 `handleConfirmStateChange`에 집약하고, **SUBMITTED 분기에서만** 발화. 이에 따라 표준 흐름의 제출 조작에서도 ats2 연동이 실행된다(main에서는 미발화였던 신규 기능).
- **`src/components/contents/custom-result/hooks/use-ats-integration.hook.ts`(+test)**: `atsType=null`(연동 없음)일 때의 ats1 fallback 전송을 **제거**(null은 발화하지 않음).
- **`src/components/contents/result/hooks/use-ats-integration.hook.ts`(+test)**: 위와 같은 동기화 수정.
- **`src/services/ats/ats2/webhook.ts`(+test)**: ats2 멱등화 가드를 추가(`atsSyncStatus==='success'`면 건너뜀).
- **발화 가부·라우팅은 hook 쪽에서 담보**: ats2/ats1/ats3는 각 엔드포인트로 발화하고, 연동 없음(atsType=null)은 발화하지 않는다. 당초 검토한 on-demand fetch는 최종적으로 삭제하고, 취득해 둔 atsType을 직접 참조하는 형태로 정리.
- **ats1/ats3/prisma는 변경에 포함하지 않음**: 영향 범위를 ats2로 한정. ats1/ats3는 종전대로 발화하지만 추가 가드는 넣지 않았다.

### 영향 평가(결론: 기존 기능에 거의 영향 없음)

- 변경한 hook의 기존 이용은 **result-with-submission / result-with-report / company4의 3개 화면뿐**(다른 result 계열은 별도 hook `useAts1Integration` 경유라 영향 밖).
- null fallback 제거에 따른 외부 전송 동작의 변화는 **0**(기존 fallback 대상인 ats1 서버가 비 ats1을 거부했기 때문에 실질적인 전송은 발생하지 않았다).
- ats2 멱등화 가드는 모든 ats2 경로에 적용되지만, 기존 정규 흐름은 단발 전송이므로 **사고성 중복 전송만 억제**한다(정상 케이스의 동작은 불변).
- `feedback-history`에서의 발화는 **신규 기능**(main에서는 미발화).

## 조사·확인 사항(재게재·확정 완료)

> 조사 시점의 사실. 최종 구현은 위 「구현 방침(최종)」대로 `feedback-history` 발화로 확정.

## 남은 과제·확인 필요

- [ ] 대상 ats2 기업이 `disable-submission: false`(제출 버튼이 나오는 설정)로 **표준 feedback-history를 사용하는 전제**인지 확인 필요.
- [ ] `feedback-history`에서 atsType 취득 완료 전에 제출한 경우의 누락(이론상 리스크. 제출은 모달 확인을 거치므로 통상은 문제가 되지 않을 전망).
- [ ] [20260527 bug]의 근본 원인(`interview_end_url` 빈 문자열화 = 관리 화면 버그)은 이 작업에서는 고치지 않는다(관리 화면 쪽의 항구 대처는 별도 관리).

## 검증(머지 후)

- [x] CI 전체 통과(lint / test / type-check / format / label / scan).
- [ ] 운영/QA에서 ats2 기업의 제출 흐름으로부터 webhook이 발화해 `interview_reports.atsSyncStatus='success'`가 되는지 동작 확인할 여지.
- [ ] 같은 세션에서 제출 후 재제출/배치가 실행되어도 ats2 멱등화 가드로 이중 발화하지 않는지 확인.
- [ ] 연동 없음(atsType=null) 기업·ats1/ats3 기업의 동작이 종전대로인지 확인.

### 개발 환경에서의 확인 수단

> dev(development / app2-development)에서 「feedback-history의 제출 → ats2 webhook 발화」를 확인하는 절차. 사실은 file:line / 문서 기재로 근거를 확인하고, 확증이 없는 부분은 「확인 필요」라고 명기한다.

#### 1. 전제 조건(dev에서 갖춰져 있는지 먼저 확인)

webhook이 발화하는 조건은 서버 측 `Ats2WebhookService.sendInterviewCompletedWebhook`이 sessionId만으로 전체 데이터를 조회해 판정한다(`src/services/ats/ats2/webhook.ts:32-101`). dev에서 아래가 갖춰져 있어야 한다:

- [ ] **대상 세션이 ats2 연동**: `interview_sessions.ats_integration='ats2'`. ats2 entry 경로 `/ats2`를 지나면 `ATS_TYPE_ATS2`(`='ats2'`)로 임시 세션이 만들어진다(`src/app/(ats)/ats2/route.ts:5,69`). `!= 'ats2'`면 건너뛰어 발화하지 않는다(`webhook.ts:66-68`).
- [ ] **`atsId`(client_entry_id)가 있음**: 없으면 건너뜀(`webhook.ts:71-74`). entry POST의 `client_entry_id`가 반영된다.
- [ ] **대상 기업의 `Company.atsWebhookUrl`이 dev에 설정되어 있음**: 미설정이면 `⚠️ No atsWebhookUrl configured`로 `false`를 반환하고 발화하지 않는다(`webhook.ts:87-91`). dev DB(AlloyDB / `companies.ats_webhook_url`, `prisma/postgresql/schema.prisma:51`)에서 확인한다. **dev의 설정 유무·수신처 URL은 확인 필요**(리포지토리에 seed 없음. `prisma/postgresql/`은 schema와 migrations뿐).
- [ ] **`NEXT_PUBLIC_FRONTEND_BASE_URL`이 dev에 설정되어 있음**: 미설정이면 report_url을 생성할 수 없어 발화하지 않는다(`webhook.ts:94-98`). **dev의 값은 확인 필요**.
- [ ] **제출 버튼이 나오는 전제(표준 feedback-history 사용)**: `isSubmissionDisabled(companyCode)`(`src/utils/company-custom-helper.ts:425-428`, `disable-submission` 플래그)가 `false`일 것. `true`면 제출 관련 UI가 나오지 않아 제출 조작 자체를 할 수 없다(`feedback-history.tsx:115,154-160`). ats2의 대표인 `company4`는 `CUSTOM_COMPANIES_CONFIG`에 미등록 → `isRegisteredCompany=false` → `isSubmissionDisabled=false`(제출 가능)가 될 전망(`company-custom-helper.ts:426`). **대상 기업의 등록 유무는 확인 필요**.

> 보충: `feedback-history`에서 넘기는 `isCustom`은 `isCustomReportEnabled(companyCode,'company-report')`의 결과(`feedback-history.tsx:88-92`). 이것은 webhook의 **발화 가부가 아니라 report_url의 형태만** 전환한다(`webhook.ts:90-92`, `/company-report/custom/...` 또는 `/company-report/...`). 발화 가부에는 영향을 주지 않는다.

#### 2. ats2 세션 시작 절차(dev)

- 문서 `docs/ats/ats2/integration-check-guide.md`와 테스트 도구 `docs/ats/ats2/ats2-test.html`을 사용한다.
- **dev 엔드포인트**: `https://app.development.app2.app0-dev.example/ats2`(`ats2-test.html:178`의 「개발 환경」 option, PRESETS.dev `:230-234`와 일치. MEMORY의 도메인 기재와도 정합).
- **POST 형식**(`src/app/(ats)/ats2/route.ts:48-64`):

  ```
  POST /ats2?company_code={company_code}&job_code={job_code}
  Content-Type: application/x-www-form-urlencoded

  client_entry_id={임의 값}
  ```

  - `company_code` / `job_code`는 URL 쿼리, `client_entry_id`는 POST 바디(필수 3항목. 빠지면 `/not-found`로 303).

- **`ats2-test.html` 사용법**: 브라우저에서 파일을 연다 → 「환경」에서 「개발 환경」을 선택 → 「프리셋」에서 「개발 환경용」을 고르면 company/job이 자동 설정(dev 프리셋은 `company_code=company4` / `job_code=company4`, `ats2-test.html:230-234`) → `Client Entry ID`를 입력(예: `ats2-applicant-001`) → 「전송」. `form.action`이 `{dev}/ats2?company_code=...&job_code=...`로 조립되어 POST된다(`ats2-test.html:262-280`). 「curl 명령 표시」로 동등한 `curl -X POST`도 생성 가능(`:289-298`).
  - ⚠️ dev 프리셋의 `job_code=company4`가 **dev DB에 실제로 존재하는 채용 job 코드인지 확인 필요**(운영 프리셋은 `company4-a89757fd-...`라는 UUID 포함. dev 쪽의 올바른 값은 문서에 미기재). 존재하지 않는 job이면 후속 흐름이 진행되지 않을 가능성.
- **정상 시**: 303으로 `/?company_code=...&job_code=...`에 리다이렉트되어 홈 화면에 도착한다(`route.ts:94-98`, `integration-check-guide.md:67-72`).

#### 3. 응시~제출 조작

1. 위 리다이렉트 후의 홈에서 면접을 시작 → 셋업 → 면접을 완료한다(`integration-check-guide.md:74-82`).
2. 면접 후의 표준 감사 화면 `Result`(`src/components/contents/result/result.tsx`)의 「**실시 이력**」 버튼을 누른다 → `/feedback-history`로 이동(`result.tsx:46-48,92-100`).
3. feedback-history에서 대상 리포트의 「**제출하기**」를 누르고, 확인 모달에서 「제출하기」를 확정한다(`feedback-history.tsx:160,210-228`).
4. 확정하면 `handleConfirmStateChange(SUBMITTED, ...)`가 실행되고, 상태 저장 후에 `sendInterviewSummaryResult(...)`를 호출한다(`feedback-history.tsx:86-97`). ats2 세션이면 `getWebhookEndpoint('ats2')='/api/ats/ats2/webhook'`로 POST(`use-ats-integration.hook.ts:48,150-151,162-173`) → `Ats2WebhookService`가 발화(`route.ts:12-13`).

#### 4. 발화 관측 방법(확실도가 높은 순)

- **(A) DB에서 `interview_reports.atsSyncStatus` 확인【가장 확실】**: 제출 후 성공하면 `atsSyncStatus='success'` + `atsSyncedAt`이 설정된다(`webhook.ts:124-134`). 실패 시는 `'failed'`(`:135-144`). 테이블 `interview_reports`, 컬럼 `ats_sync_status`(`schema.prisma:389`). 확인 SQL 예(dev AlloyDB):
  ```sql
  SELECT session_id, ats_integration, ats_sync_status, ats_synced_at, report_submission_state
  FROM interview_reports
  WHERE session_id = '<대상 sessionId>';
  ```
  기대: `report_submission_state='submitted'`이면서 `ats_sync_status='success'`.
- **(B) 브라우저 Network 탭**: 「제출하기」 확정 시에 `POST /api/ats/ats2/webhook`(바디 `{ sessionId, isCustom, version }`)이 전송되고, 응답이 `{ success: true }`일 것(`use-ats-integration.hook.ts:162-183`, `route.ts:6,15`). 이것이 보이면 「화면 → API」까지는 도달한 것이다.
- **(C) dev 서버 로그(Cloud Run)**: 발화 본체 `Ats2WebhookService`는 서버 측(Next.js의 API Route 안)에서 동작하므로, 지원자 프런트 = **`web` 카테고리**의 로그에 출력된다(log-collection SKILL.md: `web` = Cloud Run 지원자 프런트). `.claude/skills/log-collection/`의 `fetch_logs.sh`를 `ENV=app2-dev`로 사용한다:
  ```bash
  .claude/skills/log-collection/scripts/fetch_logs.sh web app2-dev \
    "<START+09:00>" "<END+09:00>"
  ```
  grep 키워드(`webhook.ts`의 로그 문구):
  - `🎯 ats2 webhook: Checking session`(호출 시작, `:27`)
  - `✅ Successfully sent ats2 webhook for session:`(성공, `:125`)
  - `⚠️ No atsWebhookUrl configured`(webhook URL 미설정, `:89`) / `ℹ️ Session ... is not using ats2 ATS integration`(ats2 이외, `:67`) / `ℹ️ ats2 webhook already sent successfully ... skipping`(멱등화에 의한 건너뜀, `:82`) / `❌ Failed to send ats2 webhook`(전송 실패, `:136`)
  - ⚠️ dev의 `web` Cloud Run **서비스 실제 이름은 확인 필요**(명명 규칙 `{service}-{project_name}-{env_name}`만 확인, 실제 이름은 infra 쪽에서 확인 필요. `fetch_logs.sh`의 카테고리 `web` 지정으로 해결될 것으로 상정).
- **(D) 수신처(`atsWebhookUrl`) 쪽에서의 수신 확인**: 전송 페이로드는 `{ event:'interview_completed', client_entry_id, completed_at, report_url }`(`webhook.ts:114-119`). ats2 쪽 테스트 환경/수신처 로그에서 수신을 확인할 수 있으면 가장 직접적이지만, **dev의 수신처가 어디인지·로그 열람 가부는 확인 필요**(리포지토리 밖).

#### 5. 확인할 수 있는 동작의 기대값

- ats2 세션(`ats_integration='ats2'`)에서 제출 → **발화한다**(`ats_sync_status='success'`).
- 연동 없음(`atsType=null`) → `getWebhookEndpoint(null)=null`이므로 **발화하지 않는다**(`use-ats-integration.hook.ts:48-52,154-156`. 본 PR에서 null fallback 전송을 제거 완료).
- 제출 이외의 상태 변경(`planned` / `declined`) → **발화하지 않는다**(`handleConfirmStateChange`의 SUBMITTED 분기에서만 발화, `feedback-history.tsx:86`).
- 제출 완료 세션을 재제출 / 그 후 배치가 실행되어도 → 멱등화 가드로 **이중 발화하지 않는다**(`atsSyncStatus='success'`면 건너뜀, `webhook.ts:76-84`).

#### 6. 확인 시에 빠지기 쉬운 점

- **atsType 취득 시점**: `useAtsIntegration`은 `sessionId` 변경 시에 `/api/interview-sessions/{sessionId}`에서 `atsIntegration`을 비동기로 취득해 `atsType`에 넣는다(`use-ats-integration.hook.ts:19-36`, API 쪽 `select.atsIntegration`, `src/app/api/interview-sessions/[sessionId]/route.ts:34`). `feedback-history`에서는 제출 대상 `targetSessionId`가 모달을 열었을 때 설정되고(`feedback-history.tsx:50,66-69`), 확인 모달을 거치므로 통상은 취득이 시간 안에 끝난다고 상정하지만, **취득 전에 확정하면 `atsType=null`로 취급되어 발화하지 않는** 이론상 리스크가 있다(남은 과제에도 기재). Network에서 `interview-sessions/{id}`가 먼저 실행되었는지 확인하면 좋다.
- **멱등화 가드로 두 번째는 `success`인 채 skip**: 한 번 성공한 세션은 다시 조작해도 전송되지 않는다(`webhook.ts:76-84`). 「발화했는가」를 재현 확인하려면 매번 **새로운 client_entry_id / 새로운 세션**으로 수행한다. `atsSyncStatus`가 이미 `success`인 것은 관측 대상으로 삼지 않는다.
- **발화해도 webhook URL이 미설정이면 `false`/DB는 갱신되지 않는다**: `atsWebhookUrl`이 없으면 전송 전에 `false`로 빠져나가며, `ats_sync_status` 갱신도 실행되지 않는다(`webhook.ts:87-91`은 updateMany를 거치지 않음). 「화면을 조작했는데 DB가 바뀌지 않는」 경우에는 먼저 (C)의 로그에서 `⚠️ No atsWebhookUrl configured`를 의심한다.
- **제출 실패는 제출 흐름을 깨뜨리지 않는다(fail-safe)**: webhook에서 예외가 나도 catch하여 제출 처리는 완료된다(`feedback-history.tsx:93-96`). 화면상으로는 제출 성공으로 보여도 webhook이 실패했을 수 있으므로, 화면 표시만으로 판단하지 말고 (A)/(C)로 근거를 확인한다.

## 메모

- 표준 결과 화면 `Result`(`src/components/contents/result/result.tsx`)는 지원자용의 「응해 주셔서 감사합니다」 화면으로, 제출 버튼도 webhook 호출도 없다. `result-with-report` / `result-with-submission`은 기업 담당자용의 별도 흐름(혼동 주의).
- `isCustom`은 webhook의 발화 가부가 아니라 report_url의 형태만 전환하는 플래그(`src/services/ats/ats2/webhook.ts:90-92`).
- 운영의 ats2 job은 배치의 하드코딩 설정(`scripts/batch/daily/auto-submission.ts`)이 전부를 망라하지 않으므로, 배치만으로는 모든 ats2 job의 연동을 보장할 수 없다.
