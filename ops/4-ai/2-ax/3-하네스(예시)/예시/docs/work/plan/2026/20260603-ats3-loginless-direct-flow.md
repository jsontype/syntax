# 구현 계획: ATS3 직접 loginless 흐름(안 A)

- 작성일: 2026-06-03
- 기표자: dev1
- 관련 문서: [`docs/ats/ats3/integration-check-guide.md`](../../docs/ats/ats3/integration-check-guide.md)
- 관련 PR: #4188(ATS3 연동 문서)

---

## 1. 배경·방침

ATS3 연동은 **직접 링크(GET)를 밟는** 형식이다. 갱신 처리를 GET의 입구 라우트에서 하는 것은 어색하므로,
ATS 입구 라우트(`/ats3` POST)를 거치지 않고 **직접 `/loginless`로 이동하는** 흐름(안 A)을 채택한다.

연동 URL:

```
https://app.entry-interview.app0.example/loginless?company_code={company_code}&job_code={job_code}&client_entry_id={client_entry_id}&ats_integration=ats3
```

### 결정 사항

- **안 A를 채택**: `/ats3`를 거치지 않고 직접 `/loginless`. `client_entry_id`는 쿼리 파라미터에서 취득한다
  (temp session이 존재하지 않으므로, 쿼리 직접 취득은 허용한다)
- **안 B는 자산으로 남김**: 기존 `/ats3`(POST) 라우트는 삭제하지 않고 온존. 향후 POST로 연동하는 사업자를 위해
  ats2와 같은 형태(temp session 경유)의 구현 패턴을 재사용할 수 있는 상태를 유지한다

## 2. 현황 정리(As-Is)

| 경로 | 입구 | 이동처 | loginless session endpoint | client_entry_id의 취득원 |
| --- | --- | --- | --- | --- |
| ats2 | POST `/ats2` | `/loginless?ats_integration=ats2` | `/api/ats/ats2/loginless/session` | temp_session Cookie |
| ats1 | POST `/ats1/v2` | `/loginless` | `/api/ats/ats1/loginless/session` | temp_session Cookie |
| **ats3(현재)** | POST `/ats3` | `/`(구 흐름·loginless 미경유)| 없음 | — |

- ATS3만 구 흐름에 남겨져 있다
- `LoginlessEntry`는 현재 `company_code` / `job_code` / `ats_integration`만 읽고, `client_entry_id`를 다루지 않는다
- 기존 loginless session endpoint는 `temp_session_id` Cookie → `TemporaryAtsSession.compoundId`에서 식별자를 취득

## 3. 복로(webhook) 성립 체인(확인 완료·수정 불필요)

```
새 ats3 session endpoint: createSessionToken({ atsId: client_entry_id, atsIntegration: 'ats3' })
  → loginless authorize: route.ts:258-259  (ats_id / ats_integration을 user에 싣는다)
  → jwt callback:        route.ts:387-388  (token.atsId / token.atsIntegration)
  → session callback:    route.ts:510-511  (session.user.ats_id / ats_integration)
  → InterviewSession.atsId / atsIntegration
  → services/ats/ats3/webhook.ts가 참조해 ATS3로 webhook 전송
```

→ **왕로에서 atsId를 세션에 싣는 체인은 성립한다(nextauth 수정 불필요).**

> ⚠️ **갱신(2026-06-03)**: 위 내용은 「atsId가 `InterviewSession`까지 전파된다」는 것의 확인에 불과하다.
> 실제로 ATS3에 결과를 반환하는 **전송 처리(`src/services/ats/ats3/webhook.ts`)는 ATS3의 실제 API 사양(지원자 정보 갱신 API)과 괴리되어 있어 수정 필요**.
> 자세한 내용은 「§8 복로(ATS3 지원자 정보 갱신 API) 대응 항목 도출」을 참조.

## 4. 구현 태스크(To-Be)

### Phase 1: loginless session endpoint(신규·temp session 비의존)

- [x] `src/app/api/ats/ats3/loginless/session/route.ts`를 신규 작성 ✅ PR #4190
  - ats2판(`src/app/api/ats/ats2/loginless/session/route.ts`)을 베이스로 하되 아래를 변경:
    - `getTempSession` / `validateTemporarySession`을 **삭제**
    - 요청 바디에서 `clientEntryId`를 직접 받는다
    - 유효성 검사: `companyCode` / `jobCode` / `clientEntryId` / `consents`(terms, privacy) 필수
    - `validateJob(jobCode)`는 답습
    - `findOrCreateUser(clientEntryId)`: email = `${clientEntryId}@ats3.loginless.com`(소문자화)
    - `findOrCreateJobApplicant(userId, jobId, clientEntryId)`(applicantId = clientEntryId, isLoginless: true)
    - `insertConsentRecordOf(jobApplicant.id)`
    - `createSessionToken({ provider: 'ats3', providerAccountId: clientEntryId, companyCode, jobCode, jobId, atsIntegration: ATS_TYPE_ATS3, atsId: clientEntryId, consents })`
  - `LOGINLESS_EMAIL_DOMAIN = \`${ATS_TYPE_ATS3}.loginless.com\``

