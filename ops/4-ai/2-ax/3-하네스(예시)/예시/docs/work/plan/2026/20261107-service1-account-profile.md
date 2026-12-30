# service1 취업 계정 정보의 취업 준비 프로필 설계·구현 계획

작성일: 2026-11-07
최종 갱신: 2026-11-07
상태: 완료

## 이 파일의 역할

- 상류: `discussion/2026/20261107-service1-account-profile.md`
- 관련: Figma 계정 정보(버튼 OFF 3826:14415 / 버튼 ON 3826:14498)
- 정본 리포지토리: app1-frontend(migration도 여기서 만듦)

## 전제

service1 취업의 계정 정보 화면에 취업 준비 진행 상황·지망 기업·관심 있는 기업 유형·관심 있는 업계의 4개 항목을 추가하고 저장할 수 있게 한다. D-1(이력 없음), D-2(우선 수집만), D-3(선택 입력), D-4(범용 `user_profiles` 테이블 1개)에 따른다.

스코프 밖: 입력값의 AI 면접·리포트 활용, 기업용 화면(app1 web) 표시.

## 설계

### 용어

| 용어             | 의미                          |
| ---------------- | ----------------------------- |
| 취업 준비 프로필 | 본 계획에서 추가하는 4개 항목의 총칭 |

### 데이터

신규 테이블 1개. migration 이름: `YYYYMMDDHHMMSS_add_user_profiles`

```prisma
model UserProfile {
  userId                String   @id @map("user_id") @db.VarChar(191)
  jobHuntingStage       String?  @map("job_hunting_stage") @db.VarChar(50)
  targetCompanyStatus   String?  @map("target_company_status") @db.VarChar(50)
  companyTypePreference Int?     @map("company_type_preference") @db.SmallInt
  interestedIndustries  String[] @default([]) @map("interested_industries") @db.VarChar(50)
  createdAt             DateTime @default(now()) @map("created_at") @db.Timestamptz(6)
  updatedAt             DateTime @default(now()) @updatedAt @map("updated_at") @db.Timestamptz(6)

  user User @relation(fields: [userId], references: [id])

  @@map("user_profiles")
}
```

| 열                        | 값                                                                                                                                             | 화면의 항목                                                                                                          |
| ------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------- |
| `job_hunting_stage`       | `not_started` / `gathering_info` / `in_selection` / `has_offer`                                                                                | 취업 준비 진행 상황(아직 시작하지 않음 / 정보 수집 중 / 전형 진행 중 / 내정이 있음)                                        |
| `target_company_status`   | `decided` / `has_candidates` / `undecided`                                                                                                     | 지망 기업(정해져 있음 / 후보가 몇 곳 있음 / 아직 없음)                                                              |
| `company_type_preference` | 1~5(1=대기업 유형, 5=벤처 기업 유형)                                                                                               | 관심 있는 기업 유형                                                                                              |
| `interested_industries`   | `it_web` / `hr` / `advertising` / `consulting` / `real_estate` / `healthcare` / `finance` / `manufacturer` / `trading` / `other` / `undecided` | 관심 있는 업계(IT·Web / 인재 / 광고 / 컨설팅 / 부동산 / 헬스케어 / 금융 / 제조사 / 상사 / 기타 / 아직 정하지 않음) |

- 값은 코드 문자열로 보유한다. 코드값의 상수와 타입은 API와 화면 양쪽이 사용하므로 `src/types/user-profile.ts`에, 표시명은 화면 쪽(`src/configs/service1/configs/account.config.ts`)에 둔다. 선택지의 나열 순서는 코드값 상수의 순서. 채택하지 않은 안: DB enum(선택지를 추가할 때마다 migration이 필요), 마스터 테이블(관리 화면에서 편집할 예정이 없음)
- 미응답은 NULL, 업계는 빈 배열(D-3). 행이 없는 사용자는 전 항목 미응답으로 취급한다
- 업계의 `undecided`는 다른 업계와 동시에 선택할 수 없다. 검증은 API에서 한다
- 업계 배열은 중복 없이 화면 선택지 순서로 저장한다. 저장은 1행 upsert이며 이력은 보유하지 않는다(D-1). 채택하지 않은 안: 업계를 별도 테이블로 함(테이블 1개로 모으는 D-4)
- 업계 집계는 `unnest(interested_industries)`로 한다. 업계로 필터링해야 하게 되면 GIN 인덱스를 추가한다
- Figma의 「まだ**初**めていない」는 오자로 보고 「まだ始めていない」(아직 시작하지 않음)로 표시한다

