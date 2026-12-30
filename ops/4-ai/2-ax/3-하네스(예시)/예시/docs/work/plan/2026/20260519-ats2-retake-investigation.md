# ats2 재응시 대응: `client_entry_id`를 식별 축에 추가하는 구현 방침

- 등록일: 2026-05-19
- 등록자: dev1
- 관련: ats2 ATS 연동 (`docs/ats/ats2/README.md`)
- 상태: 구현 방침 확정 / 착수 준비 중

---

## 0. 구현 목표

**`client_entry_id`(= `InterviewSession.atsId`)를 동일 인물 판정의 추가 축으로 도입해, ATS 연동 경유로 다른 `client_entry_id`가 넘어온 경우 재응시·별도 리포트 제출이 가능하게 한다.**

### 0.1 달성해야 할 동작

- **`atsId` 있음(ATS 연동 = ats2 등)**: `(User(email), Job(job_code), atsId)`의 **3축**으로 응시 단위를 식별한다
  - 같은 지원자라도 `atsId`가 다르면 신규 응시로 취급해 별도 리포트로 제출할 수 있다
  - 예: 인턴십용 `client_entry_id_A`로 응시·제출을 마친 지원자가 본 전형용 `client_entry_id_B`로 재응시해, 별도 리포트를 본 전형 이벤트에 제출할 수 있다
- **`atsId`가 null(비 ATS / 직접 접근)**: 기존대로 `(User(email), Job(job_code))`의 **2축**으로 식별한다
  - 비 ATS 사용자(Service2 / loginless / 직접 접근 등)는 영향 없음

### 0.2 구현 지침

**「`client_entry_id`가 다르면 다른 사람으로 취급한다」를 원칙으로, `JobApplicant` / `UserInterviewCount` 모두 `atsId`마다 별도 레코드를 만드는 방식으로 실현한다.** `atsId`를 이미 보유한 `InterviewSession` / `InterviewReport`를 시작점으로, 식별 단위를 판정하는 기존 API / hook을 수정한다.

**스키마 변경이 필요한 것**:
- `UserInterviewCount`: `atsId` 컬럼 추가 + unique 제약 변경
- `JobApplicant`: unique 제약 변경(`applicantId`를 unique 키에 포함)

**스키마를 변경하지 않는 것(로직 수정만으로 대응)**:
- `InterviewSession` / `InterviewReport`: 기존 `atsId` 컬럼을 그대로 활용

**NULL 중복 대책**:
- PostgreSQL에서는 `UNIQUE (a, b, c)`에서 c=NULL인 행은 중복으로 취급되지 않아 여러 행을 만들 수 있으므로, **`atsId=null`인 경우에 중복이 생기지 않도록 부분 인덱스를 추가**한다
  - 예: `CREATE UNIQUE INDEX ... ON user_interview_counts (user_id, job_id) WHERE ats_id IS NULL AND deleted_at IS NULL;`
  - 예: `CREATE UNIQUE INDEX ... ON job_applicants (user_id, job_id) WHERE applicant_id IS NULL AND deleted = false;`

### 0.3 현황과의 갭

- app0 쪽 동일 인물 판정이 `(User, Job)`의 2축이며, `atsId`는 속성으로 보유만 할 뿐 판정에 쓰이지 않는다
- 그 때문에 같은 `job_code`에 대한 재응시는 사실상 불가
  - 제출 버튼이 `hasSubmittedReport`로 disable된다(`company4/result.tsx:366`)
  - 자동 제출 잡이 다음 날/1주일 후 AM9:00에 submitted로 자동 전이시킨다(`auto-submission.ts:42-137`)
- ats2 쪽에서 이벤트를 바꿔도 app0 쪽에서는 「같은 지원자가 같은 모집에 두 번 왔다」로만 보인다

---

## 1. 배경·문의 원문(경위)

ats2(CMP4 담당자C)로부터, AI 면접의 동일 인물 판정과 재응시 동작에 대해 다음과 같은 문의.

