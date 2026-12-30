# dbt Model Patterns

이 문서는 dbt 모델 구현의 구체적인 패턴과 예시를 제공한다.

## 1. Base 모델 패턴

### 1.1 기본 구조

소스 데이터를 1:1 정규화하는 View 모델.

```sql
-- models/base/base_account.sql

with src as (
    select * from {{ source("raw_salesforce", "Account") }}
)

select
    -- 기본 키
    id as account_id,

    -- 시스템 컬럼
    isdeleted as is_deleted,
    createddate as created_date,
    createdbyid as created_by_user_id,
    lastmodifieddate as last_modified_date,
    lastmodifiedbyid as last_modified_by_user_id,
    systemmodstamp as system_modstamp,

    -- 업무 열
    name as account_name,
    type as account_type,
    parentid as parent_account_id,
    ownerid as owner_user_id,
    industry as industry,
    numberofemployees as number_of_employees,
    website as website,
    phone as phone
from src
```

### 1.2 스키마 정의

```yaml
# models/base/schema/base_account.yml
version: 2

models:
  - name: base_account
    description: "거래처 기본 정보. Salesforce Account 객체의 1:1 정규화"
    columns:
      - name: account_id
        description: "거래처 고유 식별자"
        tests:
          - unique
          - not_null
      - name: is_deleted
        description: "삭제 플래그"
      - name: account_name
        description: "거래처명"
        tests:
          - not_null
      - name: owner_user_id
        description: "소유자 사용자 ID"
        tests:
          - not_null
          - relationships:
              to: ref('base_user')
              field: user_id
```

### 1.3 금액 변환 패턴

```sql
-- 전 단위(1/100)에서 달러/엔 단위로 변환
select
    id as order_id,
    subtotal / 100.0 as subtotal_dollars,
    tax_paid / 100.0 as tax_paid_dollars,
    order_total / 100.0 as order_total_dollars
from {{ source("raw_data", "orders") }}
```

## 2. Int 모델 패턴

### 2.1 정형 모델 (x_)

여러 테이블의 조인과 변환 로직.

```sql
-- models/int/x_order_items.sql

{{
    config(
        materialized='table'
    )
}}

with orders as (
    select * from {{ ref('base_orders') }}
),

items as (
    select * from {{ ref('base_items') }}
),

products as (
    select * from {{ ref('base_products') }}
),

final as (
    select
        items.item_id,
        items.order_id,
        orders.customer_id,
        orders.ordered_at,
        items.product_sku,
        products.product_name,
        products.product_type,
        products.price_dollars as unit_price,
        items.quantity,
        items.quantity * products.price_dollars as line_total
    from items
    inner join orders using (order_id)
    inner join products on items.product_sku = products.product_sku
)

select * from final
```

### 2.2 브리지 모델 (br_)

다대다 관계를 해소하는 브리지 테이블.

```sql
-- models/int/br_user_role.sql

{{
    config(
        materialized='table'
    )
}}

with user_roles as (
    select * from {{ ref('base_user_role_assignment') }}
),

users as (
    select * from {{ ref('base_user') }}
),

roles as (
    select * from {{ ref('base_role') }}
),

final as (
    select
        user_roles.assignment_id,
        user_roles.user_id,
        users.user_name,
        user_roles.role_id,
        roles.role_name,
        user_roles.assigned_at,
        user_roles.expires_at,
        user_roles.is_active
    from user_roles
    inner join users using (user_id)
    inner join roles using (role_id)
)

select * from final
```

### 2.3 집계 모델 (agg_)

사전 집계 테이블.

```sql
-- models/int/agg_daily_sales.sql

{{
    config(
        materialized='table'
    )
}}

with orders as (
    select * from {{ ref('fct_orders') }}
),

daily_agg as (
    select
        date(ordered_at) as order_date,
        store_id,
        count(*) as order_count,
        count(distinct customer_id) as unique_customers,
        sum(order_total) as total_revenue,
        avg(order_total) as avg_order_value
    from orders
    group by 1, 2
)

select * from daily_agg
```

