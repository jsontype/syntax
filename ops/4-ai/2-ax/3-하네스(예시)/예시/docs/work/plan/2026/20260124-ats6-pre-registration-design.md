# ATS6 사전 등록 방식 구현 설계

## 배경

### 현황(공개 모집 방식)
- ATS에서 `client_entry_id`로 POST 요청 → `/ats6` 엔드포인트
- `TemporaryAtsSession`에 저장 → Cookie 설정
- 첫 접속 시 사용자 자동 생성
- **누구나**(ATS에서 유입된 사람이면) 면접 가능

### ATS6 요건(사전 등록 방식)
- ATS6 측에서 **지원자를 사전에 등록**
- **등록된 지원자만** 면접에 접근 가능
- 공개 모집 방식과 다른 접근 제어가 필요

---

## 설계 방침

### TemporaryAtsSession 확장 접근법

**신규 테이블(`PreRegisteredCandidate`)을 만들지 않고 기존 `TemporaryAtsSession`을 확장해 사전 등록 방식에 대응한다.**

#### 장점
- 테이블 수를 늘리지 않음(스키마가 단순)
- 기존 세션 관리 로직 재사용 가능
- 공개 모집 방식과 사전 등록 방식이 같은 테이블을 사용하므로 정합성을 맞추기 쉬움

#### 추가 필드
| 필드 | 설명 | 타입 |
|-----------|------|-----|
| `registration_code` | URL용 고유 코드 | VARCHAR(100), UNIQUE, NULL 허용 |
| `email` | 후보자 이메일 주소 | VARCHAR(255), NULL 허용 |
| `name` | 후보자 이름 | VARCHAR(255), NULL 허용 |
| `language` | 언어 설정 | VARCHAR(10), 기본값 'ja' |
| `registration_type` | 등록 타입 | VARCHAR(20), 기본값 'open' |

#### registration_type 값
- `"open"`: 공개 모집 방식(기존 동작)
- `"pre_registered"`: 사전 등록 방식(신규)

---

## 설계 상세

### app0 API 사양서의 후보자 등록 API(POST job_candidates)를 참고한다

**요청 파라미터:**
| 파라미터 | 설명 | 필수 |
|-----------|------|------|
| `client_entry_id` | ATS 측 지원자 ID | ○ |
| `client_job_id` | 모집 ID(job_code) | ○ |
| `email` | 후보자 이메일 주소 | ○ |
| `name` | 후보자 이름 | ○ |
| `language` | 언어 지정 | - |
| `skip_email_login` | 이메일 입력 건너뛰기 | - |

**중요한 제약:**
- 후보자 데이터는 「기업 계정 x ATS 종류 x client_entry_id x registration_type」으로 유일
- 이미 등록된 경우 기존 데이터를 반환(멱등성)
- 유효 기간: 1년(또는 채용 공고 기간에 따름)

---

## 구현안

### 1. 데이터베이스 스키마(두 리포지토리 공통)

#### Prisma 스키마(app1-frontend)

```prisma
model TemporaryAtsSession {
  id             String    @id @db.VarChar(255)
  compoundId     String    @map("compound_id") @db.VarChar(255)
  atsIntegration String    @map("ats_integration") @db.VarChar(50)
  companyCode    String    @map("company_code") @db.VarChar(50)
  jobCode        String    @map("job_code") @db.VarChar(50)
  createdAt      DateTime  @default(now()) @map("created_at")
  expiresAt      DateTime  @map("expires_at")
  status         String    @default("issued") @map("status") @db.VarChar(20)
  consumedAt     DateTime? @map("consumed_at")

  // 사전 등록용 필드
  registrationCode String?  @unique @map("registration_code") @db.VarChar(100)
  email            String?  @db.VarChar(255)
  name             String?  @db.VarChar(255)
  language         String?  @default("ja") @db.VarChar(10)
  registrationType String   @default("open") @map("registration_type") @db.VarChar(20)
  // registrationType: "open" = 공개 모집 방식, "pre_registered" = 사전 등록 방식

  @@index([expiresAt])
  @@index([companyCode, jobCode])
  @@index([registrationCode])
  @@unique([companyCode, atsIntegration, compoundId, registrationType], name: "idx_company_ats_entry_type")
  @@map("temporary_ats_sessions")
}
```

### 2. 백엔드 API(app1/services/external-api)

#### 변경 파일: `app/api/v1/oauth/job_candidates.py`

기존 POST 엔드포인트 유지(내부 로직만 변경)

```python
@router.post("/job_candidates", response_model=JobCandidateCreateResponse)
async def create_job_candidate(
    request: JobCandidateCreateRequest,
    token: TokenPayload = Depends(get_current_token),
    db: Session = Depends(get_db),
):
    """
    후보자 사전 등록

    1. client_job_id(job_code)로 채용 공고를 검색
    2. TemporaryAtsSession 테이블에 registration_type='pre_registered'로 등록
    3. registration_code를 생성
    4. interview_url을 반환
    """
```