> 한 번 응시를 마친 지원자가 같은 모집 ID에서 다른 client_entry_id로 다시 접속한 경우에는 응시가 불가하다고 인식하면 될까요? 검증해 보니 응시를 진행해 제출 직전까지는 갈 수 있었지만, 제출 버튼은 누를 수 없는 상태였습니다.
> 또한 app0AI 쪽의 동일 인물 판정은 app0의 로그인 정보로 하고 있나요? (client_entry_id 등 ats2에서 보내는 정보는 이용하지 않는지)

ats2 쪽의 운용 상정:

- 하나의 ats2 모집 ID에 여러 이벤트(본 전형 / 인턴십 등)를 연결할 수 있음
- `client_entry_id`는 「UserID·모집 ID·이벤트 ID」를 포함하므로, 같은 지원자라도 이벤트가 다르면 다른 값이 된다
- 인턴십 시기에 응시를 마친 지원자가 본 전형에서도 다시 응시하는 경우가 운용상 있을 수 있음

company1 담당자의 확인에 대한 ats2 답변:

- 응시 URL은 ats2의 이벤트별로 설정 가능
- 하나의 직종에 여러 이벤트를 만들 수 있고, 그 여러 이벤트에 같은 ats2 모집 ID를 연결하는 것도 가능

→ app0 쪽에서 `client_entry_id` 단위의 응시로 다룰 수 있도록 수정해 대응한다.

---

## 2. 사실 확인(코드 근거)

### 2.1 동일 인물 판정 로직

app0 쪽은 **Cognito 로그인 정보(email)로 특정되는 `User.id` + URL 쿼리 `job_code`로 특정되는 `Job.id`**의 조합으로 「동일한 응시 단위」를 판정한다.

- `/ats2` POST(`src/app/(ats)/ats2/route.ts:67-92`)
  - `client_entry_id`를 `temporary_ats_sessions.compound_id`에 저장
  - Cookie에 `temp_session_id_{company_code}_{job_code}`와 `ats_id_{company_code}_{job_code}`를 설정
- NextAuth JWT callback(`src/app/api/auth/[...nextauth]/route.ts:307-490`)
  - 로그인 시 `temporary_ats_sessions`에서 `compoundId`를 가져와 `token.atsId`에 옮김(l.333-365)
  - `JobApplicant`를 `(userId, jobId, deleted=false)`로 검색하고, 없으면 `applicantId = token.atsId`로 신규 생성(l.429-446)
  - **기존 `JobApplicant`가 발견되면 `applicantId`는 갱신되지 않음**
- DB 스키마(`prisma/postgresql/schema.prisma`)
  - `JobApplicant @@unique([userId, jobId, deleted])`(l.570)
  - `UserInterviewCount @@unique([userId, jobId, deletedAt])`(l.399)
  - `InterviewSession.atsId`는 속성으로 보유만 하며 unique 제약 없음(l.187)

### 2.2 「제출 버튼을 누를 수 없는」 동작의 근거

`src/components/contents/custom-result/company4/result.tsx`:

- `useGetInterviewSessions(userId, jobId)`로 `(User, Job)` 단위의 전체 세션을 조회(l.65-69)
- `validSessions.some(s => s.interview_report.report_submission_state === 'submitted')`로 `hasSubmittedReport`를 판정(l.117-126)
- 제출 버튼의 `disabled` 조건에 `hasSubmittedReport`를 포함(l.366)

### 2.3 자동 제출 로직

`src/services/batch/auto-submission.ts`:

- `getUserInterviewCounts`(l.169-203): `(companyCode, jobCode)`로 `InterviewReport`를 집계해 `userId`별로 건수 카운트. **`atsId`는 고려되지 않음**
- `findTargetSessions`(l.248-304): `(companyCode, jobCode, userId)`로 세션 검색. **`atsId`는 고려되지 않음**
- `executeSubmission`(l.309-345): 세션 단위로 `interviewReport.updateMany({ where: { sessionId, state: 'planned' } })`를 실행해 제출. 세션 단위이므로 OK

### 2.4 리포트 제출 상태의 갱신 로직

`src/app/api/jobs/[jobId]/sessions/[sessionId]/interview-reports/submission-state/route.ts`:

- `findExistingSubmittedReportForJob`(l.252-278): `(userId, jobId)`로 같은 모집 내의 기존 submitted를 검색
- `setOtherReportsToDeclinedForJob`(l.221-247): `(userId, jobId)`로 다른 리포트를 declined로 갱신
- → 여기를 `(userId, jobId, atsId)`로 좁혀야 함

### 2.5 ats2 webhook의 발화 조건

`src/services/ats/ats2/webhook.ts:21-145`:

- 발화 조건: 리포트가 `submitted`가 된 시점만
- payload의 `client_entry_id`는 `InterviewSession.atsId`에서 취득(l.104-109)
- 세션 단위로 동작하므로, `atsId` 기반의 세션 분리가 실현되면 자동으로 올바른 `client_entry_id` 앞으로 전송된다

### 2.6 UserInterviewCount API

`src/app/api/users/[userId]/jobs/[jobId]/route.ts`:

- GET(l.52-120): `userInterviewCount.findFirst({ where: { userId, jobId, deletedAt: null } })`
- POST(l.126-265): 마찬가지로 `(userId, jobId)`로 검색·upsert
- → 여기에 `atsId` 축을 추가해야 함

---

## 3. 구조 정리

| ats2 쪽 개념 | app0 쪽 개념 | 관계 |
| --- | --- | --- |
| `client_entry_id` (UserID/모집 ID/이벤트 ID로 PK) | `InterviewSession.atsId` / `JobApplicant.applicantId` | 현재는 속성, 이번 구현에서 식별 축으로 승격 |
| 모집 ID | (대응 개념 없음) | ats2 내부의 그룹핑, app0에는 전달되지 않음 |
| 이벤트 | (대응 개념 없음) | ats2 내부의 그룹핑, app0에는 전달되지 않음 |
| 응시 URL (이벤트별로 설정 가능) | `Job` (`job_code`) | URL 쿼리 `job_code`로 1:1 연결 |
| 지원자 | `User` (Cognito email) | identity는 완전히 독립 |

---

## 4. 영향 범위(망라)

### 4.1 DB 스키마

| 테이블 | 현황 | 대응 |
| --- | --- | --- |
| `UserInterviewCount` `@@unique([userId, jobId, deletedAt])` | atsId 없음 | **Yes**: `atsId` 컬럼 추가 + unique 제약을 `(userId, jobId, atsId, deletedAt)`로 변경 + NULL 중복 방지용 부분 인덱스 추가 |
| `JobApplicant` `@@unique([userId, jobId, deleted])` | applicantId는 속성 | **Yes**: unique 제약을 `(userId, jobId, applicantId, deleted)`로 변경 + NULL 중복 방지용 부분 인덱스 추가 |
| `InterviewSession.atsId` | 속성 (unique 없음) | **No**: 기존 `atsId`를 그대로 식별에 사용 |
| `InterviewReport.atsId` | 속성 (unique 없음) | **No**: 기존 것을 그대로 사용 |
| `TemporaryAtsSession.compoundId` | 로그인 전 임시 저장 | **No**: 기존 그대로 |

### 4.2 API 라우트(수정 대상)

| 엔드포인트 | 파일 | 수정 내용 |
| --- | --- | --- |
| `GET /api/users/[userId]/jobs/[jobId]` | `src/app/api/users/[userId]/jobs/[jobId]/route.ts:52-120` | `atsId` 쿼리를 받아 `userInterviewCount` 검색 조건에 추가 |
| `POST /api/users/[userId]/jobs/[jobId]` | 위와 동일 l.126-265 | 위와 동일. upsert 키에 `atsId`를 포함 |
| `POST /api/users/[userId]/jobs/[jobId]/reset-count` | `src/app/api/users/[userId]/jobs/[jobId]/reset-count/route.ts` | 리셋 대상을 `atsId`별로 할지 전체 `atsId` 일괄로 할지 §5에서 결정 |
| `GET /api/users/[userId]/jobs/[jobId]/interview-sessions` | `src/app/api/users/[userId]/jobs/[jobId]/interview-sessions/route.ts:7-114` | `atsId` 쿼리로 좁힘 |
| `POST/PUT /api/jobs/[jobId]/sessions/[sessionId]/interview-reports/submission-state` | `src/app/api/jobs/[jobId]/sessions/[sessionId]/interview-reports/submission-state/route.ts:42-194` | `findExistingSubmittedReportForJob`과 `setOtherReportsToDeclinedForJob`의 쿼리를 `(userId, jobId, atsId)`로 변경 |
| NextAuth JWT callback | `src/app/api/auth/[...nextauth]/route.ts:429-446` | `JobApplicant` 검색 조건에 `applicantId`를 포함하고, 새 `atsId`인 경우에는 **신규 `JobApplicant`를 생성**한다 |

