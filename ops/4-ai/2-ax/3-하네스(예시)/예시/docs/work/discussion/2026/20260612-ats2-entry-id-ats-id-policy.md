# ats2 entry_id 수신·ats_id 저장 대응 방침 정리

- 작성일: 2026-06-12
- 상태: **방침 확정**(확인 필요 사항에 답변 완료, 안 B를 채택)
- 구현 계획: `docs/work/plan/2026/20260612-ats2-entry-id-implementation-plan.md`
- 관련 문서:
  - `docs/ats/integration-guide.md`(ATS 연계 전체 사양)
  - `docs/ats/ats2/requirements/20260530_ats2-retake-by-client-entry-id.md`(재응시 요건)
  - `docs/work/discussion/2026/20260530-reexam-different-client-entry-id.md`(로그인리스화 구현 기록)

---

## 1. 배경과 목적

ats2에서 `entry_id`(ats2 쪽 지원자 ID)를 받아 `ats_id`에 저장하고 싶다.

지금까지 ats2에서는 `client_entry_id`만 받았는데, 이는 **상대 회사의 「모집 × 이벤트 × 지원자」를 유일하게 특정하는 응모 단위 키**이며 ats2 쪽의 지원자(사람) ID가 아니다. 그러나 시스템상 이 두 개념이 다소 뒤섞여 쓰이고 있으므로, 먼저 개념을 다시 정리한 뒤 대응 방침을 정한다.

---

## 2. 용어 정리(본 건의 토대)

| 용어 | 무엇을 유일하게 특정하는가 | 현재 시스템 내의 위치 |
| --- | --- | --- |
| `client_entry_id`(ats2 송신) | **응모 단위**(모집×이벤트×지원자). 이벤트가 바뀌면 동일 인물이라도 다른 값 | `TemporaryAtsSession.compoundId` / User email(`{값}@ats2.loginless.com`) / `JobApplicant.applicantId` / JWT `atsId` / `InterviewSession.atsId` / webhook 반환 키 |
| `entry_id`(ats2, 이번에 신규) | **지원자(사람)**. ats2 쪽 지원자 ID | 미수령·미저장(이번 대응 대상) |
| `ats_id`(DB 컬럼) | 이름상으로는 「ATS 쪽 ID」지만, 실태는 **ATS마다 의미가 제각각**(§3.2) | `interview_sessions.ats_id`(실제 사용) / `interview_reports.ats_id`(**쓰는 쪽이 없는 미사용 컬럼**) |

**중요한 구별**: `client_entry_id`는 「이 응모(응시 슬롯)」를 가리키고, `entry_id`는 「이 사람」을 가리킨다. 재응시 요건(20260530)은 이 차이에 의존하고 있으며, 계정 분리·면접 횟수 제한은 **응모 단위(client_entry_id)**로 수행하는 것이 요건으로 확정되어 있다.

---

## 3. 현황의 사실 관계(조사 결과)

### 3.1 client_entry_id의 데이터 흐름(ats2)

```
[ats2] POST /ats2?company_code&job_code  body: client_entry_id
  ↓ src/app/(ats)/ats2/route.ts:39
  ├─ TemporaryAtsSession.compoundId에 저장(:47)
  └─ Cookie ats_id_{company}_{job}에 저장(:63, action-log용)
  ↓ /loginless 화면(loginless-entry.tsx)
  ↓ POST /api/ats/ats2/loginless/session(route.ts)
  ├─ User.upsert: email = `${compoundId}@ats2.loginless.com`(:91)★계정 분리 키
  ├─ JobApplicant.create: applicantId = compoundId（:119）
  └─ SessionToken: atsId = compoundId（:192）
  ↓ NextAuth JWT（auth route.ts:258,350,387,511）→ session.user.ats_id
  ↓ dialogue request: atsId: session?.user?.ats_id
      (use-get-dialogue-request.hook.ts:121, v1/v2 양쪽)
  ↓ app1-ai-backend interview_response API(atsId 수령 → session_manager.save_session:71)
  └─ interview_sessions.ats_id에 저장
  ↓ 리포트 제출 시
  └─ webhook: payload.client_entry_id = session.atsId
      (src/services/ats/ats2/webhook.ts:116, InterviewSession을 직접 참조)→ ats2로 반환
```

