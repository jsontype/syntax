# Ats1의 연동용 ID와 표시용 ID를 분리해 기록 설계·구현 계획

작성일: 2026-11-12
최종 갱신: 2026-11-13
상태: 진행 중

## 이 파일의 역할

discussion의 결정에 기반한 설계와 구현 TODO를 둔다. 결정 경위는 discussion, 사실은 bug를 참조한다.

- 상류: `bug/2026/20261112-ats1-compound-id-in-applicant-id.md`, `discussion/2026/20261112-ats1-compound-id-in-applicant-id.md`
- 관련: PR #6315(이전 수정. 다시 만듦)
- 정본 리포지토리: app1-frontend(web 변경은 app1 리포지토리. TODO에 기재)

## 전제

Ats1의 로그인리스(`/ats1/v2`)에서 연동용 compound_id를 `client_entry_id`에 보유하고, 표시용 `applicant_id`는 지원자의 입력만으로 한다. 아울러 어젠다 v2의 지원자 기본 정보 항목(code=`ats_id`)을 Ats1 연동 기업에서도 쓸 수 있게 하고, 이름을 「연동용 ID」로 바꾼다. 코드와 기존 행의 복사는 11/18 릴리스(`release/20261118`)에 넣고, `applicant_id`를 비우는 SQL은 릴리스 후에 실행한다.

따르는 결정: D-1, D-2, D-4, D-5, D-6, D-7, D-8, D-9, D-11, D-14. D-3·D-10은 재검토에서 「재입장 시에는 비우지 않음」이 되었다. D-12·D-13은 미채택. D-15에 따른다(Step 2의 2번째 PR).

스코프 밖:

- 로그인해서 들어가는 경로(`/ats1`, `src/libs/auth-options.server.ts:933`). 이번 흐름이 끝난 뒤 별도로 대응한다(D-5)
- `interview_sessions.ats_id` / `client_entry_id`(D-6)
- 목록·CSV의 열 이름 「ATS ID」(바꾸지 않음)

## 설계

### 용어

- compound_id: Ats1이 채번해 입장 POST로 보내는 지원자 ID. Ats1로의 결과 전송 수신처
- 1단계 대조: `client_entry_id` = compound_id로 지원 건을 찾는 것
- 2단계 대조(fallback): 1단계에서 찾지 못했을 때, `client_entry_id`가 비어 있고 `applicant_id` = compound_id인 지원 건을 찾는 것

### 전체 순서

| 순서  | 무엇을 하는가                                                                                         | 언제                           | 끝난 후의 행 상태            |
| --- | -------------------------------------------------------------------------------------------------- | ------------------------------ | --------------------------------- |
| 1   | 수동 실행 SQL로 기존 행의 compound_id를 `client_entry_id`에 복사한다(`applicant_id`는 남김) | 11/18 릴리스 전과 직후       | 두 열 모두에 compound_id            |
| 2   | 코드를 배포한다. 새 지원 건은 `client_entry_id`에만 넣고, 재입장은 2단계로 대조한다                   | 11/18 릴리스                 | 새 행은 `client_entry_id`만 |
| 3   | SQL로 `applicant_id`가 `client_entry_id`와 같은 행의 `applicant_id`를 비운다. company23 → 전체 회사  | 2의 코드가 운영에 나간 후     | `client_entry_id`만            |
| 4   | 2단계 대조를 삭제한다                                                                                 | 3을 전체 회사에 실행한 후의 릴리스 | 변하지 않음                        |

1과 2는 어느 쪽이 먼저 끝나도 된다. 복사 후에도 `applicant_id`에 compound_id가 남으므로, 옛 코드(`applicant_id`로 대조)든 새 코드든 행을 찾을 수 있다(D-14). 3은 반드시 2 뒤에 실행한다. 옛 코드는 `applicant_id`로 대조하므로, 먼저 비우면 재입장한 사람이 다른 User가 된다.

### 플로우

`POST /api/ats/ats1/loginless/session`의 지원 건 대조와 생성. 찾은 행은 고쳐 쓰지 않는다(D-2).

