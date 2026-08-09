# Broker Deposit API Integration Framework

A sanitized, production-style proof of concept for turning broker-submitted XML applications into validated customer, membership, funding-account, term-deposit, ownership, and posting API operations.

The repository demonstrates orchestration and control patterns only. It contains synthetic data, neutral business terminology, placeholder configuration, a local mock API, and no production credentials, endpoints, customer information, internal paths, or proprietary product rules.

## What this demonstrates

- SFTP-style inbound file acquisition with a safe local demonstration mode
- XML repair, parsing, and application/owner grouping
- File, application, customer, compliance, and product validation gates
- Ordered REST API orchestration with dependency-aware identifiers
- Primary and joint-owner relationship processing
- Idempotency keys, retry-safe operations, and batch audit records
- Transaction posting only after all prerequisite resources succeed
- Archive/quarantine routing and HTML-ready run summaries
- Environment-based secrets and redacted operational logging

## Architecture

```mermaid
flowchart TD
    A["SFTP or local inbox"] --> B["Parse and normalize XML"]
    B --> C["Validation and compliance gates"]
    C --> D["Customer and membership APIs"]
    D --> E["Funding and term-account APIs"]
    E --> F["Joint-owner and posting APIs"]
    F --> G["Audit, archive, and notification"]
    C --> H["Quarantine with reasons"]
```

## Repository layout

```text
config/                    Example configuration without secrets
data/synthetic/            Privacy-safe XML demonstration input
docs/                      Architecture, mappings, security, and operations
src/powershell/            PowerShell 7 orchestration skeleton
src/mock-api/              Local API simulator for safe demonstrations
tests/                     Static and behavioral validation assets
```

## Quick start

Requirements: PowerShell 7+, Python 3.10+, and a Windows, Linux, or macOS terminal.

1. Copy `config/pipeline.example.psd1` to `config/pipeline.local.psd1`.
2. Start the mock API:

   ```powershell
   python ./src/mock-api/server.py
   ```

3. Run a dry-run that performs parsing, grouping, validation, and payload planning without API writes:

   ```powershell
   ./src/powershell/Invoke-BrokerDepositPipeline.ps1 `
       -ConfigPath ./config/pipeline.local.psd1 `
       -InputPath ./data/synthetic `
       -DryRun
   ```

4. Run against the local mock API:

   ```powershell
   ./src/powershell/Invoke-BrokerDepositPipeline.ps1 `
       -ConfigPath ./config/pipeline.local.psd1 `
       -InputPath ./data/synthetic
   ```

The default mode is non-destructive. Real API execution requires `-EnableApiWrites`, a deliberately configured non-production endpoint, and credentials supplied through environment variables.

## Processing order

1. Initialize a correlation ID and batch audit record.
2. Discover XML files and reject empty or malformed documents.
3. Normalize applications, owners, identification, and product instructions.
4. Group primary and joint owners under one application.
5. evaluate required-field and configurable compliance gates.
6. Create or resolve customers and memberships.
7. Create the funding account and term-deposit account.
8. Attach joint owners and post the opening transaction.
9. Write redacted results, archive successful files, and quarantine failures.

## Safety boundaries

- Secrets are read from environment variables; they are never stored in configuration files.
- Logs exclude authorization headers, full government identifiers, account numbers, and raw API bodies.
- Synthetic identifiers are intentionally invalid outside the demonstration.
- The mock API binds to localhost and stores state only in memory.
- Production deployment requires security, privacy, API-contract, and compliance review.

## Documentation

- [Architecture](docs/architecture.md)
- [Data and API mapping](docs/data-mapping.md)
- [Security and sanitization](docs/security.md)
- [Operations and recovery](docs/operations.md)
- [Original-to-public design decisions](docs/design-generalization.md)

## Validation status

The repository is designed for local validation. Static sanitization and archive checks are included. API behavior can be exercised against the mock server; no live financial platform is required.

## Licence

MIT. See [LICENSE](LICENSE).