### Phase 2: LoginlessEntry 수정

- [x] `src/components/contents/loginless-entry/loginless-entry.tsx` ✅ PR #4190
  - `ATS_TYPE_ATS3`를 import
  - `LOGINLESS_SESSION_ENDPOINTS`에 `[ATS_TYPE_ATS3]: '/api/ats/ats3/loginless/session'`을 추가
  - `const clientEntryId = searchParams.get('client_entry_id') ?? undefined;`를 추가
  - `handleSubmit`의 POST 바디에 `clientEntryId`를 포함시킨다
    (temp session 형태의 ats2/ats1 endpoint는 잉여 필드를 무시하므로 하위 호환)
  - ※ 직접 접근에서는 `temp_session_id_*` Cookie가 없다. 해당 Cookie 검사는 현재 주석 처리(TODO)되어 있으므로 차단하지 않는 것을 확인

### Phase 3: 테스트(frontend 스킬 준수)

- [x] `src/app/api/ats/ats3/loginless/session/__tests__/route.test.ts` ✅ PR #4190(12케이스 pass)
  - ats2판 테스트를 베이스로, temp session 관련을 client_entry_id 직접 취득으로 치환
  - 케이스: 필수 파라미터 누락 400 / consents 부족 400 / job not found 404 / 정상 케이스 토큰 반환 /
    `createSessionToken`이 `atsIntegration: 'ats3'`·`atsId: clientEntryId`로 호출됨
- [ ] `LoginlessEntry`: `ats_integration=ats3`일 때 `/api/ats/ats3/loginless/session`에 `clientEntryId`를 붙여 POST되는지의 테스트(컴포넌트 테스트)← **미대응**

### Phase 4: 문서 갱신

