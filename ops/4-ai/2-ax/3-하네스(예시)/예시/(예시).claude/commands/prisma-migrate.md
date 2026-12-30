---
allowed-tools: Bash(git diff:*), Bash(bash .claude/skills/prisma/migrate.sh *), Bash(.claude/skills/prisma/migrate.sh *)
description: Prisma 마이그레이션 커맨드(PostgreSQL / AlloyDB)
---

# Prisma Migration Commands

PostgreSQL(AlloyDB)의 마이그레이션을 실행한다.
`generate` 와 `migrate dev` 실행, `DATABASE_URL` 설정 같은
결정적인 절차는 `.claude/skills/prisma/migrate.sh` 에 모았다.
이 command 는 「어느 스키마에 변경이 있고 어떤 migration_name 으로 할지」의 판단에 전념한다.

> `prisma` 스킬에도 마이그레이션 규약이 정의되어 있다. 스키마를 변경할 때는 스킬을 읽을 것.

## 1. 스키마 차이 확인과 migration_name 결정

```bash
git diff prisma/schema.prisma
```

차이에서 변경을 간결하게 나타내는 `migration_name` 을 정한다(예: `add_oauth_clients_table`,
`add_interview_limit_column`).

## 2. 스크립트로 실행

```bash
bash .claude/skills/prisma/migrate.sh <migration_name>
```

스크립트가 `DATABASE_URL` 을 설정하고 `pnpm exec prisma generate` 와
`pnpm exec prisma migrate dev --name <migration_name>` 을 실행한다.

- 스키마는 `prisma/schema.prisma`(PostgreSQL / AlloyDB)
- `DATABASE_URL` 은 환경 변수 `PRISMA_POSTGRES_URL`(미설정이면 `DATABASE_URL`, 그것도 없으면 실행 시 입력을 요구한다)

## 주의 사항

- `migrate dev` 는 개발 환경 전용. 운영은 `migrate deploy` 를 사용한다
- `migrate reset` 은 전체 데이터 삭제. 개발 환경에서만
- 스키마 변경 후에는 반드시 `prisma generate` 로 클라이언트를 재생성한다(스크립트가 실행한다)
