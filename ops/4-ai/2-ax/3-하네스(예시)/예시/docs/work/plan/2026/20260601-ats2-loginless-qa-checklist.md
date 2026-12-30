# ats2 loginless화 + webhook 발화 QA 동작 확인 체크리스트

> 대상: ats2 loginless화(PR #4167 머지 완료 / mergedAt 2026-06-01) + feedback-history로부터의 ats2 webhook 발화(PR #4140 머지 완료 / mergedAt 2026-05-30)
> 환경: development(app2-development)
> 기존 면접 흐름(면접 실시·리포트 생성 등)은 동작한다는 전제. 본 체크리스트는 **이번의 새 동작만**을 실제 동작으로 확인한다.

## 1. 목적·전제

- **새 동작 A(#4167)**: ats2 entry `/ats2` 경유는 메일 수기 입력을 거치지 않고 `/loginless` → 「AI 면접 시작하기」로 입장. `client_entry_id`(= compoundId)로부터 결정론적 메일 `${client_entry_id}@ats2.loginless.com`으로 User를 find-or-create하고, JobApplicant를 `is_loginless=true`로 발급. 같은 `client_entry_id`는 같은 계정으로 수렴하고, 다른 `client_entry_id`는 다른 계정(재응시 성립).
- **새 동작 B(#4140)**: 표준 제출 흐름(`feedback-history`의 「제출하기」)에서 ats2 webhook이 발화한다(main에서는 미발화였던 경로). 멱등화 가드 있음.
- 확인의 확실도 순: **DB > Network 탭 > 서버 로그 > 수신처**. 화면 표시만으로 합격 여부를 판단하지 않는다(webhook 실패가 제출 흐름을 깨뜨리지 않는 fail-safe 설계이므로).

## 2. 사전 준비

- [ ] **ats2 연동 기업/모집이 dev에 존재**: 검증용으로 `company1-ats2`(`주식회사 company1(ats2 연동)`)를 seed에 추가 완료(PR #4187). `companies.ats_integration='ats2'` / `ats_webhook_url='https://app.development.app2.app0-dev.example/test/webhook-receiver'`(자체 테스트 수신 엔드포인트). **dev seed 투입 후에 유효**. 미설정이면 webhook은 `false`로 빠져나가고 DB도 갱신되지 않는다(`webhook.ts:87-91`).
- [ ] **제출 버튼이 나오는 설정**: 대상 기업이 `disable-submission: false`(`isSubmissionDisabled(companyCode)=false`). `company1-ats2`는 `CUSTOM_COMPANIES_CONFIG` 미등록 → 제출 가능할 전망(**확인 필요**).
- [ ] **`NEXT_PUBLIC_FRONTEND_BASE_URL`이 dev에 설정 완료**: 미설정이면 report_url을 생성할 수 없어 발화하지 않는다(`webhook.ts:94-98`). **dev의 값은 확인 필요**.
- [ ] **entry용 테스트 도구**: `docs/ats/ats2/ats2-test.html`을 `open docs/ats/ats2/ats2-test.html`로 브라우저에 표시. dev 엔드포인트 `https://app.development.app2.app0-dev.example/ats2`.
- [ ] **entry 시의 company/job**: `company_code=company1-ats2` / `job_code=company1-ats2`를 `ats2-test.html`의 폼에 수기 입력한다(dev 프리셋은 `company4`가 기본값이므로 덮어쓴다. `ats2-test.html:230-234`). dev job `company1-ats2`는 seed 추가 완료(PR #4187. 운영은 UUID가 붙은 `company1-ats2-75cb2ed4-...`).
- [ ] **DB 참조 수단**: dev AlloyDB(PostgreSQL)에 SELECT가 가능할 것.
- [ ] **webhook 수신 확인 수단**: 수신처는 자체 `test/webhook-receiver`(`src/app/(ats)/test/webhook-receiver/route.ts`). 수신한 헤더·바디는 `web` 카테고리 Cloud Run 로그에 `=== [TEST] Webhook Received ===`로 출력된다(`.claude/skills/log-collection/scripts/fetch_logs.sh web app2-dev ...`).

## 3. QA 관점 체크리스트

각 항목 = 조작 → 기대 결과 → 확인 방법. **재현 확인은 매번 새 `client_entry_id`로 실시**(멱등화 가드로 두 번째 이후는 전송되지 않으므로).

### ① loginless 입장(메일 수기 입력이 나오지 않음) — #4167

- **조작**: `ats2-test.html`에서 `client_entry_id`(예: `qa-ats2-company1-applicant-001`) + company/job을 입력 → 전송.
- **기대 결과**:
  - 303으로 `/loginless?...&ats_integration=ats2`로 이동하고, loginless 화면(「AI 면접 시작하기」 버튼만)이 표시된다. **구 흐름의 메일 수기 입력 화면은 나오지 않는다**.
  - 「AI 면접 시작하기」를 누르면 `/api/ats/ats2/loginless/session`이 호출되고, `/interview-setup/enter-name`으로 이동해 그대로 면접에 들어갈 수 있다(메일 입력을 요구받지 않는다).
- **확인 방법**: 화면 전환을 육안 확인. Network에서 `POST /ats2`(303) → `/loginless` → `POST /api/ats/ats2/loginless/session`(200·`{token}`)을 확인.

### ② 같은 client_entry_id로 2회 입장 → 같은 계정으로 수렴 — #4167

- **조작**: ①과 같은 `client_entry_id`(예: `qa-ats2-company1-applicant-001`)로 다시 entry → loginless 입장.
- **기대 결과**: 새 User가 늘지 않는다(같은 메일 `qa-ats2-company1-applicant-001@ats2.loginless.com`을 upsert로 재사용). 같은 (user, job, applicant_id)의 JobApplicant가 재사용되고 새로 생성되지 않는다.
- **확인 방법**: 아래 SQL ①②. `users` 건수가 늘지 않았을 것, `job_applicants`가 1행 그대로이고 `is_loginless=true`일 것.

### ③ 다른 client_entry_id로 입장 → 다른 계정·별도 응시(재응시 성립) — #4167

- **조작**: 다른 `client_entry_id`(예: `qa-ats2-company1-applicant-002`)로 entry → loginless 입장 → 면접 실시 → 리포트 생성.
- **기대 결과**: 다른 User(`qa-ats2-company1-applicant-002@ats2.loginless.com`)·다른 JobApplicant·다른 InterviewSession·다른 InterviewReport가 만들어지고, 제출도 독립적으로 가능(같은 모집의 재응시가 다른 계정으로 성립).
- **확인 방법**: 아래 SQL ①③. `qa-ats2-company1-applicant-001`과 `qa-ats2-company1-applicant-002`에서 `users.id` / `interview_sessions.id` / `interview_reports.id`가 각각 다를 것.

### ④ 응시 → feedback-history에서 제출 → ats2 webhook 발화 — #4140

- **조작**: ③의 세션에서 면접 후의 표준 감사 화면 `Result` → 「실시 이력」 → `/feedback-history` → 대상 리포트의 「제출하기」 → 확인 모달에서 「제출하기」 확정.
- **기대 결과**:
  - `interview_reports.report_submission_state='submitted'`이면서 `ats_sync_status='success'` + `ats_synced_at` 설정.
  - 수신처에 `{ event:'interview_completed', client_entry_id, completed_at, report_url }`이 도착한다. `client_entry_id`는 입장 시의 값, `report_url`은 `${NEXT_PUBLIC_FRONTEND_BASE_URL}/company-report/...?company_code=...&job_code=...`.
- **확인 방법**: 아래 SQL ④【가장 확실】. Network에서 `POST /api/ats/ats2/webhook` → `{success:true}`. 서버 로그(`web`)에 `🎯 ats2 webhook: Checking session` → `✅ Successfully sent ats2 webhook for session:`. 수신처가 자체 `test/webhook-receiver`이므로, `web` Cloud Run 로그의 `=== [TEST] Webhook Received ===`에 나오는 수신 바디에서 `client_entry_id` / `report_url`의 수령 내용을 확인할 수 있다.

### ⑤ 같은 client_entry_id를 다른 이벤트로 재응시 → 리포트가 뒤바뀌지 않음 — #4140 / #4167

- **조작**: 같은 `client_entry_id`(②에서 수렴한 계정)로 두 번째 면접을 실시 → feedback-history에서 대상을 골라 제출.
- **기대 결과**: `client_entry_id` 단위로, 제출한 **그 세션의** report_url이 연동된다(오래된/다른 세션의 리포트와 뒤바뀌지 않는다). webhook의 `client_entry_id`는 같지만 `report_url`은 제출 세션의 sessionId를 가리킨다.
- **확인 방법**: 아래 SQL ④를 제출한 `session_id`로 실행해 해당 행만 `success`가 될 것. 수신 페이로드의 `report_url` 끝의 sessionId가 제출 대상과 일치할 것.
  - 보충: 같은 `client_entry_id`의 여러 session 중 제출 조작을 한 session만 발화한다(`feedback-history`는 `targetSessionId` 단위로 전송).

### ⑥ 비영향 확인: 다른 ATS(ats1 등)는 종전대로 — #4140 / #4167

- **조작**: ats1 연동 모집에서 종전대로 entry·응시·제출(실시 가능하면).
- **기대 결과**: loginless 화면은 DEFAULT 경유로 ats1 세션 API(`/api/ats/ats1/loginless/session`)를 호출하고, 제출 시의 ats1 연동도 종전대로. ats2화의 영향을 받지 않는다.
- **확인 방법**: Network에서 ats1용 엔드포인트가 호출될 것. 동작이 main과 동등할 것. **dev에 ats1 검증 환경이 있는지는 확인 필요**.

### ⑦ webhook이 이중 전송되지 않음(멱등화) — #4140

- **조작**: ④에서 `success`가 된 세션에 대해 재제출 조작 또는 자동 제출 배치가 실행되는 케이스를 상정.
- **기대 결과**: 이미 `ats_sync_status='success'`면 전송을 건너뜀(`webhook.ts:76-84`). 수신처에 중복 `interview_completed`가 도착하지 않는다.
- **확인 방법**: 서버 로그에 `ℹ️ ats2 webhook already sent successfully ... skipping`. SQL ④에서 `ats_synced_at`이 갱신되지 않을 것(최초 시각 그대로).

## 4. 확인용 SQL(dev AlloyDB / PostgreSQL)

```sql
-- ① loginless User 확인(같은 client_entry_id는 1건으로 수렴)
-- 기대: 같은 client_entry_id의 email은 항상 1행(②에서 건수 불변)
SELECT id, email, created_at
FROM users
WHERE email = 'qa-ats2-company1-applicant-001@ats2.loginless.com';
```

```sql
-- ② JobApplicant의 수렴·is_loginless 확인
-- 기대: 같은 (user, job, applicant_id)는 1행·is_loginless=true(②에서 중복 생성 없음)
SELECT ja.id, ja.user_id, ja.job_id, ja.applicant_id, ja.is_loginless, ja.created_at
FROM job_applicants ja
JOIN users u ON u.id = ja.user_id
WHERE u.email = 'qa-ats2-company1-applicant-001@ats2.loginless.com'
  AND ja.deleted = false
ORDER BY ja.created_at;
```

```sql
-- ③ 다른 client_entry_id는 다른 계정·별도 응시(재응시 성립)
SELECT u.email, s.id AS session_id, s.ats_id, s.ats_integration, s.created_at
FROM interview_sessions s
JOIN users u ON u.id = s.user_id
WHERE u.email IN ('qa-ats2-company1-applicant-001@ats2.loginless.com', 'qa-ats2-company1-applicant-002@ats2.loginless.com')
ORDER BY u.email, s.created_at;
```

```sql
-- ④ webhook 발화 결과 확인(가장 확실 / ⑤⑦도 같은 SQL로)
-- 기대: report_submission_state='submitted'이면서 ats_sync_status='success'·ats_synced_at 설정
SELECT session_id, ats_id, ats_integration, report_submission_state, ats_sync_status, ats_synced_at
FROM interview_reports
WHERE session_id = '<제출한 sessionId>';
```

## 5. 알려진 유의점 / 대상 밖

- **client_entry_id는 고유하다는 전제**: 계정 수렴 키 겸 메일의 로컬 파트가 되므로, 메일에 쓸 수 있는 안전한 문자 종류·길이(결정론적 메일 전체가 `users.email` 상한 191자, 로컬 파트는 실질 ≤171자)에 들어갈 것. 벗어날 때의 동작은 **확인 필요**(충돌·부정 문자 검증은 본 PR의 주안점 밖).
- **`default-limited/result.tsx`는 ats2 연동 누락 우려(별건·확인 필요)**: `src/components/contents/custom-result/default-limited/result.tsx:59,202`는 현재 `useAts1Integration` 그대로이며, 이 랜딩 화면에 도달하는 모집에서의 제출은 ats2 webhook이 발화하지 않을 가능성이 있다. `feedback-history` 경유(#4140)의 제출에서는 발화하지만, **이 화면에 도달하는 모집에서의 제출은 주의 필요**.
- **`company1-ats2`의 랜딩 화면**: 검증 job의 `interview_end_url`은 `/interview-results/custom/company4`(company4의 커스텀 리포트 화면을 유용). ④⑤의 제출은 `feedback-history` 경유(#4140)로 하므로, 랜딩 화면의 종류와 관계없이 webhook은 발화하는 설계.
- **대상 밖**: 면접 실시 그 자체, 리포트 생성, `interview_end_url` 빈 문자열화(관리 화면 쪽의 별개 현상).
- **관측 시 주의**: 멱등화 가드 때문에 재현 확인은 매번 새 `client_entry_id`/새 세션으로. webhook 실패는 제출 흐름을 깨뜨리지 않는다(화면이 성공으로 표시되어도 DB/로그로 근거 확인 필수).

### 확인 필요(코드/schema로 근거를 확인하지 못한 사실)

- dev의 `NEXT_PUBLIC_FRONTEND_BASE_URL` 값(report_url 생성에 필요).
- `company1-ats2`가 `disable-submission:false`(제출 가능)인지(`CUSTOM_COMPANIES_CONFIG` 미등록이므로 제출 가능할 전망).
- dev에 ats1 검증 환경이 있는지(⑥).
- dev `web` Cloud Run의 서비스 실제 이름(`fetch_logs.sh`의 카테고리 `web` 지정으로 해결될 것으로 상정).

### 해결 완료(seed 추가 PR #4187에 의함)

- dev의 ats2 기업/모집: `company1-ats2`(`주식회사 company1(ats2 연동)`)를 추가. `ats_integration='ats2'` / `ats_webhook_url='https://app.development.app2.app0-dev.example/test/webhook-receiver'`. **dev seed 투입 후에 유효**.
- dev job `company1-ats2`의 실재: seed 추가 완료(운영은 `company1-ats2-75cb2ed4-...`).
- 수신처 확보: 자체 `test/webhook-receiver`를 수신처로 지정 완료(운영 가드도 철거 완료이므로 운영에서도 소통 확인 가능). 수신 내용은 `web` Cloud Run 로그로 근거 확인 가능.
