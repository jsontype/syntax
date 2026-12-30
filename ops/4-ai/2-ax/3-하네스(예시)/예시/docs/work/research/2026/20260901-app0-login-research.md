# app0(APP0_Frontend) 지원자 로그인 방식 조사

작성일: 2026-09-01
최종 갱신: 2026-09-01
상태: 완료

## 개요

- 목적: app1의 입장 방식을 **app0의 큰 틀에 맞춘다**는 방침이 나왔으므로, 그 "맞출 대상"인 APP0_Frontend의 지원자 로그인 구현을 조사한다
- 대상: `../APP0_Frontend`(yarn workspaces 모노레포, React + react-router v5 + Redux, 백엔드는 Rails)
- 주 대상 패키지: `packages/candidate`(지원자용). 공유 컴포넌트는 `packages/core`, API 클라이언트는 `packages/api`
- 관련: [20260901-login-methods-research.md](docs/work/research/2026/20260901-login-methods-research.md) / [20260901-login-methods-consolidation-plan.md](docs/work/plan/2026/20260901-login-methods-consolidation-plan.md)

## 1. 결론(큰 틀)

app0의 지원자 로그인은 **"URL에 심은 코드" + "메일 주소"라는 2개 요소**로 구성되어 있다.
경로별로 인증 방식을 따로 만드는 것이 아니라, **입장 화면은 1종류(+ 몇 개의 플래그)로 모든 패턴을 흡수**하고 있다.

1. **URL의 코드가 실질적인 비밀번호**. `POST /candidate_session`의 `password`에 **초대 코드 그 자체**를 넣어 보내고 있다
   (`pages/Entry/StartPage.tsx:93` / `pages/Entry/LoginPage.tsx:120`)
2. **메일 주소는 본인성의 제2 요소**. 지원자가 실재하는 자신의 메일을 입력하고, 백엔드가 초대 코드와의 일치를 검증한다
3. **`skip_email_login=true`이면 메일 칸이 통째로 사라진다** = app1에서 말하는 로그인리스. **별도 라우트가 아니라 같은 화면의 쿼리 플래그**
4. **공개 응모는 "인증 메일"로 초대 코드를 배포한다**. `/ov/:entryCode`에서 등록 → 인증 메일 → 메일 안의 링크(초대 코드 포함)로 1에 합류
5. **세션은 Rails 쪽에서 연다**. 프런트는 Cookie를 읽기만 하고 쓰지 않는다
6. **프런트 쪽의 라우트 가드는 존재하지 않는다**. 미인증 상태로 `/interview/*`에 들어갈 수 있고, API의 401로 알아차리는 구조

## 2. URL 설계(`packages/candidate/src/scripts/constants/Router.ts:5-21`)

| 경로                              | 상수명        | 화면                              | 역할                                                            |
| --------------------------------- | ------------- | --------------------------------- | --------------------------------------------------------------- |
| `/v/:invitationCode`              | `login`       | `Entry/StartPage`                 | **주 입구**. 지원자 대시보드 → 로그인 모달에서 메일 입력 |
| `/i/:invitationCode`              | `preLogin`    | `Entry/LoginPage`                 | 메일 **미등록** 지원자. 메일 + 확인 메일을 등록하고 입장      |
| `/rl/:invitationCode`             | `reportLogin` | `Entry/LoginPage`                 | 리포트 열람용 로그인(이동 대상이 report가 될 뿐)            |
| `/ov/:entryCode`                  | `signup`      | `Entry/SignupPage`                | **공개 응모**. 성명·메일·전화 → 인증 메일 전송               |
| `/ovsi/:entryCode`                | `signin`      | `Entry/SigninPage`                | 재로그인. 메일만 → 인증 메일 재전송                         |
| `/ol/:entryCode`                  | `liveSignup`  | `SignupPage`(`isLiveInterview`) | 라이브 면접의 공개 응모                                            |
| `/live_interview/:invitationCode` | `live`        | `LiveInterviewPage`               | 라이브 면접                                                      |
| `/ml/:myLiveCode`                 | `myLive`      | `LiveInterviewPage`               | 마이 라이브                                                      |

라우트 정의는 `bootstraps/BootLoader.tsx:32-36`. **`Route`에 인증 가드는 전혀 걸려 있지 않다**(`Switch`로 나열할 뿐).

코드의 종류는 2가지뿐.

