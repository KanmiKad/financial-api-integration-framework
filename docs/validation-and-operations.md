# Validation and operations

## Validation gates

| Rule | Expected result | Failure meaning |
|---|---|---|
| Required customer keys | Zero nulls | Source contract violation |
| Product owner resolution | Zero unmatched customers | Referential-integrity failure |
| Duplicate customer snapshots | Zero duplicate date/key pairs | Non-idempotent load |
| Snapshot row count | Greater than zero | Empty or incomplete output |
| Run-step completion | All required steps completed | Orchestration failure |

## Operational states

- `Running`: execution started but has not reached a terminal state.
- `Completed`: transformations and validation succeeded.
- `Failed`: a task or validation gate failed.

## Recovery procedure

1. Inspect `audit.PipelineRun` for the failed attempt.
2. Inspect `audit.PipelineStep` for the first failed step and its error detail.
3. Correct the source, configuration, or code issue.
4. Rerun with the same processing date.
5. Confirm a new run reaches `Completed` and the snapshot unique keys remain intact.

## Production hardening beyond this proof of concept

- Add SSIS Catalog execution-environment references.
- Add SQL Agent retry and notification policies.
- Add source-to-stage reconciliation totals.
- Add retention and archive policies.
- Add least-privilege database roles.
- Add automated integration tests against a disposable SQL Server instance.
- Add observability dashboards for duration, volume, freshness, and failure rate.