```mermaid
flowchart TD
  S[임시 세션과 모집을 검증] --> F1{1단계: client_entry_id = compound_id<br/>유효·로그인리스·같은 모집·같은 회사}
  F1 -- 찾음 --> U[그 지원 건의 User로 세션 발급]
  F1 -- 없음 --> F2{2단계: applicant_id = compound_id<br/>client_entry_id가 비어 있음·같은 조건}
  F2 -- 찾음 --> U
  F2 -- 없음 --> C[User를 만들고 지원 건을 생성<br/>client_entry_id = compound_id, applicant_id = 비움]
  C -- 성공 --> U2[만든 User로 세션 발급]
  C -- P2002 --> R[1단계로 다시 검색]
  R -- 찾음 --> U
  R -- 없음 --> E[500]
```

- 대조 조건(유효·로그인리스·같은 모집·같은 회사)은 2단계 모두 변경 전 대조와 같게 한다
- 2단계를 `client_entry_id`가 빈 행으로 한정하는 것은, `client_entry_id`가 있는 행의 `applicant_id`는 지원자의 입력값이라 타인의 compound_id와 일치해도 본인이 아니기 때문(D-11)
- 세션 토큰은 바꾸지 않는다. `providerAccountId`와 `atsId`는 `tempSession.compoundId` 그대로(D-6)

### 데이터

| 테이블.열                                          | 역할                          | 변경                                                                                     |
| ---------------------------------------------------- | ----------------------------- | ---------------------------------------------------------------------------------------- |
| `job_applicants.client_entry_id`                     | 연동용 ID. 대조에 사용       | Ats1의 로그인리스에서 compound_id를 넣는다. 기존 행은 수동 실행 SQL로 복사한다         |
| `job_applicants.applicant_id`                        | 표시용 ID. 지원자가 입력 | Ats1의 로그인리스에서는 비운 채 만든다. 기존 행의 compound_id는 릴리스 후 SQL로 비운다 |
| `user_additional_info_masters.name`(code=`ats_id`) | 개인정보의 항목명              | 「ATS ID」→「연동용 ID」. web 배포 시의 seed가 CSV 값으로 덮어쓴다(D-9)  |

복사 SQL과 비우는 SQL의 대상은 둘 다 「`deleted = false`·`is_loginless = true`이고 `applicant_id`가 Ats1의 compound_id인 행」. Ats1의 compound_id인지는 다음 중 하나로 판정한다.

- `interview_sessions`에 `ats_integration = 'ats1'`·`ats_id` = `applicant_id`·같은 `user_id`·같은 `job_id`인 행이 있음
- `temporary_ats_sessions`에 `ats_integration = 'ats1'`·`compound_id` = `applicant_id`·`job_code` = 그 지원 건 모집의 `jobs.code`인 행이 있음

복사 SQL은 `client_entry_id`의 부분 unique index(`job_applicants_job_id_client_entry_id_active_key`, `job_applicants_user_id_job_id_client_entry_id_active_key`)에 걸리는 행은 갱신하지 않고 남겨, 유니크 제약 위반으로 실패하지 않도록 한다. 남은 행은 2단계 대조로 찾을 수 있다.

### API·화면

- app1-frontend `POST /api/ats/ats1/loginless/session`: 요청·응답은 바꾸지 않는다
- web의 모집 어젠다(지원자 정보) 설정 화면: 「연동용 ID」 항목을 목록에 표시하는 것은 ATS 연동하지 않은 기업과 Ats1 연동 기업. 다른 ATS에서는 지금까지처럼 표시하지 않는다(D-7)
- web의 모집 생성·갱신 API와 기업의 ATS 연동 저장: 「연동용 ID를 표시하는 모집이 있으면 저장할 수 없음」 가드는 남긴다. Ats1은 연동하지 않은 기업과 같은 취급으로 한다. 미설정·Ats1에서 Ats1 이외 종류로 바꾸는 저장은 막고, 미설정과 Ats1 사이의 저장은 막지 않는다(D-8)
- 지원자 화면(어젠다 v2의 개인정보 화면): 항목명이 「연동용 ID」가 된다(마스터 변경에 따름). 표시 조건과 저장 위치는 바꾸지 않는다

## 대상

운영(`entry_interview_replica`)을 2026-11-13에 집계했다. Step 3과 Step 4의 SQL 대상은 Ats1의 로그인리스(`/ats1/v2`)로 만들어지고 `applicant_id`에 compound_id가 들어 있는 유효한 지원 건으로, 6개사·10개 모집·922행. 입장이 계속되고 있으므로 건수는 실행 시점에 다시 센다.

- 대상 행: Step 4에서 `applicant_id`를 비우는 행
- 복사할 행: 그중 `client_entry_id`가 비어 있어, Step 3의 SQL이 `client_entry_id`에 복사하는 행
- 복사 완료 행: 이미 `client_entry_id`에도 같은 compound_id가 들어 있는 행(2026-07-21의 migration으로 들어간 것)

