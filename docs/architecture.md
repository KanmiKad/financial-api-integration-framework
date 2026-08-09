# Architecture

The framework separates acquisition, interpretation, validation, orchestration, and operations so provider-format changes do not require API-client rewrites.

| Layer | Responsibility | Public proof-of-concept implementation |
|---|---|---|
| Acquisition | Obtain complete inbound files | Local folder; SFTP represented by configuration contract |
| Normalization | Repair/parse XML and create stable objects | PowerShell XML parser and neutral application model |
| Decisioning | Apply completeness, identity, age, ownership, and product gates | Collect-all validation reasons before API processing |
| Orchestration | Respect resource dependencies | Ordered metadata operation plan |
| Integration | Create resources with retry-safe requests | REST calls with correlation and idempotency headers |
| Operations | Record outcomes and route files | JSON audit, archive, quarantine, and redacted logs |

## Dependency sequence

```mermaid
flowchart TD
    A["Customer"] --> B["Membership"]
    B --> C["Funding account"]
    C --> D["Term deposit"]
    D --> E["Joint ownership"]
    D --> F["Opening posting"]
    C --> F
```

Joint owners follow the same customer and membership path before the ownership link is created. A posting is never planned until the funding and term-deposit resources are available.

## Idempotency

Each request combines the batch correlation ID, operation type, and neutral application/client reference into an idempotency key. The mock server returns the same resource identifier when a request is repeated. A production adapter should also persist provider file identifiers and API resource mappings in a durable audit store.
