# Macros and Jinja in dbt

이 문서는 dbt 에서 Jinja 템플릿과 매크로를 활용하는 방법을 설명한다.

## 1. Jinja 템플릿 기초

### 1.1 기본 문법

```sql
-- 변수 삽입
{{ variable }}

-- 제어 구문
{% if condition %} ... {% endif %}

-- 주석
{# This is a comment #}
```

### 1.2 내장 함수

```sql
-- 모델 참조
{{ ref('model_name') }}

-- 소스 참조
{{ source('source_name', 'table_name') }}

-- 설정
{{ config(materialized='table') }}

-- 현재 모델(인크리멘털용)
{{ this }}

-- 타깃 정보
{{ target.name }}      -- dev, prod, ci
{{ target.schema }}
{{ target.database }}
{{ target.type }}      -- bigquery, snowflake, etc.
```

## 2. 제어 구문

### 2.1 조건 분기

```sql
-- 기본적인 if-else
{% if target.name == 'dev' %}
    select * from {{ ref('stg_orders') }} limit 100
{% elif target.name == 'qa' %}
    select * from {{ ref('stg_orders') }} limit 1000
{% else %}
    select * from {{ ref('stg_orders') }}
{% endif %}

-- 인크리멘털 판정
{% if is_incremental() %}
where updated_at > (select max(updated_at) from {{ this }})
{% endif %}
```

### 2.2 루프

```sql
-- 기본적인 for 루프
select
    store_id,
    {% for product_type in ['jaffle', 'beverage', 'snack'] %}
    count(case when type = '{{ product_type }}' then 1 end) as {{ product_type }}_count
    {% if not loop.last %},{% endif %}
    {% endfor %}
from orders
group by store_id

-- 루프 변수 활용
{% for col in ['name', 'email', 'phone'] %}
    {{ col }}{% if not loop.last %},{% endif %}
    -- loop.index: 1부터 시작하는 인덱스
    -- loop.index0: 0부터 시작하는 인덱스
    -- loop.first: 첫 번째 요소인지 여부
    -- loop.last: 마지막 요소인지 여부
{% endfor %}
```

### 2.3 변수 설정

```sql
-- 변수 설정
{% set payment_methods = ['credit_card', 'bank_transfer', 'cash'] %}

-- 변수를 사용한 루프
{% for method in payment_methods %}
    sum(case when payment_method = '{{ method }}' then amount end) as {{ method }}_amount
    {% if not loop.last %},{% endif %}
{% endfor %}

-- 쿼리 결과를 변수에 저장
{% set results = run_query("select distinct status from orders") %}
{% if execute %}
    {% set statuses = results.columns[0].values() %}
{% endif %}
```

## 3. 매크로 정의

### 3.1 기본 패턴

```sql
-- macros/utils.sql

{% macro cents_to_dollars(column_name) %}
    ({{ column_name }} / 100.0)
{% endmacro %}

-- 사용 예
select
    order_id,
    {{ cents_to_dollars('subtotal') }} as subtotal_dollars,
    {{ cents_to_dollars('tax') }} as tax_dollars
from orders
```

### 3.2 인자가 있는 매크로

```sql
-- macros/limit_in_dev.sql

{% macro limit_data_in_dev(column_name, days=30) %}
    {% if target.name == 'dev' %}
        where {{ column_name }} >= date_sub(current_date(), interval {{ days }} day)
    {% endif %}
{% endmacro %}

-- 사용 예
select * from {{ ref('fct_orders') }}
{{ limit_data_in_dev('ordered_at', 7) }}
```

### 3.3 반환값이 있는 매크로

```sql
-- macros/get_values.sql

{% macro get_product_types() %}
    {% set types = ['jaffle', 'beverage', 'snack'] %}
    {{ return(types) }}
{% endmacro %}

-- 사용 예
{% for type in get_product_types() %}
    ...
{% endfor %}
```

## 4. BigQuery 용 매크로