### 4.3 프런트엔드 hook / 컴포넌트(수정 대상)

| 파일 | 수정 내용 |
| --- | --- |
| `src/components/contents/result/hooks/use-get-interview-sessions.hook.ts` | `atsId` 인수를 추가해 API 호출에 전달 |
| `src/components/contents/result/hooks/use-get-interview-limit.hook.ts` | 위와 동일 |
| `src/components/contents/custom-result/company4/hooks/use-get-interview-sessions.hook.ts` | 위와 동일 |
| `src/components/contents/custom-result/ats1/hooks/use-get-interview-sessions.hook.ts` | 위와 동일 |
| `src/components/contents/custom-result/company2/hooks/use-get-interview-sessions.hook.ts` | 위와 동일 |
| `src/components/contents/custom-result/default-limited/hooks/use-get-interview-sessions.hook.ts` | 위와 동일 |
| `src/components/contents/custom-result/hooks/use-get-interview-limit.hook.ts` | 위와 동일 |
| 각 `*/result.tsx` (company4, ats1, company2, default-limited, company3, company3_v2, company31, company28, city-company60, company59-hd 등) | `session.user.ats_id`를 hook에 전달. `hasSubmittedReport` 판정은 hook 쪽에서 `atsId`로 이미 좁혀지므로 변경 없음 |

### 4.4 배치 처리(수정 대상)

| 파일 | 수정 내용 |
| --- | --- |
| `src/services/batch/auto-submission.ts:169-203 (getUserInterviewCounts)` | 카운트 집계를 `(userId, atsId)` 단위로 변경 |
| 위 파일 l.248-304 (`findTargetSessions`) | 필터 대상을 `(userId, atsId)` 단위로 변경 |
| 위 파일 l.309-345 (`executeSubmission`) | 세션 단위이므로 변경 불필요 |

### 4.5 ATS 연동(확인만)

| 파일 | 확인 내용 | 수정 필요 여부 |
| --- | --- | --- |
| `src/services/ats/ats2/webhook.ts:21-145` | payload의 `client_entry_id`는 `session.atsId`에서 취득 | **불필요**: 세션 분리 후에도 자동으로 올바른 수신처로 전송됨 |
| `src/services/ats/ats1/webhook.ts` | 마찬가지로 세션 단위 | **불필요** |
| `src/app/(ats)/ats1/route.ts`, `ats3/route.ts`, `ats6/route.ts` | `compoundId` 저장 로직은 ats2와 동등 | **불필요** |
| `src/middleware/save-ats-query.ts` | ATS 쿼리→Cookie 저장 | **불필요** |
| `src/app/api/action-logs/route.ts` | `atsId`는 이미 Cookie/session에서 취득 완료 | **불필요** |

### 4.6 영향을 받지 않는 것(확인 결과)

- 비 ATS 경로(Service2 / loginless / 직접 접근): `atsId=null`이므로 기존 동작 유지
- 기존 ATS에서 1인 1이벤트로 운용(Ats1 / ATS3 / ATS6): 같은 `atsId`만 넘어오므로 결과적으로 기존 동작과 같아진다
- `UserFormSession` / `UserFormResponse` / `UserRecordingAnswer` / `UserApplicantSummary` / `UserEmbeddedQuestion`: 질문 단위의 입력 데이터로, AI 면접의 응시 단위와는 독립. 수정 불필요
- `ConsentRecord`: `JobApplicant.id`를 거쳐 동의가 연결되므로, `applicantId`를 덮어쓰는 방식이라면 영향 없음