**포인트**:
- `interview_sessions`에 대한 쓰기는 **app1-ai-backend**가 수행한다(프런트에 `interviewSession.create`는 존재하지 않는다). 프런트와 백엔드는 동일 DB(AlloyDB)를 Prisma / SQLAlchemy 두 ORM으로 공유하고 있어, 본 대응은 2개 리포지터리에 걸친다
- `interview_reports.ats_id`는 **어디에서도 쓰이지 않는 미사용 컬럼**(프런트·백엔드 양쪽에 쓰는 쪽이 없음. webhook은 `interview_sessions.atsId`를 직접 참조). 이번 변경 대상에서 제외한다

### 3.2 ats_id 컬럼의 저장값(전체 ATS 횡단)

| ATS | ats_id에 들어가는 값 | 설정 위치 |
| --- | --- | --- |
| service2 | `compound_id`(회원 ID와 동의 = 사람에 가까움) | `api/(service2)/service2/loginless/session/route.ts:154` |
| ats1 | `compound_id`(응모 단위) | `api/ats/ats1/loginless/session/route.ts:218` |
| ats3 | `client_entry_id`(응모 단위) | `api/ats/ats3/loginless/session/route.ts:126` |
| ats2 | `client_entry_id`(응모 단위) | `api/ats/ats2/loginless/session/route.ts:192` |
| ats6 | `client_entry_id`(응모 단위) | Cookie 경유(`(ats)/ats6/route.ts:80`) |

→ `ats_id`는 「ATS로의 반환 키(≒해당 연계에서 받은 식별자를 그대로 보존)」로 기능하고 있으며, **사람 ID인지 응모 단위 ID인지는 ATS에 따라 이미 통일되어 있지 않다**.

### 3.3 ats_id를 읽는 위치(변경 영향의 대상)

| 위치 | 용도 |
| --- | --- |
| `src/services/ats/ats2/webhook.ts:116` | ats2 완료 통지의 `client_entry_id`로 송신(**가장 중요**) |
| `src/services/ats/ats3/webhook.ts:95` / `ats1/webhook.ts:107` / `ats1/file-upload.ts` | 각 ATS로의 반환 키(ats2 이외, 이번 스코프 밖) |
| `src/app/api/auth/[...nextauth]/route.ts:443` | **Cognito 사인인 경로에서 `JobApplicant.applicantId`에 `token.atsId`를 설정**(의미 변경 시 주의해야 할 위치) |
| `src/app/api/action-logs/route.ts:114-117` | session 또는 Cookie에서 로그 기록 |
| app1-ai-backend `services/ats/ats1/webhook.py` | ats1 반환(ats2 비관여) |

### 3.4 「뒤섞여」 있는 위치 목록

| # | 위치 | 내용 |
| --- | --- | --- |
| 1 | `docs/ats/integration-guide.md:23` | `client_entry_id`를 「**ATS 쪽 지원자 ID**」로 정의하고 있음(실제로는 응모 단위 ID). 혼동의 출발점 |
| 2 | `docs/ats/ats2/requirements/20260530_ats2-retake-by-client-entry-id.md` | 「client_entry_id(= ats_id)」라는 동일시를 명문화(당시에는 값으로서는 맞았지만 개념명으로는 부정확) |
| 3 | `ats_id` 컬럼 | service2에서는 사람에 가까운 ID, ats2/ats3/ats6/ats1에서는 응모 단위 ID로 의미가 혼재 |
| 4 | JWT `token.atsId` / `session.user.ats_id` | 「ATS의 ID」라는 이름으로 응모 단위 키를 운반 |
| 5 | Cookie `ats_id_{company}_{job}` | 위와 같음(action-log용) |
| 6 | `JobApplicant.applicantId` | 「applicant(지원자) ID」라는 사람을 뜻하는 이름에 응모 단위 키가 들어 있음 |
| 7 | `ats2/webhook.ts:116` | `client_entry_id: session.atsId` — 「ats_id = client_entry_id」라는 값의 일치에 암묵적으로 의존 |
| 8 | `[...nextauth]/route.ts:443` | Cognito 경로의 JobApplicant 생성에서 `applicantId: token.atsId` — 마찬가지로 값의 일치에 암묵적으로 의존 |