### 4.1 불리언 값 변환

```sql
-- macros/sf_utils.sql

{% macro sf_bool(expr) -%}
  -- Salesforce 의 진리값/문자열/숫자 혼재를 BOOLEAN 으로 변환
  SAFE_CAST(
    CASE
      WHEN {{ expr }} IS NULL THEN NULL
      WHEN LOWER(CAST({{ expr }} AS STRING)) IN ('true','t','1','y','yes') THEN TRUE
      WHEN LOWER(CAST({{ expr }} AS STRING)) IN ('false','f','0','n','no') THEN FALSE
      ELSE NULL
    END AS BOOL
  )
{%- endmacro %}

-- 사용 예
select
    account_id,
    {{ sf_bool('isdeleted') }} as is_deleted,
    {{ sf_bool('isactive') }} as is_active
from {{ source('raw_salesforce', 'Account') }}
```

### 4.2 타임스탬프 변환

```sql
-- macros/sf_utils.sql

{% macro sf_ts(expr) -%}
  -- 타임스탬프를 타임존 변환
  TIMESTAMP(
    DATETIME(
      SAFE_CAST({{ expr }} AS TIMESTAMP),
      "{{ var('sf_timezone', 'Asia/Tokyo') }}"
    )
  )
{%- endmacro %}

-- 사용 예
select
    account_id,
    {{ sf_ts('createddate') }} as created_at
from {{ source('raw_salesforce', 'Account') }}
```

### 4.3 서로게이트 키 생성

```sql
-- macros/sf_utils.sql

{% macro skey(cols) -%}
  -- 여러 컬럼으로 서로게이트 키 생성
  TO_HEX(SHA256(CONCAT_WS('||', {{ cols | join(', ') }})))
{%- endmacro %}

-- 사용 예
select
    {{ skey(['customer_id', 'order_date']) }} as surrogate_key,
    customer_id,
    order_date
from orders
```

### 4.4 날짜 조작

```sql
-- macros/date_utils.sql

{% macro dateadd_bq(datepart, interval, from_date) %}
    DATE_ADD({{ from_date }}, INTERVAL {{ interval }} {{ datepart }})
{% endmacro %}

{% macro datediff_bq(datepart, start_date, end_date) %}
    DATE_DIFF({{ end_date }}, {{ start_date }}, {{ datepart }})
{% endmacro %}

-- 사용 예
select
    order_date,
    {{ dateadd_bq('day', 7, 'order_date') }} as week_later,
    {{ datediff_bq('day', 'order_date', 'ship_date') }} as days_to_ship
from orders
```

## 5. 피벗 매크로

```sql
-- macros/pivot.sql

{% macro pivot(column_name, values, agg_func='count', agg_column='*', prefix='') %}
    {% for value in values %}
        {{ agg_func }}(
            case when {{ column_name }} = '{{ value }}'
            then {{ agg_column }}
            end
        ) as {{ prefix }}{{ value | replace(' ', '_') | lower }}
        {%- if not loop.last %},{% endif %}
    {% endfor %}
{% endmacro %}

-- 사용 예
select
    store_id,
    {{ pivot('product_type', ['jaffle', 'beverage'], 'sum', 'amount', 'total_') }}
from order_items
group by store_id

-- 생성되는 SQL
-- select
--     store_id,
--     sum(case when product_type = 'jaffle' then amount end) as total_jaffle,
--     sum(case when product_type = 'beverage' then amount end) as total_beverage
-- from order_items
-- group by store_id
```

## 6. 커스텀 테스트 매크로

```sql
-- macros/tests/test_has_related_records.sql

{% macro test_has_related_records(model, column_name, related_model, related_column) %}

with main_records as (
    select {{ column_name }} as id
    from {{ model }}
),

related_records as (
    select distinct {{ related_column }} as id
    from {{ related_model }}
),

missing_relations as (
    select m.id
    from main_records m
    left join related_records r on m.id = r.id
    where r.id is null
)

select * from missing_relations

{% endmacro %}

-- schema.yml 에서의 사용
-- tests:
--   - has_related_records:
--       column_name: order_id
--       related_model: ref('order_items')
--       related_column: order_id
```

