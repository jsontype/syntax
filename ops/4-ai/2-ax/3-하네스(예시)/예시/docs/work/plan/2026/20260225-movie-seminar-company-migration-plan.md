# 동영상 세미나 이전 계획(기업 측): app0-movie-hub → app1/services/web

**작성일:** 2026-02-25
**브랜치:** `feature/movie-seminar-company`
**상태:** 구현 전

---

## Context

app0-movie-hub의 동영상 세미나 **기업 관리 화면·리포트**를 app1/services/web으로 이전한다.

- 후보자용 페이지는 app1-frontend로 별도 이전 완료(별도 PR)
- FastAPI 백엔드는 쓰지 않고 **Prisma + Next.js App Router**로 DB에 직접 접근하도록 교체
- DB는 같은 AlloyDB 인스턴스에 기존 테이블이 있음
- 「cp + 최소한의 수정」 접근법

### 주요 차이

| 항목 | movie-hub (소스) | web (타깃) |
|------|-------------------|------------------------|
| Next.js | 15 | 16.1.6 |
| React | 18 | 19 |
| 경로 alias | `@video-hub/*` | `@/*` |
| 인증 | App0 federated token | Firebase JWT + getServerSession() |
| API | openapi-fetch → FastAPI | Prisma 직접 쿼리 |
| 파일 명명 | PascalCase | kebab-case |
| params | Promise (await) | Promise (await) ← **변환 불필요** |

---

## Phase 0: 의존 패키지 추가 & Prisma 스키마 확장

### npm 패키지 추가

```bash
npm install react-hook-form @hookform/resolvers zod recharts react-dnd react-dnd-html5-backend date-fns @google-cloud/storage react-day-picker
```

> `react-dnd-touch-backend`는 관리 화면(데스크톱 전제)이므로 불필요
> `react-day-picker`는 DateTimePicker 컴포넌트의 의존성(movie-hub에서 이전)

### Prisma 스키마 추가

**대상:** `prisma/schema.prisma`

기존 테이블에 대응하는 모델 5개를 추가:

- `SeminarInfo` (seminar_infos) — 세미나 기본 정보
- `MovieInfo` (movie_infos) — 동영상 정보
- `MovieLog` (movie_logs) — 시청 로그
- `MovieLogsMovieSummary` (movie_logs_movie_summary) — 동영상별 집계(리포트용)
- `MovieLogsSeminarSummary` (movie_logs_seminar_summary) — 세미나별 집계(리포트용)

> 테이블이 이미 있으므로 `npx prisma db pull --print`로 스키마를 확인한 뒤 수동으로 모델 추가

### 검증

- [ ] `npx prisma generate` 성공
- [ ] `npx prisma db pull --print`로 기존 테이블과의 정합성 확인

---

## Phase 1: 데이터 계층(타입 정의 + 서버 서비스 + GCS 업로드 API)

### 신규 생성 파일

| # | 파일 | 내용 |
|---|---------|------|
| 1 | `src/types/movie-seminar.ts` | DTO 타입 정의(Seminar, Movie, SeminarLog, MovieRating 등) |
| 2 | `src/libs/movie-seminar.server.ts` | Prisma CRUD + 리포트 쿼리(서버 액션 9개 상당) |
| 3 | `src/libs/gcs-upload.server.ts` | GCS 서명 URL 생성(업로드용 PUT + 다운로드용 GET) |
| 4 | `src/app/api/movie-seminar/upload-url/route.ts` | 업로드 URL 생성 API(POST, 인증 포함) |

### 서버 서비스 함수(movie-hub의 server actions를 대체)

| 함수 | 원래 액션 | 내용 |
|------|--------------|------|
| `getSeminarList(companyId)` | `getMovieSeminarList` | 세미나 목록 조회 + 동영상 수 집계 |
| `getSeminarDetail(seminarId)` | `getSeminarDetail` | 세미나 상세 + GCS 서명 URL 생성 |
| `createSeminar(data)` | `createMovieSeminar` | 세미나 생성(동영상 포함) |
| `updateSeminar(seminarId, data)` | `updateMovieSeminar` | 세미나 갱신 |
| `deleteSeminar(seminarId)` | `deleteMovieSeminar` | 논리 삭제 |
| `updateOpenStatus(seminarId, data)` | `updateOpenStatus` | 공개 상태 변경 |
| `getSeminarReport(seminarId)` | `getSeminarReport` | 세미나 리포트 조회 |
| `getSeminarReportDetail(seminarId, movieId)` | `getSeminarReportDetail` | 동영상별 시청률 조회 |