---

## 4. 대응 방침의 선택지와 결정

### 안 A: `ats_id`는 현행 유지하고 `entry_id`용 새 컬럼을 추가(불채택)

- 변경 범위는 최소지만 「ats_id ≠ 지원자 ID」라는 오해가 영구화되고, 혼동이 3개 컬럼으로 퍼진다

### 안 B: `ats_id`를 「ATS 쪽 지원자(사람) ID」로 재정의하고, 응모 단위 키는 전용 컬럼으로(**채택**)

- `interview_sessions`에 `client_entry_id` 컬럼을 신설해 응모 단위 키를 그쪽으로 옮긴다
- `ats_id`에는 ats2의 `entry_id`(지원자 ID)를 저장
- 기존 ats2 레코드는 백필(`client_entry_id ← ats_id`, `ats_id ← NULL`. 과거분의 entry_id는 소급 취득이 불가능하므로 NULL이 올바름)
- webhook은 새 컬럼 참조로 전환(`session.clientEntryId ?? session.atsId` fallback을 붙여 이행을 안전화)
- ats1/ats3/ats6/service2는 당분간 현행 유지(ats_id에 기존 값). 향후 각 ATS가 사람 ID를 제공하면 같은 정리에 태울 수 있다

---

## 5. 결정 사항(2026-06-12 확인 완료)

| # | 확인 사항 | 결정 |
| --- | --- | --- |
| 1 | ats2 쪽 송신 사양 | **엔트리 URL의 POST 바디로 `entry_id`를 보낸다**. 미송신 케이스를 허용하기 위해 nullable 설계로 한다 |
| 2 | webhook 반환에 entry_id 추가 | **포함하지 않는다**(현행대로 `client_entry_id`만) |
| 3 | 백필 방침 | **승인**(`client_entry_id ← ats_id`, `ats_id` NULL화) |
| 4 | 데이터 기반에 대한 영향 | **문제없음**. `prisma/postgresql/schema.prisma`가 정본 |
| 5 | 공유 DB의 DDL 관리 | **모든 정본은 `prisma/postgresql/schema.prisma`**. migration은 Prisma 쪽에서 관리하고 backend의 SQLAlchemy 모델은 추종 |

---

## 6. 채택 방침(안 B)의 개요 설계

### 6.1 가드레일(바꿔서는 안 되는 것)

- **계정 분리·재응시·면접 횟수 제한의 단위는 client_entry_id 그대로**
  - User email 생성(`${client_entry_id}@ats2.loginless.com`)과 `JobApplicant.applicantId`는 변경하지 않는다
  - 이것을 entry_id(사람 ID)로 바꾸면 「동일 인물이 다른 이벤트로 재응시」 요건(20260530)이 깨진다
  - `[...nextauth]/route.ts:443`의 `applicantId: token.atsId`는 `token.clientEntryId ?? token.atsId`로 변경해, 의미 변경 후에도 응모 단위 키가 들어가도록 방어한다
