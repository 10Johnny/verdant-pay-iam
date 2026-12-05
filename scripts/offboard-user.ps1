
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$UserUpn,

    [Parameter(Mandatory = $true)]
    [string]$GroupName,

    [Parameter(Mandatory = $true)]
    [string]$Scope,

    [string]$EvidenceName = "offboarding",

    # Explicit permission to perform the removal.
    [switch]$Apply
)

$ErrorActionPreference = "Stop"

# --------------------------------------------------
# 1. Import required modules
# --------------------------------------------------

$CoreModule = Join-Path $PSScriptRoot "Offboarding.Core.psm1"
$WorkflowModule = Join-Path $PSScriptRoot "Offboarding.Workflow.psm1"

foreach ($ModulePath in @($CoreModule, $WorkflowModule)) {
    if (-not (Test-Path -LiteralPath $ModulePath -PathType Leaf)) {
        throw "Required module not found: $ModulePath"
    }
}

# Import workflow first. It imports the core module internally.
Import-Module $WorkflowModule -Force -ErrorAction Stop

# Import core into the main script's scope afterwards.
Import-Module $CoreModule -Force -ErrorAction Stop

# Resolve the Azure CLI wrapper.
$AzCommand = Get-Command Invoke-AzCli -ErrorAction Stop

# The workflow calls this wrapper for every Azure CLI operation.
$AzInvoker = {
    param([string[]]$Arguments)

    & $AzCommand -Arguments $Arguments
}

# --------------------------------------------------
# 2. Validate evidence name and prepare evidence paths
# --------------------------------------------------

if ($EvidenceName -notmatch '^[a-zA-Z0-9_-]+$') {
    throw "EvidenceName may contain only letters, numbers, hyphens and underscores."
}

$EvidenceDir = Join-Path (Split-Path -Parent $PSScriptRoot) "evidence"

if (-not (Test-Path -LiteralPath $EvidenceDir)) {
    New-Item -ItemType Directory -Path $EvidenceDir -Force |
        Out-Null
}

$BeforeGroupFile = Join-Path $EvidenceDir "$EvidenceName-groups-before.json"
$AfterGroupFile  = Join-Path $EvidenceDir "$EvidenceName-groups-after.json"
$BeforeRbacFile  = Join-Path $EvidenceDir "$EvidenceName-rbac-before.json"
$AfterRbacFile   = Join-Path $EvidenceDir "$EvidenceName-rbac-after.json"
$ResultFile      = Join-Path $EvidenceDir "$EvidenceName-result.md"

$EvidenceFiles = @(
    $BeforeGroupFile
    $AfterGroupFile
    $BeforeRbacFile
    $AfterRbacFile
    $ResultFile
)

foreach ($File in $EvidenceFiles) {
    if (Test-Path -LiteralPath $File) {
        throw "Evidence file already exists: $File. Use a new EvidenceName."
    }
}

# --------------------------------------------------
# 3. Display execution information
# --------------------------------------------------

Write-Host "========================================"
Write-Host " Verdant Pay IAM - User Offboarding"
Write-Host "========================================"

Write-Host "User: $UserUpn"
Write-Host "Group: $GroupName"
Write-Host "Scope: $Scope"
Write-Host "Apply supplied: $([bool]$Apply)"
Write-Host ""

if (-not $Apply) {
    Write-Host "SAFE MODE: No removal will be authorized." -ForegroundColor Yellow
}
else {
    Write-Warning "APPLY MODE: A group membership removal may be attempted."
}

# --------------------------------------------------
# 4. Execute the reusable workflow
# --------------------------------------------------

