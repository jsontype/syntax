# `/i/`(B-2 메일 등록 입장) 설계·구현 계획

작성일: 2026-09-10
최종 갱신: 2026-09-10
상태: 구현 완료(리뷰 대기)

## 이 파일의 역할

- 상류: `research/2026/20260910-entry-movie-applicant-relay.md`、`discussion/2026/20260910-entry-movie-applicant-relay.md`
- 관련: `docs/design/applicant-entry-authentication.md` §2.2 / §2.3、`docs/work/20260903-invitation-entry-flow.md`（`origin/release/20260929`）
- 정본 리포지토리: app1-frontend

## 전제

app0-workspace의 초대 API는 메일을 취득하지 않은 채 지원자를 등록하고, `{client_entry_id}@example.com`이라는 더미 메일로 app1에 중계한다.
그 더미를 지원자가 입장할 때 정식 메일로 바꾸는 경로가 B-2(메일 등록 입장)이며, 이 문서는 그 설계와 구현 TODO를 둔다.

따르는 결정: D-1(입장 URL은 `/v/{invitationCode}` 형태), D-2(베이스는 `origin/release/20260929`), D-3(도달 확인 메일을 보내지 않고 확인 입력으로 대체), D-4(본인성은 1요소), D-5(기존 user가 있으면 옮겨 단다), D-6(대상은 `@example.com`만).

**의존**: 중계로 만들어진 지원자의 초대 코드는 현재 `user_entry_movie_sessions.invitation_code`에 채번되어 있다(research §5-3). `resolveInvitationEntry`는 `job_applicants.invitation_code`만 읽으므로, `docs/work/20260903-invitation-entry-flow.md` 스텝 3(`ensureEntryMovieSession`의 기록 대상 변경)이 들어가기 전까지는 중계에서 온 지원자를 `/i/`에서 해석할 수 없다. 그때까지의 dev 검증은 `job_applicants.invitation_code`에 수동 SQL로 값을 넣어 한다.

D-12에서, B-2의 입구는 `/i/[invitationCode]`라는 독립 라우트로 한다고 결정했다. 배포한 URL과 지원자의 상태는 어긋날 수 있으므로, `/v/`와 `/i/`는 서로 리다이렉트해 둘 다 살린다.

D-10에서, 메일 주소 등록 시에 workspace의 Webhook(`POST /api/v1/internal/webhooks/app1/candidate-email-registered`)을 호출한다고 결정했다. 본 plan에서는 다루지 않는다(아래 Step 5).

스코프 외:

- 수신 API의 경로 · 멱등 키 · 409의 의미 · app0 쪽 `Candidate.email` 갱신 · 중계 실패 시의 처리(D-7 ~ D-11. app0-workspace와 app1의 변경)
- ATS 로그인리스의 더미 메일 `@*.loginless.com`(D-6)
- 인증 메일 송신(D-3)
- B-1 / B-3의 기존 동작. 본 계획은 분기를 1개 추가할 뿐이며, 기존 가지는 바꾸지 않는다

## 설계

### 용어

| 용어 | 의미 |
| --- | --- |
| 더미 메일 | 중계가 조립하는 `{client_entry_id}@example.com`. RFC 2606의 예약 도메인이라 실재하지 않으며, 메일은 도달하지 않는다 |
| 메일 등록 입장(B-2) | 더미 메일의 지원자가 입장 시에 정식 메일을 등록하고 들어가는 경로 |
| 더미 user | 더미 메일을 가진 `users` 행. 중계가 `email`로 조회해 없으면 만든다 |
| 옮겨 달기 | `job_applicants.user_id`를 더미 user에서, 입력한 메일을 가진 기존 user로 옮기는 것 |
| 통합 | 옮겨 달 대상 user가 같은 모집에 유효한 응모를 이미 가진 경우, 초대 코드와 `client_entry_id`를 그 기존 응모로 모으고, 더미 쪽 응모를 논리 삭제하는 것 |

「세션」은 `docs/work/20260903-invitation-entry-flow.md`와 마찬가지로 NextAuth의 cookie를 가리킨다. `user_entry_movie_sessions`는 녹화 전형의 진척 테이블로 별개다.

### 플로우