- [x] `docs/ats/ats3/integration-check-guide.md` ✅ main 머지 완료(PR #4188)
  - 엔드포인트/연동 URL을 `/loginless?...&ats_integration=ats3`(client_entry_id 포함)로 변경
  - 왕로 절차를 「링크 → loginless 시작 화면 → AI 면접 시작 버튼 → enter-name」으로 갱신
  - 복로(webhook) 장은 변경 없음

## 5. 범위 밖 / 현행 유지

- `/ats3`(POST) 라우트 및 temp session 형태 ats3 endpoint의 신설 → **이번에는 대상 밖(안 B 자산으로 현상 온존)**
- nextauth / webhook 쪽의 로직 수정(불필요)
- ats2 / ats1의 기존 동작(변경하지 않음·하위 호환 유지)

## 6. 유의점

- **`client_entry_id`가 URL 쿼리에 실린다**(액세스 로그/이력/Referer). GET 링크인 이상 불가피.
  ats2/ats1(POST 바디)과의 차이로서 사내에 공유한다
- `ats_id_{company}_{job}` Cookie는 실제 소비처가 보이지 않으며(action-log는 session의 `ats_integration`을 참조),
  안 A에서 설정하지 않아도 실질적 해는 적을 전망 → 구현 시에 최종 확인
- 식별 축(`docs/ats/ats2/requirements/20260530_...md`): ATS3는 「1인 1이벤트」 운용이므로
  종래의 `(user, job)` 2축으로 문제없다(`ats_id` 3축 대응은 ats2 요건 쪽의 범위)

## 8. 복로(ATS3 지원자 정보 갱신 API) 대응 항목 도출

참고: [`docs/ats/ats3/reference/applicant-update-api.md`](../../docs/ats/ats3/reference/applicant-update-api.md)(ATS3 제공 사양의 발췌)

### 8.1 결론

현재의 `src/services/ats/ats3/webhook.ts`는 「독자 JSON을 `atsWebhookUrl`에 POST하는」 구현이며,
**ATS3의 실제 API(지원자 정보 갱신 API `/ats3/api/update_applicants.cfm`)와는 형식·인증·성공 여부 판정이 모두 다르다**.
ATS3에 실제로 결과를 반환하려면 전송 처리를 ATS3 사양에 맞춰 다시 만들어야 한다.

| 관점 | 현재 구현(webhook.ts) | ATS3 실제 API 사양 | 대응 |
| --- | --- | --- | --- |
| 전송처 | `Company.atsWebhookUrl` | `(각 환경)/ats3/api/update_applicants.cfm` | URL을 ATS3 실제 엔드포인트로 설정 |
| Content-Type | `application/json` | `application/x-www-form-urlencoded`(폼) | **형식 변경** |
| 인증 헤더 | 없음 | `Authorization`(액세스 토큰) + `X-CompanyToken`(연동 회사 토큰) | **2개 토큰의 보관·부여가 필요** |
| 바디 | `{event, client_entry_id, completed_at, report_url}` | `id`(=client_entry_id) + `status_name=AI面接完了`(AI 면접 완료) + 리포트 URL(저장 위치 확정 필요) | **파라미터 재설계**(§8.2-C) |
| 성공 여부 판정 | HTTP 200/201 | HTTP는 항상 200, 바디의 `status==="success"` / `code===2000`으로 판정 | **판정 로직 변경** |
| 재시도 간격 | 2000ms × attempt | API 실행은 **1분 이상** 간격을 두는 규약 | **즉시 재시도를 폐지하고 1회 전송**(§8.2-D) |
| 장애 시 | 즉시 3회 재시도 | 매일 4:30–5:30 재기동·월 1회 유지보수 있음 | 🔵 **일단 범위 밖**(실패는 기록만·지연 재전송은 향후 검토) |

### 8.2 대응 태스크

#### A. 인증 정보의 보관(데이터 모델)

> 🟡 **임시 확정(보관 방식은 확인 중)**: 토큰은 ATS3의 시스템 = 계정 단위(≒ 우리의 `Company` 단위)로 발행된다는
> 것을 자료에서 읽을 수 있으므로, **안 B(`Company`에 컬럼 추가)를 본선 후보로 임시 확정**. 확인 결과에 따라 변경될 수 있다.

- 보관 방식의 선택지:
  - **안 B(본선 후보·임시 확정)**: `Company`에 ATS3용 토큰 2종을 nullable 컬럼으로 추가
    - 액세스 토큰(`Authorization`용) / 연동 회사 토큰(`X-CompanyToken`용)
    - 기존 `atsWebhookUrl`(기업 단위 설정)과 함께 둘 수 있어, 기업별 분기가 자연스럽다
    - MySQL/PostgreSQL 양쪽 schema + migration + `prisma/types.ts` + seed 반영(prisma 스킬 준수)
  - 안 A(대항): 환경 변수(Ats1의 `ATS1_API_SUBSCRIPTION_KEY`와 같은 방식). 실질적으로 1세트의 글로벌 값이므로,
    여러 ATS3 기업을 기업별 토큰으로 처리하기에는 부적합
- [ ] **기밀 정보의 취급**: 토큰은 비밀 정보. 안 B에서도 **seed JSON에 평문으로 두지 않는다**(`company1-ats3`도 seed에서는 null,
  실제 값은 관리 화면/직접 투입/Secret 경유로 설정). 암호화 at rest 또는 Secret Manager 참조 방식을 검토
- [ ] **확인 중**: 토큰/허용 IP의 설정 단위(시스템 = 기업 단위인지, 모집 단위인지)를 ATS3에 확인 → 보관 입도를 확정

> 🟡 **잠정 구현(2026-06-03)**: 보관 방식 확정 전에 선행 구현하기 위해, `webhook.ts`는 당분간 **환경 변수(`ATS3_ACCESS_TOKEN` / `ATS3_COMPANY_TOKEN`)**에서 토큰을 읽는 임시 구현(Ats1과 같은 방식).
> 안 B(Company 컬럼)로 확정되면, 토큰 취득원을 Company에서 가져오는 형태로 교체한다(취득 지점은 `Ats3WebhookService`의 생성자에 집약 완료).

#### B. 전송 처리의 재작성(`webhook.ts`)✅ 구현 완료(잠정)

- [x] Content-Type을 `application/x-www-form-urlencoded`로 변경하고 폼 파라미터로 전송
- [x] `Authorization` / `X-CompanyToken` 헤더를 부여(토큰은 env에서·§A 잠정)
- [x] 전송처 URL은 `Company.atsWebhookUrl`(= ATS3 실제 엔드포인트)을 그대로 사용
  - ※ 도메인(각 환경 베이스 URL)·URL 표기 흔들림(`api/ats3/...` / `/ats3/api/...`)은 atsWebhookUrl의 설정값에 맡긴다 → ATS3에 최종 확인
- [x] 응답 판정을 바디의 `status` / `code`(`2000`=성공) 기반으로 변경하고 `atsSyncStatus`에 반영
  - 플랫 / `result` 중첩 두 형식에 대응. 실패 시에는 에러 코드·message를 로그 출력

#### C. 연동 내용 확정

**전송 내용(결정·최소 구성)**: 면접 완료 시에 아래를 전송한다. 앞으로 필요에 따라 항목을 추가할 수 있는 설계로 한다.

| 파라미터 | 값 | 비고 |
| --- | --- | --- |
| `id` | `client_entry_id`(= `ats_id`) | **`client_entry_id`가 ATS3 지원자 ID에 연결된다는 상정(일단 이 전제로 구현)** |
| `status_name` | `AI面接完了`(AI 면접 완료, 상수 `ATS3_INTERVIEW_COMPLETED_STATUS`) | ATS3 쪽 마스터에 같은 이름의 상태가 필요(확인 필요) |
| `memo` | 기업용 리포트 URL | **잠정적으로 `memo`에 저장**(향후 `free_<관리 항목 ID>` 등으로 변경 가능) |

구현 상황: 위 3개 항목을 `webhook.ts`에서 전송하는 형태로 구현 완료(✅). 아래는 ATS3 쪽 확인 사항(구현은 전제를 두고 진행):

- [ ] **`id`의 매핑 확인**: `client_entry_id`(= `ats_id`)가 ATS3 지원자 ID(`id`, int 8자리·유니크)에 연결되는 것을 ATS3 쪽에서 확인 ← **일단 이 상정으로 구현**
- [ ] **`status_name=AI面接完了`**(AI 면접 완료): ATS3의 상태 마스터에 「AI面接完了」가 존재하고, 완전 일치로 유일하게 갱신할 수 있는 것을 확인(없으면 ATS3 쪽에서 준비)
- [ ] **리포트 URL의 저장 위치**: 잠정적으로 `memo`를 채택. 향후 전용 관리 항목 `free_<관리 항목 ID>`로 바꿀 경우에는 관리 항목 ID를 받아야 함
- [x] 빈 값은 `""`로 보낸다(`null` 불가): 전송 3개 항목은 항상 값이 있으므로 해당 없음. `URLSearchParams`로 조립

#### D. 레이트 제한·장애 내성 ✅ 구현 완료

- [x] **즉시 재시도(2s/4s ×3)를 폐지하고, 동기 전송은 1회만** 하도록 했다
  - ATS3는 「API 실행은 1분 이상 간격」을 요구. 동기 요청 안에서 1분 이상 기다리는 재시도는 불가하므로, 재시도 자체를 하지 않는다
  - 면접 완료마다의 단발 전송이므로, 통상 운용에서는 실행 빈도가 낮아 1분 간격 규약에 저촉되지 않는다
- [x] 전송 실패 시에는 `atsSyncStatus=failed`를 기록할 뿐(동기 처리 안에서는 재전송하지 않음)
- 🔵 **일단 범위 밖(향후 검토)**: 재기동 시간대(매일 4:30–5:30)·비정기 유지보수 시의 **지연 재전송(failed를 주워 담는 daily/hourly 배치)**
  - 필요해지는 시점에, 기존 `scripts/batch/daily/auto-submission.ts`와 같은 틀로 재전송 배치를 신설한다

### 8.3 범위·전제

- 본 섹션은 **복로만**이 대상. 왕로(§4, PR #4190에서 대응 완료)에는 영향 없음
- C의 전송 내용은 최소 구성(`id` + `status_name=AI面接完了`(AI 면접 완료) + 리포트 URL)으로 결정 완료. 나머지는 ATS3 쪽 확인(id 연결·상태 마스터·URL 저장 위치)뿐
- A의 토큰 보관 방식(Secret Manager인지 DB인지)이 정해지지 않으면 B의 구현 방침이 굳지 않으므로, A → B 순으로 진행한다

## 9. 변경 이력

| 날짜 | 내용 | 변경자 |
| --- | --- | --- |
| 2026-06-03 | 초판 작성(안 A 채택, 조사 결과를 구현 계획으로 정리) | dev1 |
| 2026-06-03 | §8 추가. ATS3 지원자 정보 갱신 API 사양을 바탕으로 복로의 수정 필요 지점(인증·형식·성공 여부 판정·레이트 제한)을 도출 | dev1 |
| 2026-06-03 | §4 완료 태스크에 체크(왕로 PR #4190 / 가이드 PR #4188). §8.2-A 토큰 보관을 안 B 임시 확정(확인 중)으로 갱신 | dev1 |
| 2026-06-03 | §8.2-C 복로의 전송 내용을 결정(`id`=client_entry_id / `status_name`=AI面接完了(AI 면접 완료) / 리포트 URL 별도 항목·최소 구성) | dev1 |
| 2026-06-03 | §8.2-D 즉시 재시도 폐지(동기 1회 전송). 재기동 시간대의 지연 재전송은 일단 범위 밖(향후 검토) | dev1 |
| 2026-06-03 | 복로 앱 구현(`webhook.ts`/`types.ts` 재작성 + 테스트). B/D 완료, C는 임시 확정(id 상정·memo·토큰은 env 잠정). 발화 = 리포트 제출임을 확인 | dev1 |
