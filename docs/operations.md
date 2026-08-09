# Operations and recovery

## Outcomes

| Status | Meaning | File route | Operator action |
|---|---|---|---|
| `PLANNED` | Validation passed; no writes requested | Archive in demonstration mode | Review operation plan |
| `SUCCESS` | All enabled API operations completed | Archive | Monitor reconciliation |
| `BLOCKED` | One or more review gates failed | Quarantine | Correct source or approve through governed process |
| `FAILED` | Parsing, configuration, or API execution failed | Quarantine | Diagnose using correlation ID |

## Safe recovery

1. Locate the audit record by correlation ID and application reference.
2. Confirm whether any external resources were created.
3. Correct the source or configuration without editing the original audit record.
4. Reprocess under a new correlation ID.
5. Allow durable idempotency and resource mapping to prevent duplicate creation.
6. Reconcile customer, membership, account, ownership, and posting results before closing the incident.

The proof of concept processes files independently so one malformed file does not erase evidence for another. A production implementation should use a durable workflow state table rather than relying only on JSON audit files.
