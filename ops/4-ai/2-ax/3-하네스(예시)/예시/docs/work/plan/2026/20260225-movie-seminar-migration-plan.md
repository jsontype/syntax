# 동영상 세미나 이전 계획: app0-movie-hub → app1-frontend

**작성일:** 2026-02-25
**브랜치:** `feature/movie-seminar`
**상태:** 구현 전

---

## Context

app0-movie-hub의 동영상 세미나 기능을 app1-frontend로 이전한다.

- app1-frontend는 지원자(candidate)용이므로 **후보자용 페이지만** 이전
- 회사 관리 화면(company/), 리포트(report/)는 대상 외
- FastAPI 백엔드는 쓰지 않고 **Prisma + Next.js App Router API Routes**로 교체
- DB는 같은 AlloyDB 인스턴스에 기존 테이블이 있음

## 방침

- 「cp 후 최소한의 수정」 접근법
- 기존 코드에 영향 제로를 목표로 함
- Next.js 15 → 14의 차이(params가 Promise가 아님)에 주의

---

## Phase 1: Prisma 스키마 확장

- [ ] 스키마에 모델 추가
- [ ] `npx prisma generate` 성공 확인
- [ ] 빈 마이그레이션 생성 & applied 표시

**대상 파일:** `prisma/postgresql/schema.prisma`

기존 테이블(seminar_infos, movie_infos, movie_logs)에 대응하는 모델 3개를 추가:

```prisma
model SeminarInfo {
  companyId                   Int       @map("company_id")
  seminarId                   Int       @id @map("seminar_id")
  seminarAccessUid            String    @unique @map("seminar_access_uid") @db.Text
  seminarTitle                String    @map("seminar_title") @db.Text
  companyName                 String    @map("company_name") @db.Text
  isOpen                      Boolean   @map("is_open")
  seminarOverview             String?   @map("seminar_overview") @db.Text
  seminarUrlIm                String?   @map("seminar_url_im") @db.Text
  seminarPublishStartDatetime DateTime? @map("seminar_publish_start_datetime") @db.Timestamp(0)
  seminarPublishEndDatetime   DateTime? @map("seminar_publish_end_datetime") @db.Timestamp(0)
  createdAt                   DateTime  @default(now()) @map("created_at") @db.Timestamp(0)
  updatedAt                   DateTime  @default(now()) @map("updated_at") @db.Timestamp(0)
  deletedAt                   DateTime? @map("deleted_at") @db.Timestamp(0)
  movieInfos                  MovieInfo[]

  @@map("seminar_infos")
}

model MovieInfo {
  seminarId         Int       @map("seminar_id")
  movieId           Int       @map("movie_id")
  movieTitle        String    @map("movie_title") @db.Text
  movieDescription  String?   @map("movie_description") @db.Text
  movieSortPosition Int       @map("movie_sort_position") @db.SmallInt
  movieFilename     String    @map("movie_filename") @db.Text
  thumbnailFilename String?   @map("thumbnail_filename") @db.Text
  movieDuration     Float     @map("movie_duration")
  movieSize         Float     @map("movie_size")
  createdAt         DateTime  @default(now()) @map("created_at") @db.Timestamp(0)
  updatedAt         DateTime  @default(now()) @map("updated_at") @db.Timestamp(0)
  deletedAt         DateTime? @map("deleted_at") @db.Timestamp(0)
  seminarInfo       SeminarInfo @relation(fields: [seminarId], references: [seminarId])

  @@id([seminarId, movieId])
  @@map("movie_infos")
}

model MovieLog {
  id          Int      @id @default(autoincrement())
  watchUserId String   @map("watch_user_id") @db.Text
  seminarId   Int      @map("seminar_id")
  movieId     Int      @map("movie_id")
  progress    Json     @db.JsonB
  createdAt   DateTime @default(now()) @map("created_at") @db.Timestamp(0)

  @@index([seminarId])
  @@index([movieId])
  @@index([seminarId, movieId])
  @@map("movie_logs")
}
```

> 테이블이 이미 있으므로 `prisma migrate dev --create-only`로 빈 마이그레이션 생성 → `prisma migrate resolve --applied`로 표시

---

## Phase 2: 타입 정의 & 유틸리티

