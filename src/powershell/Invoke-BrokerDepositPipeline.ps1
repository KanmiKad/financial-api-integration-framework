<#
.SYNOPSIS
Processes synthetic broker-deposit XML files and produces validated API-operation and audit outputs.
.DESCRIPTION
Discovers local XML input, parses application and ownership data, and applies required-field and compliance gates.
Builds dependency-ordered customer, membership, funding-account, term-deposit, joint-owner, and posting operations.
Runs without external writes by default and supports an explicitly enabled API mode for approved non-production endpoints.
Writes redacted JSON audit records and routes successful or failed files to archive or quarantine folders.
Throws on configuration, parsing, validation, or API failures after recording the batch outcome.
.PARAMETER ConfigPath
Path to a PowerShell data file containing non-secret pipeline configuration.
.PARAMETER InputPath
Path containing synthetic or approved XML application files.
.PARAMETER DryRun
Builds and audits the operation plan without sending API requests.
.PARAMETER EnableApiWrites
Permits API requests only when the configured host is allow-listed.
.EXAMPLE
./Invoke-BrokerDepositPipeline.ps1 -ConfigPath ../../config/pipeline.local.psd1 -InputPath ../../data/synthetic -DryRun
.NOTES
v1.0 - KK - Create sanitized broker-deposit API integration proof of concept - Aug 2026
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$ConfigPath,

    [Parameter(Mandatory)]
    [string]$InputPath,

    [switch]$DryRun,

    [switch]$EnableApiWrites
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# Writes timestamped operational messages while avoiding payload and credential content.
function Log {
    param([Parameter(Mandatory)][string]$Message)
    Write-Host ('{0:yyyy-MM-dd HH:mm:ss} :: {1}' -f (Get-Date), $Message)
}

# Writes a redacted error message and preserves failure semantics for the caller.
function LogError {
    param([Parameter(Mandatory)][string]$Message)
    Write-Error ('{0:yyyy-MM-dd HH:mm:ss} :: ERROR :: {1}' -f (Get-Date), $Message)
}

