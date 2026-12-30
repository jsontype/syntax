# 지원자 입장 E2E(인증 입구 전수 커버와 상태 불일치 색출) 설계·구현 계획

작성일: 2026-09-18
최종 갱신: 2026-09-18
상태: 진행 중

## 이 파일의 역할

discussion의 결정에 근거한 E2E 설계와, 거기서 도출한 구현 TODO를 둔다. 버그의 사실은 bug, 결정 경위는 discussion을 참조하고 다시 싣지 않는다. 버그 수정 설계는 여기에 두지 않고, D-11 / D-12 결정 후에 Step으로 추가한다.

- 상류: `bug/2026/20260918-invitation-entry-cross-job-state.md`, `discussion/2026/20260918-invitation-entry-cross-job-state.md`
- 관련: `docs/design/applicant-entry-authentication.md`, `src/e2e/README.md`, 총괄 플로 세션의 E2E 헬퍼 `src/e2e/helpers/flow-session.ts`(PR #5199)
- 정본 리포지토리: app1-frontend

## 전제

초대 코드 입장 후 다른 모집의 cookie / Route Plan이 남아 404나 다른 플로로의 이동이 발생했다(bug). 원인은 입구마다 cookie·session·sessionStorage가 기록되는 방식이 다른 데 있으며, 실측한 2가지 증상 이외의 조합을 색출하기 위해 인증 입구를 전수 커버하는 E2E를 먼저 작성한다(D-1).

따르는 결정: D-1 ~ D-10, D-12, D-13. D-11(cookie 불일치의 수정 방침)은 미결이며, 계층 3·4의 결과를 보고 정한다.

스코프 외:

- 버그 수정 구현(D-11 / D-12 결정 후)
- Google 소셜 로그인, Service2 loginless, ATS3 이외의 loginless(D-2)
- 인증 메일 수신(D-3)
- 입구 자체의 에러 계약(D-10)

## 설계

### 용어

| 용어         | 의미                                                                                                                                                                 |
| ------------ | -------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 기존 로그인  | `/sign-in?company_code&job_code`의 Cognito 메일+PW. session의 company / job은 cookie 기점                                                                            |
| 초대 입장    | `/v/:invitationCode`(B-1 / B-3)와 `/i/:invitationCode`(B-2). provider는 `login`. session의 company / job은 초대 코드 기점이며 cookie를 쓰지 않는다                   |
| 공개 응모    | `/ov/:entryCode`(A-1)와 `/ovsi/:entryCode`(A-2). session을 만들지 않는다                                                                                             |
| 상태 3점     | cookie의 `company_code` / `job_code`, session(`/api/auth/session`)의 `company_code` / `job_code` / `provider`, sessionStorage `route_control_state`(Route Plan)      |
| JOB_FLOW     | 모집 「E2E-01 플로 있음」. routeUrls 있음(§데이터). 계층 4의 「routeUrls 있음」                                                                                       |
| JOB_LEGACY   | 모집 「E2E-02 플로 없음」. routeUrls 없음, `interview_url` = `/interview/trial`. 공개 응모(`entry_code`)도 이 모집으로 시험한다. 계층 4의 「routeUrls 없음」          |
| JOB_OTHER    | 모집 「E2E-03 플로 없음 메일 생략」. 교차 입장에서 cookie / plan을 오염시키는 「다른 모집」 역할과 B-3(`skip_email_login`) 양쪽에 사용한다                           |
| 빨강 spec    | 알려진 버그를 재현해 실패하는 것을 상정한 spec. `test.fail()`은 붙이지 않는다(D-7)                                                                                   |

### 플로우

입장 후의 공통 경로와, 상태 3점이 어디에서 기록되는지. 분기 조건은 bug §코드 조사를 참조.

```mermaid
flowchart TD
  SI["/sign-in?company_code&job_code<br/>기존 로그인"] -->|middleware가 cookie를 씀| EN
  LL["/loginless?…&ats_integration=ats3<br/>loginless"] -->|middleware가 cookie를 씀| ENL["/interview-setup/enter-name-loginless"]
  V["/v /i<br/>초대 입장"] -->|cookie를 쓰지 않음·쿼리 없음| EN["/interview-setup/enter-name"]
  EN --> ISR{interviewSetupRedirect<br/>routeUrls 있음?}
  ISR -->|있음| CE["/controller/entry"]
  ISR -->|없음·interviewSetupUrl 없음| LAY{layout<br/>cookie == session?}
  LAY -->|일치| SETUP["기존 셋업 화면<br/>useTryRoutePlanNext"]
  LAY -->|불일치·cookie 없음| NF["404"]
  CE --> MM{hasUrlCodes && session != URL?}
  MM -->|true| SO["signOut → /sign-in"]
  MM -->|false| RU{routeUrls 있음?}
  RU -->|있음| INIT["initialize()로 plan 생성<br/>→ 첫 스텝"]
  RU -->|없음| FB["ENTRY_URL로 되돌림<br/>reset() 하지 않음"]
  SETUP -->|plan 있음| NEXT["/controller/next → plan의 다음 스텝"]
  SETUP -->|plan 없음| TRIAL["/interview/trial …"]
  INIT -->|스텝이 /interview-setup/*일 때| LAY
```

### 상태 스냅숏 헬퍼(계층 2의 실체)

`src/e2e/helpers/auth-state.ts`를 새로 만든다. 모든 spec이 입장 직후와 각 이동 후에 호출한다.

| 함수                              | 내용                                                                                                                                                                                                                                                                                                                          |
| --------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `readAuthState(page)`             | cookie는 `page.context().cookies()`에서 `company_code` / `job_code`. session은 `page.request.get('/api/auth/session')`의 `company_code` / `job_code` / `provider` / `invitation_code`. plan은 `page.evaluate`로 `sessionStorage.getItem('route_control_state')`를 JSON 파싱해 routes의 첫 URL과 현재 index를 가져온다 |
| `expectAuthState(page, expected)` | 위 3점을 기대값과 비교한다. 기대값은 `{ cookie: { company, job } \| null, session: { company, job, provider } \| null, plan: { job } \| null }` 형태. `null`은 「없음」을 assert한다                                                                                                                                         |
| `attachAuthState(page, label)`    | `test.info().attach()`로 3점을 JSON으로 남긴다. 계층 2의 표는 이것을 1개 spec에서 나열한다                                                                                                                                                                                                                                    |

대기 방식: 고정 wait를 쓰지 않는다. `expect.poll(() => readAuthState(page))`로 3점이 갖춰질 때까지 기다린다(PR #5199의 `fetchRecruitmentFlowSession`과 같은 방식). `/controller/entry`에서는 `startRecruitmentFlowSession`이 await되지 않으므로, plan 생성은 `route_control_state`의 출현으로 판정한다.

채택하지 않은 안: DevTools Protocol로 cookie를 직접 읽는 것. `context.cookies()`로 충분하다.

### 입구의 page object

`src/e2e/pages/auth/`를 신설한다. 기존 `pages/`와 마찬가지로 조작만 갖고, assert는 spec에 둔다.

| 파일                       | 대상                                                | 조작                                                                                                                                                                                                       |
| -------------------------- | --------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `sign-in.page.ts`          | `/sign-in`                                          | `specs/auth/login-setup.spec.ts`와 같은 email / password 입력과 로그인 누르기. 기존 spec은 건드리지 않는다(채택하지 않은 안: login-setup을 이 page object로 맞추기. 무관한 리팩터링을 PR에 섞지 않기 위해 미채택) |
| `invitation-login.page.ts` | `/v` `/i`의 Login 모달                              | 「답변 시작」→ 메일 입력(B-3와 재입장에서는 메일 입력란이 없는 것을 판정할 수 있는 getter)→「위 내용에 동의하고 로그인」. `/i`는 확인용 메일 입력란도 채운다                                               |
| `public-entry.page.ts`     | `/ov` `/ovsi`                                       | 성명·메일·전화·동의 → 확인 → 등록. 재전송은 메일 → 전송. 전송 완료 모달의 getter                                                                                                                           |
| `loginless-ats3.page.ts`    | `/loginless?…&ats_integration=ats3&client_entry_id=` | 동의 전송                                                                                                                                                                                                  |

env가 없는 spec은 기존 관례대로 `test.skip`한다(`hasAuthState()`와 같은 취급).

### 입장 절차(`src/e2e/flows/default/auth-entry.flow.ts`)

page object를 조합해 「입장이 성립해 입구 URL을 벗어날」 때까지 진행하는 범용 절차. `enterByCredentials` / `enterByInvitation` / `enterByLoginlessAts3`와, Route Plan 첫 개인정보 입력을 채우고 진행하는 `passPersonalInfoStep`(최상위 항목만으로 진행할 수 없으면 연락처·주소·경력까지 채우고 재시도).

**시작 위치를 결정적으로 만들 수는 없다.** 총괄 플로 세션의 리셋 API는 초대 코드로 입장한 session에 403을 반환한다(Step 1 실행에서 확인). 같은 지원자로 반복하면 `/controller/entry`가 이전 진척부터 재개하므로, 초대 코드로 들어가는 spec은 「처음에 착지」와 「재개 위치에 착지」를 모두 허용하도록 작성한다. 채택하지 않은 안: 리셋한 뒤 `/controller/entry`를 다시 여는 것(403으로 불가). 계층 4(D1 / D3)의 시작 전 리셋은 책임자가 SQL로 `user_recruitment_flow_sessions`를 지우거나, 리셋 API의 취급을 D-11 / D-12와 함께 결정한다(§TODO Step 3).

### env

| 변수                                                         | 값·용도                                                                                  | 기존 |
| ------------------------------------------------------------ | ---------------------------------------------------------------------------------------- | ---- |
| `E2E_LOGIN_EMAIL` / `E2E_LOGIN_PASSWORD`                     | 기존 로그인                                                                              | 있음 |
| `E2E_COMPANY_CODE`                                           | `e2e-entry`                                                                              | 신규 |
| `E2E_JOB_FLOW`                                               | `e2e-entry-9a4b631e-806a-4bd0-a663-ac3cdfe1884d`                                         | 신규 |
| `E2E_JOB_LEGACY`                                             | `e2e-entry-e1ad1546-62e3-4850-aff9-8f98920b1404`                                         | 신규 |
| `E2E_JOB_OTHER`                                              | `e2e-entry-9522a01b-b826-49f3-aced-0ffa5cbda1d3`(E2E-03)                                 | 신규 |
| `E2E_INVITATION_CODE_FLOW` / `E2E_INVITATION_EMAIL_FLOW`     | E2E-01의 지원자01(`e2e-01-flow@example.net`)                                             | 신규 |
| `E2E_INVITATION_CODE_LEGACY` / `E2E_INVITATION_EMAIL_LEGACY` | E2E-02의 지원자02(`e2e-02-legacy@example.net`)                                           | 신규 |
| `E2E_INVITATION_CODE_FAIL` / `E2E_INVITATION_EMAIL_FAIL`     | E2E-02의 지원자03(`e2e-02-mismatch@example.net`). A4 전용으로 잠금 횟수를 분리한다       | 신규 |
| `E2E_INVITATION_CODE_EMAIL_REG`                              | E2E-02의 지원자04(메일은 `…@example.com` 더미). B-2용, 일회용                            | 신규 |
| `E2E_INVITATION_CODE_SKIP_EMAIL`                             | E2E-03의 지원자05(`e2e-03-skip@example.net`). B-3용. JOB_OTHER로의 `/v` 입장에도 사용    | 신규 |
| `E2E_PUBLIC_ENTRY_CODE`                                      | E2E-02의 `entry_code`(`82JFR9QJ6E`)                                                      | 신규 |
| `E2E_LOGINLESS_ATS3_JOB`                                      | ATS3 loginless용. E2E-02를 재사용(후속 화면이 깨지지 않는지는 Step 1에서 확인)           | 신규 |

초대 코드 값은 문서에 쓰지 않고 env에만 둔다. `E2E_AUTH_JOB_CODE`(storageState 전환)는 이번 spec에서는 사용하지 않는다. 모든 spec이 깨끗한 context에서 입장한다.

### spec 목록

빨강은 bug의 증상을 재현해 실패하는 것을 상정한다. 기호는 §용어. **Step 0에서 E2E-01의 스텝 URL에 쿼리가 없음을 확인했으므로, cookie가 없을 때의 404는 코드상 확정으로 다룬다**(bug §미확정 사항 1은 해소).

**계층 1: 입구 단독(`src/e2e/specs/auth/entry/`)**

| ID  | spec                                      | 전제 데이터                        | 조작                                                                    | assert                                                                                                                                                                                                                                       | 기대                                                                        |
| --- | ----------------------------------------- | ---------------------------------- | ----------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------- |
| A1  | `credentials-sign-in.spec.ts`             | `E2E_LOGIN_*`, JOB_LEGACY          | `/sign-in?…LEGACY` → 메일+PW →「로그인」                                | URL이 `/interview-setup/enter-name`. cookie = LEGACY, session = LEGACY·`provider = 'credentials'`, plan 없음                                                                                                                                 | 초록                                                                        |
| A2  | `loginless-ats3.spec.ts`                   | `E2E_LOGINLESS_ATS3_JOB`            | `/loginless?…&ats_integration=ats3&client_entry_id=<uuid>` → 동의 전송   | URL이 `/interview-setup/enter-name-loginless`. cookie = session, `provider = 'loginless'`                                                                                                                                                    | 초록                                                                        |
| A3  | `invitation-v-standard.spec.ts`           | `E2E_INVITATION_CODE_FLOW` + EMAIL | `/v/<code>` → 메일 →「위 내용에 동의하고 로그인」                       | session = FLOW·`provider = 'login'`·`invitation_code` 일치. **cookie 없음**. `/controller/entry`를 거쳐 plan 처음(`/personal-info/…`)으로. plan = FLOW. 개인정보를 전송하면 order 1 `/interview-setup/recruitment-flow/enter-name`에서 404   | **빨강**(bug 원인 1, cookie 없음)                                           |
| A4  | `invitation-v-email-mismatch.spec.ts`     | `E2E_INVITATION_CODE_FAIL`         | 잘못된 메일로 전송                                                      | 불일치 에러 문구. session 없음                                                                                                                                                                                                               | 초록(1회만. 잠금 5회 중 소비)                                               |
| A5  | `invitation-v-skip-email.spec.ts`         | `E2E_INVITATION_CODE_SKIP_EMAIL`   | `/v/<code>` → 메일 입력란이 없는 것을 확인 → 로그인                     | session = OTHER·`provider = 'login'`. 착지한 enter-name은 cookie가 없어 404가 되지만, 이 spec은 session만 본다                                                                                                                                | 초록                                                                        |
| A6  | `invitation-i-email-registration.spec.ts` | `E2E_INVITATION_CODE_EMAIL_REG`    | `/i/<code>` → 메일 + 확인용 → 로그인                                    | session의 `user.email`이 등록값. 다시 `/i/<code>`를 열면 `/v/<code>`로 redirect                                                                                                                                                              | 초록(일회용. D-13)                                                          |
| A7  | `public-ov-signup.spec.ts`                | `E2E_PUBLIC_ENTRY_CODE`            | `/ov/<entryCode>` → 성명·더미 메일·동의 →「확인하기」→「등록하기」      | `POST …/public-entries/<code>`가 200(`waitForResponse`). 전송 완료 모달. session 없음                                                                                                                                                        | 초록(매번 행이 늘어남. D-13. API는 실패해도 200을 반환하는 계약이라 화면까지 본다) |
| A8  | `public-ovsi-resend.spec.ts`              | 위와 같음                          | `/ovsi/<entryCode>` → 메일 → 전송                                       | `POST …/resend`가 200. 전송 완료 모달. 「뒤로」로 `/ov/<entryCode>`                                                                                                                                                                          | 초록(위와 같음)                                                             |

**계층 2: 상태 스냅숏(`src/e2e/specs/auth/entry/state-matrix.spec.ts`)**

| ID  | 내용                                                                                                                | 기대                          |
| --- | ------------------------------------------------------------------------------------------------------------------- | ----------------------------- |
| B1  | A1 / A2 / A3 직후에 `attachAuthState`를 호출해 3개 입구 × 3개 상태를 1개 표로 첨부한다. assert는 각 입구의 기대값대로 | 초록(A3의 cookie 없음을 포함) |

**계층 3: 교차 입장(`src/e2e/specs/auth/cross-entry/`). 핵심**

| ID  | spec                                          | 1회차                                               | 2회차                                                                             | assert                                                                                                                                                                                                   | 기대                                                           |
| --- | --------------------------------------------- | --------------------------------------------------- | --------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------- |
| C1  | `legacy-to-legacy-flow-job.spec.ts`           | 기존 방식으로 LEGACY                                | `/controller/entry?…FLOW`                                                         | signOut → `/sign-in?…FLOW&callbackUrl=…`. session 없음                                                                                                                                                   | 초록(기존 동작 고정)                                           |
| C2  | `legacy-to-legacy-legacy-job.spec.ts`         | 기존 방식으로 FLOW                                  | `/interview-setup/enter-name?…LEGACY`                                             | layout에서 cookie(LEGACY) ≠ session(FLOW) → 404                                                                                                                                                          | 초록(기존 동작 고정. README 「다른 job은 state를 다시 취득」과 일치) |
| C3  | `invitation-to-invitation-flow-jobs.spec.ts`  | `/v`로 OTHER(B-3, enter-name 도달까지)              | `/v`로 FLOW                                                                       | session = FLOW. plan은 FLOW로 생성된다. cookie는 양쪽 모두 없음. 개인정보 전송 후 order 1에서 404                                                                                                        | **빨강**(원인 1, cookie 없음)                                  |
| C4  | `invitation-to-invitation-legacy-job.spec.ts` | `/v`로 FLOW → plan 생성(`/personal-info/…` 도달)    | `/?…LEGACY`에 접속해 cookie = LEGACY로 만든 뒤 `/v`로 LEGACY                      | enter-name은 cookie = session = LEGACY로 통과 → 성명 전송 → config-check → 기존 셋업의 출구에서 오래된 FLOW plan 때문에 `/controller/next` → FLOW 스텝으로. `route_control_state`가 FLOW 그대로       | **빨강**(원인 2. bug 증상 2의 재현)                            |
| C5  | `legacy-to-invitation.spec.ts`                | 기존 방식으로 LEGACY(cookie = LEGACY)               | `/v`로 FLOW                                                                       | session = FLOW·`provider = 'login'`, cookie = LEGACY 그대로. 개인정보 전송 후 order 1에서 404                                                                                                            | **빨강**(원인 1, 다른 모집의 cookie)                           |
| C6  | `invitation-to-legacy.spec.ts`                | `/v`로 FLOW → plan 생성                             | `/?…LEGACY` → `/sign-in?…` → 기존 로그인                                          | authGuard가 token이 있는 `/sign-in`을 entryUrl로 되돌림 → layout에서 cookie(LEGACY) ≠ session(FLOW) → 404. 기존 로그인 화면에 도달할 수 없음                                                             | 사실로서 고정(사양 미정의. discussion D-11의 판단 자료)        |
| C7  | `invitation-then-touch-other-query.spec.ts`   | `/v`로 FLOW → `/personal-info/…`에 도달             | 같은 탭에서 `/?…OTHER`를 열기만 하고(로그인하지 않음) → 원래 URL로 돌아가 개인정보 전송 | cookie가 OTHER로 덮어써진다. order 1에서 404. 첨부한 상태 표에서 A3(cookie 없음)와 구별한다                                                                                                       | **빨강**(원인 1. bug 증상 1의 재현 그 자체)                    |
| C8  | `invitation-reentry.spec.ts`                  | `/v`로 FLOW                                         | 같은 context에서 `/v/<FLOW>`를 다시 열기                                          | 모달에 메일 입력란이 없음(`isReentry`). 로그인으로 session 재발급, `job_applicant_id` 동일                                                                                                               | 초록                                                           |
| C9  | `invitation-with-matching-cookie.spec.ts`     | `/?…FLOW`에 접속(cookie = FLOW)                     | `/v`로 FLOW                                                                       | cookie = session = plan = FLOW로 order 1 이후도 통과                                                                                                                                                     | 초록(기준선)                                                   |
| C10 | `invitation-plan-then-legacy-login.spec.ts`   | `/v`로 FLOW → plan 생성 → signOut에 해당하는 상태   | 기존 방식으로 LEGACY                                                              | plan = FLOW가 남는지. 남으면 기존 경로에서도 원인 2가 발생한다                                                                                                                                           | 사실로서 고정                                                  |

**계층 4: 면접 완주(`src/e2e/specs/flows/companies/e2e-entry/`. flow는 `src/e2e/flows/companies/e2e-entry/`)**

| ID  | spec                                   | 입구                               | 경로                                                                                                              | assert                                                                                                                                                        | 기대                                                        |
| --- | -------------------------------------- | ---------------------------------- | ----------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------- |
| D1  | `e2e-entry-flow-invitation.spec.ts`    | `/v`로 FLOW                        | 개인정보 입력 → AI 면접(order 1~5, 기존 `runInterviewFlow`) → 마지막으로(order 6 `/interview-results/thank-you`)  | `fetchRecruitmentFlowSession(page)`가 `status = completed`, `currentOrder = 6`. 각 스텝 도달 시 `expectAuthState`(session = FLOW·`provider = 'login'`)        | **빨강**(order 1에서 404. 원인 1)                           |
| D2  | `e2e-entry-flow-credentials.spec.ts`   | 기존 방식으로 FLOW                 | D1과 같음                                                                                                         | D1과 같음 + cookie = FLOW                                                                                                                                     | 초록(기존 경로의 기준선)                                    |
| D3  | `e2e-entry-legacy-invitation.spec.ts`  | `/v`로 LEGACY(깨끗한 context)      | `/interview-setup/enter-name` → 기존 `runSetupFlow` → `/interview/trial/…` → `runInterviewFlow` → 착지            | plan 없음을 전 구간에서 assert. flow session은 생성되지 않음(`fetchRecruitmentFlowSession`이 null)                                                            | **빨강**(enter-name의 layout에서 cookie 없음 → 404. 원인 1) |
| D4  | `e2e-entry-legacy-credentials.spec.ts` | 기존 방식으로 LEGACY               | D3과 같음                                                                                                         | D3과 같음 + cookie = LEGACY                                                                                                                                   | 초록(기존 경로의 기준선)                                    |

계층 4는 시작 전에 `resetRecruitmentFlowSession(page)`(`helpers/flow-session.ts`)로 flow session을 지운다. 전용 기업이므로 삭제 대상은 E2E용 지원자로 한정된다(D-6 / D-13).

### 데이터

신규 테이블·컬럼은 없다. 초대 계열 E2E 전용 테스트 기업 `e2e-entry`를 dev에 신설했다(D-6. 책임자가 2026-09-18에 생성). bug를 실측한 `company27`의 모집은 사용하지 않는다.

**기업**

| 항목                      | 값          | 확인일     |
| ------------------------- | ----------- | ---------- |
| `companies.code`          | `e2e-entry` | 2026-09-18 |
| `enable_invitation_entry` | true        | 2026-09-18 |
| `agenda_version`          | v2          | 2026-09-18 |

**모집 3건**

| 모집                         | code                                             | routeUrls    | `skip_email_login` | `entry_code` | `interview_url`    | `is_active` | `interview_limit` | 기간                 |
| ---------------------------- | ------------------------------------------------ | ------------ | ------------------ | ------------ | ------------------ | ----------- | ----------------- | -------------------- |
| E2E-01 플로 있음             | `e2e-entry-9a4b631e-806a-4bd0-a663-ac3cdfe1884d` | 7행(아래 표) | false              | `NSR8F2A6Q7` | `/interview/trial` | true        | NULL              | 행 없음(항상 기간 내) |
| E2E-02 플로 없음             | `e2e-entry-e1ad1546-62e3-4850-aff9-8f98920b1404` | 없음         | false              | `82JFR9QJ6E` | `/interview/trial` | true        | NULL              | 행 없음              |
| E2E-03 플로 없음 메일 생략   | `e2e-entry-9522a01b-b826-49f3-aced-0ffa5cbda1d3` | 없음         | true               | `A9LAN76P27` | `/interview/trial` | true        | NULL              | 행 없음              |

**E2E-01의 스텝(`job_route_urls`)**. URL에 쿼리 `?company_code&job_code`는 없다.

| order | flow_step_type | url                                               |
| ----- | -------------- | ------------------------------------------------- |
| 0     | personalInfo   | `/personal-info/{step_access_uid}`                |
| 1     | aiInterview    | `/interview-setup/recruitment-flow/enter-name`    |
| 2     |                | `/interview-setup/recruitment-flow/config-check`  |
| 3     |                | `/interview-setup/recruitment-flow/browser-check` |
| 4     |                | `/interview-setup/recruitment-flow/camera-check`  |
| 5     |                | `/interview/trial`                                |
| 6     | ending         | `/interview-results/thank-you`                    |

`/personal-info/*`는 middleware의 matcher에 없어 cookie를 쓰지 않는다. order 1이 `/interview-setup/*`의 layout을 지나는 첫 URL이다.

**지원자 5명**(초대 코드는 env에만 둔다)

| 모집   | 성명         | 메일                                               | 용도                  |
| ------ | ------------ | -------------------------------------------------- | --------------------- |
| E2E-01 | E2E 지원자01 | `e2e-01-flow@example.net`                          | B-1 → 플로            |
| E2E-02 | E2E 지원자02 | `e2e-02-legacy@example.net`                        | B-1 → 기존 면접       |
| E2E-02 | E2E 지원자03 | `e2e-02-mismatch@example.net`                      | A4 메일 불일치 전용   |
| E2E-02 | E2E 지원자04 | `<uuid>@example.com`(관리 화면이 메일 공란이면 채번) | B-2 `/i`용. 일회용    |
| E2E-03 | E2E 지원자05 | `e2e-03-skip@example.net`                          | B-3과 「다른 모집」   |

`@example.com`은 더미 판정(`ATS_DUMMY_EMAIL_DOMAIN`)에 사용되므로 B-1용 지원자에게는 쓰지 않는다.

**재확인 SQL**

```sql
-- 기업
SELECT code, enable_invitation_entry, agenda_version FROM companies WHERE code = 'e2e-entry' AND deleted = false;

-- 모집
SELECT j.title, j.code, j.is_active, j.skip_email_login, j.entry_code, j.interview_setup_url, j.interview_url, j.interview_limit,
       up.start_date, up.end_date
FROM jobs j
LEFT JOIN usage_periods up ON up.job_id = j.id AND up.deleted = false
JOIN companies c ON c.id = j.company_id
WHERE c.code = 'e2e-entry' AND j.deleted = false ORDER BY j.title;

-- E2E-01의 스텝
SELECT r."order", r.flow_step_type, r.url FROM job_route_urls r JOIN jobs j ON j.id = r.job_id
WHERE j.code = 'e2e-entry-9a4b631e-806a-4bd0-a663-ac3cdfe1884d' AND r.deleted = false ORDER BY r."order";

-- 지원자
SELECT j.title, u.name_kanji, u.email, ja.invitation_code IS NOT NULL AS has_code
FROM job_applicants ja JOIN jobs j ON j.id = ja.job_id JOIN users u ON u.id = ja.user_id JOIN companies c ON c.id = j.company_id
WHERE c.code = 'e2e-entry' AND ja.deleted = false ORDER BY j.title, u.email;
```

## TODO

### Step 0: 테스트 데이터 확인과 준비(책임자)

- [x] 전용 기업 `e2e-entry`와 모집 3건을 dev에 생성했다(2026-09-18. 관리 화면)
- [x] 기업의 초대 코드 방식 ON, 어젠다 v2, 모집 활성화, 면접 횟수 제한 없음(2026-09-18. SQL로 확인)
- [x] E2E-01의 동선 7행을 생성하고 URL에 쿼리가 없는 것을 확인했다. A3 / C3 / D1 / D3은 빨강으로 확정(§spec 목록에 반영)
- [x] 지원자 5명과 초대 코드를 생성했다(관리 화면. 메일이 공란이면 더미 주소가 채번된다)
- [x] E2E-03의 `skip_email_login = true`를 SQL로 넣었다(2026-09-18. 관리 화면에 항목이 없음)
- [x] 초대 코드 5개와 `entry_code`를 env에 기록해 두었다(`src/e2e/.auth/e2e-entry.env`, gitignore 처리 완료)

확인 방법: §데이터의 재확인 SQL. migration·flag 없음.

### Step 1: 헬퍼·page object·계층 1·계층 2

- [x] `src/e2e/helpers/auth-state.ts`(`readAuthState` / `expectAuthState` / `attachAuthState` / `summarizeAuthState`)와 `src/e2e/helpers/entry-env.ts`(env 읽기와 skip 판정)
- [x] `src/e2e/pages/auth/`(`sign-in` / `invitation-login` / `public-entry` / `loginless-ats3`)와 `src/e2e/flows/default/auth-entry.flow.ts`
- [x] 계층 1 A1~A8, 계층 2 B1
- [ ] `E2E_LOGIN_EMAIL` 계정으로 `e2e-entry`의 모집에 기존 로그인이 가능한지 확인한다(담당의 env에 인증 정보가 없어 A1은 skip. 책임자의 env로 실행해 확인한다)
- [x] ATS3 loginless가 E2E-02에서 `/interview-setup/enter-name-loginless`까지 동작하는 것을 확인했다(A2 초록)
- [x] `src/e2e/README.md`에 「지원자 입장 E2E」를 추가했다

실행 결과(2026-09-18, dev. `pnpm exec playwright test src/e2e/specs/auth/entry`):

| spec | 결과                 | 비고                                                                                                                                                                         |
| ---- | -------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| A1   | skip                 | `E2E_LOGIN_*` 미투입                                                                                                                                                         |
| A2   | 초록                 | cookie = session = E2E-02, `provider = 'loginless'`                                                                                                                          |
| A3   | **빨강(예상대로)**   | cookie 없음·session = E2E-01·plan 있음. `/interview-setup/recruitment-flow/enter-name`에서 「찾으시는 페이지를 찾을 수 없습니다」. bug 원인 1의 cookie 없음 패턴을 재현       |
| A4   | 초록                 | 불일치 문구, session 없음                                                                                                                                                    |
| A5   | 초록                 | 메일 입력란 없음, session = E2E-03                                                                                                                                           |
| A6   | 초록                 | 지원자04의 메일을 `e2e-02-emailreg@example.net`으로 등록. 이후는 skip(재실행은 SQL로 `@example.com`으로 되돌림)                                                              |
| A7   | 초록                 | 200 + 전송 완료 모달. 지원자가 1명 늘어남                                                                                                                                    |
| A8   | 초록                 | 200 + 전송 완료 모달. 「이전으로 돌아가기」로 `/ov`                                                                                                                          |
| B1   | 초록                 | ATS3: cookie = session, plan 없음 / 초대: cookie 없음, plan 있음(표 첨부)                                                                                                    |

확인 방법: dev를 대상으로 `pnpm e2e -- src/e2e/specs/auth/entry`를 실행해 A3이 빨강, 나머지가 초록일 것. PR #5549

### Step 2: 계층 3 교차 입장

- [x] C4 / C10(Route Plan 잔류)을 먼저 분리해 PR #5541(base `main`, `test/route-plan-stale-e2e`)로 만들었다. C4는 dev에서 예상대로 빨강(2회차 입장 후에도 FLOW의 plan이 남아, enter-name 전송 후 `/controller/next` → `/interview-setup/recruitment-flow/config-check` → `camera-check`로 이동한다). C10은 `E2E_LOGIN_*` 미투입으로 skip
- [ ] C1~C3, C5~C9
- [ ] 빨강 spec(C3 / C4 / C5 / C7)이 bug의 증상과 같은 지점에서 실패하는 것을 `test.info().attach`의 상태 표로 확인한다

확인 방법: `pnpm e2e -- src/e2e/specs/auth/cross-entry`. 초록·빨강이 §spec 목록의 기대와 일치할 것. PR #(미생성. Step 1과 같은 PR이어도 됨)

### Step 3: 계층 4 면접 완주

- [ ] `src/e2e/flows/companies/e2e-entry/`에 입구만 교체할 수 있는 flow를 만든다(기존 `flows/default/`의 `runSetupFlow` / `runInterviewFlow`를 재사용)
- [ ] D1~D4
- [ ] 음성 소재는 기존 `voice-gen/sample/`을 재사용한다
- [ ] 시작 전 진척 리셋. 리셋 API가 초대 입장 session에서 403이므로, D1 / D3 전에 책임자가 SQL로 E2E-01 / E2E-02의 `user_recruitment_flow_sessions`를 지우는 절차로 할지, 다른 수단을 결정한다

확인 방법: `pnpm e2e -- src/e2e/specs/flows/companies/e2e-entry`. D2 / D4가 초록, D1 / D3이 빨강. PR #(미생성)

### Step 4: 수정 discussion 결정과 수정 PR

- [x] D-12(Route Plan 잔류)를 결정하고, 수정 PR #5540(base `release/20260929`)을 `RoutePlanProvider`만 수정하는 방식으로 교체했다. plan을 갖고 있고 로그인된 상태면 모집 API의 routeUrls와 plan의 내용(order / url)을 비교해 일치하지 않으면 `reset()`. Provider 테스트 10건 추가, 품질 게이트 통과. #5545(middleware에서 경로를 바꾸는 안)는 close
- [x] 로컬 확인(2026-09-18): 수정 브랜치를 `NEXT_PUBLIC_SERVICE_TYPE=entry`로 3000번 포트에 기동하고, 로컬 DB에 `e2e-entry`에 해당하는 데이터(기업·모집 2건·동선 6행·지원자 2명)를 만들어 PR #5541의 C4를 실행 → **초록**. 수정 전은 같은 조건에서 빨강
- [ ] 계층 3·계층 4의 빨강 spec 상태 표를 판단 자료로 D-11(cookie 불일치)을 결정한다
- [ ] 결정 후, 수정 설계를 이 plan에 Step 5 이후로 추가한다
- [ ] 수정 PR에서 빨강 spec이 초록이 되는 것을 완료 조건으로 한다(D-7)
- [ ] plan 완료 시 PR 번호를 bug §수정 필요 여부에 옮겨 적는다

## 참조

- bug §코드 조사(`release/20260929`의 file:line. 여기에 다시 싣지 않음)
- `docs/design/applicant-entry-authentication.md` §2.2 형식 목록, §2.3 이용 케이스
- `src/e2e/README.md` 인증 섹션(state.json 운용, 다른 job은 다시 취득해야 한다는 내용)
- `src/e2e/helpers/flow-session.ts`(`fetchRecruitmentFlowSession` / `resetRecruitmentFlowSession`, PR #5199)
- `src/e2e/specs/auth/login-setup.spec.ts`(기존 로그인 조작. Step 1에서 page object화한다)
- `playwright.config.ts`(baseURL 기본값 dev, `workers: 1`, `webServer` 없음)
- `src/hooks/use-try-route-plan.hook.ts`(기존 셋업 화면에서의 `/controller/next` 이동)
- `src/types/route-control.ts:38`(`route_control_state`), `src/types/invitation-entry.ts:30`(`ATS_DUMMY_EMAIL_DOMAIN`)
- app1 `services/web`: 모집 생성 API가 `entry_code`를 채번, 지원자 등록 모달은 메일이 공란이면 더미 주소를 채번
