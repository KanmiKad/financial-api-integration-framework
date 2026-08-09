# Data and API mapping

The public XML contract intentionally contains only representative fields.

| XML area | Normalized object | API operation | Validation examples |
|---|---|---|---|
| `Application/@applicationId` | Application reference | All application operations | Required and unique within a batch |
| `Owners/Owner` | Owner collection | Customer, membership | Primary required; supported role |
| `Name`, `DateOfBirth` | Customer identity | Customer | Complete name; valid date; minimum age |
| `Identification` | Identity evidence | Customer review | Supported type; non-expired in a production adapter |
| `FundingAccount` | Funding instruction | Funding account | Institution and masked account references |
| `TermDeposit` | Product instruction | Term deposit | Positive amount; supported currency, term, and frequency |
| Secondary owners | Relationship instruction | Joint ownership | Customer resources must already exist |

## Deliberate omissions

The demonstration excludes full tax identifiers, real account numbers, signatures, scanned documents, production product codes, institution-specific eligibility decisions, and raw API response schemas. Those fields require privacy, compliance, and contract controls that do not belong in a public portfolio repository.