| 기업          | 모집(`jobs.code`)                                  | 모집명(`jobs.title`)                       | 대상 행 | 복사할 행 | 복사 완료 행 | 최초 생성 | 최후 생성 |
| ------------- | ---------------------------------------------------- | -------------------------------------------- | -------- | ------------ | -------------- | ---------- | ---------- |
| company2  | `company2-452f73e6-ef65-483f-af36-6039f9910e1c`  | 1차(AI) 면접                               | 587      | 359          | 228            | 2025-12-16 | 2026-11-05 |
| company22-crew | `company22-crew-64f24f79-1eb6-4471-a9b0-794b7c5bb04c` | TTP 전형                                      | 99       | 99           | 0              | 2026-10-07 | 2026-10-23 |
| company22-crew | `company22-crew-23ec23b9-468d-4ec2-a73c-787d7caa97b0` | <2027년 학졸> 1차 면접                       | 55       | 55           | 0              | 2026-09-24 | 2026-11-13 |
| company22-crew | `company22-crew-e1bbc6f8-d4be-45e5-a59e-0fce9b8ca583` | 정규직 전환 전형                               | 1        | 1            | 0              | 2026-10-15 | 2026-10-15 |
| company71       | `company71-cddad442-366c-4a60-a26d-4719e93ed4fb`       | 2028년도 신입 채용                             | 73       | 73           | 0              | 2026-10-13 | 2026-11-12 |
| company23  | `company23-6094da02-ae08-437c-a4c7-b49d995e03f0`  | AI 면접                                       | 70       | 70           | 0              | 2026-10-13 | 2026-11-13 |
| company63          | `company63-9a0ff92c-78f0-485f-ab19-a3bdf17f5409`          | 【company63 주식회사】제2신졸 채용 면접         | 31       | 30           | 1              | 2026-05-01 | 2026-11-11 |
| company63          | `company63-38bc9f7d-c22b-460f-ad1a-0c4232cd7e6f`          | 경력 채용                                 | 2        | 2            | 0              | 2026-09-20 | 2026-09-30 |
| company39     | `company39-9cd465c2-c636-435e-aa2f-932916c07ebe`     | 2027년도 서비스직 신입 채용(하계 전형) AI 면담 | 2        | 2            | 0              | 2026-08-05 | 2026-08-05 |
| company39     | `company39-a37a198d-888f-42f2-ac19-f4c19ffbf203`           | 2027년도 서비스직 신입 채용 AI 면담            | 2        | 1            | 1              | 2026-05-19 | 2026-05-20 |
| 계            |                                                      |                                              | 922      | 692          | 230            |            |            |

복사할 행의 수는 유니크 제약을 피해 SQL이 건너뛰는 행을 빼기 전의 수. 건너뛰는 행의 수는 미확인이며, Step 3 갱신 후의 SELECT로 센다.

대상 외: 로그인해서 들어간 행(`/ats1`. 2026-11-12 집계로 656행. company39 549, company71 46, company7 24, company72 21, company2 15, company23 1)과, Ats1 이외 ATS의 행.

## TODO

### Step 1: app1-frontend의 Ats1 로그인리스 대조와 생성

- 리포지토리: app1-frontend, 브랜치 `fix/ats1-compound-id-to-client-entry-id`, base `release/20261118`
- [x] `src/app/api/ats/ats1/loginless/session/route.ts`: 신규 생성에서 `clientEntryId: compoundId`를 넣고 `applicantId`는 넣지 않는다(D-1)
- [x] 동: 1단계·2단계 대조. 찾은 행은 고쳐 쓰지 않는다(D-2)
- [x] 동: 2단계는 `client_entry_id`가 빈 행만 찾는다(D-11)
- [x] 동: 지원 건 생성의 P2002를 잡아 1단계로 다시 찾고, 그 User를 사용한다(D-4)
- [x] `src/app/api/ats/ats1/loginless/session/__tests__/route.test.ts`: 신규 생성, 1단계에서 발견, 2단계에서 발견, 찾은 행을 고쳐 쓰지 않음, 다른 회사·다른 모집·삭제됨·로그인리스가 아닌 행·`client_entry_id`가 있는 행을 가져오지 않음, 동시 입장의 P2002 케이스
- 확인 방법: 위 테스트(30건), type-check, lint, format. development에서 `/ats1/v2`로 최초 입장·재입장하고 `job_applicants`의 2개 열을 확인한다
- PR: company1/app1-frontend #6351

