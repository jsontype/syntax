# 진척 관리: 4개 태스크 횡단(2026-05-30)

각 태스크의 상세·조사·구현은 개별 파일에 기재. 본 파일은 전체 진척을 일원 관리한다.

## 공통 전제

- **4개 태스크 모두 ats2(ats2) 고객사 대상 대응**
- 작업은 **태스크마다 서브 에이전트로 대응**하고, **병행해서 진행**
- 관련 디렉터리:
  - 문서: `docs/ats/ats2/`
  - 구현: `src/app/(ats)/ats2/`

### ats2 연동 전제 지식(코드 맵)

**용어**: ats2 쪽 지원자 식별자 `client_entry_id` = app0 안에서는 `ats_id`(Cookie명 / DB 컬럼명)

**전체 플로우**:

1. ats2 ATS에서 `POST /ats2`(query: `company_code`,`job_code` / body: `client_entry_id`)
2. `temporaryAtsSession`에 임시 저장 → Cookie(`temp_session_id_*`, `ats_id_*`, 30분) → 홈(랜딩 화면)으로 리다이렉트
3. 로그인 불필요 entry → 면접 셋업 → 면접 실시 → 리포트 저장
4. 면접 완료 시 ats2 webhook 전송(`Company.atsWebhookUrl` 앞)
5. 자동 제출 배치로 `planned` → `submitted`로 상태 전이

**주요 파일**:

| 항목                         | 경로                                                                                        |
| ---------------------------- | ------------------------------------------------------------------------------------------- |
| ats2 문서           | `docs/ats/ats2/{README.md, integration-check-guide.md, ats2-test.html}`                   |
| ATS 통합 가이드                | `docs/ats/integration-guide.md`                                                             |
| 진입점(POST 수신) | `src/app/(ats)/ats2/route.ts`                                                              |
| 랜딩 화면(홈)           | `src/app/page.tsx` / `src/components/contents/top/top.tsx`                                  |
| 로그인 불필요 entry         | `src/components/contents/loginless-entry/loginless-entry.tsx`                               |
| ATS 타입 정의·상수              | `src/types/ats-integration.ts`(`ATS_TYPE_ATS2`, `ATS_COOKIE_NAMES.ATS_ID`)                |
| ats2 webhook                | `src/services/ats/ats2/{webhook.ts, types.ts, index.ts}`                                    |
| 자동 제출 서비스             | `src/services/batch/auto-submission.ts`                                                     |
| 자동 제출 배치               | `scripts/batch/daily/auto-submission.ts`(매일 아침 9:00 JST)                                    |
| 제출 상태 API                  | `src/app/api/jobs/[jobId]/sessions/[sessionId]/interview-reports/submission-state/route.ts` |
| 면접 횟수 리셋 API          | `src/app/api/users/[userId]/jobs/[jobId]/reset-count/route.ts`                              |
| 액션 로그 API            | `src/app/api/action-logs/route.ts`                                                          |

**관련 DB 필드**: `Company.atsIntegration` / `Company.atsWebhookUrl` / `Job.interviewLimit` / `Job.usagePeriod` / `InterviewReport.reportSubmissionState`(`planned`→`submitted`/`declined`) / `TemporaryAtsSession.compoundId`(=`client_entry_id`)

## 태스크 목록과 진척

