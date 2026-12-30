# 면접 횟수 리셋 재설계(세션 아카이브 방식) 구현 작업 기록

작성일: 2026-08-17
최종 갱신: 2026-08-17
상태: 계획 중

## 개요

web의 면접 로그 상세(Drawer)에 있는 「면접 횟수 리셋」은 count=0으로 만드는 동시에 대상 세션·리포트를 논리 삭제한다. 그래서 (1) 정상적인 리포트까지 기업 화면에서 사라져 「횟수만 리셋」할 방법이 없고, (2) 행이 사라질 뿐이라 리셋했다는 사실이 보이지 않는다는 문제가 있다. 추가 조사에서는, 논리 삭제와 각 소비자의 `deleted` 필터가 어긋나 지원자 쪽 result 화면이 무한 로딩·제출 불가가 되는 문제, 자동 제출 배치가 deleted를 무시하는 문제 등 구조적 버그가 확정되었다.

이번 재설계에서는 **세션 수준의 「아카이브」 상태를 새로 만들고**, 리셋을 「user×job 일괄 초기화(모든 활성 세션의 아카이브 + count=0)」로 바꾼다. 리포트는 논리 삭제하지 않고 기업 화면에 라벨을 붙여 계속 표시한다.

- 관련 리뷰 산출물: `docs/work/20260817-interview-count-reset-redesign.html`(tweakable plan, 2026-08-17 사용자 승인 완료)
- 대상 리포지토리: `app1-frontend`(지원자 쪽 + 배치 + 스키마) / `app1/services/web`(기업 화면 + 리셋 API)

## 결정 사항(승인 완료)

### A1. 데이터 모델: 세션 수준의 아카이브 상태 신규 도입【채택】

`interview_sessions`에 다음을 추가한다.

| 컬럼 | 타입 | 설명 |
|---|---|---|
| `archived_at` | Timestamptz NULL | 아카이브 일시. NULL = 활성 |
| `archived_by` | VARCHAR NULL | 실행자(web 로그인 사용자의 email) |

**활성 조건식: `deleted = false AND archived_at IS NULL`**을 단일 정의로 삼고, 다음 소비자를 모두 여기에 맞춘다:
재응시 게이트(submitted 판정) / 제출 유일 제약 / 자동 제출 배치 / 지원자 쪽 result 화면의 세션 조회 / report-status 계열 API / check-job-state의 이동 대상 결정.

리포트(`feedback_reports` / `interview_reports`)는 **논리 삭제도 상태 변경도 하지 않는다**. 제출 상태(submitted 등)는 과거의 사실로 동결하고, 표시만 「제출 완료(아카이브)」로 한다.

**기각한 대안:**
- `report_submission_state`에 archived 추가: 무효화 단위는 「응시 기록 전체」이지 리포트 하나가 아니다. feedback_reports에는 반영되지 않고, submitted였다는 사실이 enum 전환으로 사라진다.
- 기존 `deleted` 재활용 + 기업 화면에 표시: 진짜 삭제(잘못된 데이터)와 리셋 흔적을 구분할 수 없다. 과거에 삭제한 항목이 모든 기업 화면에 다시 나타나는 이행 리스크가 있다.
- 기존 submitted를 declined로 변경: 재응시는 가능해지지만 리셋 사실은 여전히 보이지 않는다. declined의 의미(다른 리포트 제출에 따른 철회)가 둘로 갈려, 기업에는 제출한 것이 멋대로 철회된 것처럼 보인다.

의미 정리: `deleted` = 진짜 삭제(숨김·잘못된 데이터 등) / `archived` = 리셋 흔적(보임·동결).

### A2. ATS 이중 제출: 허용 + 경고 표시【잠정 결정→승인】

submitted(ATS 제출 완료) 리포트를 포함한 user×job을 리셋할 때는, 확인 대화상자에 「ATS에 제출된 리포트가 있습니다. 재응시 후에는 새 결과가 별도로 전송됩니다」라고 명시한다. 리셋 자체는 막지 않는다(현재 운영에서도 재응시→재제출로 ATS에 두 번째 건이 접수되므로 전제는 같다).

### A3. 리셋 단위: user×job 일괄 초기화 1개 조작【채택】

sessionId를 시작점으로 user×job을 찾아, 트랜잭션 1개로 처리한다:
1. 그 user×job의 **모든 활성 세션**을 `archived_at = now, archived_by = 실행자`로 갱신(`updateMany` + 활성 조건식 → 멱등)
2. `user_interview_counts`: `count = 0, resetCount + 1, lastResetAt = now`(`totalCount`는 그대로)
3. 리포트의 논리 삭제는 **폐지**

현재의 「세션 1개만 삭제·count는 전부 리셋」 방식이 만드는 모순 상태(count=0인데 submitted가 남아 있음 → 재응시 차단·제출 400)를 구조적으로 없앤다. 세션 단위 아카이브·count 수동 조정은 오조작 위험이 커서 도입하지 않는다(YAGNI).

