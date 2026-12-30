# 초대 코드 입장 후 다른 모집의 cookie / Route Plan이 남아 404가 된다·다른 모집의 플로우로 이동한다

작성일: 2026-09-18
최종 갱신: 2026-09-18
상태: 진행 중
시작점: QA(development 환경에서 책임자의 동작 확인)

## 이 파일의 역할

초대 코드 입장(`/v/:invitationCode`)을 사용한 뒤 같은 브라우저에서 다른 모집의 상태(cookie·sessionStorage)가 남아 발생한 2가지 증상과 그 원인을 둔다. 수정 설계는 두지 않는다.

- 하류: `discussion/2026/20260918-invitation-entry-cross-job-state.md`(원인 특정 진행 방식·E2E로 찾아내는 방침)
- 관련: `docs/design/applicant-entry-authentication.md`(입장 방식 설계), 통합 플로우 세션 PR #5201 / #5203 / #5199 / #5526 / #5197

## 환경·증상

- 발견일: 2026-09-17
- 환경: development(`app.development.app2.app0-dev.example`, Cloud Run revision `web-app2-development-02063-4p9`)
- 대상 기업: `company27`
- 대상 모집(본문에서는 다음 약칭으로 쓴다)
  - JOB_FLOW = `company27-3cc24cde-…`: 아젠다 v2. `job_route_urls` 있음. 동영상 설명회 → AI 면접을 포함하는 플로우
  - JOB_LEGACY = `company27-0ddc489a-…`: 아젠다 미사용. `job_route_urls` 없음. `interview_setup_url` 비어 있음, `interview_url` = `/interview/trial`
  - JOB_OTHER = `company27-c41963e6-…`: 증상 1 시점에 cookie에 남아 있던 다른 모집
- 디바이스·브라우저: PC 브라우저(종류·버전은 불명)
- 표시된 에러: 증상 1은 「찾으시는 페이지를 찾을 수 없습니다」(404). 증상 2는 에러 표시 없음(의도하지 않은 화면으로 이동)

### 재현 절차·재현성

**증상 1: 초대 입장 후 AI 면접으로 이동하는 시점에 404**

1. 같은 브라우저에서 과거에 JOB_OTHER의 쿼리 포함 URL(`?company_code=company27&job_code=<JOB_OTHER>`)에 접속한 적이 있다(cookie `company_code` / `job_code`가 JOB_OTHER)
2. `/v/<JOB_FLOW 초대 코드>`에서 이메일 주소 대조로 입장한다
3. Route Plan에 따라 플로우를 진행해 동영상 설명회에서 AI 면접(`/interview-setup/recruitment-flow/enter-name`)으로 이동한다
4. 404가 된다

재현성: 조건(cookie가 다른 모집)을 충족하면 매번. 코드상 결정적(§코드 조사)

**증상 2: routeUrls가 없는 모집에 들어갔는데 다른 모집의 플로우로 이동한다**

1. 같은 브라우저에서 `/v/<JOB_FLOW 초대 코드>`로 입장해 Route Plan이 sessionStorage에 만들어진 상태로 만든다
2. `/?company_code=company27&job_code=<JOB_LEGACY>`를 열고 기존 셋업 화면(enter-name 이후)을 진행한다
3. 셋업 화면 출구에서 `/controller/next`가 호출되어 JOB_FLOW의 스텝(`/entry-form/aa7c3505-…`)으로 이동한다

재현성: 조건(오래된 Route Plan이 남아 있음)을 충족하면 매번. 어느 화면의 출구에서 넘어갔는지는 미확인(§미확정 사항)

### 기대값과 실제 동작

| 증상 | 기대값 | 실제 동작 |
| ---- | ----------------------------------------------------------------------------- | ----------------------------------------------------- |
| 1    | 초대 코드로 입장한 모집(JOB_FLOW)의 플로우가 끝까지 진행된다 | `/interview-setup/recruitment-flow/enter-name`에서 404 |
| 2    | JOB_LEGACY는 기존 경로(enter-name → 셋업 → `/interview/trial`)로 진행된다 | 다른 모집 JOB_FLOW의 폼 스텝으로 이동 |

성공한 조건과 실패한 조건의 차이: 기존 로그인(`/sign-in?company_code&job_code`)으로 같은 모집에 들어간 경우에는 발생하지 않는다. 초대 코드 입장(`provider: 'login'`) 후 같은 브라우저에서 다른 모집에 접속한 경우에 발생한다.

### 원문

책임자의 보고(개발자의 작업 세션 안. 티켓 없음):

> https://app.development.app2.app0-dev.example/interview-setup/recruitment-flow/enter-name 찾으시는 페이지를 찾을 수 없습니다 … 뭔가 다른 결함을 찾은 것 같네 이거

> 동영상 설명회에서 AI 면접으로 이동하는 시점에 아까 그 내용이 됩니다.

> 아젠다를 비활성화하고 AI 면접을 보려고 합니다. … 영문을 알 수 없는 동작을 하고 있다. 분명히 이상하다