### 인증 매핑

```typescript
// movie-hub: getCurrentUser().companyId (integer)
// web: getServerSession().companyCode (string)
// → company 테이블에서 code → id 변환이 필요
```

### 검증

- [ ] `npm run type-check` 성공

---

## Phase 2: 세미나 목록 페이지

### 라우트 구성

```
src/app/(entry)/movie-seminar/
├── layout.tsx              -- min-w-[1157px], Header 불필요(root NavigationHeader 사용)
├── not-found.tsx           -- 404 페이지
└── page.tsx                -- 세미나 목록
```

### 컴포넌트 배치

```
src/components/features/movie-seminar/seminar-list/
├── index.ts
├── seminar-list.tsx
├── seminar-header-grid-cell.tsx
├── seminar-menu-grid-cell.tsx
├── seminar-movie-count-grid-cell.tsx
├── seminar-open-status-button.tsx
├── seminar-open-status-date.tsx
├── seminar-open-status-date.test.tsx
├── seminar-open-status-grid-cell.tsx
├── seminar-report-grid-cell.tsx
├── seminar-title-grid-cell.tsx
├── seminar-delete-confirm-modal.tsx
└── seminar-public-settings-modal.tsx
```

### 복사 원본 매핑(15개 파일)

| 복사 대상 | 복사 원본 (movie-hub) | 수정 |
|---------|---------------------|------|
| `page.tsx` | `company/(seminarList)/page.tsx` | auth→getServerSession, server action→Prisma service |
| `seminar-list.tsx` | `components/SeminarList.tsx` | import 경로 |
| `seminar-*-grid-cell.tsx` (7건) | `SeminarList/Seminar*GridCell.tsx` | import + Link href `/company/` → `/movie-seminar/` |
| `seminar-open-status-button.tsx` | `SeminarOpenStatusButton.tsx` | import 경로 |
| `seminar-open-status-date.tsx` | `SeminarOpenStatusDate.tsx` | import 경로 |
| `seminar-delete-confirm-modal.tsx` | `SeminarDeleteConfirmModal.tsx` | server action→Prisma service |
| `seminar-public-settings-modal.tsx` | `SeminarPublicSettingsModal.tsx` | server action→Prisma service |

### 공통 수정 패턴

1. `@video-hub/*` → `@/*`
2. `@video-hub/types/dto` → `@/types/movie-seminar`
3. `@video-hub/components/Button` → `@company1-inc/component-ui`
4. `@video-hub/components/Icon` → `@company1-inc/component-icons`
5. Link href: `/company/` → `/movie-seminar/`
6. PascalCase → kebab-case 파일명

### 검증

- [ ] `/movie-seminar`에서 세미나 목록 표시
- [ ] 세미나 삭제 모달 동작
- [ ] 공개 설정 모달 동작

---

## Phase 3: 세미나 생성·편집 폼(+ 동영상 모달)

### 라우트 구성

```
src/app/(entry)/movie-seminar/
├── (seminar)/
│   ├── layout.tsx                          -- SeminarFormProvider
│   ├── create/
│   │   ├── page.tsx                        -- 신규 생성
│   │   └── copy/[seminarId]/page.tsx       -- 복사 생성
│   ├── edit/[seminarId]/
│   │   ├── layout.tsx
│   │   ├── page.tsx                        -- 편집
│   │   └── movie/
│   │       ├── create/page.tsx
│   │       └── edit/[movieId]/page.tsx
│   └── @movieModal/                        -- 병렬 라우트(모달)
│       ├── default.tsx
│       ├── (.)create/movie/create/page.tsx
│       ├── (.)create/movie/edit/[movieId]/page.tsx
│       ├── (.)edit/[seminarId]/movie/create/page.tsx
│       └── (.)edit/[seminarId]/movie/edit/[movieId]/page.tsx
```

### 컴포넌트 배치