---

## 5. 구현 계획

### 5.1 확정 사항(설계 합의 완료)

| 항목 | 결정 |
| --- | --- |
| 식별 축 | `(userId, jobId, atsId)`의 3축. `atsId=null`은 기존대로 `(userId, jobId)` 2축 |
| 면접 횟수 제한 | `client_entry_id`(= `atsId`) 단위로 분리. 각 `atsId`마다 상한 N회(통산 없음) |
| 채용 기업 화면 | `client_entry_id`가 다르면 다른 사람으로 취급(횡단 표시 없음) |
| 지원자용 result 화면 | 현재 `atsId`의 세션/리포트만 표시 |
| `JobApplicant`의 취급 | `atsId`마다 **별도 레코드**. unique 제약을 `(userId, jobId, applicantId, deleted)`로 확장 |
| `UserInterviewCount`의 취급 | `atsId`마다 **별도 레코드**. unique 제약을 `(userId, jobId, atsId, deletedAt)`로 확장 |
| `reset-count` API | `atsId`를 인수로 받아 해당 `atsId`만 리셋 |
| NULL 중복 방지 | 부분 인덱스 추가(`WHERE applicant_id IS NULL` 등) |
| 릴리스 전략 | 단계적 릴리스. **모든 PR은 `main` 대상**. 릴리스 날짜에 맞춰 `release/YYYYMMDD` 브랜치에 `main`에서 가져와 운영에 반영 |
| CMP4 담당자C에게 연락 | 운영 릴리스 완료 후 한꺼번에 보고(구현 중에는 불필요) |

### 5.2 PR 분할 계획(의존 순)

**모든 PR은 `main` 브랜치를 대상으로 만든다.** 각 PR은 작고 독립적으로 리뷰할 수 있는 단위(DB / API / Hook / Component / Batch / Test)로 나눈다.

| # | PR 제목안 | 종류 | 대상 브랜치 | 내용 | 의존 |
| --- | --- | --- | --- | --- | --- |
| 1 | feat(db): add `ats_id` to `user_interview_counts` / extend unique on `job_applicants` | DB | `main` | 스키마 변경 + 마이그레이션 + 부분 인덱스 | - |
| 2 | feat(auth): create new `JobApplicant` per `client_entry_id` | API | `main` | NextAuth JWT callback의 `JobApplicant` 검색/생성 로직 수정 | #1 |
| 3 | feat(api): scope interview-count APIs by `ats_id` | API | `main` | `/api/users/[userId]/jobs/[jobId]/` (GET / POST / reset-count / interview-sessions)를 `atsId` 단위로 | #1 |
| 4 | feat(api): scope submission-state by `ats_id` | API | `main` | `findExistingSubmittedReportForJob` / `setOtherReportsToDeclinedForJob`을 `atsId` 단위로 | #1 |
| 5 | feat(hook): pass `ats_id` to interview-session / interview-limit hooks | Hook | `main` | `useGetInterviewSessions` / `useGetInterviewLimit`에 `atsId` 인수 추가 | #3 |
| 6 | feat(component): wire `ats_id` into custom result pages | Component | `main` | 각 `result.tsx`에서 `session.user.ats_id`를 hook에 전달 | #5 |
| 7 | feat(batch): aggregate auto-submission by `ats_id` | Batch | `main` | `auto-submission.ts`의 `getUserInterviewCounts` / `findTargetSessions` 집계 단위 변경 | #1 |
| 8 | test: add regression tests for `ats_id`-scoped retake | Test | `main` | 통합 회귀 테스트 | #2-#7 |

**릴리스 플로우**:
- PR #1-#8은 순차적으로 `main`에 머지
- 릴리스 날짜에 맞춘 `release/YYYYMMDD`(예: `release/20260525`) 브랜치에 `main`에서 가져와 운영 배포
- QA는 `release/YYYYMMDD`의 개발 환경 배포에서 실시