```mermaid
flowchart TD
    A["{invitationCode}의 입장 전 화면을 연다"] --> B["resolveInvitationEntry"]
    B -- null --> B404["404"]
    B --> C{"needsEmailRegistration"}
    C -- false --> V["기존 B-1 / B-3(변경 없음)"]
    C -- true --> D["메일 등록 모달<br/>메일 주소 + 확인용"]
    D --> E["signIn('login', { invitationCode, email })"]
    subgraph S["authorize()"]
        R["resolveInvitationEntry로 재해석"] --> R2{"needsEmailRegistration"}
        R2 -- false --> V2["기존 대조 가지로"]
        R2 -- true --> F{"email 검증"}
        F -- 비어 있음 / 형식 오류 / example.com --> X["실패(기본 문구)"]
        F -- OK --> G["registerInvitationEntryEmail<br/>(1 트랜잭션)"]
        G -- 삭제된 user가 같은 메일을 가짐 --> X
        G --> H["consent_records 기록<br/>→ __csrf 발행 → user를 반환"]
    end
    E --> R
    H --> M["녹화 전형으로"]
```

- 발동 조건은 `users.email`의 끝이 `@example.com`인지로 도출한다. 클라이언트에서 「등록 모드인지」를 받지 않는다. `authorize()`는 어느 경로에서 호출됐는지 검증할 수 없어, 전달받은 값을 신용하면 B-1 지원자가 등록 가지에 들어가 임의의 메일을 등록할 수 있게 된다. 택하지 않은 안: credentials에 `mode`를 싣는다
- 등록 가지는 `jobs.skip_email_login`(B-3)과 재입장 판정보다 **먼저** 평가한다. 뒤에 두면 `skip_email_login = true`인 모집에서 더미인 채 입장해, `users.email`이 `@example.com`인 채로 리포트 · 알림에 계속 실린다. 택하지 않은 안: B-3을 우선하고, 더미는 나중에 운용으로 고친다
- 실패 응답은 기존의 「초대 코드 무효 · 모집 기간 외」와 같은 기본 문구로 모으고, 새 에러 식별자를 추가하지 않는다. 등록이 실패하는 조건(형식 오류 · 예약 도메인 · 삭제된 user와의 충돌)은 모두 「다시 입력하면 낫는다」 또는 「지원자 쪽에서는 고칠 수 없다」 중 하나라, 식별자를 나눠도 안내가 달라지지 않는다. 확인용 입력과의 불일치는 클라이언트 쪽 검증으로 막는다
- B-1의 잠금(초대 코드 단위 5회 / 10분. `src/libs/invitation-entry-lock.server.ts`)은 등록 가지에서는 쓰지 않는다. 대조할 상대가 없어, 무차별 대입으로 맞힐 대상이 존재하지 않기 때문이다

### 데이터

신규 테이블 · 신규 열은 없다. migration도 없다.

| 테이블 | 열 | 역할 |
| --- | --- | --- |
| `users` | `email` | 발동 조건의 판정 원본이자 등록 대상. 글로벌 unique |
| `users` | `id` / `deleted` | 기존 user 찾기. 삭제된 것은 대상 외 |
| `job_applicants` | `user_id` | 옮겨 달기의 대상 |
| `job_applicants` | `invitation_code` / `client_entry_id` | 통합 시에 기존 응모로 모은다. 둘 다 유효 행으로 한정한 부분 unique |
| `job_applicants` | `job_id` / `deleted` | 동일 모집의 기존 응모 판정, 더미 응모의 논리 삭제 |
| `user_entry_movie_sessions` | `job_applicant_id` | `@unique`. 통합에서는 더미 응모 쪽의 이 행도 논리 삭제한다 |

**`users`를 참조하는 외래 키(`origin/release/20260929`, 18개)**

`prisma/schema.prisma`의 `User` 릴레이션과, `prisma/migrations`의 `REFERENCES "users"("id")`를 대조한 결과는 일치한다. 모두 `ON DELETE RESTRICT`.

