# Data dictionary

## Source domains

| Table | Grain | Important fields |
|---|---|---|
| `staging.Customer` | One source customer record | `SourceCustomerId`, `EntityGroupId`, name, status, contact indicators |
| `staging.ProductAccount` | One source account | `SourceAccountId`, customer key, product family, balance, approved amount |
| `staging.CustomerRelationship` | One source relationship | primary key, related key, relationship type |
| `staging.CustomerSegment` | One customer enrichment record | segment, trajectory, retention, engagement, five yearly values |

## Standard domains

| Field | Allowed values |
|---|---|
| `CustomerStatus` | `Active`, `Inactive`, `Closed` |
| `ProductFamily` | `Deposit`, `Lending`, `Term`, `Investment` |
| `ProductStatus` | `Active`, `Inactive`, `Closed` |
| `RelationshipType` | `JointOwner`, `Guarantor`, `AuthorizedSigner` |

Monetary values use `decimal(19,4)` in the proof of concept. Source systems with different precision require an explicit source-to-target decision.