**문서 변경**:
- 구현 계획 문서(본 문서)는 이미 PR #4027로 작성 완료(main 대상)

### 5.3 Phase별 구현 내용

#### Phase 1: DB 스키마 변경(PR #1)

- [ ] `prisma/postgresql/schema.prisma`
  - `UserInterviewCount`에 `atsId String? @map("ats_id") @db.VarChar(255)`를 추가
  - `UserInterviewCount`의 unique를 `@@unique([userId, jobId, atsId, deletedAt])`로 변경
  - `UserInterviewCount`에 `@@index([atsId])`를 추가
  - `JobApplicant`의 unique를 `@@unique([userId, jobId, applicantId, deleted])`로 변경
- [ ] 마이그레이션 생성(`npx prisma migrate dev --name add_ats_id_scope_for_ats2_retake`)
- [ ] 마이그레이션 SQL을 수동 편집해 부분 인덱스를 추가
  - `CREATE UNIQUE INDEX user_interview_counts_no_ats_uniq ON user_interview_counts (user_id, job_id) WHERE ats_id IS NULL AND deleted_at IS NULL;`
  - `CREATE UNIQUE INDEX job_applicants_no_ats_uniq ON job_applicants (user_id, job_id) WHERE applicant_id IS NULL AND deleted = false;`
- [ ] **기존 데이터 동작 확인**: 마이그레이션 후 기존 비 ATS / 기존 ATS 양쪽의 레코드가 깨지지 않았는지 SQL로 확인

#### Phase 2: NextAuth callback 수정(PR #2)

- [ ] `src/app/api/auth/[...nextauth]/route.ts:429-446`
  - `JobApplicant` 검색 조건을 `(userId, jobId, applicantId, deleted=false)`로 변경
  - 같은 `applicantId`로 기존 것이 있으면 재사용, 새 `applicantId`면 신규 생성
  - `atsId=null`인 경우는 기존대로 1건 재사용
- [ ] `insertConsentRecordOf` 경로의 동작 확인(신규 `JobApplicant`에도 동의 레코드가 만들어지는지)
- [ ] 기존 테스트(`__tests__/jwt-callback-job-applicant.test.ts`) 갱신

#### Phase 3: API 수정 - 면접 횟수 계열(PR #3)

- [ ] `src/app/api/users/[userId]/jobs/[jobId]/route.ts`
  - GET / POST에 쿼리 파라미터 `atsId` 수신을 추가
  - `userInterviewCount.findFirst` / `create` / `update`의 검색 조건에 `atsId`를 포함
  - `atsId=null`은 기존 동작
- [ ] `src/app/api/users/[userId]/jobs/[jobId]/reset-count/route.ts`
  - 리셋 대상을 `atsId` 인수로 좁힘
- [ ] `src/app/api/users/[userId]/jobs/[jobId]/interview-sessions/route.ts`
  - `atsId` 쿼리 파라미터를 받아 `interviewSession.findMany`의 where에 추가

#### Phase 4: API 수정 - submission-state(PR #4)

- [ ] `src/app/api/jobs/[jobId]/sessions/[sessionId]/interview-reports/submission-state/route.ts`
  - 대상 세션의 `atsId`를 먼저 취득해, `findExistingSubmittedReportForJob` / `setOtherReportsToDeclinedForJob`에서 같은 `atsId`의 세션만 대상으로 좁힌다
  - `atsId=null`끼리의 세션은 기존대로 「같은 모집 내 전체」가 대상이 되도록 한다
- [ ] 기존 테스트(`__tests__/route.test.ts`) 갱신과 새 케이스 추가

#### Phase 5: 프런트엔드 hook 수정(PR #5)