`feedback_reports` / `interview_reports` / `interview_sessions` / `job_applicants` / `self_analysis_support_sessions` / `user_applicant_summaries` / `user_assignee_histories` / `user_competencies` / `user_embedded_questions` / `user_entry_movie_additional_answer_groups` / `user_entry_movie_additional_answers` / `user_entry_movie_answers` / `user_form_responses` / `user_form_sessions` / `user_interview_counts` / `user_company43_entry_management_survey_respondents` / `user_recording_answers` / `user_recruitment_flow_sessions`

이 가운데 **중계가 만드는 것은 `job_applicants` 1개뿐**(research §4-2의 「생성되는 행」). 나머지 17개는 모두 면접 · 녹화 전형 · 폼의 답변으로, 입장해야 비로소 행이 생긴다. `/i/`는 입장 그 자체이므로, 옮겨 다는 시점에 더미 user에 매달려 있는 것은 `job_applicants` 1행에 한정된다. 따라서 옮겨 달기는 `job_applicants.user_id` 갱신만으로 충분하고, 다른 17개를 옮기는 처리는 작성하지 않는다. 택하지 않은 안: 17개 모두에 이송 처리를 마련한다(도달할 수 없는 분기를 17개 떠안는다)

`consent_records` / `movie_logs` / `user_entry_movie_sessions`는 `users`가 아니라 `job_applicants`를 참조한다. 옮겨 달기(`user_id` 갱신만)에서는 이것들이 움직이지 않는다. 통합에서는 `job_applicant` 행 자체가 바뀌므로 `user_entry_movie_sessions`를 논리 삭제한다. 통합 시점에 더미 쪽의 `consent_records`는 존재하지 않는다(동의 기록은 등록 처리 **뒤**에 실행된다. 아래 「API · 화면」).

**등록 처리의 분기**

`registerInvitationEntryEmail(entry, normalizedEmail)`을 1 트랜잭션으로 실행한다.

| 입력 메일의 상태 | 처리 | 반환하는 `jobApplicantId` |
| --- | --- | --- |
| 가진 user가 없다 | 더미 user의 `email`을 갱신한다 | 변하지 않는다 |
| 유효한 user가 갖고 있다. 그 user는 동일 모집에 유효한 응모가 없다 | 더미 응모의 `user_id`를 옮겨 단다 | 변하지 않는다 |
| 유효한 user가 갖고 있다. 그 user는 동일 모집에 유효한 응모가 있다 | 통합. 기존 응모에 `invitation_code` / `client_entry_id`를 옮기고, 더미 응모와 그 `user_entry_movie_sessions`를 논리 삭제한다 | 통합 대상의 id |
| 삭제된 user가 갖고 있다 | 아무것도 하지 않고 실패 | – |

- 통합을 택하는 이유: 유효 행의 `(user_id, job_id)`에는 부분 unique index `job_applicants_user_id_job_id_key`(`WHERE deleted = FALSE`. `20251018084300`에서 만들어졌고, 이후 DROP되지 않았다)가 있다. 그대로 `user_id`를 옮겨 달면 P2002로 실패하고, 그 초대 URL은 이후 어떻게 열어도 입장할 수 없게 된다. 택하지 않은 안: 입장을 실패시킨다(위와 같은 이유로 복구 불능)
- Prisma schema의 `@@unique([userId, jobId, applicantId, deleted])`는 별개이며, `applicant_id`가 NULL끼리면 충돌을 검출하지 못한다. 막고 있는 것은 위의 raw SQL 부분 index 쪽이다
- 통합 순서: 더미 응모의 `invitation_code` / `client_entry_id`를 `NULL`로 하고 `deleted = true`로 한 뒤, 기존 응모에 설정한다. 부분 unique index(`WHERE ... AND deleted = FALSE`)는 동일 트랜잭션 안에서도 문장마다 적용되므로, 먼저 비우지 않으면 충돌한다
- 삭제된 user를 실패로 하는 이유: 그 user로 옮겨 달면 `resolveInvitationEntry`가 `users.deleted` 때문에 `null`을 반환해, 다음부터 그 초대 URL을 열 수 없게 된다. 삭제된 user의 부활은 본 플로우에서 다루지 않는다. 택하지 않은 안: 삭제된 것이라도 옮겨 단다
- 더미 `users` 행은 **남긴다**(논리 삭제도 하지 않는다). 물리 삭제는 위 18개의 FK가 `RESTRICT`라 통과하지 않고, 논리 삭제해도 `users.email`의 unique는 그대로 작동하므로 중계 재전송 시의 조회는 달라지지 않는다. 상태가 1개 늘 뿐이다. 택하지 않은 안: `deleted = true`를 세운다