- **`invitationCode`(초대 코드)** … 지원자 1명 × 1모집에 대해 발행되는 고유 코드. **이것이 비밀 정보**
- **`entryCode`(엔트리 코드)** … 모집별 공개 응모 URL의 코드. **비밀이 아니다**(누구나 열 수 있는 입구)

## 3. 인증 흐름

### 3.1 초대형(`/v/:invitationCode`)

```
① GET /candidate_session/{invitationCode}?skip_email_login=
   · 모집 정보·지원자의 진척(답변 완료 수·interview_status)을 취득
   · job.opening === false이면 /closed로
        ▼
② EntryLoginLayout(지원자 대시보드)을 표시
   · 문항 수 / 답변 완료 수 / 기한 / 재촬영 가능 여부 / 기업의 개인정보 처리방침
   · "로그인" → LoginModal(core/components/layout/EntryLoginLayout/LoginModal.tsx)
        ▼
③ POST /candidate_session
   { email, password: invitationCode, language, skip_email_login }
        ▼
④ Rails가 세션을 열고, Set-Cookie로 _app0_authentication_token을 발행
        ▼
⑤ /interview/start로
```

`skip_email_login=true`일 때는 ②의 모달에서 메일 입력 칸이 사라지고, 동의 체크만으로 ③으로 진행한다
(`StartPage.tsx:36-38`, `EntryLoginLayout/index.tsx:27,103`).

### 3.2 메일 미등록형(`/i/:invitationCode`)

`LoginPage.tsx:53-57`에서 `job_candidate.email_registration`을 보고 `mustRegisterEmail`을 세우며,
메일 + 메일 확인의 2개 칸을 내고 `POST /candidate_invitation_session`을 호출한다.
이후는 3.1과 같다(`hooks/useLoginSessionCreate.ts`가 2개의 API를 나눠 호출할 뿐이며 후속은 공통).

### 3.3 공개 응모형(`/ov/:entryCode` → `/ovsi/:entryCode`)

```
① GET /entry_pages/{entryCode}   … 모집 정보. opening === false이면 /closed
        ▼
② 성명·메일·전화·개인정보 동의를 입력 → 확인 화면
        ▼
③ POST /api/v1/entry_pages
   { name, email, phone_number, company_id, language, entry_code,
     ats_candidate_id, is_live_interview, enable_reapply_on_company }
        ▼
④ 인증 메일 전송(모달에서 "◯◯ 앞으로 인증 메일을 전송했습니다")
        ▼
⑤ 지원자가 메일 안의 링크를 연다 → 초대 코드가 붙은 URL → 3.1에 합류
```

- 전화번호 칸은 모집 설정(`enableCandidateAdditionalInfo`)에 따라 표시 여부가 갈림
- 재로그인 `/ovsi/:entryCode`는 **같은 `POST /entry_pages`를 name/phone을 비운 채 호출할 뿐**(`SigninPage/index.tsx:68-77`).
  즉 "신규 등록"과 "재로그인"이 동일한 API이며, **인증 메일의 재전송 = 로그인**이라는 설계
- "등록하기"를 연타하면 동일 메일의 지원자가 이중 등록되는 결함이 있어, 1초 지연으로 버티고 있다(`SignupPage/index.tsx:83-85`의 주석)

### 3.4 `skip_email_login`

메일 주소 입력을 생략하고 초대 코드만으로 입장시키는 플래그.

**정의되어 있는 곳**

| 위치                                                                                     | 내용                                                |
| ---------------------------------------------------------------------------------------- | --------------------------------------------------- |
| `apidoc/src/system-integration/src/schemas/oauths/job_candidates/create/Request.yaml:36` | 외부 시스템이 지원자를 등록할 때의 요청 항목    |
| `apidoc/src/candidate/src/schemas/candidate_session/JobCandidate.yaml`                   | `GET /candidate_session`의 응답. **required** |
| `apidoc/src/candidate/src/paths/candidate_session/Show.yaml`                             | show의 쿼리 파라미터                             |
| `apidoc/src/candidate/src/schemas/candidate_session/Session.yaml`                        | `POST /candidate_session`의 body                   |

입도는 `job_candidate` = **지원자 1명 × 1모집**(초대 코드와 동일한 입도).

**프런트의 참조 지점(전체 6곳. 모두 메일 입력 관련)**

