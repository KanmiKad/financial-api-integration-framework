SET NOCOUNT ON;

DECLARE @ProcessingDate date = '2026-08-07';

-- Every staged product owner must resolve to a conformed customer.
SELECT
    source_account.SourceAccountId,
    source_account.SourceCustomerId
FROM staging.ProductAccount AS source_account
LEFT JOIN core.Customer AS customer
    ON customer.SourceCustomerId = source_account.SourceCustomerId
WHERE customer.CustomerKey IS NULL;

-- Snapshot keys must be unique for a processing date.
SELECT
    snapshot.SnapshotDate,
    snapshot.CustomerKey,
    COUNT(*) AS DuplicateCount
FROM mart.DailyCustomerSnapshot AS snapshot
WHERE snapshot.SnapshotDate = @ProcessingDate
GROUP BY
    snapshot.SnapshotDate,
    snapshot.CustomerKey
HAVING COUNT(*) > 1;

-- Customer totals must reconcile to product snapshots.
SELECT
    customer_snapshot.CustomerKey,
    customer_snapshot.TotalDepositBalance,
    SUM(CASE WHEN product_snapshot.ProductFamily IN ('Deposit', 'Term', 'Investment') THEN product_snapshot.CurrentBalance ELSE 0 END) AS RecalculatedDepositBalance,
    customer_snapshot.TotalLendingBalance,
    SUM(CASE WHEN product_snapshot.ProductFamily = 'Lending' THEN ABS(product_snapshot.CurrentBalance) ELSE 0 END) AS RecalculatedLendingBalance
FROM mart.DailyCustomerSnapshot AS customer_snapshot
LEFT JOIN mart.DailyProductSnapshot AS product_snapshot
    ON product_snapshot.SnapshotDate = customer_snapshot.SnapshotDate
   AND product_snapshot.CustomerKey = customer_snapshot.CustomerKey
WHERE customer_snapshot.SnapshotDate = @ProcessingDate
GROUP BY
    customer_snapshot.CustomerKey,
    customer_snapshot.TotalDepositBalance,
    customer_snapshot.TotalLendingBalance
HAVING customer_snapshot.TotalDepositBalance <>
       SUM(CASE WHEN product_snapshot.ProductFamily IN ('Deposit', 'Term', 'Investment') THEN product_snapshot.CurrentBalance ELSE 0 END)
    OR customer_snapshot.TotalLendingBalance <>
       SUM(CASE WHEN product_snapshot.ProductFamily = 'Lending' THEN ABS(product_snapshot.CurrentBalance) ELSE 0 END);

-- Latest run and its validation results provide the operational acceptance record.
SELECT TOP (1)
    run.RunId,
    run.ProcessingDate,
    run.RunStatus,
    run.StartedAt,
    run.CompletedAt,
    run.ErrorMessage
FROM audit.PipelineRun AS run
ORDER BY run.RunId DESC;

SELECT
    validation.RuleName,
    validation.Passed,
    validation.ObservedValue,
    validation.ValidationMessage,
    validation.ValidatedAt
FROM audit.ValidationResult AS validation
WHERE validation.RunId = (SELECT MAX(RunId) FROM audit.PipelineRun)
ORDER BY validation.ValidationResultId;