**응시 중인 세션의 처리:** 미완료(`is_finished = false`)인 활성 세션도 일괄 아카이브 대상에 포함한다(어중간한 상태를 남기지 않는다). 지원자가 실제로 응시 중이면 그 응시의 result 화면은 조건식 적용 후 「리포트 없음」으로 처리되므로, 확인 대화상자에 「지원자가 응시 중이 아님을 확인해 주세요」라는 주의 문구를 넣는다.
### A4. result 화면의 무한 로딩 구제 범위【잠정 결정→승인】

이번 설계는 「조건식 통일」까지다. report-status 계열 API 2개에 활성 조건식을 적용하는 것(아카이브/삭제된 항목에는 isReady를 반환하지 않음)은 범위 안이다. 「validSessions가 비었을 때의 게이트가 delayed 구제 표시보다 바깥쪽에 있어 영구 스피너가 된다」는, 8개 파일에 복제된 구조 문제는 **별도 Issue로 분리**한다(리포트 생성 실패로 인한 무한 로딩은 리셋과 독립된 결함이기 때문).

### A5. 아카이브된 세션에 대한 조작 가드【잠정 결정→승인】

열람은 가능, 조작은 불가. 리포트 열람·동영상 열람은 그대로 가능하게 두고, 재분석(지원자용/기업용)·반려·제출 상태 변경은 UI 비활성화 + 서버 측 가드(400)로 이중으로 막는다. 재분석은 리포트 행을 덮어쓰므로 동결 방침과 어긋나고, 반려는 제출 유일 제약의 대상이 아닌 행을 움직이게 되기 때문이다.

### A6. 기업 화면의 아카이브 표시【잠정 결정→승인】

- 상세 Drawer의 세션 선택지·목록에 「리셋됨」 배지 + 아카이브 일시
- 모든 세션이 아카이브여도 사용자 행은 목록에 남긴다(현재는 사라진다)
- 제출 상태는 동결값 + 아카이브 병기(예: 「제출 완료(아카이브)」)
- 상세 Drawer에 실시 횟수(count / interviewLimit)와 리셋 횟수(resetCount / lastResetAt)를 표시
- CSV 출력에는 아카이브 행을 포함하고 아카이브 열을 추가한다(상세는 구현 시 확정)

## 현황 조사 확정 사실(2026-08-16 조사)

| # | 사실 | 위치 |
|---|---|---|
| 1 | 현재 리셋은 트랜잭션 1개로 count=0 + 지정한 세션 1개의 sessions/feedback_reports/interview_reports를 논리 삭제 | web `src/app/api/interview-sessions/[sessionId]/interview-count-reset/route.ts:62-91` |
| 2 | report-status 계열 API 2개가 deleted를 무시 → 「completed인데 validSessions가 비어 있음」 때문에 영구 스피너 | `src/app/api/feedback/[sessionId]/report-status/route.ts` / `src/app/api/interview-report/[sessionId]/interview-summary/report-status/route.ts` |
| 3 | 자동 제출 배치의 executeSubmission이 deleted를 무시해 submitted 처리 + ATS 전송이 일어날 수 있다 | `src/services/batch/auto-submission.ts:466-492` |
| 4 | 제출 유일 제약은 active session + active report 기준으로 job당 submitted 1건. 재응시 모달은 submitted가 1건 있으면 응시를 막는다 | `src/app/api/jobs/[jobId]/sessions/[sessionId]/interview-reports/submission-state/route.ts:255-281` / `interview-limit-confirmation-modal.tsx:32-33` |
| 5 | 리셋 이력은 resetCount/lastResetAt + Cloud Logging 감사 로그(sessionId만). deletedBy에 해당하는 것은 없다 | web `src/libs/audit-log.server.ts` |
| 6 | app1-frontend의 reset-count API는 호출하는 곳이 0건(죽은 코드)·권한 체크 없음 | `src/app/api/users/[userId]/jobs/[jobId]/reset-count/route.ts` |
| 7 | `user_interview_counts`의 `@@unique([userId, jobId, deletedAt])`는 NULL을 중복으로 보지 않아 효력이 없다 | `prisma/schema.prisma:504` |
| 8 | 리셋 권한은 HR_STAFF 이상. access_code 게이트 없이 메뉴가 항상 표시된다 | web `src/libs/role-permission.ts:142-148` / `interview-logs-drawer.tsx:166` |
| 9 | 목록·상세는 `deleted: false` 필터라서, 세션이 전부 deleted인 사용자 행은 목록에서 사라진다 | web `src/app/api/companies/[companyCode]/jobs/[jobCode]/users/route.ts:161-165` |
## TODO 관리(PR 분할 = Phase. PR1 → PR2 → PR3 순서를 반드시 지킨다)

