# Validation guide

Run these checks before publication:

```powershell
# PowerShell syntax
$errors = $null
[System.Management.Automation.Language.Parser]::ParseFile(
    (Resolve-Path ../src/powershell/Invoke-BrokerDepositPipeline.ps1),
    [ref]$null,
    [ref]$errors
) | Out-Null
$errors

# Dry-run behavior
../src/powershell/Invoke-BrokerDepositPipeline.ps1 `
    -ConfigPath ../config/pipeline.example.psd1 `
    -InputPath ../data/synthetic `
    -DryRun
```

Expected results:

- One privacy-safe audit JSON file is created.
- The application status is `PLANNED`.
- The plan contains customer, membership, funding-account, term-deposit, joint-owner, and posting operations.
- No API request occurs in dry-run mode.
- No credential, complete identification value, or raw source payload appears in the audit output.

For mock API validation, copy the example configuration to `pipeline.local.psd1`, start `server.py`, set a non-secret demonstration token in `BROKER_DEPOSIT_API_TOKEN`, and run with `-EnableApiWrites`.
