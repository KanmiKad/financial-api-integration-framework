# SSIS package design

The repository does not include the original SSIS packages. This document provides a build specification for a neutral SSIS implementation.

## Package parameters

| Parameter | Type | Purpose |
|---|---|---|
| `ProcessingDate` | DateTime | Business date represented by the load |
| `EnvironmentName` | String | Development, test, or production selection |
| `FailOnValidationError` | Boolean | Controls whether failed validation stops execution |

## Package 1: `CoreExtraction.dtsx`

| Order | Task | SSIS component | Success path |
|---:|---|---|---|
| 1 | Start pipeline run | Execute SQL Task | Validate staging |
| 2 | Extract synthetic/source data | Data Flow Tasks or source procedures | Validate staging |
| 3 | Validate required keys and domains | Execute SQL Task | Package 2 |
| 4 | Record failure | Execute SQL Task | End package |

The package supplies `ProcessingDate` and captures the returned `RunId` in a package variable.

## Package 2: `DailyTransformation.dtsx`

| Order | Task | Procedure | Dependency |
|---:|---|---|---|
| 1 | Load customers | `core.usp_LoadCustomers` | Valid staging |
| 2 | Load product accounts | `core.usp_LoadProductAccounts` | Customers loaded |
| 3 | Resolve relationships | `core.usp_LoadCustomerRelationships` | Customers loaded |
| 4 | Apply segmentation | `core.usp_ApplyCustomerEnrichment` | Customers loaded |
| 5 | Build snapshots | `mart.usp_BuildDailySnapshots` | Accounts and enrichment loaded |
| 6 | Validate outputs | `audit.usp_ValidatePipeline` | Snapshots built |
| 7 | Complete run | `audit.usp_CompletePipelineRun` | Validation passed |
| 8 | Fail run | `audit.usp_FailPipelineRun` | Any failure constraint |

## Event handling

Add an `OnError` event handler at package scope. It should call `audit.usp_FailPipelineRun` with the current `RunId`, `System::SourceName`, and `System::ErrorDescription`. Set `Propagate` deliberately to avoid duplicate failure records from child containers.

## Deployment configuration

- Use project deployment mode and SSIS Catalog environments.
- Store connection strings in project parameters or environment references.
- Set `Sensitive=True` for secrets.
- Do not embed credentials in package XML.
- Schedule Package 1 through SQL Server Agent; invoke Package 2 only after Package 1 succeeds.

## Restart behaviour

The SQL layer uses stable source keys and dated unique constraints. A rerun for the same date updates conformed records and replaces that date's snapshots inside a transaction. Audit history remains append-only because each attempt receives a new `RunId`.