- [ ] `src/components/contents/result/hooks/use-get-interview-sessions.hook.ts`: `atsId?: string` 인수 추가
- [ ] `src/components/contents/result/hooks/use-get-interview-limit.hook.ts`: 위와 동일
- [ ] `src/components/contents/custom-result/company4/hooks/use-get-interview-sessions.hook.ts`: 위와 동일
- [ ] `src/components/contents/custom-result/ats1/hooks/use-get-interview-sessions.hook.ts`: 위와 동일
- [ ] `src/components/contents/custom-result/company2/hooks/use-get-interview-sessions.hook.ts`: 위와 동일
- [ ] `src/components/contents/custom-result/default-limited/hooks/use-get-interview-sessions.hook.ts`: 위와 동일
- [ ] `src/components/contents/custom-result/hooks/use-get-interview-limit.hook.ts`: 위와 동일
- [ ] hook의 단위 테스트 추가(atsId 있음/없음 두 케이스)

#### Phase 6: 컴포넌트 수정(PR #6)

- [ ] 각 `result.tsx`에서 `session?.user?.ats_id`를 hook에 전달
  - 대상: company4, ats1, company2, default-limited, company3, company3_v2, company31, company28, city-company60, company59-hd 등
  - `hasSubmittedReport` 판정 자체는 hook 쪽에서 `atsId`로 이미 좁혀지므로 변경 불필요

#### Phase 7: 배치 수정(PR #7)

- [ ] `src/services/batch/auto-submission.ts`
  - `getUserInterviewCounts`의 집계를 `(userId, atsId)` 단위로 변경
  - `findTargetSessions`의 필터를 `(userId, atsId)` 단위로 변경
  - `executeSubmission`은 변경 불필요(세션 단위)
- [ ] 배치 호출원(Cloud Scheduler 등)의 인수 사양 확인

#### Phase 8: 테스트·QA(PR #8 + 개발 환경)

- [ ] 통합 회귀 테스트 추가
- [ ] 개발 환경(`app.development.app2.app0-dev.example`)에서 시나리오별 QA
  - ATS(ats2): 다른 `atsId`로 재응시 → 별도 리포트 제출
  - ATS(Ats1 / ATS3 / ATS6): 기존대로 1회 응시 → 제출
  - 비 ATS(Service2 / loginless): 기존대로
  - 자동 제출 배치: 각 경로에서 올바르게 동작
  - 면접 횟수 제한: `atsId` 단위로 분리되어 있음
- [ ] 운영 릴리스
- [ ] **릴리스 완료 후** CMP4 담당자C에게 완료 보고

---

## 6. 리스크·검토 필요 사항

### 6.1 기존 데이터에 대한 영향

- `UserInterviewCount`에 추가하는 `atsId` 컬럼은 NULL을 허용하므로 기존 데이터는 그대로 남는다
- `JobApplicant`의 unique 제약 변경도 기존 레코드는 `applicantId`가 그대로이므로 영향 없음
- 기존 ats2 사용자(현재 `applicantId`를 1건 보유)가 수정 후 새 `client_entry_id`로 온 경우에는 **신규 `JobApplicant` 레코드가 생성된다**(덮어쓰지 않음)
- 기존 `JobApplicant.applicantId`를 참조하는 코드(`insertConsentRecordOf` 등)는 신규 `JobApplicant`에도 동의 레코드가 생성되는 것을 Phase 2에서 확인한다

### 6.2 NULL의 unique 중복 방지

- PostgreSQL의 `@@unique` 사양에서는 `applicantId=NULL`이나 `atsId=NULL`인 행이 중복으로 취급되지 않으므로 몇 건이든 생성 가능
- **대책**: 마이그레이션 SQL에 부분 인덱스를 추가해 DB 수준에서 보장한다
  - `CREATE UNIQUE INDEX user_interview_counts_no_ats_uniq ON user_interview_counts (user_id, job_id) WHERE ats_id IS NULL AND deleted_at IS NULL;`
  - `CREATE UNIQUE INDEX job_applicants_no_ats_uniq ON job_applicants (user_id, job_id) WHERE applicant_id IS NULL AND deleted = false;`
- 이로써 비 ATS 경로에서는 기존대로 `(userId, jobId)`에 1건만 보장된다

### 6.3 기존 ATS와의 호환성

