---
name: prisma
description: Prisma 스키마 변경·마이그레이션·Seed 데이터 관리 가이드라인. DB 컬럼 추가, 테이블 생성, 마이그레이션 작성 시 자동으로 사용. 데이터베이스 설계, Prisma 조작, Seed 관리에 관한 질문으로 발동.
allowed-tools: Read, Grep, Glob, Bash(pnpm exec prisma:*)
---

# Prisma Database Skill

이 Skill 은 app1-frontend 프로젝트의 Prisma 스키마 변경·마이그레이션·Seed 데이터 관리 가이드라인을 제공합니다.

## DB 구성

이 프로젝트는 **PostgreSQL(AlloyDB)** 을 운영하고 있다.

| DB | schema | migrations | 용도 |
|----|--------|-----------|------|
| PostgreSQL | `prisma/schema.prisma` | `prisma/migrations/` | AlloyDB |

### 마이그레이션 커맨드

```bash
pnpm exec prisma migrate dev --name <migration_name>
```

#### 보조 스크립트: `migrate.sh`

`prisma/schema.prisma` 를 변경할 때, `DATABASE_URL` 설정 →
`prisma generate` → `prisma migrate dev` 를 한 번에 실행한다.

```bash
.claude/skills/prisma/migrate.sh <migration_name>

# 접속 대상은 환경 변수로 넘길 수 있다(미설정이면 실행 시 입력을 요청)
PRISMA_POSTGRES_URL=... .claude/skills/prisma/migrate.sh <migration_name>
```

`DATABASE_URL` 은 스크립트에 직접 쓰지 말고, 환경 변수(`PRISMA_POSTGRES_URL`, 미설정 시 `DATABASE_URL`)로 넘기거나,
미설정인 경우 실행 시 프롬프트에서 입력한다.

### 타입 애너테이션

PostgreSQL(AlloyDB)용 타입 애너테이션 예:

| 필드 | PostgreSQL |
|-----------|-----------|
| String (TEXT) | (애너테이션 불필요) |
| DateTime | `@default(now()) @map("created_at") @db.Timestamptz(6)` |

## 스코프 열(join 을 피하기 위한 중복 열)

검색을 join 없이 좁히기 위해, 자식 테이블에 `company_id` / `job_id` / `user_id` / `job_applicant_id` 를
갖게 하는 경우가 있다. 부모에서 따라갈 수 있는 값을 일부러 중복시키는 열이므로, 이하 「스코프 열」이라 부른다.

### FK 는 건다. ER 다이어그램에 선을 그을지와는 별개의 판단

| | `schema.prisma` | `prisma/README.md` 의 ER 다이어그램 |
|---|---|---|
| 주된 소속(`JobApplicant` → `Job` 등) | `@relation` 있음 | 선을 긋는다 |
| 스코프 열 | **`@relation` 있음** | **선을 긋지 않는다** |

- ER 다이어그램은 「어디에서 따라가는 것이 올바른가」를 전달하는 그림. 스코프 열까지 선을 그으면 주 경로를 읽을 수 없게 되므로 긋지 않는다
- `schema.prisma` 는 DB 제약의 정의. 존재하지 않는 ID 를 쓸 수 없게 하는 가치는 그림의 사정과 무관하게 남는다
- **「그림에 선이 없으니 FK 도 필요 없다」는 잘못이다.** 그림을 그리는 약속을 스키마에 끌어들이지 않는다
- 붙였다 떼는 비용은 비대칭. 나중에 붙이는 것은 기존 행 검증을 동반하는 `ADD CONSTRAINT`,
  떼는 것은 `DROP CONSTRAINT`. 망설여지면 붙여 둔다
- 이 저장소는 논리 삭제로 운용하므로, 기본값인 `ON DELETE RESTRICT` 가 물리 삭제를 막는 상황은 사실상 오지 않는다
- **같은 도메인에서 맞춘다.** 기존 테이블이 FK 를 가지고 있다면 나중에 추가하는 테이블도 가진다.
  한쪽만 빼면 「어느 쪽이 맞는가」를 매번 다시 조사하게 된다

### `@@index` 는 명시한다

PostgreSQL 은 FK 제약을 건 것만으로는 인덱스를 만들지 않는다. 좁히기에 사용하는 열에는 `@@index` 를 쓴다.

### `///` 주석

스코프 열에 「부모에서 따라갈 수 있지만 좁히기를 위해 가진다」고 쓰지 않는다(열 이름을 보면 알 수 있다).
모델의 doc comment 에 쓸 가치가 있는 것은 읽지 않으면 알 수 없는 것뿐.

