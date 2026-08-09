# Security and sanitization

## Removed from the private reference

- Usernames, passwords, authorization values, and host-key fingerprints
- Internal API and SFTP hostnames, ports, and route names
- Network shares, server names, database names, and email addresses
- Organization, vendor, branch, agent, and production product identifiers
- Customer data, full government identifiers, and account numbers
- Exact proprietary compliance rules and complete request/response payloads

## Public controls

- Environment variables hold all credentials.
- The checked-in configuration contains variable names only.
- API writes require an explicit switch and an allow-listed host.
- Dry-run mode creates plans and audit records without external changes.
- Audit data includes references and statuses, not raw payloads.
- Synthetic email addresses use the reserved `.invalid` domain.
- The mock service binds only to `127.0.0.1` and retains data in memory.

## Production hardening checklist

- Use a managed secret store and short-lived API credentials.
- Pin and verify the SFTP server host key.
- Encrypt transport with current TLS and validate certificates.
- Apply least-privilege service identities and outbound network allow lists.
- Add structured PII redaction and centralized, access-controlled audit storage.
- Define retry classes, exponential backoff, circuit breaking, and dead-letter handling.
- Complete privacy, threat-model, penetration, compliance, and disaster-recovery reviews.