### API·화면

**입장 API는 엔드포인트를 늘리지 않는다.** 기존 `POST /api/auth/callback/login`(provider `login`, `src/libs/auth-options.server.ts:420`)에 가지를 추가한다. credentials는 기존과 같은 `{ invitationCode, email }`이며, 확인용 입력은 서버로 보내지 않는다.

`authorize()`의 순서(`:427`의 기존 구현에 대한 차분):

1. `resolveInvitationEntry`로 재해석 → `null` 또는 모집 기간 외이면 실패(기존 그대로)
2. **`entry.needsEmailRegistration`이 참이면 등록 가지**. `email`을 trim + 소문자화해 검증하고, `registerInvitationEntryEmail`을 호출한다. 실패면 `null`을 반환한다
3. 거짓이면 기존 `needsEmailMatch` 가지(B-1 대조 / B-3 / 재입장)
4. `recordInvitationEntryConsent` → `issueCsrfCookieIfMissing` → `user`를 반환(기존 그대로)

등록 가지를 지났을 때 반환하는 값은 등록 후의 상태로 조립한다. `email`은 **등록 후에 `users`에 들어 있는 값**(옮겨 달기 · 통합에서는 기존 user의 저장값. `session` 콜백이 `token.email`로 `users`를 **완전 일치로** 역조회하므로, 입력값을 반환하면 대문자를 포함한 기존 user를 찾지 못해 `session.user`를 조립할 수 없다), `id`는 `users.id`(통합 · 옮겨 달기에서는 기존 user의 id), `job_applicant_id`는 통합 대상의 id.

저장하는 메일은 trim + 소문자화한 값으로 한다. 기존 대조(`normalizeEmail`, `:239`)가 양쪽을 소문자화해 비교하므로, 저장 쪽도 맞추지 않으면 나중에 B-1로 다시 들어올 때 조회가 흔들린다. 기존 user 검색도 `mode: 'insensitive'`로 조회한다. 택하지 않은 안: 입력 그대로 저장한다

**화면**은 `LoginModal`(`src/components/features/auth/login-modal/login-modal.tsx`)에 등록용 표시를 추가한다. 차분은 설명문과 확인용 입력란 1개뿐이며, 약관 링크 · 동의 버튼 · 에러 표시 · `signIn` 호출은 공통. 택하지 않은 안: 별도 컴포넌트를 만든다(약관과 동의 버튼을 이중으로 갖게 된다)

| `needsEmailRegistration` | `skipEmailLogin` | 모달 표시 |
| --- | --- | --- |
| true | 따지지 않음 | 설명문 + 메일 주소 + 확인용 메일 주소 + 약관 + 동의 버튼 |
| false | false | 기존 B-1(메일 주소 + 약관 + 동의 버튼) |
| false | true | 기존 B-3(약관 + 동의 버튼) |

확인용 입력은 「양쪽이 비어 있지 않다」 「trim + 소문자화해 일치한다」를 클라이언트에서 검증하고, 불일치면 버튼을 눌러도 `signIn`을 호출하지 않는다.

### 테스트 분해

`src/libs/auth-options.server.test.ts`의 기존 형태(`describe('정상계' / '이상계')` + 시나리오 번호 + `it.each`의 input / expected 표)에 맞추고, 시나리오 번호는 기존의 다음(시나리오 9 ~)부터 매긴다. 로직 테스트만 작성하고, 렌더 테스트는 작성하지 않는다.

축은 3개이며, 각각 독립적으로 분해한다.