#### 변경 파일: `app/models/temporary_ats_session.py`

신규 생성(SQLAlchemy 모델)

```python
class TemporaryAtsSession(Base):
    __tablename__ = "temporary_ats_sessions"

    id = Column(String(255), primary_key=True)
    compound_id = Column(String(255), nullable=False)
    ats_integration = Column(String(50), nullable=False)
    company_code = Column(String(50), nullable=False)
    job_code = Column(String(50), nullable=False)
    created_at = Column(DateTime, default=lambda: datetime.now(timezone.utc))
    expires_at = Column(DateTime, nullable=False)
    status = Column(String(20), default="issued")
    consumed_at = Column(DateTime, nullable=True)

    # 사전 등록용 필드
    registration_code = Column(String(100), unique=True, nullable=True)
    email = Column(String(255), nullable=True)
    name = Column(String(255), nullable=True)
    language = Column(String(10), default="ja", nullable=True)
    registration_type = Column(String(20), default="open", nullable=False)
```

### 3. 프런트엔드(app1-frontend)

#### 변경 파일: `src/app/(ats)/ats6/route.ts`

GET 핸들러에서 `TemporaryAtsSession`을 검색

```typescript
export async function GET(request: NextRequest) {
  const { searchParams } = new URL(request.url);
  const registrationCode = searchParams.get('code');

  // TemporaryAtsSession에서 사전 등록 세션을 검색
  const session = await prisma.temporaryAtsSession.findUnique({
    where: { registrationCode },
  });

  if (!session || session.registrationType !== 'pre_registered') {
    return NextResponse.redirect(new URL('/not-found', baseUrl));
  }

  // 유효 기간 확인
  if (new Date() > session.expiresAt) {
    return NextResponse.redirect(new URL('/not-found', baseUrl));
  }

  // 상태 갱신(삭제는 하지 않음)
  await prisma.temporaryAtsSession.update({
    where: { id: session.id },
    data: { status: 'accessed', consumedAt: new Date() },
  });

  // Cookie를 설정하고 리다이렉트
}
```

---

## 흐름 비교

### 공개 모집 방식(기존·변경 없음)
```
ATS6 → POST /ats6?company_code=x&job_code=y
     body: client_entry_id=xxx
           ↓
     TemporaryAtsSession 생성(registration_type='open')
     + Cookie 설정
           ↓
     /loginless → 사용자 자동 생성
           ↓
     면접 실시
           ↓
     로그인 후 세션 삭제
```

### 사전 등록 방식(신규)
```
[Step 1: 사전 등록]
ATS6 → POST https://developers.entry-interview.app0.example/api/v1/oauth/job_candidates
     body: { client_entry_id, client_job_id, email, name }
           ↓
     TemporaryAtsSession 생성(registration_type='pre_registered')
     registration_code 생성
           ↓
     interview_url 반환: https://app.entry-interview.app0.example/ats6?code=abc123

[Step 2: 후보자 접속]
후보자 → GET /ats6?code=abc123
           ↓
     TemporaryAtsSession 검색(registration_code로)
     유효 기간 확인
     채용 공고의 이용 기간 확인
           ↓
     상태 갱신(status='accessed')
     Cookie 설정
           ↓
     면접 설정 화면으로 리다이렉트
           ↓
     로그인 후에도 세션은 삭제하지 않음(status로 관리)
```

---

## 흐름 비교표

| 항목 | 공개 모집 방식(기존) | 사전 등록 방식(신규) |
|------|-----------------|---------------------|
| 등록 타입 | `registration_type = "open"` | `registration_type = "pre_registered"` |
| 시작 | POST /ats6 | POST /job_candidates API |
| 접속 | POST /ats6 → 리다이렉트 | GET /ats6?code=xxx |
| 유효 기간 | 1개월 후 | 1년 후(또는 채용 공고 종료일) |
| 삭제 | 로그인 후 삭제 | 삭제하지 않음(status로 관리) |

---

## 기존 기능에 대한 영향

### 영향 없음
- 기존 `/ats1`, `/ats2`의 POST 엔드포인트
- `/loginless` 흐름
- 인증·인가 미들웨어

### 변경 있음(하위 호환성 유지)
- `TemporaryAtsSession` 테이블: 신규 필드 추가(NULL 허용이므로 기존 데이터에 영향 없음)
- `/ats6` 엔드포인트: GET 핸들러 추가(기존 POST에 영향 없음)

---

## 멱등성 구현

동일 후보자(company_code + ats_integration + compound_id + registration_type)가 이미 존재하면 기존 데이터를 반환한다.

