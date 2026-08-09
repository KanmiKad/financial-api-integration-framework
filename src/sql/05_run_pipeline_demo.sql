SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @ProcessingDate date = '2026-08-07';
DECLARE @EnvironmentName varchar(20) = 'Development';
DECLARE @RunId bigint;
DECLARE @StepStartedAt datetime2(0);

EXEC audit.usp_StartPipelineRun
    @ProcessingDate = @ProcessingDate,
    @EnvironmentName = @EnvironmentName,
    @RunId = @RunId OUTPUT;

BEGIN TRY
    SET @StepStartedAt = sysdatetime();
    EXEC core.usp_LoadCustomers;
    EXEC audit.usp_LogPipelineStep @RunId, 'Load customers', 'Completed', @StepStartedAt, @@ROWCOUNT, NULL;

    SET @StepStartedAt = sysdatetime();
    EXEC core.usp_LoadProductAccounts;
    EXEC audit.usp_LogPipelineStep @RunId, 'Load product accounts', 'Completed', @StepStartedAt, @@ROWCOUNT, NULL;

    SET @StepStartedAt = sysdatetime();
    EXEC core.usp_LoadCustomerRelationships;
    EXEC audit.usp_LogPipelineStep @RunId, 'Resolve relationships', 'Completed', @StepStartedAt, @@ROWCOUNT, NULL;

    SET @StepStartedAt = sysdatetime();
    EXEC core.usp_ApplyCustomerEnrichment;
    EXEC audit.usp_LogPipelineStep @RunId, 'Apply customer enrichment', 'Completed', @StepStartedAt, @@ROWCOUNT, NULL;

    SET @StepStartedAt = sysdatetime();
    EXEC mart.usp_BuildDailySnapshots @RunId = @RunId, @ProcessingDate = @ProcessingDate;
    EXEC audit.usp_LogPipelineStep @RunId, 'Build daily snapshots', 'Completed', @StepStartedAt, @@ROWCOUNT, NULL;

    SET @StepStartedAt = sysdatetime();
    EXEC audit.usp_ValidatePipeline @RunId = @RunId, @ProcessingDate = @ProcessingDate;
    EXEC audit.usp_LogPipelineStep @RunId, 'Validate pipeline', 'Completed', @StepStartedAt, @@ROWCOUNT, NULL;

    EXEC audit.usp_CompletePipelineRun @RunId = @RunId;
END TRY
BEGIN CATCH
    DECLARE @ErrorMessage nvarchar(2000) = ERROR_MESSAGE();

    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;

    EXEC audit.usp_LogPipelineStep @RunId, 'Pipeline failure', 'Failed', @StepStartedAt, NULL, @ErrorMessage;
    EXEC audit.usp_FailPipelineRun @RunId = @RunId, @ErrorMessage = @ErrorMessage;
    THROW;
END CATCH;

SELECT
    RunId,
    ProcessingDate,
    EnvironmentName,
    RunStatus,
    StartedAt,
    CompletedAt,
    ErrorMessage
FROM audit.PipelineRun
WHERE RunId = @RunId;

