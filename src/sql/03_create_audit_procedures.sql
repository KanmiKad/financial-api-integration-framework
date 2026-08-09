SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

CREATE OR ALTER PROCEDURE audit.usp_StartPipelineRun
    @ProcessingDate date,
    @EnvironmentName varchar(20),
    @RunId bigint OUTPUT
AS
BEGIN
    SET NOCOUNT ON;

    INSERT audit.PipelineRun
    (
        ProcessingDate,
        EnvironmentName,
        RunStatus
    )
    VALUES
    (
        @ProcessingDate,
        @EnvironmentName,
        'Running'
    );

    SET @RunId = SCOPE_IDENTITY();
END;
GO

CREATE OR ALTER PROCEDURE audit.usp_LogPipelineStep
    @RunId bigint,
    @StepName varchar(100),
    @StepStatus varchar(20),
    @StartedAt datetime2(0),
    @RowsAffected int = NULL,
    @ErrorMessage nvarchar(2000) = NULL
AS
BEGIN
    SET NOCOUNT ON;

    INSERT audit.PipelineStep
    (
        RunId,
        StepName,
        StepStatus,
        StartedAt,
        CompletedAt,
        RowsAffected,
        ErrorMessage
    )
    VALUES
    (
        @RunId,
        @StepName,
        @StepStatus,
        @StartedAt,
        CASE WHEN @StepStatus IN ('Completed', 'Failed') THEN sysdatetime() END,
        @RowsAffected,
        @ErrorMessage
    );
END;
GO

CREATE OR ALTER PROCEDURE audit.usp_CompletePipelineRun
    @RunId bigint
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE audit.PipelineRun
    SET RunStatus = 'Completed',
        CompletedAt = sysdatetime(),
        ErrorMessage = NULL
    WHERE RunId = @RunId
      AND RunStatus = 'Running';
END;
GO

CREATE OR ALTER PROCEDURE audit.usp_FailPipelineRun
    @RunId bigint,
    @ErrorMessage nvarchar(2000)
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE audit.PipelineRun
    SET RunStatus = 'Failed',
        CompletedAt = sysdatetime(),
        ErrorMessage = @ErrorMessage
    WHERE RunId = @RunId;
END;
GO

CREATE OR ALTER PROCEDURE audit.usp_ValidatePipeline
    @RunId bigint,
    @ProcessingDate date
AS
BEGIN
    SET NOCOUNT ON;

    DELETE FROM audit.ValidationResult WHERE RunId = @RunId;

    DECLARE @UnmatchedProductOwners int =
    (
        SELECT COUNT(*)
        FROM staging.ProductAccount AS source_account
        LEFT JOIN core.Customer AS customer
            ON customer.SourceCustomerId = source_account.SourceCustomerId
        WHERE customer.CustomerKey IS NULL
    );

    DECLARE @CustomerSnapshotCount int =
    (
        SELECT COUNT(*)
        FROM mart.DailyCustomerSnapshot
        WHERE SnapshotDate = @ProcessingDate
          AND RunId = @RunId
    );

    INSERT audit.ValidationResult
    (
        RunId,
        RuleName,
        Passed,
        ObservedValue,
        ValidationMessage
    )
    VALUES
        (@RunId, 'Product owners resolve', IIF(@UnmatchedProductOwners = 0, 1, 0), CONVERT(varchar(100), @UnmatchedProductOwners), 'Unmatched staged product owners must equal zero.'),
        (@RunId, 'Customer snapshot populated', IIF(@CustomerSnapshotCount > 0, 1, 0), CONVERT(varchar(100), @CustomerSnapshotCount), 'At least one customer snapshot must be created.');

    IF EXISTS
    (
        SELECT 1
        FROM audit.ValidationResult
        WHERE RunId = @RunId
          AND Passed = 0
    )
    BEGIN
        THROW 51000, 'Pipeline validation failed. Review audit.ValidationResult.', 1;
    END;
END;
GO