### Step 2: web의 어젠다 v2 「연동용 ID」 항목

- 리포지토리: app1(`services/web`), 브랜치 `fix/agenda-v2-ats-id-item-when-ats-integrated`, base `release/20261118`
- [x] 항목을 숨길지·가드로 막을지의 판정 `shouldHideAtsIdItem`을 `src/types/ats-integration.ts`에 둔다(ATS 연동하고 있고 Ats1이 아닐 때 true)(D-7)
- [x] 설정 화면에서 항목을 제외하는 조건을 `shouldHideAtsIdItem`으로 한다(`recruitment-flow/page.tsx` → `recruitment-flow.tsx` → `recruitment-flow-content.tsx` → `personal-info-content.tsx` → `use-personal-info.hook.ts`)(D-7)
- [x] 가드(`src/libs/jobs.server.ts`의 `findAtsIdEnabledJobsError`) 조건을 `shouldHideAtsIdItem`으로 하고, 문구의 항목명을 「연동용 ID」로 한다(D-8)
- [x] seed CSV의 항목명을 바꾼다(`prisma/seeds/master/csv/user-additional-info-masters.csv`의 `ats_id`의 name을 「연동용 ID」로)(D-9)
- [x] 위와 관련된 테스트를 고친다(미연동·Ats1·Ats1 이외의 3가지에서 항목 표시와 가드를 확인)
- 확인 방법: 테스트, type-check, lint, format. development에서 미연동·Ats1 연동·Ats1 이외 연동 기업의 모집을 열어, 지원자 정보 설정에 「연동용 ID」가 나오는지·안 나오는지와, ATS 연동 저장이 막히는지·안 막히는지를 확인한다
- PR: company1/app1 #3705

### Step 2-2: web에서 Ats1 기업에도 「ATS ID」 열을 표시

- 리포지토리: app1(`services/web`), 브랜치 `fix/ats1-show-applicant-id-column`, base `release/20261118`
- [x] `ATS_PARAM_MAPPING`의 Ats1 `shouldShowApplicantId`를 true로 한다(지원자 목록·면담 로그·면담 로그 CSV에 열이 나옴)(D-15)
- [x] 기한부 공유 URL의 리포트 화면에서는 Ats1 연동 기업의 ATS ID를 반환하지 않는다(`findSharedInterviewLogReportPageData`)(D-15)
- 확인 방법: 테스트, type-check, 품질 게이트. development의 Ats1 연동 기업에서 열이 나오는 것과, 공유 URL 화면에 ATS ID가 나오지 않는 것을 확인한다
- PR: company1/app1 #3731

### Step 3: 기존 행의 compound_id를 `client_entry_id`에 복사하는 SQL(수동 실행)