- `LoginModal.tsx:75` 메일 입력 블록을 그리지 않음 / `:73` 버튼 활성 조건에서 `email === ''`을 제외
- `LoginPage.tsx:148` 메일 입력 칸을 그리지 않음 / `:144` 제목도 없앰 / `:116` 검증 대상을 동의 체크만으로 함
- `StartPage.tsx:95` `POST /candidate_session`에 `email: ''`과 함께 전송

`/schedule/:scheduleId`는 항상 `true` 고정으로 세션을 취득한다(`SchedulePage.tsx:69`).

**확인하지 못한 것(백엔드가 이 리포지터리에 없기 때문)**

- 프런트는 URL 쿼리에서만 읽고 있으며, 응답의 `job_candidate.skip_email_login`
  (required라 반드시 반환됨)을 **한 번도 참조하지 않는다**(grep 0건)
- `email: ''`로 인증이 통과하는 이상, 서버는 플래그가 유효할 때 메일 주소 대조를 하지 않을 것
- 서버가 요청의 `skip_email_login`을 그대로 믿는지, `job_candidate`의 값과 대조해
  거부하는지가 불명. 믿고 있는 경우, 초대 코드를 아는 사람이 `?skip_email_login=true`를 붙이기만 해도
  본인성의 제2 요소를 뺄 수 있다
- 검증 방법: 플래그가 false인 지원자의 초대 URL에 `?skip_email_login=true`를 붙여,
  메일 미입력으로 입장할 수 있는지를 dev에서 시험한다

## 4. 세션의 실체

| 항목           | 내용                                                                                                                                             |
| -------------- | ------------------------------------------------------------------------------------------------------------------------------------------------ |
| 세션 본체 | Rails의 세션 Cookie(`credentials: 'include'`로 전송)                                                                                     |
| 토큰       | `_app0_authentication_token` Cookie(`core/constants/Cookies.ts:2`)                                                                         |
| 보내는 방식         | `useApiWrapper`가 JS로 Cookie를 읽어 `Authorization: Bearer <token>`을 부여하고, 동시에 `withCredentials: true`(`hooks/useApiWrapper.tsx:16-21`) |
| 발행자         | **백엔드**. 프런트에 `setCookie(Cookies.AuthToken, ...)`는 존재하지 않음(read only)                                                       |
| httpOnly       | **비 httpOnly**(JS에서 읽고 있다 = XSS로 토큰을 빼낼 수 있다)                                                                                    |
| 라이브 면접     | 별도로 `sessionStorage`에 토큰과 초대 코드를 대피(`core/utils/LiveInterviewSession.ts`)                                                       |
| bot용         | `/share/c/public/*`일 때만 `_app0_bot_auth_token`으로 전환(`core/utils/Cookie.ts:24-28`)                                             |

**미인증 시의 처리**: 라우트 가드가 없으므로 화면 자체는 열린다. API가 401을 반환하면 `useHandleError`가
"인증에 실패했습니다. 다시 로그인해 주세요."라는 스낵바를 띄울 뿐, **로그인 화면으로 이동하지는 않는다**
(`hooks/useHandleError.tsx:106-108, 131-135`).

## 5. ATS 연동(간이 연동)

- 파라미터명은 **`ats_candidate_id`**. `/ov/:entryCode?ats_candidate_id=xxx`로 받아, signup ⇄ signin을 오갈 때에도 쿼리에 유지하고,
  `POST /entry_pages`의 body에 싣는다(`SignupPage/index.tsx:28,74,95` / `SignupPage/InputForm/index.tsx:100` / `SigninPage/InputForm.tsx:24,41`)
- 조회 매칭 API `GET /entry_pages/{entryCode}/job_candidates/{atsCandidateId}`가 API 클라이언트에 정의되어 있음
  (`packages/api/dist/candidate-client.ts:333`). 다만 candidate 패키지에서의 호출은 보이지 않음
- **app1의 `client_entry_id` / `compound_id`와 어휘가 다르다**. app1 PR #5158은 "`ats_candidate_id`는 전체 리포지터리에 0건"을 근거로
  `client_entry_id`를 선택했지만, **app0 쪽에는 존재한다**(조사 범위가 app1 계열 리포지터리뿐이었던 것으로 보인다)

## 6. 기업 쪽(참고·범위 밖)

`packages/legacy`에 Auth0(`hooks/useAuth0.ts`) + Rails 세션 + authenticity token(`api/authenticityToken.js`).
지원자 쪽과는 완전히 별개 계통.

