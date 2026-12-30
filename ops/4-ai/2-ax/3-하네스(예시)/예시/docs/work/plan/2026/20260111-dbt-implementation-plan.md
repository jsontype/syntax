# dbt 도입 계획

## 개요

app1/app2의 BigQuery 분석 기반에 dbt를 도입하고, 기존 `bigquery/` 디렉터리의 SQL을 이전한다.

## 현황

### 리포지터리 구성
| 리포지터리 | 역할 |
|-----------|------|
| app1-frontend | Next.js 앱 + Prisma + `bigquery/`(SQL 관리) |
| app1-ai-backend | FastAPI + SQLAlchemy |
| app1-gcp-infra | app1용 Terraform |
| app2-gcp-infra | app2용 Terraform |

### 현재 BigQuery 구성(bigquery/)
```
bigquery/
├── app2/                   # EXTERNAL_QUERY용(AlloyDB에서 추출)
├── app2_reformatted/       # 중간 테이블
├── app2_analytics/         # 퍼널 분석
└── report_for_company/       # 기업용 리포트(80개 이상 파일)
```

### 데이터 흐름
```
AlloyDB → EXTERNAL_QUERY → BigQuery staging → 중간 테이블 → mart
```

---

## 결정 사항

### 1. dbt 소스 코드 배치 위치
**app1-frontend**에 배치

이유:
- 기존 `bigquery/`에서의 이전이 수월함
- 소스 코드 관리와 인프라 관리는 분리(Terraform은 gcp-infra 계열)
- profiles 전환으로 app1/app2 양쪽에 반영 가능

### 2. 디렉터리 구성
```
app1-frontend/
├── dbt/
│   ├── dbt_project.yml
│   ├── profiles.yml              # 로컬 개발용(기본값)
│   ├── selectors.yml             # 환경별 모델 선택(태그 제어)
│   ├── profiles/                 # 환경별 프로파일(CI/CD용)
│   │   ├── ci/
│   │   ├── app1-service1-prod/
│   │   ├── app1-service2-prod/
│   │   ├── app2-development/
│   │   └── app2-entry-interview-prod/
│   ├── models/
│   │   ├── base/                 # EXTERNAL_QUERY(AlloyDB에서 1:1 추출)
│   │   ├── int/                  # 중간 가공·브리지·집계
│   │   ├── core/                 # 분석 기반
│   │   │   ├── dim/              # 디멘션 테이블
│   │   │   └── fct/              # 팩트 테이블
│   │   └── mart/                 # 유스케이스 최적화
│   ├── macros/
│   ├── seeds/
│   ├── snapshots/
│   ├── tests/
│   └── Dockerfile
├── cloudbuild/
│   └── dbt.yaml                  # Cloud Build 트리거용
└── bigquery/                     # 이전 후 삭제
```

### 3. 반영 방법
**Cloud Build → Artifact Registry → Cloud Scheduler → Cloud Run Job**

```
① 소스 코드 갱신
   dbt/models/*.sql 편집 → git push → main 머지
                    ↓
② Cloud Build (cloudbuild/dbt.yaml)
   - dbt Docker 이미지 빌드
   - Artifact Registry에 push
                    ↓
③ Cloud Scheduler(각 환경에서 정기 실행: 매일 06:00 JST)
   - app1-service1-prod
   - app1-service2-prod
   - app2-development
   - app2-entry-interview-prod
                    ↓
④ Cloud Run Job
   - dbt run --profiles-dir /app/dbt/profiles/{환경} --target {환경}
                    ↓
⑤ BigQuery에 반영
```

### 4. EXTERNAL_QUERY 관리
dbt의 staging 모델로 정의:

```sql
-- dbt/models/staging/stg_users.sql
{{ config(materialized='table') }}

SELECT *
FROM EXTERNAL_QUERY(
  '{{ var("alloydb_connection") }}',
  'SELECT * FROM users WHERE updated_at > CURRENT_TIMESTAMP - INTERVAL ''2 hours'''
)
```

### 5. app1/app2 환경 전환
`profiles.yml`과 환경 변수로 전환:

