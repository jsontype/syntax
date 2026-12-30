---
name: dbt
description: dbt/BigQuery 모델 개발 가이드라인. 신규 모델 생성, 모델 계층 설계, 테스트 정의, 매크로 작성 시 자동으로 사용. 데이터 파이프라인 개발, SQL 변환 로직, 데이터 품질 관리에 관한 질문에서 발동.
allowed-tools: Read, Grep, Glob, Bash(uv:*, dbt:*)
---

# dbt Development Skill

이 Skill 은 BigQuery 를 대상으로 하는 dbt 프로젝트의 모델 개발·데이터 변환 파이프라인 구축 가이드라인을 제공합니다.

## Quick Start

1. 모델 계층(base/int/core/mart)을 결정
2. 적절한 디렉터리에 SQL 파일 생성
3. schema.yml 에 테스트·설명 추가
4. `dbt run` & `dbt test` 로 검증

## 아키텍처 개요

### 모델 계층

```
models/
├── base/           # 소스 1:1 정규화(Table)※EXTERNAL_QUERY 사용 시
│   ├── base_*.sql
│   └── schema/
│       └── base_*.yml
├── int/            # 중간 가공·브리지·집계(Table)
│   ├── x_*/br_*/scd_*/agg_*
│   └── schema/
├── core/           # 분석용 코어 모델(Table)
│   ├── dim/        # 디멘션 테이블
│   └── fct/        # 팩트 테이블
└── mart/           # 유스케이스 최적화(Table)
    └── wt_*/ledger_*/mart_*
```

### 데이터셋 구성(BigQuery)

```
raw_*        → 원본 데이터(dlt 등으로 수집)
base_*       → 1:1 정규화 Table
int_*        → 중간 테이블
core_*       → dim/fct 테이블
mart_*       → 유스케이스 최적화
```

### 계층 선택 플로차트

```
새 모델을 생성한다
    ↓
Q1. 소스 데이터의 1:1 정규화인가?
    → Yes: base/ (View, base_{object}.sql)
    → No: 다음으로
    ↓
Q2. 중간 가공·브리지·이력 관리인가?
    → Yes: int/ (Table, x_/br_/scd_/agg_ prefix)
    → No: 다음으로
    ↓
Q3. 분석 기반이 되는 디멘션/팩트인가?
    → Yes: core/dim/ 또는 core/fct/ (Table)
    → No: mart/ (유스케이스 최적화)
```

## 파일 구조 패턴

### 기본 구조

```
models/
├── base/
│   ├── base_account.sql
│   ├── base_contact.sql
│   ├── sources.yml           # 소스 정의
│   └── schema/
│       ├── base_account.yml  # 모델별 스키마
│       └── base_contact.yml
├── int/
│   └── schema/
├── core/
│   ├── dim/
│   │   └── schema/
│   └── fct/
│       └── schema/
└── mart/
    └── schema/
```

### 스냅숏 구조

```
snapshots/
├── README.md
└── {source}/
    ├── int_{entity}_history.sql
    └── ...
```

## 명명 규칙

### 모델 명명

| 계층 | 접두사 | 예 |
|------|----------------|-----|
| base | `base_` | base_account, base_opportunity |
| int | `x_`/`br_`/`scd_`/`agg_` | x_order_items, br_user_role, agg_daily_sales |
| core/dim | `dim_` | dim_customer, dim_product |
| core/fct | `fct_` | fct_orders, fct_revenue |
| mart | `wt_`/`ledger_`/`mart_` | wt_sales_dashboard, ledger_monthly, mart_metrics_daily |

### 컬럼 명명

```sql
-- ID 열: {entity}_id
id as account_id,
customerid as customer_id,

-- 일시 열: {action}_at / {action}_date
createddate as created_date,
systemmodstamp as system_modstamp,

-- 플래그 열: is_{state} / has_{feature}
isdeleted as is_deleted,

-- snake_case 통일
billingstreet as billing_street,
numberofemployees as number_of_employees,
```

## 자주 쓰는 커맨드

```bash
# 환경 설정
export DBT_PROFILES_DIR="$(pwd)/profiles/dev"
export DBT_TARGET=dev

# 의존 패키지 가져오기
uv run dbt deps

# 모델 실행
uv run dbt run                           # 전체 모델
uv run dbt run --select base             # base 계층만
uv run dbt run --select +dim_customer    # 상류를 포함해 실행
uv run dbt run --select dim_customer+    # 하류를 포함해 실행

# 테스트
uv run dbt test                          # 전체 테스트
uv run dbt test --select base_account    # 특정 모델

# 빌드(run + test)
uv run dbt build
uv run dbt build --select core.*

# 스냅숏
uv run dbt snapshot

# 문서
uv run dbt docs generate
uv run dbt docs serve

# 디버그·확인
uv run dbt debug                         # 접속 확인
uv run dbt compile --select model_name   # SQL 확인

# SQL 정리
uv run sqlfmt models
uv run sqlfmt models --check             # 체크만
```

## 환경 변수

| 변수명 | 필수 | 설명 |
|--------|------|------|
| `GCP_PROJECT` | Optional | BigQuery 프로젝트 ID |
| `BQ_DATASET` | Optional | 기본 데이터셋 |
| `DBT_PROFILES_DIR` | Optional | 프로파일 디렉터리 |
| `DBT_TARGET` | Optional | 타깃 이름(dev/prod/ci) |

## 테스트 설계

### 필수 테스트

```yaml
# schema.yml
models:
  - name: base_account
    columns:
      - name: account_id
        description: "거래처 ID"
        tests:
          - unique
          - not_null
      - name: owner_user_id
        description: "소유자 ID"
        tests:
          - not_null
          - relationships:
              to: ref('base_user')
              field: user_id
```

### 테스트 종류

- **unique**: 유일성
- **not_null**: 비 NULL
- **relationships**: 외래 키 관계
- **accepted_values**: 허용값 목록

## 상세 가이드라인

상세한 규약과 패턴은 아래를 참조:

- [conventions.md](conventions.md) - 전체 규약 목록
- [model-patterns.md](model-patterns.md) - 모델 구현 패턴 모음
- [macros-and-jinja.md](macros-and-jinja.md) - 매크로·Jinja 활용법
- [lessons-learned.md](lessons-learned.md) - 과거의 실패와 재발 방지책(구현 시 반드시 확인)

## 구현 체크리스트

### 신규 모델 생성 시

- [ ] 모델 계층 결정(base/int/core/mart)
- [ ] 적절한 명명 접두사 사용
- [ ] CTE 패턴으로 SQL 구성
- [ ] schema.yml 에 테스트·설명 추가
- [ ] `dbt run` 으로 모델 실행 확인
- [ ] `dbt test` 로 테스트 통과 확인
- [ ] `sqlfmt` 로 SQL 정리

### 코드 리뷰 시

- [ ] 명명 규칙 준수
- [ ] 필수 테스트(unique, not_null) 정의 완료
- [ ] 컬럼 설명 기재 완료
- [ ] 불필요한 하드코딩이 없음
- [ ] 매크로를 적절히 활용
