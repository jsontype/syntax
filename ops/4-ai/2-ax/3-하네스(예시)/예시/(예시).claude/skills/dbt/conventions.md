# dbt Development Conventions

이 문서는 dbt/BigQuery 프로젝트 개발의 상세 규약을 정의합니다.

## 1. 디렉터리 구조 규약

### 1.1 프로젝트 구조

```
dbt/
├── dbt_project.yml        # 프로젝트 설정
├── packages.yml           # 외부 패키지 정의
├── profiles/              # 접속 프로파일
│   ├── {env}-dev/
│   │   └── profiles.yml
│   └── {env}-prod/
│       └── profiles.yml
├── models/
│   ├── base/              # 소스 1:1 정규화(EXTERNAL_QUERY)
│   ├── int/               # 중간 가공
│   ├── core/              # 분석 기반
│   │   ├── dim/
│   │   └── fct/
│   └── mart/              # 유스케이스 최적화
├── macros/                # 커스텀 매크로
├── snapshots/             # SCD 관리
├── tests/                 # 커스텀 테스트
└── Dockerfile             # Cloud Run Job 용
```

### 1.2 모델 계층과 책임

| 계층 | 책임 | 머티리얼라이제이션 | 데이터셋 |
|------|------|------------------------|--------------|
| base | 소스의 1:1 정규화, 명명 통일 | table | base_* |
| int | 중간 가공, 브리지, 집계 | table | int_* |
| core/dim | 분석용 디멘션 | table | core_* |
| core/fct | 그레인이 확정된 팩트 | table | core_* |
| mart | 유스케이스 최적화 | table | mart_* |

### 1.3 스키마 파일 배치

```
models/base/
├── base_account.sql
├── base_contact.sql
├── sources.yml              # 소스 정의(계층별 1개)
└── schema/                  # 모델별 스키마
    ├── base_account.yml
    └── base_contact.yml
```

**원칙**: 모델 SQL 과 같은 디렉터리 아래에 `schema/` 를 만들고 `{model}.yml` 을 1:1 로 배치

## 2. 명명 규약

### 2.1 모델 명명

```
# 계층 접두사
base_{object}           # base_account, base_opportunity
x_{entity}              # 가공·변환 (x_order_items)
br_{entity1}_{entity2}  # 브리지 (br_user_role)
scd_{entity}            # SCD 이력 (scd_customer)
agg_{granularity}_{entity} # 집계 (agg_daily_sales)
dim_{entity}            # 디멘션 (dim_customer)
fct_{event}             # 팩트 (fct_orders)
wt_{usecase}            # 와이드 테이블 (wt_sales_dashboard)
ledger_{period}         # 대장 (ledger_monthly)
mart_{metrics}          # 메트릭 집계 (mart_metrics_daily)
```

### 2.2 컬럼 명명

```sql
-- 기본 키: {entity}_id
id as account_id,
customerid as customer_id,

-- 외래 키: {referenced_entity}_id
ownerid as owner_user_id,
parentid as parent_account_id,

-- 일시: {action}_at / {action}_date
createddate as created_date,
lastmodifieddate as last_modified_date,
systemmodstamp as system_modstamp,

-- 불리언: is_{state} / has_{feature} / can_{action}
isdeleted as is_deleted,
isactive as is_active,

-- 금액: {metric}_amount / {metric}_dollars
order_total as order_total_amount,
subtotal / 100.0 as subtotal_dollars,  -- 센트→달러 변환

-- 카운트: {entity}_count / number_of_{entity}
numberofemployees as number_of_employees,

-- 텍스트: {entity}_{attribute}
name as account_name,
description as account_description,
```

### 2.3 파일 명명

```
# 모델
{prefix}_{entity}.sql

# 스키마
schema/{model_name}.yml

# 매크로
{category}_{function}.sql  # sf_utils.sql, date_helpers.sql

# 스냅숏
int_{entity}_history.sql
```

## 3. SQL 작성 규약

### 3.1 CTE 패턴

```sql
-- models/base/base_account.sql

-- 1. 소스 참조 CTE
with src as (
    select * from {{ source("raw_salesforce", "Account") }}
)

-- 2. 변환 로직
select
    id as account_id,
    isdeleted as is_deleted,
    name as account_name,
    type as account_type,
    ownerid as owner_user_id,
    createddate as created_date,
    lastmodifieddate as last_modified_date,
    systemmodstamp as system_modstamp
from src
```

### 3.2 여러 CTE 구성

```sql
-- models/core/fct/fct_orders.sql

with orders as (
    select * from {{ ref('base_orders') }}
),

items as (
    select * from {{ ref('base_items') }}
),

order_items_agg as (
    select
        order_id,
        count(distinct product_sku) as product_count,
        sum(item_amount) as items_total
    from items
    group by order_id
),

final as (
    select
        orders.order_id,
        orders.customer_id,
        orders.ordered_at,
        orders.order_total,
        coalesce(order_items_agg.product_count, 0) as product_count,
        coalesce(order_items_agg.items_total, 0) as items_total
    from orders
    left join order_items_agg using (order_id)
)

select * from final
```

### 3.3 SELECT 문 스타일

