SET NOCOUNT ON;
SET XACT_ABORT ON;
GO

CREATE OR ALTER PROCEDURE core.usp_LoadCustomers
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    UPDATE target_customer
    SET EntityGroupId = source_customer.EntityGroupId,
        CustomerType = source_customer.CustomerType,
        FirstName = source_customer.FirstName,
        LastName = source_customer.LastName,
        CustomerStatus = source_customer.CustomerStatus,
        EmailPresent = source_customer.EmailPresent,
        DigitalBankingActive = source_customer.DigitalBankingActive,
        OpenDate = source_customer.OpenDate,
        SourceModifiedAt = source_customer.SourceModifiedAt,
        WarehouseModifiedAt = sysdatetime()
    FROM core.Customer AS target_customer
    INNER JOIN staging.Customer AS source_customer
        ON source_customer.SourceCustomerId = target_customer.SourceCustomerId;

    INSERT core.Customer
    (
        SourceCustomerId,
        EntityGroupId,
        CustomerType,
        FirstName,
        LastName,
        CustomerStatus,
        EmailPresent,
        DigitalBankingActive,
        OpenDate,
        SourceModifiedAt,
        WarehouseModifiedAt
    )
    SELECT
        source_customer.SourceCustomerId,
        source_customer.EntityGroupId,
        source_customer.CustomerType,
        source_customer.FirstName,
        source_customer.LastName,
        source_customer.CustomerStatus,
        source_customer.EmailPresent,
        source_customer.DigitalBankingActive,
        source_customer.OpenDate,
        source_customer.SourceModifiedAt,
        sysdatetime()
    FROM staging.Customer AS source_customer
    WHERE NOT EXISTS
    (
        SELECT 1
        FROM core.Customer AS target_customer
        WHERE target_customer.SourceCustomerId = source_customer.SourceCustomerId
    );
END;
GO

CREATE OR ALTER PROCEDURE core.usp_LoadProductAccounts
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF EXISTS
    (
        SELECT 1
        FROM staging.ProductAccount AS source_account
        LEFT JOIN core.Customer AS customer
            ON customer.SourceCustomerId = source_account.SourceCustomerId
        WHERE customer.CustomerKey IS NULL
    )
    BEGIN
        THROW 51001, 'A staged product account has no conformed customer.', 1;
    END;

    UPDATE target_account
    SET CustomerKey = customer.CustomerKey,
        ProductFamily = source_account.ProductFamily,
        ProductType = source_account.ProductType,
        ProductStatus = source_account.ProductStatus,
        CurrentBalance = source_account.CurrentBalance,
        ApprovedAmount = source_account.ApprovedAmount,
        OpenDate = source_account.OpenDate,
        MaturityDate = source_account.MaturityDate,
        SourceModifiedAt = source_account.SourceModifiedAt,
        WarehouseModifiedAt = sysdatetime()
    FROM core.ProductAccount AS target_account
    INNER JOIN staging.ProductAccount AS source_account
        ON source_account.SourceAccountId = target_account.SourceAccountId
    INNER JOIN core.Customer AS customer
        ON customer.SourceCustomerId = source_account.SourceCustomerId;

    INSERT core.ProductAccount
    (
        SourceAccountId,
        CustomerKey,
        ProductFamily,
        ProductType,
        ProductStatus,
        CurrentBalance,
        ApprovedAmount,
        OpenDate,
        MaturityDate,
        SourceModifiedAt,
        WarehouseModifiedAt
    )
    SELECT
        source_account.SourceAccountId,
        customer.CustomerKey,
        source_account.ProductFamily,
        source_account.ProductType,
        source_account.ProductStatus,
        source_account.CurrentBalance,
        source_account.ApprovedAmount,
        source_account.OpenDate,
        source_account.MaturityDate,
        source_account.SourceModifiedAt,
        sysdatetime()
    FROM staging.ProductAccount AS source_account
    INNER JOIN core.Customer AS customer
        ON customer.SourceCustomerId = source_account.SourceCustomerId
    WHERE NOT EXISTS
    (
        SELECT 1
        FROM core.ProductAccount AS target_account
        WHERE target_account.SourceAccountId = source_account.SourceAccountId
    );
END;
GO