```yaml
# profiles/app2-prod/profiles.yml
app1_dbt:
  target: app2-prod
  outputs:
    app2-prod:
      type: bigquery
      method: oauth
      project: "{{ env_var('GCP_PROJECT') }}"
      dataset: "{{ env_var('BQ_DATASET') }}"
      location: asia-northeast1
```

### 6. 인프라 설정(Terraform)
gcp-infra 계열 리포지터리에서 관리:
- Cloud Run Job 정의
- Cloud Scheduler 정의
- Artifact Registry
- Service Account / IAM

---

## 구현 단계

### Phase 1: 기반 구축
- [x] dbt/ 디렉터리 구조 작성
- [x] dbt_project.yml 설정
- [x] profiles/ 설정(4개 환경)
  - [x] app2-development
  - [x] app1-service1-prod
  - [x] app1-service2-prod
  - [x] app2-entry-interview-prod
- [x] Dockerfile 작성
- [ ] packages.yml(dbt_utils 등)

### Phase 2: 모델 이전
- [x] base 계층:
  - [x] base_users
  - [x] base_companies
  - [x] base_jobs
  - [x] base_interview_sessions
  - [x] base_feedback_reports
  - [x] base_session_evaluations
- [x] int 계층:
  - [x] agg_user_interview_counts(사용자별 면접 횟수 집계)
  - [x] agg_user_interview_counts_by_job(사용자×채용 공고별 면접 횟수 집계)
  - [x] x_session_evaluations_pivoted(세션 레벨 평가 집계)
- [x] core 계층:
  - [x] dim_users(사용자 디멘션 + 면접 통계)
  - [x] fct_interviews(면접 팩트 + 평가 정보 통합)
- [x] mart 계층:
  - [x] mart_metrics_daily(일별 지표 집계)
  - [x] mart_metrics_weekly(주별 지표 집계)
  - [x] mart_metrics_monthly(월별 지표 집계)

### Phase 3: CI/CD 구축
- [x] cloudbuild/dbt.yaml 작성(GitHub Actions에서 Cloud Build로 변경)
- [x] Dockerfile 작성
- [x] Cloud Build 트리거 설정(Terraform)
  - [x] app1-gcp-infra: production-service1, production-service2
  - [x] app2-gcp-infra: development, production-entry-interview
- [x] Cloud Run Job 설정(Terraform)
  - [x] run-job-dbt 모듈 작성
  - [x] 각 환경의 setup_dbt.tf에 추가
- [x] Cloud Scheduler 설정(Terraform)
  - [x] run-job-scheduler 모듈 작성
  - [x] 매일 06:00 JST에 실행
- [x] IAM 권한 추가
  - [x] roles/bigquery.jobUser
  - [x] roles/bigquery.dataEditor
  - [x] roles/bigquery.connectionUser
- [x] 환경 변수 설정
  - [x] BQ_CONNECTION_ID(EXTERNAL_QUERY용)

**PR:**
- app1-gcp-infra: https://github.com/company1/app1-gcp-infra/pull/291
- app2-gcp-infra: https://github.com/company1/app2-gcp-infra/pull/540

### Phase 4: 검증·이전
- [x] dev 환경에서 테스트(app2-development)
  - [x] Cloud Run Job 실행 성공
  - [x] BigQuery에 데이터셋 생성 확인
    - app2_development_base
    - app2_development_int
    - app2_development_core
    - app2_development_mart
- [ ] 운영 환경 테스트
  - [ ] app1-service1-prod
  - [ ] app1-service2-prod
  - [ ] app2-entry-interview-prod
- [ ] 기존 bigquery/ 디렉터리 삭제
- [ ] 기존 Scheduled Query 중지

**추가 PR:**
- app1-frontend: https://github.com/company1/app1-frontend/pull/2486 (dataset명 수정)

---

## 확인 완료 사항
- [x] dbt 배치 위치: app1-frontend
- [x] 인프라와 소스 코드는 분리
- [x] app1/app2 양쪽에서 재사용(profiles로 전환)
- [x] EXTERNAL_QUERY는 dbt로 관리
- [x] 반영 방법: Cloud Scheduler(Workflows는 사용하지 않음)
- [x] bigquery/는 dbt로 완전히 이전한 뒤 삭제

## 참고
- company1-salesops-platform: dbt + dlt + Terraform 통합 리포지터리
- 기존 bigquery/의 SQL: 80개 이상 파일