```
src/components/features/movie-seminar/
├── seminar-form/                           -- 폼 관련(17+6개 파일)
│   ├── seminar-form-context.tsx            -- 폼 상태 관리 Context
│   ├── schema.ts                           -- Zod 유효성 검사
│   ├── schema.test.ts
│   ├── seminar-utils.ts
│   ├── seminar-utils.test.ts
│   ├── create-form.tsx
│   ├── edit-form.tsx
│   ├── copy-url-button.tsx
│   ├── add-movie-content-button.tsx
│   ├── confirm-delete-movie-content-modal.tsx
│   ├── confirm-discard-modal.tsx
│   ├── discard-changes-link.tsx
│   ├── movie-item-menu.tsx
│   ├── movie-list.tsx
│   ├── movie-list-item.tsx
│   ├── movie-list-item.test.tsx
│   ├── seminar-form-footer.tsx
│   ├── seminar-form-header.tsx
│   ├── seminar-movie-content-form.tsx
│   ├── seminar-overview-input.tsx
│   ├── seminar-title-input.tsx
│   ├── sortable-movie-item.tsx
│   ├── sort-movies-modal.tsx
│   ├── sort-position.tsx
│   └── thumbnail.tsx
└── movie-modal/                            -- 동영상 업로드 모달(10개 파일)
    ├── drop-area.tsx
    ├── file-dropdown.tsx
    ├── image-file-input.tsx
    ├── input-label.tsx
    ├── movie-description-field.tsx
    ├── movie-file-field.tsx
    ├── movie-file-input.tsx
    ├── movie-modal-footer.tsx
    ├── movie-title-field.tsx
    └── thumbnail-file-field.tsx
```

### 중요한 수정 포인트

- **SeminarFormContext**: `getUploadUrl` server action → `fetch('/api/movie-seminar/upload-url')`로 변경
- **CreateForm/EditForm**: server action 호출 → Prisma service import로 변경
- **router.push**: `/company` → `/movie-seminar`

### 검증

- [ ] `/movie-seminar/create`에서 폼 표시
- [ ] `/movie-seminar/edit/[id]`에서 편집 폼+기존 데이터 표시
- [ ] 동영상 모달 열기·닫기(병렬 라우트 인터셉트)
- [ ] 파일 업로드(GCS 서명 URL 경유)
- [ ] 드래그&드롭으로 동영상 순서 변경

---

## Phase 4: 리포트 페이지

### 라우트 구성

```
src/app/(entry)/movie-seminar/report/
├── layout.tsx                          -- SortProvider
└── [...slug]/
    ├── layout.tsx
    ├── page.tsx                        -- 리포트 본체
    └── @viewRate/
        ├── layout.tsx
        └── page.tsx                    -- 시청률 그래프
```

### 컴포넌트 배치

```
src/components/features/movie-seminar/report/
├── seminar-log-context.tsx
├── seminar-log-context.test.tsx
├── sort-context.tsx
├── report-header.tsx
├── report-summary.tsx
├── report-table.tsx
├── report-table/
│   ├── report-table-body-cell.tsx
│   ├── report-table-header-cell.tsx
│   ├── report-table-number-cell.tsx
│   └── report-table-title-cell.tsx
├── sort-select.tsx
├── view-rate-graph.tsx
└── lib/
    ├── slug.ts
    ├── slug.test.ts
    ├── format.ts
    ├── format.test.ts
    ├── graph.ts
    └── graph.test.ts
```

### 복사 원본 매핑(~25개 파일)

| 카테고리 | 복사 원본 | 수정 |
|---------|---------|------|
| Context (3건) | `report/lib/SeminarLogContext.tsx`, `SortContext.tsx` | import 경로 |
| Page (2건) | `report/[...slug]/page.tsx`, `@viewRate/page.tsx` | server action→Prisma service |
| Components (9건) | `report/[...slug]/components/*` | import 경로 |
| Lib (6건) | `lib/slug.ts`, `format.ts`, `graph.ts` + tests | import 경로 |

### 검증

- [ ] `/movie-seminar/report/[seminarId]`에서 리포트 표시
- [ ] 시청률 그래프(recharts) 표시
- [ ] 동영상 선택으로 상세 전환
- [ ] 정렬 기능 동작