```sql
-- OK: 쉼표는 행 맨 앞
select
    account_id,
    account_name,
    created_date,
    owner_user_id
from src

-- OK: 긴 CASE 문은 줄바꿈
select
    order_id,
    case
        when status = 'completed' then 'Closed'
        when status = 'pending' then 'Open'
        else 'Unknown'
    end as order_status
from orders

-- OK: 계산식에는 주석
select
    order_id,
    -- 센트에서 달러로 변환
    subtotal / 100.0 as subtotal_dollars,
    tax_paid / 100.0 as tax_paid_dollars,
    order_total / 100.0 as order_total_dollars
from orders
```

### 3.4 JOIN 규약

```sql
-- OK: 명시적인 JOIN 조건
from orders o
left join customers c on o.customer_id = c.customer_id

-- OK: USING 절(같은 이름의 컬럼인 경우)
from orders
left join order_items using (order_id)

-- NG: 암묵적 JOIN
from orders o, customers c
where o.customer_id = c.customer_id
```

## 4. schema.yml 규약

### 4.1 기본 구조

```yaml
version: 2

models:
  - name: base_account
    description: "거래처 기본 정보. Salesforce Account 오브젝트의 1:1 정규화"
    columns:
      - name: account_id
        description: "거래처의 고유 식별자"
        tests:
          - unique
          - not_null
      - name: owner_user_id
        description: "거래처 소유자의 사용자 ID"
        tests:
          - not_null
          - relationships:
              to: ref('base_user')
              field: user_id
```

### 4.2 필수 테스트

| 컬럼 종류 | 필수 테스트 |
|------------|------------|
| 기본 키 | unique, not_null |
| 외래 키 | not_null, relationships |
| 필수 필드 | not_null |
| 열거형 | accepted_values |

### 4.3 테스트 정의 패턴

```yaml
columns:
  # 기본 키
  - name: order_id
    tests:
      - unique
      - not_null

  # 외래 키
  - name: customer_id
    tests:
      - not_null
      - relationships:
          to: ref('dim_customer')
          field: customer_id

  # 열거형
  - name: order_status
    tests:
      - accepted_values:
          values: ['pending', 'completed', 'cancelled']

  # 커스텀 테스트
  - name: order_total
    tests:
      - not_null
      - dbt_expectations.expect_column_values_to_be_between:
          min_value: 0
          max_value: 1000000
```

## 5. dbt_project.yml 규약

### 5.1 모델 설정

```yaml
models:
  project_name:
    +materialized: table
    +persist_docs:
      relation: true
      columns: true
    base:
      +materialized: table  # EXTERNAL_QUERY 사용 시에는 table 이 최적
    int:
      +materialized: table
      +schema: int_*
    core:
      +materialized: table
      +schema: core_*
      dim:
        # 부모의 schema 를 상속
      fct:
        # 부모의 schema 를 상속
    mart:
      +materialized: table
      +schema: mart_*
```

### 5.2 변수 정의

```yaml
vars:
  source_dataset: "raw_salesforce"
  timezone: "Asia/Tokyo"
```

## 6. 소스 정의 규약

### 6.1 sources.yml

```yaml
version: 2

sources:
  - name: raw_salesforce
    description: "Salesforce 의 원본 데이터"
    database: "{{ env_var('GCP_PROJECT') }}"
    schema: "{{ var('source_dataset') }}"

    freshness:
      warn_after: {count: 6, period: hour}
      error_after: {count: 24, period: hour}

    tables:
      - name: Account
        description: "거래처 오브젝트"
        columns:
          - name: id
            tests:
              - unique
              - not_null
```

## 7. 매크로 작성 규약

### 7.1 명명과 배치

```
macros/
├── {category}_utils.sql    # 카테고리별 유틸리티
├── generate_schema_name.sql # 스키마명 생성(필수)
└── tests/                   # 커스텀 테스트 매크로
    └── test_{name}.sql
```

### 7.2 매크로 정의 패턴

```sql
{% macro sf_bool(expr) -%}
  -- Salesforce 의 혼재된 진릿값을 BOOLEAN 으로 변환
  SAFE_CAST(
    CASE
      WHEN {{ expr }} IS NULL THEN NULL
      WHEN LOWER(CAST({{ expr }} AS STRING)) IN ('true','t','1','y','yes') THEN TRUE
      WHEN LOWER(CAST({{ expr }} AS STRING)) IN ('false','f','0','n','no') THEN FALSE
      ELSE NULL
    END AS BOOL
  )
{%- endmacro %}
```

## 8. 커밋 규약

### 8.1 커밋 대상 외

```
# .gitignore
target/          # 생성물
logs/            # 로그
dbt_packages/    # 외부 패키지
.user.yml        # 사용자 고유 설정
```

### 8.2 리뷰 체크리스트

- [ ] 명명 규칙 준수
- [ ] 필수 테스트 정의 완료
- [ ] 컬럼 설명 기재 완료
- [ ] SQL 정리 완료(sqlfmt)
- [ ] 불필요한 하드코딩이 없음
- [ ] PII/시크릿이 포함되어 있지 않음

## 관련 문서

- [SKILL.md](SKILL.md) - 스킬 개요
- [model-patterns.md](model-patterns.md) - 모델 구현 패턴 모음
- [macros-and-jinja.md](macros-and-jinja.md) - 매크로·Jinja 활용법