- [ ] 타입 정의 파일 작성
- [ ] GCS 서명 URL 생성 유틸리티 작성
- [ ] 세미나 상세 조회 로직 작성
- [ ] 기기 판별·링크 상수 작성
- [ ] `npm run type-check` 성공

### 신규 생성 파일

| # | 파일 | 내용 | 복사 원본 |
|---|---------|------|---------|
| 1 | `src/types/movie-seminar.ts` | DTO 인터페이스 | `movie-hub/.../types/openapi.ts`를 보고 직접 작성 |
| 2 | `src/libs/movie-seminar/gcs.ts` | GCS 서명 URL 생성 | 신규(Python 로직 이식) |
| 3 | `src/libs/movie-seminar/get-seminar-detail.ts` | 세미나 상세 조회(server-only) | 신규(Python services.py 이식) |
| 4 | `src/libs/movie-seminar/device.ts` | `isTouchDevice` | `movie-hub/.../app/lib/device.ts` |
| 5 | `src/libs/movie-seminar/links.ts` | 외부 URL 상수 | `movie-hub/.../links.ts` |

### 상세

**`src/types/movie-seminar.ts`** — API/컴포넌트 간 타입:
- `CandidateSeminarDetail` (세미나 상세 응답)
- `MovieInfoDto` (동영상 정보 + 서명 URL)
- `Progress` (시청 로그 구간)
- `CreateMovieLogRequest` (로그 전송 요청)

**`src/libs/movie-seminar/gcs.ts`** — GCS 연동:
- `@google-cloud/storage`(이미 package.json에 있음)를 사용
- 환경 변수: `MOVIE_SEMINAR_GCS_BUCKET`, `MOVIE_SEMINAR_GCS_BASE_PATH`
- 120분간 유효한 서명 URL 생성

**`src/libs/movie-seminar/get-seminar-detail.ts`** — 데이터 조회:
- Prisma로 seminar_infos + movie_infos를 쿼리
- 공개 상태 확인 (isOpen + 공개 기간)
- 모든 동영상의 서명 URL을 `Promise.all`로 병렬 생성

---

## Phase 3: API Route

- [ ] 로그 기록 API 작성
- [ ] curl로 POST 테스트 가능

### 신규 생성

| # | 파일 | 메서드 | 용도 |
|---|---------|---------|------|
| 1 | `src/app/api/movie-seminar/log/record/route.ts` | POST | 시청 로그 기록 |

**로그 기록 API:**
- 요청 body 유효성 검사
- `seminar_access_uid` → `seminar_id` 변환
- Prisma로 `movie_logs`에 INSERT
- 인증 불필요(후보자는 익명 접근)

**복사 원본 참조:**
- `movie-hub/.../app/api/candidate/log/record/route.ts`
- `movie-hub/.../backend/app/log/services.py`

---

## Phase 4: 컴포넌트 이전

- [ ] seminar-list/ 컴포넌트 묶음 작성(8개 파일)
- [ ] movie-player/ 컴포넌트 묶음 작성(2개 파일)
- [ ] lib/ 상태 관리·유틸리티 작성(3+테스트 3)
- [ ] actions/ 클라이언트 API 호출 작성(1개 파일)
- [ ] `npm run type-check` 성공
- [ ] `npm run test -- src/components/contents/movie-seminar/` 전체 테스트 통과

### 디렉터리 구성

```
src/components/contents/movie-seminar/
├── seminar-list/
│   ├── index.ts
│   ├── seminar-header.tsx
│   ├── movie-list.tsx
│   ├── movie-item.tsx
│   ├── thumbnail.tsx
│   ├── formatted-text-display.tsx
│   ├── footer.tsx
│   ├── external-link.tsx
│   └── confirmation-before-use-modal.tsx
├── movie-player/
│   ├── index.ts
│   ├── video-with-logging.tsx
│   └── responsive-button.tsx
├── lib/
│   ├── movie-log-context.tsx
│   ├── movie-log-context.test.tsx
│   ├── use-user-id.ts
│   ├── use-user-id.test.ts
│   ├── movie-log.ts
│   └── movie-log.test.ts
└── actions/
    └── client.ts
```

### 복사 원본 → 복사 대상 매핑

**seminar-list/ (세미나 목록 화면의 컴포넌트)**