## 7. app1 현황과의 차분

| 관점           | app0                                                  | app1 현황                                                          |
| -------------- | --------------------------------------------------------- | ------------------------------------------------------------------- |
| 입장의 기본 키   | **초대 코드**(지원자 1명별로 고유)                   | `company_code` + `job_code`(모집 단위) + ATS 후보자 ID             |
| 본인성 요소   | 초대 코드(비밀) × 메일 주소                        | ATS 후보자 ID **만**(loginless)                                 |
| 메일 주소 | **지원자 본인의 실재 메일**                                | 더미 `<id>@<종류>.loginless.com`                                  |
| 로그인 생략   | 같은 화면의 `skip_email_login=true` 플래그                 | **별개 계통의 7개 경로**(ats1/ats2/ats4/ats3/ats6/service2/simple) |
| 공개 응모       | `/ov/:entryCode` + 인증 메일                             | 상응하는 동선 없음                                                    |
| 입장 화면       | 1종류(지원자 대시보드 + 모달)                  | `/loginless`(동의 버튼만) / `/sign-in` / 각 ATS 개별            |
| 세션     | Rails 세션 + Bearer 토큰 Cookie(비 httpOnly) | NextAuth JWT 세션                                             |
| 라우트 가드   | **없음**(401을 스낵바로 표시)                        | middleware `authGuard`로 리다이렉트                               |
| ATS 파라미터 | `ats_candidate_id`                                        | `client_entry_id` / `compound_id`                                   |
| 임시 세션 | 없음                                                      | `temporary_ats_sessions` + `temp_session_id_*` Cookie              |

## 8. "맞출" 때의 논점(plan 쪽으로 인계)

1. **초대 코드(지원자 단위의 유일 URL 키)를 app1에 도입할 것인가**. 현재 app1은 "모집 + ATS 후보자 ID"이며, 지원자 단위의 URL 키를 갖지 않는다.
   이것을 넣으면 7개 경로의 입구 차이가 "누가 초대 코드를 발행하는가"만으로 줄어든다
2. **메일 주소를 본인성의 제2 요소로 쓸 것인가**. 더미 메일 방식을 그만두면 `users.email` 전역 유일 문제가 다른 형태가 된다
3. **`skip_email_login`에 해당하는 플래그 1개로 loginless를 표현할 것인가**(= 7개 경로를 1개 화면으로 접기)
4. **공개 응모(`/ov/:entryCode`) + 인증 메일의 동선을 가질 것인가**. PR #4109가 이식하고 있는 것이 바로 이것
5. **ATS 파라미터의 어휘**. `ats_candidate_id`에 맞출지 `client_entry_id`를 유지할지
6. **맞추지 않기로 정해야 할 것**: 비 httpOnly의 Bearer 토큰 Cookie, 라우트 가드 부재, 401에서 이동하지 않는 동작은
   app1의 현황(httpOnly Cookie + middleware 가드) 쪽이 더 견고하다. **"큰 틀을 맞춘다"와 "구현을 흉내 낸다"를 나누어 다룬다**

## 9. 참조 파일

모두 `../APP0_Frontend/` 기점.

- `packages/candidate/src/scripts/constants/Router.ts:5-21`
- `packages/candidate/src/scripts/bootstraps/BootLoader.tsx:32-36`
- `packages/candidate/src/scripts/pages/Entry/StartPage.tsx:53,88-96`
- `packages/candidate/src/scripts/pages/Entry/LoginPage.tsx:38,53-57,116-124`
- `packages/candidate/src/scripts/pages/Entry/SignupPage/index.tsx:28,68-77,83-120`
- `packages/candidate/src/scripts/pages/Entry/SigninPage/index.tsx:68-77`
- `packages/candidate/src/scripts/hooks/useLoginSession.ts`
- `packages/candidate/src/scripts/hooks/useLoginSessionCreate.ts`
- `packages/candidate/src/scripts/hooks/useApiWrapper.tsx:16-21`
- `packages/candidate/src/scripts/hooks/useHandleError.tsx:106-108,131-135`
- `packages/core/src/scripts/constants/Cookies.ts:2-9`
- `packages/core/src/scripts/utils/Cookie.ts:24-28`
- `packages/core/src/scripts/components/layout/EntryLoginLayout/index.tsx:27,97-103`
- `packages/api/dist/candidate-client.ts:160-340`
