SET NOCOUNT ON;
SET XACT_ABORT ON;

DELETE FROM staging.CustomerSegment;
DELETE FROM staging.CustomerRelationship;
DELETE FROM staging.ProductAccount;
DELETE FROM staging.Customer;

INSERT staging.Customer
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
    SourceModifiedAt
)
VALUES
    (1001, 9001, 'RetailMember', 'Amina', 'Taylor', 'Active', 1, 1, '2018-04-10', sysdatetime()),
    (1002, 9001, 'JointMember', 'Jordan', 'Taylor', 'Active', 1, 1, '2020-09-15', sysdatetime()),
    (1003, 9002, 'BusinessMember', 'Morgan', 'Lee', 'Active', 1, 0, '2022-01-20', sysdatetime());

INSERT staging.ProductAccount
(
    SourceAccountId,
    SourceCustomerId,
    ProductFamily,
    ProductType,
    ProductStatus,
    CurrentBalance,
    ApprovedAmount,
    OpenDate,
    MaturityDate,
    SourceModifiedAt
)
VALUES
    (5001, 1001, 'Deposit', 'Chequing', 'Active', 4250.75, NULL, '2018-04-10', NULL, sysdatetime()),
    (5002, 1001, 'Lending', 'Mortgage', 'Active', -184500.00, 225000.00, '2021-06-01', '2028-06-01', sysdatetime()),
    (5003, 1002, 'Term', 'FixedTermDeposit', 'Active', 15000.00, NULL, '2025-11-01', '2026-11-01', sysdatetime()),
    (5004, 1003, 'Lending', 'LineOfCredit', 'Active', -8200.00, 20000.00, '2023-03-15', NULL, sysdatetime());

INSERT staging.CustomerRelationship
(
    SourceRelationshipId,
    PrimarySourceCustomerId,
    RelatedSourceCustomerId,
    RelationshipType,
    EffectiveDate,
    ClosedDate
)
VALUES
    (7001, 1001, 1002, 'JointOwner', '2020-09-15', NULL);

INSERT staging.CustomerSegment
(
    SourceCustomerId,
    SegmentCode,
    TrajectoryCode,
    RetentionScore,
    EngagementScore,
    CustomerValueYear1,
    CustomerValueYear2,
    CustomerValueYear3,
    CustomerValueYear4,
    CustomerValueYear5
)
VALUES
    (1001, 'ENGAGED', 'GROWING', 0.92, 0.88, 1200, 1320, 1450, 1520, 1600),
    (1002, 'EMERGING', 'STABLE', 0.81, 0.72, 650, 690, 730, 760, 800),
    (1003, 'BUSINESS', 'GROWING', 0.87, 0.79, 1800, 2050, 2200, 2450, 2700);