| #   | 태스크                                                        | 개별 자료                                                                           | 상태                                       | 담당 | 비고                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                 |
| --- | ------------------------------------------------------------- | ---------------------------------------------------------------------------------- | ------------------------------------------------ | ---- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1   | 다른 이벤트(client_entry_id)에서의 재응시 가부 확인·대응 | [reexam-different-client-entry-id](./20260530-reexam-different-client-entry-id.md) | 완료(loginless #4167 머지 완료·FK 재설계 철회 완료) | -    | **loginless 구현 PR #4167을 main에 머지 완료(2026-06-01). task1·task2를 loginless로 한 번에 해결.** `client_entry_id`마다 별도 계정(`applicantId=client_entry_id`인 JobApplicant·`${client_entry_id}@ats2.loginless.com` 결정론적 메일을 `User.email` unique로 일의화)을 발행하는 방식. ats2 entry를 `/loginless` 이동으로 변경·전용 session API 신설·`loginless-entry.tsx`에서 엔드포인트 분기. FK 재설계는 **전부 철회 완료**: #4030/#4032/#4033/#4034/#4035/#4036을 CLOSE＋브랜치 삭제, 구 ats2 webhook/seed 브랜치(#2996/#3044/#3045/#3986)도 정리. main 머지 완료된 #4029(FK 열·미사용 nullable로 잔존)·#4144(unique 확장·**loginless가 의존하므로 잔존 필수**)는 잔존(reverse migration은 운영 리스크 때문에 미채택). 남은 과제: custom-result `default-limited/result.tsx`의 `useAts1Integration` 잔존(ats2 도달 시 webhook 누락 우려)／#4029 FK 열의 최종 처리／`client_entry_id`의 유일성·문자 종류·길이(≤171)에 대한 ats2 사양 확인. |
| 2   | 복수 계정 응시 시 면접 리포트 표시 동작 조사·대응        | [multi-account-report-display](./20260530-multi-account-report-display.md)         | loginless #4167로 근본 대응 완료(실기 검증은 권장) | -    | 멀티 에이전트 조사 완료·문의에 대한 잠정 답변 기재 완료. 조사 시점의 결론 「『반드시 마지막 면접 리포트가 된다』고는 단정할 수 없음(비결정적이 될 수 있음)」. **loginless #4167(2026-06-01 머지 완료)로 근본 대응 완료**: 동일 `client_entry_id` → 결정론적 메일 → `User.email` unique로 **동일 계정에 수렴**하고, 메일 수기 입력 플로우(복수 계정의 근본 원인)가 폐지 → 「동일 ats_id × 복수 계정(다른 userId)」이라는 전제가 구조적으로 성립하지 않게 되어 비결정성이 해소될 전망(task1과 공통 대응). **실기 검증은 계속 권장**(ats2 쪽 결과 열람 경로 push/pull·기존 복수 계정 데이터의 취급·external-api `.first()`의 잔존 영향).                                                                                                                                                                                                                                                                                                                                   |
| 3   | app0의 기존 token을 AI 면접에서 싱크하는 대응                   | [app0-token-sync](./20260530-app0-token-sync.md)                           | 조사 완료·요건 정리 중                             | -    | external-api `authorizations.py`의 OAuth 토큰 취득 처리를 조사 완료(app0 API로 중계해 oauth_clients.access_token에 저장). 사용자 요청 「`_update_oauth_client_token`을 관리 화면에서 실행(인증 상태 판정→미인증이면 secret 입력→토큰 취득·갱신)」을 기재. 관리 화면의 소재는 미특정(신규 작성 가능성 높음, 배치 위치 특정 필요). 구현 방침은 논점 5개를 정리(확정 전)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                |
| 4   | AI 면접 커스터마이즈의 랜딩 화면 이외에서도 webhook을 발화시키는 대응   | [webhook-non-landing-screen](./20260530-webhook-non-landing-screen.md)             | 완료(PR #4140 머지 완료)                      | -    | feedback-history의 제출(submitted) 시에 ATS webhook을 발화하는 형태로 구현(hook 집약·ats2 멱등화 가드 추가). 당초의 표준 Result 마운트 발화안은 철회. 영향 범위를 ats2로 한정(ats1/ats3은 발화 그대로·null 연동 없음은 미발화). 기존 기능에는 거의 영향 없음. mergedAt 2026-05-30T02:16:14Z / CI 전체 pass                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                 |

### 상태 범례

- 미착수 / 조사 중 / 구현 중 / 리뷰 중 / 검증 중 / 완료

## 전체 메모·연락 사항

- **작업 방침**: 모든 태스크는 서브 에이전트로 대응·병행해서 진행한다.
- **공통 확인 필요 사항**: 결과 열람/연동 경로(push webhook의 `report_url` 경로인지 pull의 external-api `job_candidates` 경로인지)는 #2와 #4에 공통으로 영향을 주는 논점. ats2 측에 확인 필요.

## 갱신 이력

| 날짜       | 내용                                                                                                                                                                                       |
| ---------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| 2026-05-30 | 4개 태스크분의 자료와 진척 관리 자료 작성                                                                                                                                                        |
| 2026-05-30 | 태스크 1에 관련 PR(#4027,#4029~#4034)을 기재, 상태를 조사 중으로 갱신                                                                                                                      |
| 2026-05-30 | 각 태스크의 조사 결과를 반영해 진척 상태를 갱신(#2 멀티 조사 완료, #3 요건 정리, #4 구현 방침 정리)                                                                                             |
| 2026-05-30 | task 4: PR #4140 머지 완료, 영향 범위를 ats2로 한정                                                                                                                                       |
| 2026-05-30 | task 1의 진척을 실태에 맞게 갱신(조사 완료·구현 중. DB 기반 #4029/#4144 머지 완료, 나머지는 backend 4건 Open＋프런트 미착수, seed 파손의 대응 필요 사항 추가 기재)                                               |
| 2026-06-01 | task1: 방식을 loginless로 pivot하기로 결정, FK 재설계는 롤백 방침(task2와 공통 대응·구현 방식/이행은 결정 필요)                                                                                  |
| 2026-06-01 | task1/2: ats2 loginless 구현(PR #4167)을 main에 머지. FK 재설계는 롤백으로                                                                                                               |
| 2026-06-01 | task1/2: loginless #4167 머지, FK 재설계(#4030-4036)를 전부 철회(CLOSE＋브랜치 삭제), 구 ats2 브랜치(#2996/#3044/#3045/#3986) 정리 완료. #4029/#4144는 잔존(#4144는 loginless가 의존) |
