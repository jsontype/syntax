# ats2 entry_id 수신·ats_id 저장 구현 계획

- 작성일: 2026-06-12
- 방침: `docs/work/discussion/2026/20260612-ats2-entry-id-ats-id-policy.md`(B안 채택·결정 사항 답변 완료)
- 대상 저장소: app1-frontend / app1-ai-backend
- 진척(2026-06-13): **FE-PR1(#4325) 머지 완료**. 나머지는 드래프트 PR 작성 완료(구현·테스트 완료). 다음 액션: BE-PR1 리뷰·머지·배포 → FE-PR2 머지 → QA 회귀 → FE-PR3 머지 → 백필 실행

---

## PR 분할과 릴리스 순서

release-strategy 스킬의 원칙(리스크 수준별 분할·수신 측 선행)에 따라 다음 순서로 머지한다.

```
FE-PR1 (DB 스키마·낮음) → BE-PR1 (수신 측·낮음) → FE-PR2 (전달 경로 추가·낮음~중간) → FE-PR3 (의미 전환·중간) → 운영: 백필 → FE-PR4 (문서)
```

| PR | 저장소 | 리스크 | 머지 조건 | 내용 | 상태 |
| --- | --- | --- | --- | --- | --- |
| FE-PR1 = [#4325](https://github.com/company1/app1-frontend/pull/4325) | app1-frontend | 낮음 | 리뷰 통과 즉시 머지 | nullable 컬럼 추가(migration + 양쪽 schema) | **머지 완료(2026-06-13)** |
| BE-PR1 = [app1-ai-backend#1813](https://github.com/company1/app1-ai-backend/pull/1813) | app1-ai-backend | 낮음 | FE-PR1 마이그레이션 적용 후 | `clientEntryId` 수신·저장(미전송이면 None) | 드래프트 PR 작성 완료 |
| FE-PR2 = [#4326](https://github.com/company1/app1-frontend/pull/4326) | app1-frontend | 낮음~중간 | BE-PR1 배포 후 | entry_id 수신 + clientEntryId 전 경로 전달(**atsId 내용은 기존 그대로**, 동작 완전 호환) | 드래프트 PR 작성 완료(base: main으로 자동 전환 완료) |
| FE-PR3 = [#4327](https://github.com/company1/app1-frontend/pull/4327) | app1-frontend | 중간 | FE-PR2의 QA 회귀 테스트 후 | atsId = entry_id로 의미 전환(ats2만) | 드래프트 PR 작성 완료(base: FE-PR2) |
| 운영 작업 | AlloyDB | - | FE-PR3 운영 릴리스 후 | 백필 SQL 실행 | 미실시 |
| FE-PR4 = [#4328](https://github.com/company1/app1-frontend/pull/4328) | app1-frontend | 낮음 | 구현 PR과 함께 | 문서 수정(integration-guide 등) | 드래프트 PR 작성 완료 |

롤백: FE-PR3만 revert하면 기존 동작으로 돌아간다(ats_id = client_entry_id, webhook은 fallback으로 계속 동작). FE-PR1/PR2/BE-PR1은 추가만 하므로 남겨 둘 수 있다.

---

## 안전성 설계(무중단·다른 ATS 무영향의 근거)

### 다운타임 없이 이행할 수 있는 근거

| 단계 | 조작 | 무중단 근거 |
| --- | --- | --- |
| FE-PR1 | nullable 컬럼 ADD COLUMN | PostgreSQL에서는 DEFAULT 없는 nullable 추가는 메타데이터 변경뿐이다(테이블 재작성 없음·락은 순간적). `interview_sessions`가 면접 중에 쓰이고 있어도 영향이 없다 |
| FE-PR1 직후 | 구 앱 × 신 스키마 혼재 | Prisma / SQLAlchemy 모두 SELECT는 알고 있는 컬럼만 참조하므로, 모르는 컬럼이 늘어도 구 코드는 그대로 동작한다 |
| BE-PR1 | 수신 측 선행 배포 | `clientEntryId`가 미전송이면 `None`으로 기존 동작. 송신 측(FE-PR2)보다 반드시 먼저 배포해 "보냈는데 받지 못하는" 상태를 만들지 않는다 |
| FE-PR2 | 전달 경로 추가 | atsId 내용은 바꾸지 않으므로 외부에서 본 동작은 완전 호환. 롤링 배포 중에 구·신 인스턴스가 혼재해도 문제없다 |
| FE-PR3 | 의미 전환 | 전환 전에 발행된 JWT(atsId=응모 단위 키, clientEntryId 없음) 세션도 webhook의 `clientEntryId ?? atsId` fallback으로 올바른 값을 반환한다. FE-PR2 이전에 생성된 `TemporaryAtsSession`(entryId 없음)은 `atsId = null`이 되지만, `clientEntryId = compoundId`가 들어가므로 반환 키는 유지된다 |
| 백필 | 온라인 UPDATE | 행 락만으로 실행할 수 있다. 대상 행이 많으면 `id` 범위 등으로 배치를 나눠 실행한다 |

### 이행 중 상태 호환 매트릭스(ats2)

| 세션 발행 시점 | ats_id | client_entry_id | webhook 반환값 | 결과 |
| --- | --- | --- | --- | --- |
| FE-PR2 이전 | 응모 단위 키 | NULL | fallback으로 ats_id | ✅ 정상 |
| FE-PR2~FE-PR3 사이 | 응모 단위 키 | 응모 단위 키 | client_entry_id | ✅ 정상 |
| FE-PR3 이후(entry_id 있음) | entry_id | 응모 단위 키 | client_entry_id | ✅ 정상 |
| FE-PR3 이후(entry_id 없음) | NULL | 응모 단위 키 | client_entry_id | ✅ 정상 |
| 백필 후(과거분) | NULL | 응모 단위 키 | client_entry_id | ✅ 정상 |

→ 어느 단계·어느 조합에서도 webhook 반환 키가 깨지는 상태는 존재하지 않는다.

### 다른 ATS(ats1 / ats3 / ats6 / service2)에 영향이 없는 근거

| 변경점 | 다른 ATS에 미치는 영향 |
| --- | --- |
| 각 ATS의 엔트리 route / loginless session route | **일절 변경하지 않는다**(ats2만 변경). atsId에 들어가는 값은 기존대로 |
| nextauth jwt callback :350에 `token.clientEntryId = tempSession.compoundId` 추가 | 추가만 한다. 다른 ATS에서는 clientEntryId = compoundId = atsId로 같은 값이고, 참조하는 것은 ats2 webhook / action-logs뿐 |
| nextauth :443 `applicantId: (token.clientEntryId ?? token.atsId) ?? null` | 다른 ATS에서는 clientEntryId와 atsId가 같은 값이므로 **설정되는 값이 완전히 동일**(동작 불변) |
| action-logs의 참조 순서 변경 | 다른 ATS에서는 client_entry_id와 ats_id가 같은 값이므로 기록되는 값은 동일 |
| dialogue request에 clientEntryId 추가 | BE-PR1이 배포되어 있으면 받아서 저장할 뿐이다. ats1 webhook(backend)은 계속 ats_id를 참조하며 값은 기존대로 |
| ats3 / ats1 webhook(`session.atsId` 참조) | 각 ATS의 atsId는 바뀌지 않으므로 동작 불변 |
| FE-PR2 / FE-PR3의 QA | 전체 ATS 회귀 테스트를 QA 관점에 포함한다(아래) |

---

## FE-PR1: DB 스키마 변경(낮은 리스크)

- [x] `prisma/postgresql/schema.prisma`(정본)
  - [x] `TemporaryAtsSession`에 `atsId String? @map("ats_id") @db.VarChar(255)` 추가(내부 이름은 "ats_id = ATS 쪽 지원자 ID"로 통일. entry_id는 ats2의 수신 파라미터 이름)
  - [x] `InterviewSession`에 `clientEntryId String? @map("client_entry_id") @db.VarChar(255)` 추가
- [x] `prisma/schema.prisma`(MySQL legacy)에도 같은 변경
- [x] PostgreSQL migration 작성(prisma 스킬 / prisma-migrate 커맨드 절차에 따른다)
- [x] `npx prisma generate`로 client 재생성·type-check 통과 확인

※ `interview_reports.ats_id`는 쓰는 주체가 없는 미사용 컬럼이므로 대상 외(방침서 §3.1).

## BE-PR1: app1-ai-backend 수신 측 대응(낮은 리스크)

- [x] `app/models/interview_session.py`: `client_entry_id = Column(String(255), nullable=True)` 추가(모델 반영만, DDL은 Prisma 쪽)
- [x] `app/schemas/interview_session.py`: `client_entry_id: Optional[str] = None` 추가
- [x] `app/api/v1/interview_response.py`: 요청 모델에 `clientEntryId: Optional[str] = Field(None, ...)`를 추가하고 `save_session`에 전달(:217 부근)
- [x] `app/services/session_manager.py`: `save_session`에 `client_entry_id: Optional[str] = None` 파라미터 추가, 세션 생성 시 저장(:34, :71 부근. ats_id와 같이 "생성 시에만")
- [x] 테스트 추가 → **지시에 따라 이 PR에서 제외(2026-06-13)**

호환성: 필드 미전송(FE-PR2 릴리스 전)이면 None으로 기존 동작.

## FE-PR2: clientEntryId 전 경로 전달(낮음~중간 리스크·동작 호환)

이 시점에서는 **atsId 내용은 바꾸지 않는다**(ats2에서는 기존대로 compoundId). clientEntryId를 병행해 두기만 하므로 외부에서 본 동작은 완전 호환.

- [x] `src/app/(ats)/ats2/route.ts`
  - [x] POST 바디에서 `entry_id` 취득(**선택**. 없어도 에러로 처리하지 않는다)
  - [x] `saveTempAtsSession`에 넘겨 `TemporaryAtsSession.atsId`에 저장(:7-29, :46-51)
- [x] `src/libs/session-token.ts`: `SessionTokenPayload`에 `clientEntryId?: string | null` 추가(:13-31)
- [x] `src/app/api/ats/ats2/loginless/session/route.ts`: `createSessionToken`에 `clientEntryId: tempSession.compoundId`를 추가(:184-198. atsId는 현행 유지)
- [x] `src/app/api/auth/[...nextauth]/route.ts`
  - [x] authorize: 반환값에 `client_entry_id: payload.clientEntryId ?? undefined` 추가(:258 부근)
  - [x] jwt callback(temp session 소비 시): `token.clientEntryId = tempSession.compoundId` 추가(:350 부근, 전체 ATS 공통이며 해가 없다)
  - [x] jwt callback(loginless): `clientEntryId: user.client_entry_id ?? token.clientEntryId` 추가(:387 부근)
  - [x] **JobApplicant 생성: `applicantId: (token.clientEntryId ?? token.atsId) ?? null`로 변경(:443)** ★FE-PR3 전에 필수(가드레일)
  - [x] session callback: `client_entry_id: token.clientEntryId` 추가(:511 부근)
  - [x] next-auth 타입 확장(같은 파일 :47, :72, :87 부근)에 `clientEntryId` / `client_entry_id` 추가
- [x] dialogue request(v1/v2 양쪽): 전송 payload에 `clientEntryId: session?.user?.client_entry_id` 추가
  - [x] `src/components/features/engine1-viewer/hooks/use-get-dialogue-request.hook.ts`(:121 부근)
  - [x] `src/components/features/v2/engine1-viewer/hooks/use-get-dialogue-request.hook.ts`(:121 부근)
  - [x] 전송 payload 타입 정의(OpenAPI 생성 타입이면 backend 쪽 스키마 반영 후 `npm run generate-api`)
- [x] `src/services/ats/ats2/webhook.ts`
  - [x] select에 `clientEntryId` 추가(:37 부근)
  - [x] 가드·payload를 `session.clientEntryId ?? session.atsId`로 변경(:71, :116)
- [x] `src/app/api/action-logs/route.ts`: `session?.user?.client_entry_id ?? session?.user?.ats_id ?? Cookie` 우선순위로 변경(:114-117. 로그의 의미 = 응모 단위를 유지)
- [x] 테스트 갱신 → **추가 테스트는 지시에 따라 이 PR에서 제외(2026-06-13)**. 기존 테스트의 기대값 수정(ats2 route 테스트의 `atsId: null`)만 남겨 둠
- [ ] QA 관점(머지 후·FE-PR3 전에 확인)
  - [ ] ats2: 엔트리 → 면접 → 리포트 제출 → webhook이 기존대로 동작(atsId는 기존 값 그대로)
  - [ ] ats1 / ats3 / ats6 / service2 회귀(엔트리 → 면접 → ATS 연동 반환값 불변)

## FE-PR3: atsId = entry_id로 의미 전환(중간 리스크·QA 후 머지)

- [x] `src/app/api/ats/ats2/loginless/session/route.ts`: `atsId: tempSession.atsId ?? null`로 전환(:192)
- [x] `src/app/api/auth/[...nextauth]/route.ts` jwt callback(temp session 소비 시): atsIntegration이 ats2면 `token.atsId = tempSession.atsId ?? undefined`로 전환(:350. 다른 ATS는 기존대로 compoundId)
- [x] `src/types/ats-integration.ts` 등 관련 타입·상수의 정합성 확인
- [x] 테스트 갱신(entry_id 있음 → ats_id에 entry_id / entry_id 없음 → ats_id는 null, 어느 쪽이든 webhook은 client_entry_id를 반환할 것)
- [ ] QA 관점
  - [ ] ats2 엔트리(entry_id 있음/없음) → 면접 → 리포트 제출 → webhook payload의 `client_entry_id`가 기존대로일 것
  - [ ] 재응시(다른 client_entry_id)가 기존대로 별도 계정·별도 리포트가 될 것
  - [ ] ats1 / ats3 / ats6 / service2 회귀(atsId 변화 없음)
  - [ ] interview_sessions에 ats_id = entry_id / client_entry_id = client_entry_id가 기록될 것

## 운영 작업: 백필(FE-PR3 운영 릴리스 후)

- [ ] 사전 확인: `SELECT count(*) FROM interview_sessions WHERE ats_integration = 'ats2' AND client_entry_id IS NULL;`
- [ ] 실행(방침서 §6.4의 2개 문):

```sql
UPDATE interview_sessions
SET client_entry_id = ats_id, ats_id = NULL
WHERE ats_integration = 'ats2' AND client_entry_id IS NULL AND ats_id IS NOT NULL;

UPDATE interview_sessions
SET ats_id = NULL
WHERE ats_integration = 'ats2' AND ats_id = client_entry_id;
```

- [ ] 사후 확인: ats2 행에서 `ats_id = client_entry_id`인 행이 0건일 것

## FE-PR4: 문서 수정(낮은 리스크)

- [x] `docs/ats/integration-guide.md`: `client_entry_id` 정의를 "응모 단위 ID"로 정정, ats2의 `entry_id`(지원자 ID·선택) 추가 기재
- [x] `docs/ats/ats2/integration-check-guide.md` / `docs/ats/ats2/ats2-test.html`: entry_id 전송 테스트 케이스 추가
- [x] `docs/ats/ats2/requirements/20260530_ats2-retake-by-client-entry-id.md`: "client_entry_id(= ats_id)" 표현에 주석 추가(ats_id의 의미 변경)

---

## 보충

- `loginless-entry.tsx`는 변경 불필요(ats2는 temp session을 거쳐 값을 운반하며, URL 쿼리에 client_entry_id / entry_id를 싣지 않는다)
- `interview_reports.ats_id` / 같은 테이블에 `client_entry_id` 추가는 불필요(미사용 컬럼. 추후 삭제 검토)
- ats3 / ats6의 clientEntryId 이중 저장(토큰 수준은 FE-PR2에서 대응 완료. DB 저장은 backend가 clientEntryId를 받으면 자연히 들어간다)은 해가 없으므로 그대로 허용한다