## 3. Core 모델 패턴

### 3.1 디멘션 모델 (dim_)

분석용 디멘션 테이블. 컨트랙트 필수.

```sql
-- models/core/dim/dim_customer.sql

{{
    config(
        materialized='table',
        contract={'enforced': true}
    )
}}

with customers as (
    select * from {{ ref('base_customers') }}
),

orders as (
    select * from {{ ref('fct_orders') }}
),

customer_metrics as (
    select
        customer_id,
        count(*) as order_count,
        sum(order_total) as lifetime_value,
        min(ordered_at) as first_order_at,
        max(ordered_at) as last_order_at
    from orders
    group by customer_id
),

final as (
    select
        customers.customer_id,
        customers.customer_name,
        customers.email,
        customers.created_at as customer_since,
        coalesce(customer_metrics.order_count, 0) as order_count,
        coalesce(customer_metrics.lifetime_value, 0) as lifetime_value,
        customer_metrics.first_order_at,
        customer_metrics.last_order_at,
        case
            when customer_metrics.order_count >= 10 then 'VIP'
            when customer_metrics.order_count >= 5 then 'Regular'
            when customer_metrics.order_count >= 1 then 'New'
            else 'Prospect'
        end as customer_tier
    from customers
    left join customer_metrics using (customer_id)
)

select * from final
```

### 3.2 팩트 모델 (fct_)

입도를 확정한 팩트 테이블.

```sql
-- models/core/fct/fct_orders.sql

{{
    config(
        materialized='table',
        contract={'enforced': true}
    )
}}

with orders as (
    select * from {{ ref('base_orders') }}
),

order_items as (
    select
        order_id,
        count(*) as item_count,
        count(distinct product_sku) as unique_products,
        sum(line_total) as items_total
    from {{ ref('x_order_items') }}
    group by order_id
),

final as (
    select
        -- 키
        orders.order_id,
        orders.customer_id,
        orders.store_id,

        -- 일시
        orders.ordered_at,
        date(orders.ordered_at) as order_date,

        -- 메트릭
        orders.subtotal_dollars,
        orders.tax_paid_dollars,
        orders.order_total_dollars,
        coalesce(order_items.item_count, 0) as item_count,
        coalesce(order_items.unique_products, 0) as unique_products
    from orders
    left join order_items using (order_id)
)

select * from final
```

## 4. Mart 모델 패턴

### 4.1 와이드 테이블 (wt_)

대시보드용 비정규화 테이블.

```sql
-- models/mart/wt_sales_dashboard.sql

{{
    config(
        materialized='table'
    )
}}

with orders as (
    select * from {{ ref('fct_orders') }}
),

customers as (
    select * from {{ ref('dim_customer') }}
),

stores as (
    select * from {{ ref('dim_store') }}
),

final as (
    select
        -- 주문 정보
        orders.order_id,
        orders.order_date,
        orders.ordered_at,

        -- 고객 정보(비정규화)
        orders.customer_id,
        customers.customer_name,
        customers.customer_tier,
        customers.lifetime_value as customer_ltv,

        -- 점포 정보(비정규화)
        orders.store_id,
        stores.store_name,
        stores.region,

        -- 메트릭
        orders.order_total_dollars,
        orders.item_count
    from orders
    left join customers using (customer_id)
    left join stores using (store_id)
)

select * from final
```

## 5. 인크리멘털 모델

### 5.1 기본 패턴

```sql
-- models/core/fct/fct_events.sql

{{
    config(
        materialized='incremental',
        unique_key='event_id',
        on_schema_change='append_new_columns'
    )
}}

with events as (
    select * from {{ ref('base_events') }}
    {% if is_incremental() %}
    where event_timestamp > (select max(event_timestamp) from {{ this }})
    {% endif %}
)

select
    event_id,
    user_id,
    event_type,
    event_timestamp,
    event_properties
from events
```