- 절차서: `docs/operations/manual/20261113-ats1-compound-id-to-client-entry-id.md`의 Step 1·2
- [ ] Step 1의 코드 릴리스 전에 전체 회사에 실행한다(`applicant_id`는 바꾸지 않으므로 지금 코드에서도 행을 찾을 수 있음)
- [ ] 릴리스 직전에 같은 SQL을 한 번 더 실행한다(복사되지 않은 행을 줄인 상태로 릴리스에 들어감)
- [ ] 릴리스 직후에 같은 SQL을 한 번 더 실행한다(직전 실행 후 코드가 전환되기까지 사이에 지금 코드가 만든 행을 거둠)
- [ ] 유니크 제약을 피해 복사하지 않은 행의 수를 기록해 둔다
- 확인 방법: 절차서의 갱신 전후 SELECT. UPDATE는 기존 migration을 모두 적용한 메모리상의 PostgreSQL(PGlite)에서, 대상이 되는 행·되지 않는 행(로그인 있음, 다른 `client_entry_id`, 중복, 삭제됨, Ats1 이외)을 만들어 확인해 두었다. dev에서 실행한 뒤 운영에서 실행한다
- 경위: 일단 migration(company1/app1-frontend #6367)으로 만들었으나, 릴리스 전에 수동 실행한다는 결정에 맞춰 클로즈했다

### Step 4: `applicant_id`의 compound_id를 비우는 SQL(수동 실행)

- 절차서: `docs/operations/manual/20261113-ats1-compound-id-to-client-entry-id.md`의 Step 3·4

Step 1의 코드가 운영에 나간 뒤에 실행한다. 지금 코드는 `applicant_id`로 대조하므로, 먼저 실행하면 재입장한 사람이 다른 User가 된다.

- [ ] company23(`company23`)에 실행하고, 재입장·면접·Ats1로의 결과 반송에 문제가 없는지 본다
- [ ] 문제가 없으면 전체 회사에 실행한다
- [ ] 실행했으면 `docs/operations/db-ops/`의 월별 파일에 실행 기록을 추가한다
- 확인 방법: 절차서의 갱신 전후 SELECT와 확인 포인트. 이 SQL은 실제 DB에서는 실행하지 않았으므로 dev에서 먼저 확인한다

### Step 5: 2단계 대조(fallback) 삭제

Step 4를 전체 회사에 실행한 후의 릴리스에서 한다.

- [ ] Step 3의 확인 SELECT로, `client_entry_id`가 빈 채 남은 행이 없는지 확인한다. 남아 있으면 그 행의 처리를 먼저 정한다
- [ ] `src/app/api/ats/ats1/loginless/session/route.ts`에서 2단계 대조를 삭제하고 테스트를 맞춘다
- PR: company1/app1-frontend #6370(#6351 위에 쌓아 두었다. #6351 머지 후 base를 `release/20261125`로 바꾼다)

### Step 6: 로그인해서 들어가는 경로(`/ats1`)

이번 대상 외(D-5). Step 5까지 끝난 뒤 별도로 대응한다. 같은 사람이 `/ats1`과 `/ats1/v2` 양쪽에서 들어갔을 때의 처리(D-12·D-13)를 그때 정한다.

### Step 7: QA

- [ ] QA 환경에서 다음을 확인한다
  - Ats1에서 `/ats1/v2`로 최초 입장하면 `client_entry_id`에 compound_id가 들어가고 `applicant_id`는 비게 된다
  - 같은 compound_id로 재입장하면 같은 User·같은 지원 건으로 들어갈 수 있다. `job_applicants` 행은 늘지 않고, 2개 열 모두 고쳐 써지지 않는다
  - 수정 전에 만든 지원 건은 Step 3의 SQL 후에 두 열 모두 compound_id가 들어 있다. 이 지원 건으로 재입장하면 같은 User로 들어갈 수 있고, 2개 열 모두 고쳐 써지지 않는다
  - SQL로 복사되지 않은 지원 건(`applicant_id`에 compound_id, `client_entry_id`가 비어 있음)으로 재입장해도 같은 User로 들어갈 수 있다
  - 어젠다 v2 개인정보 화면의 「연동용 ID」에 입력하면 `applicant_id`에 들어가고, 재입장해도 같은 지원 건으로 들어갈 수 있다
  - 면접 후 Ats1에 결과(webhook·PDF)가 도착한다
  - web: 미연동과 Ats1 연동 기업에서는 「연동용 ID」가 설정 화면에 나오고 ON / OFF를 저장할 수 있다. Ats1 이외 연동 기업에서는 나오지 않는다
  - web: 「연동용 ID」를 ON으로 한 모집이 있는 기업에서, 미설정·Ats1에서 Ats1 이외 종류로의 저장이 막힌다. 미설정과 Ats1 사이의 저장은 막히지 않는다

## 참조

- `src/app/api/ats/ats1/loginless/session/route.ts`
- `src/app/api/ats/ats3/loginless/session/route.ts`(P2002를 잡는 기존 방식)
- `src/app/api/ats/ats6/loginless/session/route.ts:64`(ATS6은 `applicant_id`로 대조한다)
- `src/libs/entry-movie-additional-answer.server.ts:662-667,677`
- `cloudbuild/web.yaml`(배포와 migration이 병렬로 실행됨)
- `prisma/migrations/20260721170000_add_job_applicant_client_entry_id/migration.sql`、`prisma/migrations/20261019182450_scope_job_applicants_client_entry_id_unique_by_job/migration.sql`、`prisma/migrations/20261009000000_scope_job_applicants_user_job_unique_by_client_entry_id/migration.sql`
- web `src/types/ats-integration.ts`(`shouldHideAtsIdItem`), `src/libs/jobs.server.ts`(`findAtsIdEnabledJobsError`)
- web `prisma/seeds/master/csv/user-additional-info-masters.csv:2`, `prisma/seeds/master/seed-from-csv.ts`, `cloudbuild.yaml`(seed 스텝)
- PR #6315
