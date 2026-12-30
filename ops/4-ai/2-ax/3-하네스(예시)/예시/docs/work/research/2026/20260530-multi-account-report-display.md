# 복수 계정 응시 시 면접 리포트 표시 동작의 조사·대응

> 상태: 조사 완료 / **loginless(PR #4167·2026-06-01 머지 완료)로 근본 해결**(동일 `client_entry_id` = 동일 계정으로 수렴). 실제 환경 검증은 계속 권장.
> 관련 진행 관리: [20260530-progress-management.md](./20260530-progress-management.md)
> 최종 갱신: 2026-06-01(loginless #4167 머지에 의한 근본 해결을 반영)

---

## 0. 이 조사가 답하는 질문(단 1개)

> ats2 경유로 **지원자 1명이 여러 메일 주소로 여러 계정을 만들고**, 동일 ATS ID(`client_entry_id`)로 AI 면접을 여러 번 응시 → 수동 제출하지 않고 **자동 제출**된 경우, ats2 경유로 결과를 열람할 때 표시되는 리포트는 「**마지막에 실시한 AI 면접**」의 것이 되는가?

**문의 원문(2026-05-30):**

> ats2 경유로 지원자 1명이 여러 메일 주소로 계정을 만들어 AI 면접을 여러 번 응시하고, 수동으로 결과를 제출하지 않은 채 자동 제출이 실행된 경우 동일한 ATS ID가 여러 개 존재하게 될 것 같은데, ats2 경유로 결과를 열람할 때 표시되는 면접 리포트는 마지막에 실시한 AI 면접의 리포트가 되는 것인가요?

---

## 1. 결론(TL;DR)

> ✅ **2026-06-01 갱신: loginless(PR #4167·main 머지 완료)로 근본 해결.** ats2 엔트리를 loginless화하여 `client_entry_id`에서 결정론적 메일 `${client_entry_id}@ats2.loginless.com`을 생성하고 `User.email`(unique)로 계정을 유일하게 만들었다. **동일 `client_entry_id` = 동일 계정으로 수렴**하며, 메일 직접 입력 흐름(복수 계정의 근본 원인)은 폐지됐다. 이로써 「동일 ats_id × 복수 계정(별도 userId)」이라는 본 조사의 전제가 **구조적으로 성립하지 않게 되어 비결정성이 해소될 전망**. 아래 조사 결과(§2~§6)는 **loginless화 이전 상태**의 분석으로 남겨 둔다. 실제 환경 검증은 계속 권장(ats2 측 경로·기존 데이터의 취급).

### 조사 시점의 결론(loginless화 이전)

**「반드시 마지막 리포트가 된다」고는 단정할 수 없다. 오히려 "마지막이 되지 않는 / 비결정이 될 수 있는" 경로가 존재한다(실제 환경/상대측 확인 필요).**

최종 답변은 본 리포지토리 밖의 다음 3가지에 달려 있다.

1. ats2가 결과 표시에 **push(webhook)**와 **pull(external-api)** 중 어느 쪽을 사용하는가
2. push인 경우, ats2가 동일 `client_entry_id`의 webhook을 **후착 덮어쓰기 / 최초 유지 / 복수 유지** 중 어느 것으로 처리하는가(ats2 측 사양)
3. pull인 경우, external-api의 `.first()`(order_by 없음)가 **어느 행을 반환하는가**(AlloyDB 반환 순서)

그리고 조사 시점에 진행 중이던 재설계 시리즈(구 PR #4029 계열·후술 §4)는 이 「복수 계정 문제」를 해결하지 못했다(동일 계정의 재응시가 대상이며 별도 userId는 집약 대상 외). → **이 시리즈는 철수하고 loginless로 pivot하여 근본 해결했다(위 참조).**

---

## 2. 왜 그렇게 되는가(3가지 사실의 연쇄 → 2가지 표시 경로)

### 사실① 애초에 「동일 ats_id × 복수 계정」이 성립한다

`ats_id`(= ats2의 `client_entry_id`)에는 **어디에도 유니크 제약이 없다**. 계정은 **메일 단위**로만 유일하게 관리한다.

| 저장처                           | 유니크 제약                 | 근거                                      |
| -------------------------------- | ---------------------------- | ----------------------------------------- |
| `interview_sessions.ats_id`      | ❌ 없음(nullable)          | `prisma/postgresql/schema.prisma:225`     |
| `interview_reports.ats_id`       | ❌ 없음(nullable)          | `prisma/postgresql/schema.prisma:384`     |
| `job_applicants.applicant_id`    | ❌ 없음(index만)        | `prisma/postgresql/schema.prisma:595,612` |
| `job_applicants`의 유일한 unique | `(user_id, job_id, deleted)` | `prisma/postgresql/schema.prisma:609`     |
| `users.email`                    | ✅ 이것만 UNIQUE           | `prisma/postgresql/schema.prisma:16`      |

→ 다른 메일 = 다른 `user` = 다른 `JobApplicant`/`session`/`report`가 같은 `ats_id`로 몇 행이든 늘어난다. 감지·차단하는 로직은 없다(`src/app/api/auth/[...nextauth]/route.ts:399,439`에서 email로 findUnique→create). 확신도 **high**.

### 사실② 자동 제출은 ats_id를 전혀 보지 않는다(`userId × jobCode` 단위)

`src/services/batch/auto-submission.ts`(현재 브랜치·origin/main 모두 동일. 새 FK 미대응 = 후술 §5)

- 대상 = `reportSubmissionState='planned'`인 세션. 조건에 맞는 **planned 전 건**을 세션 단위로 `executeSubmission` → `updateMany`로 submitted 처리한다(「마지막/최초 1건」으로 좁히는 조건은 없음). `auto-submission.ts:318,380`
- `InterviewReport.sessionId`가 `@unique`이므로 **1세션 = 최대 1리포트**. `prisma/postgresql/schema.prisma:381`
- 제출할 때마다 `processAts2Integration`이 **세션 단위로 webhook**을 전송 → `report_url = /company-report/{sessionId}`. 세션이 여러 개면 **서로 다른 여러 URL**이 ats2로 전송된다. `auto-submission.ts:133,459` / `src/services/ats/ats2/webhook.ts:90,104`
- **다른 user 간의 배타 제어(나머지를 declined로 만듦)는 없다**. declined 로직은 수동 제출 route에만 있고 `userId × jobId` 스코프다. `src/app/api/jobs/[jobId]/sessions/[sessionId]/interview-reports/submission-state/route.ts:221,252`

대상 선택의 상세 조건(days-after / period-ended의 2가지 모드):

- **days-after**: `sessionDate < (오늘 0시 − (daysAfter−1)일)`. config마다 daysAfter가 있음(예: max=1=다음 날, default=7). `auto-submission.ts:307`
- **period-ended**: Job의 `UsagePeriod.endDate` 초과이면서 `isMaxInterview=true`인 config에서만 발화하며, 횟수·실시일과 관계없이 planned 전 건 제출. `auto-submission.ts:303`
- 횟수 필터: period-ended=전체 사용자 / isMaxInterview=`count===limit` / 그 외=`count<limit`. 횟수는 InterviewReport 건수를 userId별로 집계. `auto-submission.ts:91,209`
- 멱등성: `executeSubmission`은 해당 sessionId의 planned 건수가 0이면 건너뛴다. 트랜잭션/행 잠금 없음. `auto-submission.ts:362`

확신도 **high**.

### 사실③ 표시는 `session_id`로 유일하게 결정된다 → 「어느 URL이 ats2에 남는가」가 전부

표시 화면 `CompanyReport`는 **URL의 `sessionId`만으로** 모든 데이터(탭/섹션/전사/동영상)를 취득한다. ats_id를 횡단해 「최신을 고르는」 로직은 표시 측에 **없다**. `src/app/(entry)/company-report/[sessionId]/page.tsx` / `src/components/contents/company-report/company-report.tsx:73,86`

그 `sessionId`를 포함한 URL을 만드는 경로가 **2가지 계통** 있으며, 여기서 동작이 갈린다.

| 경로                                              | 구조                                                                                                                                | 「마지막」이 되는가                                                                                                                           | 근거                                                                                |
| ------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------ | ----------------------------------------------------------------------------------- |
| **(A) push webhook**                              | 제출 처리한 **세션마다** 개별 `report_url`을 ats2로 전송                                                                     | ats2가 「후착 덮어쓰기」 사양이면 마지막이 된다. **덮어쓰기 사양은 ats2 측에 달려 있음(app0 코드로는 알 수 없음)**                                       | `src/services/ats/ats2/webhook.ts:90` / `src/services/batch/auto-submission.ts:459` |
| **(B) pull API(external-api `job_candidates`)** | `ats_id` → JobApplicant를 **`.first()`(order_by 없음)로 1건** 취득 → 그 user의 report를 `created_at desc` → **첫 번째 submitted** | 선택된 **1개 계정 안에서는 최신**이지만 **어느 계정이 선택될지는 부정**. 다른 계정의 새 면접은 보지 않음 → **전체의 마지막이라고는 할 수 없음** | `app1/services/external-api/app/services/job_candidates/main.py:175,207,227`       |

> 보충: `applicant_ai_insights/main.py`는 또 별개로, submitted 필터도 report_url 생성도 하지 않으며 `.first()`로 선택된 1명의 사용자의 전체 finished 세션을 `session_date 오름차순`으로 반환한다. `main.py:115,155`

확신도 **high**.

---

## 3. 각 레이어의 ats_id 흐름(보충)

```
ats2 POST /ats2 (client_entry_id)
  └→ TemporaryAtsSession.compoundId에 저장 + Cookie 발급   src/app/(ats)/ats2/route.ts:48,67
       └→ 로그인 시 NextAuth jwt callback이 token.atsId에 싣는다   route.ts(auth):350,443
            ├→ JobApplicant.applicantId에 기록(userId×jobId 단위로 findFirst→create)  route.ts(auth):429,439
            └→ session.user.ats_id에도 실린다
                 └→ 면접 중 ai-backend /api/v1/interview_response에 atsId를 본문으로 전송
                      └→ ai-backend가 세션 생성 시(최초 save_session) InterviewSession.ats_id에 저장
                         (app1-ai-backend/app/services/session_manager.py:71, INSERT 시에만·자체 생성하지 않음)
```

- `InterviewSession.ats_id`는 **프런트에는 기록하는 지점이 없고 ai-backend가 부여**(추측대로 확증). 값은 프런트에서 온 `atsId`(= ATS의 client_entry_id / compound_id). 확신도 **high**.
- ai-backend는 `UserInterviewCount`를 전혀 갱신하지 않는다(횟수 관리는 프런트 Prisma의 책무). `job_applicant_id` FK도 미대응이라 NULL 그대로다. 확신도 **high**.

---

## 4. 【이력】FK 재설계 시리즈(구 PR #4029 계열)와 본 문의의 관계

> 🔻 **2026-06-01 갱신: 이 FK 재설계 시리즈는 철수 완료.** loginless로 pivot하여 본 문의(복수 계정 문제)를 근본 해결했다(§1 참조). 후속 PR #4030~#4036은 CLOSE 완료·브랜치 삭제 완료. main에 머지된 #4029(FK 열)·#4144(unique 확장)는 남겨 둠(#4144는 loginless가 의존). 본 섹션은 조사 시점의 분석으로 남겨 둔다.
> 조사 시점(2026-05-30)에는 「ats2 재응시 대응·FK 모델」 재설계가 진행 중이었다. 당시 docs 브랜치는 origin/main보다 약 30커밋 뒤처져 있어 #4029의 스키마 변경을 포함하지 않았다. §2의 사실은 「#4029 머지 전」 상태에 기반한다.
> ⚠️ 또한 당시 본 섹션의 결론 「이 재설계 시리즈는 복수 계정 문제를 해결하지 않는다」는 옳았고, **그렇기 때문에 loginless로 pivot했다**(loginless는 `User.email` unique로 계정을 수렴시키므로 별도 userId가 늘지 않는다).

### 시리즈 전체(10 PR)

| PR        | 상태       | 내용                                                                       | 역할               |
| --------- | ---------- | -------------------------------------------------------------------------- | ------------------ |
| #4027     | MERGED     | 조사·대응 방침 docs                                                        | 계획               |
| #4141     | MERGED     | ER 다이어그램에 `job_applicant_id` 추가 기재                                             | docs               |
| **#4029** | **MERGED** | `InterviewSession`/`UserInterviewCount`에 `job_applicant_id` FK 컬럼 추가 | DB(1)              |
| #4144     | OPEN       | `JobApplicant` unique를 `(userId,jobId,applicantId,deleted)`로 확장       | DB(2) ※#4030의 전제 |
| #4030     | OPEN       | auth: `client_entry_id`별로 JobApplicant 생성                           | auth               |
| #4032     | OPEN       | 면접 횟수/세션 API를 `jobApplicantId` 단위로 스코프                   | api                |
| #4033     | OPEN       | 제출 상태 API를 `jobApplicantId` 단위로 스코프                              | api                |
| #4034     | OPEN       | 자동 제출 배치를 `jobApplicantId` 단위로 집계                               | batch              |
| #4035     | OPEN       | hook에 ats_id를 전달                                                      | hook               |
| #4036     | OPEN       | custom result pages에 ats_id를 연결                                       | component          |

확신도 **high**(`gh pr list`).

### #4029에서 실제로 바뀐 것(PR 본문과 실제 diff가 괴리. 실제 diff 기준)

- `InterviewSession.jobApplicantId BigInt?` + `@@index` + JobApplicant에 대한 relation 추가. `prisma/postgresql/schema.prisma:218,237,242`(origin/main)
- `UserInterviewCount.jobApplicantId BigInt?` + relation 추가. 같은 파일 `:427,440`
- migration(`...003506_add_job_applicant_fk_for_ats2_retake`): **컬럼 + index + FK 제약(ON DELETE SET NULL)뿐. 데이터 이행/백필 없음, unique 제약 변경 없음**.
- **`JobApplicant.@@unique([userId, jobId, deleted])`는 #4029에서 변경되지 않았다**(applicantId는 index만). applicant_id로의 unique 확장은 **#4144(미머지)**.
- seed 변경은 prettier 정형뿐(무관).
- 확신도 **high**.

### 머지 순서의 필수 제약·주의

- **#4144(unique 확장) → #4030(client_entry_id마다 create)** 순서가 아니면 #4030의 create가 **구 unique 위반**이 된다. 확신도 **high**.
- **#4029 / #4144의 PR 본문은 실제 diff와 괴리**(오래된 「ats_id 스코프 안」의 복사 붙여넣기가 잔존). 리뷰는 body가 아니라 diff를 볼 것.
- **#4035의 diff에 구세대 migration `20260519152229_add_ats_id_scope_for_ats2_retake`가 혼입**(2세대의 설계가 혼재). 머지 전 재점검 필요. 확신도 **high**.

### 본 문의(복수 계정)에 대한 영향: **해결하지 않는다**

- 재설계는 「**동일 계정(userId)이 다른 이벤트(별도 client_entry_id)로 재응시**」한 것을 `job_applicant_id`로 응시 단위에 집약하는 설계.
- JobApplicant의 동일 인물 판정 축은 **`userId`를 포함한다**(#4144 이후 `@@unique([userId,jobId,applicantId,deleted])`, #4030의 검색도 `where.userId`). → **다른 메일 = 다른 userId면 JobApplicant도 InterviewSession도 별개**이며 `jobApplicantId`로도 묶을 수 없다.
- ⇒ **「동일 ats_id를 복수 계정(별도 userId)으로 응시」한다는 본 문의의 시나리오는 이 시리즈의 대상 외**. 확신도 **high**.

---

## 5. 각 시스템의 「새 FK(job_applicant_id) 대응 상황」 매트릭스

| 시스템                                  | 현재 동작 단위               | 새 FK 대응                  | 근거                                                                  |
| ----------------------------------------- | ---------------------------- | ------------------------- | --------------------------------------------------------------------- |
| Prisma schema (main)                      | `job_applicant_id` FK 추가 완료 | ✅ 완료(#4029)            | `schema.prisma:218,427`(main)                                         |
| Prisma schema (본 docs 브랜치)            | FK 없음                      | ❌ 미대응(30커밋 뒤처짐)   | 현재 브랜치 `schema.prisma`                                            |
| auto-submission 배치                    | `userId × jobCode`           | ❌ 미대응(main 버전도 diff 없음) | `src/services/batch/auto-submission.ts`(grep 0건)                   |
| 수동 제출/declined 배타                    | `userId × jobId`             | ❌ 미대응                     | `submission-state/route.ts:221,252`                                   |
| ats2 webhook                             | `session.id` 단위            | ❌ 미대응                     | `src/services/ats/ats2/webhook.ts:90,104`                             |
| external-api `job_candidates`             | `applicant_id` → `.first()`  | ❌ 미대응(참조 0건)          | `app1/services/external-api/app/services/job_candidates/main.py:183` |
| external-api `applicant_ai_insights`      | `applicant_id` → `.first()`  | ❌ 미대응                     | `.../applicant_ai_insights/main.py:115`                               |
| ai-backend (InterviewSession.ats_id 기록) | `ats_id` 문자열              | ❌ 미대응(컬럼 없음·NULL) | `app1-ai-backend/app/services/session_manager.py:71`                 |

→ **#4029는 스키마에 FK를 추가했을 뿐**이며, 배치·각 API·external-api·ai-backend의 로직은 **모두 기존 그대로**(#4032~#4036에서 순차 대응 예정이나 전부 오픈). 확신도 **high**.

### external-api의 `.first()` 문제(실제 코드로 확증)

- `_find_job_applicant`: `applicant_id == client_entry_id` AND `deleted=False`로만 filter, **`order_by` 없는 `.first()`**. 여러 건이 해당하면 DB가 반환하는 임의의 1행. `job_candidates/main.py:175-191`, `applicant_ai_insights/main.py:95-116`
- `_get_report_submission_state`: 그 1명 user의 InterviewReport를 `created_at desc`로 취득해 첫 번째 `submitted`를 반환(submitted가 여러 개면 최신). `job_candidates/main.py:193-235`
- URL 형식 `{APP_URL}/company-report/{session_id}`. `main.py:237`
- **applicant_id nullable 괴리(확인 완료·사실)**: external-api는 `applicant_id = Column(String(255), nullable=False)`(`models/job_applicant.py:32`), Prisma는 `String?`. 비ATS 사용자는 `applicantId=null`로 JobApplicant가 생성되므로(`route.ts(auth):443`) external-api 측에서 null 행을 읽으면 불일치가 생길 수 있다.
- 확신도 **high**.

---

## 6. 확정 사실 / 실제 환경 검증 필요의 원인 구분

### 확정(코드로 단정 가능·high)

- 동일 ATS ID는 복수 계정(별도 userId)·복수 세션·복수 리포트에 연결될 수 있다(유니크 제약 없음).
- 자동 제출은 ats_id를 보지 않고 `userId×jobCode` 단위로 planned를 **전 건** 개별 submitted 처리. 다른 user 간 declined 없음.
- 표시 리포트는 `report_url`의 `session_id`로 유일하게 결정되며, 표시 측에 ats_id를 횡단하는 「최신 선택」 로직은 없다.
- external-api(pull)는 `.first()`(order_by 없음)로 1명의 user에 고정 → 그 user 안의 최신 submitted를 반환한다. 복수 계정이면 **전체의 마지막을 놓친다**.
- 진행 중인 재설계(#4029 계열)는 「복수 계정(별도 userId) 문제」를 해결하지 않는다.

### 실제 환경/상대측 확인 필요(코드만으로는 불가능)

**ats2 측(외부 ATS) 사양**

- [ ] ats2는 동일 `client_entry_id`의 여러 webhook(서로 다른 report_url)을 **후착 덮어쓰기 / 최초 유지 / 복수 유지** 중 어느 것으로 처리하는가. ← 본 질문의 최종 답변을 좌우하는 **가장 중요한 항목**. ats2 측 문서 또는 상대측 확인.
- [ ] 결과 열람은 push된 report_url을 사용하는가, pull API(`GET /job_candidates/{client_entry_id}`의 company_report_url)를 사용하는가. 운영상 어느 경로인가.

**external-api（pull API）**

- [ ] `_find_job_applicant`의 `.first()`(순서 지정 없음)가 동일 applicant_id의 여러 행(여러 user)에 대해 AlloyDB에서 어느 행을 반환하는가(기본 키 오름차순=오래된 등록이 먼저 나오기 쉽지만 보장 없음).
- [ ] 실제 경로가 `job_candidates`(company_report_url)인지 `applicant_ai_insights`(섹션 요약)인지 webhook 유래인지. 경로에 따라 동작이 다르다.
- [ ] applicant_id nullable 괴리(Prisma `String?` / external-api `nullable=False`)의 영향 범위.

**배치 실행 환경**

- [ ] 자동 제출 배치의 **실제 스케줄러 정의는 IaC에 존재하지 않는다**(Terraform에 있는 것은 모니터링/알림뿐. `app1-gcp-infra/environments/production-service1/main.tf:838-851`). 「9시 JST/`0 9 * * *`」는 구현되지 않은 검토 자료(`docs/requirements/20251024_gcp_service_comparison.md`)의 값. 실제 cron/TZ/빈도를 `gcloud`로 확인:
  ```
  gcloud scheduler jobs list --location=asia-northeast1 --project=app1-service1-prod
  gcloud run jobs list      --region=asia-northeast1   --project=app1-service1-prod  # auto-submission-service1-production
  gcloud scheduler jobs describe <name> --location=asia-northeast1 --project=app1-service1-prod
  ```
  (service2 등은 project가 다르므로 환경별로 확인)

**app1-ai-backend / DB 실데이터**

- [ ] 여러 메일의 여러 user가 동일 ats_id를 가질 때 각 user의 `InterviewSession.atsId` / `InterviewReport.atsId`에 실제로 어떻게 저장되는가(webhook은 `session.atsId`를 그대로 `client_entry_id`로 전송한다).
- [ ] 수동 제출 없이 자동 제출에 이르고, 다른 user 간에 planned가 declined 처리되지 않아 여러 submitted가 ats2에 나란히 쌓이는 실데이터 확인.

### 관련 PR과의 대조(갱신 완료)

- [x] #4029는 **머지 완료**(오늘 2026-05-30). 본 docs 브랜치에는 미반영(30커밋 뒤처짐).
- [ ] 재설계 시리즈(#4144→#4030→#4032/#4033/#4034/#4035/#4036) 머지 후, 본 조사의 전제(unique 제약 없음·복수 JobApplicant 허용)가 어떻게 바뀌는지 재평가. 다만 **별도 userId의 복수 계정 문제는 본 시리즈에서는 미해결**이라는 점에 유의.
- [ ] #4144 body가 내세우는 「PG 부분 유니크 인덱스(비ATS=applicant_id NULL 중복 방지)」가 실제 diff에 포함되지 않았을 가능성. 확인 필요.

---

## 7. 구현 방침

> ✅ **2026-06-01: loginless(PR #4167·머지 완료)로 근본 대응 완료.** ats2를 loginless화하여 `client_entry_id` → 결정론적 메일 `${client_entry_id}@ats2.loginless.com` → `User.email`(unique)로 **동일 `client_entry_id`를 동일 계정으로 수렴**시켰다. 이로써 「복수 계정 문제」 자체(다른 메일을 직접 입력해 별도 userId가 늘어나는 경로)가 DB 제약으로 차단됐다. 상세는 task 1 문서 [20260530-reexam-different-client-entry-id.md](./20260530-reexam-different-client-entry-id.md)의 「## 방침 전환: loginless로 pivot」을 참조.

조사 시점에 상정했던 논점(참고·이력):

- 본 문의에 대한 1차 답변은 「**ats2 측 사양 + 실제 경로 확인 대기**」로 회신하는 것이 정확했다(코드상으로는 단정 불가).
- 「복수 계정 문제」를 막으려면 ats_id 축으로의 수렴이 필요 → **loginless화(메일 직접 입력 폐지)로 실현**. FK 재설계 시리즈(userId 축)는 이 문제를 해결하지 않으므로 철수했다.

## 8. TODO

- [x] 복수 계정 문제의 근본 대응(loginless화·PR #4167 머지 완료)
- [ ] 실제 환경 검증(loginless화 이후): 동일 `client_entry_id`로 여러 번 응시 → 동일 계정 수렴을 확인 / 다른 `client_entry_id` → 별도 리포트를 확인
- [ ] §6 「실제 환경 검증 필요」 중 ats2 측 결과 열람 경로(push report_url인지 pull job_candidates인지) 확인(loginless화 이후에도 경로 자체는 그대로이므로 계속 유효)
- [ ] external-api `.first()`(order_by 없음)의 동작: loginless화로 동일 client_entry_id가 단일 계정으로 수렴하면 해당 행이 1건에 가까워져 비결정성은 줄어들지만, 이행 전의 기존 복수 계정 데이터가 남아 있는 동안은 확인 필요

## 메모

- 조사 방법: 멀티 에이전트 병행 조사(영역 A=자동 제출 / B=데이터 모델 / C=ats2 열람 + 추가 5개 영역=PR 실상/external-api/auto-submission 새 FK/infra/ai-backend). 근거는 `file:line` + 확신도 포함.
- 본 docs 브랜치가 main보다 뒤처진 점에 주의. 구현·재검증은 최신 main 기준으로 수행할 것.