> 지금 말하는 모집은 아젠다 v2를 한 번도 사용하지 않았습니다. 그래서 routeUrl이 존재하지 않을 것입니다. 그런데도 왠지 recruitment-flow를 사용하고 있습니다. https://app.development.app2…/entry-form/aa7c3505-… →이런 식으로 갑자기 form으로 이동하거나 합니다.

## 사실

### 타임라인

출처는 모두 브라우저의 DevTools console과 development DB에 대한 SQL. Cloud Logging은 사용하지 않았다.

| 일시(JST) | 이벤트 | 출처 |
| ----------- | ------------------------------------------------------------------------------------------------------------------------------ | ---------------- |
| 2026-09-17  | release/20261027의 dev 배포 완료(revision `web-app2-development-02063-4p9`) | Cloud Run |
| 2026-09-17  | 증상 1 보고 | 책임자 |
| 2026-09-17  | `/api/auth/session` 조회: `{ company_code: 'company27', job_code: '<JOB_FLOW>', provider: 'login' }` | DevTools console |
| 2026-09-17  | cookie와 session 비교: `company_code`는 둘 다 `company27`, `job_code`는 cookie=`<JOB_OTHER>` / session=`<JOB_FLOW>`, 일치 false | DevTools console |
| 2026-09-17  | JOB_LEGACY의 `interview_setup_url`이 비어 있고 `interview_url`이 `/interview/trial`임을 확인 | dev DB(SQL) |
| 2026-09-17  | 증상 2 보고 | 책임자 |

### 코드 조사

행 번호는 `release/20260929`(`/v` `/i` `/ov` `/ovsi`를 포함하는 최초의 릴리스 브랜치) 기준.

**cookie가 쓰이는 경로와 초대 입장이 그 경로를 거치지 않는 것**

- `src/middleware/save-query.ts:56-62`: 쿼리 `company_code` / `job_code`가 있을 때만 cookie를 `path=/`로 저장한다
- `src/middleware.ts:101-118`: matcher에 `/v` `/i` `/ov` `/ovsi`는 포함되지 않는다. 초대 입장의 페이지 표시에서는 middleware가 실행되지 않는다
- `src/libs/auth-options.server.ts:676`: jwt callback의 cookie 읽기/쓰기 블록은 `account.provider !== INVITATION_ENTRY_PROVIDER_ID`일 때만 통과한다. 초대 provider(`'login'`)는 통과하지 않는다
- `src/libs/auth-options.server.ts:749-763`: 초대 provider는 초대 코드에서 해석한 company / job을 token에 넣는다(cookie는 보지 않는다)
- `src/components/features/auth/login-modal/login-modal.tsx:33,116`: 입장 성공 후에는 `ENTRY_URL`(기본값 `/interview-setup/enter-name`)로 **쿼리 없이** `router.push`한다. 따라서 이동한 곳에서도 middleware는 cookie를 쓸 수 없다

**404 판정**

- `src/services/company/validate-session-and-cookie.ts:21-23`: cookie의 company / job과 session의 company / job의 **완전 일치**를 요구한다. cookie가 없는 경우에도 `undefined !== 'company27'`이므로 false
- `src/app/(entry)/interview-setup/layout.tsx:15-17`과 `src/app/interview-setup/layout.tsx:7-9`: false면 `notFound()`

**Route Plan 잔류**

- `src/types/route-control.ts:38`: Route Plan은 sessionStorage 키 `route_control_state`에 저장된다
- `src/components/contents/controller/entry/hooks/use-entry-controller.hook.ts:78`: `hasUrlCodes`는 URL 쿼리에 company / job이 있을 때만 true
- 같은 파일 `:101-110`: `hasCompanyJobMismatch = hasSession && hasUrlCodes && (session ≠ URL)`. true면 `signOut`하고 `/sign-in`으로. `/v` 경유는 쿼리가 없으므로 **이 검사를 거치지 않는다**
- 같은 파일 `:160`: `initialize()`(Route Plan 재생성)는 routeUrls가 있을 때만 호출된다
- 같은 파일 `:176`: routeUrls가 없는 모집은 `ENTRY_URL`로 되돌리기만 하고 `reset()`을 호출하지 않는다(이 파일에 `reset(` 호출은 없다)
- `src/hooks/use-try-route-plan.hook.ts`: `hasActivePlan`이면 `/controller/next`로 진행시킨다. 기존 셋업 화면 13곳이 사용한다. 오래된 plan이 남아 있으면 기존 경로 도중에 다른 모집의 스텝으로 넘어간다

**기존 로그인과의 차이**

- `src/middleware/interview-setup-redirect.ts:68-85`: `/interview-setup/enter-name`에 token을 가지고 들어오면 routeUrls가 있을 때는 `/controller/entry`, `interviewSetupUrl`이 있을 때는 그곳으로 현재 쿼리를 이어받아 302한다
- 기존 로그인은 쿼리 포함 URL로 들어오므로 cookie가 매번 쓰이고, `/controller/entry`에서는 mismatch 검사가 작동해 signOut된다. 초대 입장만이 이 2가지 방어를 빠져나간다

