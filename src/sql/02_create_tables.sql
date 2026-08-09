SET NOCOUNT ON;
SET XACT_ABORT ON;

CREATE TABLE audit.PipelineRun
(
    RunId bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_PipelineRun PRIMARY KEY,
    ProcessingDate date NOT NULL,
    EnvironmentName varchar(20) NOT NULL,
    RunStatus varchar(20) NOT NULL,
    StartedAt datetime2(0) NOT NULL CONSTRAINT DF_PipelineRun_StartedAt DEFAULT sysdatetime(),
    CompletedAt datetime2(0) NULL,
    ErrorMessage nvarchar(2000) NULL,
    CONSTRAINT CK_PipelineRun_Status CHECK (RunStatus IN ('Running', 'Completed', 'Failed'))
);

CREATE TABLE audit.PipelineStep
(
    RunStepId bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_PipelineStep PRIMARY KEY,
    RunId bigint NOT NULL,
    StepName varchar(100) NOT NULL,
    StepStatus varchar(20) NOT NULL,
    StartedAt datetime2(0) NOT NULL,
    CompletedAt datetime2(0) NULL,
    RowsAffected int NULL,
    ErrorMessage nvarchar(2000) NULL,
    CONSTRAINT FK_PipelineStep_PipelineRun FOREIGN KEY (RunId) REFERENCES audit.PipelineRun(RunId),
    CONSTRAINT CK_PipelineStep_Status CHECK (StepStatus IN ('Running', 'Completed', 'Failed'))
);

CREATE TABLE audit.ValidationResult
(
    ValidationResultId bigint IDENTITY(1,1) NOT NULL CONSTRAINT PK_ValidationResult PRIMARY KEY,
    RunId bigint NOT NULL,
    RuleName varchar(150) NOT NULL,
    Passed bit NOT NULL,
    ObservedValue varchar(100) NULL,
    ValidationMessage nvarchar(500) NOT NULL,
    ValidatedAt datetime2(0) NOT NULL CONSTRAINT DF_ValidationResult_ValidatedAt DEFAULT sysdatetime(),
    CONSTRAINT FK_ValidationResult_PipelineRun FOREIGN KEY (RunId) REFERENCES audit.PipelineRun(RunId)
);

CREATE TABLE staging.Customer
(
    SourceCustomerId int NOT NULL CONSTRAINT PK_StagingCustomer PRIMARY KEY,
    EntityGroupId int NOT NULL,
    CustomerType varchar(30) NOT NULL,
    FirstName varchar(60) NOT NULL,
    LastName varchar(60) NOT NULL,
    CustomerStatus varchar(20) NOT NULL,
    EmailPresent bit NOT NULL,
    DigitalBankingActive bit NOT NULL,
    OpenDate date NOT NULL,
    SourceModifiedAt datetime2(0) NOT NULL
);

CREATE TABLE staging.ProductAccount
(
    SourceAccountId int NOT NULL CONSTRAINT PK_StagingProductAccount PRIMARY KEY,
    SourceCustomerId int NOT NULL,
    ProductFamily varchar(20) NOT NULL,
    ProductType varchar(40) NOT NULL,
    ProductStatus varchar(20) NOT NULL,
    CurrentBalance decimal(19,4) NOT NULL,
    ApprovedAmount decimal(19,4) NULL,
    OpenDate date NOT NULL,
    MaturityDate date NULL,
    SourceModifiedAt datetime2(0) NOT NULL
);

CREATE TABLE staging.CustomerRelationship
(
    SourceRelationshipId int NOT NULL CONSTRAINT PK_StagingCustomerRelationship PRIMARY KEY,
    PrimarySourceCustomerId int NOT NULL,
    RelatedSourceCustomerId int NOT NULL,
    RelationshipType varchar(30) NOT NULL,
    EffectiveDate date NOT NULL,
    ClosedDate date NULL
);

CREATE TABLE staging.CustomerSegment
(
    SourceCustomerId int NOT NULL CONSTRAINT PK_StagingCustomerSegment PRIMARY KEY,
    SegmentCode varchar(20) NULL,
    TrajectoryCode varchar(20) NULL,
    RetentionScore decimal(9,4) NULL,
    EngagementScore decimal(9,4) NULL,
    CustomerValueYear1 decimal(19,4) NULL,
    CustomerValueYear2 decimal(19,4) NULL,
    CustomerValueYear3 decimal(19,4) NULL,
    CustomerValueYear4 decimal(19,4) NULL,
    CustomerValueYear5 decimal(19,4) NULL
);