# Creates a folder when absent and returns its resolved path.
function Ensure-Folder {
    param([Parameter(Mandatory)][string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) {
        $null = New-Item -ItemType Directory -Path $Path -Force
    }
    return (Resolve-Path -LiteralPath $Path).Path
}

# Reads a nested XML value without exposing XPath complexity to processing phases.
function Get-XmlValue {
    param(
        [Parameter(Mandatory)][System.Xml.XmlNode]$Node,
        [Parameter(Mandatory)][string]$XPath
    )
    $selected = $Node.SelectSingleNode($XPath)
    if ($null -eq $selected) { return $null }
    return $selected.InnerText.Trim()
}

# Converts an XML application into a compact neutral object used by validation and payload builders.
function ConvertFrom-BrokerApplicationXml {
    param([Parameter(Mandatory)][System.Xml.XmlElement]$Application)

    $owners = foreach ($owner in $Application.SelectNodes('./Owners/Owner')) {
        [pscustomobject]@{
            ClientReference = $owner.GetAttribute('clientReference')
            Role            = $owner.GetAttribute('role')
            GivenName       = Get-XmlValue -Node $owner -XPath './Name/Given'
            FamilyName      = Get-XmlValue -Node $owner -XPath './Name/Family'
            DateOfBirth     = Get-XmlValue -Node $owner -XPath './DateOfBirth'
            Email           = Get-XmlValue -Node $owner -XPath './Email'
            IdType          = $owner.SelectSingleNode('./Identification').GetAttribute('type')
            IdExpiry        = $owner.SelectSingleNode('./Identification').GetAttribute('expiresOn')
        }
    }

    $term = $Application.SelectSingleNode('./TermDeposit')
    [pscustomobject]@{
        ApplicationId = $Application.GetAttribute('applicationId')
        Owners        = @($owners)
        Product       = $term.GetAttribute('product')
        Amount        = [decimal]$term.GetAttribute('amount')
        Currency      = $term.GetAttribute('currency')
        TermMonths    = [int]$term.GetAttribute('termMonths')
        Rate          = [decimal]$term.GetAttribute('interestRate')
    }
}

# Returns all blocking validation reasons so one review can address the full application.
function Test-BrokerApplication {
    param(
        [Parameter(Mandatory)][pscustomobject]$Application,
        [Parameter(Mandatory)][hashtable]$Rules
    )

    $reasons = [System.Collections.Generic.List[string]]::new()
    if ([string]::IsNullOrWhiteSpace($Application.ApplicationId)) { $reasons.Add('Application identifier is required.') }
    if ($Application.Owners.Count -eq 0) { $reasons.Add('At least one owner is required.') }
    if (-not ($Application.Owners.Role -contains 'Primary')) { $reasons.Add('A primary owner is required.') }
    if ($Application.Amount -le 0) { $reasons.Add('Deposit amount must be greater than zero.') }

    foreach ($owner in $Application.Owners) {
        if ([string]::IsNullOrWhiteSpace($owner.GivenName) -or [string]::IsNullOrWhiteSpace($owner.FamilyName)) {
            $reasons.Add("Owner $($owner.ClientReference) requires a complete name.")
        }
        if ($owner.IdType -notin $Rules.AllowedIdTypes) {
            $reasons.Add("Owner $($owner.ClientReference) has an unsupported identification type.")
        }
        $birthDate = [datetime]::MinValue
        if (-not [datetime]::TryParse($owner.DateOfBirth, [ref]$birthDate)) {
            $reasons.Add("Owner $($owner.ClientReference) has an invalid birth date.")
        }
        elseif ($birthDate.AddYears($Rules.MinimumAge) -gt (Get-Date)) {
            $reasons.Add("Owner $($owner.ClientReference) does not meet the minimum age rule.")
        }
    }
    return @($reasons)
}

# Builds metadata-only operation plans; sensitive source values never enter audit output.
function New-OperationPlan {
    param([Parameter(Mandatory)][pscustomobject]$Application)

    $operations = [System.Collections.Generic.List[object]]::new()
    foreach ($owner in $Application.Owners) {
        $operations.Add([pscustomobject]@{ Type = 'Customer'; Reference = $owner.ClientReference; DependsOn = @() })
        $operations.Add([pscustomobject]@{ Type = 'Membership'; Reference = $owner.ClientReference; DependsOn = @("Customer:$($owner.ClientReference)") })
    }
    $operations.Add([pscustomobject]@{ Type = 'FundingAccount'; Reference = $Application.ApplicationId; DependsOn = @('PrimaryMembership') })
    $operations.Add([pscustomobject]@{ Type = 'TermDeposit'; Reference = $Application.ApplicationId; DependsOn = @('FundingAccount') })
    if ($Application.Owners.Count -gt 1) {
        $operations.Add([pscustomobject]@{ Type = 'JointOwnership'; Reference = $Application.ApplicationId; DependsOn = @('TermDeposit', 'AllCustomers') })
    }
    $operations.Add([pscustomobject]@{ Type = 'OpeningPosting'; Reference = $Application.ApplicationId; DependsOn = @('TermDeposit', 'FundingAccount') })
    return @($operations)
}

# Sends one metadata-only mock request with correlation and idempotency headers.
function Invoke-PlannedOperation {
    param(
        [Parameter(Mandatory)][pscustomobject]$Operation,
        [Parameter(Mandatory)][hashtable]$ApiConfig,
        [Parameter(Mandatory)][string]$CorrelationId,
        [Parameter(Mandatory)][string]$Token
    )

    $headers = @{
        Authorization     = "Bearer $Token"
        'X-Correlation-Id' = $CorrelationId
        'Idempotency-Key' = "$CorrelationId-$($Operation.Type)-$($Operation.Reference)"
    }
    $body = @{ operationType = $Operation.Type; reference = $Operation.Reference } | ConvertTo-Json
    Invoke-RestMethod -Method Post -Uri "$($ApiConfig.BaseUri)/operations" -Headers $headers -Body $body -ContentType 'application/json' -TimeoutSec $ApiConfig.TimeoutSeconds
}

# Executes the validated operation plan only after explicit write authorization and host checks.
function Invoke-OperationPlan {
    param(
        [Parameter(Mandatory)][object[]]$Operations,
        [Parameter(Mandatory)][hashtable]$ApiConfig,
        [Parameter(Mandatory)][string]$CorrelationId,
        [switch]$EnableWrites
    )

    if (-not $EnableWrites) {
        return @($Operations | ForEach-Object { [pscustomobject]@{ Type = $_.Type; Status = 'PLANNED' } })
    }

    $hostName = ([uri]$ApiConfig.BaseUri).Host
    if ($hostName -notin $ApiConfig.AllowHosts) { throw "API host '$hostName' is not allow-listed." }
    $token = [Environment]::GetEnvironmentVariable($ApiConfig.CredentialEnvName)
    if ([string]::IsNullOrWhiteSpace($token)) { throw "Required API credential environment variable is not set." }

    return @($Operations | ForEach-Object {
        $response = Invoke-PlannedOperation -Operation $_ -ApiConfig $ApiConfig -CorrelationId $CorrelationId -Token $token
        [pscustomobject]@{ Type = $_.Type; Status = $response.status; ResourceId = $response.resourceId }
    })
}

# Writes a privacy-safe batch record containing counts, statuses, and review reasons only.
function Write-AuditRecord {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][pscustomobject]$Record
    )
    $Record | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $Path -Encoding utf8
}

