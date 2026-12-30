# 초대 코드 입장(/v/:invitationCode)의 인증 플로우 설계

작성일: 2026-09-03
최종 갱신: 2026-09-07
상태: 계획 중

## 개요

지원자가 인증 메일(또는 기업·ATS의 배포)로 받은 `/v/{invitationCode}`를 연 뒤,
본인 확인을 거쳐 면접 화면으로 진행하기까지의 흐름을 정한다. UI는 PR #5342에서 목업으로 main에 들어가 있으며,
이 문서는 그 목업을 실데이터·실인증으로 바꾸기 위한 설계다.

- 설계의 전제: `docs/design/applicant-entry-authentication.md`(#5327), `docs/work/discussion/2026/20260901-login-methods-discussion-points.md`(#5332)
- 인증은 NextAuth에 `login` provider를 추가해 수행한다. 입장 API는 이 provider의 엔드포인트이며, 거기서 cookie `next-auth.session-token`을 발행하고 끝난다
- 범위 외: 인증 메일 송신(`/ov` `/ovsi` 쪽, 통합 계획의 Phase 3), `/i/`(B-2), `/rl/`

## 용어

| 용어 | 의미 |
|---|---|
| 초대 코드 | 지원자 1명 × 모집 1건을 유일하게 가리키는 비밀 URL 키. URL 자체가 열쇠 |
| B-1 표준 입장 | 초대 코드 × 지원자 본인의 메일 주소 대조(2요소) |
| B-3 메일 생략 입장 | 초대 코드만. 발행처가 본인을 이미 특정한 경우에 `jobs.skip_email_login`으로 활성화 |
| 세션 | NextAuth의 JWT를 넣은 cookie `next-auth.session-token`(HTTPS에서는 `__Secure-next-auth.session-token`). DB 테이블이 아니다. `user_entry_movie_sessions`는 녹화 전형의 진행 상황 테이블로 별개 |
| 일반 입장 | cookie `next-auth.session-token`이 없는 상태에서 `/v/`를 연다. 처음이거나 cookie가 만료된 뒤 |
| 재입장 | cookie `next-auth.session-token`이 유효한 상태에서 `/v/`를 다시 연다 |

## 플로우

### 1. 일반 입장(B-1, cookie `next-auth.session-token` 없음)

```mermaid
flowchart TD
    A["/v/{invitationCode}를 연다"] --> B["job_applicants.invitation_code로 지원자를 해석"]
    B -- 없음 --> B404["404"]
    B --> C["companies.enable_invitation_entry를 확인"]
    C -- false --> C404["404"]
    C --> D["대시보드 표시(모집 정보만)"]
    D --> E["「답변 시작」→ 로그인 모달"]
    E --> G["메일 주소를 입력"]
    G --> LB["「위 내용에 동의하고 로그인」을 누른다"]
    LB --> CJ{"올바른 토큰이 cookie에 있는가"}
    CJ -- 없다 --> P["POST /api/auth/callback/login<br/>{ invitationCode, email }"]
    subgraph S["API 서버 쪽 처리"]
        R["job_applicants.invitation_code로 다시 해석"] --> I["users.email과 대조"]
        I -- 불일치 --> I401["401"]
        I -- 일치 --> L["cookie next-auth.session-token을 발행<br/>session.user.id = users.id"]
    end
    P --> R
    L --> M["녹화 전형으로"]
```

### 2. 재입장(cookie `next-auth.session-token` 있음)

```mermaid
flowchart TD
    A["/v/{invitationCode}를 연다"] --> B["job_applicants.invitation_code로 지원자를 해석"]
    B -- 없음 --> B404["404"]
    B --> C["companies.enable_invitation_entry를 확인"]
    C -- false --> C404["404"]
    C --> D["대시보드 표시(모집 정보만)"]
    D --> E["「답변 시작」→ 로그인 모달"]
    E --> LB["「위 내용에 동의하고 로그인」을 누른다"]
    LB --> CJ{"올바른 토큰이 cookie에 있는가"}
    CJ -- 있다 --> M["대조 없이 녹화 전형으로"]
```

「올바른 토큰」 = cookie `next-auth.session-token`을 `getServerSession`으로 복호화할 수 있고, `token.provider === 'login'`이며 `token.job_applicant_id`가 초대 코드의 `job_applicants.id`와 일치하는 것(결정 사항 e).
일치하지 않거나(다른 지원자나 다른 모집의 URL을 같은 단말에서 연 경우 등), 다른 provider의 cookie이거나, cookie가 없으면 플로우 1 / 3과 마찬가지로 API를 호출한다.
`login`의 cookie는 로그인부터 24시간에 만료된다(「보안」 참조). NextAuth 전체의 기본값 30일은 바꾸지 않는다.
모달은 render 시에도 같은 판정을 해서, 재입장이면 B-1이라도 메일 입력란을 표시하지 않는다(이 다이어그램이 메일 입력을 끼우지 않는 것은 그 때문). 버튼을 누를 때의 확인(결정 사항 e)이 서버 쪽 최종 판정이며, 클라이언트의 분기 표시는 신용하지 않는다.

### 3. 메일 생략 입장(B-3, cookie `next-auth.session-token` 없음)

```mermaid
flowchart TD
    A["/v/{invitationCode}를 연다"] --> B["job_applicants.invitation_code로 지원자를 해석"]
    B -- 없음 --> B404["404"]
    B --> C["companies.enable_invitation_entry를 확인"]
    C -- false --> C404["404"]
    C --> D["대시보드 표시(모집 정보만)"]
    D --> E["「답변 시작」→ 로그인 모달"]
    E --> LB["「위 내용에 동의하고 로그인」을 누른다"]
    LB --> CJ{"올바른 토큰이 cookie에 있는가"}
    CJ -- 있다 --> M2["대조 없이 녹화 전형으로"]
    CJ -- 없다 --> P["POST /api/auth/callback/login<br/>{ invitationCode }"]
    subgraph S["API 서버 쪽 처리"]
        R["job_applicants.invitation_code로 다시 해석"] --> L["cookie next-auth.session-token을 발행<br/>session.user.id = users.id"]
    end
    P --> R
    L --> M["녹화 전형으로"]
```

## 사용하는 테이블과 컬럼

| 테이블 | 컬럼 | 역할 |
|---|---|---|
| `job_applicants` | `invitation_code` | **초대 코드의 정본**. 부분 unique(`WHERE invitation_code IS NOT NULL AND deleted = FALSE`) |
| `job_applicants` | `user_id` / `job_id` / `deleted` | 지원자 → User / Job 해석 |
| `users` | `id` / `email` / `name_kanji` | B-1 메일 대조의 상대. `email`은 NOT NULL + UNIQUE. 대소문자는 통일되어 있지 않으므로(소문자화해 저장하는 것은 ats1 경로뿐) 대조는 양쪽을 정규화한다 |
| `jobs` | `id` / `code` / `company_id` / `skip_email_login` / `deleted` / `is_active` / `interview_limit` | B-1 / B-3 전환, 모집의 해석과 유효성, token에 싣는 횟수 상한 |
| `companies` | `id` / `code` / `enable_invitation_entry` / `deleted` / `is_active` / `company_package` / `feature_plan` | 기업 단위로 초대 입장을 열지(D-10), 기업의 유효성, token에 싣는 플랜 |
| `users` | `deleted` | 삭제된 사용자 제외 |
| `usage_periods` | `job_id` / `start_date` / `end_date` / `deleted` | 모집 기간. 행이 있으면 `start_date <= now <= end_date`를 요구 |
| `consent_records` | `job_applicant_id` / `company_id` / `company_code` / `version` | 동의 버튼을 누른 기록(결정 사항 r) |
| `job_entry_movie_configs` | 표시용 컬럼 일체 | 입장 전 화면의 모집명·로고·질문 수(기존 `getEntryMovieDashboard(jobId)`가 읽는다) |

`skip_email_login` / `enable_invitation_entry` / `job_applicants.invitation_code`는 #5338에서 추가 완료(`prisma/migrations/20260902000000_add_invitation_code_and_entry_code`).

`user_entry_movie_sessions.invitation_code`는 **읽지 않는다**. web의 `ensureEntryMovieSession`이 현재 여기에
채번하고 있으므로 쓰기 대상 변경이 필요하다(「결정 사항」 a 참조).
채번 구현은 스텝 3에서 한다. 그때까지의 dev 검증은 `job_applicants.invitation_code`에 수동 SQL로 값을 넣어 수행한다.

```mermaid
erDiagram
    Company ||--o{ Job : has
    Job ||--o{ JobApplicant : has
    Job ||--o| UsagePeriod : has
    User ||--o{ JobApplicant : has
    JobApplicant ||--o{ ConsentRecord : has

    Company {
        string id PK
        string code
        boolean enable_invitation_entry
        boolean is_active
        boolean deleted
    }
    Job {
        string id PK
        string code
        string company_id FK
        boolean skip_email_login
        boolean is_active
        boolean deleted
    }
    User {
        string id PK
        string email
        string name_kanji
        boolean deleted
    }
    UsagePeriod {
        bigint id PK
        string job_id FK
        string job_code
        datetime start_date
        datetime end_date
        datetime created_at
        datetime updated_at
        boolean deleted
        datetime deleted_at
    }
    ConsentRecord {
        int id PK
        bigint job_applicant_id FK
        string company_id FK
        string company_code
        string version
        datetime agreed_at
        datetime created_at
        datetime updated_at
        boolean deleted
        datetime deleted_at
    }
    JobApplicant {
        bigint id PK
        string user_id FK
        string job_id FK
        string applicant_id
        string client_entry_id
        string invitation_code
        boolean is_loginless
        datetime created_at
        datetime updated_at
        boolean deleted
        datetime deleted_at
    }
```

## 각 단계의 상세

### `/v/:invitationCode`를 연다(Server Component)

1. 초대 코드 해석 함수(스텝 1에서 `src/libs/`에 추가)로 `job_applicants` → `users` / `jobs` / `companies` / `usage_periods`를 조회한다. 다음 중 하나라도 성립하지 않으면 `notFound()`(결정 사항 q. 코드의 상태를 외부에서 판별할 수 없게 하기 위해 이유를 구분하지 않는다)
   - `job_applicants.invitation_code = :invitationCode AND deleted = false`
   - `users.deleted = false`
   - `jobs.deleted = false AND is_active = true`
   - `companies.deleted = false AND is_active = true AND enable_invitation_entry = true`
2. `usage_periods`에 행이 있고 `now`가 `start_date`~`end_date` 밖이면 「기한 만료」 상태. 화면에 무엇을 표시할지는 라이프사이클 논의에서 결정한다(미결)
3. 화면 표시에 필요한 정보만 표시한다. 모집명·기업명·로고·질문 수(기존 `getEntryMovieDashboard(jobId)`)와 모집 전체의 기한(`usage_periods.end_date`). 답변 상황은 표시하지 않는다
4. `jobs.skip_email_login`을 화면에 전달해 로그인 모달의 표시를 전환한다

URL을 알면 누구나 열 수 있는 페이지이므로, cookie로 본인임을 확인할 수 있기 전까지는 `users.name_kanji` / `users.email` / 답변 상황을 표시하지 않는다. 이것들은 입장 후의 화면에서 표시한다.
기한은 「모집 전체의 기한(`usage_periods`)이면 대조 전에 표시한다. 지원자 개인의 마감을 갖게 되면, 그것은 대조 후에 표시한다」(결정 사항 j). 현재의 DB는 모집 단위뿐이다.

### 로그인 모달

| `jobs.skip_email_login` | 표시 |
|---|---|
| `false`(B-1) | 메일 주소 입력란 + 약관 링크 + 동의 버튼 |
| `true`(B-3) | 약관 링크 + 동의 버튼만 |

어느 쪽을 표시할지는 서버가 `jobs.skip_email_login`으로 결정한다. 쿼리 파라미터 등 클라이언트가 전달한 값으로는 전환하지 않는다
(#5327 §2.2 「B-3의 판정은 서버가 이 설정값만으로 수행한다」).

「위 내용에 동의하고 로그인」을 누른 시점에 먼저 cookie `next-auth.session-token`을 확인한다. 복호화할 수 있고 `token.provider === 'login'`이며 `token.job_applicant_id`가 초대 코드의 `job_applicants.id`와 일치하면 재입장(플로우 2)으로 보고 API를 호출하지 않고 녹화 전형으로 진행한다. 그렇지 않으면(cookie 없음, 다른 지원자·다른 모집의 cookie, Cognito / loginless의 cookie) 입장 API를 호출한다.

### 입장 API(NextAuth `login` provider)

`POST /api/auth/callback/login`. NextAuth(`src/app/api/auth/[...nextauth]/route.ts`)에 Credentials provider `login`을 추가하고,
그 엔드포인트를 입장 API로 한다. 기존의 `loginless` provider(`src/libs/auth-options.server.ts:235-279`)와 같은 위치에 나란히 둔다.

요청: `{ invitationCode: string, email?: string }`
(클라이언트는 `next-auth/react`의 `signIn('login', { invitationCode, email, redirect: false })`로 POST한다. 함수명은 NextAuth의 것이며, 화면의 signin(`/ovsi/`)과는 무관하다)

provider의 `authorize()`:

1. `/v/` 페이지와 같은 해석 함수로 초대 코드에서 `job_applicants` → `users` / `jobs` / `companies` / `usage_periods`를 **다시 해석**한다(클라이언트가 전달한 값을 신용하지 않는다)
2. 해석 함수의 조건(`deleted` / `is_active` / `enable_invitation_entry` / 모집 기간) 중 하나라도 불성립이면 실패(결정 사항 q)
3. **B-1**(`jobs.skip_email_login = false`): 먼저 잠금을 확인한다(초대 코드 단위·IP 단위, Redis. 「보안」 참조). 잠금 중이면 실패. 다음으로 `email`과 `users.email`을 **양쪽 모두** trim + 소문자화해 비교. 불일치면 실패 횟수를 가산하고 실패
4. **B-3**(`jobs.skip_email_login = true`): `email`을 보지 않는다
5. 동의 기록: `consent_records`에 1행을 create한다(`job_applicant_id`, 해석한 모집의 `company_id` / `company_code`, `version`은 코드상의 상수. 모달이 표시하는 약관은 전 기업 공통이며 기업별 커스텀 동의 문구와는 연동하지 않는다. 약관 개정 시 상수를 올린다). 같은 지원자·같은 `version`의 행이 있으면 만들지 않는다. 기존 `insertConsentRecordOf`는 기업 커스텀 동의의 cookie `consent_{companyCode}`가 전제인데, 이 모달은 그 cookie를 쓰지 않으므로 사용하지 않는다(결정 사항 r)
6. `{ id: users.id, email: users.email, name, company_code, company_id, job_id, job_code, job_interview_limit, company_package, company_feature_plan, job_applicant_id, invitation_code, provider: 'login' }`를 반환 → NextAuth가 JWT를 만들고 cookie `next-auth.session-token`을 발행. `email`은 **입력값이 아니라 `users.email`**(`session` 콜백이 `token.email`로 `users`를 역조회하기 때문. 결정 사항 m)

JWT 콜백(`auth-options.server.ts:320-512`)의 로그인 시 분기(`user != null`)에 `account.provider === 'login'`을 추가하고, `loginless`와 마찬가지로 DB 생성을 하지 않고 token에 `company_code` / `company_id` / `job_id` / `job_code` / `job_interview_limit` / `company_package` / `company_feature_plan` / `job_applicant_id` / `invitation_code` / `login_expires_at`(로그인 시각 + 24시간) / `provider`를 싣는다.
이것들은 `user`의 값으로 **반드시 덮어쓰며**, `user.x ?? token.x` 형태로 하지 않는다. 같은 콜백 첫머리(`:324-350`)가 cookie `company_code` / `job_code`에서 다른 모집의 `job_interview_limit` / `company_package` 등을 token에 쌓으므로, `??`로 하면 URL에 `?company_code=&job_code=`를 붙인 지원자가 다른 모집의 값으로 입장할 수 있다(결정 사항 p).
이후 요청에서 token을 확인하는 처리는 「보안」을 참조.

| 상황 | 결과 |
|---|---|
| 초대 코드 불명·삭제됨 | 실패(NextAuth는 401 `CredentialsSignin`을 반환) |
| 기업·모집·사용자가 무효(`deleted` / `is_active` / `enable_invitation_entry` / 모집 기간 외) | 실패 |
| B-1에서 메일 불일치 | 실패 |
| B-1에서 `email` 미지정 | 실패 |
| B-1에서 잠금 중 | 실패(다른 경우와 같은 응답. 잠금 여부를 알아차리지 못하게 한다) |

### `__csrf` cookie의 발행

`__csrf`는 `csrfGuard`(`src/middleware/csrf-guard.ts`)가 `/api/`에 대한 POST / PUT / PATCH / DELETE에서
cookie와 헤더의 일치를 요구하는 Double Submit Cookie다. 값은 난수이며 발행처는 따지지 않는다.
발행하는 것은 `src/middleware.ts`의 `ensureCsrfCookie`뿐이고, middleware는 matcher의 패스에서만 동작한다.
초대 코드 입장의 동선은 그 발행 지점을 한 번도 거치지 않는다.

| 동선 | `__csrf`가 발행되는가 |
|---|---|
| `/v/{invitationCode}` | 발행되지 않는다. matcher에 넣지 않는다(결정 사항 c) |
| `POST /api/auth/callback/login` | 발행되지 않는다. `/api/:path*`는 matcher에 있지만, `withAuth`가 `/api/auth`로 시작하는 패스에서는 안쪽 함수를 호출하지 않고 빠져나온다(`node_modules/next-auth/next/middleware.js:24`) |
| 이동 대상 화면 | matcher 안이면 발행된다. `/entry-movie`는 matcher에 없다 |

`/api/`에 대한 GET이 먼저 실행되면 그 응답에 cookie가 실려 결과적으로 성립한다.
다만 이동 대상이 처음 보내는 것이 POST면 403이 된다. `csrfGuard`의 403은 middleware가 200 이외를 early return하므로,
그 응답에서는 cookie를 발행하지 않고, 단순 재시도도 같은 결과가 된다.
service2가 같은 형태로 망가져 있다(PR #4553. `/service2/*`가 matcher 밖이라 마운트 직후의 POST가 403 → 에러 화면).
성패가 「첫 요청이 GET인가 POST인가」에 따라 달라지므로, 이동 대상의 구조에 의존시키지 않는다.

따라서 **입장 API 안에서, `__csrf`가 미발행일 때만 발행한다**.
`authorize()` / `jwt` 콜백은 NextAuth의 Route Handler 안에서 동작하므로 cookie를 쓸 수 있다
(같은 콜백은 이미 `callbackUrl` / `temp_session_id_*`를 `cookies()`에서 삭제하고 있다).
값·속성·`REACT_APP_ENV === 'local'`의 스킵은 `ensureCsrfCookie`에 맞춘다.
선례는 `src/app/(service2)/service2/route.ts:74-82`.
이로써 이동 대상이 matcher 안이든 밖이든 성립하며, 이동 대상 결정을 기다리지 않고 구현할 수 있다.

### cookie `next-auth.session-token`

`authorize()`가 users를 반환하면 NextAuth가 cookie를 발행한다. `login`의 cookie는 로그인부터 24시간의 절대 기한(token의 `login_expires_at`)이다.
NextAuth 전체의 기본값 30일(`auth-options.server.ts`에 덮어쓰기 설정 없음)은 바꾸지 않는다.
면접 중의 API 인가는 모두 이 cookie로 하므로 면접 소요 시간에는 영향이 없다.

기존의 모집 하위 API는 `getServerSession` + `params.userId === session.user.id`를 요구하므로
(예: `src/app/api/companies/[companyCode]/jobs/[jobCode]/job-entry-movie-config/user-entry-movie-sessions/[userId]/route.ts:30-41`),
이 cookie로 통과한다. 다만 cookie를 복호화할 수 있는 것만으로는 부족하며, 요청마다 확인을 넣는다(「보안」 참조).

### 면접 화면으로

| 종별 | 이동 대상 |
|---|---|
| 녹화 전형 | 녹화 전형 화면으로. 이동 대상 라우트는 미결(기존의 `/entry-movie`는 사용하지 않는다) |
| AI 면접 | 기존 loginless와 같은 `entryUrl`(`NEXT_PUBLIC_ENTRY_URL`, 기본값 `/interview-setup/enter-name`) |

현재 목업이 이동하고 있는 `/entry-movie/interview/start?inv=`는 존재하지 않는 라우트이므로 사용하지 않는다.

## 보안

입장 자체(초대 코드의 강도, B-3의 서버 쪽 판정)는 #5327대로다. 여기서는 **입장한 뒤의 cookie**를 어떻게 다룰지 정한다.

### 위협 모델

B-1은 URL(초대 코드)과 메일 주소의 2요소, B-3은 URL만을 열쇠로 한다. 어느 쪽이든 **제3자**(URL을 주운 사람, 어림짐작)로부터의 방어이며, 기업 내부자나 ATS·메일 기반 쪽의 유출에는 효과가 없다.
URL이 열쇠이므로 URL이 남는 곳(액세스 로그·Sentry·브라우저 이력·전달된 메일)이 공격면이 된다. 아래의 레이트 리밋·기한·로그 처리는 이 전제에서의 완화책이다.

### 전제: cookie는 복호화할 수 있으면 신용된다

cookie `next-auth.session-token`은 JWT 방식이며, `config.secret`으로 복호화할 수 있으면 DB를 보지 않고 내용을 신용한다(`node_modules/next-auth/core/routes/session.js:48`).
변조는 키로 막을 수 있지만, 발행 후의 변화(지원자 삭제·초대 코드 재발급·모집 종료)는 cookie에 반영되지 않는다.
또한 cookie는 `users.id` 단위이며, 기존 API는 「어느 경로·어느 모집에서 발행된 cookie인지」를 보지 않는다.
초대 코드, 특히 URL만으로 들어갈 수 있는 B-3에서는 URL 1개의 유출이 「그 사람의 계정 전체」에 미치게 된다.

### `login`의 token에 싣는 항목

| 항목 | 용도 |
|---|---|
| `company_code` / `job_code` / `job_id` | 기존 session과 같은 형태. API는 여기에서 「어느 모집인지」를 읽는다 |
| `job_applicant_id` | 지원자의 생존 확인에서 `job_applicants`를 조회하는 키 |
| `invitation_code` | 재발급 감지(DB 값과 일치하는가). 기한 만료 시 `/v/{invitationCode}`로 되돌릴 대상 |
| `login_expires_at` | 로그인부터 24시간의 절대 기한 |
| `provider: 'login'` | 아래 확인을 수행할 대상 판별 |

### 요청마다의 확인

`login`의 cookie를 가진 요청에는 매번 다음 확인을 넣는다.

| 확인 | 내용 | 배치 위치 |
|---|---|---|
| 지원자로서 살아 있다 | `job_applicants`를 `token.job_applicant_id`로 조회해, `deleted = false`이고 `invitation_code`가 token과 일치한다. `login_expires_at` 이내다 | `jwt` 콜백 |

「어느 모집인지」는 token의 `job_id` / `job_applicant_id`에서 읽는다. `/v/`에도 입장 후의 URL에도 `company_code` / `job_code`를 두지 않으며, 지원자가 URL·입력으로 모집을 지정할 곳을 만들지 않는다(결정 사항 k). token은 서명되어 있어 바꿔 쓸 수 없고, 위의 확인으로 「지금도 유효한가」를 매번 본다.

`jwt` 콜백은 `getServerSession(config)`를 호출할 때마다 호출된다(로그인 시와 달리 `user` / `account`는 없다).
여기에 `token.provider === 'login'` 분기를 추가하고, 확인에 실패하면 `token.error`를 설정한다.
다만 기존의 `session` 콜백(`:513-546`)은 `token.error`를 보지 않고 `session.user.id`를 넣으므로, **`session` 콜백에도 「`provider === 'login' && token.error`면 `session.user`를 만들지 않는다」를 추가한다**(결정 사항 o). 이로써 각 API의 기존 `if (!session?.user?.id) return 401`이 그대로 동작한다. **route 쪽 변경은 불필요.**

- `getServerSession`을 호출하는 API는 68개 중 36개. 호출하지 않는 32개에는 효과가 없으므로, 이 인증 메커니즘이 사용할 API가 확정된 시점에 대조한다
- 비용: `login`의 cookie를 가진 요청에 한해, `getServerSession` 1회마다 `job_applicants` 1건 조회가 늘어난다

### cookie의 기한

- `login`의 cookie는 **로그인부터 24시간의 절대 기한**. 리프레시(연장)는 하지 않는다
- NextAuth 전체의 30일은 바꾸지 않는다. `login`만 token의 `login_expires_at`을 `jwt` 콜백에서 본다(기존 `idTokenExpires`와 같은 구조)
- 만료되면 `/v/{invitationCode}`를 다시 연다. B-1은 메일 재입력, B-3은 버튼 1번. 모집 하위 화면에서 만료된 경우에는 token의 `invitation_code`를 사용해 `/v/{invitationCode}`로 되돌린다
- 24시간의 근거: 1일 이내의 중단은 통과시키고, 유출 시에는 다음 날 만료된다. 본질적인 방어는 위의 「요청마다의 확인」이며, 기한은 보험

구현상의 주의(결정 사항 o):

- `login` 분기는 `if (user != null)` 블록 직후, `idTokenExpires` 판정(`:503-505`)보다 **앞**에 둔다. `loginless`의 early return(`:507-509`)과 같은 위치에 두면, `loginless`를 따라 `idTokenExpires`에 1시간 후를 넣은 경우 `:503`이 먼저 return해 로그인 직후 1시간은 분기에 도달하지 않는다. `idTokenExpires`는 Cognito 토큰 갱신 필요 여부를 결정하는 다른 값이며, `login`의 세션 기한(`login_expires_at`, 24시간)과는 무관하다
- 그 `login` 분기 안에서 `login_expires_at`을 초과했으면 `token.error`(신설 값)를 설정하고, 초과하지 않았으면 `job_applicants`의 생존 확인을 한 뒤 `token`을 반환한다. `login`은 refreshToken을 갖지 않으므로 `refreshAccessToken`(`:511`)으로 내려보내지 않는다
- `jwt` 콜백이 설정한 `token.error`는 cookie에 다시 쓰이지 않으므로(App Router의 `getServerSession`은 cookie를 갱신하지 않는다) middleware에는 전달되지 않는다. matcher 안의 페이지에서 기한 만료를 `/v/{invitationCode}`로 되돌리려면, `authGuard`가 `token.provider === 'login'`이고 `login_expires_at` 초과인지를 직접 판정해 `/v/{token.invitation_code}`로 리다이렉트한다. 생존 확인은 DB가 필요하므로 middleware에서는 하지 않고 API의 401에 맡긴다
- API가 401을 반환한 뒤 클라이언트를 `/v/{invitationCode}`로 되돌리는 처리는, 401 공통 핸들러가 없어(`src/libs/fetch.ts`의 `UnauthorizedError`는 던지기만 하고 잡는 곳이 없다) 이동 대상 화면별 구현이 된다. 이동 대상 결정 후 TODO화
- 그 되돌리기를 `session.error`의 클라이언트 감시로 실현할 수는 없다. `useSession()`이 갱신되는 것은 마운트 시와 탭 복귀 시뿐이며, API가 401을 반환해도 클라이언트의 session은 바뀌지 않으므로, 화면에 머문 채 실효된 경우를 감지할 수 없다. 채택한다면 `QueryCache.onError` / `MutationCache.onError`에서 `UnauthorizedError`를 잡는다. 핸들러는 앱 전체에 적용되므로 `provider === 'login'`일 때만 `/v/{invitationCode}`로 되돌리고, 다른 provider는 현행대로 화면별 처리에 맡긴다

### 무차별 대입 대책(B-1)

앱에 레이트 리밋 구현은 없다. B-1은 URL을 아는 사람이 메일 주소를 무제한으로 시도할 수 있고, 404(코드 불명)와 401(메일 불일치)의 구별로 지원자의 메일 주소를 확인하는 오라클이 된다.

- 초대 코드 단위: 메일 대조 실패 **5회에 10분 잠금**. 시간이 지나면 자동 해제
- IP 단위 잠금은 **하지 않는다**. 초대 코드는 20자 난수(15바이트)라 추측할 수 없으므로, 코드를 바꿔 가며 시도하는 것은 성립하지 않는다. 시도할 수 있는 것은 이미 URL을 가진 코드의 메일 주소뿐이며, 그것은 코드 단위 잠금으로 멈춘다. IP 단위는 공유 네트워크 아래의 무관한 지원자를 끌어들인다
- 저장처: Redis(기존 `src/libs/redis.ts`)
- 실패 응답은 이유를 나누지 않고 1종류. 잠금 중에도 같은 응답으로 해 잠금 여부를 알아차리지 못하게 한다

### 로그(결정 사항 s)

- `authorize()` / `jwt` / `session` 콜백에서 credentials·초대 코드를 console에 출력하지 않는다
- 초대 코드를 포함하는 URL은 `/v/{invitationCode}`만으로 하고, 입장 후 이동 대상의 패스나 쿼리에 싣지 않는다(`mobileRedirect` 등의 middleware가 pathname을 로그에 출력하기 때문)
- NextAuth의 `debug: NODE_ENV === 'development'`(`auth-options.server.ts:207`)는 dev에서 credentials를 로그에 출력한다. 운영에서는 나오지 않으므로 수용
- Cloud Run 액세스 로그에 `/v/{invitationCode}`의 path가 남는 것은 URL 열쇠 방식 고유의 비용으로 수용
- Sentry의 `beforeSend`(`sentry.server.config.ts`)는 URL을 마스킹하지 않는다. `/v/` 하위의 path를 마스킹한다(낮은 우선순위, TODO)
- Referer를 통한 유출은 `Referrer-Policy: strict-origin-when-cross-origin`(`next.config.mjs:73`)과 외부 링크의 `rel="noopener noreferrer"`로 대처 완료

### 하지 않는 것

- middleware에서 `login`의 cookie를 특정 API 이외에서 거부하는 허용 목록. 이 인증 메커니즘을 어느 화면·API에서 사용할지가 미확정이며, 요청마다의 확인으로 충분하다(결정 사항 l)

## 결정 사항

| # | 내용 | 상태 |
|---|---|---|
| a | 초대 코드의 정본은 `job_applicants.invitation_code`. web의 `ensureEntryMovieSession`(`services/web/src/libs/user-entry-movie-sessions.server.ts`)은 `user_entry_movie_sessions.invitation_code`에 쓰고 있으므로, 쓰기 대상을 `job_applicants.invitation_code`로 바꾼다. 관리 화면의 지원자 등록(app1 쪽 PR)도 같은 함수를 호출하므로 같은 수정이 필요하다 | **결정** |
| b | 이행 기간에 읽는 쪽에서 `job_applicants` → 없으면 `user_entry_movie_sessions`로 폴백할지(D-1-1의 병존) | **하지 않는다**. a를 먼저 끝내고 `job_applicants`만 읽는다 |
| c | `/v` `/ov` `/ovsi`를 `src/middleware.ts`의 matcher에 **넣지 않는다**. `/v/`에서 일어나는 POST는 입장 API `/api/auth/callback/login`뿐이고, 이것은 NextAuth 자체가 CSRF를 처리하므로 `__csrf`는 불필요. matcher에 넣으면 `withAuth`의 `authorized`·`authGuard`·`mobileRedirect`가 `/v/`에서도 동작해, 각각의 제외 목록에 추가하지 않으면 미로그인자가 `/sign-in`으로, 스마트폰 이용자가 `/mobile-info`로 넘어간다(`mobileRedirect`는 초대 코드가 포함된 pathname을 로그에도 출력한다). cookie 유무·본인 일치 판정은 페이지 쪽의 `getServerSession(config)`로 한다. 입장 후 POST에 필요한 `__csrf`는, 이동 대상 화면에 의존하지 않도록 **입장 API 안에서 미발행 시에만 발행한다**(「입장 API」§`__csrf` cookie의 발행) | **결정** |
| d | NextAuth에 Credentials provider `login`을 추가한다. 기존 `loginless`의 「단명 토큰을 주고받는」 2단 구성은 답습하지 않는다(입장 API에서 cookie 발행까지 끝낸다) | **결정** |
| e | 「위 내용에 동의하고 로그인」을 누를 때 cookie `next-auth.session-token`을 확인해, `token.provider === 'login'`이고 `token.job_applicant_id`가 초대 코드의 `job_applicants.id`와 일치하면 대조를 생략하고 입장한다(플로우 2). `user_id`만의 일치로는 동일 인물의 다른 모집에 대조 없이 들어갈 수 있으므로 `job_applicant_id`로 본다. Cognito / loginless의 cookie는 `job_applicant_id`를 갖지 않으므로 재입장으로 취급하지 않는다 | **결정** |
| f | 인증 메일 송신은 이 플로우의 바깥(`/ov` `/ovsi` 쪽, 통합 계획의 Phase 3) | 범위 외 |
| g | `login`의 token에 `job_applicant_id` / `invitation_code` / `login_expires_at`을 싣고, `jwt` 콜백에서 `provider === 'login'`일 때 매번 `job_applicants`를 조회해 생존·코드 일치·기한을 확인한다. 실패하면 `token.error`를 설정한다(`session.user`를 만들지 않게 하는 처리는 o) | **결정** |
| h | `login`의 cookie는 로그인부터 24시간의 절대 기한. 리프레시하지 않는다. NextAuth 전체의 30일은 바꾸지 않는다 | **결정** |
| i | B-1의 메일 대조는 초대 코드 단위 5회 실패에 10분 잠금, Redis에 보관. 잠금 중에도 실패 응답은 동일. **IP 단위 잠금은 하지 않는다**. 초대 코드는 20자 난수라 추측이 성립하지 않고, 시도할 수 있는 것은 이미 URL을 가진 코드의 메일 주소뿐이므로 코드 단위 잠금으로 멈춘다. IP 단위는 대학·기업의 공유 네트워크에서 무관한 지원자를 끌어들일 위험만 남는다 | **결정** |
| j | cookie로 본인임을 확인하기 전에는 모집 정보(모집명·기업명·로고·질문 수·모집 전체의 기한)만 표시. 이름·답변 상황은 입장 후에 표시한다. **재입장(cookie 있음)에서도 `/v/`에서는 표시하지 않고 입장 후 화면으로 넘긴다**. 기한은 「모집 전체의 기한(`usage_periods`)이면 대조 전, 지원자 개인의 마감이면 대조 후」. 현재의 DB는 모집 단위뿐 | **결정** |
| k | 기업·모집의 일치 확인(token의 `company_code` / `job_code`와 URL의 일치) | **불필요**. 기존의 Cognito / loginless 세션과 같은 취급으로 한다. `/v/`의 URL에는 `company_code` / `job_code`를 두지 않고 모집은 token의 `job_id` / `job_applicant_id`에서 읽으므로, 지원자가 URL·입력으로 모집을 지정할 곳은 만들지 않는다. 다만 입장 후에 호출하는 기존 API는 URL의 `[companyCode]` / `[jobCode]`로 모집을 해석하고 인가는 `userId === session.user.id`뿐이므로, `login`의 cookie로도 같은 지원자의 다른 모집 API는 통과한다. B-3은 URL만이 열쇠이므로, URL 유출이 그 지원자의 계정 전체에 미치는 것을 수용한다(「보안」§위협 모델). 모집 단위로 좁히는 경우에는 사용할 API가 확정된 시점에 `token.job_id`와의 일치 확인을 추가한다 |
| l | middleware에서 `login`의 cookie를 특정 API 이외에서 거부하는 허용 목록 | **하지 않는다**. 이용할 화면·API가 미확정이며, 요청마다의 확인(g)으로 충분하다 |
| m | B-1의 메일 대조는 입력과 `users.email` 양쪽을 trim + 소문자화해 비교한다. `authorize()`가 반환하는 `email`은 입력값이 아니라 `users.email`(`session` 콜백이 `token.email`로 `users`를 역조회하기 때문) | **결정** |
| n | `mobileRedirect`(`src/middleware/mobile-redirect.ts`)의 모집 특정에, `req.nextauth.token`의 `company_code` / `job_code`를 세 번째 정보원으로 추가한다(쿼리 → cookie → token 순). `/v/`의 URL에는 `company_code` / `job_code`를 두지 않으므로, 입장 후 matcher 안의 화면으로 진행한 스마트폰 이용자가 `/mobile-info`로 넘어가지 않도록 한다. token은 `withAuth`가 복호화를 마친 상태이며 `authGuard` / `interviewSetupRedirect`와 같은 방식으로 읽는다. 분배의 힌트로만 사용하고 권한 판정에는 사용하지 않는다 | **결정** |
| o | `login`의 기한 판정과 생존 확인은 `jwt` 콜백의 `if (user != null)` 블록 직후, `idTokenExpires` 판정(`:503-505`)보다 **앞**에 둔다. `loginless`의 early return(`:507-509`)과 같은 위치에 두면, `loginless`를 따라 `idTokenExpires`에 1시간 후를 넣은 경우 로그인 직후 1시간은 `:503`에서 return해 분기에 도달하지 않아, 결정 사항 g의 「매번 확인한다」가 작동하지 않는다. 앞에 두면 `idTokenExpires` 유무와 관계없이 매번 실행된다. `provider === 'login'`은 `refreshAccessToken`으로 내려보내지 않는다. 기한 초과·생존 확인 실패는 `token.error`를 설정하고, `session` 콜백은 `provider === 'login' && token.error`일 때 `session.user`를 만들지 않는다. matcher 안의 페이지는 `authGuard`가 `login_expires_at`을 보고 `/v/{invitation_code}`로 되돌린다. API 401 후의 클라이언트 쪽 되돌리기는 이동 대상 결정 후에 정한다 | **결정** |
| p | `authorize()`는 해석한 모집·기업에서 `company_id` / `job_interview_limit` / `company_package` / `company_feature_plan`도 반환하고, `jwt`의 `login` 분기는 이것들과 `company_code` / `job_id` / `job_code`를 `user`의 값으로 반드시 덮어쓴다(`??`를 쓰지 않는다). `login`에서는 cookie `company_code` / `job_code`를 읽지 않는다 | **결정** |
| q | `/v/` 페이지와 `authorize()`는 같은 해석 함수로 `companies.deleted / is_active / enable_invitation_entry`, `jobs.deleted / is_active`, `users.deleted`, `job_applicants.deleted`, `usage_periods`의 기간 내를 확인한다. `authorize()`는 어느 하나라도 해당하면 실패. 기존 `findJobOrError`는 `is_active`를 보지 않으므로 재사용하지 않고(추가하면 기존 호출부의 동작이 바뀐다) 새 함수에서 본다 | **결정** |
| r | 동의 버튼을 누른 기록은 `authorize()`에서 `consent_records`에 1행 create한다. 기존 `insertConsentRecordOf`는 기업 커스텀 동의의 cookie `consent_{companyCode}`가 전제인데 이 모달은 그것을 쓰지 않으므로 사용하지 않지만, **같은 지원자·같은 `version`의 행이 있으면 만들지 않는** 점은 기존에 맞춘다. 모달이 표시하는 약관은 **전 기업 공통**으로 하고, `version`은 코드상의 상수(기업별 커스텀 동의 문구와는 연동하지 않는다). 약관 개정 시 상수를 올린다 | **결정** |
| s | 초대 코드를 포함하는 URL은 `/v/{invitationCode}`로 한정하고, 앱의 로그(콜백·middleware)에 초대 코드를 출력하지 않는다. Cloud Run 액세스 로그와 dev의 NextAuth debug는 수용. Sentry의 path 마스킹은 낮은 우선순위 TODO | **결정** |
| t | `jwt` 콜백 첫머리의 `trigger === 'signIn'` 블록(`:324-350`)은 provider를 보지 않고 실행되므로, `login`에서는 실행하지 않는다(`account?.provider !== 'login'`으로 감싼다). 이 블록은 cookie `company_code` / `job_code`(`saveQueryParams`가 30일 동안 저장)가 갖춰져 있으면 `temp_session_id_{company}_{job}`을 읽어 token에 `atsId` / `atsIntegration` / `clientEntryId`를 쌓고, `TemporaryAtsSession` 행을 삭제하고 cookie도 지운다. 이 3개는 결정 사항 p의 덮어쓰기 대상 외이므로, ATS 경로를 완료하지 않은 지원자가 같은 브라우저에서 초대 코드 URL을 열면 ATS 취급의 값이 token에 남고, 소진하지 않은 ATS 입장도 망가진다 | **결정** |

## TODO 관리

번호는 이 문서 안의 것이며, `20260901-login-methods-consolidation-plan.md`의 Phase와는 별개다.
스텝 1과 2는 1개의 PR로 묶는다.

### 스텝 1: 읽기(`/v/`의 실데이터화)

- [ ] `job_applicants.invitation_code`에서 지원자·모집·기업·모집 기간을 해석하는 server 함수를 `src/libs/`에 추가. 조건은 `companies.deleted / is_active / enable_invitation_entry`, `jobs.deleted / is_active`, `users.deleted`, `job_applicants.deleted`, `usage_periods`의 기간 내(결정 사항 q)
- [ ] `src/app/(entry)/(auth)/v/[invitationCode]/page.tsx`의 `findMockApplicantByInvitationCode`를 위의 것으로 교체
- [ ] `jobs.skip_email_login`을 로그인 모달에 전달
- [ ] 재입장 판정(「위 내용에 동의하고 로그인」을 누를 때 `getServerSession`으로 `token.provider === 'login'`이고 `token.job_applicant_id`가 초대 코드의 `job_applicants.id`와 일치하는지 확인)을 추가(결정 사항 e)
- [ ] 대조 전 화면에서 답변 상황을 빼고, 모집 전체의 기한(`usage_periods.end_date`)을 진행 상황 컴포넌트에서 분리해 모집 정보 쪽에 표시(결정 사항 j)
- [ ] `mobileRedirect`의 모집 특정에 `req.nextauth.token`의 `company_code` / `job_code`를 추가(결정 사항 n)

### 스텝 2: 입장(cookie `next-auth.session-token`의 발행)

- [ ] `src/libs/auth-options.server.ts`에 Credentials provider `login`을 추가(`authorize()`에서 스텝 1의 해석 함수를 호출·B-1 / B-3 분기·`users.email`을 반환)(결정 사항 q, m)
- [ ] `authorize()`에서 `consent_records`에 1행 create(`version`은 상수)(결정 사항 r)
- [ ] 입장 API에서 `__csrf`가 미발행이면 발행한다(값·속성은 `ensureCsrfCookie`에 맞춘다. 결정 사항 c)
- [ ] B-1의 메일 대조를 양쪽 정규화로 하고, 잠금(Redis, 코드 단위 5회 / 10분, IP 병용)을 `authorize()`에 추가(결정 사항 i, m)
- [ ] JWT 콜백의 로그인 시 분기: token에 `company_code` / `company_id` / `job_id` / `job_code` / `job_interview_limit` / `company_package` / `company_feature_plan` / `job_applicant_id` / `invitation_code` / `login_expires_at`을 `user`의 값으로 반드시 덮어써서 싣는다. cookie `company_code` / `job_code`는 읽지 않는다(결정 사항 g, h, p)
- [ ] JWT 콜백의 `if (user != null)` 직후(`idTokenExpires` 판정보다 앞): `provider === 'login'`은 `refreshAccessToken`으로 가지 않고, `login_expires_at` 초과면 `token.error`, 이내면 `job_applicants`를 조회해 생존·코드 일치를 확인하고 실패면 `token.error`(결정 사항 g, o)
- [ ] JWT 콜백의 `trigger === 'signIn'` 블록을 `account?.provider !== 'login'`으로 감싼다(결정 사항 t)
- [ ] `session` 콜백: `provider === 'login' && token.error`면 `session.user`를 만들지 않는다(결정 사항 o)
- [ ] `authGuard`: `token.provider === 'login'`이고 `login_expires_at` 초과면 `/v/{token.invitation_code}`로 리다이렉트(결정 사항 o)
- [ ] API 401 시 클라이언트를 `/v/{invitationCode}`로 되돌리는 처리(이동 대상 결정 후)
- [ ] Sentry `beforeSend`에서 `/v/` 하위의 path를 마스킹(낮은 우선순위. 결정 사항 s)
- [ ] `login-modal`의 `alert`를 `signIn('login', { invitationCode, email, redirect: false })`로 교체하고, 성공하면 녹화 전형으로 이동
- [ ] 이동 대상을 녹화 전형 화면으로 변경(라우트는 미결)
- [ ] provider의 테스트(기존 `loginless` provider 테스트의 형태에 맞춘다)

### 스텝 3: 채번 쪽 정합(app1 / web)

- [ ] `ensureEntryMovieSession`의 쓰기 대상을 `job_applicants.invitation_code`로 변경(결정 사항 a)
- [ ] `buildEntryMovieInvitationUrl`의 URL을 `/entry-movie/v/` → `/v/`로 변경

### 스텝 4: 목업 제거

- [ ] `src/libs/auth/mock-applicant.ts`를 삭제. `mock-job.ts`는 `/ov/` `/ovsi/` `signup` `signin`이 아직 참조하므로 남긴다
- [ ] `/v/` `/ov/` `/ovsi/`의 `SECRET_ACCESS_CODE` 가드를 `companies.enable_invitation_entry`로 교체

## 참조

- 설계: `docs/design/applicant-entry-authentication.md`
- 논의 포인트: `docs/work/discussion/2026/20260901-login-methods-discussion-points.md`
- 컬럼 추가 migration: `prisma/migrations/20260902000000_add_invitation_code_and_entry_code`(#5338)
- 기존 `loginless` provider(나란히 추가할 위치): `src/libs/auth-options.server.ts:235-279`, JWT 콜백 `:320-512`
- 녹화 전형 API의 인가: `src/app/api/companies/[companyCode]/jobs/[jobCode]/job-entry-movie-config/user-entry-movie-sessions/[userId]/route.ts:30-41`
- 초대 코드 채번(미사용): `src/libs/invitation-code.server.ts`
- web 쪽 채번: `app1/services/web/src/libs/user-entry-movie-sessions.server.ts`
- 관련 PR: #5327 / #5332 / #5338 / #5339 / #5340 / #5342