CREATE OR ALTER PROCEDURE core.usp_LoadCustomerRelationships
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    INSERT core.CustomerRelationship
    (
        SourceRelationshipId,
        PrimaryCustomerKey,
        RelatedCustomerKey,
        RelationshipType,
        EffectiveDate,
        ClosedDate
    )
    SELECT
        source_relationship.SourceRelationshipId,
        primary_customer.CustomerKey,
        related_customer.CustomerKey,
        source_relationship.RelationshipType,
        source_relationship.EffectiveDate,
        source_relationship.ClosedDate
    FROM staging.CustomerRelationship AS source_relationship
    INNER JOIN core.Customer AS primary_customer
        ON primary_customer.SourceCustomerId = source_relationship.PrimarySourceCustomerId
    INNER JOIN core.Customer AS related_customer
        ON related_customer.SourceCustomerId = source_relationship.RelatedSourceCustomerId
    WHERE NOT EXISTS
    (
        SELECT 1
        FROM core.CustomerRelationship AS target_relationship
        WHERE target_relationship.SourceRelationshipId = source_relationship.SourceRelationshipId
    );
END;
GO

CREATE OR ALTER PROCEDURE core.usp_ApplyCustomerEnrichment
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    UPDATE customer
    SET SegmentCode = segment.SegmentCode,
        TrajectoryCode = segment.TrajectoryCode,
        RetentionScore = segment.RetentionScore,
        EngagementScore = segment.EngagementScore,
        FiveYearCustomerValue =
            COALESCE(segment.CustomerValueYear1, 0) +
            COALESCE(segment.CustomerValueYear2, 0) +
            COALESCE(segment.CustomerValueYear3, 0) +
            COALESCE(segment.CustomerValueYear4, 0) +
            COALESCE(segment.CustomerValueYear5, 0),
        WarehouseModifiedAt = sysdatetime()
    FROM core.Customer AS customer
    INNER JOIN staging.CustomerSegment AS segment
        ON segment.SourceCustomerId = customer.SourceCustomerId;
END;
GO

CREATE OR ALTER PROCEDURE mart.usp_BuildDailySnapshots
    @RunId bigint,
    @ProcessingDate date
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRANSACTION;

    DELETE FROM mart.DailyProductSnapshot WHERE SnapshotDate = @ProcessingDate;
    DELETE FROM mart.DailyCustomerSnapshot WHERE SnapshotDate = @ProcessingDate;

    INSERT mart.DailyProductSnapshot
    (
        SnapshotDate,
        ProductAccountKey,
        CustomerKey,
        ProductFamily,
        CurrentBalance,
        ApprovedAmount,
        RunId
    )
    SELECT
        @ProcessingDate,
        account.ProductAccountKey,
        account.CustomerKey,
        account.ProductFamily,
        account.CurrentBalance,
        account.ApprovedAmount,
        @RunId
    FROM core.ProductAccount AS account;

    INSERT mart.DailyCustomerSnapshot
    (
        SnapshotDate,
        CustomerKey,
        TotalDepositBalance,
        TotalLendingBalance,
        TotalApprovedAmount,
        ActiveProductCount,
        SegmentCode,
        RetentionScore,
        FiveYearCustomerValue,
        RunId
    )
    SELECT
        @ProcessingDate,
        customer.CustomerKey,
        COALESCE(SUM(CASE WHEN account.ProductFamily IN ('Deposit', 'Term', 'Investment') THEN account.CurrentBalance ELSE 0 END), 0),
        COALESCE(SUM(CASE WHEN account.ProductFamily = 'Lending' THEN ABS(account.CurrentBalance) ELSE 0 END), 0),
        COALESCE(SUM(CASE WHEN account.ProductFamily = 'Lending' THEN account.ApprovedAmount ELSE 0 END), 0),
        COUNT(CASE WHEN account.ProductStatus = 'Active' THEN 1 END),
        customer.SegmentCode,
        customer.RetentionScore,
        customer.FiveYearCustomerValue,
        @RunId
    FROM core.Customer AS customer
    LEFT JOIN core.ProductAccount AS account
        ON account.CustomerKey = customer.CustomerKey
    GROUP BY
        customer.CustomerKey,
        customer.SegmentCode,
        customer.RetentionScore,
        customer.FiveYearCustomerValue;

    COMMIT TRANSACTION;
END;
GO