### 5.2 머지 전략

```sql
{{
    config(
        materialized='incremental',
        unique_key='order_id',
        incremental_strategy='merge',
        merge_update_columns=['status', 'updated_at']
    )
}}

with orders as (
    select * from {{ ref('base_orders') }}
    {% if is_incremental() %}
    where updated_at > (select max(updated_at) from {{ this }})
    {% endif %}
)

select * from orders
```

## 6. 스냅샷 패턴

### 6.1 Timestamp 전략

```sql
-- snapshots/salesforce/int_account_history.sql

{% snapshot int_account_history %}

{{
    config(
        strategy="timestamp",
        unique_key="account_id",
        updated_at="system_modstamp",
        invalidate_hard_deletes=true
    )
}}

select
    account_id,
    account_name,
    account_type,
    owner_user_id,
    is_deleted,
    system_modstamp
from {{ ref("base_account") }}

{% endsnapshot %}
```

### 6.2 Check 전략

```sql
-- snapshots/salesforce/int_opportunity_history.sql

{% snapshot int_opportunity_history %}

{{
    config(
        strategy="check",
        unique_key="opportunity_id",
        check_cols=["stage", "amount", "close_date"]
    )
}}

select
    opportunity_id,
    opportunity_name,
    stage,
    amount,
    close_date,
    owner_user_id
from {{ ref("base_opportunity") }}

{% endsnapshot %}
```

### 6.3 스냅샷 활용 쿼리

```sql
-- 특정 시점의 데이터를 조회
select *
from {{ ref('int_account_history') }}
where dbt_valid_from <= '2024-01-01'
  and (dbt_valid_to > '2024-01-01' or dbt_valid_to is null)

-- 변경 이력 추적
select
    account_id,
    account_name,
    dbt_valid_from as valid_from,
    coalesce(dbt_valid_to, current_timestamp()) as valid_to
from {{ ref('int_account_history') }}
order by account_id, dbt_valid_from
```

## 7. 소스 정의 패턴

### 7.1 기본 패턴

```yaml
# models/base/sources.yml
version: 2

sources:
  - name: raw_salesforce
    description: "Salesforce 의 원시 데이터(dlt 로 적재)"
    database: "{{ env_var('GCP_PROJECT', 'my-project') }}"
    schema: "{{ var('source_dataset', 'raw_salesforce') }}"

    freshness:
      warn_after: {count: 6, period: hour}
      error_after: {count: 24, period: hour}

    loaded_at_field: _dlt_load_time

    tables:
      - name: Account
        description: "거래처 객체"
        identifier: account  # 실제 테이블명이 다른 경우
        columns:
          - name: id
            description: "Salesforce ID"
            tests:
              - unique
              - not_null

      - name: Contact
        description: "거래처 담당자 객체"
```

## 8. 테스트 패턴

### 8.1 커스텀 테스트

```sql
-- tests/assert_order_has_items.sql

with orders as (
    select order_id from {{ ref('fct_orders') }}
),

order_items as (
    select distinct order_id from {{ ref('x_order_items') }}
),

orders_without_items as (
    select o.order_id
    from orders o
    left join order_items oi using (order_id)
    where oi.order_id is null
)

select * from orders_without_items
```

### 8.2 dbt_expectations 활용

```yaml
columns:
  - name: email
    tests:
      - dbt_expectations.expect_column_values_to_match_regex:
          regex: '^[a-zA-Z0-9_.+-]+@[a-zA-Z0-9-]+\.[a-zA-Z0-9-.]+$'

  - name: order_total
    tests:
      - dbt_expectations.expect_column_values_to_be_between:
          min_value: 0
          max_value: 10000000
```

## 관련 문서

- [SKILL.md](SKILL.md) - 스킬 개요
- [conventions.md](conventions.md) - 전체 규약 목록
- [macros-and-jinja.md](macros-and-jinja.md) - 매크로·Jinja 활용법