- Ats1 / ATS3 / ATS6은 「같은 지원자가 하나의 `client_entry_id`를 보낸다」는 전제로 운용되고 있을 것
- 만약 「같은 지원자가 다른 `client_entry_id`를 보내는」 운용이 존재했다면, 이번 수정으로 재응시가 가능해지는 동작 변화가 생긴다
- **액션**: 병행해서 사내(CS / 세일즈)에 히어링. 구현 착수는 막지 않는다(동작 변화가 요청 사항에 맞는 방향이므로)

---

## 7. 관련 파일 / 참조 위치

| 파일 | 해당 위치 | 내용 |
| --- | --- | --- |
| `docs/ats/ats2/README.md` | 전체 | ats2 연동 문서의 입구 |
| `src/app/(ats)/ats2/route.ts` | l.48-104 | `/ats2` POST 엔드포인트 |
| `src/app/api/auth/[...nextauth]/route.ts` | l.333-365, 429-446 | 로그인 시 `JobApplicant` 생성 / `atsId` 옮겨 담기 (수정 대상) |
| `src/services/ats/ats2/webhook.ts` | l.21-145 | ats2 webhook 전송 로직 (확인만) |
| `src/services/batch/auto-submission.ts` | l.42-345 | 자동 제출 배치 (수정 대상: getUserInterviewCounts, findTargetSessions) |
| `src/app/api/users/[userId]/jobs/[jobId]/route.ts` | l.52-265 | 면접 횟수 API (수정 대상) |
| `src/app/api/users/[userId]/jobs/[jobId]/reset-count/route.ts` | 전체 | 횟수 리셋 API (수정 대상) |
| `src/app/api/users/[userId]/jobs/[jobId]/interview-sessions/route.ts` | l.7-114 | 세션 목록 API (수정 대상) |
| `src/app/api/jobs/[jobId]/sessions/[sessionId]/interview-reports/submission-state/route.ts` | l.42-278 | 제출 상태 API (수정 대상: findExistingSubmittedReportForJob / setOtherReportsToDeclinedForJob) |
| `src/components/contents/custom-result/company4/result.tsx` | l.65-69, 117-126, 366, 374-378 | 제출 버튼 disable 판정 (수정 불필요, hook 경유로 대응) |
| `src/components/contents/custom-result/*/hooks/use-get-interview-sessions.hook.ts` | l.24-60 | 세션 조회 hook (수정 대상: atsId 인수 추가) |
| `src/components/contents/custom-result/hooks/use-get-interview-limit.hook.ts` | l.63-104 | 면접 횟수 hook (수정 대상) |
| `src/components/contents/result/hooks/use-get-interview-limit.hook.ts` | 전체 | 위와 동일 (기본 버전) |
| `prisma/postgresql/schema.prisma` | l.383-401 (`UserInterviewCount`), l.553-575 (`JobApplicant`), l.177-206 (`InterviewSession`) | DB 스키마 |

---

## 8. TODO(구현 착수용)

PR 단위의 작업(§5.2와 대응):

- [ ] PR #1: DB 스키마 변경 + 마이그레이션 + 부분 인덱스(Phase 1)
- [ ] PR #2: NextAuth callback에서 `JobApplicant`를 `client_entry_id`마다 별도 레코드로 생성(Phase 2)
- [ ] PR #3: 면접 횟수 계열 API를 `atsId` 단위로(Phase 3)
- [ ] PR #4: submission-state API를 `atsId` 단위로(Phase 4)
- [ ] PR #5: 프런트엔드 hook에 `atsId` 인수 추가(Phase 5)
- [ ] PR #6: 각 result.tsx에서 `atsId`를 hook에 전달(Phase 6)
- [ ] PR #7: 자동 제출 배치를 `atsId` 단위로(Phase 7)
- [ ] PR #8: 통합 회귀 테스트(Phase 8)

릴리스·연락:

- [ ] `release/YYYYMMDD` 브랜치에 main을 가져와 개발 환경에서 QA
- [ ] 운영 릴리스
- [ ] CMP4 담당자C에게 완료 보고(릴리스 후)

병행 태스크(구현을 막지 않음):

- [ ] 사내 히어링: Ats1 / ATS3 / ATS6에서 「같은 지원자가 여러 `client_entry_id`를 보내는」 운용이 존재하는지 확인