CREATE TABLE core.Customer
(
    CustomerKey int IDENTITY(1,1) NOT NULL CONSTRAINT PK_CoreCustomer PRIMARY KEY,
    SourceCustomerId int NOT NULL CONSTRAINT UQ_CoreCustomer_SourceCustomerId UNIQUE,
    EntityGroupId int NOT NULL,
    CustomerType varchar(30) NOT NULL,
    FirstName varchar(60) NOT NULL,
    LastName varchar(60) NOT NULL,
    CustomerStatus varchar(20) NOT NULL,
    EmailPresent bit NOT NULL,
    DigitalBankingActive bit NOT NULL,
    OpenDate date NOT NULL,
    SegmentCode varchar(20) NULL,
    TrajectoryCode varchar(20) NULL,
    RetentionScore decimal(9,4) NULL,
    EngagementScore decimal(9,4) NULL,
    FiveYearCustomerValue decimal(19,4) NULL,
    SourceModifiedAt datetime2(0) NOT NULL,
    WarehouseModifiedAt datetime2(0) NOT NULL
);

CREATE TABLE core.ProductAccount
(
    ProductAccountKey int IDENTITY(1,1) NOT NULL CONSTRAINT PK_CoreProductAccount PRIMARY KEY,
    SourceAccountId int NOT NULL CONSTRAINT UQ_CoreProductAccount_SourceAccountId UNIQUE,
    CustomerKey int NOT NULL,
    ProductFamily varchar(20) NOT NULL,
    ProductType varchar(40) NOT NULL,
    ProductStatus varchar(20) NOT NULL,
    CurrentBalance decimal(19,4) NOT NULL,
    ApprovedAmount decimal(19,4) NULL,
    OpenDate date NOT NULL,
    MaturityDate date NULL,
    SourceModifiedAt datetime2(0) NOT NULL,
    WarehouseModifiedAt datetime2(0) NOT NULL,
    CONSTRAINT FK_ProductAccount_Customer FOREIGN KEY (CustomerKey) REFERENCES core.Customer(CustomerKey)
);

CREATE TABLE core.CustomerRelationship
(
    CustomerRelationshipKey int IDENTITY(1,1) NOT NULL CONSTRAINT PK_CoreCustomerRelationship PRIMARY KEY,
    SourceRelationshipId int NOT NULL CONSTRAINT UQ_CoreRelationship_SourceRelationshipId UNIQUE,
    PrimaryCustomerKey int NOT NULL,
    RelatedCustomerKey int NOT NULL,
    RelationshipType varchar(30) NOT NULL,
    EffectiveDate date NOT NULL,
    ClosedDate date NULL,
    CONSTRAINT FK_Relationship_PrimaryCustomer FOREIGN KEY (PrimaryCustomerKey) REFERENCES core.Customer(CustomerKey),
    CONSTRAINT FK_Relationship_RelatedCustomer FOREIGN KEY (RelatedCustomerKey) REFERENCES core.Customer(CustomerKey)
);

CREATE TABLE mart.DailyCustomerSnapshot
(
    SnapshotDate date NOT NULL,
    CustomerKey int NOT NULL,
    TotalDepositBalance decimal(19,4) NOT NULL,
    TotalLendingBalance decimal(19,4) NOT NULL,
    TotalApprovedAmount decimal(19,4) NOT NULL,
    ActiveProductCount int NOT NULL,
    SegmentCode varchar(20) NULL,
    RetentionScore decimal(9,4) NULL,
    FiveYearCustomerValue decimal(19,4) NULL,
    RunId bigint NOT NULL,
    CONSTRAINT PK_DailyCustomerSnapshot PRIMARY KEY (SnapshotDate, CustomerKey),
    CONSTRAINT FK_CustomerSnapshot_Customer FOREIGN KEY (CustomerKey) REFERENCES core.Customer(CustomerKey),
    CONSTRAINT FK_CustomerSnapshot_Run FOREIGN KEY (RunId) REFERENCES audit.PipelineRun(RunId)
);

CREATE TABLE mart.DailyProductSnapshot
(
    SnapshotDate date NOT NULL,
    ProductAccountKey int NOT NULL,
    CustomerKey int NOT NULL,
    ProductFamily varchar(20) NOT NULL,
    CurrentBalance decimal(19,4) NOT NULL,
    ApprovedAmount decimal(19,4) NULL,
    RunId bigint NOT NULL,
    CONSTRAINT PK_DailyProductSnapshot PRIMARY KEY (SnapshotDate, ProductAccountKey),
    CONSTRAINT FK_ProductSnapshot_Product FOREIGN KEY (ProductAccountKey) REFERENCES core.ProductAccount(ProductAccountKey),
    CONSTRAINT FK_ProductSnapshot_Customer FOREIGN KEY (CustomerKey) REFERENCES core.Customer(CustomerKey),
    CONSTRAINT FK_ProductSnapshot_Run FOREIGN KEY (RunId) REFERENCES audit.PipelineRun(RunId)
);

CREATE INDEX IX_ProductAccount_CustomerKey ON core.ProductAccount(CustomerKey);
CREATE INDEX IX_Relationship_PrimaryCustomerKey ON core.CustomerRelationship(PrimaryCustomerKey);
CREATE INDEX IX_Relationship_RelatedCustomerKey ON core.CustomerRelationship(RelatedCustomerKey);