# Major phase: initialize configuration and output locations.
$configuration = Import-PowerShellDataFile -LiteralPath $ConfigPath
$correlationId = [guid]::NewGuid().ToString()
$auditPath = Ensure-Folder -Path $configuration.Output.AuditPath
$archivePath = Ensure-Folder -Path $configuration.Output.ArchivePath
$quarantinePath = Ensure-Folder -Path $configuration.Output.QuarantinePath

if ($DryRun -and $EnableApiWrites) { throw 'DryRun and EnableApiWrites cannot be used together.' }
$permitWrites = $EnableApiWrites -and -not $DryRun

# Major phase: parse, validate, execute, and route each file independently.
$files = @(Get-ChildItem -LiteralPath $InputPath -Filter $configuration.Inbound.FilePattern -File)
if ($files.Count -eq 0) { throw "No inbound XML files were found in '$InputPath'." }

foreach ($file in $files) {
    $fileStatus = 'FAILED'
    $applicationAudits = [System.Collections.Generic.List[object]]::new()
    try {
        Log "Processing '$($file.Name)' with correlation ID $correlationId."
        [xml]$document = Get-Content -LiteralPath $file.FullName -Raw -Encoding utf8
        $applications = @($document.SelectNodes('/BrokerDepositBatch/Application'))
        if ($applications.Count -eq 0) { throw 'The XML file contains no applications.' }

        foreach ($applicationNode in $applications) {
            $application = ConvertFrom-BrokerApplicationXml -Application $applicationNode
            $blockReasons = @(Test-BrokerApplication -Application $application -Rules $configuration.Processing)
            if ($blockReasons.Count -gt 0) {
                $applicationAudits.Add([pscustomobject]@{ ApplicationId = $application.ApplicationId; Status = 'BLOCKED'; Reasons = $blockReasons; Operations = @() })
                continue
            }

            $plan = @(New-OperationPlan -Application $application)
            $results = @(Invoke-OperationPlan -Operations $plan -ApiConfig $configuration.Api -CorrelationId $correlationId -EnableWrites:$permitWrites)
            $applicationAudits.Add([pscustomobject]@{ ApplicationId = $application.ApplicationId; Status = $(if ($permitWrites) { 'SUCCESS' } else { 'PLANNED' }); Reasons = @(); Operations = $results })
        }

        if ($applicationAudits.Status -contains 'BLOCKED') { throw 'One or more applications failed validation.' }
        $fileStatus = $(if ($permitWrites) { 'SUCCESS' } else { 'PLANNED' })
    }
    catch {
        LogError -Message $_.Exception.Message
        $applicationAudits.Add([pscustomobject]@{ ApplicationId = $null; Status = 'FAILED'; Reasons = @($_.Exception.Message); Operations = @() })
    }
    finally {
        $auditRecord = [pscustomobject]@{
            CorrelationId = $correlationId
            FileName      = $file.Name
            Status        = $fileStatus
            ProcessedAt   = (Get-Date).ToUniversalTime().ToString('o')
            Applications  = @($applicationAudits)
        }
        Write-AuditRecord -Path (Join-Path $auditPath "$($file.BaseName)-$correlationId.json") -Record $auditRecord

        $destination = if ($fileStatus -in @('SUCCESS', 'PLANNED')) { $archivePath } else { $quarantinePath }
        Copy-Item -LiteralPath $file.FullName -Destination (Join-Path $destination $file.Name) -Force
    }
}

Log "Broker-deposit processing completed with correlation ID $correlationId."