| 복사 대상 | 복사 원본 (movie-hub/services/frontend/) | 수정 내용 |
|---------|----------------------------------------|---------|
| `seminar-header.tsx` | `src/app/candidate/[uid]/components/SeminarHeader.tsx` | import 경로 변경 |
| `movie-list.tsx` | `src/app/candidate/[uid]/components/MovieList.tsx` | import + Link href `/candidate/` → `/movie-seminar/` |
| `movie-item.tsx` | `src/app/candidate/[uid]/components/MovieItem.tsx` | import 경로 변경 |
| `thumbnail.tsx` | `src/app/candidate/[uid]/components/Thumbnail.tsx` | import 경로 변경 |
| `formatted-text-display.tsx` | `src/app/candidate/[uid]/components/FormattedTextDisplay.tsx` | 그대로 |
| `footer.tsx` | `src/app/candidate/[uid]/components/Footer.tsx` | import 경로 변경 |
| `external-link.tsx` | `src/app/candidate/[uid]/components/ExternalLink.tsx` | 그대로 |
| `confirmation-before-use-modal.tsx` | `src/app/candidate/[uid]/components/ConfirmationBeforeUseModal.tsx` | import 경로 변경 |

**movie-player/ (동영상 재생 화면의 컴포넌트)**

| 복사 대상 | 복사 원본 | 수정 내용 |
|---------|---------|---------|
| `video-with-logging.tsx` | `src/app/candidate/[uid]/[movie_id]/components/VideoWithLogging.tsx` | import 경로 변경 |
| `responsive-button.tsx` | `src/app/candidate/[uid]/[movie_id]/components/ResponsiveButton.tsx` | 그대로 |

**lib/ (상태 관리·유틸리티)**

| 복사 대상 | 복사 원본 | 수정 내용 |
|---------|---------|---------|
| `movie-log-context.tsx` | `src/app/candidate/[uid]/lib/MovieLogContext.tsx` | import 경로 + API 호출 대상 변경 |
| `use-user-id.ts` | `src/app/candidate/[uid]/lib/useUserId.ts` | 그대로 (nanoid 의존) |
| `movie-log.ts` | `src/app/candidate/[uid]/[movie_id]/lib/movieLog.ts` | 그대로 |
| 테스트 파일 3건 | 대응하는 .test.ts | mock 경로 갱신 |

**actions/ (클라이언트 API 호출)**

| 복사 대상 | 복사 원본 | 수정 내용 |
|---------|---------|---------|
| `client.ts` | `src/app/candidate/actions/client.ts` | openapi-fetch → 순수 fetch로 재작성. 엔드포인트 `/api/movie-seminar/log/record` |

### 모든 컴포넌트의 공통 수정 패턴

1. **import 경로 alias**: `@video-hub/...` → `@/...` (app1-frontend의 alias)
2. **타입 import**: `@video-hub/types/dto` → `@/types/movie-seminar`
3. **Link href**: `/candidate/` → `/movie-seminar/`
4. **Icon**: `@video-hub/components/Icon` → `@company1-inc/component-icons` or inline SVG

### 의존 패키지 추가

- `nanoid` — `use-user-id.ts`에서 익명 사용자 ID 생성에 사용

---

## Phase 5: 라우트 페이지 작성

- [ ] 세미나 목록 페이지 작성
- [ ] 동영상 재생 페이지 작성
- [ ] 레이아웃 작성(MovieLogProvider, Footer 등)
- [ ] 내비게이션 작성
- [ ] `npm run build` 성공

### 디렉터리 구성

```
src/app/(entry)/(movie-seminar)/
└── movie-seminar/
    └── [seminar_access_uid]/
        ├── page.tsx                    -- 세미나 목록
        └── [movie_id]/
            ├── page.tsx                -- 동영상 재생
            ├── layout.tsx              -- 뒤로 가기 버튼이 있는 레이아웃
            └── @navigation/
                └── page.tsx            -- 이전·다음 동영상 내비게이션
```

URL: `/movie-seminar/[seminar_access_uid]` → 세미나 목록
URL: `/movie-seminar/[seminar_access_uid]/[movie_id]` → 동영상 재생

### 페이지 파일의 복사 원본

