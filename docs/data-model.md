# Data model

```mermaid
erDiagram
    CUSTOMER ||--o{ PRODUCT_ACCOUNT : owns
    CUSTOMER ||--o{ CUSTOMER_RELATIONSHIP : primary
    CUSTOMER ||--o{ CUSTOMER_RELATIONSHIP : related
    CUSTOMER ||--o{ DAILY_CUSTOMER_SNAPSHOT : snapshots
    PRODUCT_ACCOUNT ||--o{ DAILY_PRODUCT_SNAPSHOT : snapshots
    PIPELINE_RUN ||--o{ PIPELINE_STEP : contains
    PIPELINE_RUN ||--o{ VALIDATION_RESULT : records
```

## Core entities

### `core.Customer`

One conformed row per stable source customer key. It retains entity grouping, status, contact indicators, segmentation attributes, and calculated five-year customer value.

### `core.ProductAccount`

One row per source product account. Deposit, lending, term, and investment records share a common structure while keeping approved amount, current balance, open date, maturity date, and product status.

### `core.CustomerRelationship`

Connects a primary customer to another customer with a relationship type such as joint owner, guarantor, or authorized signer. The source relationship key prevents duplicate insertion.

## Mart entities

### `mart.DailyCustomerSnapshot`

Stores customer-level balances, approved exposure, active-product count, and analytical enrichment for each processing date.

### `mart.DailyProductSnapshot`

Stores account-level balance and approved amount for each processing date.

## Audit entities

### `audit.PipelineRun`

One record per execution and processing date.

### `audit.PipelineStep`

One record per executed step, including timing, status, affected-row count, and error details.

### `audit.ValidationResult`

Records pass/fail results and observed values for named data-quality rules.

