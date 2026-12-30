# 서로 다른 이벤트(client_entry_id)에서의 재응시 가능 여부 확인·대응

> ✅ **2026-06-01 완료(최신·정본)**: task 1은 **FK 재설계를 취소하고 loginless로 pivot(안 B)했으며, loginless 구현 PR #4167을 main에 머지 완료**. `client_entry_id`마다 별도 계정을 발급하는 방식으로 **task 1(다른 이벤트 재응시)과 task 2(복수 계정일 때의 리포트 표시)를 한 번에 해결**. FK 재설계의 후속 PR(#4030~#4036)은 **전부 CLOSE 완료·브랜치 삭제 완료**. main에 머지된 #4029(FK 컬럼)·#4144(unique 확장)는 **남겨 둠**(#4144는 loginless가 의존하고, #4029 FK 컬럼은 미사용의 무해한 nullable 컬럼).
> 이후의 「## 최종 상태(2026-05-30 확정)」「## 구현 방침(2026-05-30 개정: FK 모델로 재설계)」 등 FK 재설계에 관한 기술은 **본 방식에서는 채택하지 않고 철수 완료**(이력으로 남겨 둠). 최신 방침은 바로 아래의 「## 방침 전환: loginless로 pivot」을 참조.
> 상태: ~~FK 모델로 재설계 완료 / DB 기반 **2건 모두 Merged (2026-05-30)**(#4029 FK 컬럼 추가 + #4144 unique 확장) / #4142 Closed(→#4029로 통합) / 후속 PR(#4030/#4032/#4033/#4034)을 최종 main에 재동기화 중~~ → **loginless로 pivot(2026-06-01) → loginless 구현 #4167 머지 완료·FK 재설계는 전부 철수 완료(#4030~#4036 CLOSE / #4029·#4144 남겨 둠).**
> 관련 진행 관리: [20260530-progress-management.md](./20260530-progress-management.md)
> 요건 정의서: [docs/ats/ats2/requirements/20260530_ats2-retake-by-client-entry-id.md](../../docs/ats/ats2/requirements/20260530_ats2-retake-by-client-entry-id.md)
> 구현 방침(상세): [20260519-ats2-retake-investigation.md](./20260519-ats2-retake-investigation.md)

## 방침 전환: loginless로 pivot(안 B 결정·구현 완료 / 2026-06-01)

> 본 섹션이 task 1의 **최신이자 정본**인 방침. 하류의 FK 재설계 섹션은 이력(**본 방식은 채택하지 않고 철수 완료**).
> 사실(머지 완료 PR·철수 완료 PR·schema 현황)과 남은 과제/추측을 명확히 구분한다. 확신도는 「확인 필요」 등으로 표시한다.

### 결정 사항

- task 1은 **FK 재설계(`JobApplicant`를 정본 엔티티로 FK 정규화하는 방식)를 취소**하고 **ats2를 loginless화(`client_entry_id`마다 별도 계정)하는 방식으로 전환했다**.
- 노림수: **task 1(다른 이벤트 재응시)과 task 2(복수 계정 응시 시의 리포트 표시)를 한 번에 해결**한다.
- **구현 완료: loginless 구현 PR #4167을 main에 머지 완료(2026-06-01).**

### 결정 근거(요점)

- 요건은 **email 유지를 필수로 하지 않는다**(명의 통합 불필요·지원자 대상 메일 없음·재로그인 없음 = 요건 §5.4 / §10).
- loginless는 요건의 "**다른 사람으로 취급한다**"에 부합한다(`client_entry_id`마다 별도 계정 = 별도 응시·별도 리포트).
- task 2의 복수 계정 문제도 loginless화로 **동시에 해소**될 전망(공통 대응).

### 구현 내용(PR #4167 / 머지 완료)

- **ats2 엔트리의 이동 대상 변경**: `src/app/(ats)/ats2/route.ts`를 `/loginless`로 이동하는 형태로 변경.
- **ats2 전용 loginless session API 신설**: `src/app/api/ats/ats2/loginless/session/route.ts`. Service2 방식의 결정론적 메일 `${client_entry_id}@ats2.loginless.com`을 `user.upsert`하고, `JobApplicant`는 `applicantId`로 find-or-create(P2002 내성 있음).
- **`loginless-entry.tsx`의 엔드포인트 분기**: `ats_integration`으로 ats2/ats1을 매핑(DEFAULT=ats1). 메일 도메인은 상수화.
- 효과:
  - **task 1**: 다른 `client_entry_id` → 다른 메일 → 다른 계정 = 별도 응시·별도 리포트 제출.
  - **task 2**: 동일 `client_entry_id` → 동일 메일 → `User.email` unique로 동일 계정에 수렴(복수 계정 문제가 DB 제약으로 해소). **메일 직접 입력 플로우(복수 계정의 근본 원인)가 폐지된다.**

### 전제(확인이 필요한 사항)

- **`client_entry_id`의 유일성**: 요건상 「UserID·모집 ID·이벤트 ID」 구성이라 거의 유일(ats2 사양으로 최종 확인 권장).
- **`client_entry_id`의 문자 종류·길이**: `User.email`은 `VarChar(191)` unique이므로, `client_entry_id`는 실질적으로 171자 이내·메일에 안전한 문자 종류라는 전제(실제 ID는 ~80자로 여유 있음, ats2 사양 확인 필요).

### FK 재설계 철수(완료)

> 계획이 아니라 **실행 완료**. 아래는 모두 실시된 사실.

- **#4030 / #4032 / #4033 / #4034 / #4035 / #4036**: 모두 **CLOSE 완료**(pivot 이유 코멘트 첨부). 원격/로컬 브랜치 삭제 완료.
- **#4029**(`interview_sessions` / `user_interview_counts`의 FK 컬럼 `job_applicant_id`): **main에 머지된 상태로 남겨 둠**. FK 컬럼은 미사용이지만 **무해한 nullable 컬럼으로 남겨 둠**(reverse migration으로 DROP하는 것은 선택 사항이며 운영 리스크 때문에 현재는 보류).
- **#4144**(`JobApplicant` unique를 `(userId, jobId, applicantId, deleted)`로 확장): **main에 머지 완료이며 반드시 남겨야 함**. **loginless 구현(#4167)이 이 확장 unique를 사용**하므로 옛 unique로 되돌리면 loginless가 깨진다.
- **머지된 migration의 취급**: "git revert로 파일 삭제"는 이력과 DB가 드리프트하므로 불가(필요하면 새 reverse migration을 만든다). → 결론: **남겨 둠**.

### 남은 과제·후속 조치(별도)

> 본 작업(loginless 구현 + 철수)의 스코프 밖. 필요에 따라 별도로 대응한다.

- **custom-result 표준 결과 화면의 연계 누락 우려**: `src/components/contents/custom-result/default-limited/result.tsx`가 main에서 여전히 `useAts1Integration` 그대로(다른 결과 화면 company4 / result-with-report / result-with-submission / feedback-history는 `useAtsIntegration`으로 전환 완료). ats2 기업이 이 화면에 도달하는 경우 ATS webhook 연계가 누락될 우려. 철수한 #3045 / #2996이 이 전환을 가지고 있었으나 철수 완료했으므로, **필요하면 새로 별도 조사·대응**.
- **#4029 FK 컬럼의 최종 처리**: 남겨 두는 것으로 확정할지, 나중에 reverse migration으로 DROP할지(현재는 남겨 둠).
- **ats2 `client_entry_id`의 사양 확인**: 유일성·문자 종류·길이(≤171).
- **별도 Issue(리뷰 지적·본 작업 스코프 밖)**: `src/app/api/feedback-reports/users/[userId]/route.ts:14`의 인가 조건 `if (!userId && userId === session.user?.id)`가 논리적으로 성립하지 않아 broken access control. **별도 수정 권장**.

### 구 ats2 webhook 계열·seed 브랜치 정리(완료)

- **#2996(CLOSED) / #3044(CLOSED 완료)**: 로컬 브랜치 삭제 완료.
- **#3045(webhook 연계 전환·OPEN이었음)**: CLOSE + 브랜치 삭제 완료.
- **#3986(demo-ats2 seed·OPEN draft였음)**: CLOSE + 브랜치 삭제 완료.
- ats2 관련 미머지 브랜치는 로컬/원격 모두 **철수 완료(잔존 없음)**.

## 최종 상태(2026-05-30 확정)

### main에 머지 완료된 DB 스키마(FK 모델 토대)

- **#4029 Merged**: `interview_sessions.job_applicant_id` / `user_interview_counts.job_applicant_id`를 **nullable 평 FK 컬럼**으로 추가(`userId` 바로 아래에 배치). `@@index` 있음.
- **#4144 Merged**: `JobApplicant @@unique([userId, jobId, deleted])` → **`@@unique([userId, jobId, applicantId, deleted])`**로 확장(client_entry_id마다 별도 JobApplicant 가능).
- 결과로서의 최종 스키마:
  - `JobApplicant`: unique `(userId, jobId, applicantId, deleted)` / `interviewSessions[]` + `userInterviewCounts[]`(**1:N**) / id는 MySQL `Int`·PG `BigInt`
  - `UserInterviewCount`: `jobApplicantId`는 **평 FK(`@unique` 아님)**, unique는 **`(userId, jobId, deletedAt)` 그대로**(jobApplicantId는 unique에 포함하지 않음)
  - `InterviewSession`: `jobApplicantId` 평 FK + `@@index`

### 확정된 설계 판단(후속 PR은 이를 따른다)

1. **식별은 JobApplicant 경유**. API는 `atsId` 쿼리 → `jobApplicant.findFirst({ where: { userId, jobId, applicantId: atsId, deleted: false } })`로 `jobApplicantId`를 해석하고, `userInterviewCount` / `interviewSession`을 `jobApplicantId`로 스코프. **해석할 수 없거나 null이면 `(userId, jobId)`로 fallback**(기존 동작 유지).
2. **`UserInterviewCount`의 `jobApplicantId`는 `@unique`로 하지 않는다**(soft-delete 경합 회피). 릴레이션은 **1:N**. `findFirst({ where: { jobApplicantId } })`로 참조(`jobApplicant.userInterviewCount` 단수 접근자는 **쓰지 않는다** = 존재하지 않음).
3. **비ATS(applicant_id NULL)의 DB 유일성은 느슨해지지만**, 앱의 findFirst→create로 중복 방지(합의 완료). 부분 인덱스는 넣지 않았다.

### 마이그레이션 생성의 교훈(MySQL)

- **MySQL에서는 `prisma migrate dev`를 쓸 수 없다**. FK(`job_applicants_user_id_fkey` 등)를 DROP/재추가하는 변경이면, Prisma의 diff 엔진이 `users`/`staffs`를 참조하는 다른 FK(`user_assignee_histories_*`)까지 spurious하게 ADD해 `1826` 중복으로 실패한다(schema와 이력 사이의 드리프트가 아니라 Prisma의 버릇. `migrate diff --from-migrations`에서도 발생).
- **깨끗한 생성은 `prisma migrate diff --from-schema-datamodel <before> --to-schema-datamodel <after> --script`**(이력 replay를 하지 않는 스키마 비교). 적용은 `migrate deploy`. PG는 `migrate dev` 가능.
- backfill / PG 부분 인덱스는 prisma가 어떤 방법으로도 생성하지 않는다 = 수동 추가가 필요한 유일한 예외.

### ⚠️ main의 seed 파손(#4144 머지로 드러남·수정 필요)

- `prisma/seeds/development/csv-dummy-data.ts:169`가 `jobApplicant.upsert({ where: { userId_jobId_deleted: ... } })` 그대로다. #4144에서 unique가 `(userId, jobId, applicantId, deleted)`로 바뀌어 복합 키 `userId_jobId_deleted`가 사라졌으므로 **타입/실행 시 에러**.
- **수정 필수**: `findFirst`(`userId, jobId, applicantId, deleted=false`) + `create`/`update`로 변경(nullable applicantId를 포함하는 복합 unique는 upsert의 where에 사용할 수 없으므로).
- 후속 대응으로 main에 반영한다.

## 개요

서로 다른 이벤트(`client_entry_id` = app0 내 `ats_id`)에서의 재응시가 가능한지 확인하고 필요한 대응을 수행한다.

## 배경·목적

ats2에서는 1개의 모집 ID에 여러 이벤트(본 전형 / 인턴십 등)를 연결할 수 있고, 이벤트마다 `client_entry_id`가 달라진다. 한편 app0 쪽의 동일 인물 판정은 `(User(email), Job(job_code))` 2축이며 `ats_id`는 판정에 쓰이지 않으므로, 다른 이벤트에서의 재응시가 사실상 불가능하다(제출 버튼을 누를 수 없다).

**목표: 식별 축을 `(userId, jobId, atsId)` 3축으로 확장해, `ats_id`가 다르면 별도 응시·별도 리포트 제출이 가능하게 한다.** 비 ATS(`ats_id=null`)는 기존 2축 그대로라 영향 없음. 자세한 내용은 요건 정의서·구현 방침을 참조.

## 관련 풀 리퀘스트

ats2 재응시 대응으로 조사 문서 → DB 스키마 → 인증 콜백 → API/배치 순으로 단계적으로 PR이 분할되어 있다. `ats_id`(= `client_entry_id` 기점)로 스코프를 나눔으로써 다른 이벤트에서의 재응시를 성립시키는 방침.

| PR | 제목 | base ← head | 상태 | 종류 |
| ------------------------------------------------------------- | ------------------------------------------------------------------------------------- | ------------------------------------------------ | -------------------------------------------------------------------------------- | --------------------------------------- |
| [#4027](https://github.com/company1/app1-frontend/pull/4027) | docs(work): ats2 재응시 요청 조사와 대응 방침을 정리한다 | main ← docs/ats2-retake-investigation | ✅ Merged (2026-05-19) / CI pass | 조사 문서 |
| [#4029](https://github.com/company1/app1-frontend/pull/4029) | feat(db): JobApplicant에 job_applicant_id FK를 추가해 응시 단위를 집약(FK 모델) | main ← feature/ats2-retake-db-schema | ✅ **Merged (2026-05-30)** / CI pass | DB 스키마(FK 컬럼 추가) |
| [#4142](https://github.com/company1/app1-frontend/pull/4142) | feat(db): interview_sessions / user_interview_counts를 JobApplicant에 FK로 연결한다 | main ← feature/ats2-retake-db-fk | ⛔ **Closed**(#4029로 통합) | DB 스키마(중복·철회) |
| [#4144](https://github.com/company1/app1-frontend/pull/4144) | feat(db): JobApplicant의 unique를 applicant_id 포함으로 확장(identity 분리) | main ← feature/ats2-retake-jobapplicant-identity | 🟡 Open(Draft) / mergeable / #4029 머지로 main으로 retarget 완료 / 리뷰 미승인 | DB 스키마(unique 확장·#4029에서 분리) |
| [#4030](https://github.com/company1/app1-frontend/pull/4030) | feat(auth): create new JobApplicant per client_entry_id | main ← feature/ats2-retake-auth-callback | 🟡 Open(Draft) / mergeable / CI(주요 check는 SKIPPED) / 리뷰 미승인 | 인증 콜백 |
| [#4031](https://github.com/company1/app1-frontend/pull/4031) | docs(work): PR #4024 (company4 ats2 자동 제출)의 QA 동작 확인 절차서를 추가 | main ← docs/pr4024-company4-ats2-verification | ✅ Merged (2026-05-19) / CI pass | QA 절차서 |
| [#4032](https://github.com/company1/app1-frontend/pull/4032) | feat(api): scope interview-count APIs by ats_id | main ← feature/ats2-retake-interview-count-api | 🟡 Open(Draft) / mergeable / CI(주요 check는 SKIPPED) / 리뷰 미승인 | API(면접 횟수) |
| [#4033](https://github.com/company1/app1-frontend/pull/4033) | feat(api): scope submission-state by ats_id | main ← feature/ats2-retake-submission-state | 🟡 Open(Draft) / mergeable / CI(주요 check는 SKIPPED) / 리뷰 미승인 | API(제출 상태) |
| [#4034](https://github.com/company1/app1-frontend/pull/4034) | feat(batch): aggregate auto-submission by ats_id | main ← feature/ats2-retake-batch | 🔴 Open(Draft) / CONFLICTING(DIRTY) / CI(주요 check는 SKIPPED) / 리뷰 미승인 | 배치(자동 제출 집계) |

> 전체 PR 작성자: dev1
> 상태는 2026-05-30 시점의 `gh pr view --json` 조회 결과. Open인 각 PR은 Draft이므로 Format/Lint/Test/Type Check가 `SKIPPED`(미실행)이고 `label`/`scan`만 `SUCCESS`. `mergeStateStatus=BLOCKED`는 Draft 해제·리뷰 승인 대기를 나타내며 코드 충돌과는 다른 개념(#4034만 `mergeable=CONFLICTING` / `mergeStateStatus=DIRTY`).
>
> **2026-05-30 추가 기재**: FK 모델의 토대인 **#4029(FK 컬럼 추가)가 main에 Merged**(중복이던 #4142는 Closed). DB 스키마는 「FK 컬럼 추가」(#4029·완료)와 「JobApplicant unique 확장」(#4144·Open) 2건으로 분할했다. #4029에서는 JobApplicant의 unique를 변경하지 않았다(unique 확장은 #4144가 담당).
> ⚠️ **seed로의 파급**: #4029 머지 시점에는 unique가 `(userId, jobId, deleted)` 그대로이므로 seed의 `jobApplicant.upsert({ where: { userId_jobId_deleted } })`는 그대로 동작한다(#4029 리뷰에서, 앞서 들어가 있던 `findFirst`+create/update로의 변경은 불필요하다고 하여 원래의 upsert로 revert 완료). 한편 **#4144에서 unique가 `(userId, jobId, applicantId, deleted)`로 바뀌면 `userId_jobId_deleted` 복합 키가 사라져 이 upsert가 타입 에러가 된다**. 따라서 **#4144에서는 seed 갱신(새 unique 키 대응 = `userId_jobId_applicantId_deleted` upsert 또는 `findFirst`+create/update)이 필수**. 현재 #4144의 diff에는 seed가 포함되어 있지 않으므로 추가가 필요.

## 현황 정리(2026-05-30 시점)

> 본 섹션은 사실(`gh` 조회 결과·요건/방침 문서의 기술)의 정리. 판단·추측은 「추측」이라고 명기한다.
> ⚠️ 유의: 하류의 「## 구현 방침(2026-05-30 개정: FK 모델로 재설계)」에서, 본 태스크는 `ats_id` 개별 스코프 방식에서 **`JobApplicant`를 정본 엔티티로 하는 FK 정규화 모델**로 방침을 이미 전환했다. 아래 PR 묶음(#4029~#4034)은 **그 구 방식에 기반한 구현**이며, 새 방침에서는 일부 재사용·일부 재작성으로 취급된다(자세한 내용은 「## 구현 방침」의 「기존 PR의 취급」 표를 참조). 본 섹션은 "현시점에 존재하는 PR의 있는 그대로의 상태"를 기록하는 것.

### 1. 요건·목표 요약

- 동일 지원자가 같은 모집(`job_code`)에 대해 **서로 다른 이벤트(= 서로 다른 `client_entry_id` / `ats_id`)에서 재응시하고 별도 리포트로 제출할 수 있게** 한다.
- 현재는 동일 인물 판정이 `(User(email), Job(job_code))` **2축**으로 `ats_id`를 사용하지 않아, 재응시 시 제출 버튼을 누를 수 없다.
- 이를 `ats_id`가 있는 경로에서는 **`(userId, jobId, atsId)` 3축**으로 확장한다(비 ATS = `ats_id=null`은 기존 2축을 유지하며 영향 없음).
- 면접 횟수 제한·채용 기업 화면·지원자 result 화면·자동 제출 배치도 `ats_id`(이벤트) 단위로 분리한다. webhook은 `session.atsId`에서 유래하므로 분리가 성립하면 자동으로 올바른 이벤트로 전송된다(확인만).
- 자세한 내용은 요건 정의서 [`docs/ats/ats2/requirements/20260530_ats2-retake-by-client-entry-id.md`](../../docs/ats/ats2/requirements/20260530_ats2-retake-by-client-entry-id.md) / 구현 방침 [`20260519-ats2-retake-investigation.md`](./20260519-ats2-retake-investigation.md)를 참조.

### 2. PR 진척(최신 `gh` 결과 요약)

| PR    | 종류 | state                   | Draft | mergeable       | CI                 | 리뷰 | 규모 |
| ----- | -------------------------- | ----------------------- | ----- | --------------- | ------------------ | --------------------------- | --------------- |
| #4027 | 조사 문서 | MERGED (2026-05-19)     | -     | -               | pass               | REVIEW_REQUIRED(머지 완료) | +393 / 1f       |
| #4029 | DB 스키마(FK 컬럼 추가) | **MERGED (2026-05-30)** | -     | -               | pass               | (머지 완료) | +90 / -46 / 5f  |
| #4142 | DB 스키마(중복·철회) | **CLOSED**              | Draft | -               | -                  | (#4029로 통합) | -               |
| #4144 | DB 스키마(unique 확장) | OPEN                    | Draft | MERGEABLE       | Draft라 미실행 | 미승인 | +22 / -2 / 4f   |
| #4030 | 인증 콜백 | OPEN                    | Draft | MERGEABLE       | 주요 check SKIPPED | 미승인 | +109 / -23 / 7f |
| #4031 | QA 절차서(별도 태스크) | MERGED (2026-05-19)     | -     | -               | pass               | REVIEW_REQUIRED(머지 완료) | +226 / 1f       |
| #4032 | API(면접 횟수) | OPEN                    | Draft | MERGEABLE       | 주요 check SKIPPED | 미승인 | +92 / -22 / 9f  |
| #4033 | API(제출 상태) | OPEN                    | Draft | MERGEABLE       | 주요 check SKIPPED | 미승인 | +135 / -22 / 7f |
| #4034 | 배치(자동 제출 집계) | OPEN                    | Draft | **CONFLICTING** | 주요 check SKIPPED | 미승인 | +105 / -44 / 6f |

- 위의 「상태」 열("## 관련 풀 리퀘스트"의 표)도 같은 결과로 최신화 완료.
- Draft 5건(#4029/#4030/#4032/#4033/#4034)은 CI의 Format/Lint/Test/Type Check가 `SKIPPED` 그대로. Draft 해제 시에 비로소 이것들이 실행된다(추측: 그때까지 실질적인 CI 검증은 미실시).

### 3. 구현의 전체상과 적용 순서(구 방식 PR 묶음의 의존 관계)

구 방식(`ats_id` 개별 스코프)에서의 의존·머지 순서는 아래와 같다. 각 PR이 「3축 확장」의 어느 부분을 담당하는가:

```
#4029 DB 스키마(토대 / 의존 없음)
  ├─ #4030 인증 콜백 … 사인인 시 client_entry_id마다 JobApplicant를 신규 생성
  ├─ #4032 API(면접 횟수)   … interview-count / interview-sessions를 ats_id 단위로 스코프
  ├─ #4033 API(제출 상태)   … submission-state(기존 제출 검색·다른 리포트 declined)를 ats_id 단위로
  └─ #4034 배치 … auto-submission의 집계·대상 선정을 ats_id 단위로
(미작성: #5 hook / #6 component … 프런트가 ats_id를 API에 전달하는 경로. 이것이 없으면 UI 경험은 해소되지 않음)
```

- **#4029(DB)**: `JobApplicant` unique 확장·부분 인덱스·`UserInterviewCount.ats_id` 추가. 전체 PR의 토대이며 의존 없음.
- **#4030(auth)**: 「`client_entry_id`가 다르면 별도 `JobApplicant`를 만든다」. #4029의 스키마에 의존.
- **#4032(count API)**: 면접 횟수 / 세션 목록 API를 `ats_id`로 좁힌다. #4029에 의존.
- **#4033(submission)**: 기존 제출 리포트 검색·declined화를 `ats_id`로 좁힌다. 실제 로직은 기존 `InterviewSession.atsId`로 동작하므로 엄밀히는 #4029에 비의존(추측: 전수 점검 결과의 소견 기반).
- **#4034(batch)**: 자동 제출 집계를 `ats_id` 단위로. #4029에 의존하며, 또한 main의 period-ended(모집 기간 종료) 모드와 충돌 중.
- 적용 순서는 **#4029 → #4030 / #4032 / #4033 → #4034**(추측: #4030/#4032/#4033/#4034는 #4029의 스키마 차분을 내포 = 스택되어 있으므로, #4029를 먼저 main에 넣으면 후속 diff가 본질적 차분만 남는다. 「## PR 전수 점검 결과」의 횡단적 문제 1 참조).

### 4. 완료 / 미완료 원인 구분

**머지 완료:**

- #4027(조사·대응 방침 문서), #4031(별도 태스크 PR #4024의 QA 절차서 / 본 태스크의 구성 요소가 아님).
- **#4029(DB·FK 컬럼 추가 / FK 모델로 재작성 완료): Merged (2026-05-30).** 이에 따라 중복 PR #4142는 CLOSED.

**Open인 채 남아 있음:**

- FK 모델 신규: **#4144(JobApplicant unique 확장)**(Draft·리뷰 미승인 / #4029에서 분리).
- 구 방식의 구현 PR: #4030 / #4032 / #4033 / #4034 4건. 모두 Draft·리뷰 미승인이며 FK 모델로 재작성 예정. #4034만 충돌 중.

**미착수(PR 미작성):**

- Phase 5(hook) / Phase 6(component) / Phase 8(test). 특히 hook→component가 없으면 프런트가 `ats_id`를 API에 전달하지 않아, 「제출 버튼을 누를 수 없는」 UI 경험은 실제로는 해소되지 않는다(「## PR 전수 점검 결과」의 횡단적 문제 3 참조).

**남은 작업(사실 + 방침 반영 후의 전망):**

- 「## 구현 방침」에서 FK 모델로 방침을 전환했으므로, 구 방식 PR은 **새 방침에서의 재사용/재작성 판단이 필요**(#4029·#4030은 재사용 방향, #4032·#4033·#4034는 재작성 방향 = 「기존 PR의 취급」 표).
- 따라서 「구 PR을 순서대로 리뷰·머지하면 완료」가 아니라, **새 방침의 스키마 설계 확정 → migration/backfill → API/배치 재구현 → 프런트 → 테스트 → QA → 릴리스**가 남은 작업의 주축(추측: 하류 TODO 기반).

### 5. 리스크·확인이 필요한 사항

1. **방침과 기존 PR의 부정합**: #4029~#4034는 구 방식(`ats_id` 개별 스코프)의 구현. 새 방침(FK 모델)에서 그대로 머지하면 `UserInterviewCount.ats_id`처럼 불필요해지는 변경이 main에 들어갈 우려. 머지 전에 「재사용/재작성」 판단의 확정이 필요.
2. **머지 순서 의존**: 구 방식에서는 #4030/#4032/#4033/#4034가 #4029의 스키마 차분을 스택으로 내포. #4029를 먼저 넣지 않고 후속을 넣으면 중복·충돌 리스크(「## PR 전수 점검 결과」의 횡단적 문제 1).
3. **DB 마이그레이션 순서**: 스키마 migration(unique 확장·FK 추가)과 backfill(기존 `InterviewSession` / `UserInterviewCount`에 `job_applicant_id` 채워 넣기)은 순서에 의존한다. 제약만 먼저 넣으면 기존 데이터가 부정합이 될 우려(구현 방침 「데이터 이전」 절). `InterviewSession.jobId`가 nullable인 점의 누락 확인이 필요.
4. **NULL 중복 방지**: 비 ATS(`ats_id`/`applicant_id`가 null)에서 `(user, job)` 중복이 발생하지 않도록 부분 인덱스가 필수. #4029에는 포함됨(전수 점검 결과).
5. **#4034의 충돌**: main의 period-ended 모드와 같은 위치가 충돌. 기계적 해소로는 타입 에러로 끝나지 않으며, `ats_id`/`jobApplicantId` 단위 집계와 period-ended의 로직 통합 검증이 필수.
6. **미머지 시의 동작**: 현재 프런트는 `ats_id=null` 동작 그대로. hook/component(#5/#6 상당) 미구현 동안에는 백엔드만 넣어도 재응시 UI는 해소되지 않는다.
7. **기존 ATS(Ats1 / ATS3 / ATS6)에 대한 영향**: 「동일 지원자가 서로 다른 `client_entry_id`를 보내는」 운용이 존재하면 동작 변화가 일어날 수 있다. 사내 청취 대기(구현은 블록하지 않음).

## PR 전수 점검 결과(2026-05-30)

각 PR을 서브에이전트로 병렬 정밀 조사한 결과. **5건 모두 Draft + 리뷰 미승인**. 코드 구현 자체는 계획대로 들어가 있다.

| PR    | 종류 | 계획 항목 | mergeable      | 주요 소견 |
| ----- | ---------- | --------- | -------------- | --------------------------------------------------------------------------------------------------------- |
| #4029 | DB         | ✅ 전 항목 | MERGEABLE      | 부분 인덱스 2개 포함. index 이름이 계획과 약간 다름(기능 영향 없음) |
| #4030 | auth       | ✅ 전 항목 | MERGEABLE      | 신규 JobApplicant 생성·동의 레코드 생성도 OK. 테스트 신규 케이스 있음. #4029에 스택 |
| #4032 | count API  | ✅ 전 항목 | MERGEABLE      | ⚠️ interview-sessions에서 `atsId:null`을 항상 where에 부여 → 과거 ATS 세션이 목록에서 누락될 우려 |
| #4033 | submission | ✅ 전 항목 | MERGEABLE      | 실제 로직은 `InterviewSession.atsId`(기존)로 동작하므로 엄밀히는 #4029에 비의존. null 분리의 명시적 테스트가 빈약 |
| #4034 | batch      | ✅ 전 항목 | 🔴 CONFLICTING | main의 「모집 기간 종료 모드」와 같은 3곳이 충돌. 단순 해소로는 타입 에러이며 **로직 통합이 필요** |

### 횡단적인 문제

1. **스키마 차분의 중복**: #4030 / #4032 / #4033 / #4034가 **모두 #4029의 스키마 변경(migration·schema·seed)을 내포**(동일 커밋 `7dfc12a`를 공유/스택). → **#4029를 가장 먼저 main에 머지하면 다른 PR의 diff에서 스키마 부분이 사라진다.** 머지 순서를 잘못하면 중복·충돌 리스크.
2. **#4034의 충돌**: main 쪽 `auto-submission.ts`의 period-ended(모집 기간 종료) 모드와 `findTargetSessions`의 같은 위치가 충돌. atsId 단위 집계와 period-ended의 상호작용은 **로직 검증이 필수**이며 기계적 해소로는 끝나지 않는다.
3. **미작성 PR이 3건**: Phase 5(hook) / Phase 6(component) / Phase 8(test). **#5→#6이 없으면 프런트가 `atsId`를 API에 전달하지 않으므로, 「제출 버튼을 누를 수 없는」 UI 경험이 실제로는 해소되지 않는다**(현재 프런트는 `atsId=null` 동작 그대로).

## 구현 방침(2026-05-30 개정: FK 모델로 재설계)

> 🔻 **본 방식은 채택하지 않고 철수 완료(2026-06-01)**: 아래 FK 재설계는 loginless로 pivot했으므로 불채택. 후속 PR(#4030~#4036)은 CLOSE 완료·브랜치 삭제 완료. 본 섹션은 이력. 최신 방침은 「## 방침 전환: loginless로 pivot」을 참조.
> **방침 전환**: 위 PR 묶음이 채택했던 「각 테이블을 `ats_id`로 개별 스코프하는」 방식은 식별 로직을 3개 테이블·모든 쿼리에 중복시켜 정합 유지가 어렵다. **`JobApplicant`를 응시 단위의 정본 엔티티로 하고, `UserInterviewCount` / `InterviewSession`을 FK로 연결하는 정규화 모델**로 재설계한다.

### 현재 ER(문제)

`InterviewSession` / `UserInterviewCount` / `JobApplicant`는 서로 무관한 형제 테이블이며, 각각 독립적으로 `(User, Job)`에 매달려 있다. 응시 단위의 identity가 3곳에 흩어져 있어 `ats_id` 필터링을 모든 쿼리에 중복 구현해야 한다.

### 목표 ER

```mermaid
erDiagram
    User ||--o{ JobApplicant : "applies"
    Job  ||--o{ JobApplicant : "receives"
    JobApplicant ||--o| UserInterviewCount : "has_count"
    JobApplicant ||--o{ InterviewSession   : "takes"
    JobApplicant ||--o{ ConsentRecord      : "records"
    InterviewSession ||--o| FeedbackReport  : "has"
    InterviewSession ||--o{ InterviewReport : "generates"
```

- `JobApplicant`의 유일 키 = **`(userId, jobId, applicantId)`**(`applicantId` = `ats_id` = `client_entry_id`). 비 ATS는 `applicantId=null`로 기존대로 1건(부분 인덱스로 NULL 중복 방지).
- 다른 이벤트(다른 `client_entry_id`) → **새 JobApplicant가 1건 생성**되고, 그 하위에 `UserInterviewCount`(1:1)와 `InterviewSession`(1:N)이 매달린다.
- 스코프 = 「`jobApplicantId`를 따라가는」 릴레이션 1개로 집약. 횟수·제출 상태·제출 버튼 판정은 모두 같은 부모에서 도출되어 구조적으로 정합(`ats_id`를 테이블에 걸쳐 중복시키지 않음).

### 필요한 스키마 변경

| 테이블 | 변경 |
| -------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `JobApplicant`       | unique를 `(userId, jobId, applicantId, deleted)`로 확장(#4029에서 대응 완료하는 방향). `interviewSessions` / `userInterviewCount` 릴레이션을 추가 |
| `InterviewSession`   | `jobApplicantId BigInt? @map("job_applicant_id")` + FK 추가. 기존 `userId`/`jobId`/`atsId`는 이행기에는 남겨 둠(권위는 `jobApplicantId`) |
| `UserInterviewCount` | `jobApplicantId BigInt? @map("job_applicant_id")` + FK 추가(1:1 → `@unique`). unique를 `@@unique([jobApplicantId])` 방향으로. 기존 `userId`/`jobId`는 이행기에 남겨 둠 |

### 데이터 이전(backfill)

- 기존 데이터는 구 unique `(user, job)`이므로 **JobApplicant는 (user, job)마다 1건**. 따라서 backfill은 1:1로 대응 가능.
- `InterviewSession`: `(userId, jobId, atsId)`로 대응하는 JobApplicant를 찾아 `job_applicant_id`를 채운다. 대응하는 JobApplicant가 없는 과거 세션의 취급을 결정해야 함(생성 or null 허용).
- `UserInterviewCount`: `(userId, jobId)`로 JobApplicant를 찾아 `job_applicant_id`를 채운다.
- `InterviewSession.jobId`가 nullable인 점의 누락 확인.

### 기존 PR의 취급(2026-05-30 확정: 기존 PR을 재사용해 FK 모델로 재작성한다)

> **방침**: 신규 PR을 늘리지 않고 **기존 PR 5건을 그대로 재사용**하며, 각 브랜치를 FK 모델로 재작성한다. 각 PR을 **별도의 에이전트 워크트리에서 병행**해 수정한다.

| PR               | 브랜치 | FK 모델로의 재작성 내용 |
| ---------------- | ----------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| #4029 DB         | `feature/ats2-retake-db-schema`           | `ats_id` 방식의 스키마/마이그레이션을 폐기하고 **FK 모델의 스키마 + 마이그레이션**(`jobApplicantId` FK 추가 / JobApplicant unique 확장 / 부분 인덱스 / backfill)으로 치환. seed도 새 unique 키에 대응 |
| #4030 auth       | `feature/ats2-retake-auth-callback`       | `client_entry_id`마다 JobApplicant 생성(FK 모델에서도 필수·대체로 재사용). 사인인 경로에서 `InterviewSession` / `UserInterviewCount`에 `jobApplicantId`를 설정하는 기점을 정비 |
| #4032 count API  | `feature/ats2-retake-interview-count-api` | `ats_id` 필터링 → **`jobApplicantId` 경유**로 치환(`jobApplicantId`가 없는 경우 user/job으로 fallback) |
| #4033 submission | `feature/ats2-retake-submission-state`    | 기존 제출 검색·declined화를 **`jobApplicantId` 단위**로 치환(fallback 있음) |
| #4034 batch      | `feature/ats2-retake-batch`               | 집계·대상 선정을 **`jobApplicantId` 단위**로 치환 + main의 period-ended 모드와의 충돌 해소·통합 |

**선행·부수 PR:**

- #4141(ER 다이어그램): **MERGED 완료**(main에 `jobApplicantId` 반영 완료)
- #4029(FK 컬럼 추가 DB): **MERGED 완료(2026-05-30)**. `InterviewSession` / `UserInterviewCount`에 `job_applicant_id` FK 컬럼·인덱스를 추가(JobApplicant unique는 미변경 그대로). seed는 원래의 `userId_jobId_deleted` upsert로 revert 완료
- #4142(FK DB를 새 브랜치에서 작성한 것): 기존 PR 재사용 방침에 따라 **#4029로 통합해 CLOSED 완료**
- #4144(JobApplicant unique 확장): #4029에서 분리해 신규 작성(Open / Draft). `@@unique([userId, jobId, applicantId, deleted])`로의 확장 + PostgreSQL 부분 유니크 인덱스. #4029 머지로 base가 main으로 retarget 완료. **⚠️ 본 PR에서 unique 키가 바뀌므로, #4029에서 revert한 seed의 `userId_jobId_deleted` upsert가 타입 에러가 된다 → 본 PR에 seed 갱신을 추가해야 한다**(현재 #4144의 diff는 schema/migration 4개 파일뿐이며 seed 미포함)
- #5 hook / #6 component(미작성): FK 모델에서도 필요(프런트가 식별자를 API에 전달하는 경로) → 후속

## TODO

> 🔻 FK 재설계는 철수 완료. 이후는 이력으로 남겨 둠(미체크 항목은 loginless pivot에 의해 **불필요해진** 구 태스크). 최신 남은 과제는 「## 방침 전환: loginless로 pivot」의 「### 남은 과제·후속 조치」를 참조.

**loginless 방식(채택·완료):**

- [x] task 1을 loginless로 pivot 결정(2026-06-01)
- [x] loginless 구현(ats2 엔트리의 `/loginless` 이동·전용 session API·`loginless-entry.tsx` 분기) → **PR #4167 머지 완료(2026-06-01)**
- [x] FK 재설계 철수: #4030~#4036을 CLOSE·브랜치 삭제, 구 ats2 webhook/seed 브랜치(#2996/#3044/#3045/#3986) 정리
- [x] #4029·#4144의 머지 완료 스키마는 남겨 둠(#4144는 loginless가 의존)

**남은 과제(별도·위의 「남은 과제·후속 조치」 참조):**

- [ ] custom-result `default-limited/result.tsx`에 `useAts1Integration`이 남아 있는 것(ats2 도달 시의 webhook 누락 우려)의 조사·대응
- [ ] #4029 FK 컬럼의 최종 처리(남겨 두기 확정 or reverse migration으로 DROP)
- [ ] ats2 `client_entry_id`의 유일성·문자 종류·길이(≤171) 사양 확인
- [ ] feedback-reports route의 broken access control 수정(별도 Issue)

**【이력·불채택】FK 재설계의 구 태스크:**

- [x] 목표 ER·스키마 변경의 설계 확정
- [x] ER 다이어그램을 목표 ER로 갱신(#4141·MERGED)
- [x] FK 스키마 + 마이그레이션 + seed 구현·검증(#4142로 작성 → #4029로 통합)
- [x] #4029(DB·FK 컬럼 추가): **Merged (2026-05-30)** → loginless화에 따라 미사용 컬럼으로 남겨 둠
- [x] #4144(JobApplicant unique 확장): **Merged (2026-05-30)** → loginless가 의존하므로 남겨 둠
- [~] ~~#4030(auth) / #4032(count API) / #4033(submission) / #4034(batch)~~ → **CLOSE 완료(불채택)**
- [~] ~~프런트 hook / component(#4035/#4036 상당)~~ → **CLOSE 완료(불채택)**
- [~] ~~FK 모델의 통합 회귀 테스트 / 요건 정의서의 정본 엔티티 반영~~ → 불필요해짐

## 검증(인수 기준 / QA 시나리오)

개발 환경(`app.development.app2.app0-dev.example`)에서 확인.

- [ ] ATS(ats2): 다른 `ats_id`로 재응시 → 별도 리포트로 제출할 수 있다
- [ ] ATS(ats2): 동일 `ats_id`로 재접속 → 기존대로 제출 완료 취급(중복 불가)
- [ ] ATS(Ats1 / ATS3 / ATS6): 기존대로 1회 응시 → 제출할 수 있다
- [ ] 비 ATS(Service2 / loginless / 직접 접속): 기존대로 동작한다
- [ ] 면접 횟수 제한이 `ats_id` 단위로 분리되어 있다
- [ ] 자동 제출 배치가 각 경로에서 올바르게 동작한다(`ats_id` 단위로 집계)
- [ ] ats2 webhook이 올바른 이벤트(`client_entry_id`)로 전송된다

## 메모

- 전체 PR 작성자: dev1. 전체 PR 모두 base는 `main`.
- 기존 ATS(Ats1 / ATS3 / ATS6)에서 「동일 지원자가 복수의 `client_entry_id`를 보내는」 운용이 존재하지 않는지 사내 청취(구현은 블록하지 않음).
- #4031은 별도 태스크(PR #4024의 QA 절차서)이며 본 태스크의 구성 요소가 아니다.