### 확정 사실

- 초대 코드 입장은 cookie `company_code` / `job_code`를 쓰지 않는다. 이유는 3가지가 겹쳐 있다(matcher 밖·jwt의 cookie 블록 제외·쿼리 없는 이동)
- `/interview-setup/*`의 layout은 cookie와 session의 완전 일치를 요구한다. 초대 입장 후의 cookie는 "없음" 또는 "이전에 접속한 다른 모집" 중 하나이므로 `/interview-setup/*`에 도달하면 404가 된다. dev에서 실측한 것은 "다른 모집" 패턴
- `/v` 경유는 URL에 쿼리가 없어 `hasUrlCodes = false`가 되고, `/controller/entry`의 mismatch 검사(signOut)가 실행되지 않는다
- `/controller/entry`는 routeUrls가 없는 모집에 들어가도 `reset()`을 호출하지 않아 이전 모집의 Route Plan이 sessionStorage에 남는다
- 인증 방식에 따라 sessionStorage 처리가 다른 것은 아니다. sessionStorage를 건드리는 것은 Route Plan의 provider뿐이고, `signOut()` 3곳 모두 건드리지 않는다. next-auth의 `events`도 없다
- 기존 로그인은 cookie가 쓰이고 mismatch로 signOut되므로 같은 상태에 도달하기 어렵다

### 미확정 사항

- ~~cookie가 없는 상태에서도 404가 되는가~~ → 2026-09-18에 해소. E2E 전용 모집의 `job_route_urls.url`에 쿼리는 포함되어 있지 않고(plan §데이터) cookie가 쓰이는 경로가 없으므로 코드상 404가 확정된다. 실측은 plan의 E2E(A3 / D3)에서 수행한다
- 증상 2에서 어느 기존 셋업 화면의 출구에서 `/controller/next`로 넘어갔는가. 확인 방법: E2E로 재현해 이동을 기록한다
- 운영(`live_*`)에 `/v` `/i` `/ov` `/ovsi`가 포함되어 있는가. `main` 시점에는 페이지에 `access_code` 임시 게이트가 걸려 있어 일반 지원자는 도달할 수 없다. 포함되어 있지 않으면 운영 영향은 없다

## 원인

근본 원인은 독립된 2가지.

1. **cookie와 session의 전제 불일치**. `/interview-setup/*`의 layout은 "입장은 반드시 쿼리 포함 URL을 거치며 cookie가 쓰인다"는 전제로 cookie와 session의 완전 일치를 요구한다. 초대 코드 입장은 그 전제를 충족하지 않아(cookie를 쓰지 않음) cookie가 없거나 다른 모집인 상태가 되어 404가 된다
2. **Route Plan 정리 누락**. `/controller/entry`는 routeUrls가 없는 모집에 들어가도 `reset()`을 호출하지 않는다. 기존 경로에서는 쿼리가 있어 mismatch → signOut에서 멈췄지만, `/v` 경유는 쿼리가 없어 검사 자체를 거치지 않으므로 오래된 plan이 살아남아 기존 셋업 화면의 출구에서 발동한다

기각한 가설:

- JOB_LEGACY에 routeUrls가 남아 있다 → 기각. 아젠다 v2를 한 번도 사용하지 않은 모집이며 책임자가 확인 완료
- JOB_LEGACY의 `interview_setup_url`이 recruitment-flow를 가리키고 있다 → 기각. SQL로 비어 있음을 확인
- 인증 방식에 따라 sessionStorage가 지워지거나 지워지지 않는 차이가 있다 → 기각. 인증 계열 코드는 sessionStorage를 건드리지 않는다(§확정 사실). 차이는 "URL에 쿼리가 실리는가"뿐
- provider 이름의 차이 때문에 cookie를 덮어쓸 수 없다 → 기각이 아니라 재정의. 초대 provider는 cookie 읽기/쓰기 블록 자체를 거치지 않는다(`auth-options.server.ts:676`)

## 수정 필요 여부

**필요.**

영향 범위:

- 환경: development에서 확인. 운영 도달 여부는 §미확정 사항
- 대상: 초대 코드 입장(`/v` `/i`)을 사용하는 모든 모집. 특히 routeUrls에 `/interview-setup/*` 스텝을 포함하는 모집(증상 1)과, 같은 브라우저에서 여러 모집에 접속하는 지원자·QA 담당(증상 1·2 모두)
- 건수: 초대 입장은 미출시이므로 실제 지원자 영향은 0건

결정해야 할 논점 후보(discussion으로):

- 원인 특정 진행 방식. 개별로 고칠지, 인증 입구를 망라하는 E2E로 상태 불일치를 찾아낸 뒤 고칠지
- cookie 불일치 수정 방법. 입장 시 cookie를 쓴다 / layout 판정을 session 기준으로 한다 / `/v` 이동에 쿼리를 붙인다
- routeUrls가 없는 모집에 들어갔을 때 `reset()`을 호출할지
- 초대 입장 중에 기존 방식의 다른 모집에 직접 접속했을 때의 올바른 동작(사양 미정의)