| 대상 | 축 | 케이스 |
| --- | --- | --- |
| `resolveInvitationEntry`의 `needsEmailRegistration` 도출 | `users.email`의 형태 | 더미 / 일반 / 대문자 혼재(`@EXAMPLE.COM`) / 끝이 아닌 곳에 포함(`a@example.com.jp`) / 로그인리스(`@x.loginless.com`) → 거짓 |
| `registerInvitationEntryEmail` | 입력 메일의 상태 | 위 표의 4분기 + 대소문자가 다른 기존 user에 해당 |
| `authorize()`의 가지 선택 | `needsEmailRegistration` × `skipEmailLogin` × 재입장 | 등록 가지가 먼저 선택되는 것을 8가지로 확인 |
| `authorize()`의 입력 검증 | `email`의 값 | 비어 있음 / 형식 오류 / `@example.com` / 앞뒤 공백 |

통합이 일어난 케이스는, 반환값의 `job_applicant_id`가 통합 대상의 id인 것까지 확인한다. 여기가 어긋나면 token에 옛 id가 실려, `jwt` 콜백의 생존 확인(결정 사항 g)이 실패한다.

## TODO

구현은 PR #5442(Step 1 ~ 3)와 #5443(Step 4).

### Step 1: 해석 함수에 메일 등록 필요 여부를 추가

- [x] `src/types/invitation-entry.ts`에 `ATS_DUMMY_EMAIL_DOMAIN`(`'example.com'`)을 추가한다. ATS 연동에서 조립하는 도메인이며, app1 쪽에도 같은 형태의 생성이 있다(research §3 / §4-2)는 것을 주석으로 남긴다
- [x] `ResolvedInvitationEntry`에 `needsEmailRegistration: boolean`을 추가하고, `resolveInvitationEntry`(`src/libs/job-applicants.server.ts:81`)에서 `users.email`의 끝으로 도출한다
- [x] `src/libs/job-applicants.server.test.ts`에 도출 테스트를 추가한다(위 표의 5케이스)

확인 방법: `pnpm test src/libs/job-applicants.server.test.ts`. migration · flag 없음.

### Step 2: 등록 처리

- [x] `src/libs/invitation-entry-email.server.ts`에 `registerInvitationEntryEmail(entry, email)`을 추가한다(형제인 `invitation-entry-lock.server.ts`에 이름과 입도를 맞춘다)
- [x] 4분기(`email` 갱신 / 옮겨 달기 / 통합 / 삭제된 user로 실패)를 `prisma.$transaction` 안에 구현한다
- [x] 통합에서는 `invitation_code` / `client_entry_id`를 비운 뒤 옮기고, 더미 응모와 `user_entry_movie_sessions`를 논리 삭제한다
- [x] 기존 user 검색을 `mode: 'insensitive'`로 한다
- [x] `src/libs/invitation-entry-email.server.test.ts`를 추가한다(4분기 + 대소문자 차이, 통합 후의 반환값)

확인 방법: `pnpm test src/libs/invitation-entry-email.server.test.ts`. migration · flag 없음.

### Step 3: `login` provider에의 편입

- [x] `authorize()`(`src/libs/auth-options.server.ts:427`)에 등록 가지를 추가한다. `needsEmailMatch` 판정보다 앞에 둔다
- [x] 입력 메일 검증(trim + 소문자화, `Validation.Email`(`src/libs/auth/validation.ts`), `ATS_DUMMY_EMAIL_DOMAIN` 거부)을 추가한다
- [x] 반환하는 `id` / `email` / `job_applicant_id`를 등록 후의 값으로 한다
- [x] `src/libs/auth-options.server.test.ts`에 시나리오 9 이후를 추가한다(가지 선택 8가지, 입력 검증 4가지, 통합 시의 `job_applicant_id`)

확인 방법: `pnpm test src/libs/auth-options.server.test.ts`. dev에서는 `job_applicants.invitation_code`에 수동 SQL로 값을 넣은 지원자로 확인한다(§전제의 의존).

### Step 4: 화면

- [x] `InvitationEntryView`(`src/types/invitation-entry.ts`)에 `needsEmailRegistration`을 추가한다
- [x] `LoginModal`에 등록용 표시(설명문 · 확인용 입력란 · 일치 검증)를 추가한다
- [x] `Login`(`src/components/contents/auth/login/login.tsx`)에서 `LoginModal`로 전달한다
- [x] 해석과 뷰 조립을 `resolveInvitationEntryView`(`src/libs/invitation-entry-view.server.ts`)로 뺀다
- [x] `/i/[invitationCode]`를 추가하고, `/v/`와 서로 리다이렉트한다(D-12)

