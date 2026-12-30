# PR #4024 동작 확인 기록 — 자동 제출 배치 company4 (ats2) 연동

관련 PR: [#4024](https://github.com/company1/app1-frontend/pull/4024) `feat: 자동 제출 배치에 company4 (ats2 연동) 설정과 분기 추가`(MERGED)

## 0. 검증 상태

**결과: ✅ 완료 (2026-05-19, QA 환경 `app2-development`)**

| 관점                                           | 상태                                           |
| ---------------------------------------------- | ---------------------------------------------- |
| B. `case 'ats2'` 분기에 도달                   | ✅ 달성                                        |
| C. webhook 전송 → DB가 `submitted`로 전이     | ✅ 달성(`ats_sync_status = 'success'` 포함)  |
| D. PDF 업로드 미실행                      | ✅ 달성(배치 로그에 Ats1 PDF 관련 출력 없음) |
| A. dry-run으로 기존 동작의 regression 없음        | 생략(본 검증에서는 실제 환경 실행만 실시)             |
| E. webhook 실패 시 `ats_sync_status = 'failed'` | 생략                                           |

## 1. 목적과 범위

본 PR은 다음 2가지를 추가했다.

| 파일                                 | 변경 내용                                                                                                                                                        |
| ---------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `src/services/batch/auto-submission.ts`  | `processATSIntegration`의 switch에 `case 'ats2'`를 추가하고 `processAts2Integration`(`Ats2WebhookService.sendInterviewCompletedWebhook` 호출)을 신규 구현 |
| `scripts/batch/daily/auto-submission.ts` | `company4-max-qa` / `company4-default-qa`(QA 환경용)와 `company4-max` / `company4-default`(운영 환경용) 4건을 `configs`에 추가                             |

PR 본체의 품질 게이트(lint / format / test / type-check)는 PR에서 확인을 마쳤으므로 여기서는 다루지 않는다. 운영 환경(`company4-a89757fd-...`) 확인은 QA 완료 후 운영 판단을 거쳐 별도로 실시한다. 본 기록에서는 QA만 다룬다.

## 2. 환경

| 항목                                | 값                                                                                                                                                              |
| ----------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 검증 환경                            | QA(development)                                                                                                                                               |
| GCP 프로젝트 ID                 | `app2-development`                                                                                                                                            |
| 배치 Job 이름                       | `auto-submission-app2-development`                                                                                                                            |
| 프런트엔드 Cloud Run 서비스 이름 | `web-app2-development`                                                                                                                                        |
| 프런트엔드 URL                  | `https://app.development.app2.app0-dev.example`                                                                                                                |
| DB                                  | AlloyDB（PostgreSQL）`app2`                                                                                                                                   |
| webhook 수신 엔드포인트          | `https://app.development.app2.app0-dev.example/test/webhook-receiver`(`src/app/(ats)/test/webhook-receiver/route.ts` / 수신 로그만 출력하고 200을 반환하는 테스트용) |
| company4 Company `ats_integration`  | `ats2`（seed: `prisma/seeds/development/data/companies.json:167`）                                                                                             |
| company4 Company `ats_webhook_url`  | 위 테스트 엔드포인트(seed:168)                                                                                                                            |
| company4 Job `code`                 | `company4`（seed: `prisma/seeds/development/data/jobs.json:775`）                                                                                               |

## 3. 실시 기록

### 3.1 브랜치 반영 확인 ✅

- [x] PR #4024 머지 후의 이미지가 QA Cloud Run Job에 배포된 것을 확인

### 3.2 검증용 데이터 준비(AlloyDB)

> **주의:** AlloyDB(PostgreSQL)의 실제 테이블 이름은 Prisma의 `@@map`으로 스네이크 케이스 복수형에 매핑되어 있다(`Job` → `jobs`, `InterviewSession` → `interview_sessions`, `InterviewReport` → `interview_reports`, `Company` → `companies`). 컬럼 이름도 마찬가지로 스네이크 케이스로 되어 있다. SQL은 실제 테이블 이름·실제 컬럼 이름으로 작성한다.

#### 실시 절차

- [x] **`jobs.interview_limit = 1`로 설정**(max 경로 검증용)

  ```sql
  UPDATE jobs SET interview_limit = 1 WHERE code = 'company4';
  ```

- [x] **검증 대상 session으로 `891c9877-1f8a-4c91-a803-0a25c18ecc24`를 선정**

  | 항목            | 값                                                                                    |
  | --------------- | ------------------------------------------------------------------------------------- |
  | session id      | `891c9877-1f8a-4c91-a803-0a25c18ecc24`                                                |
  | user_id         | `6e9dbf75-3353-4a61-a729-493b44dae2b1`                                                |
  | ats_id          | `company1-test-applicant-001`(non-null ✅ → `Ats2WebhookService`의 요구 조건을 충족) |
  | session_date    | `2026-01-19T07:21:23Z`(오늘 00:00보다 과거 ✅)                                      |
  | ats_integration | `ats2` ✅                                                                            |

- [x] **`101f6a8d`의 report를 `planned`로 되돌림**(이전 sync 흔적도 삭제)

  ```sql
  UPDATE interview_reports
  SET report_submission_state = 'planned',
      ats_sync_status = NULL,
      ats_synced_at = NULL
  WHERE session_id = '891c9877-1f8a-4c91-a803-0a25c18ecc24';
  ```

- [x] **간섭 session `c1dfb9ea-81d9-4545-ab87-4ed069a7f788`의 report를 일시적으로 논리 삭제**

  같은 `user_id: fa3b1877-...`에 company4의 report가 2건 있어 `getUserInterviewCounts`(`src/services/batch/auto-submission.ts:170-204`, state와 관계없이 전체 건수 카운트)가 `interview_count = 2`를 반환했고, `max`(==1)/`default`(<1) 어느 경로에도 맞지 않는 문제가 발생했다. `67469e7d` 쪽(`ats_id = NULL`이라 원래 검증에 쓸 수 없음)을 일시적으로 지워 count를 1로 좁혔다. **§5에서 반드시 복원한다.**

  ```sql
  UPDATE interview_reports
  SET deleted = true, deleted_at = NOW()
  WHERE session_id = 'c1dfb9ea-81d9-4545-ab87-4ed069a7f788';
  ```

- [x] **반영 확인**: `fa3b1877-...`의 `interview_count = 1`이 되어 `company4-max-qa`(`interview_count === interview_limit === 1`)에서 추출되는 상태에 도달

### 3.3 로그 조회 명령

> **주기(중요):** 배치 Job 자체의 로그와 webhook 수신 측 로그는 GCP 리소스 타입이 서로 다르다(`cloud_run_job` vs `cloud_run_revision`). 혼동하지 말 것.

- 배치 Job 측(송신 측):

  ```bash
  gcloud logging read \
    'resource.type=cloud_run_job AND resource.labels.job_name=auto-submission-app2-development' \
    --project=app2-development --freshness=15m --limit=80 \
    --format='value(timestamp,textPayload)' --order=asc
  ```

- webhook 수신 측(프런트엔드 `web-app2-development` Cloud Run 서비스):

  ```bash
  gcloud logging read \
    'resource.type=cloud_run_revision AND resource.labels.service_name=web-app2-development AND textPayload:"[TEST] Webhook"' \
    --project=app2-development --freshness=15m --limit=20 \
    --format='value(timestamp,textPayload)' --order=asc
  ```

- HTTP Load Balancer 측(경로 확인용):

  ```bash
  gcloud logging read \
    'resource.type=http_load_balancer AND httpRequest.requestUrl:"/test/webhook-receiver"' \
    --project=app2-development --freshness=15m --limit=10 \
    --format='value(timestamp,httpRequest.status,httpRequest.requestMethod,httpRequest.latency)' --order=asc
  ```

## 4. 검증 결과

### 4.1 관점 B / C: 실제 환경에서 ats2 분기에 들어가 webhook이 전송될 것 ✅

`auto-submission-app2-development` Job 실행 → **4개 레이어(배치 → LB → Cloud Run 수신 → DB) 모두에서 증거를 확인**.

#### 배치 Job 측 로그(송신) — 2026-05-19 09:01:51 UTC

```
📋 처리 중:          company4 (company4)
📋 자동 제출 처리 시작: company4 (company4)
   면접 횟수 제한: 1회
   면접 실시 현황:
     - User 6e9dbf75-3353-4a61-a729-493b44dae2b1: 1회
   필터 후 사용자: 1명
   📅 기준 일시: 2026-05-18T15:00:00.000Z (1일 전 실시분을 대상)
   대상 세션: 1건
   대상 리포트:  1건
📝 제출 실행: User fa3b1877-..., Session 101f6a8d-...
🔗 ATS 연동: ats2
🎯 ats2 webhook 전송:                            Session 101f6a8d-...
🎯 ats2 webhook: Checking session              101f6a8d-...
🔍 ats2 webhook response: 200
✅ Successfully sent ats2 webhook for session: 101f6a8d-...
✅ ats2 webhook 성공:                            Session 101f6a8d-...
   ✅ 성공: 101f6a8d-...
```

→ `processAts2Integration` 분기에 도달했고(**관점 B 달성**), HTTP 200을 받아 `✅ ats2 webhook 성공`이 출력됐다.

#### HTTP Load Balancer 측 로그(경로)

```
POST https://app.development.app2.app0-dev.example/test/webhook-receiver
status: 200, latency: 23ms, user-agent: node
```

#### Cloud Run 수신 측 로그(수신, `web-app2-development` 서비스)

```json
{
  "event": "interview_completed",
  "client_entry_id": "company1-test-applicant-001",
  "completed_at": "2026-05-19T09:01:51.168Z",
  "report_url": "https://app.development.app2.app0-dev.example/company-report/custom/company4/891c9877-1f8a-4c91-a803-0a25c18ecc24?company_code=company4&job_code=company4"
}
```

→ 페이로드 전 항목이 기대대로다. 특히 `report_url`이 **`/company-report/custom/company4/<sessionId>` 형식**(`isCustom: true, version: 'company4'`의 효과)인 것을 확인.

#### DB 상태 전이 ✅

| 컬럼                  | 검증 전    | 검증 후                    |
| ----------------------- | --------- | ------------------------- |
| report_submission_state | `planned` | `submitted` ✅            |
| ats_sync_status         | `NULL`    | `success` ✅              |
| ats_synced_at           | `NULL`    | ≈ 2026-05-19 09:01:51Z ✅ |

→ **관점 C 달성**.

### 4.2 관점 D: PDF 업로드가 실행되지 않을 것 ✅

- 배치 Job 로그에 `📄 Ats1 PDF 전송`이나 `uploadAts1InterviewReportPdf` 관련 출력이 **전혀 없는** 것을 확인
- `Ats2WebhookService` 관련 출력만으로 완결
- `processAts2Integration`(`src/services/batch/auto-submission.ts:413-432`)에 PDF 업로드 처리가 포함되지 않은 사양이 실제 환경 로그로도 뒷받침됐다

## 5. 뒷정리

검증 완료 후 **원래대로 되돌려야 할** 항목:

- [ ] `jobs.interview_limit`을 원래 값 `NULL`로 되돌림

  ```sql
  UPDATE jobs SET interview_limit = NULL WHERE code = 'company4';
  ```

- [ ] **`67469e7d`의 report 논리 삭제 해제(필수·잊지 말 것)**

  ```sql
  UPDATE interview_reports
  SET deleted = false, deleted_at = NULL
  WHERE session_id = 'c1dfb9ea-81d9-4545-ab87-4ed069a7f788';
  ```

- [ ] `101f6a8d`의 검증 후 상태(`report_submission_state = 'submitted'` / `ats_sync_status = 'success'`) 처리는 운영 판단
  - 검증 전에도 `submitted`였으므로 실질적으로 원래 상태와 같다. 손대지 않아도 무해
  - 다음 배치 실행 시에는 `planned`가 아니므로 재전송되지 않는다

## 6. 완료 조건

- [x] 관점 B: company4가 `case 'ats2'`로 분기하고 webhook이 전송된다
- [x] 관점 C: webhook 성공 후 DB가 `submitted` / `success`로 전이한다
- [x] 관점 D: PDF 업로드가 실행되지 않는다
- [ ] 뒷정리(§5) 완료

## 7. 참고

- `src/services/batch/auto-submission.ts:351-372` — `processATSIntegration` switch
- `src/services/batch/auto-submission.ts:413-432` — `processAts2Integration`
- `src/services/ats/ats2/webhook.ts` — `Ats2WebhookService.sendInterviewCompletedWebhook`
- `src/app/(ats)/test/webhook-receiver/route.ts` — 테스트용 webhook 수신 엔드포인트(운영에서는 404)
- `scripts/batch/daily/auto-submission.ts:372-396` — company4 QA configs
- `scripts/batch/daily/auto-submission.ts:890-913` — company4 운영 configs