## 7. 스키마 이름 생성

```sql
-- macros/generate_schema_name.sql

{% macro generate_schema_name(custom_schema_name, node) -%}
    {%- set default_schema = target.schema -%}

    {%- if target.name == 'prod' -%}
        {# 운영 환경: 커스텀 스키마를 그대로 사용 #}
        {{ custom_schema_name | trim if custom_schema_name else default_schema }}
    {%- else -%}
        {# 개발 환경: 기본 스키마를 사용 #}
        {{ default_schema }}
    {%- endif -%}
{%- endmacro %}
```

## 8. dbt_utils 패키지

### 8.1 설치

```yaml
# packages.yml
packages:
  - package: dbt-labs/dbt_utils
    version: 1.3.0
```

```bash
uv run dbt deps
```

### 8.2 자주 쓰는 함수

```sql
-- 날짜 차이
{{ dbt_utils.datediff('start_date', 'end_date', 'day') }}

-- 서로게이트 키
{{ dbt_utils.generate_surrogate_key(['customer_id', 'order_date']) }}

-- 피벗
{{ dbt_utils.pivot(
    'status',
    dbt_utils.get_column_values(ref('orders'), 'status'),
    agg='count',
    then_value=1
) }}

-- 복합 유니크 테스트
-- schema.yml
tests:
  - dbt_utils.unique_combination_of_columns:
      combination_of_columns:
        - customer_id
        - order_date
```

## 9. 디버깅

### 9.1 로그 출력

```sql
{% macro debug_example(table_name) %}
    {{ log("Processing table: " ~ table_name, info=True) }}

    {% set query %}
        select count(*) as cnt from {{ table_name }}
    {% endset %}

    {% set results = run_query(query) %}
    {% if execute %}
        {% set row_count = results.columns[0].values()[0] %}
        {{ log("Row count: " ~ row_count, info=True) }}
    {% endif %}

    select * from {{ table_name }}
{% endmacro %}
```

### 9.2 컴파일 확인

```bash
# 매크로가 어떤 SQL 로 전개되는지 확인
uv run dbt compile --select model_name

# 결과 표시
cat target/compiled/project_name/models/path/model_name.sql
```

## 10. 베스트 프랙티스

### 10.1 매크로 설계 원칙

1. **단일 책임**: 매크로 하나는 기능 하나만
2. **재사용성**: 프로젝트를 횡단해 쓸 수 있는 범용적인 설계
3. **문서**: 매크로 안에 주석으로 설명 기재
4. **테스트 가능**: 가능한 한 테스트할 수 있는 형태로 설계

### 10.2 명명 규칙

```
{category}_{function}.sql

# 예
sf_utils.sql        # Salesforce 관련
date_helpers.sql    # 날짜 조작
test_*.sql          # 커스텀 테스트
```

### 10.3 피해야 할 패턴

```sql
-- NG: 하드코딩한 값
{% macro get_tax_rate() %}
    0.08
{% endmacro %}

-- OK: 변수로 정의
{% macro get_tax_rate() %}
    {{ var('tax_rate', 0.08) }}
{% endmacro %}

-- NG: 지나치게 복잡한 로직
{% macro do_everything(a, b, c, d, e, f) %}
    -- 100줄짜리 로직...
{% endmacro %}

-- OK: 분할해 작은 매크로로
{% macro step_one(a, b) %} ... {% endmacro %}
{% macro step_two(c, d) %} ... {% endmacro %}
```

## 관련 문서

- [SKILL.md](SKILL.md) - 스킬 개요
- [conventions.md](conventions.md) - 전체 규약 목록
- [model-patterns.md](model-patterns.md) - 모델 구현 패턴 모음