$Result = Invoke-OffboardingWorkflow `
    -UserUpn $UserUpn `
    -GroupName $GroupName `
    -Scope $Scope `
    -Apply:$Apply `
    -AzCliInvoker $AzInvoker

# --------------------------------------------------
# 5. Extract structured evidence
# --------------------------------------------------

$Timestamp = $Result.Timestamp

if ([string]::IsNullOrWhiteSpace([string]$Timestamp)) {
    $Timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
}

$MemberIdsBefore = @($Result.MemberIdsBefore)
$MemberIdsAfter  = @($Result.MemberIdsAfter)

$RbacBefore = @($Result.RbacBefore)
$RbacAfter  = @($Result.RbacAfter)


# --------------------------------------------------
# 6. Write membership snapshots
# --------------------------------------------------

ConvertTo-Json -InputObject @($MemberIdsBefore) -Depth 10 |
    Out-File $BeforeGroupFile -Encoding utf8

ConvertTo-Json -InputObject @($MemberIdsAfter) -Depth 10 |
    Out-File $AfterGroupFile -Encoding utf8

# --------------------------------------------------
# 7. Write RBAC snapshots
# --------------------------------------------------

ConvertTo-Json -InputObject @($RbacBefore) -Depth 10 |
    Out-File $BeforeRbacFile -Encoding utf8

ConvertTo-Json -InputObject @($RbacAfter) -Depth 10 |
    Out-File $AfterRbacFile -Encoding utf8

# --------------------------------------------------
# 8. Prepare report values
# --------------------------------------------------

if ($null -eq $Result.IsMemberAfter) {
    $MembershipAfterText = "Not verified"
}
else {
    $MembershipAfterText = [string]$Result.IsMemberAfter
}

if ($null -eq $Result.RbacPreserved) {
    $RbacPreservedText = "Not evaluated"
}
else {
    $RbacPreservedText = [string]$Result.RbacPreserved
}

$RbacVerifiedText = [string]$Result.RbacVerified

if ([string]::IsNullOrWhiteSpace([string]$Result.FailureReason)) {
    $FailureReasonText = "None reported"
}
else {
    $FailureReasonText = $Result.FailureReason
}

if ([string]::IsNullOrWhiteSpace([string]$Result.WarningMessage)) {
    $WarningText = "None"
}
else {
    $WarningText = $Result.WarningMessage
}

if ([string]::IsNullOrWhiteSpace([string]$Result.RemovalCommandError)) {
    $RemovalErrorText = "None"
}
else {
    $RemovalErrorText = $Result.RemovalCommandError
}

# --------------------------------------------------
# 9. Generate final Markdown evidence report
# --------------------------------------------------

$Report = @"
# Verdant Pay IAM Offboarding Evidence

## 1. Target Information

- User UPN: $($Result.UserUpn)
- User Object ID: $($Result.UserId)
- Group: $($Result.GroupName)
- Group Object ID: $($Result.GroupId)
- Azure scope: $($Result.Scope)

## 2. Execution Details

- Execution timestamp: $Timestamp
- Apply switch supplied: $($Result.ApplySupplied)
- Action taken: $($Result.ActionTaken)
- Final status: **$($Result.Status)**

## 3. Membership Verification

- Membership before: $($Result.IsMemberBefore)
- Membership after: $MembershipAfterText
- Members before snapshot: $([System.IO.Path]::GetFileName($BeforeGroupFile))
- Members after snapshot: $([System.IO.Path]::GetFileName($AfterGroupFile))

## 4. RBAC Verification

- Original assignment count: $($Result.RbacBeforeCount)
- Final assignment count: $($Result.RbacAfterCount)
- RBAC verification performed: $RbacVerifiedText
- Original assignments preserved: $RbacPreservedText
- RBAC before snapshot: $([System.IO.Path]::GetFileName($BeforeRbacFile))
- RBAC after snapshot: $([System.IO.Path]::GetFileName($AfterRbacFile))

## 5. Errors and Warnings

- Removal command error: $RemovalErrorText
- Warning: $WarningText
- Failure reason: $FailureReasonText

## 6. Scope and Limitations

This verification covers membership in the specified Microsoft Entra ID group and the specified group's Azure RBAC assignments at the supplied scope.

It does not establish that all other possible access paths have been removed. Other groups, direct role assignments, application permissions, credentials, and external access mechanisms are outside this workflow's verification scope.

A successful result confirms only the postconditions explicitly checked by this workflow.

## 7. Evidence Files

- Membership before: $BeforeGroupFile
- Membership after: $AfterGroupFile
- RBAC before: $BeforeRbacFile
- RBAC after: $AfterRbacFile
- Result report: $ResultFile

## 8. Final Result

**$($Result.Status)**

Generated: $Timestamp
"@

$Report |
    Out-File $ResultFile -Encoding utf8

# --------------------------------------------------
# 10. Display final result
# --------------------------------------------------

Write-Host ""
Write-Host "========================================"
Write-Host " OFFBOARDING RESULT: $($Result.Status)"
Write-Host "========================================"

Write-Host "Membership before: $($Result.IsMemberBefore)"
Write-Host "Membership after: $MembershipAfterText"
Write-Host "RBAC verified: $RbacVerifiedText"
Write-Host "RBAC preserved: $RbacPreservedText"

Write-Host ""
Write-Host "Evidence generated:" -ForegroundColor Green
Write-Host $BeforeGroupFile
Write-Host $AfterGroupFile
Write-Host $BeforeRbacFile
Write-Host $AfterRbacFile
Write-Host $ResultFile

if ($Result.Status -eq "PREFLIGHT_ONLY") {
    Write-Warning "Preflight completed. No membership removal was performed."
}

if ($Result.Status -eq "FAILED" -or $Result.Status -eq "INDETERMINATE") {
    throw "Offboarding did not achieve verified success. Status: $($Result.Status)"
}