### Phase 1: 스키마 + 조건식 헬퍼 도입(동작 변화 없음) — PR1
- [ ] `prisma/postgresql` 마이그레이션 작성(`archived_at` / `archived_by` 추가) ※ prisma 스킬·`project_prisma_schema_db_drift` 메모에 따라 DB 불일치 검증을 먼저 실시
- [ ] app1-frontend `prisma/schema.prisma` 갱신
- [ ] web `prisma/schema.prisma` 갱신(같은 AlloyDB)
- [ ] app1-frontend에 활성 조건식 헬퍼(`libs`에 1곳, `{ deleted: false, archivedAt: null }`)
- [ ] web에 같은 헬퍼

### Phase 2: app1-frontend 소비자에 조건식 적용 — PR2
- [ ] 회귀 테스트 선행(TDD: 아카이브된 세션이 각 API에서 보이지 않을 것)
- [ ] `GET /api/users/[userId]/jobs/[jobId]/interview-sessions`에 적용
- [ ] `GET /api/feedback-reports/users/[userId]/jobs/[jobId]`에 적용(이 API는 현재 `interview_sessions.deleted`를 보지 않아 삭제된 세션의 리포트를 「최신」으로 반환한다. session join + 활성 조건식으로 해결)
- [ ] report-status 계열 API 2개에 적용(아카이브/삭제된 항목에는 isReady를 반환하지 않음)
- [ ] submission-state 헬퍼(`findExistingSubmittedReportForJob` / `setOtherReportsToDeclinedForJob`)에 적용
- [ ] check-job-state의 이동 대상 결정에 적용
- [ ] 자동 제출 배치의 모든 쿼리에 적용(`executeSubmission`의 deleted 무시 = 확정 사실 3의 수정 포함)

### Phase 3: web 리셋 API 새 사양 + UI — PR3
- [ ] `interview-count-reset` route를 「user×job 일괄 아카이브 + count=0」으로 변경(리포트 논리 삭제 폐지)
- [ ] Route Handler 테스트 신설(현재 0건): 정상 케이스 / 멱등성 / 테넌트 대조 / submitted가 포함된 경우
- [ ] 감사 로그 parameters 확충(userId / jobId / archivedSessionIds / beforeCount)
- [ ] 목록·상세 API가 아카이브 행을 `isArchived` 플래그와 함께 반환하도록 변경(사용자 행이 사라지지 않게 한다 = 확정 사실 9의 수정)
- [ ] UI: 「리셋됨」 배지 + 아카이브 일시, 제출 상태 동결 표시, 실시 횟수·리셋 횟수 표시
- [ ] 리셋 확인 대화상자 문구 교체(「삭제」→「아카이브」 + submitted 포함 시 ATS 경고)
- [ ] 아카이브된 세션의 조작 가드(재분석·반려·제출 변경: UI 비활성화 + API 400)
- [ ] CSV 출력의 아카이브 열 대응

### Phase 4: 정리 — PR4
- [ ] app1-frontend의 `reset-count` API 삭제(호출하는 곳 0건·권한 체크 없음)
- [ ] `.claude/skills/interview-count-reset`(수동 SQL 절차)을 새 사양(아카이브 방식)으로 갱신

### 별도 Issue로 분리(이번 범위 밖)
- [ ] result 화면 8개 파일의 「validSessions가 비었을 때의 게이트가 delayed 표시보다 바깥쪽」 구조 수정(리포트 생성 실패 시의 구제)
- [ ] `user_interview_counts`의 partial unique index 수정(확정 사실 7)
- [ ] 재분석 프록시(/api/ai-backend/*)의 테넌트 대조 미실시(조사 중 발견한 보안 과제)

## 테스트·확인 사항

- app1-frontend: hook / API route / 배치의 단위 테스트(vi.fn()). 아카이브된 세션이 있는 경우의 「재응시 가능·새 리포트 제출 가능·자동 제출이 아카이브를 건드리지 않음」을 필수 케이스로 한다
- web: 리셋 API의 Route Handler 테스트, `use-reset-interview-count.hook` 테스트 갱신
- E2E/수동: 리셋 → 기업 화면에서 아카이브 표시 확인 → 지원자가 재응시 → 새 리포트 제출 → ATS 전송까지의 일련의 흐름
- 배포 순서 검증: PR2가 운영에 반영되기 전에 PR3을 내보내지 않는다(아카이브된 세션을 지원자 쪽이 읽어 버리기 때문)

## 의사결정 기록·배운 점

- 「제출하지 않음(declined)으로 낮추는」 안은 사용자와의 논의에서 검토했지만, 리셋이 보이지 않는 문제가 그대로 남고 declined의 의미가 둘로 갈리기 때문에 기각(A1 참조)
- codex 세컨드 오피니언은 이용 한도(~2026-09-15) 때문에 받지 못했다. 이번 설계는 자체 분석만으로 진행했다
- 이행: 기존 `deleted = true` 데이터는 복원하지 않는다. 과거 리셋분을 보이게 할 필요가 생기면 개별 SQL로 `archived`로 옮긴다