`SECRET_ACCESS_CODE` 가드를 `enable_invitation_entry`로 교체하는 것은 초대 코드 입장의 공개 작업(`docs/work/20260901-login-methods-consolidation-plan.md`)에 포함한다.

확인 방법: dev에서 `needsEmailRegistration`이 참인 지원자의 초대 URL을 열어, 확인용 입력이 불일치하면 버튼이 진행되지 않고, 일치하면 입장할 수 있는 것을 본다.

### Step 4-2: 리뷰 지적 반영(대응 완료)

- [x] 옮겨 달기 · 통합에서 반환하는 `email`을 기존 user의 저장값으로 한다(입력값이면 `session`을 조립하지 못해 모든 API가 401)
- [x] 통합이 필요한 이유를 부분 unique index로 정정한다
- [x] `RELAY_`를 `ATS_`로 개명한다
- [x] `normalizeEmail`을 `src/libs/auth/email.ts`로 빼고, client / server에서 공유한다
- [x] `SECRET_ACCESS_CODE`를 `isInvitationEntryAccessAllowed`로 모으고, 2개 페이지의 복제를 없앤다
- [x] 모달의 입력 검증을 `useLoginModalForm`으로 추출하고 테스트를 붙인다

### Step 5: workspace로의 Webhook 통지

D-10 결정에 근거해, 메일 주소 등록이 성공한 시점에 workspace에 통지한다.

- [x] 호출 원본은 app1-frontend의 입장 provider(`authorize`)에 둔다. `registerInvitationEntryEmail`의 트랜잭션에 HTTP를 끌어들이지 않도록, 등록이 성공한 뒤에 호출한다
- [x] `POST /api/v1/internal/webhooks/app1/candidate-email-registered`에 `{ job_code, client_entry_id, email }`을 보낸다
- [x] `client_entry_id`를 가진 지원자에 한해 발화시킨다(app1 자체 등록 지원자는 대상 외)
- [x] 실패해도 입장은 성립시킨다. workspace 쪽은 선착 우선으로 멱등하게 흡수하고 항상 200을 반환하므로 재전송해도 된다
- [ ] `WORKSPACE_API_BASE_URL`의 실제 값을 app1-frontend의 Cloud Run 환경 변수로 infra 리포지토리에서 설정한다(각 환경의 URL은 PR #5401 본문 참조)
- [ ] dev / stg에서 실제 연동을 확인한다(workspace 쪽의 stg 반영은 2026-09-11경)

도달성은 다음까지 확인했다. app1-frontend의 Cloud Run은 Direct VPC egress(`vpc_access { egress = "ALL_TRAFFIC" }`. `app2-gcp-infra/modules/run-frontend/main.tf`, `app1-gcp-infra/modules_shared/run-frontend/main.tf`)이고, 외부로 나가는 통신은 공유 VPC를 경유하므로, web과 같은 경로로 workspace의 내부 엔드포인트에 도달할 수 있을 전망이다. 다만 실제 연동은 미실시. 접속 대상은 환경 변수 `WORKSPACE_API_BASE_URL`로 전환하며, 미설정이면 통지를 건너뛴다.

통합이 일어난 경우에 보내는 `client_entry_id`는 통합 대상 응모로 옮긴 값이 된다(Step 2의 설계). `email`은 `users`의 저장값을 보내므로, 통합이 일어난 경우는 통합 대상의 값이 된다.

## 참조

- 해석 함수와 `login` provider: `src/libs/job-applicants.server.ts:81`, `src/libs/auth-options.server.ts:420`
- 기존 가지와 테스트의 형태: `src/libs/auth-options.server.test.ts`, `src/libs/invitation-entry-lock.server.ts`
- 화면: `src/components/contents/auth/login/login.tsx`, `src/components/features/auth/login-modal/login-modal.tsx`
- 타입 · 상수: `src/types/invitation-entry.ts`
- 스키마: `prisma/schema.prisma`(`User` / `JobApplicant` / `UserEntryMovieSession`)
- 초대 코드 입장의 전체 설계: `docs/work/20260903-invitation-entry-flow.md`(`origin/release/20260929`), 관련 PR #5327 / #5332 / #5338 / #5342