- ✅ 그 테이블이 무엇을 1행으로 가지는가(`동영상 1개 = 결과 1건이므로 storage 행에 unique 로 매단다`)
- ✅ 문자열로 가지는 상태가 취할 수 있는 값(`status 는 pending / processing / completed / failed / no_speech`)
- ✅ 비슷한 열의 구분 사용(`화면에 내보내는 것은 text, LLM 에 넘기는 것은 textFillerRemoved`)
- ❌ 비정규화 이유, 경위, issue 번호(판단 기준은 [code-comments](../code-comments/SKILL.md) skill)

## 스키마 변경 시 포괄 체크리스트

컬럼이나 테이블을 추가·변경할 때는 다음을 **모두** 확인한다:

- [ ] PostgreSQL schema (`prisma/schema.prisma`)
- [ ] 스코프 열을 추가했다면 `@relation` 과 `@@index` 를 붙였는가([스코프 열](#스코프-열join-을-피하기-위한-중복-열))
- [ ] PostgreSQL migration (`prisma/migrations/`)
- [ ] Development seed (`prisma/seeds/development/data/companies.json`, `jobs.json`)
- [ ] Production seed (`prisma/seeds/production/data/companies.json`, `jobs.json`)
- [ ] Seed 읽기 처리(`prisma/seeds/development/seed-from-json.ts` 등)에 새 필드 반영 로직을 추가
- [ ] 타입 정의(`prisma/types.ts`)에 새 필드를 추가
- [ ] 환경별 설정값의 차이를 검토(development / production)
- [ ] Seed JSON 편집 후에는 `pnpm sort-seeds` 로 정렬 순서 통일(pre-commit hook 에서도 자동 실행)
- [ ] `pnpm exec prisma generate` 로 클라이언트 재생성
- [ ] `app1` 저장소(web)에 schema 를 동기화하고 커밋(app1 측의 schema-sync skill / `npm run db:setup`. schema 는 app1-frontend 가 진실 공급원이고 app1 은 사본을 가지기 때문)

## Seed 데이터 관리

### 파일 구성

```
prisma/
├── seed.ts                                    # 진입점
├── types.ts                                   # CompanyJson/JobJson 타입 정의
└── seeds/
    ├── development/
    │   ├── seed-from-json.ts                  # JSON 읽기 & upsert
    │   └── data/
    │       ├── companies.json                 # 기업 마스터(개발·QA 환경)
    │       └── jobs.json                      # 모집 마스터(개발·QA 환경)
    └── production/
        ├── seed-from-json.ts                  # JSON 읽기 & upsert
        └── data/
            ├── companies.json                 # 기업 마스터(운영 환경)
            └── jobs.json                      # 모집 마스터(운영 환경)
```

### Seed JSON 갱신 방법

Seed JSON 파일은 다음 3가지 경로로 갱신된다:

1. **dump 배치** (`scripts/batch/hourly/dump-master-data.ts`) - DB → JSON
2. **수동 편집** (issue 대응, skills 경유, 직접 편집) - JSON 직접 편집
3. **관리 화면** - DB 를 거쳐 최종적으로 dump 배치에서 반영

**정렬 순서 통일:**
- `companies.json`: `code` 의 알파벳 오름차순
- `jobs.json`: `companyCode` → `code` 의 알파벳 오름차순
- dump 배치의 `orderBy` 와 같은 순서
- 수동 편집 시에는 끝에 추가하고 `pnpm sort-seeds` 로 정렬할 수 있다(pre-commit hook 에서도 자동 실행)

### Seed 갱신 원칙

1. **새 컬럼을 추가할 때는 seed 도 동시에 갱신한다**
   - Company/Job 의 새 필드는 seed 데이터에도 값을 설정
   - upsert 의 update/create 양쪽에 새 필드 반영을 추가

2. **development 와 production 에서 다른 값이 필요한 경우가 있다**
   - 외부 연동 URL: development 는 자체 테스트 엔드포인트, production 은 실제 연동 대상
   - 테스트용 데이터: development 는 테스트용 값, production 은 실제 설정값

3. **기존 데이터에 대한 영향을 고려한다**
   - 새 컬럼은 nullable 로 해서 기존 데이터에 영향을 주지 않는다
   - upsert 에서 스프레드 구문을 사용해, 미정의 기업은 종래대로 동작시킨다

```typescript
// 새 필드의 안전한 upsert 패턴
const createdCompany = await prisma.company.upsert({
  where: { code: company.code },
  update: {
    name: company.name,
    ...(company.newField !== undefined && { newField: company.newField }),
  },
  create: {
    code: company.code,
    name: company.name,
    ...(company.newField !== undefined && { newField: company.newField }),
  },
});
```

### Seed 커맨드

```bash
pnpm exec prisma db seed       # Seed 실행
pnpm exec prisma migrate reset # DB 전체 리셋 + 마이그레이션 + Seed
pnpm exec prisma studio        # Prisma Studio GUI
```

## 상세 가이드라인

- [lessons-learned.md](lessons-learned.md) - 과거 실패와 재발 방지책(구현 시 반드시 확인)