---

## Phase 5: 통합 & 최종 검증

### 내비게이션 통합

추후 결정. Phase 5에서 다시 검토한다.

### 공용 컴포넌트 확인

| movie-hub의 컴포넌트 | web에서의 대응 |
|--------------------------|---------------------|
| `Button` | `@company1-inc/component-ui` (기존) |
| `Icon`, `IconButton` | `@company1-inc/component-icons` (기존) |
| `App0Logo` | `@/components/shared/app0-logo` (기존) |
| `Loading` | 필요에 따라 작성 |
| `DateTimePicker` | movie-hub에서 이전(react-day-picker 의존) → `src/components/shared/date-time-picker/` |
| `BodyScrollLock` | 소규모 유틸리티, 이전 → `src/components/shared/body-scroll-lock/` |
| `Calendar`, `CalendarNav` | DateTimePicker의 의존성, 함께 이전 → `src/components/shared/date-time-picker/` |
| `FormattedTextDisplay` | 소규모 컴포넌트, 이전 |
| `Tooltip` | `@company1-inc/component-ui`에 있는지 확인 |

### 환경 변수 추가

```
GCS_BUCKET_NAME=<버킷 이름>
GCS_DIR=<디렉터리 prefix>
NEXT_PUBLIC_CANDIDATE_BASE_URL=<후보자용 세미나 URL>
```

### 품질 점검

```bash
npm run format
npm run type-check
npm run lint
npm run test
npm run build
```

### E2E 테스트 절차

1. `/movie-seminar`에 접속 → 세미나 목록 표시
2. 「신규 생성」→ 폼 표시 → 제목 입력
3. 동영상 추가 모달 → 파일 업로드
4. 드래그&드롭으로 동영상 순서 변경
5. 세미나 저장 → 목록에 표시
6. 공개 설정 모달 → 공개/비공개 전환
7. 리포트 페이지 → 시청률 그래프 표시
8. 세미나 삭제 → 확인 모달 → 삭제
9. 기존 기능(잡 관리, 면접 등)에 영향이 없는지 확인

---

## 파일 목록 요약

### 신규 생성: ~80개 파일

| 카테고리 | 파일 수 | 배치 위치 |
|---------|----------|--------|
| 타입 정의 | 1 | `src/types/movie-seminar.ts` |
| 서버 서비스 | 3 | `src/libs/movie-seminar.server.ts`, `gcs-upload.server.ts`, API route |
| 세미나 목록 | 15 | `src/components/features/movie-seminar/seminar-list/` |
| 세미나 폼 | 23 | `src/components/features/movie-seminar/seminar-form/` |
| 동영상 모달 | 10 | `src/components/features/movie-seminar/movie-modal/` |
| 리포트 | 18 | `src/components/features/movie-seminar/report/` |
| 라우트 페이지 | ~15 | `src/app/(entry)/movie-seminar/` |
| 공용 컴포넌트 | ~5 | `src/components/shared/` (Loading, DateTimePicker 등) |

### 기존 파일 수정

| 파일 | 변경 내용 |
|---------|---------|
| `prisma/schema.prisma` | 모델 5개 추가 |
| `package.json` | 패키지 8개 추가 |
| 내비게이션 관련 | 「동영상 세미나」 링크 추가 |

---

## 리스크 & 확인 필요 사항

1. **Company ID 타입 불일치**: web은 `companyCode` (string), seminar_infos는 `company_id` (integer) → Company 테이블에서 code→id 변환이 필요
2. **Summary 테이블**: 리포트에 필요한 집계 테이블의 스키마를 `prisma db pull`로 확인해야 함
3. **DateTimePicker**: movie-hub에서 이전(react-day-picker 의존성 추가). Calendar, CalendarNav도 함께 `src/components/shared/date-time-picker/`에 배치
4. **@movieModal 병렬 라우트**: Next.js 16에서의 동작 확인이 필요. Cloud Run의 `@` 인코딩 문제에 주의(next.config.ts rewrites로 대응)
5. **GCS 인증**: Cloud Run에서는 ADC(Application Default Credentials)로 자동 인증. 로컬 개발에서는 서비스 계정 키가 필요
