# 지원자 입장 방식(로그인 방법) 현황 조사

작성일: 2026-09-01
최종 갱신: 2026-09-01
상태: 조사 완료

## 개요

- 목적: **지향하는 모습(`docs/design/applicant-entry-authentication.md` / PR #5327)과 현재 상태의 거리를 잰다.**
  이행 방침(→ [20260901-login-methods-consolidation-plan.md](docs/work/plan/2026/20260901-login-methods-consolidation-plan.md))의 판단 자료를 갖춘다
- 범위: **지원자 측 입장만**(입구 라우트 / NextAuth / loginless 세션 발급까지). 기업 측 web·ATS 복귀 경로·설문 서비스는 대상 외
- 관련 PR: company1/app1-frontend#4109(entry-movie 지원자 화면) / #5158(연동 미대응 ATS용 간이 연동 `simple`)
- 관련 문서: `docs/requirements/20251108_loginless-ai-interview.md` / `docs/ats/integration-guide.md` /
  [20260901-app0-login-research.md](docs/work/research/2026/20260901-app0-login-research.md)

## 도달 목표(지향하는 모습) 요약

|                              | 내용                                                                 |
| ---------------------------- | -------------------------------------------------------------------- |
| 초대 코드 `invitationCode`  | 비밀. 지원자 1명 × 1모집. **입장 열쇠**                             |
| 엔트리 코드 `entryCode` | 공개. 모집 단위. **초대 코드의 발급 창구**. 단독으로는 입장할 수 없다         |
| A-1 / A-2                    | 공개 응모(신규 / 재발송). 인증 메일로 초대 코드가 붙은 URL을 전달한다     |
| B-1 / B-2 / B-3              | 입장(표준 / 메일 등록 / 메일 생략). 입구는 초대 코드 URL 하나 |

원칙: ① 입장은 반드시 초대 코드를 거친다 ② 엔트리 코드는 발급 전용 ③ 외부 연동은 인증 방식이 아니라 발급 경로
④ 기업 코드·모집 코드를 입장 URL에 싣지 않는다 ⑤ 메일 취급이 달라도 입장 화면은 하나

## 조사 논점

| #   | 논점                                                             | 지향하는 모습의 어디에 영향을 주는가  |
| --- | ---------------------------------------------------------------- | ----------------------- |
| 1   | 지원자 단위의 고유 키(초대 코드에 해당)가 존재하는가               | 초대 코드              |
| 2   | 모집 단위의 공개 입구(엔트리 코드에 해당)가 존재하는가           | 엔트리 코드        |
| 3   | 입장 7개 경로의 차이는 무엇이고, 어디까지 합칠 수 있는가                        | B를 하나로 합칠 수 있는가     |
| 4   | 본인 여부는 무엇으로 담보되는가                                     | B-1(대조)의 실현 가능성 |
| 5   | 메일 생략 판정은 어디에 있는가                                   | B-3의 설정값화          |
| 6   | 공개 응모+인증 메일의 동선(A)이 존재하는가                      | A-1 / A-2               |
| 7   | 배포된 URL의 호환 제약                                          | 이행 가능 여부 자체      |
| 8   | 대상 외 3가지(Service2 / service1 취업 / trial)는 독립적으로 남길 수 있는가 | 영향 범위의 원인 구분      |

부수적으로 **동의 기록**(`consent_records`가 어느 경로에서 남지 않는가)과 **세션 계층**(NextAuth를 그대로 쓸 수 있는가)도 함께 본다.
지향하는 모습과의 거리를 재는 데에는 종속적인 사항이므로 독립 논점으로 두지 않는다.

---

## 논점 1. 지원자 단위의 고유 키(초대 코드에 해당)가 존재하는가

**결론**: **비밀인 지원자 단위 키는 존재하지 않는다.** 입장 7개 경로는 모두 'ATS가 채번한 지원자 식별자'(`compound_id` / `client_entry_id`)를
그대로 입장 키로 쓰며, 서명·HMAC·유효 기간 검증은 전 경로에서 0건이다. 비밀성을 담보하는 것은
'ATS 서버에서 POST된다'는 경로 제약뿐이다. 지원자의 동일성을 최종적으로 결정하는 것은 그 식별자에서
기계적으로 도출한 더미 메일 `<식별자>@<종별>.loginless.com`(`users.email`은 전역 `@unique`)이다.
한편 초대 코드를 담을 그릇은 DB에 이미 있고(`user_entry_movie_sessions.invitation_code`), app1-frontend에서는 항상 NULL로 생성된다.
**지향하는 모습과의 거리는 '그릇만 있고 내용물이 없다' = 멀다.**

### 사실

#### (a) 입장 키로 쓰이는 식별자

- 7개 경로(ats1 v1 / v2·ats2·ats4·ats3·ats6·service2, + 미머지 simple)는 모두 ATS에서 온 식별자를 입장 키로 쓴다.
  ats1은 `compound_id`, 그 외는 `client_entry_id`. 경로별 메서드·파라미터·이동 대상은 **논점 3의 비교표**에 모았다.
- **서명·토큰·HMAC·유효 기간으로 식별자를 검증하는 처리는 전 경로에서 0건.** 입구의 검사는 '필수 파라미터가 비어 있지 않은가'뿐이다
  (`src/app/(ats)/ats2/route.ts:45-48`, `src/app/(ats)/ats3/route.ts:61-64`).
  `simple`에만 길이 상한 255 검사가 있다(`origin/feature/2181-ats-simple-integration:src/app/(ats)/simple/route.ts:25-28`,
  상수 `src/types/ats-integration.ts:13`).
- `/loginless` 화면은 기업·모집의 유효성 확인과 동의 표시만 하며, 지원자의 입력을 일절 요구하지 않는다
  （`src/components/contents/loginless-entry/loginless-entry.tsx:86-123`）。

#### (b) 지원자의 동일성을 결정하는 것 = 더미 메일(이 문서가 정전)

각 세션 발급 API가 `<식별자>@<ATS 종별>.loginless.com`을 `.toLowerCase()`해 `users.email`에 upsert한다.

| 경로               | `users.email`에 들어가는 값                                                                            | 참조                                                                                               |
| ------------------ | ------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------- |
| ats1 v1           | 실제 메일(Cognito 경로이므로 합성하지 않음)                                                          | `src/libs/auth-options.server.ts:114-161`                                                          |
| ats1 v2           | **`<uuid v4>@ats1.loginless.com`**(후보자 ID에서 온 값이 아님. body에 `email`이 있으면 그 값을 채택) | `src/app/api/ats/ats1/loginless/session/route.ts:108-109, 137, 182`                               |
| ats2              | `<client_entry_id>@ats2.loginless.com`(종별 문자열의 하이픈을 그대로 포함)                     | `src/app/api/ats/ats2/loginless/session/route.ts:13, 91`                                          |
| ats4           | `<client_entry_id>@ats4.loginless.com`                                                        | `src/app/api/ats/ats4/loginless/session/route.ts:13, 78`                                       |
| ats3                | `<client_entry_id>@ats3.loginless.com`                                                             | `src/app/api/ats/ats3/loginless/session/route.ts:12, 47`                                            |
| ats6                | `<client_entry_id>@ats6.loginless.com`                                                             | `src/app/api/ats/ats6/loginless/session/route.ts:12, 47`                                            |
| service2           | `<client_entry_id>@service2.loginless.com`                                                        | `src/app/api/(service2)/service2/loginless/session/route.ts:86`                                    |
| simple(미머지) | `<client_entry_id>@simple.loginless.com`                                                          | `origin/feature/2181-ats-simple-integration:src/libs/ats/simple-loginless-session.server.ts:9, 77` |
| trial(`/try`)    | `<anonymous_user_id>@trial.com`(**소문자화 없음**)                                               | `src/libs/get-trial-session.ts:9-39`                                                               |

→ **지원자의 고유 키는 사실상 'ATS 식별자에서 기계적으로 도출한 메일 주소'.** ATS 식별자를 알면 해당 지원자의 User로 수렴한다.

#### (c) `users.email` 전역 고유의 귀결

`users.email`은 `@unique`(`VarChar(191)`) + `@@index([email])`(`prisma/schema.prisma:12-46`)이며, 값에 기업 코드·모집 코드를 포함하지 않는다.
아래는 모두 코드에서 확인한 사실이다(운영 데이터에서의 발생 실적은 미확인 → 부록).

1. **다른 기업·다른 모집에서 같은 후보자 ID가 오면 동일한 User 행으로 수렴한다.** `prisma.user.upsert({ where: { email } })`이기 때문이다.
   마이그레이션 주석 「client_entry_id는 테넌트 횡단으로 고유(workspace 측에서 보장)」
   (`prisma/migrations/20260816000000_add_job_applicants_client_entry_id_unique_index/migration.sql:2`)는
   식별자의 전역 고유성을 전제로 한 설계임을 명시한다.
2. **ats1 v2는 email을 통해서는 수렴하지 않지만, 다른 경로로 수렴한다.**
   `prisma.jobApplicant.findFirst({ where: { applicantId: tempSession.compoundId, deleted: false } })`를
   **companyCode / jobId 스코프 없이** 실행하고, 히트한 행의 `user`를 그대로 사용한다
   (`src/app/api/ats/ats1/loginless/session/route.ts:168-176`). 이 분기에서는 현재 모집의 JobApplicant를 만들지 않으므로
   (`:181-183`은 User가 없을 때만 생성), 직후의 동의 기록도 `findFirst({ userId, jobId })`가 null이라 남지 않는다(`:196-204`).
3. **이름은 나중 값이 덮어쓴다.** `POST /api/users/[userId]`가 `nameKanji` / `nameKana` / `university` / `birthDate` /
   `graduationYear`를 갱신하며, 인가는 `userId === session.user.id`뿐이다(`src/app/api/users/[userId]/route.ts:35, 40-50`).
   Cognito 경로는 신규 생성 시에만 `nameKanji`를 쓰고 기존 User의 이름은 건드리지 않는다(`src/libs/auth-options.server.ts:428-435`).
4. **면접 상태의 Redis 네임스페이스가 email 해시로 정해진다.** `sha256(email)` 앞 16자(`src/libs/redis.ts:15-17`,
   `src/libs/get-interview-session.ts:28-45`). '세션 가로채기 방지' 대조도 같은 해시이므로 수렴한 User끼리는 서로 일치한다.
   이름·면접관 선택(`<hash>:usernameKanji` 등)도 공유된다.
5. **더미 메일이 외부 연동처로 전송된다.** `src/libs/company43/entry-management-survey-respondents.server.ts:270-284`가
   `users.email`을 설문 서비스(company43 클라우드)의 respondent 등록 요청에 그대로 싣는다.
   `.loginless.com`을 제외하는 분기는 없다(`buildOptionalRespondentValue`는 빈 문자열과 길이 초과만 걸러낸다, `:181-193`).
6. **길이 상한이 맞물리지 않는다.** `users.email`은 `VarChar(191)`, `job_applicants.applicant_id` / `client_entry_id`는
   `VarChar(255)`, 미머지 branch의 `CLIENT_ENTRY_ID_MAX_LENGTH`도 255(`src/types/ats-integration.ts:14`).
   `<255자>@simple.loginless.com`은 191을 넘으므로 user upsert가 DB 오류(→ 500)가 된다.
7. **`client_entry_id`의 전역 부분 unique가 모집을 넘는 재사용을 막는다.** 같은 `client_entry_id`로 다른 모집에 입장하면
   User는 기존(email 일치)이지만 JobApplicant는 `(userId, jobId)`로 찾지 못해 `create`로 진행하고, 단독 unique에 충돌한다.
   `catch (P2002)`는 `findFirst({ userId, jobId, deleted: false })`를 다시 실행할 뿐이므로 null인 채로 throw한다
   (`src/app/api/ats/ats2/loginless/session/route.ts:138-148`, `src/app/api/ats/ats3/loginless/session/route.ts:94-104`).

#### (d) `job_applicants`(지원자 1명 × 1모집 입도)

`prisma/schema.prisma:675-705`

| 컬럼             | 타입                        | 제약                              | 역할                                                                                                                                                                                                                                                                                |
| ------------------ | ------------------------- | --------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `id`               | `BigInt` PK autoincrement | —                                 | `interview_sessions` / `user_entry_movie_sessions` / `consent_records` / `user_interview_counts` / `user_recruitment_flow_sessions`의 참조 대상                                                                                                                                        |
| `userId` + `jobId` | `VarChar(191)` FK         | 실제 DB에 2열 부분 unique(아래)  | '누가·어느 모집에'                                                                                                                                                                                                                                                                |
| `applicantId`      | `VarChar(255)?`           | 4열 unique의 구성 요소, `@@index` | 초깃값은 ATS에서 온다. 주석 「지원자가 직접 입력하는 지원자 번호」(`:680`). **지원자 본인이 덮어쓸 수 있다**(`src/app/api/jobs/[jobId]/users/[userId]/applicant/route.ts:121-125`, 호출 `src/components/features/enter-name-with-applicant-id-form/hooks/use-applicant-id.hook.ts:87`) |
| `clientEntryId`    | `VarChar(255)?`           | 단독 전역 부분 unique         | 「ATS 연동으로 주고받는 식별자. applicantId와 분리해 보관한다」(`:680-682`)                                                                                                                                                                                                    |
| `isLoginless`      | `Boolean @default(false)` | —                                 | 로그인리스 경로로 만들어진 행인지 여부. Cognito 경로는 `false`로 만든다(`src/libs/auth-options.server.ts:466`)                                                                                                                                                                              |

고유 제약의 마이그레이션 이력:

1. `job_applicants_user_id_job_id_key` ON `(user_id, job_id) WHERE deleted = FALSE` —
   `prisma/migrations/20251018084300_add_job_applicants_and_applicant_id_label/migration.sql:25`. **DROP하는 migration은 없다**
2. `job_applicants_user_id_job_id_deleted_key` ON `(user_id, job_id, deleted)` —
   `20260105065419_sync_schema_changes/migration.sql:24`에서 CREATE → `20260530004656_.../migration.sql:8`에서 DROP
3. `job_applicants_user_id_job_id_applicant_id_deleted_key` ON `(user_id, job_id, applicant_id, deleted)` —
   `20260530004656_.../migration.sql:11`(현존). **Prisma 스키마가 선언하는 것은 이것뿐이다**(`prisma/schema.prisma:700`)
4. `job_applicants_client_entry_id_active_key` ON `(client_entry_id) WHERE client_entry_id IS NOT NULL AND deleted = FALSE` —
   `20260816000000_.../migration.sql:4-6`

1이 살아 있다는 전제는 코드 쪽에도 명시돼 있다: 「실제 DB의 고유 제약은 (user_id, job_id) WHERE deleted = false이므로
검색 조건에 식별자를 넣지 않는다」(`src/app/api/ats/ats2/loginless/session/route.ts:118`).
반면 ats4 / ats6은 `applicantId`를 검색 조건에 포함하고 있어(3을 전제) **대조 조건이 경로 간에 통일돼 있지 않다**
(`src/app/api/ats/ats4/loginless/session/route.ts:88`, `src/app/api/ats/ats6/loginless/session/route.ts:63`).
또한 스키마 선언과 실제 DB의 관계는 **부록 「미확인·확인 방법」 1**에 정리했다.

#### (e) 기존 '코드' 컬럼(그릇) 전수 점검

| 후보                                                                       | 위치                                                                                                                                                                                                                                                                                          | 제약                                                                                                 | 입도                                                                                                                 | 현황                                                                                                                                                                                                                                       |
| -------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `user_entry_movie_sessions.invitation_code`                                | `prisma/schema.prisma:710`, `@@index` `:728`(migration `20260520013100_.../migration.sql:5, 28, 31`)                                                                                                                                                                                        | 단독 `@unique`, `VarChar(50)`. 같은 테이블의 `job_applicant_id`도 **`@unique`**                      | **지원자 1명 × 1모집 = 1행**                                                                                      | **app1-frontend는 항상 NULL로 만든다**(`src/libs/entry-movie-session.server.ts:71-72, 122` 「invitationCode는 NULL 그대로: 개별 초대 URL 로그인 플로 도입 시 별도 설정」). 읽기(select)는 7곳. **채번 측은 web** → 논점 7 |
| `job_entry_movie_configs.entry_code`                                       | `prisma/schema.prisma:1251`(migration `20260519073337_.../migration.sql:6, 78`)                                                                                                                                                                                                             | 단독 `@unique`, `VarChar(50)`                                                                        | **모집 단위**(다만 `jobRouteUrlId BigInt? @unique` `:1250`에 연결되는 설계이므로 '모집 × 플로 스텝'이 될 수 있다) | **`src/` 참조 0건** → 논점 2                                                                                                                                                                                                              |
| `temporary_ats_sessions.registration_code` / `email` / `name` / `language` | `prisma/schema.prisma:529-532`, `@@index([registrationCode])` `:538`                                                                                                                                                                                                                          | **unique 없음**, index만, `VarChar(100)/(255)/(255)/(10)`                                         | 행 단위(`compound_id`는 중복 가능)                                                                                     | **app1-frontend에 쓰기 코드 0건**. 읽는 곳도 `registrationType: 'pre_registered'`의 검색 조건 1곳뿐이다(`src/app/(ats)/ats6/route.ts:121`). **쓰기 측은 external-api** → 논점 7                                                  |
| `temporary_ats_sessions.registrationType`                                  | `prisma/schema.prisma:533`, `idx_company_ats_entry_type`                                                                                                                                                                                                                                      | default `'open'`                                                                                     | 행 단위                                                                                                               | `'open'`(공개 모집) / `'pre_registered'`(사전 등록). **현재 유일한 '지원자 레코드 단위의 입장 방식 플래그'이며, 사용하는 곳은 ATS6뿐**                                                                                                                |
| `job_applicants.client_entry_id`                                           | `prisma/schema.prisma:683`                                                                                                                                                                                                                                                                    | 단독 전역 부분 unique, `VarChar(255)`                                                            | 지원자 1명 × 1모집                                                                                                 | ATS에서 온 값이 들어가는 현역 컬럼                                                                                                                                                                                                               |
| `job_applicants.applicant_id`                                              | `prisma/schema.prisma:679`                                                                                                                                                                                                                                                                    | 4열 unique의 구성 요소                                                                               | 지원자 1명 × 1모집                                                                                                 | **지원자가 화면에서 덮어쓸 수 있다**(위 (d)). 비밀을 두는 그릇으로는 덮어쓰기 경로가 있다                                                                                                                                                         |
| `user_recruitment_flow_sessions`                                           | `prisma/schema.prisma:735-775`                                                                                                                                                                                                                                                                | `(user_id, job_id)`의 partial unique를 migration 측에서 정의(`20260815000000_.../migration.sql:57`) | 지원자 1명 × 1모집                                                                                                 | 총괄 플로의 진행 상태 보관. **비밀 문자열 컬럼이 없다**                                                                                                                                                                                     |
| 기존의 '비밀 URL' 선례                                                     | `job_route_urls.step_access_uid`(`:218`, `@unique` `gen_random_uuid()` `Uuid`) / `seminar_access_uid`(`:1019`, `@unique` `Text`) / `user_company43_entry_management_survey_respondents.respondent_token`(`:845`, `@unique` `VarChar(255)` + `@@unique([companyCode, clientEntryId])` `:859`) | 각 `@unique`                                                                                         | 앞의 2개는 모집·스텝 단위, `respondent_token`은 지원자 1명 × 1모집                                               | 모두 가동 중. `respondent_token`은 '지원자 1명 × 1모집의 고유 토큰 + 기업 스코프가 붙은 복합 unique'를 둘 다 가진 기존 사례                                                                                                                 |

요건 문서 쪽도 `TemporaryAtsSession`을 초대 URL 방식의 그릇으로 지목하고 있다
(`docs/requirements/20260425_part-time-job-pages/agenda/01_authentication.md:53` 「AP 요건의 고유 URL 방식에도 그대로 활용 가능」,
`agenda/06_db-design.md:151`).

#### (f) `stepAccessUid`는 지원자 단위가 아니다

- 정의: `prisma/schema.prisma:218`. 주석 「지원자에게 보이는 URL에 싣는 불투명 식별자(연번 id를 URL에 노출하지 않는다)」(`:217`)
- 소속은 `JobRouteUrl`(`:215`)이며 `@@unique([jobId, order])`(`:240`) → **입도는 '모집 × 플로 스텝'. 같은 모집의 모든 지원자가 같은 값을 쓴다**
- **단독으로는 입장할 수 없다**: `findSessionJobRouteUrlByStepAccessUid`가 세션의 `job_id`를 필수로 요구하고
  `(stepAccessUid, jobId, flowStepType)`으로 대조한다(`src/libs/job-route-urls.server.ts:17-44`)
- 사용 라우트: `/my-page/[stepAccessUid]`, `/chat-interview/[stepId]`, `/personal-info/[stepId]`, `/entry-movie/[stepId]`,
  `/entry-management/survey/[stepAccessUid]`

#### (g) `interview_sessions`는 응모가 아니라 User에 매달린다

`prisma/schema.prisma:280-317`. `userId`(`VarChar(191)`, **필수 FK**)가 주 참조이고, `jobApplicantId`(`BigInt?`, nullable FK,
`ON DELETE SET NULL`, `20260530003506_add_job_applicant_fk_for_ats2_retake`)와 `jobId`(`VarChar(191)?`)는 선택이다.
`atsId` / `atsIntegration` / `clientEntryId`는 비정규화 사본. 지원자 식별에 쓸 수 있는 고유 제약은 없다(`@@index`뿐).

## 논점 2. 모집 단위의 공개 입구(엔트리 코드에 해당)가 존재하는가

**결론**: '누구나 열 수 있는 공개 응모 입구'는 사실상 단 하나 존재한다 = 톱 `/?company_code=X&job_code=Y`.
다만 **키가 '기업 코드 + 모집 코드' 2개**이며, 지향하는 모습의 '엔트리 코드 1개'가 아니다.
엔트리 코드에 해당하는 컬럼 `job_entry_movie_configs.entry_code`(`@unique` `VarChar(50)`)는 DB에 있지만 **`src/` 참조 0건**.
대체 수단으로 `jobs.code`가 전역 unique이고 실제로 `job_code` 단독으로 모집을 찾는 코드도 있지만,
값이 `company2-ap-v3`처럼 사람이 읽을 수 있는 슬러그라 **비밀성은 제로**다. **그릇 있음 + 대체 수단 있음 = 중간 거리.**

### 사실

#### (a) 공개 응모의 입구

- `src/middleware.ts:62-71`의 `authorized` callback: `pathname === '/'` / `'/sign-in'` / `'/loginless'` / `'/try*'` /
  `'/api/*'` / `'/controller/*'`는 **토큰 없이 통과시킨다**
- 톱 화면 `src/components/contents/top/top.tsx`
  - `company_code` / `job_code`를 쿼리에서 읽는다(`:41-42`)
  - `useCompanyJob({companyCode, jobCode})`로 기업·모집의 유효성과 이용 기간을 검증하고, 유효하지 않으면 `/not-found` `/period-before`
    `/period-expired`로 보낸다(`:48-58`, `src/hooks/use-company-job.ts:293-330, 362-366`)
  - 메일 입력 → `registerEmail(username)` → `/verify-email/sent`(`:79-103`). `registerEmail`은 `POST /api/auth/signup`
    (`src/hooks/use-email-registration.hook.ts:73-79`) → 상세는 논점 6
- 같은 형태의 입구가 3개 있다: `src/components/contents/top/top.tsx:30`, `src/components/contents/service2/top/top.tsx:29`,
  `src/components/contents/service1/register/register.tsx:27`
- `/controller/entry`(`src/app/controller/entry/page.tsx`)도 공개 경로지만 `searchParams`를 `EntryController`에 넘길 뿐이다

#### (b) 공개 코드 후보 컬럼

- `Job.code String @unique @db.VarChar(191)` — `prisma/schema.prisma:96`. **전역 unique**(기업 스코프 내 unique가 아니다).
  `@@index([code])` `:156`
- `Job.numericId BigInt?` — `:102`, 주석 「외부 시스템이 채번하는 모집의 숫자 ID」(`:100-101`)
- `Company.code`는 `@unique`가 아니라 `@@unique([id, code])` `:86` + `@@index([code])` `:90`.
  유효 행에 한정한 partial unique index `companies_active_code_key`는 SQL 측에서 관리(`:87-89`의 주석)
- `JobEntryMovieConfig.entryCode`(`:1251`)는 **`src/` 참조 0건**. 같은 모델에는 `isEntry`(`:1264`) / `isOpen`(`:1255`) /
  `openFrom` `openTo`(`:1253-1254`)라는 공개 제어용 컬럼도 이미 있다(→ 그릇의 상세는 논점 1(e))

#### (c) `jobs.code` 값의 성질(추측 가능성 뒷받침 조사)

`prisma/seeds/development/data/jobs.json`은 233건. 앞부분의 값: `company104`, `company69`, `company69-finance`, `company69-it`, `company33`,
`company75`, `company39`, `company39`, `company6`, `company6-choose`, `company40`, `city-company60`, `company76`, `company8`,
`company35`, `company35_v2` … 거의 기업명·서비스명 슬러그이며, UUID가 붙은 것은 1건뿐이다
(`company41-80b4c465-c39e-444f-a641-fd84abea21c1`).

또한 web 측의 신규 발급은 `{companyCode}-{uuid}` 형식(`app1/services/web/src/libs/jobs.server.ts:61-62`).

#### (d) `company_code` / `job_code`의 운반 경로(3단계)

1. **URL 쿼리 → Cookie**: `src/middleware.ts:17-23`의
   `saveQueryParams(['interview_scene', 'interview_url', 'company_code', 'job_code', {callbackUrl…}])`。
   Cookie는 `maxAge` 기본 **30일**, `sameSite: 'lax'`, `httpOnly` 지정 없음(= JS에서 읽을 수 있다), `path: '/'`
   (`src/middleware/save-query.ts:5, 56-63`)
2. **Cookie → JWT**: `src/libs/auth-options.server.ts:324-350`. `trigger === 'signIn'`일 때 Cookie에서 읽어,
   `job_code`에서 **`prisma.job.findUnique({ where: { code: job_code } })`**로 모집을 찾고(`:334-336`) →
   `token.job_id` / `job_interview_limit` / `company_id` / `company_package` / `company_feature_plan`을 싣는다(`:345-349`)
3. **JWT → Session**: 같은 파일 `:513-537`이 `session.user.company_code` / `job_id` / `job_code` / `ats_integration` / `ats_id` /
   `client_entry_id`로 전개

보충:

- ATS 임시 세션의 인계는 같은 파일 `:352-386`. `temp_session_id_<company_code>_<job_code>` Cookie를 JWT 발급 시에 읽고,
  `atsId` / `atsIntegration` / `clientEntryId`를 JWT에 실은 뒤 **임시 세션 행과 Cookie를 삭제**(`:370-380`)
- `job_applicants` 자동 생성은 같은 파일 `:443-484`. `(userId, jobId, deleted:false)`로 검색하고, 없으면
  `applicantId: (token.clientEntryId ?? token.atsId) ?? null, isLoginless: false`로 생성(`:461-468`)
- **matcher 대상 외 경로에서는 1이 동작하지 않는다**: `src/middleware.ts:97-119`에 `/service2` `/ats1` `/ats2` `/ats4` `/ats3`
  `/ats6` `/simple`은 포함되지 않는다(→ 논점 7)
- ATS 전용 Cookie화 `src/middleware/save-ats-query.ts:15-63`이 보는 쿼리는 `ats`와 `compound_id`뿐이며(`:25`),
  `client_entry_id`는 줍지 않는다. 또한 `SERVICE_TYPE !== 'entry'`면 no-op(`:17-20`)

#### (e) 기업·모집 API는 항상 코드 2개를 요구한다

`GET /api/companies/[companyCode]`, `GET /api/companies/[companyCode]/jobs`,
`GET /api/companies/[companyCode]/jobs/[jobCode]`(`src/hooks/use-company-job.ts:157, 201, 254`).
**모집 코드 단독으로 조회하는 공개 API는 없다.** 기간 외 판정은 `period.status` = `before` / `within` / `after`(`:54-59, 313-329`).

#### (f) 엔트리 코드 형식의 URL은 web이 이미 생성하고 있다

`app1/services/web/src/libs/job-entry-movie-configs.server.ts:728-734`가
`{NEXT_PUBLIC_APP_DOMAIN}/entry-movie/ov/{entryCode}`를 생성한다(초대 코드 측과 함께 논점 7에 정리).
비ATS 기업용 지원자 URL은 `{NEXT_PUBLIC_APP_DOMAIN}/?company_code=…&job_code=…`를
`generateJobUrl`로 생성하며, `company.atsIntegration !== null`인 기업에는 표시하지 않는다
(`app1/services/web/src/libs/jobs.ts:13-17`).

## 논점 3. 입장 7개 경로의 차이는 무엇이고, 어디까지 합칠 수 있는가

**결론**: **입구 라우트를 나눈 이유는 사실상 '식별자를 POST body로 받는가 GET 쿼리로 받는가' 한 가지뿐이다.**
동의 화면(`/loginless`)은 이미 범용 하나이며, 경로 차이는 `ats_integration` 쿼리 1개로 흡수돼 있다.
한편 세션 발급 API는 6개(+ simple까지 7개)로 나뉘어 있고, 검색 키·TTL·더미 메일 규칙·User 생성 방법이
모두 미묘하게 다른데, 이는 연동처의 제약이 아니라 경위에 따른 것이다. **입구를 합칠 수 있다는 것은 이미 실증됐다.** ats5(ats5)는
사전 등록 방식의 다른 ATS인데도 전용 입구를 만들지 않고 `/ats6`을 그대로 활용하고 있다. **B를 하나로 합치는 거리는 가깝다.**

### 사실

#### (a) 경로별 비교(`simple`은 PR #5158 브랜치에만 있다. `ats1`은 v1 / v2의 동작이 다르다)

더미 메일 생성 규칙은 경로마다 다르지만, 정전 목록은 **논점 1(b)**에 모았다.

| 축                 | ats1 v1                                                                                                                                                                                           | ats1 v2                                                                                                                                                                                    | ats2                                                                                                                                                                                           | ats4                                                                                                                                                                                                  |
| ------------------ | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 입구 라우트         | `POST /ats1`<br>`(ats)/ats1/route.ts:54`                                                                                                                                                         | `POST /ats1/v2`<br>`(ats)/ats1/v2/route.ts:37`                                                                                                                                            | `POST /ats2`<br>`(ats)/ats2/route.ts:33`                                                                                                                                                      | `POST /ats4`<br>`(ats)/ats4/route.ts:31`                                                                                                                                                          |
| 식별자             | `compound_id`(POST body) + `company_code`/`job_code`(쿼리)<br>`ats1/route.ts:59-64`                                                                                                         | 좌동<br>`ats1/v2/route.ts:41-45`                                                                                                                                                           | `client_entry_id`(POST body) + 임의 `entry_id`(→`atsId`)<br>`ats2/route.ts:36-43`                                                                                                           | `client_entry_id`(POST body)<br>`ats4/route.ts:35-39`                                                                                                                                               |
| 임시 세션     | **발급하지만 인증에는 미사용**. DB `expiresAt`=30일 / Cookie 30일(`SESSION_TTL_SECONDS`, `ats1/route.ts:13,32,86`). NextAuth jwt callback에서 소비하며 **DELETE**(`auth-options.server.ts:359-380`) | **인증에 필수**(Cookie 없음 → API 401, `api/ats/ats1/.../route.ts:47-48`). DB 30분 / Cookie 30분 / `status:'issued'`                                                                          | **인증에 필수**(401: `api/ats/ats2/.../route.ts:41-42`). DB 30분 / Cookie 30분                                                                                                                 | **인증에 필수**(401: `api/ats/ats4/.../route.ts:37-38`). DB 30분 / Cookie 30분                                                                                                                        |
| 사전 등록           | 불필요                                                                                                                                                                                               | 불필요                                                                                                                                                                                        | 불필요                                                                                                                                                                                            | 불필요                                                                                                                                                                                                      |
| 세션 발급 API | **없음**(NextAuth cognito). 동의 기록은 `auth-options.server.ts:477`                                                                                                                              | `POST /api/ats/ats1/loginless/session`. JobApplicant 검색 = `{applicantId, deleted:false}`(**userId/jobId 없음 = 기업 횡단**, `:168-176`). 없으면 `user.create`(upsert가 아님, `:112`) | `POST /api/ats/ats2/loginless/session`. User = `upsert(email)`(`:93`). JobApplicant = `findFirst({userId, jobId, deleted:false})`(`:120-121`) + `clientEntryId`를 reconcile(`:107-115`) | `POST /api/ats/ats4/loginless/session`. User = `upsert(email)`(`:79`). JobApplicant = `findFirst({userId, jobId, applicantId, deleted:false})`(`:87-89`). **`clientEntryId`는 쓰지 않는다**(`:95`) |
| 동의 후 이동 대상     | 동의 화면 없음. `/`(= 메일 등록 화면)로 303(`ats1/route.ts:102`)                                                                                                                                | `/interview-setup/enter-name`(`ats_integration`을 싣지 않으므로 default 취급, `ats1/v2/route.ts:79`)                                                                                      | `/interview-setup/enter-name`                                                                                                                                                                   | `/interview-setup/enter-name`                                                                                                                                                                             |
| Cookie             | `temp_session_id_{cc}_{jc}` / `ats_id_{cc}_{jc}`(httpOnly, 30일)<br>`ats1/route.ts:82-98`                                                                                                       | 같은 이름 2개·30분<br>`ats1/v2/route.ts:60-76`                                                                                                                                                | 같은 이름 2개·30분<br>`ats2/route.ts:59-74`                                                                                                                                                       | 같은 이름 2개·30분<br>`ats4/route.ts:54-69`                                                                                                                                                              |

| 축                 | ats3                                                                                                                                                                                                                                           | ats6                                                                                                                                                                                                                                                                                                                                                                         | service2                                                                                                                                                                                         | simple(PR #5158)                                                                                                                                                                                                                            |
| ------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 입구 라우트         | **주 경로: 입구 라우트 없음**. `GET /loginless?…&client_entry_id=…&ats_integration=ats3`의 직접 링크(`docs/ats/ats3/qa-check-guide.md:23`, `integration-check-guide.md:44`)<br>부 경로(테스트 도구 전용): `POST /ats3`(`(ats)/ats3/route.ts:48`) | `POST /ats6`(`(ats)/ats6/route.ts:21`. GET 핸들러 없음 = 405)                                                                                                                                                                                                                                                                                                               | `GET /service2`(`(service2)/service2/route.ts:39`)                                                                                                                                             | `GET /simple`(`(ats)/simple/route.ts:10`)                                                                                                                                                                                                   |
| 식별자             | `client_entry_id`(주 경로 = 쿼리 / 부 경로 = POST body, `ats3/route.ts:58`). 부 경로도 쿼리에 다시 설정(`:100`)                                                                                                                                 | `client_entry_id`(POST body, `ats6/route.ts:31`). `/loginless`에는 쿼리로 옮겨 싣는다(`:94`)                                                                                                                                                                                                                                                                               | `client_entry_id`(쿼리, `:41`). `company_code`/`job_code`는 **받지 않고 상수 `'service2'`로 고정**(`:8-9`)                                                                                   | `client_entry_id`(쿼리, `:15`). 255자 초과는 `/not-found`(`:25-28`)                                                                                                                                                                     |
| 임시 세션     | **인증에는 불필요**(API가 body의 `clientEntryId`만 본다, `api/ats/ats3/.../route.ts:14-17,110`). 부 경로에서는 발급하지만 **DB 30일 × Cookie 30분으로 불일치**(`ats3/route.ts:26` vs `:80`)                                                     | **신규 발급하지 않는다**. 기존 `pre_registered` 행을 찾아 `status:'accessed'` / `consumedAt`으로 갱신(`:116-165`). **인증에는 불필요**(`api/ats/ats6/.../route.ts:14-17,109`)                                                                                                                                                                                                     | **인증에 필수**(Cookie 없음 → API 401, `api/(service2)/.../route.ts:44-45`). 매번 신규 발급(`:61-64`). DB 30분 / Cookie `temp_session_id_service2` 30분                                            | **발급하지 않는다**(DB 행도 Cookie도 없음. `simple/route.ts:6-8`에 명시)                                                                                                                                                                         |
| 사전 등록           | 불필요                                                                                                                                                                                                                                          | **입구에서는 필수**. `{companyCode, jobCode, compoundId, registrationType:'pre_registered', atsIntegration:'ats6'}`를 검색(`:116-124`) + `expiresAt`과 `UsagePeriod`를 검사(`:131-154`). 없으면 `jobApplicant.findFirst({applicantId})`(**기업/모집 스코프 없음**, `:50-54`)로 fallback, 그것도 없으면 `/not-found`. **세션 발급 API 측에서는 일절 검사하지 않는다** | 불필요. 다만 동일 `compoundId`의 `status:'consumed'` 행 유무로 첫 방문 / 재방문을 판정(`:52-59`)                                                                                                      | 불필요                                                                                                                                                                                                                                          |
| 세션 발급 API | `POST /api/ats/ats3/loginless/session`. User = `upsert(email)`(`:49`). JobApplicant = `findFirst({userId, jobId, deleted:false})` + `clientEntryId` reconcile(ats2와 같은 형태, `:63-105`)                                                      | `POST /api/ats/ats6/loginless/session`. User = `upsert(email)`(`:49`). JobApplicant = `findFirst({userId, jobId, applicantId, deleted:false})`(`:62-63`). `clientEntryId`는 쓰지 않는다(`:71-78`)                                                                                                                                                                         | `POST /api/service2/loginless/session`. **JobApplicant를 만들지 않는다**(`:132-134`). `SERVICE_TYPE !== 'service2'`면 404(`:105-107`). **`insertConsentRecordOf`를 호출하지 않는다**(다른 5개는 호출) | `POST /api/ats/simple/loginless/session`. `findJobOrError(companyCode, jobCode)`(**유일하게 companyCode와 `deleted:false`로 좁힌다**, `libs/jobs.server.ts:18-21`). 공유 헬퍼 `findOrCreateLoginlessUser` / `findOrCreateLoginlessJobApplicant` |
| 동의 후 이동 대상     | `/interview-setup/enter-name-loginless`(prefill 없는 전용, `get-enter-name-path.ts:7`)                                                                                                                                                       | `/interview-setup/enter-name`                                                                                                                                                                                                                                                                                                                                               | `/service2/enter-name`(`service2/loginless-entry.tsx:27` / `auto-entry.hook.ts:27`)                                                                                                             | `/interview-setup/enter-name-loginless`                                                                                                                                                                                                       |
| Cookie             | 주 경로: 입구에서는 발급 없음. 부 경로: `temp_session_id_{cc}_{jc}` / `ats_id_{cc}_{jc}`(httpOnly, 30분, `ats3/route.ts:76-92`)                                                                                                                    | `temp_session_id_{cc}_{jc}`(사전 등록 행을 찾은 경우만) / `ats_id_{cc}_{jc}`(항상), 모두 httpOnly 30분(`:70-87`)                                                                                                                                                                                                                                               | `temp_session_id_service2`(httpOnly 30분, `:66-72`) / `__csrf`(httpOnly:false, secure, sameSite lax, **maxAge 없음**, `:77-84`) / `service2_id`는 **주석 처리**(`:86-94`)               | **없음**                                                                                                                                                                                                                                      |

공통 부분:

- 동의 화면은 `/loginless`(`(entry)/loginless/page.tsx` → `contents/loginless-entry`)가 범용 하나.
  service2만 별도 구현(`(service2)/service2/loginless/page.tsx` → `contents/service2/loginless-entry`)
- 세션 토큰은 전 경로가 `createSessionToken`(`src/libs/session-token.ts:35`, HS256 / 기본 30분) → `signIn('loginless', …)`
- service2의 토큰은 `companyCode` / `jobCode` / `jobId`가 모두 `null`(`api/(service2)/.../route.ts:145-152`)
- `TemporaryAtsSession` 뒷정리가 3가지: loginless 계열 API는 `status:'consumed'`로 UPDATE(행은 남긴다) /
  ATS6 입구는 `status:'accessed'` / ats1 v1 경로(NextAuth jwt)는 **DELETE**(`auth-options.server.ts:375`)
- ats1 v1만은 loginless가 아니라 **Cognito 메일 로그인 필수**이며, `TemporaryAtsSession`은 인증이 아니라
  'ATS 메타데이터 전달'에만 쓰인다(`auth-options.server.ts:352-386`)

#### (b) 본질적인 차이(연동처의 제약에서 오는 것)

1. **식별자를 POST body로 받는가 GET 쿼리로 받는가.**
   `docs/ats/ats4/requirements/20260618_ats4-inbound-loginless-design.md:22-26`이
   **안 A(ATS3형·GET 직접 링크 + `loginless/session`이 body에서 `client_entry_id` 취득)**와
   **안 B(POST 입구 + 임시 세션 + 범용 `/loginless`)**를 명시적으로 대비하고, 안 B를 채택한 이유를
   「`client_entry_id`를 서버 측에서 주입해 POST하므로 원본 ID가 클릭 URL에 노출되지 않는다」고 설명.
   그리고 「**상대 측이 POST 중계가 불가능해 GET 링크 배포만 가능한 경우에는 안 A로 전환 가능(ATS3에서 실적·추가 비용 작음)**」이라고 쓰고 있다.
   → **임시 세션을 인증에 쓸 수 있는지는 이 선택으로 기계적으로 정해진다. 또한 안 A / 안 B는 상호 전환이 가능하다고 명기돼 있다.**
2. **식별자의 파라미터 이름.** `compound_id`(ats1) 또는 `client_entry_id`(그 외 전부). ATS 측 사양으로 정해지지만,
   대응표는 이미 `ATS_PARAM_MAPPING.identifierKey`(`src/types/ats-integration.ts:47-73`)에 모여 있다.
3. **사전 등록이 필요한 것은 ATS6 계열(ATS6 / ats5)뿐.** ATS6은 app1 external-api의
   `POST /api/v1/oauths/job_candidates`가 응시 URL을 발급하는 Pull형이며, 그 발급 시에
   `registration_type='pre_registered'` / `status='issued'` 행이 만들어진다(`docs/ats/ats6/ats6-test.html:456-462`).
   **ats5(ats5)는 사전 등록 방식이지만 전용 입구 라우트가 없고 `/ats6`을 그대로 활용하고 있다**
   (`docs/ats/ats5/ats5-test.html:510, 514-515` 「응시 입구 `/ats5`는 존재하지 않으므로 ATS6의 입구를 사용합니다」,
   `docs/ats/ats5/README.md:5`). → **'ATS가 늘어도 입구는 늘지 않아도 된다'는 것의 실증.**
4. **POST 전용 입구는 SMS 발송과 양립하지 않는다(= 지금 곤란을 겪는 제약).** ats5는 등록 알림과 응시 URL을 SMS·메일로 보내는 것이 전제인데,
   `interview_url`은 POST 전용 라우트용이라 「**SMS 본문(140자)에도 들어가지 않습니다**」라고 명기돼 있다
   (`docs/ats/ats5/ats5-test.html:501-502`. 설계 검토는 `company1/app1` PR #2324).
   POST 입구를 요구하는 것은 연동처의 제약이지만, **짧은 GET URL을 배포하고 싶다는 요구와 정면으로 충돌한다**.
5. **service2에는 기업·모집 개념이 없다.** 송객 경로이지 모집 단위가 아니므로 `company_code`/`job_code`를 받을 수 없어 상수로 고정하고,
   토큰의 company/job도 null. JobApplicant를 만들지 않는 것(= 동의 기록도 남지 않는 것)은 이 귀결이다.

#### (c) 역사적 경위에 따른 차이(맞춰도 연동처에 영향이 없는 것)

1. **TTL이 제각각이다.** DB `expiresAt`은 30분(ats2 / ats4 / ats1 v2 / service2)과 30일(ats1 v1 / ats3).
   Cookie `maxAge`는 30분(ats1 v1 외 전부). **ats3은 DB 30일 × Cookie 30분으로 불일치**.
   ats1 v1만 상수 `SESSION_TTL_SECONDS`로 둘을 맞추고 이유를 주석으로 남겼지만(`ats1/route.ts:9-13`), 다른 5개는 리터럴 직접 기입.
2. **JobApplicant 검색 키가 3종류.** 목적은 모두 '같은 후보자 ID면 같은 응모를 재사용한다'인데,
   `{userId, jobId, deleted:false}` + `clientEntryId` reconcile(ats2 / ats3 / simple),
   `{userId, jobId, applicantId, deleted:false}`(ats4 / ats6),
   `{applicantId, deleted:false}`(**userId/jobId 없음 = 전 기업 횡단**. ats1 v2)로 갈린다.
3. **Job을 찾을 때 companyCode를 보지 않는다.** 기존 5개는 모두 `prisma.job.findUnique({ where: { code: jobCode } })`
   (`deleted`도 보지 않는다). simple(PR #5158)만 `findJobOrError(companyCode, jobCode)`.
4. **더미 메일 규칙이 ats1 v2만 다르다**(→ 논점 1(b)). 동일 `compound_id`의 수렴은 메일이 아니라 JobApplicant 검색에 의존한다.
5. **User 생성이 create인가 upsert인가.** ats1 v2만 `prisma.user.create`(`:112`)라 병렬 요청의 unique 충돌을 흡수하지 않는다.
6. **동의 기록 유무.** service2만 `insertConsentRecordOf`를 호출하지 않는다.
7. **Prisma 클라이언트 취급.** ats6 / ats3 / ats1 / ats1 v2의 입구는 `new PrismaClient()`를 모듈 스코프에서 생성하고,
   ats2 / ats4 / service2는 공유 `@/libs/prisma`.
8. **주석과 구현의 괴리.** `api/ats/ats6/loginless/session/route.ts:15`는 「ATS6은… **GET 직접 링크**로 이동하므로」라고 쓰지만,
   `(ats)/ats6/route.ts:21`은 POST만 있다(GET 없음 = 405). ats3판 주석(`api/ats/ats3/.../route.ts:15`)을 복사한 것.
9. **`ats_id_*` Cookie를 service2만 발급하지 않는다**(`service2/route.ts:86-94`에서 주석 처리,
   「action-log의 consumer 구현과 같은 시점에 활성화」).
10. **동의 후 이동 대상의 분기 기준이 실태와 어긋나 있다.** `enter-name-loginless`(prefill 없음)로 보내는 것은 ats3(+ simple)뿐이다
    (`get-enter-name-path.ts:6-8`). 그러나 prefill 유출의 원인은 '더미 메일에서 온 Redis 키로 이전 응시자의 이름을 조회하는' 구조이며
    (`use-enter-name-loginless-form.hook.ts:26, 49-50`의 `hashEmail(session.user.email)`), ats2 / ats4 / ats6 / service2에서도 같다.
    `docs/ats/ats3/requirements/20260622_loginless-prefill-pii-design.md`는 '다른 ATS로의 확대'를 명시적으로 비목표로 두고 있어,
    **1차 대응이 ats3에 한정된 채로 남아 있다**.
11. **`/loginless`의 임시 세션 Cookie 검사가 비활성화된 채로 있다.** `loginless-entry.tsx:46-60`의 `hasCookie`는 산출만 될 뿐,
    리다이렉트는 `// # TODO`로 주석 처리(`:53-57`). POST 입구 계열(ats2 / ats4 / ats1 v2)은 API 측에서 401이 되지만,
    **ats3 / ats6 / simple은 API 측에도 임시 세션 검사가 없으므로, `/loginless?...&ats_integration=ats3|ats6|simple&client_entry_id=…`
    를 직접 호출하면 누구나 입장할 수 있다**. ATS6의 사전 등록 확인도 입구 라우트에만 있어 마찬가지로 우회할 수 있다(실기 미검증 → 부록).
12. **ats1 v2가 `ats_integration`을 쿼리에 싣지 않는다**(`ats1/v2/route.ts:79`는 원래 쿼리를 그대로 전달).
    그 결과 `loginless-entry.tsx:28`의 `DEFAULT_LOGINLESS_SESSION_ENDPOINT`(= ats1)로의 fallback에 의존한다.
13. **ats1 v1이 남아 있다.** `docs/requirements/20251108_loginless-ai-interview.md:190`
    「기존 플로: `/ats1?company_code=XXX&job_code=YYY`(기존 그대로, `status: null`로 동작)」.
    v1→v2 전환은 ATS 측의 POST 대상 URL 교체뿐이므로, 코드상의 차이는 이행이 미완료라는 잔재다.
14. **`ATS_PARAM_MAPPING`은 ats1 외에는 효과가 없는 장식이 돼 있다.** 이 표를 읽는 것은 `src/utils/ats-integration.ts:36`뿐이고,
    호출부 `extractAtsInfoFromQuery`는 `validateAtsType`(`:21-23`)이 `'ats1'`만 통과시키므로,
    ats2 / ats6 / ats3 / ats4 / simple의 `identifierKey`는 **한 번도 참조되지 않는다**. 각 입구는 파라미터 이름을 리터럴로 직접 쓴다.
15. **`temp_session_id` Cookie의 명명이 2계통.** `temp_session_id_{companyCode}_{jobCode}`(ATS 5개)와
    `temp_session_id_service2`(service2).

#### (d) 입장과 직접 관계없는 주변 결정

- ats4은 **리포트 열람의 로그인리스 방식을 미채택**하고, 당분간 app0 로그인으로 열람하기로 결정했다
  (`docs/ats/ats4/requirements/20260618_ats4-inbound-loginless-design.md:20`,
  `docs/ats/ats4/requirements/20260616_ats4-ai-interview-integration.md:51, 103, 157, 177`).
  이유는 「ats4 계정 보유자는 누구나 열람할 수 있게 되어 세밀한 권한 제어가 불가능하다」, 「로그인을 줄이는 이점도 적다(어느 한쪽 계정은 필요하다)」.
  → **로그인리스화의 대상은 지원자 입장에 한정되며, 기업 측 리포트 열람은 명시적으로 대상 외로 결론이 났다.**

## 논점 4. 본인 여부는 무엇으로 담보되는가

**결론**: **'입력된 메일 주소를 알려진 값과 대조하는' 처리는 리포지터리 안에 한 곳도 없다.**
지원자 본인의 실제 메일을 보유하는 입장 경로도 `/sign-in`(Cognito) 외에는 존재하지 않는다. 로그인리스 7개 경로의 본인 여부는
모두 '식별자의 비밀성'으로 일원화돼 있고, 그중 ats3 / ats6 / simple 3개 경로는 식별자가 URL 쿼리에 노출되며
세션 발급 API도 body의 식별자를 검증하지 않으므로, 식별자를 아는 사람은 누구나 입장할 수 있다.
**지향하는 모습의 B-1(메일 대조)을 실현할 재료가 현재 제로 = 멀다.**

### 사실

#### (a) 경로별 본인 확인 요소

`users.email`에 들어가는 값의 목록은 **논점 1(b)**. 여기서는 그 값이 본인 여부의 담보가 되는지를 본다.

| 경로                       | 실제 메일인가                              | 입장 시 '본인'을 확인하는 요소                                                                                                                 |
| -------------------------- | ----------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------- |
| ats1 v1(`/ats1` → `/`) | **실제**                                  | Cognito(초대 메일의 임시 비밀번호 수령). ATS에서의 POST + temp session Cookie는 **메타데이터 전달**뿐                                       |
| ats1 v2                   | 더미(body 지정 시에만 실제 값이 될 수 있다) | temp session Cookie(uuid·30분) + ATS에서의 POST. **재방문의 동일성은 email이 아니라 `job_applicant.applicant_id`의 전건 검색**(기업 스코프 없음) |
| ats2                      | 더미                                    | temp session Cookie(30분) + `client_entry_id`의 비밀성. `entry_id`는 임의로 받으며 검증에 쓰지 않는다                                                    |
| ats4                   | 더미                                    | temp session Cookie(30분) + `client_entry_id`의 비밀성                                                                                           |
| ats3                        | 더미                                    | **`client_entry_id`의 비밀성뿐**(Cookie에 의존하지 않음·URL 쿼리에 노출)                                                                              |
| ats6                        | 더미                                    | **`client_entry_id`의 비밀성뿐**(입구에서는 사전 등록 행을 확인하지만 세션 API는 확인하지 않음·URL 쿼리에 노출)                                      |
| service2                   | 더미                                    | temp session Cookie(`temp_session_id_service2`·30분). JobApplicant는 만들지 않는다                                                                   |
| simple(미머지)         | 더미                                    | **`client_entry_id`의 비밀성뿐**(temp session을 일절 발급하지 않는 설계·URL 쿼리에 노출)                                                          |
| Cognito(`/sign-in`)      | **실제**                                  | 비밀번호(+ 초대 메일 수령). **알려진 지원자 메일과의 대조는 없다**                                                                               |
| trial(`/try`)            | 더미                                    | **없음**(서명 없는 Cookie 1개)                                                                                                                   |

동의(이용 약관·개인정보)는 모든 로그인리스 경로에서 'body에 true가 들어 있는지'만 본다.
본인 확인 요소는 아니지만 입장의 필수 조건이다(`loginless-entry.tsx:96-101`, `src/libs/service2/loginless.ts:17-23`).

#### (b) 대조가 없다는 근거

`prisma.user`를 email로 조회하는 곳은 모두 6곳이며, 전부 '더미 email을 키로 한 upsert / findUnique' 또는
'Cognito가 발급한 email로 find or create'이지, 알려진 지원자 메일과의 일치 확인이 아니다.

- `src/app/api/auth/signup/route.ts:58, 103`(존재 확인)
- `src/app/api/trial/anonymous-id/route.ts:22`(트라이얼 upsert)
- 로그인리스 5개 경로의 upsert(→ 논점 1(b)의 참조)
- `src/libs/auth-options.server.ts:422`(Cognito 신규 판정), `:516`(session callback에서 `token.email`로 User를 다시 조회)

Cognito 경로가 담보하는 것은 '그 메일함을 수신할 수 있다'는 것이지, 기업이 미리 가진 지원자 메일과의 대조가 아니다
(`src/libs/auth-options.server.ts:114-161`, `src/app/api/auth/signup/route.ts:57-124`).

#### (c) 식별자의 비밀성은 어떻게 깨지는가

- **temp session Cookie를 요구하는 경로**(ats1 v2 / ats2 / ats4 / service2)
  … 세션 발급 API가 `temp_session_id*` Cookie를 필수로 하며, DB 행의 companyCode / jobCode / expiresAt / atsIntegration을
  검증한다. Cookie 값은 uuid v4·httpOnly. ATS에서의 POST를 거치지 않으면 Cookie가 없으므로 식별자만으로는 입장할 수 없다
  （`api/ats/ats1/.../route.ts:38-83`、`ats2/.../route.ts:32-74`、`ats4/.../route.ts:29-63`、`service2/.../route.ts:38-74`）。
- **temp session Cookie를 요구하지 않는 경로**(ats3 / ats6 / simple)
  … `POST /api/ats/{ats3,ats6,simple}/loginless/session`은 body의 `clientEntryId`를 그대로 믿는다
  (`ats3/.../route.ts:14-30, 107-125`, `ats6/.../route.ts:14-30, 92-110`, branch `simple/.../route.ts:17-31`).
  입구 route가 `client_entry_id`를 **리다이렉트 대상의 쿼리에 싣기** 때문에 값이 브라우저의 URL·이력·Referer에 남는다
  (`(ats)/ats3/route.ts:98-101`, `(ats)/ats6/route.ts:92-95`, branch `(ats)/simple/route.ts:30-33`).
  ats6의 입구는 사전 등록 행의 존재를 확인하지만, 세션 발급 API 측에는 그 확인이 없다
  (= 입구를 거치지 않고 API를 직접 호출하면 사전 등록 없이도 User가 만들어진다).
- **ats1만 body의 `email`을 검증 없이 받아들인다**
  … `POST /api/ats/ats1/loginless/session`은 body에 `email`이 있으면 그것을 `users.email`로 채택한다
  (`:137` → `:182` → `:109`). 현행 호출부 `loginless-entry.tsx`는 `email`을 보내지 않으므로 통상 플로에서는 uuid 더미지만,
  **'임의의 실제 메일로 User 행을 만들 수 있는 API 면'이 열려 있다**. 기존 User와 같은 메일이면 `prisma.user.create`가
  unique 위반으로 500(`:112-119`. upsert가 아니다).

#### (d) 익명 트라이얼(`/try`)의 검증 상황

- Cookie 발급: `src/middleware/trial-anonymous-id.ts:9-38` — `/try` 하위만. uuid v4, httpOnly, **서명 없음**, maxAge 1년
- 세션 합성: `src/libs/get-trial-session.ts:9-39` — Cookie 값을 읽어, **서명 검증도 DB 조회도 하지 않고**
  `Session`(`user.id = <cookie값>`, `user.email = <cookie값>@trial.com`, `isTrial: true`)을 반환한다
- 실제 User 행 생성: `src/app/api/trial/anonymous-id/route.ts:20-31` — `id: anonymousId`를 명시해 `users`에 upsert.
  즉 **Cookie의 값 = `users.id`**
- 합성 세션을 인증으로 받아들이는 곳:
  - `src/app/api/users/[userId]/route.ts:11-13`(`const session = loginSession || trialSession`) + `:35`(`userId !== session.user?.id`뿐)
    → `nameKanji` / `nameKana` / `university` / `birthDate` / `graduationYear`를 갱신한다
  - `src/app/api/(ai-backend)/ai-backend/[...path]/route.ts:44-48`, `ai-backend-video/[...path]/route.ts:45`,
    `ai-backend-generate/[...path]/route.ts:45` — 실제 세션이 없을 때 trial 세션으로 인가를 통과시키고 이후를 ai-backend로 프록시
  - `authGuard`는 `/api/*`를 public으로 취급하므로(`src/middleware/auth-guard.ts:56-59`), 가드는 각 route 안의 판정뿐이다
- **합성 세션은 `/try`로 스코프가 한정돼 있지 않다**(`getServerTrialSession()`은 경로를 보지 않는다)
- 귀결(코드에서 도출. 실기 미검증 → 부록): `anonymous_user_id=<타인의 users.id>`를 보내면 `session.user.id`가 그 id가 되어
  `/api/users/[userId]`의 self 체크를 통과한다. CSRF는 Double Submit Cookie(`__csrf`)이므로,
  브라우저 밖의 클라이언트는 cookie/header를 직접 맞출 수 있다

#### (e) 세션 페이로드가 운반하는 키

- `src/libs/session-token.ts:13-33` — `SessionTokenPayload` = `userId` / `providerAccountId` / `provider` /
  `companyCode` / `jobCode` / `jobId`(모두 null 가능) / `atsIntegration?` / `atsId?` / `clientEntryId?` / `consents`.
  **`job_applicants.id`는 실리지 않는다.** 서명은 HS256 + `NEXTAUTH_SECRET`, 기본 30분(`:35-41`)
- `src/libs/auth-options.server.ts:244-278`(loginless provider의 `authorize`) — `verifySessionToken` →
  `prisma.user.findUnique({ where: { id: payload.userId } })` → `id` / `email` / `name`과 ATS 계열 필드를 반환한다
- 같은 파일 `:396-412`(jwt callback의 loginless 분기) — `provider: 'loginless'`, `loginless: true`, `atsId`, `atsIntegration`,
  `clientEntryId`, `company_code`, `job_id`, `job_code`를 싣는다
- 같은 파일 `:513-538`(session callback) — **`token.email`로 `users`를 다시 조회해** `session.user.id`를 DB의 id로 채운다.
  `job_applicant_id`는 세션에 존재하지 않는다
- `src/libs/get-trial-session.ts:20-38` — 트라이얼은 `Session`을 직접 조립할 뿐이며 `company_code` / `job_code` /
  `ats_*`는 `undefined`, `isTrial: true`를 세운다

## 논점 5. 메일 생략 판정은 어디에 있는가

**결론**: **'메일 주소를 입력시키지 않는다'는 판정은 경로 자체에만 존재한다.**
`/loginless`(및 `/service2/loginless` / `/service2/auto-entry`)에 도달하면 메일을 일절 입력시키지 않는다는 것뿐이며,
DB 컬럼·설정값·쿼리 파라미터에 의한 분기는 **0건**. `skip_email_login`에 해당하는 구현도 **0건**이다
(문자열은 `docs/design/applicant-entry-authentication.md:52`와 PR #4109의 목 `skipEmailLogin: false`에만 존재한다).
설정값을 둘 그릇은 모집 단위·지원자 단위 모두 이미 있다. **B-3을 설정값화하는 거리는 그릇이 있는 만큼 가깝다.**

### 사실

#### (a) 동의 화면은 메일을 한 번도 입력시키지 않는다

- `src/components/contents/loginless-entry/loginless-entry.tsx`에 `<input` / `Input` / `TextInput`은 **0건**.
  폼은 submit 버튼 1개뿐(`:154-160`)
- 「메일 주소」라는 문자열은 `:152`의 `{/* 메일 주소 등록 영역 */}`이라는 주석뿐.
  마찬가지로 `:166`에 `{/* Google 로그인 버튼 */}`이 있지만 Google 버튼도 존재하지 않는다.
  **과거에 메일 입력란이 있었던 흔적인 주석만 남아 있다**
- service2판도 동일한 구조(`service2/loginless-entry.tsx:54`에 주석만, input 0건)

#### (b) 메일을 입력시키는 경로

- `/`(`contents/top/top.tsx:79-103`): 메일 입력 → `registerEmail` → `/verify-email/sent`.
  **`/ats1`(v1)의 리다이렉트 대상이 여기**(`ats1/route.ts:102`)
- `/sign-in`(`app/sign-in/page.tsx` → `contents/sign-in` / `service1/sign-in` / `service2/sign-in`): Cognito
- 그 밖에 `contents/service1/register`, `contents/forgot-password`, `contents/email-action-confirmation`,
  `contents/recruitment-flow/personal-info`(지원자 정보 입력의 한 항목)
- **ATS 7개 경로 중 메일이 필수인 것은 ats1 v1뿐**(나머지는 API 측에서 더미 메일을 합성 → 논점 1(b))

#### (c) `ats_integration` 쿼리가 결정하는 것은 메일 외의 2가지뿐

1. 호출하는 세션 발급 API(`loginless-entry.tsx:86-87`의 `LOGINLESS_SESSION_ENDPOINTS`)
2. 동의 후 이동 대상(`src/libs/ats/get-enter-name-path.ts:6-11`)

메일 입력 유무에는 일절 관여하지 않는다.

#### (d) `/loginless`는 공개 라우트이며 검사가 작동하지 않는다

- middleware의 `authorized`에서 `/loginless`는 public(`src/middleware.ts:64-72`), `authGuard`에서도 public
  (`src/middleware/auth-guard.ts:58-59`). matcher에는 포함된다(`src/middleware.ts:102`)
- 입구 라우트(`/ats6` `/ats2` `/ats4` `/ats3` `/ats1` `/ats1/v2` `/service2` `/simple`)는 **matcher에 일절 포함되지 않는다**
  (`src/middleware.ts:97-119`) → 논점 7
- `/loginless` 측의 임시 세션 Cookie 검사는 주석 처리, ats3 / ats6 / simple의 API에도 검사가 없다(→ 논점 3(c)-11)

#### (e) 모집 단위의 그릇

- `Job`(`prisma/schema.prisma:94-159`)의 설정 계열 컬럼은 boolean/문자열의 나열: `isActive` `showPeriod` `allowQueryOverride`
  `enableSmartphoneSupport` `enableTutorial` `enableAgenda` `interviewScene` `interviewUrl` `interviewEndUrl`
  `interviewSetupUrl` `applicantIdLabel` `jobRoutePatternType` `interviewLimit`。
  **`skip_email_login`을 같은 형태로 추가할 자리는 있다**
- JSON 백은 `JobInterviewConfig.interviewSettings Json?`(`:962`)뿐이지만,
  **app1-frontend에서는 일절 참조되지 않는다**(grep 0건)
- 클라이언트에 전달되는 모집 설정은 모집 상세 API의 화이트리스트로 한정된다
  (`src/app/api/companies/[companyCode]/jobs/[jobCode]/route.ts:69-92`. 현재: `interviewScene` `interviewUrl`
  `interviewEndUrl` `interviewSetupUrl` `allowQueryOverride` `interviewLimit` `enableSmartphoneSupport` `applicantIdLabel`
  `jobRoutePatternType` `showPeriod` + `usagePeriod`). **열을 추가해도 여기에 넣지 않으면 화면에 도달하지 않는다**
- 기업 단위는 `Company`(`:62-92`)에 `atsIntegration` `atsWebhookUrl` `iframeApprovedDomain`
  `enableCandidateAdditionalInfo` `enableCandidateFreeArea` `featurePlan` `companyPackage` `agendaVersion` `isActive`
- `src/types/company-feature-settings.ts`는 web에서 복사한 것으로 현재 `CompanyPackage`(`'company43_package'`) 1개뿐(전체 10행).
  `src/types/company-feature-plan.ts`는 `standard | light`. **'기업 설정형' 그릇은 있지만 거의 비어 있다**

#### (f) 지원자 단위의 그릇

- **`TemporaryAtsSession.registrationType`(`'open'` / `'pre_registered'`)이 현재 유일한 지원자 레코드 단위의 입장 방식 플래그**이며,
  사용하는 곳은 ATS6뿐(→ 논점 1(e))
- `JobApplicant`에는 `applicantId` / `clientEntryId` / `isLoginless`가 있지만 **설정값은 갖지 않는다**
- `UserEntryMovieSession.invitationCode`는 열만 있고 항상 NULL(→ 논점 1(e), 논점 7)

#### (g) 설정 해석 구조

- **`ConfigResolver`는 app1-frontend에 존재하지 않는다.** grep의 히트는 `docs/work/bug/*.md` 안의
  app1-ai-backend(`interview_config_resolver.py`)에 관한 기술뿐이며, 입장 플로와는 무관
- **`useRedis`는 입장(인증) 플로에서는 사용되지 않는다.** 사용되는 것은 동의 후의 `interview-setup` 계열 화면
  (`enter-name*` 폼, device check, interviewer 선택, interview history)
- 다만 `useRedis`의 키가 입장 방식에 의존한다: `hashEmail(session?.user?.email ?? '')`를 prefix로 쓴다
  (`use-enter-name-loginless-form.hook.ts:26, 49-50`). loginless 경로에서는 `session.user.email`이 더미 메일 = 후보자 ID에서 온 값이므로,
  **후보자 ID를 추측할 수 있으면 이전 응시자의 이름·가나를 prefill로 읽을 수 있었다**(→ 논점 3(c)-10)
- 모집 설정의 해석은 React Query의 수동 캐시(`src/hooks/use-company-job.ts:136-290`, `staleTime` 24시간,
  키에 `VERSION.MASTER`)이며, Redis도 ConfigResolver도 거치지 않는다

## 논점 6. 공개 응모+인증 메일의 동선(A)이 존재하는가

**결론**: **매직 링크(초대 코드가 붙은 URL을 메일로 배포)의 기반은 존재하지 않는다.**
메일 발송 기반은 2계통이 있지만, SES로 보내는 것은 '기존 사용자 알림' 템플릿 1개뿐이고,
신규 등록·재발송은 모두 **Cognito의 초대 메일**(문면과 임시 비밀번호는 Cognito 측). 앱은 토큰도 URL도 만들지 않는다.
PR #4109(`origin/feature/entry-movie`)의 `/ov` `/ovsi` `/v`는 UI와 mock뿐이며,
**인증 메일 발송·초대 코드 생성·세션 확립 3가지가 모두 부재**(mock조차 아니다). **A-1 / A-2 모두 멀다.**

### 사실

#### (a) SES 클라이언트의 내용

`src/libs/aws/ses-client.ts`

- `sendTemplatedEmail({to, templateName, templateData})` — SES의 `SendTemplatedEmailCommand`를 호출하는 범용 함수(`:38-82`).
  발신처는 상수 `AWS_SES_SENDER_EMAIL = 'ai_interview_contact@company1.jp'`(`:28`)
- **템플릿을 지정해 호출하는 공개 함수는 1개뿐**: `sendExistingUserEmail({email})`(`:87-109`).
  템플릿 이름은 환경 변수 `AWS_SES_EXISTING_USER_TEMPLATE`(`:89`), `templateData`는 `{ email }`뿐(`:102-104`)
- 호출부는 `src/app/api/auth/signup/route.ts:68`(기존 사용자 검출 시)과 `:113`(DB/Cognito 불일치 복구 시) 2곳뿐
- → **SES로 보내는 메일은 '기존 사용자 알림' 1종류. 초대·인증·매직 링크용 템플릿은 없다**

#### (b) `/api/auth/signup`의 플로

`src/app/api/auth/signup/route.ts`

1. `POST { username }`(= 메일 주소)을 받는다(`:50`)
2. `prisma.user.findUnique({where: {email: username}})`로 기존 여부 판정(`:57-59`)
3. **기존이면** `sendExistingUserEmail({email})`(SES) → 200(`:63-79`)
4. **신규면** 16자 임시 비밀번호를 생성하고(`:10-33`, `Math.random()` 기반) `AdminCreateUserCommand`로
   Cognito에 사용자를 생성(`:84-96`). `email_verified: 'true'`를 붙인다(`:91`)
5. Cognito 생성 후 `prisma.user.create`(`:122-124`). 주석 「**Cognito가 신규 사용자 등록 메일을 자동 발송**」(`:125`)
6. `UsernameExistsException` 시의 DB/Cognito 불일치 복구 있음(`:99-119`)
7. **성공 여부와 관계없이 항상 200을 반환한다**(`:46, :132-141`). 타이밍 공격 대책으로 최소 200ms(`:39-44`)

→ **앱 쪽에서 토큰을 생성하지 않으며, 메일에 실리는 URL도 앱이 조립하지 않는다. 초대 코드를 끼워 넣을 틈이 애초에 없다.**

#### (c) 재발송도 Cognito에 의존

`src/app/api/auth/resend-verification/route.ts:12-17` — `AdminCreateUserCommand`에 `MessageAction: 'RESEND'`,
`DesiredDeliveryMediums: ['EMAIL']`을 붙여 재발송. **이것도 Cognito의 초대 메일 재발송**이며 앱은 코드를 갖지 않는다. 항상 200(`:21, :29`).

#### (d) `/verify-email/*`의 `[token]`은 초대 코드가 아니다

- `src/app/verify-email/sent/page.tsx:6-9` — 「메일 발송 완료」 화면. 재발송 버튼은 `EmailActionConfirmation`을 거쳐
  `reRegisterEmail` → `/api/auth/resend-verification`(`src/components/contents/email-action-confirmation/email-action-confirmation.tsx:21`,
  `src/hooks/use-email-registration.hook.ts:108-114`)
- `src/app/verify-email/[token]/page.tsx:1-5` — **내용은 `<ChangePassword />`뿐. `params`를 받지 않는다**(token을 일절 읽지 않는다)

#### (e) PR #4109(`origin/feature/entry-movie`)의 구현 정도

브랜치 상태: HEAD `51ec81fe3`(2026-06-17), `origin/main`에서의 분기점 `2033b1898`(같은 날), 차분 121 files / +8522 / -6.
분기점 이후 main은 3396 commits 진행. PR #4109는 OPEN·비draft·base `main`·최종 갱신 2026-07-17.
추가 커밋은 `c1a181b18`(PR-1: 가입 / 재로그인), `53ec2f7df`(PR-2: 입력 확인 / 인증 메일 / 대시보드 / 로그인 모달).

라우트(모두 `src/app/(entry)/entry-movie/` 하위. **현행 `release/20260901`에는 `entry-movie/page.tsx`와
`entry-movie/[stepId]/page.tsx` 2개밖에 없다**): `ov/[entry_code]/page.tsx` / `ovsi/[entry_code]/page.tsx` /
`v/[invitation_code]/page.tsx`. 면접 플로 6개는 동적 세그먼트가 아니라 `?inv=` 쿼리로 invitation_code를 계속 넘긴다.
**`invitation_code` / `entry_code`를 경로로 받는 API route는 하나도 없다.**

| 요소                 | 판정                        | 근거                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                             |
| -------------------- | --------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| **인증 메일 발송**   | **부재**(mock조차 아니다) | `ov`의 「등록하기」는 `window.setTimeout(() => setIsMailSentOpen(true), 1_000)`뿐(`contents/entry-movie/public-signup/entry-movie-public-signup.tsx:77-81`, `// ***! TODO[PR-2]: 인증 메일 발송 API와 연동한다`). `fetch`도 Server Action도 없다. entry-movie에서 온 코드에서 `ses-client`를 import하는 곳은 0건. SES 템플릿의 신규 추가도 없다. 메일 링크의 대체는 `alert` + `setTimeout` + `router.push('/entry-movie/v/{code}')`(`features/entry-movie/mail-sent-modal/entry-movie-mail-sent-modal.tsx:39-49`). `/ovsi`의 재발송도 `alert`뿐(`contents/entry-movie/public-signin/entry-movie-public-signin.tsx:37-45`) |
| **초대 코드 생성** | **부재**                    | 생성 함수가 존재하지 않는다(entry-movie 스코프에서 `randomBytes｜randomUUID｜nanoid｜customAlphabet｜generateCode｜Math.random｜crypto.`의 히트 0건). 화면이 쓰는 값은 entry_code → invitation_code의 하드코딩 1:1 맵(`libs/entry-movie/mock-applicant.ts:126-129`, 값은 `inv_mock_aaaaaa`~`dddddd`)                                                                                                                                                                                                                                                                                                                                      |
| **세션 확립**   | **부재**                    | `v/[invitation_code]/page.tsx:12-21`은 `invitation_code`를 **일절 대조하지 않고**(DB도 mock 배열도 조회하지 않는다), `getServerSession(config)`으로 **기존 NextAuth 세션을 읽을 뿐**이다. `session.user.job_id`가 없으면 `notFound()`. Cookie 발급도 `signIn()` 호출도 0건. 값은 그대로 화면에 전달된다(`:27`)                                                                                                                                                                                                                                                                                                                                     |

기타:

- `entry_code`의 해석도 **mock**: 하드코딩 4건의 배열 `MOCK_JOBS`(`libs/entry-movie/mock-job.ts:64-135`,
  `em_mock19000`~`em_mock19004`)를 선형 탐색. `job_entry_movie_configs.entry_code`는 미참조
- 공개 응모 폼의 **UI는 구현 완료**(이름·메일·전화 + 유효성 검사 + 동의 체크):
  `entry-movie-public-signup.tsx:106-201`, `public-signup/use-validate-signup.ts`, 확인 화면도 별도 컴포넌트로 구현 완료
- 설계 문서 B-3의 `skip_email_login`에 대응하는 필드가 **목 상에 이미 존재**(`skipEmailLogin: false`.
  `v/[invitation_code]/page.tsx:54`) → 논점 5
- 대시보드의 표시 데이터는 실제 DB 5개 항목뿐(`src/libs/entry-movie-dashboard.server.ts:41-54`). 나머지는 page.tsx에서 하드코딩
- 로그인 모달의 메일 검증도 mock: `alert('TODO: API 연동해서…인증을 skip해 이동한다')`
  (`features/entry-movie/login-modal/entry-movie-login-modal.tsx:82-84`)
- middleware 바이패스: `src/middleware/auth-guard.ts`의 `isPublicPage`에 `/entry-movie/`를 추가(「mock이므로 authGuard를 건너뛴다」).
  matcher에도 `'/entry-movie/:path*'`가 추가돼 있다(현행 `release/20260901`에는 없다).
  운영에서는 `src/libs/entry-movie/env-guard.ts:18-23`이 `REACT_APP_ENV === 'production' | 'prod'`이면 `notFound()`.
  가드 삭제 브랜치 `origin/chore/entry-movie-remove-env-guard`가 별도로 존재
- TODO는 `PR-1`~`PR-4` / `PR-API-1`로 번호가 매겨졌고, **인증 메일·초대 코드·입장 인증은 모두 `PR-1`~`PR-2`로 미뤄졌다**

#### (f) 현재 브랜치에 이미 머지된 entry-movie 자산

- `src/libs/entry-movie-session.server.ts`(`invitationCode`는 select만, 쓰기 없음)
- `src/libs/entry-movie-dashboard.server.ts`
- `src/types/entry-movie/session.ts:8`、`src/types/entry-movie/dashboard.ts:2`
- `src/app/api/companies/[companyCode]/jobs/[jobCode]/job-entry-movie-config/route.ts:4`
  (주석에 `/entry-movie/v/[invitation_code]` 언급 있음)

→ **서버 측 lib과 API, DB 스키마는 이미 main 계열에 들어가 있고, 빠져 있는 것은 '초대 코드의 생성·배포·검증'뿐이다.**

## 논점 7. 배포된 URL의 호환 제약

**결론**: **URL은 바꿀 수 있다. 다만 'app1-frontend 단독으로 바꿀 수 있는 URL'과 '다른 리포지터리·타사 시스템의 동시 변경이 필수인 URL'이 섞여 있다.**
`next.config.mjs`에 rewrites / redirects는 없으며, 경로는 App Router의 디렉터리 구조 그 자체다.
`/ats6`의 경로 문자열은 `app1/services/external-api`가 조립해 외부에 반환하며, SMS 140자 제약에도 걸린다.
`/ats3`의 실제 배포 URL은 `/loginless?...&ats_integration=ats3`이므로 **`/loginless`는 내부 화면이 아니라 배포된 URL**로 다뤄야 한다.
`app1-ai-backend`로의 파급은 도메인 외에는 제로. **이행 가능 여부 자체는 '합칠 수 있다' 쪽이지만, 리포지터리 간 조율이 전제다.**

### 사실

#### (a) 입구 URL의 발급·배포 주체

| 입구                         | 메서드                    | URL을 발급하는 주체                                                                                                             | 지원자에게 배포하는 경로                                                  | 근거                                                                                                                                                                                       |
| ---------------------------- | --------------------------- | ---------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `/ats1`                     | POST (form-urlencoded)      | company1이 URL 형식을 제시하고 **ATS1 측에 등록**                                                                                    | ATS1 ATS 화면에서 폼 POST                                   | `docs/ats/integration-guide.md:33-39`, `src/app/(ats)/ats1/route.ts:54-64`                                                                                                                |
| `/ats1/v2`                  | POST                        | 상동(리다이렉트 대상이 `/` → `/loginless`로 바뀐 버전)                                                                           | 상동                                                                | `src/app/(ats)/ats1/v2/route.ts:37-80`, `docs/ats/ats1/README.md:36-45`                                                                                                                  |
| `/ats2`                     | POST                        | company1이 URL 형식을 제시 → ats2 측에 등록                                                                                        | ats2 ATS에서 POST 이동                                            | `docs/ats/integration-guide.md:41-47`, `src/app/(ats)/ats2/route.ts:33-48`                                                                                                                |
| `/ats4`                  | POST                        | **기업(ats4 이용 기업)이 응시용 URL을 발급**. `client_entry_id`는 `{연도}_{지원자ID}` 형식으로 기업이 부여               | ats4에서 POST 이동                                           | `docs/ats/ats4/integration-check-guide.md:13, 48-60`                                                                                                                                   |
| `/ats3`                       | POST                        | route는 존재하지만, **체크 가이드가 지원자에게 배포하는 URL로 기재한 것은 `/loginless?...&ats_integration=ats3`의 GET 직접 링크** | ATS3의 메일/SMS/LINE 템플릿 치환 키워드 「AI面接URL」(AI 면접 URL) | `docs/ats/ats3/integration-check-guide.md:39-53`, `docs/ats/ats3/reference/AI면접연동_범용요건정의서.md:33-35`, `src/app/(ats)/ats3/route.ts:94-102`                                          |
| `/ats6`                       | **POST 한정**(GET은 405) | **app0의 external-api가 `interview_url`을 생성해 반환**(사전 등록 API의 응답)                                        | ATS6 / ats5가 SMS·메일로 지원자에게 송부                          | `app1/services/external-api/app/services/job_candidates/main.py:310-314`, `docs/ats/ats6/integration-check-guide.md:99`, `docs/ats/ats5/pre/integration-check-guide.md:163, 183-191, 274` |
| `/service2`                  | GET                         | company1이 URL 형식을 제시. **별도 도메인** `app.service2.service1.app0.example`                                                        | Service2의 송객 링크                                               | `docs/to-p/service2/integration-check-guide.md:11-16, 38-42`, `src/app/(service2)/service2/route.ts:39-45`                                                                                 |
| `/simple`(#5158·미머지) | GET                         | company1이 **모집별 URL을 발급**하고 기업이 ATS에 등록. `client_entry_id`에 ATS의 치환 태그를 넣게 한다                     | ATS의 메일 치환으로 값이 채워진 링크                              | `origin/feature/2181-ats-simple-integration:docs/ats/simple/README.md:16-26, 38-43`                                                                                                        |
| `/`(비ATS 기업)           | GET                         | **web이 `generateJobUrl`로 생성**, 기업이 관리 화면에서 복사. ATS 연동 기업에는 비표시                                       | 기업이 채용 공고·자사 사이트에 게재                                      | `app1/services/web/src/libs/jobs.ts:13-17`                                                                                                                                        |
| `/loginless`                 | GET                         | ATS3 배포 URL 외에 `/ats1/v2` `/ats2` `/ats4` `/ats3` `/ats6` `/simple`의 303 리다이렉트 대상                                | **ATS3은 이것을 직접 배포**                                            | `docs/ats/ats3/integration-check-guide.md:45-53`                                                                                                                                            |

보충:

- `/service2`는 `docs/to-p/integration-guide.md:19-21`에는 「메서드 POST」라고 적혀 있지만 구현은 GET뿐이다.
  체크 가이드 쪽(`docs/to-p/service2/integration-check-guide.md:26-33`)은 GET으로 올바르다. **문서 간에 불일치가 있다**
- ATS3의 `reference/API사양서①-AI면접URL발급.md`는 「app0 측이 AI 면접 URL 발급 API를 구현한다」는 **상대 측 요청 사양서**이며,
  `ats3_applicant_id` / `interview_type_key`는 `src/` `prisma/`에 구현이 없다(grep 0건). 현재 ATS3용 URL 발급 API는 미구현이고,
  URL은 고정 형식으로 수작업 조립한다

#### (b) `next.config.mjs` / middleware matcher

- `next.config.mjs`에 **rewrites / redirects 정의 자체가 없다**(`basePath: ''`뿐, `:42`). 경로는 디렉터리 구조 그 자체
- `src/middleware.ts:99-121`의 matcher는 **입구 URL을 하나도 포함하지 않는다**. 유일하게 `/loginless`만 matcher 안
- matcher 대상 내(실측): `/`, `/api/:path*`, `/sign-in`, **`/loginless`**, `/interview-setup/(.*)`, `/interview-forms/(.*)`,
  `/generating-applicant-summary/(.*)`、`/feedback-report/(.*)`、`/company-report/(.*)`、`/controller/:path*`、
  `/interview:path*`(`/interview` 단독도), `/interview-results/:path*`, `/v0|v2|v3/interview/:path*`,
  `/v2/feedback-report/(.*)`, `/try/:path*`, `/mypage/:path*`, `/movie-seminar/:path*`, `/home`(대응하는 page 없음)
- matcher 대상 외(실측): **입구 route 전부**(`/ats1` `/ats1/v2` `/ats2` `/ats4` `/ats3` `/ats6` `/service2` `/service2/*` `/simple`),
  `/loginless-error`, `/personal-info*`, `/chat-interview*`, `/entry-movie*`, `/introduction`, `/my-page/[stepAccessUid]`,
  `/entry-management/survey/[stepAccessUid]`, `/age-restricted` `/period-before` `/period-expired`, `/mobile-info`,
  `/feedback-history`, `/interview-setup`·`/feedback-report`(끝 세그먼트 없는 단독),
  `/ats1/company-report/custom/[company]/[sessionId]/[tab]`, `/change-password` `/forgot-password/*` `/verify-email/*` 등 정적 계열
- matcher 밖이라는 점의 실제 영향은 구현에서 명시적으로 보완돼 있다:
  `__csrf`는 `ensureCsrfCookie`(`src/middleware.ts:83-96`)에서만 발급되므로 `/service2`가 자체 발급(`route.ts:74-84`),
  `saveQueryParams`도 작동하지 않으므로 `/service2`는 쿼리를 수동으로 이어 넘긴다(`route.ts:97-104`).
  ATS route 군은 `/loginless?...`에 쿼리를 실어 303하고, Cookie화는 matcher 안의 `/loginless`에서 일어난다
- `withAuth`의 `authorized`가 true를 반환하는 공개 경로는 `/` `/sign-in` `/loginless` `/try*` `/api/*` `/controller/*`뿐(`:57-69`)

#### (c) `app1` / `services/external-api`(Python FastAPI) — **동시 변경 필요**

| 사실                                                                                                                                                                                        | 위치                                                                                       |
| ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------ |
| 입구 URL을 조립하는 유일한 곳. `f"{settings.APP_URL}/{ats_integration}?company_code={company_code}&job_code={job_code}"` — **경로 첫 번째 세그먼트가 `ats_integration` 문자열 그 자체** | `app/services/job_candidates/main.py:310-314`                                              |
| `ats_integration`은 `"ats6"`으로 하드코딩(주석에 「현시점에서는 ATS6 전용」)                                                                                                              | `app/api/v1/oauths/job_candidates.py:97-99`                                                |
| 호스트는 `APP_URL`(기본값 `https://app.entry-interview.app0.example`)                                                                                                                        | `app/core/settings.py:38`                                                                  |
| 생성한 URL을 **SMS 본문(140자 상한)에 그대로 넣는다**. 초과하면 예외                                                                                                                | `app/services/applicant_notifications/main.py:16, 39-60, 69-103`                           |
| `temporary_ats_sessions`에 `registration_type='pre_registered'`(유효 기간 1년, `registration_code`는 32자 secrets)를 **쓰는 쪽**                                                   | `app/services/job_candidates/main.py:120-141`, `app/models/temporary_ats_session.py:17-73` |
| 멱등 판정은 `(company_code, ats_integration, compound_id, registration_type)`                                                                                                                | 같은 파일 `main.py:287-303`, `models/temporary_ats_session.py:49-55`                              |
| 리포트 대조는 `job_applicants.applicant_id`(`client_entry_id` 열을 SQLAlchemy 모델이 갖고 있지 않다)                                                                                      | `main.py:204-220`, `app/models/job_applicant.py:31`                                        |

→ **논점 1(e)에서 'app1-frontend에 쓰기 0건'이라고 한 `registration_code` / `email` / `name` / `registrationType`의
쓰기 측이 여기다.** 초대 코드 방식으로 `temporary_ats_sessions`를 대체하거나 `/ats6` 경로를 바꾸는 경우, external-api의 동시 변경이 필수.

#### (d) `app1` / `services/web`(TS Next.js BFF) — **동시 변경 필요**

| 사실                                                                                                                                                             | 위치                                                                                                                                                     |
| ---------------------------------------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 지원자용 URL을 `{NEXT_PUBLIC_APP_DOMAIN}/?company_code=…&job_code=…`로 생성. ATS 연동 기업에는 비표시                                                           | `src/libs/jobs.ts:13-17`. 복사 UI: `job-form.tsx:187-213, 587` / `job-detail-sidebar.tsx:101-119, 169` / `job-card.tsx:61-77`                          |
| **이미 초대 코드 / 엔트리 코드 형식의 URL을 생성하고 있다**(녹화 전형): `{DOMAIN}/entry-movie/v/{invitationCode}`와 `{DOMAIN}/entry-movie/ov/{entryCode}` | `src/libs/user-entry-movie-sessions.server.ts:12-17`, `src/libs/job-entry-movie-configs.server.ts:728-734`                                               |
| `job_applicants.client_entry_id`를 쓰는(`is_loginless=true`) 내부 API                                                                                           | `src/app/api/internal/companies/[companyCode]/jobs/[jobCode]/job_candidates/route.ts:19-24, 48, 74, 92`, `src/libs/job-applicants.server.ts:74, 106-167` |
| ATS 리포트 열람은 `client_entry_id` 우선·`applicant_id` fallback                                                                                         | `src/libs/ats-report-access.server.ts:53-97`, 입구 `src/app/(ats)/oauths/candidate/page.tsx:20-25`                                                       |
| ATS 종별의 허용 집합이 **app1-frontend보다 좁다**: `'ats1' \| 'ats2' \| 'ats6' \| 'ats3'`뿐(`ats4` / `service2` / `simple` 없음)                         | `src/types/ats-integration.ts:5-10, 42-67`, `src/app/api/companies/[companyCode]/jobs/route.ts:250`                                                      |
| app1-frontend의 내부 경로(`NEXT_PUBLIC_ENTRY_URL` / `DEFAULT_ENTER_NAME_PATH` / `src/configs/enter-name/validation-rules.config.ts`)를 주석에서 명시적으로 참조   | `src/utils/interview-setup-url.ts:18-30`, `src/utils/interview-scene.ts:36-47`                                                                           |

→ `jobs.interview_url` / `jobs.interview_scene`은 **web이 값을 갖고 app1-frontend가 소비하는 리포지터리 횡단 계약**.

#### (e) 초대 코드 URL은 '배포 측만 구현 완료'

**논점 1(e)에서 'app1-frontend에서는 항상 NULL'이라고 한 `user_entry_movie_sessions.invitation_code`는
web이 채번해 URL을 배포하고 있다**((d)의 `user-entry-movie-sessions.server.ts:12-17`).
두 리포트 사이의 모순처럼 보이는 기술은 채번 측이 다른 리포지터리라는 데서 비롯하며, **둘 다 맞다**.
운영에 `invitation_code IS NOT NULL`인 행이 있는지는 미확인(→ 부록).

받는 측의 상황:

| 사실                                                                                                                                     | 위치                                                                                                                      |
| ---------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------- |
| app1-frontend 측의 수신부는 `origin/feature/entry-movie`에 있고, **`origin/main`에는 아직 없다**(`git merge-base --is-ancestor`로 확인) | `origin/feature/entry-movie:src/app/(entry)/entry-movie/{v/[invitation_code],ov/[entry_code],ovsi/[entry_code]}/page.tsx` |
| 그 브랜치에서는 matcher에 `'/entry-movie/:path*'`가 추가돼 있다                                                                     | `origin/feature/entry-movie:src/middleware.ts`                                                                            |
| **`v/[invitation_code]`는 초대 코드를 해석하지 않는다**(구현 정도의 상세는 논점 6(e))                                                        | `origin/feature/entry-movie:.../v/[invitation_code]/page.tsx:16-27`                                                       |

→ **배포 측(web)은 이미 초대 코드 URL을 배포하고 있는데, 받는 측 구현이 main에 없는** 상태.
설계 문서의 `/v/:invitationCode` `/ov/:entryCode` `/ovsi/:entryCode`와 같은 명명이 이 선행 구현에서 이미 쓰이고 있다.

#### (f) `app1-ai-backend`(Python FastAPI) — **파급 없음(도메인 외)**

| 사실                                                                                                                                                                                                              | 위치                                                                                                   |
| ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------ |
| `/ats1` `/ats2` `/ats6` `/ats3` `/ats4` `/service2` `/loginless` `/simple`의 **경로 참조는 0건**. `invitation` / `invite_code`도 0건                                                                        | grep 결과                                                                                              |
| 의존하는 것은 **도메인**뿐(CORS allowlist에 `app.entry-interview.app0.example` / `app.service2.service1.app0.example` 등)                                                                                         | `app/core/settings.py:21-39`, `app/main.py:151-166`                                                    |
| 면접 세션 생성용 독립 엔드포인트는 없다. `POST /api/interview_response/`의 첫 호출에서 부수 효과로 만들어진다                                                                                                      | `app/main.py:226-230`, `app/api/v1/interview_response.py:106-111`                                      |
| 요청 모델은 `sessionId` / `userId` / `jobId`(UUID) / `sceneType` / `atsIntegration` / `atsId` / `clientEntryId` / `sections` 등. **`company_code` / `job_code` / `applicant_id` / `interview_url`은 없다** | `app/api/v1/interview_response.py:24-69`                                                               |
| `client_entry_id`는 **쓰기만 하고 읽지 않는다**(분기·필터 0건)                                                                                                                                                 | `app/services/session_manager.py:75-89`, `app/schemas/interview_session.py:25`                         |
| `ats_integration` 분기는 1곳뿐. `!= "ats1"`이면 복귀 경로 webhook을 no-op(예외를 내지 않고 `True`를 반환)                                                                                                       | `app/services/ats/ats1/webhook.py:103-118`. 호출 `app/api/v1/interview_summary.py:95-98, 154-158` |
| 지원자 플로의 엔드포인트에 **인증 없음**(`Depends`는 `get_db`뿐). `NEXTAUTH_SECRET` 참조 0건. 실질적 인가는 `(session_id, user_id)` 쌍을 알고 있다는 것                                                  | `app/api/v1/interview_response.py:110`, `app/services/session_manager.py:50-51, 117-118`               |

→ 최종적으로 `(sessionId, userId, jobId)`를 만들 수 있으면 ai-backend 측은 무수정. 다만 **Ats1 테넌트에서는
`ats_integration="ats1"` + `ats_id`(CompoundId)가 session에 계속 실리지 않으면 복귀 경로 webhook이 조용히 멈춘다.**

#### (g) E2E 테스트의 현행 URL 의존

| 의존 | 위치 |
| ---------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 모든 페이지 객체가 `company_code` / `job_code` 쿼리를 필수로 요구(「middleware에 걸리지 않기 위해」라고 주석) | `src/e2e/types.ts:12, 23-24`, `src/e2e/pages/interview-setup/enter-name.page.ts:9, 28`, 같은 `mic-check.page.ts:24-25` / `camera-check` / `speaker-check` / `select-interviewer` / `enter-name-with-applicant-id.page.ts:11, 30-31` |
| 루트 `/?company_code=…&job_code=…&interview_scene=…&interview_url=…&sections=…`를 「운영과 동등한 입구 URL」로 사양 주석에 명기 | `src/e2e/specs/flows/companies/qa-test-company/multi-sections/*.spec.ts:39-41`, `base-pages/trial-career.spec.ts:37` |
| `/interview-setup/enter-name?company_code=company1&job_code=company1-v1`을 직접 입력 | `src/e2e/specs/auth/session-injection.spec.ts:23-25` |
| `/sign-in?company_code=…&job_code=…`                                                                                                           | `src/e2e/specs/auth/login-setup.spec.ts:27`                                                                                                                                                                                       |
| **Service2 입구 흐름만 입구 URL을 직접 호출하는 E2E가 있다**(`/service2?client_entry_id=` GET → `/service2/loginless` → `/service2/enter-name`) | `src/e2e/specs/flows/to-p/service2/service2-loginless.spec.ts:8-10, 26-33`, `src/e2e/flows/to-p/service2/service2-loginless.flow.ts:19`, `src/e2e/pages/service2/loginless.page.ts:10-31` |
| `validateSessionAndCookie`가 session-token과 cookie의 `job_code`를 엄밀히 대조한다는 전제를 여러 spec이 주석으로 명시 | `src/e2e/specs/pages/interview/trial.spec.ts:13`, `specs/flows/companies/company1/company1-v1.spec.ts:11`, `company5-interview.spec.ts:69`, `company8.spec.ts:42` |

**`/ats1` `/ats1/v2` `/ats2` `/ats4` `/ats3` `/ats6` `/simple`의 E2E는 존재하지 않는다.**
각 입구는 route handler의 단위 테스트뿐이다(`src/app/(ats)/*/__tests__/route.test.ts`).

## 논점 8. 대상 외 3개는 독립적으로 남길 수 있는가

**결론**: **「건드리지 않는」 형태로 남기는 것은 가능하지만, 「독립되어 있는」 것은 아니다.**
Service2는 NextAuth의 `loginless` provider·`session-token`·`temporary_ats_sessions`를 ATS 전체 경로와 공유하고,
service1의 계정/소셜 로그인은 entry 계열의 톱·sign-in과 **동일한 provider 인스턴스**를 사용한다.
**정말로 독립된 것은 trial뿐이다**(NextAuth·`session-token`·`temporary_ats_sessions` 어느 것도 건드리지 않는다).
분리는 물리적인 파일 분리가 아니라 **변경하지 않는 경계를 정하는 규율**로만 달성할 수 있다.

### 사실

#### (a) 공유의 전체상

1. **Service2와 모든 ATS 입장은 `loginless` credentials provider를 공유**(`src/libs/auth-options.server.ts:235-279`).
   호출부는 2곳뿐이며(`src/components/contents/loginless-entry/loginless-entry.tsx:113`과 `src/libs/service2/loginless.ts:33`),
   둘 다 같은 `createSessionToken` / `verifySessionToken`(`src/libs/session-token.ts`)에 의존
2. **`temporary_ats_sessions` 테이블은 공유**. Service2는 `atsIntegration='service2'` / `companyCode='service2'` /
   `jobCode='service2'`의 **고정값**을 넣는다(`src/app/(service2)/service2/route.ts:7-9`)
3. **service1의 계정 로그인(Cognito credentials)과 소셜 로그인(CognitoProvider)은 entry 계열과 완전히 같은 provider 인스턴스**.
   `src/components/contents/top/top.tsx:71`은 **entry 쪽 톱 화면**에서도 `signIn('cognito')`(Google)를 호출한다.
   「service1만 소셜 로그인」이 아니다
4. **`jwt` / `session` callback(`auth-options.server.ts:320-546`)은 모든 provider가 공통으로 타는 단일 경로**.
   `company_code`/`job_code` cookie 읽기, `temp_session_id_{c}_{j}`의 소비와 삭제, `job_applicants` 생성,
   `hasProfile` 산출이 모두 여기에 함께 있다
5. **trial(`/try`)만은 NextAuth를 거치지 않는다.** `anonymous_user_id` cookie를 middleware가 발행하고,
   서명 없는 더미 세션을 만들 뿐이다(→ 논점 4(d)). 다만 `/try/*`는 `(service1)` 라우트 그룹 하위이므로
   `SERVICE_TYPE=service1` 이외에서는 404이고, 화면 컴포넌트는 entry 계열과 공유
6. **배포는 build 시점에 분리되어 있다.** `NEXT_PUBLIC_SERVICE_TYPE`은 Docker의 **build-arg**(`cloudbuild/web.yaml:88, 154`).
   entry / service1 / service2 / service3 / service4는 별도 빌드·별도 Cloud Run·별도 도메인.
   **동일 빌드 안의 실행 시점 분기가 아니므로**, entry 계열만 먼저 입장 방식을 바꾸는 것은 인프라상 가능하다

#### (b) Service2의 공유 범위

| 요소 | 공유 / 독립 | 근거 |
| ------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------- |
| NextAuth `loginless` provider | **완전 공유** | `src/libs/auth-options.server.ts:235-279`, `src/libs/service2/loginless.ts:33` |
| `createSessionToken` / `verifySessionToken` | **완전 공유**. `SessionTokenPayload.companyCode/jobCode/jobId`가 `null`을 허용하는 것은 Service2 때문 | `src/libs/session-token.ts:17-23, 35-46` |
| `temporary_ats_sessions` | **동일 테이블 공유**(고정값 3개를 써 넣음) | `src/app/(service2)/service2/route.ts:7-9, 20-37` |
| 임시 세션 cookie 이름 | **독립**(`temp_session_id_service2`) | `src/app/(service2)/service2/route.ts:10` |
| `users.email`의 도출 | **같은 패턴**(→ 논점 1(b)) | `src/app/api/(service2)/service2/loginless/session/route.ts:86` |
| `job_applicants` / `consent_records` | **만들지 않음**(Service2만) | 같은 `:132-134`. `insertConsentRecordOf` 호출 목록에 service2는 없음 |
| 세션 발행 API | **별도 파일·별도 경로**(`/api/service2/loginless/session`) | 같은 `:101-167` |
| `loginless-entry` 컴포넌트 | **별도 구현**(ATS 종류 분기 없음·`useCompanyJob` 호출 안 함·`ConsentModal` 없음) | `src/components/contents/service2/loginless-entry/loginless-entry.tsx:14-36` |
| `enter-name` 화면 | **별도 구현**(`previous-account-notice.tsx`는 service2 고유) | `src/components/contents/service2/interview-setup/enter-name/` |
| `/loginless` 페이지 | **도달 불가**(`(entry)/layout.tsx:8`이 `SERVICE_TYPE !== 'entry'`일 때 `notFound()`) | `src/app/(entry)/layout.tsx:4-12` |
| 계정 로그인(Cognito credentials) | **공유** | `src/components/contents/service2/sign-in/sign-in.hook.ts:16` |
| 면접 화면·setup 화면·리포트 화면 | **공유 라우트 트리**. Service2 전용은 `/interview/thank-you/service2/[sessionId]`뿐 | 라우트 목록 |
| SERVICE_TYPE 가드 | 페이지: `(service2)/layout.tsx:8`. API: `route.ts:105`에서 명시적으로 404. **다만 입구 `(service2)/service2/route.ts`에는 가드가 없다**(route handler는 layout을 거치지 않음) | `src/app/(service2)/layout.tsx:4-12`, `src/app/api/(service2)/service2/loginless/session/route.ts:103-107` |

#### (c) service1 취업활동의 공유 범위

| 요소 | 사실 | 근거 |
| -------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------- |
| 계정 로그인 | `signIn('credentials')` → `CredentialsProvider({ name: 'Cognito' })`. 실체는 AWS `AdminInitiateAuthCommand`(`ADMIN_USER_PASSWORD_AUTH`) | `src/libs/auth-options.server.ts:210-234, 114-161` |
| 소셜 로그인(Google) | `signIn('cognito')` → `CognitoProvider({ clientId: NEXTAUTH_COGNITO_CLIENT_ID_OF_GOOGLE_LOGIN, checks: ['nonce'] })`. 호출은 `service1/register/register.tsx:59`, `service1/sign-in/sign-in.tsx:105`, **`contents/sign-in/sign-in.tsx:125`**, **`contents/top/top.tsx:71`** | `src/libs/auth-options.server.ts:280-285, 165-204` |
| 동일 NextAuth 설정의 공유 | **공유하고 있다.** 단일 `config`에 3개 provider가 나열된다. **서비스별 설정 파일은 존재하지 않는다** | `src/libs/auth-options.server.ts:206-286` |
| SERVICE_TYPE에 따른 인증 분기 | service1은 `handleService1PageAccess`에 들어가 **early return**(entry 쪽의 「token 있음 & `/sign-in` → entryUrl」「token 있음 & `/try` → `/mypage`」 규칙을 거치지 않음) | `src/middleware/auth-guard.ts:61, 83-89, 14-16, 25-50, 91-99` |
| `hasProfile` | `jwt` callback의 **비 loginless 분기에서만** 산출. 로그인리스 token은 항상 `undefined` | `src/libs/auth-options.server.ts:487, 499`, 타입 `:52` |
| service1 라우트의 가드 | `(service1)/layout.tsx:19`가 `SERVICE_TYPE !== 'service1'`일 때 `notFound()`. `/mypage/*`와 `/try/*` 둘 다 이 하위 | `src/app/(service1)/layout.tsx:13-27` |
| `validateSessionAndCookie` | `SERVICE_TYPE !== 'entry'`이면 **무조건 true**(cookie와 session의 `company_code`/`job_code`를 대조하지 않음) | `src/services/company/validate-session-and-cookie.ts:7-8` |
| `useCompanyJob.checkAndRedirect` | `SERVICE_TYPE !== 'entry'`이면 기간 체크를 건너뛰고 true | `src/hooks/use-company-job.ts:341-347` |

#### (d) trial(`/try`)의 공유 범위

| 요소 | 사실 | 근거 |
| ------------------------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------- |
| NextAuth를 거치지 않는가 | **거치지 않는다(확인 완료)**. `loginless` / `credentials` / `cognito` 어느 것도 호출하지 않음 | `src/middleware/trial-anonymous-id.ts`, `src/libs/get-trial-session.ts`, `src/hooks/use-trial-session.ts` |
| cookie 발행 조건 | `pathname.startsWith('/try')`일 때만. **`/try/*`가 matcher에 들어 있는 것이 전제** | `src/middleware/trial-anonymous-id.ts:11-13`, `src/middleware.ts:119` |
| 클라이언트 쪽 취득 | `SERVICE_TYPE !== 'service1'`이면 fetch를 건너뜀 | `src/hooks/use-trial-session.ts:18, 33` |
| 도달 가능성 | `/try/*`는 `(service1)` 그룹 하위 → entry / service2 배포에서는 `notFound()` | `src/app/(service1)/layout.tsx:19` |
| 공통 컴포넌트의 공유 | **공유하고 있다**(예: `src/app/(service1)/try/interview-setup/enter-name/page.tsx:1`이 `@/components/contents/interview-setup/enter-name`을 그대로 import) | 같음 |
| middleware 쪽 취급 | `authorized`에서 `/try*`는 공개, `authGuard`는 `isPublicPage` 취급. 다만 **token이 있으면 `/mypage`로 보낸다**(`/try/feedback-report`는 제외) | `src/middleware/auth-guard.ts:56-59, 96-99` |

#### (e) 초대 코드 도입 시 함께 영향받는 공통 지점

| # | 지점 | 누가 깨지는가 |
| --- | -------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| 1 | `src/libs/auth-options.server.ts:235-279`(`loginless` provider) | Service2와 ATS 5종 + `simple`이 **같은 provider id**. provider를 새로 만들지 않고 기존 것을 개조하면 Service2에 파급 |
| 2 | `src/libs/session-token.ts`(`SessionTokenPayload` / `createSessionToken` / `verifySessionToken`) | 위와 같음. `companyCode`/`jobCode`/`jobId`의 `null` 허용은 Service2 전용 사양. 필수화하면 Service2가 발행하지 못함 |
| 3 | `src/libs/auth-options.server.ts:210-234` / `:280-285`(Cognito credentials / CognitoProvider) | service1의 로그인에 더해 **entry 쪽 톱의 Google 로그인**(`contents/top/top.tsx:71`)과 entry 쪽 sign-in(`contents/sign-in/sign-in.tsx:125`) |
| 4 | `src/libs/auth-options.server.ts:320-512`(`jwt` callback) | 단일 callback에 전체 경로가 함께 있음(`:327-350` cookie 읽기, `:352-386` temp session의 findUnique → delete, `:443-484` `job_applicants` 생성 + 동의 기록, `:487` `hasProfile`) |
| 5 | `src/libs/auth-options.server.ts:513-546`(`session` callback) | `session.user`의 형태(`company_code` / `job_code` / `ats_integration` / `ats_id` / `client_entry_id`)를 모든 화면이 전제로 함 |
| 6 | `src/middleware.ts:99-121`(matcher) | `/try/*`를 빼면 `anonymous_user_id`가 발행되지 않아 trial이 죽는다. 반대로 입구 경로를 matcher에 추가하면 `authorized` 판정과 `authGuard`를 거쳐 **POST 입구가 `/sign-in`으로 리다이렉트될 수 있음** |
| 7 | `src/middleware/auth-guard.ts` | `isPublicPage`(`:58-59`)가 리터럴. 새 입장 URL을 공개 취급하려면 **여기와 `middleware.ts:57-69` 2곳**을 동시에 고쳐야 함 |
| 8 | `temporary_ats_sessions`(`prisma/schema.prisma:516-541`) | app1-frontend의 입구 6종 + Service2가 쓰고, external-api가 `pre_registered` 행을 쓰는 **저장소 횡단 공유 테이블** |
| 9 | `users.email` = `{식별자}@{종류}.loginless.com`이라는 동일성 키 | 로그인리스의 본인 동일성 그 자체. 바꾸면 재방문 시 다른 사용자가 만들어져 응시 이력이 끊김(`docs/ats/simple/README.md:85`에 명기) |
| 10 | `job_applicants.client_entry_id`를 대조 키로 삼는 규약 | frontend / web은 `client_entry_id`, external-api는 `applicant_id`로 조회해 **이미 컬럼이 어긋나 있음**(기지) |
| 11 | `interview_sessions`의 `ats_integration` / `ats_id` | `"ats1"`이고 `ats_id`가 있을 때만 Ats1 복귀 경로 webhook이 동작. 그 외에는 **예외를 내지 않고 no-op** |
| 12 | `getEnterNamePath`(`src/libs/ats/get-enter-name-path.ts`) | ATS 종류 → 이동 대상의 대응표. `DEFAULT_ENTER_NAME_PATH`는 web에서도 주석으로 참조됨 |
| 13 | `(entry)` / `(service1)` / `(service2)` / `(company43)`의 각 layout의 SERVICE_TYPE 가드 | 라우트 그룹은 URL에 드러나지 않고 부모 layout도 공유하지 않으므로, 각 그룹에 가드를 두지 않으면 다른 서비스의 배포에서 도달할 수 있음(`(company43)/layout.tsx:8-18`의 주석이 이 함정을 명기) |
| 14 | `ensureCsrfCookie` / `csrfGuard` | matcher 밖의 입구에서는 `__csrf`가 발행되지 않아, 이후 CSRF 보호가 붙은 API를 호출하면 403. matcher 밖에 새 입구를 두면 Service2와 같은 조치가 필요 |

**trial은 위의 어느 것에도 해당하지 않는다.** 공유하는 것은 화면 컴포넌트와 `(service1)` layout의 가드뿐이다.

---

## 논점 9. DB 구조(Prisma 스키마와 app0의 대응)

**결론**: 지원자를 `사람` / `지원자 × 모집`의 2계층으로 갖는 점은 app0과 같다. 차이는 초대 코드를 두는 위치로,
app0은 지원자 × 모집 계층에 직접 갖지만, app1은 그 계층에 갖지 않고 녹화 전형 전용 테이블에 미사용 상태로 존재한다.
엔트리 코드에도 미사용 컬럼이 있지만 단위가 모집 × 플로 단계라 전용할 수 없다.

### 9.1 현재의 app1(Prisma 스키마)

입장·인증·지원자 식별에 관련된 부분으로 좁힌다. 괄호 안의 행 번호는 `prisma/schema.prisma`.

#### 지원자는 2계층

| 계층 | 테이블 | 1행이 나타내는 것 | 유일성 |
| ------------- | --------------------------- | ------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 사람 | `users`(12-46) | 지원자 1명. 기업을 가로질러 공유된다 | `email`에 **비부분** UNIQUE(16행 / `prisma/migrations/20250522045814_init/migration.sql:139`). `deleted = true`인 행도 메일을 점유한다 |
| 지원자 × 모집 | `job_applicants`(675-705) | 어떤 사람의 어떤 모집에 대한 지원 | 선언은 `@@unique([userId, jobId, applicantId, deleted])`(700). 여기에 raw SQL의 `job_applicants_client_entry_id_active_key` = `(client_entry_id) WHERE client_entry_id IS NOT NULL AND deleted = FALSE`(`prisma/migrations/20260816000000_add_job_applicants_client_entry_id_unique_index/migration.sql:4-6`, 테넌트 횡단·단독 컬럼) |

`users`는 `nameKanji` / `nameKana`를 NOT NULL로 갖고, **비밀번호 컬럼이 없다**(`grep -i password prisma/schema.prisma` → 0건).
`job_applicants`는 `applicantId`(지원자가 직접 입력하는 지원자 번호, 679)와 `clientEntryId`(외부 시스템 쪽 ID, 683)를 역할 분리해 보관한다(680-682의 주석).

「지원자 × 모집」의 자식 테이블의 부모 지정은 **2계통이 병존**한다. `job_applicant_id` 직결(`user_entry_movie_sessions` / `consent_records` / `interview_sessions` 등)과 `(user_id, job_id)` 직결(`user_form_sessions` / `user_company43_entry_management_survey_respondents` 등).

#### 입장에 관련된 테이블의 단위

| 테이블 | 1행이 나타내는 것 | 유일 제약 | 논리 삭제 |
| --------------------------------------------------------- | ------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------- |
| `users`(12-46) | 사람 1명 | `email`(비부분) | `deleted` + `deletedAt` |
| `job_applicants`(675-705) | 지원자 × 모집(선언상으로는 × `applicant_id`) | 위 표와 같음 | `deleted` + `deletedAt` |
| `user_entry_movie_sessions`(707-730) | `job_applicants` 1행의 녹화 전형 세션 1건 | `jobApplicantId`(709, 비부분) / `invitationCode`(710, 비부분) | `deleted` + `deletedAt`(다만 위 제약 때문에 다시 만들 수 없음) |
| `user_recruitment_flow_sessions`(735-764) | 지원자 × 모집의 플로 총괄 세션 | raw SQL의 `(user_id, job_id) WHERE deleted_at IS NULL`(`prisma/migrations/20260815000000_add_user_recruitment_flow_sessions/migration.sql:57`) | `deleted` + `deletedAt` |
| `interview_sessions`(280-317) | AI 면접 1회 | **없음**(`@id`만). `jobApplicantId`는 nullable | `deleted` + `deletedAt` |
| `temporary_ats_sessions`(516-541) | ATS 입장 1회분의 임시 교환권(`id`를 Cookie에 담는다) | **없음**(`@id`만). FK도 없음 | **없음**(`expiresAt` / `status` / `consumedAt`로 관리) |
| `job_route_urls`(215-244) | 모집의 채용 플로 1단계 | `stepAccessUid` / `(jobId, order)` | `deleted` + `deletedAt` |
| `job_entry_movie_configs`(1245-1287) | 모집 × 플로 단계의 녹화 전형 설정 | `jobRouteUrlId`(1249) / `entryCode`(1251) | `deleted` + `deletedAt` |
| `consent_records`(974-990) | 지원자 × 모집 × 동의 버전 1건 | **없음** | `deleted` + `deletedAt` |
| `user_company43_entry_management_survey_respondents`(836-863) | 지원자 × 모집의 적성검사 응시자 1건 | `(userId, jobId)`(858) / `(companyCode, clientEntryId)`(859) / `respondentToken`(845) | **없음**(`expiresAt`로 만료) |

#### 미사용 저장 공간이 3개 있다

모두 컬럼은 이미 있지만, src에서 써 넣는 경로가 없다.

| 저장 공간 | 타입·제약 | 현황 | 제약상 주의 |
| ------------------------------------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `user_entry_movie_sessions.invitation_code`(710) | `VarChar(50)` nullable·**비부분** UNIQUE(`prisma/migrations/20260520013100_add_user_entry_movie_session/migration.sql:29`) + `@@index`(728) | 참조는 읽기만 7건(`src/libs/entry-movie-session.server.ts:77,100,128,175` / `src/types/entry-movie/session.ts:8` 외). `where` 검색·`create` / `update`는 0건. `src/libs/entry-movie-session.server.ts:122`에 「invitationCode는 NULL 그대로: 개별 초대 URL 로그인 플로를 도입할 때 별도 설정」이라는 주석 | 부모의 `job_applicant_id`도 **비부분** UNIQUE(709 / 같은 migration:26). 따라서 **지원자 1 × 모집 1 = 1행으로 고정**되며, 논리 삭제 후 다시 만드는 운용이 불가능 |
| `job_entry_movie_configs.entry_code`(1251) | `VarChar(50)` nullable·**비부분** UNIQUE(`prisma/migrations/20260519073337_add_entry_movie_config/migration.sql:78`) | `entryCode` / `entry_code` 모두 src 참조 **0건**. URL 경로에도 나타나지 않음 | **이 테이블의 단위는 모집 단위가 아니라 모집 × 플로 단계**(`jobRouteUrlId` UNIQUE, 1249). `job_route_url_id`가 NULL인 행만 모집 단위(1250의 주석). `job_id` / `job_code`의 UNIQUE는 과거에 있었지만 DROP됨(`20260619110000_allow_multiple_entry_movie_configs_per_job` / `20260802040000_drop_job_entry_movie_config_job_id_flow_step_type_unique`) |
| `temporary_ats_sessions.registration_code`(529) / `email`(530) / `name`(531) / `registration_type`(533) | `registration_code`는 `VarChar(100)` nullable + `@@index`(538). `registration_type`은 `VarChar(20)` NOT NULL `@default("open")` | `registrationCode` / `email` / `name`은 src에서 읽기·쓰기 0건. `registrationType`은 `src/app/(ats)/ats6/route.ts:121`의 읽기 1곳뿐 | 이 테이블은 **FK도 유일 제약도 논리 삭제 컬럼도 없다**. `temporaryAtsSession.create`는 6곳(`src/app/(ats)/{ats4,ats1,ats1/v2,ats2,ats3}/route.ts` / `src/app/(service2)/service2/route.ts`) 있지만 어느 것도 이 값들을 넘기지 않으므로, **src가 만드는 행은 반드시 `registration_type = 'open'`**. `pre_registered` 행은 src 밖에서 만들어지는 것이 전제 |

#### `client_entry_id`는 3개 테이블에 분산되어 있다

| 테이블 | 컬럼 | 제약 |
| ---------------------------------------------- | ----------------------- | --------------------------------------------------------------------------------------------------------------- |
| `job_applicants`(683) | nullable `VarChar(255)` | `(client_entry_id) WHERE client_entry_id IS NOT NULL AND deleted = FALSE`(**기업 스코프 없음·테넌트 횡단**) |
| `interview_sessions`(294) | `VarChar(255)` | **FK도 유일 제약도 없는 순수 문자열** |
| `user_company43_entry_management_survey_respondents` | NOT NULL `VarChar(255)` | `@@unique([companyCode, clientEntryId])`(859) |

**기업 스코프를 갖는 것은 `user_company43_entry_management_survey_respondents`의 `(company_code, client_entry_id)`뿐이다.**
또한 `temporary_ats_sessions.compound_id`에도 외부 시스템의 후보자 ID가 들어가는 경로가 있지만(`src/app/(ats)/ats6/route.ts:121`이 `compoundId: clientEntryId`로 조회), 이 컬럼에도 유일 제약이 없다.

#### `ats_candidate_id`라는 컬럼은 존재하지 않는다

`grep -n ats_candidate_id prisma/schema.prisma` → 0건. ATS 쪽 후보자 ID에 해당하는 값을 갖는 것은 `interview_sessions.ats_id`(292)와 `temporary_ats_sessions.ats_id`(519)뿐이며, **둘 다 `VarChar(255)` nullable·FK 없음·유일 제약 없음**. `job_applicants`에 `ats_id`에 해당하는 컬럼은 없다(`applicant_id` / `client_entry_id`만).

#### `job_applicants`의 유일 제약은 선언과 이력이 어긋난다

| | 제약 |
| ----------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------- |
| schema 선언(코드가 전제로 하는 것) | `(user_id, job_id, applicant_id, deleted)`의 4컬럼 UNIQUE(700). 같은 user × job이라도 `applicant_id`가 다르면 유효 행을 여러 개 가질 수 있음 |
| migration 이력에서 도출되는 실제 DB | 위에 **더해** `(user_id, job_id) WHERE deleted = FALSE`의 부분 UNIQUE가 잔존. 같은 user × job의 유효 행은 `applicant_id`와 관계없이 1행뿐 |

이력의 실제:

1. `prisma/migrations/20251018084300_add_job_applicants_and_applicant_id_label/migration.sql:25` — `job_applicants_user_id_job_id_key`(부분 유니크)를 생성
2. `prisma/migrations/20260105065419_sync_schema_changes/migration.sql:24` — 다른 이름의 비부분 `job_applicants_user_id_job_id_deleted_key`를 추가
3. `prisma/migrations/20260530004656_extend_job_applicants_unique_with_applicant_id/migration.sql:8,11` — DROP된 것은 **2에서 만든 쪽**. 대신 4컬럼 UNIQUE를 생성

**`job_applicants_user_id_job_id_key`를 DROP한 migration은 존재하지 않는다**(`grep -rn 'DROP INDEX' prisma/migrations/ | grep -i job_applicant` → 1건뿐이며 대상은 `..._deleted_key`).
운영에서 이 옛 인덱스 이름의 위반이 발생한 기록이 있다: `docs/work/bug/2026/20260721-ats2-loginless-session-500.md:317-320`(P2002 → 500의 원인으로 특정 완료). 실제 DB는 미확인.

#### 모집 단위·기업 단위의 설정값을 둘 수 있는 곳

| 두는 곳 | 단위 | 주요 컬럼 |
| ------------------------------------------------------------- | ------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `jobs`(94-159) | 모집 | Boolean 플래그 7컬럼(`isActive` / `showPeriod` / `allowQueryOverride` / `enableSmartphoneSupport` / `enableTutorial` / `enableAgenda` / `isTemplate`. 그중 2컬럼은 `Boolean?` + `@default(false)`의 혼재 형태). `interviewUrl`(122) / `interviewSetupUrl`(126) / `applicantIdLabel`(127) / `interviewLimit`(111) |
| `job_entry_movie_configs`(1245-1287) | 모집 × 플로 단계 | 입장 경험 설정이 가장 많이 모여 있음. `isOpen`(1255) / `isEntry`(1256) / `openFrom`(1253) / `openTo`(1254) / `requirePlayIntro`(1264) / `enableApplicantInfo`(1265) / `canEditResult`(1266) / `showSelfAnswer`(1267) / `reapplyWaitingPeriodDays`(1268) / `entryCode`(1251) |
| `companies`(62-92) | 기업 | `atsIntegration`(67) / `atsWebhookUrl`(68) / `enableCandidateAdditionalInfo`(70) / `featurePlan`(72) / `companyPackage`(73) / `agendaVersion`(74) / `isActive`(75). **「입장 방식」을 나타내는 컬럼은 현재 없음** |
| `job_interview_configs` / `job_ats_configs` / `usage_periods` | 모집(모두 `jobId` UNIQUE) | 면접 설정 Json, ATS의 일수 설정, 이용 기간 |

#### 기존 공개 식별자의 구현 예

| 컬럼 | 타입·생성 | 제약 |
| --------------------------------------------------------------------- | ----------------------------------------------------- | --------------------------------------------------------------------------- |
| `job_route_urls.stepAccessUid`(218) | `Uuid` + `@default(dbgenerated("gen_random_uuid()"))` | `@unique`. 217의 주석에 「지원자에게 보이는 URL에 싣는 불투명한 식별자」 |
| `seminar_infos.seminarAccessUid`(1013-1040) | `@db.Text` | `@unique`. 공개 URL의 불투명 uid |
| `user_company43_entry_management_survey_respondents.respondentToken`(845) | — | `@unique`. 「인증 없이 응시 화면에 도달할 수 있는 비밀 정보」(834-835의 주석) |

### 9.2 app0의 현재 구현

**백엔드(Rails)는 별도 저장소에 있어 모델 정의·마이그레이션·DB 스키마는 참조하지 못했다.** 이 절은 `APP0_Frontend`의 OpenAPI 정의(`packages/apidoc/src/`)와 사용처에서 읽어낼 수 있는 **API 정의상의 필드**이며, DB의 실제 컬럼명·타입·NOT NULL / UNIQUE 제약은 확인하지 못했다. 아래의 `file:line`은 `APP0_Frontend` 루트 기준.

#### 지원자는 2계층

| 계층 | 타입 | 갖고 있는 것 |
| ------------- | -------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| 사람 | `Candidate` | `candidate_id` / `candidate_name` / `request_token?`(`packages/apidoc/src/candidate/src/schemas/Candidate.yaml:1-13`). **메일 주소는 로그인 사용자 쪽의 `SessionCommon.email`**(`candidate/src/schemas/session/Common.yaml:106-108`, required) |
| 지원자 × 모집 | `JobCandidate` | `id` / `candidate_id` / `job_id` / `name`과 아래 표의 필드(`candidate/src/schemas/JobCandidate.yaml`) |

지원자용 `JobCandidate`에 **`email`은 존재하지 않는다**. 기업용·관리자용에서는 properties에 나타나지만 required가 아니고(`company/src/schemas/job_candidates/show/JobCandidate.yaml:72`, `admin/src/schemas/admin/job_candidates/show/JobCandidate.yaml:75`), ATS용에서는 required(`system-integration/src/schemas/oauths/job_candidates/JobCandidate.yaml:6,17-19`). 메일을 `candidates` 쪽에 1개 갖고 JOIN으로 보여주는 것이라는 점은 **추정**.

`JobCandidate`를 나타내는 타입은 용도별로 10종류 이상으로 나뉘어 있으며, 필드는 공통화되어 있지 않다.

#### `JobCandidate`가 갖는 것

| 필드 | 위치 | 타입·required | 비고 |
| ------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `invitation_code` | `candidate/src/schemas/JobCandidate.yaml:96`, `candidate_session/JobCandidate.yaml:14`, `candidate_invitation_session/JobCandidate.yaml:8` | string·**모두 required** | `maxLength` / `pattern` / `example` 기재 없음. 1행 1코드 |
| `skip_email_login` | `candidate/src/schemas/candidate_session/JobCandidate.yaml:19`(응답, boolean·required) / `candidate_session/Session.yaml:11`(요청, boolean·optional) / `system-integration/src/schemas/oauths/job_candidates/create/Request.yaml:36-38`(**string**, `"true"` / `"false"`) | 면에 따라 boolean / string | 영속 설정과 URL 쿼리 양쪽으로 존재한다. **FE는 쿼리 쪽만 본다**(`packages/candidate/src/scripts/pages/Entry/LoginPage.tsx:37-38`). 쿼리 정의는 `candidate/src/paths/candidate_session/Show.yaml:4-8` |
| `interview_status` | `JobCandidate.yaml:81`(4개 값) / `candidate_session/JobCandidate.yaml:23`(8개 값) 외 | 어휘가 3계통(후술) | |
| `submitted_results_count` | `candidate_session/JobCandidate.yaml:26`에만 | integer·required | 답변 완료한 문항 수 표시에 사용(`StartPage.tsx:119-121`). 집계에서 도출한 값으로 **추정** |
| `entry_finder_flag` | `candidate_session/JobCandidate.yaml:21` / `candidate_invitation_session/JobCandidate.yaml:15` | boolean·required | JobCandidate에 실리지만 실체는 기업 단위 설정으로 **추정**(`company/src/schemas/companies/CompanySettingAttributes.yaml:286`). 지원자 쪽 효과는 정책 주의문의 분기 표시뿐 |
| `client_entry_id` | `candidate/src/schemas/JobCandidate.yaml:40` | string(nullable) | ATS 등록 요청에서는 required(`oauths/job_candidates/create/Request.yaml:8`) |
| `client_entry_route` | `candidate/src/schemas/JobCandidate.yaml:43` | string(nullable)·required | 지원 경로. **ATS 등록에서만 받는다**(`oauths/job_candidates/create/Request.yaml:39`) |
| `ats6_id` | 기업 화면 / CSV 등록 요청의 임의 항목(`company/src/schemas/job_candidates/create/Request.yaml`) | string·optional | JobCandidate 쪽에 속하는지는 **추정**(지원자용 스키마에는 나타나지 않음) |
| `language` | `JobCandidate.yaml:56` 외 | enum `[ja,en,ko,zh,pt,vi]` | 지원자가 갱신하는 경로 있음(`PATCH /front/job_candidates/{jobCandidateId}`) |
| `intro_watched` | `JobCandidate.yaml:98` | boolean·optional | 같은 PATCH로 갱신 |

관리자용 스키마에는 `interview_url_click_count:177` / `current_sign_in_at:193` / `last_sign_in_ip:196` / `approved:201` / `user_agent:203` / `deleted_at:187`이 나열된다(`admin/src/schemas/admin/job_candidates/show/JobCandidate.yaml`). Devise의 trackable 속성을 갖는 것으로 **추정**(DB상 어느 계층인지는 미확인).

#### `email_registration`은 `/i/` 경로에만 나타난다

`candidate/src/schemas/candidate_invitation_session/JobCandidate.yaml:13`(boolean·required)**에만** 존재하고 다른 어떤 스키마에도 없다. 얻을 수 있는 것은 `GET /candidate_invitation_session/{invitationCode}`(= `/i/` 경로)의 응답뿐이다.

의미는 「이 지원자는 아직 메일 주소가 등록되지 않았으므로 지금부터 등록하게 해야 한다」는 플래그(사용처를 근거로 한 **추정**). true면 `POST /candidate_invitation_session`, false면 `POST /candidate_session`으로 분기한다(`packages/candidate/src/scripts/hooks/useLoginSessionCreate.ts:84-91`).
이 스키마는 `id`를 반환하지 않으므로, FE는 `'id' in job_candidate`를 분기 조건으로 쓰고 있다(`useLoginSessionCreate.ts:82`).

#### 초대 코드는 URL의 경로 세그먼트이자 비밀번호

지원자용 URL은 모두 초대 코드를 경로에 싣는다(`packages/candidate/src/scripts/constants/Router.ts:5-20`).

```
/i/:invitationCode                 preLogin(메일 미등록자의 입구)
/v/:invitationCode                 login(일반 면접 입구)
/rl/:invitationCode                reportLogin(답변 열람 입구)
/live_interview/:invitationCode    라이브 면접
```

게다가 **세션 생성 시 `session.password`에 그대로 담긴다**.

```ts
// packages/candidate/src/scripts/pages/Entry/LoginPage.tsx:118-123
const requestData = { email, password: invitationCode, language: currentLocale, skip_email_login };
```

즉 인증 정보는 「메일 주소 + 초대 코드」 조합이며, `skip_email_login`일 때는 초대 코드 단독이 된다. Cookie에도 보관한다(`packages/core/src/scripts/constants/Cookies.ts:7` `InvitationCode: '_invitation_code'`). `/i/`와 `/v/`의 전환은 경로 문자열 판정(`LoginPage.tsx:77`).

#### `entry_code`는 모집 단위·지원자에게는 반환하지 않는다

- `GET /entry_pages/{entryCode}`의 응답은 `{ status, job, enable_reapply_on_company }`로 **`job`은 단수**(`candidate/src/schemas/entry_pages/show/Response.yaml:1-17`). → entry_code → 모집 1건.
- **지원자용의 어떤 응답 스키마에도 `entry_code`는 포함되지 않는다.** 항상 URL / body로 들어오기만 하는 일방통행(`packages/apidoc/src/` 전체에서의 히트는 3곳뿐).
- `example`은 64자의 URL-safe 문자열(`[a-z]` + `-` + `_`)이지만, **`maxLength` / `pattern` 기재는 없다**(`candidate/src/schemas/entry_pages/create/Request.yaml:26-28`).
- 기업 쪽에는 조립된 URL로 나타난다(`company/src/schemas/jobs/_Job.yaml:219` `entry_url`, `:221` `live_entry_url`). 코드 자체는 반환되지 않는다.
- 모집 쪽에 `entry_flag`(`_Job.yaml:127-129`, `description: Is an entry job`)가 있어, 초대형과 공모형을 플래그로 나눈다는 점은 **추정**.

#### `POST /oauths/job_candidate_invitations` — 메일 없이 초대를 발행한다

`system-integration/src/paths/oauths/job_candidate_invitations/Create.yaml:1`의 description은 **`Create JobCandidate without email`**.

| 방향 | 필드 | 타입 | required |
| ------------------------------------------------------------------------------------------------ | --------------------------------- | ---------------------------------------- | -------------------------------------------------------------------------------------------------- |
| Request(`system-integration/src/schemas/oauths/job_candidate_invitations/create/Request.yaml`) | `client_job_id`(:7) | string | **○** |
| | `client_entry_id`(:10) | string | **○** |
| | `name`(:13) | string | **○** |
| | `language`(:16) | string | — |
| | `client_entry_route`(:19) | string | — |
| | — | **메일 필드가 없음(보낼 수 없음)** | |
| Response（`create/Response.yaml`）                                                               | `status`                          | integer                                  |                                                                                                    |
|                                                                                                  | `job_candidate.id`                | integer                                  |                                                                                                    |
|                                                                                                  | `job_candidate.name`              | string                                   |                                                                                                    |
| | **`job_candidate.interview_url`** | string | 녹화 전형 초대용 URL(`schemas/oauths/job_candidate_invitations/JobCandidateInvitation.yaml:14-16`) |
|                                                                                                  | `job_candidate.interview_status`  | —                                        |                                                                                                    |

**메일 없이 JobCandidate를 만들고 초대 URL을 호출자에게 반환하는 전용 엔드포인트.** 이것이 `email_registration = true`인 지원자를 만드는 경로라는 점은 **추정**.
또한 `invitation_code` 자체를 ATS에 반환하는 경로는 없고, `GET /oauths/job_candidates`도 조립된 `interview_url`을 반환한다(`system-integration/src/schemas/oauths/job_candidates/JobCandidate.yaml:26`).

#### 지원자 등록의 입구는 4계통이 있으며, 받는 항목이 통일되어 있지 않다

| 입구 | 엔드포인트 | `name` | `email` | `phone_number` | 고유 항목 |
| ---------------------------- | ---------------------------------------- | ------ | -------- | -------------- | ------------------------------------------------------------------------------------------------------------- |
| ① 공모(지원자가 직접 입력) | `POST /entry_pages` | **○** | **○** | **○** | `entry_code`(○) / `company_id`(○) / `ats_candidate_id`? / `is_live_interview`? / `enable_reapply_on_company`? |
| ② ATS 연동(메일 있음) | `POST /oauths/job_candidates` | **○** | **○** | **없음** | `client_entry_id`(○) / `client_job_id`(○) / `skip_email_login`? / `client_entry_route`? |
| ③ ATS 연동(메일 없음) | `POST /oauths/job_candidate_invitations` | **○** | **없음** | **없음** | `client_job_id`(○) / `client_entry_id`(○) / `client_entry_route`? |
| ④ 기업 화면 / CSV | `POST /job_candidates`(company API) | ? | ? | ? | `required` 절이 없어 전 필드 임의. `name_kana` / `ats6_id` / `ats_candidate_id` / `hearing_sheet_flag` 등 |

**`phone_number`는 공모(①)에만, `skip_email_login`과 `client_entry_route`는 ATS 경유(②③)에만 있다.** 모집의 지정 방법도 입구마다 다르다(①은 `entry_code`, ②③은 `client_job_id`). 기업 지정도 ①만 `company_id`를 required로 요구하고, ②③은 access_token으로 결정된다.

#### `client_entry_id`와 `ats_candidate_id`

**API의 면에 따라 이름이 달라지지만, 둘 다 `JobCandidate`(지원자 × 모집) 레벨의 문자열 항목(nullable)이며 단위 차이는 없다.**

| 이름 | 나타나는 면 |
| ------------------ | -------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `client_entry_id` | 지원자용 `JobCandidate.yaml:40`, ATS 연동(`oauths/job_candidates/create/Request.yaml:8`에서 required, `JobCandidate.yaml:20`) |
| `ats_candidate_id` | 지원자용 `POST /entry_pages`의 임의 항목(`entry_pages/create/Request.yaml:29`, nullable), 경로 파라미터 `{atsCandidateId}`, 기업용 / 관리자용 / CSV 계열 |

동일한 컬럼을 계통에 따라 다른 이름으로 노출한다는 점은 **추정**(미확인). 근거는 `GET /session_token/chatrooms`의 `client_entry_id`의 description이 `ats candidate id`라는 점(`system-integration/src/paths/index.yaml:152-157`)과, 지원자용에는 `client_entry_id`만·기업 / 관리자용에는 `ats_candidate_id`만 나타나는 상호 보완성.

#### `interview_status`에는 3가지 어휘가 병존한다

| 어휘 | 값 | 정의 위치 |
| ----------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| ① 면접 진행 스테이트(4개 값) | `ending` / `confirm` / `opening` / `progress` | `candidate/src/schemas/JobCandidate.yaml:81-83`(`closed`를 더한 5개 값도 다른 스키마에 있음) |
| ② 메일 / 답변 상태(8개 값·문자열) | `email_unread` / `uncompleted` / `completed` / `delivery_failed_email` / `email_opened` / `not_login` / `unanswered` / `unsent_email` | `candidate/src/schemas/candidate_session/JobCandidate.yaml:23-25`(기업용의 순서 있는 정의는 `company/src/schemas/InterviewStatusType.yaml:1-12`, 일본어 라벨은 `InterviewStatusNameType.yaml:1-12`) |
| ③ 동일(integer 0-7) | `0`=미개봉 … `7`=메일 미발송 | `system-integration/src/schemas/oauths/job_candidates/JobCandidate.yaml:29-40` |

①과 ②는 **같은 `job_candidate.interview_status`로 서로 다른 엔드포인트에서 반환된다**. DB의 실제 컬럼은 ③의 integer 1개이고 ②가 그 표시명, ①은 별도의 내부 스테이트라는 해석은 **추정**이며, API 정의 중 어느 한쪽이 구현과 어긋나 있을 가능성이 있다.

### 9.3 대응 관계와 차이

| 개념 | app0 | app1 현황 | 차이 |
| ------------------------------ | ----------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| 사람 | `Candidate`(`candidate_id` / `candidate_name`). 메일은 로그인 사용자 쪽의 `SessionCommon.email` | `users`. `email`에 비부분 UNIQUE, `nameKanji` / `nameKana` NOT NULL, 비밀번호 컬럼 없음 | 2계층 구조 자체는 일치. app1은 메일을 사람의 유일 키로서 필수로 갖고, `deleted = true`인 행도 메일을 점유한다 |
| 지원자 × 모집 | `JobCandidate`. 초대 코드·진행 상황·외부 ID·입장 설정을 이 1계층에 집약 | `job_applicants`(`applicant_id` / `client_entry_id` / `is_loginless`만). 진행 상황은 `user_entry_movie_sessions`, 면접은 `interview_sessions`, 플로 총괄은 `user_recruitment_flow_sessions`로 분리 | 계층은 대응하지만, app0이 1개 테이블에 갖는 것이 app1에서는 3개 이상의 테이블에 분산. app1은 자식 테이블의 부모 지정이 `job_applicant_id`와 `(user_id, job_id)`의 2계통 병존 |
| 초대 코드 | `JobCandidate.invitation_code`(required). URL의 경로 세그먼트이자 `session.password` | `user_entry_movie_sessions.invitation_code`(`VarChar(50)` nullable·비부분 UNIQUE). 쓰기 0건, 대응하는 URL 라우트도 없음 | 저장 공간은 있지만 미사용. 게다가 단위가 「녹화 전형 세션」이고 부모의 `job_applicant_id`가 비부분 UNIQUE라서 **지원자 1 × 모집 1 = 1행 고정·논리 삭제 후 다시 만들 수 없음** |
| 엔트리 코드 | 모집 단위(`GET /entry_pages/{entryCode}`가 `job` 단수). 지원자용 응답에는 실리지 않는 일방통행 | `job_entry_movie_configs.entry_code`(`VarChar(50)` nullable·비부분 UNIQUE). src 참조 0건 | 저장 공간은 있지만 미사용. 게다가 **이 테이블의 단위는 모집 × 플로 단계**이며, 모집 단위가 되는 것은 `job_route_url_id IS NULL`인 행뿐 |
| 메일 대조 생략 | `skip_email_login`. JobCandidate의 영속 설정과 URL 쿼리의 이중 구조(타입이 boolean / string으로 불일치, FE는 쿼리 쪽만 참조) | 해당 컬럼 없음. `job_applicants.is_loginless`(684)가 이름상으로는 가깝지만, 입장 방식 전환 설정으로 쓰이는지는 미확인 | 존재하지 않음 |
| 메일 등록 필요 여부 | `email_registration`(boolean·required). `/i/` 경로의 응답에만 나타남 | 해당 컬럼 없음. `users.email`은 NOT NULL이므로 「메일 미등록인 사람」을 표현할 수 없음 | 존재하지 않음. 게다가 `users.email` NOT NULL + 글로벌 UNIQUE라는 전제와 충돌 |
| 응시 진행 상황 | `JobCandidate.interview_status`(3개 어휘 병존) + `submitted_results_count`(도출값으로 추정) | `user_entry_movie_sessions.interview_status`(`Int @default(0)`) + `interview_completed_at` / `intro_watched` / `interview_url_click_count` | 저장 공간은 있음. 어휘의 대응 관계는 app0 쪽의 실제 컬럼이 미확정이라 대조 불가 |
| ATS 쪽 후보자 ID | `client_entry_id` / `ats_candidate_id`. 둘 다 JobCandidate 레벨의 nullable string, 단위 차이 없음(동일 컬럼인지는 미확인) | `client_entry_id`가 3개 테이블에 분산. `ats_candidate_id` 컬럼은 존재하지 않고, `ats_id`는 `interview_sessions`와 `temporary_ats_sessions`에만 있음(FK / 유일 제약 없음) | 저장 공간은 있지만 유일성 설계가 다르다. app1의 `job_applicants.client_entry_id`는 테넌트 횡단·단독 컬럼의 부분 UNIQUE이며, 기업 스코프를 갖는 것은 `user_company43_entry_management_survey_respondents.(company_code, client_entry_id)`뿐 |
| 메일 없이 초대를 발행하는 API | `POST /oauths/job_candidate_invitations`(`Create JobCandidate without email`). `interview_url`을 반환 | 해당 엔드포인트 없음. ATS 경로는 `temporary_ats_sessions`에 임시 교환권을 만들고 `id`를 Cookie에 담는 방식 | 존재하지 않음 |
| 지원자의 메일 주소 | 사람(`Candidate` / `SessionCommon.email`) 쪽. 지원자용 `JobCandidate`에는 없음(ATS용 응답에서만 required) | `users.email` NOT NULL + 비부분 UNIQUE. `temporary_ats_sessions.email`(530)은 nullable이지만 읽기·쓰기 0건 | 두는 단위(사람)는 일치. 다만 app1은 필수이자 글로벌 유일이라 메일을 확보하지 못한 지원자를 표현할 수 없음 |

#### 차이의 분류

**1. 저장 공간은 있지만 쓰이지 않음**(만드는 것이 아니라 사용을 시작하는 이야기)

- `user_entry_movie_sessions.invitation_code` — 컬럼·UNIQUE·index까지 갖춰져 있고, 읽기 코드도 연결되어 있다. 쓰기와 검색이 0건
- `job_entry_movie_configs.entry_code` — 컬럼과 UNIQUE만. src 참조 0건
- `temporary_ats_sessions.registration_code` / `email` / `name` / `registration_type` — `registration_type`의 읽기 1곳(`src/app/(ats)/ats6/route.ts:121`) 이외에는 미사용
- 응시 진행 상황(`interview_status` / `interview_completed_at` / `intro_watched` / `interview_url_click_count`) — 가동 중

**2. 단위가 다름**(그대로는 전용할 수 없음)

- `invitation_code`를 두는 위치 — app0은 지원자 × 모집, app1은 녹화 전형 세션(지원자 1 × 모집 1 = 1행 고정, 다시 만들기 불가)
- `entry_code`를 두는 위치 — app0은 모집, app1은 모집 × 플로 단계(모집 단위는 `job_route_url_id IS NULL`인 행만)
- 지원자 × 모집 정보를 갖는 방식 — app0은 `JobCandidate` 1계층, app1은 `job_applicants` + `user_entry_movie_sessions` + `interview_sessions` + `user_recruitment_flow_sessions`
- `client_entry_id`의 유일성 스코프 — app1은 3개 테이블에 분산되어 테넌트 횡단·단독 컬럼／기업 스코프／제약 없음이 혼재
- 자식 테이블의 부모 지정 — app1 내부에서 `job_applicant_id` 계열과 `(user_id, job_id)` 계열이 병존

**3. 존재하지 않음**(새로 만들어야 함)

- 메일 대조 생략(`skip_email_login`에 해당)
- 메일 등록 필요 여부(`email_registration`에 해당). 또한 `users.email`이 NOT NULL이라 메일 미등록인 사람을 보유할 수 없음
- 메일 없이 초대를 발행하는 API(`POST /oauths/job_candidate_invitations`에 해당)
- 기업 단위로 입장 방식을 전환하는 설정 컬럼(`companies`에 해당 컬럼 없음)

**4. 실태가 미확정**(실제 DB를 보지 않으면 결정할 수 없음)

- `job_applicants`의 실제 DB의 유일 인덱스(선언의 4컬럼 UNIQUE만 있는지, 옛 `(user_id, job_id) WHERE deleted = FALSE`가 잔존하는지)
- raw SQL로 관리하는 부분 UNIQUE가 모든 환경에 실재하는지
- `job_entry_movie_configs.entry_code` / `temporary_ats_sessions.registration_type = 'pre_registered'`에 기존 데이터가 있는지
- app0 쪽에서 `client_entry_id`와 `ats_candidate_id`가 동일 컬럼인지
- app0 쪽의 `interview_status`가 DB상 어느 어휘 1개인지(①의 4개 값과 ②의 8개 값이 동일 컬럼인지)
- app0 쪽에서 `skip_email_login`이 JobCandidate에 영속화되어 있는지
- `invitation_code` / `entry_code`의 생성 규칙·길이·문자 종류·UNIQUE 제약(API 정의에 `maxLength` / `pattern` 기재가 없음)
- `job_applicants.is_loginless`의 실제 의미

#### 설계 전에 확정해야 하는 것

- 실제 DB의 `job_applicants` 유일 인덱스 목록(`SELECT indexname, indexdef FROM pg_indexes WHERE tablename = 'job_applicants';`). 특히 `job_applicants_user_id_job_id_key`의 잔존 여부를 환경별로 확인한다
- raw SQL로 관리하는 부분 UNIQUE(`companies_active_code_key` / `jobs_numeric_id_active_key` / `user_recruitment_flow_sessions_active_user_job_key` / `job_applicants_client_entry_id_active_key`)가 모든 환경에 실재하는지
- schema와 실제 DB의 전체 차이(`prisma migrate diff --from-schema-datasource --to-schema-datamodel`)
- `user_entry_movie_sessions`의 `job_applicant_id` / `invitation_code`의 UNIQUE가 실제 DB에서도 비부분인지
- `SELECT count(*) FROM job_entry_movie_configs WHERE entry_code IS NOT NULL;` — 기존 데이터의 유무
- `temporary_ats_sessions`의 `registration_type = 'pre_registered'` 행 수와 그 투입 경로(src에는 쓰기가 없음)
- `users.email`의 중복·대소문자 정규화 상황(비부분 UNIQUE라서 `deleted = true`인 행도 메일을 점유한다)
- app1(web / external-api) 쪽이 `job_applicants` / `temporary_ats_sessions`를 읽고 쓰는지
- app0 백엔드(Rails)의 `db/schema.rb`와 모델 정의 — 위의 「실태가 미확정」 중 app0 쪽 5개 항목
- `job_applicants.is_loginless`의 의미와, 현재 어느 경로가 `true`를 써 넣는지
- 초대 코드의 재발행·실효가 업무 요건으로 필요한지(필요하다면 현재의 비부분 UNIQUE로는 충족할 수 없음)

## 부록. 확인한 구현 위치

논점 본문에 흩어진 `file:line` 중 여러 논점에 걸친 것만 모은다(전건을 다시 싣지는 않는다).

### 인증·세션의 중추

| 위치 | 무엇을 확인할 수 있는가 |
| ----------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------- |
| `src/libs/auth-options.server.ts:206-286` | 3개 provider(Cognito credentials / loginless credentials / CognitoProvider)가 단일 `config`에 함께 있음. 서비스별 설정 파일은 없음 |
| 같은 `:320-394` | jwt callback. `company_code`/`job_code` cookie → job 해석 → `temp_session_id_{c}_{j}`의 소비와 **DELETE** |
| 같은 `:396-412` | loginless 분기의 jwt. `hasProfile`을 반환하지 않음 |
| 같은 `:443-484` | `job_applicants` 자동 생성(`applicantId = clientEntryId ?? atsId`, `isLoginless: false`) |
| 같은 `:513-546` | session callback. `token.email`로 `users`를 다시 조회 |
| `src/libs/session-token.ts:13-46` | `SessionTokenPayload`의 전 필드. HS256 / 기본 30분. `job_applicants.id`는 실리지 않음 |
| `src/libs/get-trial-session.ts:9-39` | 서명 없는 Cookie로부터의 Session 합성 |

### middleware

| 위치 | 무엇을 확인할 수 있는가 |
| ------------------------------------------- | --------------------------------------------------------------------------------------- |
| `src/middleware.ts:14-29` | 체인 합성 순서(`saveQueryParams` → `saveAtsQueryParams` → `authGuard` → …) |
| 같은 `:57-75` | `authorized`의 공개 경로(`/` `/sign-in` `/loginless` `/try*` `/api/*` `/controller/*`) |
| 같은 `:83-96` | `ensureCsrfCookie`(`__csrf`의 유일한 발행처) |
| 같은 `:97-119` | matcher. **입구 URL을 하나도 포함하지 않음**／`/loginless`는 포함 |
| `src/middleware/auth-guard.ts:52-99` | `isPublicPage`의 리터럴 목록·service1 분기의 early return |
| `src/middleware/save-query.ts:5, 32-68` | Cookie화(30일·`sameSite:'lax'`·`httpOnly` 지정 없음) |
| `src/middleware/save-ats-query.ts:15-63` | `ats` / `compound_id`만 수집. `SERVICE_TYPE !== 'entry'`이면 no-op |
| `src/middleware/trial-anonymous-id.ts:9-38` | `/try` 하위에서만 서명 없는 uuid Cookie를 1년으로 발행 |

### 입구 라우트와 세션 발행 API

| 위치 | 무엇을 확인할 수 있는가 |
| --------------------------------------------------------------------------------------------- | --------------------------------------------------------------------- |
| `src/app/(ats)/{ats1,ats1/v2,ats2,ats4,ats3,ats6}/route.ts` | 각 입구의 식별자 수령·임시 세션·Cookie·303 이동 대상(목록은 논점 3(a)) |
| `src/app/(service2)/service2/route.ts:7-14, 39-45, 74-84, 96-105` | 상수 하드코딩·`__csrf` 자체 발행·`service2_id` 주석 처리 |
| `src/app/api/ats/{ats1,ats2,ats4,ats3,ats6}/loginless/session/route.ts` | 검색 키 3종·TTL·더미 메일·User 생성 방법의 차이 |
| `src/app/api/(service2)/service2/loginless/session/route.ts:83-99, 103-107, 132-134, 145-152` | JobApplicant를 만들지 않음·SERVICE_TYPE 404·company/job을 null로 |
| `src/components/contents/loginless-entry/loginless-entry.tsx:20-28, 46-60, 86-123, 152-166` | 엔드포인트 표·무효화된 Cookie 검사·input 0개·남겨 둔 주석 |
| `src/libs/ats/get-enter-name-path.ts:3-11` | ATS 종류 → 동의 후 이동 대상의 대응표 |
| `src/types/ats-integration.ts:5-16, 47-73` | ATS 종류 상수와 `ATS_PARAM_MAPPING`(ats1 이외는 미참조) |
| `src/utils/ats-integration.ts:6-16, 21-23, 36` | `validateAtsType`이 `'ats1'`만 통과시킴 |

### DB 스키마·마이그레이션

| 위치 | 무엇을 확인할 수 있는가 |
| -------------------------------------------------------------- | ----------------------------------------------------------------------------------- |
| `prisma/schema.prisma:12-46` | `users.email` 글로벌 `@unique` |
| 같은 `:94-159` | `Job`의 설정 계열 컬럼(`skip_email_login`을 추가할 수 있는 형태) |
| 같은 `:215-244` | `JobRouteUrl.stepAccessUid` |
| 같은 `:280-317` | `InterviewSession`(`userId` 필수 FK·`jobApplicantId` nullable) |
| 같은 `:516-541` | `TemporaryAtsSession`(`registrationType` / `registrationCode` / `email` / `name`) |
| 같은 `:675-705` | `JobApplicant` |
| 같은 `:707-730` | `UserEntryMovieSession.invitationCode` |
| 같은 `:1245-1279` | `JobEntryMovieConfig.entryCode` 외 공개 제어 컬럼 |
| `prisma/migrations/20251018084300_.../migration.sql:25` | 2컬럼 부분 unique의 CREATE |
| `prisma/migrations/20260530004656_.../migration.sql:8, 11` | 3컬럼 unique의 DROP과 4컬럼 unique의 CREATE |
| `prisma/migrations/20260816000000_.../migration.sql:1-6` | `client_entry_id` 단독 부분 unique + 「테넌트 횡단으로 유일」 주석 |
| `prisma/migrations/20260520013100_.../migration.sql:5, 28, 31` | `invitation_code` 추가와 unique |

### 다른 저장소

| 위치 | 무엇을 확인할 수 있는가 |
| ---------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------ |
| `app1/services/external-api/app/services/job_candidates/main.py:120-141, 204-220, 287-303, 310-314` | 입구 URL 생성·사전 등록 행 쓰기·멱등 판정·`applicant_id` 대조 |
| `app1/services/external-api/app/services/applicant_notifications/main.py:16, 39-60` | SMS 140자 상한 |
| `app1/services/web/src/libs/user-entry-movie-sessions.server.ts:12-17` | `{DOMAIN}/entry-movie/v/{invitationCode}` 생성(= 초대 코드 채번 쪽) |
| `app1/services/web/src/libs/job-entry-movie-configs.server.ts:728-734` | `{DOMAIN}/entry-movie/ov/{entryCode}` 생성 |
| `app1/services/web/src/types/ats-integration.ts:5-10` | ATS 종류의 허용 집합이 frontend보다 좁음 |
| `app1-ai-backend/app/services/ats/ats1/webhook.py:103-118` | `!= "ats1"`이면 복귀 경로 webhook이 조용히 no-op |

## 부록. 미확인·확인 방법

이 저장소에서는 판정할 수 없는 것과, 리포트 사이에서 기술이 어긋난 항목.

### 기술이 어긋난 항목

| # | 항목 | 어긋남의 내용 | 확인 방법 |
| ----- | ------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **A** | `job_applicants`의 부분 유니크 `(user_id, job_id) WHERE deleted = false` | **해석 1**: Prisma 스키마(`:700`)는 4컬럼 unique만 선언하고 있어, **스키마와 마이그레이션이 어긋나 있을 가능성**이 있다. **해석 2**: 이 index는 `20251018084300`에서 생성되었고 **DROP하는 migration이 존재하지 않으므로**(`grep -rn "job_applicants_user_id_job_id" prisma/migrations`의 히트는 4행뿐) **지금도 살아 있다**. 코드 쪽은 1을 전제로 작성된 곳(ats2 / ats3 / simple)과 4컬럼 unique를 전제로 한 곳(ats4 / ats6)이 혼재하며, 어느 해석이든 「실제 DB를 보지 않으면 확정되지 않는다」는 점은 공통 | 각 환경의 AlloyDB에서 `SELECT indexname, indexdef FROM pg_indexes WHERE tablename = 'job_applicants';`. **stg는 db-migration Job이 digest 고정이라 새 migration을 가져오지 않는 경우가 있으므로, 환경마다 어긋나 있을 가능성이 있다** |
| **B** | `user_entry_movie_sessions.invitation_code`가 실제로 채번되고 있는지 | **둘 다 맞다.** app1-frontend는 항상 NULL로 만들지만(`src/libs/entry-movie-session.server.ts:122`), **채번 쪽은 별도 저장소 `app1/services/web`**이며 `{DOMAIN}/entry-movie/v/{invitationCode}`를 생성한다(`src/libs/user-entry-movie-sessions.server.ts:12-17`). 남은 미확인점은 「**운영에 `invitation_code IS NOT NULL`인 행이 있는가**」, 즉 배포 완료된 초대 코드 URL이 실재하는데 받는 곳이 없어 404가 되고 있는지 여부 | 운영 AlloyDB에서 `SELECT count(*) FROM user_entry_movie_sessions WHERE invitation_code IS NOT NULL;`. 0건이면 미배포 |

### DB를 보지 않으면 확정되지 않는 것

| # | 미확인 사항 | 확인 방법 |
| --- | -------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1 | `job_entry_movie_configs.entry_code`에 실제 데이터가 들어 있는지 | `SELECT count(entry_code) FROM job_entry_movie_configs;`, 그리고 `app1`의 `services/web`에서 `entry_code`를 grep |
| 2 | ATS6 사전 등록 행의 `expiresAt`(TTL). external-api 코드상으로는 1년이지만 실제 데이터는 미확인 | dev의 `temporary_ats_sessions`에서 `registration_type='pre_registered'` 행의 `created_at`과 `expires_at`의 차이를 확인 |
| 3 | ats5의 사전 등록 행이 `ats_integration='ats6'`으로 만들어지고 있는지(`(ats)/ats6/route.ts:122`는 `ATS_TYPE_ATS6` 고정으로 검색) | `SELECT ats_integration, registration_type, count(*) FROM temporary_ats_sessions GROUP BY 1,2;`, 또는 `app1`의 `services/external-api/docs/api-spec/ats5` |
| 4 | 같은 후보자 ID가 다른 기업에서 실제로 충돌한 실적(논점 1(c)-1의 귀결이 발생했는지) | `SELECT split_part(email,'@',1) AS id_part, count(*) FROM users WHERE email LIKE '%.loginless.com' GROUP BY 1 HAVING count(*) > 1;` 및 `job_applicants`를 `job_id`로 DISTINCT 집계 |
| 5 | `jobs.code`의 운영 값의 성격(development seed 233건은 사람이 읽을 수 있는 슬러그였음) | `prisma/seeds/production/data/jobs.json`, 또는 `SELECT code FROM jobs LIMIT 50` |
| 6 | 각 경로가 실제로 운영에서 사용되는 양(ats1 v1이 살아 있는지, service2의 재방문 비율 등) | Cloud Logging에서 `/ats1` `/ats1/v2` `/ats2` `/ats4` `/ats3` `/ats6` `/service2`의 303 건수를 집계(log-collection 스킬의 `fetch_logs.sh`) |
| 7 | 운영에서 실제로 배포 완료된 URL의 실제 수와 내역(어느 기업이 어느 입구를 쓰는지) | `companies.ats_integration` / `jobs`를 운영 AlloyDB에서 집계(`company-settings-ops` skill의 절차를 따름) |

### 다른 저장소·외부 설정을 보지 않으면 확정되지 않는 것

| # | 미확인 사항 | 확인 방법 |
| --- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------- |
| 8 | `temporary_ats_sessions.email` / `name`에 지원자의 **실재 메일**이 들어 있는지(들어 있다면 「실재 메일을 DB에 갖고 있는데 `users.email`에는 들어 있지 않은」 상태) | `app1/services/external-api`의 사전 등록 API 요청 정의와 INSERT를 읽는다 |
| 9 | Cognito 초대 메일 템플릿의 문구와, 임의 파라미터를 끼워 넣을 수 있는지 | Cognito User Pool의 `MessageTemplate` 설정(AWS 쪽 IaC), 및 SES 템플릿 목록(`AWS_SES_EXISTING_USER_TEMPLATE`의 실제 값) |
| 10 | app0(APP0_Frontend) 쪽 `invitation_code`의 생성 사양(자릿수·문자 종류·난수원·충돌 재시도·실효) | APP0_Frontend / app0 백엔드의 해당 구현 |
| 11 | `interviewSettings`(`JobInterviewConfig`의 JSON)를 web 쪽이 써 넣는지 | `app1`의 `services/web`에서 `interviewSettings`를 grep |
| 12 | `APP_URL`(external-api)과 `NEXT_PUBLIC_APP_DOMAIN`(web)의 각 환경 실제 값 | `app1-gcp-infra` / `app2-gcp-infra`의 Cloud Run env, 또는 `gcloud run services describe` |
| 13 | ATS3의 「AI 면접 URL 발행 API」의 구현 예정·별도 저장소에서의 착수 상황(3개 저장소 모두 `ats3_applicant_id` / `interview_type_key`는 0건) | `docs/ats/ats3/reference/API사양서①-AI면접URL발급.md`의 Notion 원본, 및 `app1`의 Backlog / PR |
| 14 | 각 ATS의 입구 URL을 ATS 관리 화면의 어디에 등록하는지(화면명·등록자 롤) | ATS1 관리 화면 / 개발자 화면을 실기기로 확인, 또는 영업·CS에 확인 |
| 15 | `origin/feature/entry-movie`의 초대 코드 라우트가 어느 PR에 대응하고, 언제 머지될 예정인지. `origin/chore/entry-movie-remove-env-guard`의 상태 | `gh pr list --search "entry-movie" --state all` |
| 16 | `simple`(PR #5158)의 최종형. 본 조사는 `origin/feature/2181-ats-simple-integration`의 현시점 내용 | `gh pr view 5158 --json headRefName,state,files` |

### 실기기로 확인하지 않으면 확정되지 않는 것

| # | 미확인 사항 | 확인 방법 |
| --- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 17 | `/loginless` 직접 호출(ats3 / ats6 / simple에서 임의의 `client_entry_id`)이 실제로 입장까지 통과하는지(논점 3(c)-11·논점 4(c)) | dev(IP 허용하)에서 `GET /loginless?company_code=…&job_code=…&ats_integration=ats3&client_entry_id=임의값`을 열고, 동의를 누른 뒤 `/interview-setup/enter-name-loginless`에 착지하는지 |
| 18 | 트라이얼 Cookie 바꿔치기의 실제 동작(논점 4(d)). `anonymous_user_id=<타인의 users.id>`로 `POST /api/users/<same id>`가 200을 반환하는지 | 로컬 또는 dev에서 cURL 1번 |
| 19 | `/service2` route handler에 SERVICE_TYPE 가드가 없는 것의 실제 동작(entry 배포에서 `/service2?client_entry_id=x`를 호출하면 `temporary_ats_sessions`에 `service2` 행이 만들어지는지) | dev에서 실측(IP allowlist 있음) |
| 20 | `session.user.id`가 없는 상태의 취급. 더미 User가 논리 삭제된 경우의 동작(`deleted` 플래그를 보지 않음) | 로컬에서 `users.deleted`를 세우고 session callback(`auth-options.server.ts:518`)의 동작을 확인 |
| 21 | `docs/to-p/integration-guide.md:19-21`의 「POST」 기술이 오래된 것일 뿐인지, 과거에 POST 구현이 존재했는지 | `git log -p -- 'src/app/(service2)/service2/route.ts'` |
| 22 | `/try/*` 하위의 각 화면이 entry 계열 컴포넌트를 어디까지 공유하는지(`try/interview/self-pr` `try/feedback-report`는 미추적) | 각 `page.tsx`의 import를 따라간다 |
