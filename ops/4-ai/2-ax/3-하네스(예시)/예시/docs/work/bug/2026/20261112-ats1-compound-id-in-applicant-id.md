# Ats1 로그인리스에서 연계용 compound_id가 표시용 applicant_id에 들어간다

작성일: 2026-11-12
최종 갱신: 2026-11-13
상태: 진행 중
시작점: 사내 요청(Slack)

## 이 파일의 역할

어느 경로에서 무엇이 일어나고 있는지, 원인이 무엇인지, 수정이 필요한지를 둔다. 수정 설계는 discussion → plan에 둔다.

- 하류: `discussion/2026/20261112-ats1-compound-id-in-applicant-id.md`
- 관련: PR #6315(같은 문제에 대한 이전 수정. 충돌 때문에 다시 작성)

## 환경·증상

- 발견일: 2026-11-12(요청을 받은 날)
- 환경: production을 포함한 모든 환경(코드상의 동작이며 환경에 따른 차이는 없음)
- 대상 기업·모집: Ats1 로그인리스(`/ats1/v2`)로 입장하는 기업의 모집. 계기는 company23에서 온 "아젠다 v2의 개인정보 화면에서 ATS ID를 입력하게 하고 싶다"는 상담(PR #6315 본문)
- 재현 URL: Ats1에서 `/ats1/v2?company_code=<기업>&job_code=<모집>`에 POST로 입장한다
- 디바이스·브라우저: 무관
- 표시된 에러: 없음

### 재현 절차·재현성

코드를 읽고 파악한 절차. 환경에서 재현해 보지는 않았다.

1. Ats1에서 `/ats1/v2`로 입장해 로그인리스로 면접에 들어간다
2. `job_applicants.applicant_id`에 compound_id가 들어가고 `client_entry_id`는 빈 값이 된다
3. web 면담 로그의 ATS ID 란에 compound_id가 나온다
4. 지원자 ID 입력 화면 또는 아젠다 v2 개인정보 화면의 ATS ID 항목을 열면 초깃값에 compound_id가 들어 있다
5. 지원자가 다른 값을 입력해 저장하면 `applicant_id`가 입력값으로 덮어써진다
6. 같은 compound_id로 재입장하면 기존 응모를 찾지 못해 새 User와 응모가 만들어진다

재현율: 매번(코드상)

### 기대값과 실제 동작

| 항목 | 기대값 | 실제 동작 |
| -------------------- | ----------------------------------- | ----------------------- |
| compound_id 저장 위치 | 연계용 `client_entry_id` | 표시용 `applicant_id` |
| 기업 화면의 ATS ID | 지원자가 입력한 ID(미입력이면 빈 값) | compound_id |
| 입력란의 초깃값 | 빈 값 | compound_id |
| 입력 후 재입장 | 같은 User·같은 응모 | 새 User와 응모 |

### 원문

요청자(사내)에게서 Slack으로 받은 요청. 배경 스레드: https://company1.slack.com/archives/C0000000004/p0000000000000000?thread_ts=0000000000.000000&cid=C0000000004

> 일전에 조회에서 잠깐 이야기한 건에 대한 요청입니다mm
> Ats1 연계에서 연계용 ID와 표시용 ID를 올바르게 기록하도록 수정 부탁드립니다. 11/18 릴리스에 넣고 싶어서 끼워 넣기 작업이 됩니다:bow:
>
> Ats1은 공모형(초대 코드가 아니라 temp ats session을 사용하는 로그인리스)이며 push형 연계입니다. POST로 받은 compound_id를 사용해 복로에서 결과를 Ats1에 push하고 있습니다. 지금은 이 compound_id를 표시용 applicant_id에도 넣어 버려서 표시 쪽에서 문제가 생기고 있습니다.
>
> 한 번 만든 PR이 있는데 충돌이 나 있어서, 따로 다시 만들어 주셔도 괜찮습니다!
> https://github.com/company1/app1-frontend/pull/6315

## 사실

### 타임라인

| 날짜 | 이벤트 | 출처 |
| ---------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------- |
| 2025-12-01 | Ats1 로그인리스 route 작성(`applicant_id`에 compound_id를 넣음) | `git log`(0547a3bfe) |
| 2026-07-21 | `job_applicants.client_entry_id` 추가. 그 시점의 `is_loginless = true`·`client_entry_id`가 빈 값·`applicant_id`에 `_`를 포함하는 행에 `applicant_id` 값을 옮겨 적었다 | `prisma/migrations/20260721170000_add_job_applicant_client_entry_id/migration.sql` |
| 2026-10-19 | 같은 모집의 유효한 응모에서 `client_entry_id`를 1건까지로 하는 부분 unique index 추가 | `prisma/migrations/20261019182450_scope_job_applicants_client_entry_id_unique_by_job/migration.sql` |
| 2026-11-09 | PR #6315 작성(재입장 대조를 `client_entry_id`로 하는 수정. `applicant_id`에도 compound_id를 넣은 채) | PR #6315 |
| 2026-11-12 | 요청 접수. `release/20261118`에는 재입장 대조를 같은 회사·같은 모집·로그인리스 행으로 한정하는 수정(ba509cda8)이 들어가 있다 | 요청 원문, `git log origin/release/20261118` |

### 코드 조사

app1-frontend는 `origin/release/20261118`, app1(web)은 `origin/release/20261118`을 읽었다.

- 쓰기
  - `src/app/(ats)/ats1/v2/route.ts`: POST의 `compound_id`를 `temporary_ats_sessions.compound_id`에 저장한다. Ats1에서 오는 ID는 이것뿐
  - `src/app/api/ats/ats1/loginless/session/route.ts:123-128`: 신규 생성 시 `applicantId: compoundId`로 응모를 만든다. `clientEntryId`는 넣지 않는다
  - `src/app/api/ats/ats1/loginless/session/route.ts:168-176`: 재입장은 `applicantId = compoundId`(유효·로그인리스·같은 모집·같은 회사)로 찾는다
  - `src/app/api/ats/ats1/loginless/session/route.ts:216,221`: 세션 토큰의 `providerAccountId`와 `atsId`에 compound_id를 싣는다
  - `src/libs/auth-options.server.ts:933`: 로그인해서 들어오는 경로(`/ats1`)에서는 전 ATS 공통의 로그인 처리가 `applicantId: token.clientEntryId ?? token.atsId`로 응모를 만든다. Ats1에서는 여기에도 compound_id가 들어간다
- 표시·입력
  - `src/components/features/enter-name-with-applicant-id-form/enter-name-with-applicant-id-form.tsx:52`: 지원자 ID 입력 화면의 초깃값에 `applicant_id`를 넣는다
  - `src/libs/entry-movie-additional-answer.server.ts:662-667`: 아젠다 v2 개인정보 화면의 ATS ID 항목 답변을 `applicant_id`에 옮긴다
  - `src/libs/entry-movie-additional-answer.server.ts:677`(`applyAtsIdValue`): 같은 항목의 초깃값을 `applicant_id`로 치환한다
  - web `src/libs/composites/interview-log/list.server.ts:81`, `conditions.server.ts:22`: 모집 단위 면담 로그의 ATS ID는 `applicant_id`
  - web `src/libs/composites/interview-log/conditions.server.ts:25`, `src/utils/interview-log/ats-id.ts:14`: 기업 단위 면담 로그의 ATS ID는 `client_entry_id`를 우선하고, 비어 있으면 `applicant_id`
- Ats1로의 결과 전송
  - `src/services/ats/ats1/webhook.ts`, `src/services/ats/ats1/file-upload.ts`: 수신처는 `interview_sessions.ats_id`. `job_applicants`는 읽지 않는다
- 그 밖의 ATS
  - `src/app/api/ats/ats3/loginless/session/route.ts`, `src/app/api/ats/ats2/loginless/session/route.ts`: "applicantId는 지원자 번호 입력 화면에서 덮어써질 수 있으므로 ATS 연계 대조에는 clientEntryId를 사용한다"며 `client_entry_id`에 넣어 대조하고 있다
  - web `src/libs/ats-report-access.server.ts`: "ATS 식별자는 client_entry_id 컬럼이 정본"이라고 하며, 찾지 못할 때만 `applicant_id`로 다시 조회한다

변경했을 때의 영향 조사는 세션의 scratchpad(`ats1-impact-A-client-entry-id.md` / `ats1-impact-B-interview-sessions.md` / `ats1-impact-C-agenda-v2-ats-id.md`)에 정리했다. 요점은 discussion의 논점별 배경에 쓴다.

### 확정 사실

- Ats1 로그인리스는 연계용 compound_id를 표시용 `applicant_id`에 넣고, `client_entry_id`에는 아무것도 넣지 않는다
- 재입장 대조는 `applicant_id`로 하고 있으며, `applicant_id`는 지원자의 입력으로 덮어써진다
- 지원자 ID 입력 화면과 아젠다 v2 개인정보 화면의 ATS ID 항목은 `applicant_id`를 초깃값으로 하므로 compound_id가 나온다
- Ats1로의 결과 전송은 `interview_sessions.ats_id`를 사용하며 `job_applicants` 값에 의존하지 않는다
- 운영에서 `applicant_id`가 덮어써진 Ats1 로그인리스 행은 0건(2026-11-09 시점. PR #6315의 조사 결과)
- 운영(2026-11-12 집계)에서 `applicant_id`에 Ats1의 compound_id가 들어간 유효한 행은 8개사 1,571행. 로그인리스(`/ats1/v2`)가 915행, 로그인해서 들어오는 경로(`/ats1`)가 656행. 8개사 모두 `companies.ats_integration`은 `ats1`. 그 밖에 `ats_integration`이 미설정인 기업 `ats1`에 1행이 있다. Ats1 행은 같은 user_id·job_id의 `interview_sessions`(`ats_integration = 'ats1'`)의 `ats_id`, 또는 같은 모집의 `temporary_ats_sessions`(`ats_integration = 'ats1'`)의 `compound_id`와 `applicant_id`가 일치하는 행으로 세었다

| 기업 | 행 수 | 로그인리스 | 로그인 | `client_entry_id`가 빈 값 | `client_entry_id` 있음 | 마지막 생성일 |
| ------------- | ---- | ------------ | -------- | ---------------------- | ---------------------- | ---------------- |
| company2  | 602  | 587          | 15       | 374                    | 228                    | 2026-11-05       |
| company39     | 554  | 5            | 549      | 552                    | 2                      | 2026-08-18       |
| company22-crew | 151  | 151          | 0        | 151                    | 0                      | 2026-11-11       |
| company71 | 117  | 71           | 46       | 117                    | 0                      | 2026-11-11       |
| company23  | 69   | 68           | 1        | 69                     | 0                      | 2026-11-11       |
| company63          | 33   | 33           | 0        | 32                     | 1                      | 2026-11-11       |
| company7       | 24   | 0            | 24       | 24                     | 0                      | 2026-03-19       |
| company72   | 21   | 0            | 21       | 21                     | 0                      | 2026-03-01       |

- app1-frontend의 배포와 migration은 병렬로 실행되며 어느 쪽이 먼저 끝날지는 정해져 있지 않다(`cloudbuild/web.yaml`. migration 작업은 기다리지 않고 기동한다)
- web은 배포할 때마다 seed 작업을 실행해 마스터를 CSV 값으로 덮어쓴다(web `cloudbuild.yaml`, `prisma/seeds/master/seed-from-csv.ts`)
- ATS6 로그인리스는 재입장 대조에 `applicant_id`를 사용한다(`src/app/api/ats/ats6/loginless/session/route.ts:64`)

### 미확정 사항

운영 데이터는 2026-11-12에 건수 집계를 1번만 실행했다(결과는 §확정 사실). 다음은 미확인.

- compound_id의 형식(무엇을 조합한 값인지). migration 주석에는 "밑줄을 포함한다"고 되어 있다
- Ats1로 입장하는 기업의 초대 코드 입장(`enable_invitation_entry`) 설정. PR #6315 본문에서는 2026-11-09 시점에 12개사 모두 비활성
- `applicant_id`를 마이페이지 ID 등으로 출력하는 dbt 리포트(`wt_report_for_company`, company10 / company25 / company73 / company32)의 대상 기업이 Ats1 로그인리스를 사용하는지
- company2 퍼널의 dbt 모델(`dbt/models/int/agg_company2_funnel_users.sql:55-61`)은 ats_id를 찾아내는 3단계에서 `applicant_id`를 사용한다. `applicant_id`가 빈 행에서 다른 단계(로그·면접 세션·임시 세션)로도 찾아낼 수 없는 로그가 있는지
- 아젠다 v2의 ATS ID 항목을 사용하는 기업 수
- PR #6315의 조사(2026-11-09 시점)에서는 `companies.ats_integration = 'ats1'`인 기업이 4개사로 되어 있었다. 이번 집계의 8개사와 차이가 나는 이유
- `/ats1/v2`의 임시 세션(`temporary_ats_sessions`)은 코드상으로는 삭제하지 않는다. 인프라 쪽에서 정기적으로 삭제하고 있는지

## 원인

Ats1 로그인리스 route를 만든 2025-12 시점에는 연계용 컬럼(`client_entry_id`)이 없어 compound_id를 `applicant_id`에 넣었다. 2026-07-21에 `client_entry_id`를 추가한 뒤 ats2·ATS3는 `client_entry_id`에 넣어 대조하도록 고쳤지만, Ats1의 route는 한 번도 `client_entry_id`를 쓴 적이 없다(`git log -S clientEntryId`로 해당 없음. `src/app/api/ats/ats1/loginless/session/route.ts:123-128,168-176`).

## 수정 필요 여부

필요.

- 영향 범위: Ats1 로그인리스로 입장하는 모든 응모(2026-11-12 시점 915행). 기업 화면의 ATS ID와 지원자 입력란의 초깃값에 compound_id가 나온다. 지원자가 ID를 입력하면 재입장 시 다른 User가 된다
- 결정해야 할 논점 후보(discussion에서 결정)
  - compound_id의 저장 위치와 `applicant_id`의 취급
  - 기존 응모(`applicant_id`에 compound_id, `client_entry_id`가 빈 값)의 취급
  - 동시 입장으로 유일 제약에 걸렸을 때의 처리
  - 로그인해서 들어오는 경로(`/ats1`)를 범위에 넣을지
  - `interview_sessions.ats_id` / `client_entry_id`에 대한 영향
  - 아젠다 v2의 ATS ID 항목을 ATS 연계 중에도 표시할지·이름을 어떻게 할지
