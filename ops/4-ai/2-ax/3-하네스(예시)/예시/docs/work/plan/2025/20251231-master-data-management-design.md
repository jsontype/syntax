# 마스터 데이터 관리 - 구현 계획

> 아키텍처와 반영 방법은 [prisma/README.md](../../prisma/README.md) 참조

---

## 구현 단계

### Step 1: Dump 스크립트 작성

DB에서 JSON을 출력하는 스크립트

**대상 파일**:
- `prisma/scripts/dump-master-data.ts` 신규

### Step 2: Cloud Run Job + Cloud Build 추가

**대상 파일**:
- `app2-gcp-infra/environments/production-entry-interview/main.tf`
- `cloudbuild/dump.yaml` 신규(app1-frontend-2)

### Step 3: GitHub Actions Workflow

GCS에서 다운로드 → PR 생성

**대상 파일**:
- `.github/workflows/sync-master-data.yml` 신규

### Step 4: Seed 읽기 측 JSON 대응(insert 대응)⚠️신중하게

기존 seed 스크립트를 JSON에서 읽는 형식으로 변경

**대상 파일**:
- `prisma/seeds/data/production-companies.json` 신규
- `prisma/seeds/data/production-jobs.json` 신규
- `prisma/seeds/production/company-job-data.ts` 변경