| 복사 대상 | 복사 원본 | 수정 내용 |
|---------|---------|---------|
| `.../[uid]/page.tsx` | `src/app/candidate/[uid]/page.tsx` | `await params` → `params` (Next14), import 경로 |
| `.../[movie_id]/page.tsx` | `src/app/candidate/[uid]/[movie_id]/page.tsx` | 위와 동일 |
| `.../[movie_id]/layout.tsx` | `src/app/candidate/[uid]/[movie_id]/layout.tsx` | 위와 동일 + Link href |
| `.../@navigation/page.tsx` | `src/app/candidate/[uid]/[movie_id]/@navigation/page.tsx` | 위와 동일 |

### 중요한 Next.js 15 → 14 차이

소스는 Next.js 15라서 `params`가 `Promise<{...}>`:
```typescript
// Next.js 15 (소스) — 변경 전
const { seminar_access_uid } = await params;

// Next.js 14 (타깃) — 변경 후
const { seminar_access_uid } = params;
```

타입도 `Promise<{...}>` → `{...}`로 변경.

### 레이아웃에 대해

- `(movie-seminar)` 라우트 그룹용 `layout.tsx`는 필요에 따라 작성
  - MovieLogProvider 래퍼
  - Footer, ConfirmationBeforeUseModal
- 복사 원본: `src/app/candidate/[uid]/layout.tsx`

### 미들웨어

변경 불필요. `/movie-seminar/`는 기존 middleware matcher에 포함되지 않으므로 인증 없이 접근 가능(후보자용이므로 올바른 동작).

---

## Phase 6: 환경 변수 & 최종 검증

- [ ] 환경 변수를 `.env`에 추가
- [ ] `npm run format` 성공
- [ ] `npm run type-check` 성공
- [ ] `npm run lint` 성공
- [ ] `npm run test` 성공
- [ ] `npm run build` 성공
- [ ] E2E 테스트(수동)

### 추가할 환경 변수

```
MOVIE_SEMINAR_GCS_BUCKET=<버킷 이름>
MOVIE_SEMINAR_GCS_BASE_PATH=<베이스 경로>
```

### E2E 테스트 절차

1. `/movie-seminar/[valid_uid]`에 접속
2. 이용 동의 모달이 표시됨 → 동의
3. 세미나 헤더(제목, 기업명, 개요)가 표시됨
4. 동영상 목록이 썸네일과 함께 표시됨
5. 동영상 카드 클릭 → 동영상 재생 페이지로 이동
6. 동영상을 10초 재생 → 일시 정지
7. DevTools Network: `/api/movie-seminar/log/record`로 POST 전송 확인
8. DB 확인: `movie_logs` 테이블에 신규 레코드
9. 이전·다음 내비게이션으로 다른 동영상으로 이동
10. 잘못된 UID로 접속 → 404
11. 비공개 세미나의 UID로 접속 → 404
12. 기존 기능(면접, 로그인 등)에 영향이 없는지 확인

### 품질 점검

```bash
npm run format
npm run type-check
npm run lint
npm run test
npm run build
```

---

## 파일 목록 요약

### 신규 생성: ~30개 파일

| 카테고리 | 파일 수 | 주요 파일 |
|---------|----------|-------------|
| 타입 정의 | 1 | `src/types/movie-seminar.ts` |
| 라이브러리 | 5 | `src/libs/movie-seminar/` (gcs, get-seminar-detail, device, links, url) |
| API Route | 1 | `src/app/api/movie-seminar/log/record/route.ts` |
| 컴포넌트 | 11 | `src/components/contents/movie-seminar/` |
| lib/hooks | 3+테스트 3 | `src/components/contents/movie-seminar/lib/` |
| actions | 1 | `src/components/contents/movie-seminar/actions/client.ts` |
| 라우트 페이지 | 4-5 | `src/app/(entry)/(movie-seminar)/movie-seminar/` |

### 기존 파일 수정: 2개 파일

| 파일 | 변경 내용 |
|---------|---------|
| `prisma/postgresql/schema.prisma` | 모델 3개 추가 |
| `package.json` | `nanoid` 추가 |

### 이전 대상 외(Phase 7 이후)

- 회사 관리 화면 (company/)
- 리포트·분석 (report/)
- GCS URL 캐시(Redis 이용)
- Summary 테이블 (movie_logs_movie_summary, movie_logs_seminar_summary)
- Storybook stories
- react-hook-form, react-dnd, recharts 등 관리 화면 의존 패키지