- **webhook의 반환 키는 client_entry_id 그대로**(결정 사항 #2)

### 6.2 DB 변경

| 테이블 | 변경 | 비고 |
| --- | --- | --- |
| `temporary_ats_sessions` | `ats_id` VARCHAR(255) NULL 추가 | 엔트리 POST → 세션 생성 사이의 운반용. `compound_id`(=client_entry_id)는 그대로 |
| `interview_sessions` | `client_entry_id` VARCHAR(255) NULL 추가 | `ats_id`의 의미는 entry_id로 |

- `interview_reports`는 변경하지 않는다(`ats_id`가 미사용 컬럼이므로. §3.1)
- Prisma: `prisma/postgresql/schema.prisma`(정본)와 `prisma/schema.prisma`(MySQL legacy) 양쪽
- app1-ai-backend: `app/models/interview_session.py`의 SQLAlchemy 모델에 컬럼 추가(DDL은 Prisma 쪽이 실시)

### 6.3 값의 흐름(변경 후)

```
[ats2] POST body: client_entry_id(필수·기존대로) + entry_id(임의·신규)
  ↓ (ats)/ats2/route.ts
  ├─ TemporaryAtsSession: compoundId = client_entry_id / atsId = entry_id
  ↓ api/ats/ats2/loginless/session/route.ts
  ├─ User / JobApplicant: 기존대로 client_entry_id 기반(변경 없음)
  └─ SessionToken: atsId = entry_id / clientEntryId = client_entry_id
  ↓ JWT / session.user에 양쪽을 싣는다
  ↓ dialogue request: atsId(=entry_id) + clientEntryId를 backend로 송신
  ↓ backend save_session: ats_id = entry_id / client_entry_id = client_entry_id
  ↓ webhook: payload.client_entry_id = session.clientEntryId ?? session.atsId
```

- entry_id가 전송되지 않는 케이스(구 설정의 기업·이행 기간)는 `ats_id = NULL`로 수용한다(nullable 전제)
- ats2 이외의 ATS는 기존대로 `atsId = 각 ATS의 수령값`. `clientEntryId`는 토큰 레벨에서는 전체 ATS 공통으로 `compoundId`를 싣는다(응모 단위 키의 통일적인 운반. :443의 방어에도 필요)

### 6.4 백필

```sql
-- (1) 구 데이터: client_entry_id 미설정 행을 옮겨 담기
UPDATE interview_sessions
SET client_entry_id = ats_id, ats_id = NULL
WHERE ats_integration = 'ats2' AND client_entry_id IS NULL AND ats_id IS NOT NULL;

-- (2) 이행 기간 데이터: 두 컬럼에 같은 값이 들어간 행(전환 전 배포 기간에 생성)의 ats_id를 NULL화
UPDATE interview_sessions
SET ats_id = NULL
WHERE ats_integration = 'ats2' AND ats_id = client_entry_id;
```

- webhook 쪽의 fallback(`clientEntryId ?? atsId`)에 의해 백필 전후 어느 상태에서도 반환 키는 올바르게 유지된다
- 송신 완료한 webhook은 `atsSyncStatus = 'success'`의 멱등 가드에 의해 재전송되지 않는다

### 6.5 릴리스 순서·변경 대상 파일

자세한 내용은 구현 계획(`docs/work/plan/2026/20260612-ats2-entry-id-implementation-plan.md`)을 참조.

---

## 7. 영향 범위·리스크

| 항목 | 내용 | 완화책 |
| --- | --- | --- |
| webhook 반환 키 오송신 | ats_id의 의미 변경으로 entry_id를 client_entry_id로 보내는 사고 | 참조를 새 컬럼으로 전환 + fallback + 회귀 테스트(받는 쪽→보내는 쪽 릴리스 순서를 엄수) |
| JobApplicant.applicantId 오염 | Cognito 경로(nextauth:443)에서 entry_id가 응모 단위 키로 쓰이는 사고 | `token.clientEntryId ?? token.atsId`로의 변경을 전환 전에 릴리스 |
| 기존 데이터의 의미 혼재 | 전환일 이후만 ats_id = entry_id | 백필로 과거분 ats_id를 NULL화해 의미를 일원화 |
| action-log | session.user.ats_id의 내용이 entry_id로 바뀌어 로그 값의 의미가 날짜에 따라 달라짐 | action-logs는 `client_entry_id` 우선 참조로 변경해 기존 로그의 의미(응모 단위)를 유지 |
| 다른 ATS와의 부정합 | ats2만 ats_id = 사람 ID, 다른 ATS는 기존 값 | 「ats_id = 해당 ATS의 지원자 ID(제공되는 경우), 없으면 기존 값」으로 정의를 명문화. 향후 단계적 이행을 허용 |