### API·화면

- 조회: 계정 정보 페이지의 서버 측에서 `user_profiles`를 읽어 초기값으로 전달한다. 세션에는 싣지 않는다. 채택하지 않은 안: 졸업 연도처럼 세션에 싣기(모든 페이지의 세션 조회에서 매번 JOIN이 늘어남)
- 저장: 기존 `POST /api/users/[userId]`(이름·학교명·졸업 연도)와는 별도로 `PUT /api/users/[userId]/profile`을 만든다. 미로그인은 401, 로그인했지만 타인의 userId이면 403(401은 클라이언트에서 세션 만료로 처리되므로 구분). 트라이얼 세션은 받지 않는다. 4개 항목 모두의 키를 필수로 하고(누락은 400), 1행을 upsert한다
- 화면: 기존의 「변경 내용 저장」 버튼 하나로 이름 등과 취업 준비 프로필을 모두 저장한다. 4개 항목 중 하나라도 초기값에서 바뀌면 버튼을 활성화한다

## TODO

### Step 1: 테이블 추가

- [x] `prisma/schema.prisma`에 `UserProfile`과 `User`의 릴레이션을 추가하고 migration을 만든다([#6219](https://github.com/company1/app1-frontend/pull/6219))
- [x] 로컬 DB에 적용해 `prisma generate`가 통과하는 것을 확인([#6219](https://github.com/company1/app1-frontend/pull/6219))
- 확인: migration의 SQL을 리뷰. dbt / data-platform은 새 테이블을 읽지 않으므로 영향 없음

### Step 2: 조회·저장 API

- [x] 코드값의 상수와 타입을 `src/types/user-profile.ts`에 추가(표시명은 Step 3에서 `account.config.ts`에 둠)([#6220](https://github.com/company1/app1-frontend/pull/6220))
- [x] `PUT /api/users/[userId]/profile`과 입력 검증(코드 범위, 1~5, `undecided`의 배타)([#6220](https://github.com/company1/app1-frontend/pull/6220)). 저장 hook `useUpdateUserProfile`([#6221](https://github.com/company1/app1-frontend/pull/6221))
- [x] API 테스트(인가·검증·업계의 중복 제거와 정렬)([#6220](https://github.com/company1/app1-frontend/pull/6220))

### Step 3: 화면

- [x] 계정 정보에 4개 항목의 입력 UI를 추가(Figma 3826:14415 / 3826:14498)([#6222](https://github.com/company1/app1-frontend/pull/6222))
- [x] 초기값 로드와, 변경 감지에 4개 항목을 포함([#6222](https://github.com/company1/app1-frontend/pull/6222)). 미등록 졸업 연도에 올해를 넣지 않도록 수정([#6223](https://github.com/company1/app1-frontend/pull/6223))
- [x] 확인: 로컬에서 service1로 기동해 저장·재표시·미응답을 확인(2026-11-07. 프로필만 저장할 때 이름 쪽 API가 호출되지 않는 것도 확인)

## 참조

- 졸업 연도의 선례: `plan/2026/20260119-service1-account-graduation-year-implementation.md`
- 기존 저장 API: `src/app/api/users/[userId]/route.ts`
- 계정 화면: `src/components/contents/service1/account/account.tsx`, `src/components/features/service1/name-form/name-form.tsx`
- `users`를 열 이름으로 읽는 dbt: `dbt/models/core/dim/dim_users.sql`
