# service1 취업 활동 계정 화면 졸업 연도 추가 구현 작업 기록

작성일: 2026-01-19
최종 갱신: 2026-01-19
상태: 구현 완료(Phase 1-3 완료, Phase 4는 테스트 대기)

## 개요

service1 취업 활동의 mypage/account 화면에 「졸업 연도」 필드를 추가합니다.
- 선택식(드롭다운)으로 구현
- 데이터는 user 테이블에 저장
- 선택지는 2026년도부터 4개 연도(2026, 2027, 2028, 2029년도)

## TODO 관리

### Phase 1: 데이터베이스 스키마 갱신

- [x] `prisma/schema.prisma` (MySQL)에 `graduationYear` 필드 추가(참고용, 마이그레이션은 실행하지 않음)
- [x] `prisma/postgresql/schema.prisma` (PostgreSQL)에 `graduationYear` 필드 추가
- [x] PostgreSQL 환경에서 마이그레이션 생성·실행(마이그레이션 파일: `20260119053341_add_graduation_year_to_user`)
- [x] 스키마 정합성 확인

### Phase 2: API·백엔드 갱신

- [x] NextAuth 세션 타입 정의에 `graduation_year` 추가
- [x] NextAuth의 session 콜백에서 `graduationYear`를 세션에 포함
- [x] `/api/users/[userId]/route.ts`를 갱신해 `graduationYear`를 받을 수 있게 함
- [ ] API 유효성 검사 추가(필요에 따라)

### Phase 3: 프런트엔드 구현

- [x] `NameForm` 컴포넌트에 졸업 연도 선택 필드 추가
  - Select 컴포넌트 사용
  - 선택지: 2026년도, 2027년도, 2028년도, 2029년도
- [x] `useUpdateUsername` 훅을 갱신해 `graduationYear`를 전송할 수 있게 함
- [x] `account.tsx`에서 세션의 `graduation_year`를 가져와 초깃값으로 설정
- [ ] 유효성 검사 추가(필요에 따라)

### Phase 4: 테스트·확인

- [ ] 개발 환경에서 동작 확인
- [ ] 졸업 연도 선택·저장이 정상 동작하는지 확인
- [ ] 세션 정보에 졸업 연도가 포함되는지 확인
- [ ] PostgreSQL 환경에서 동작 확인

## 구현 상세

### 변경 파일 목록

#### 데이터베이스 관련
- `prisma/schema.prisma` - User 모델에 `graduationYear` 필드 추가(참고용, 마이그레이션은 실행하지 않음)
- `prisma/postgresql/schema.prisma` - User 모델에 `graduationYear` 필드 추가
- `prisma/postgresql/migrations/YYYYMMDDHHMMSS_add_graduation_year_to_user/migration.sql` - PostgreSQL용 마이그레이션

#### 백엔드 관련
- `src/app/api/auth/[...nextauth]/route.ts` - 세션 타입 정의와 session 콜백 갱신
- `src/app/api/users/[userId]/route.ts` - 사용자 갱신 API에 `graduationYear` 대응 추가

#### 프런트엔드 관련
- `src/components/features/service1/name-form/name-form.tsx` - 졸업 연도 선택 필드 추가
- `src/components/features/service1/name-form/hooks/use-update-user-name.hook.ts` - `graduationYear` 파라미터 추가
- `src/components/contents/service1/account/account.tsx` - 세션에서 `graduation_year` 조회

### 데이터베이스 스키마 변경 내용

**추가 필드**:
- `graduationYear`: Int? (nullable)
- 컬럼명: `graduation_year`
- 데이터 타입: Int (MySQL), Int (PostgreSQL)

**MySQL (prisma/schema.prisma)**:
```prisma
model User {
  // ... 기존 필드 ...
  university        String?                      @db.VarChar(255)
  graduationYear    Int?                         @map("graduation_year")
  // ... 나머지 필드 ...
}
```

**PostgreSQL (prisma/postgresql/schema.prisma)**:
```prisma
model User {
  // ... 기존 필드 ...
  university        String?            @db.VarChar(255)
  graduationYear    Int?               @map("graduation_year")
  // ... 나머지 필드 ...
}
```

### 프런트엔드 구현 상세

#### 졸업 연도 선택지 정의

```typescript
const graduationYearOptions: SelectOption[] = [
  { id: '2026', label: '2026년도', value: '2026' },
  { id: '2027', label: '2027년도', value: '2027' },
  { id: '2028', label: '2028년도', value: '2028' },
  { id: '2029', label: '2029년도', value: '2029' },
];

// 선택 시 string을 number로 변환
const handleGraduationYearChange = (option: SelectOption | null) => {
  setGraduationYear(option ? Number(option.value) : null);
};
```

#### NameForm 컴포넌트에 추가

기존 「학교명」 필드 뒤에 「졸업 연도」 필드를 추가합니다.
Select 컴포넌트를 사용해 구현합니다.

#### API 요청/응답

**요청** (`POST /api/users/[userId]`):
```json
{
  "usernameKana": "야마다타로",
  "usernameKanji": "야마다 타로",
  "nameOfUniversity": "○○대학",
  "graduationYear": 2026
}
```

**응답**:
```json
{
  "id": "...",
  "nameKanji": "야마다 타로",
  "nameKana": "야마다타로",
  "email": "...",
  "university": "○○대학",
  "graduationYear": 2026,
  ...
}
```

### NextAuth 세션 갱신

**타입 정의** (`src/app/api/auth/[...nextauth]/route.ts`):
```typescript
declare module 'next-auth' {
  interface Session {
    // ... 기존 필드 ...
    user?: {
      // ... 기존 필드 ...
      university?: string;
      graduation_year?: number;  // 추가
      // ... 나머지 필드 ...
    };
  }
}
```

**session 콜백**:
```typescript
async session({ session, token }) {
  const email = token.email as string;
  const dbUser = await prisma.user.findUnique({
    where: { email: email },
  });
  if (dbUser) {
    session.user = {
      ...session.user,
      // ... 기존 필드 ...
      university: dbUser.university ?? '',
      graduation_year: dbUser.graduationYear ?? undefined,  // 추가
      // ... 나머지 필드 ...
    };
  }
  // ...
}
```

## 테스트·확인 사항

### 개발 환경에서 확인

- [ ] 졸업 연도 선택이 정상 동작한다
- [ ] 졸업 연도 저장이 정상 동작한다
- [ ] 저장 후 세션 정보가 갱신된다
- [ ] 기존 사용자(graduationYear가 null)도 에러가 발생하지 않는다
- [ ] 유효성 검사가 정상 동작한다(필요에 따라)

### 테스트 명령

```bash
# 마이그레이션 생성(PostgreSQL만)
npx prisma migrate dev --name add_graduation_year_to_user --schema=prisma/postgresql/schema.prisma

# Prisma 클라이언트 재생성(PostgreSQL용)
npx prisma generate --schema=prisma/postgresql/schema.prisma

# 개발 서버 실행
npm run dev
```

## 트러블슈팅

(구현 중 문제가 발생하면 여기에 기록합니다)

## 참조 정보

- 기존 NameForm 구현: `src/components/features/service1/name-form/name-form.tsx`
- 기존 사용자 갱신 API: `src/app/api/users/[userId]/route.ts`
- company1 Component Select: `.claude/skills/frontend/component-guidelines.md`
- 데이터베이스 변경 가이드라인: `docs/work-guidelines.md`