```python
existing = db.query(TemporaryAtsSession).filter(
    TemporaryAtsSession.company_code == company_code,
    TemporaryAtsSession.ats_integration == "ats6",
    TemporaryAtsSession.compound_id == request.client_entry_id,
    TemporaryAtsSession.registration_type == "pre_registered"
).first()

if existing:
    return existing  # 기존 데이터를 반환
```

---

## 구현 파일 목록

### app1(백엔드 API)

| 파일 | 변경 내용 |
|---------|---------|
| `services/external-api/app/models/temporary_ats_session.py` | 신규 생성(SQLAlchemy 모델) |
| `services/external-api/app/models/pre_registered_candidate.py` | **삭제** |
| `services/external-api/app/models/__init__.py` | import 변경 |
| `services/external-api/app/services/job_candidates/main.py` | TemporaryAtsSession을 사용하도록 변경 |

### app1-frontend(프런트엔드)

| 파일 | 변경 내용 |
|---------|---------|
| `prisma/schema.prisma` | TemporaryAtsSession에 필드 5개 추가, PreRegisteredCandidate 삭제 |
| `src/app/(ats)/ats6/route.ts` | GET 핸들러를 TemporaryAtsSession으로 검색 |

---

## 검증 방법

### 1. API 동작 확인
```bash
# 토큰 발급
curl -X GET "https://developers.entry-interview.app0.example/api/v1/oauth/authorizations?client_id=xxx&client_secret=xxx"

# 후보자 등록
curl -X POST "https://developers.entry-interview.app0.example/api/v1/oauth/job_candidates" \
  -H "Authorization: Bearer token=xxx" \
  -H "Content-Type: application/json" \
  -d '{
    "client_entry_id": "ats6-001",
    "client_job_id": "company12-xxx",
    "email": "test@example.com",
    "name": "테스트 타로"
  }'
```

### 2. 면접 흐름 확인
- 생성된 interview_url(`/ats6?code=xxx`)에 접속
- 면접 설정 → 면접 실시 → 완료

### 3. 기존 기능의 회귀 테스트
- 공개 모집 방식(POST /ats6)이 정상 동작할 것
- registration_type='open'인 세션이 정상 생성될 것

---

## 구현 상황(2026-01-24)

### 완료 항목

| 작업 | 파일 | 상태 |
|--------|----------|----------|
| TemporaryAtsSession 확장(Prisma) | `app1-frontend/prisma/schema.prisma` | ✅ 완료 |
| PreRegisteredCandidate 삭제(Prisma) | `app1-frontend/prisma/schema.prisma` | ✅ 완료 |
| /ats6 GET 핸들러 수정 | `app1-frontend/src/app/(ats)/ats6/route.ts` | ✅ 완료 |
| TemporaryAtsSession 모델 생성(SQLAlchemy) | `app1/services/external-api/app/models/temporary_ats_session.py` | ✅ 완료 |
| PreRegisteredCandidate 모델 삭제 | `app1/services/external-api/app/models/pre_registered_candidate.py` | ✅ 완료 |
| 모델 export 변경 | `app1/services/external-api/app/models/__init__.py` | ✅ 완료 |
| 후보자 등록 서비스 로직 변경 | `app1/services/external-api/app/services/job_candidates/main.py` | ✅ 완료 |

### 남은 작업

| 작업 | 비고 |
|--------|------|
| Prisma 마이그레이션 실행 | `npx prisma migrate dev --name extend_temporary_ats_sessions_for_pre_registration` |
| Alembic 마이그레이션 생성 | SQLAlchemy 마이그레이션 |
| 단위 테스트 작성 | 서비스 계층·API 계층 테스트 |
| E2E 테스트 작성 | 사전 등록→면접 흐름 확인 |

### PR 목록

| PR | 리포지토리 | 브랜치 | 변경 내용 |
|----|-----------|----------|----------|
| #2710 | app1-frontend | `docs/ats6-pre-registration-design` | 설계 문서(본 파일) 수정 |
| #2711 | app1-frontend | `feature/ats6-pre-registration` | 스키마·GET 핸들러 수정 |
| #525 | app1 | `feature/add-pre-registered-candidate-api` | 모델·API 수정 |

---

## 주의점

- **테이블 이름의 모순**: `TemporaryAtsSession`이라는 이름이지만 사전 등록 방식에서는 「일시적」이 아니게 된다. 나중에 테이블 이름 변경을 검토할 수도 있지만, 이번에는 기존 테이블을 확장한다.
- **삭제 처리 변경**: 사전 등록 방식이면 로그인 후에도 삭제하지 않고 `status`를 갱신하는 형태로 변경해야 한다.
- **하위 호환성**: 신규 필드는 모두 NULL 허용이거나 기본값이 있으므로 기존 데이터에는 영향이 없다.
