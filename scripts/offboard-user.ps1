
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
# 1. Paths and evidence preparation
# --------------------------------------------------

$EvidenceDir = Join-Path (Split-Path -Parent $PSScriptRoot) "evidence"

if (-not (Test-Path $EvidenceDir)) {
    New-Item -ItemType Directory -Path $EvidenceDir -Force | Out-Null
}

$BeforeGroupFile = Join-Path $EvidenceDir "$EvidenceName-groups-before.txt"
$AfterGroupFile  = Join-Path $EvidenceDir "$EvidenceName-groups-after.txt"
$BeforeRbacFile  = Join-Path $EvidenceDir "$EvidenceName-rbac-before.json"
$AfterRbacFile   = Join-Path $EvidenceDir "$EvidenceName-rbac-after.json"
$ResultFile      = Join-Path $EvidenceDir "$EvidenceName-result.md"

$EvidenceFiles = @(
    $BeforeGroupFile,
    $AfterGroupFile,
    $BeforeRbacFile,
    $AfterRbacFile,
    $ResultFile
)

foreach ($File in $EvidenceFiles) {
    if (Test-Path $File) {
        throw "Evidence file already exists: $File. Use a new EvidenceName."
    }
}

# --------------------------------------------------
# 2. Reusable Azure CLI execution function
# --------------------------------------------------

function Invoke-AzCli {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string[]]$Arguments
    )

    if (-not (Get-Command az -CommandType Application -ErrorAction SilentlyContinue)) {
        throw "Azure CLI is not installed or cannot be found in PATH."
    }

    $Output = @(& az @Arguments 2>&1)
    $ExitCode = $LASTEXITCODE

    $OutputText = ($Output | ForEach-Object {
        $_.ToString()
    }) -join [Environment]::NewLine

    if ($ExitCode -ne 0) {
        throw @"
Azure CLI command failed.
Command: az $($Arguments -join ' ')
Exit code: $ExitCode
Output:
$OutputText
"@
    }

    return $OutputText
}

# --------------------------------------------------
# 3. Helper functions
# --------------------------------------------------

function ConvertTo-IdArray {
    param([string]$Output)

    return @(
        $Output -split '\r?\n' |
        ForEach-Object { $_.Trim() } |
        Where-Object { $_ -ne "" }
    )
}

function Get-RbacAssignments {
    param([string]$Json)

    $Parsed = ConvertFrom-Json -InputObject $Json -ErrorAction Stop

    return @($Parsed)
}

function Get-RbacKeys {
    param([object[]]$Assignments)

    return @(
        $Assignments | ForEach-Object {
            "$($_.PrincipalId)|$($_.RoleId)|$($_.Scope)"
        } | Sort-Object
    )
}

# --------------------------------------------------
# 4. Initialize execution state
# --------------------------------------------------

$Status = "INDETERMINATE"
$FailureReason = ""
$ActionTaken = "No removal attempted"
$UserId = ""
$GroupId = ""
$IsMemberBefore = $null
$IsMemberAfter = $null
$RbacPreserved = $false

$RbacBefore = @()
$RbacAfter = @()

Write-Host "========================================"
Write-Host " Verdant Pay IAM - User Offboarding"
Write-Host "========================================"

try {

    # ----------------------------------------------
    # 5. Preflight: resolve user and group
    # ----------------------------------------------

    Write-Host "[1/6] Resolving user..." -ForegroundColor Cyan

    $UserId = Invoke-AzCli -Arguments @(
        "ad", "user", "show",
        "--id", $UserUpn,
        "--query", "id",
        "-o", "tsv"
    )

    if ([string]::IsNullOrWhiteSpace($UserId)) {
        throw "User lookup returned no object ID: $UserUpn"
    }

    $UserId = $UserId.Trim()

    Write-Host "User resolved successfully." -ForegroundColor Green

    Write-Host "[2/6] Resolving group..." -ForegroundColor Cyan

    $GroupId = Invoke-AzCli -Arguments @(
        "ad", "group", "show",
        "--group", $GroupName,
        "--query", "id",
        "-o", "tsv"
    )

    if ([string]::IsNullOrWhiteSpace($GroupId)) {
        throw "Group lookup returned no object ID: $GroupName"
    }

    $GroupId = $GroupId.Trim()

    Write-Host "Group resolved successfully." -ForegroundColor Green

    # ----------------------------------------------
    # 6. Capture BEFORE state
    # ----------------------------------------------

    Write-Host "[3/6] Capturing BEFORE state..." -ForegroundColor Cyan

    $MembersBeforeOutput = Invoke-AzCli -Arguments @(
        "ad", "group", "member", "list",
        "--group", $GroupId,
        "--query", "[].id",
        "-o", "tsv"
    )

    $MemberIdsBefore = ConvertTo-IdArray $MembersBeforeOutput
    $IsMemberBefore = $MemberIdsBefore -contains $UserId

    $BeforeMembersTable = Invoke-AzCli -Arguments @(
        "ad", "group", "member", "list",
        "--group", $GroupId,
        "--query", "[].{Name:displayName,UPN:userPrincipalName,ID:id}",
        "-o", "table"
    )

    $BeforeMembersTable |
        Out-File $BeforeGroupFile -Encoding utf8

    $BeforeRbacJson = Invoke-AzCli -Arguments @(
        "role", "assignment", "list",
        "--scope", $Scope,
        "--assignee", $GroupId,
        "--query", "[].{RoleId:roleDefinitionId,PrincipalId:principalId,Scope:scope}",
        "-o", "json"
    )

    $RbacBefore = Get-RbacAssignments $BeforeRbacJson

    $BeforeRbacJson |
        Out-File $BeforeRbacFile -Encoding utf8

    # Do not remove the user if the expected group RBAC
    # assignment cannot be established.

    if ($RbacBefore.Count -eq 0) {
        throw "Preflight failed: no group RBAC assignment was found at the specified scope."
    }

    Write-Host "Membership before: $IsMemberBefore"
    Write-Host "Group RBAC assignments found: $($RbacBefore.Count)"

    # ----------------------------------------------
    # 7. Guarded, idempotent removal
    # ----------------------------------------------

    Write-Host "[4/6] Evaluating removal..." -ForegroundColor Cyan

    if (-not $IsMemberBefore) {

        Write-Host "User is already absent from the group." -ForegroundColor Yellow
        $ActionTaken = "User was already absent; no removal was necessary."

    }
    elseif (-not $Apply) {

        $Status = "PREFLIGHT_ONLY"
        $ActionTaken = "Membership confirmed. Removal not performed because -Apply was not supplied."

        Write-Warning "Preflight passed. No changes were made. Supply -Apply to authorize removal."

    }
    else {

        Write-Host "Removing user from specified group..." -ForegroundColor Cyan

        Invoke-AzCli -Arguments @(
            "ad", "group", "member", "remove",
            "--group", $GroupId,
            "--member-id", $UserId
        )

        $ActionTaken = "Removal command completed successfully."

    }

    # ----------------------------------------------
    # 8. Independent postcondition verification
    # ----------------------------------------------

    if ($Status -ne "PREFLIGHT_ONLY") {

        Write-Host "[5/6] Independently verifying final state..." -ForegroundColor Cyan

        $MembersAfterOutput = Invoke-AzCli -Arguments @(
            "ad", "group", "member", "list",
            "--group", $GroupId,
            "--query", "[].id",
            "-o", "tsv"
        )

        $MemberIdsAfter = ConvertTo-IdArray $MembersAfterOutput
        $IsMemberAfter = $MemberIdsAfter -contains $UserId

        $AfterMembersTable = Invoke-AzCli -Arguments @(
            "ad", "group", "member", "list",
            "--group", $GroupId,
            "--query", "[].{Name:displayName,UPN:userPrincipalName,ID:id}",
            "-o", "table"
        )

        $AfterMembersTable |
            Out-File $AfterGroupFile -Encoding utf8

        # Retrieve RBAC independently after the operation.

        $AfterRbacJson = Invoke-AzCli -Arguments @(
            "role", "assignment", "list",
            "--scope", $Scope,
            "--assignee", $GroupId,
            "--query", "[].{RoleId:roleDefinitionId,PrincipalId:principalId,Scope:scope}",
            "-o", "json"
        )

        $RbacAfter = Get-RbacAssignments $AfterRbacJson

        $AfterRbacJson |
            Out-File $AfterRbacFile -Encoding utf8

        # Compare the original assignment set with the final set.

        $BeforeRbacKeys = Get-RbacKeys $RbacBefore
        $AfterRbacKeys = Get-RbacKeys $RbacAfter

        $RbacPreserved = (
            $BeforeRbacKeys.Count -gt 0 -and
            $AfterRbacKeys.Count -gt 0 -and
            (Compare-Object $BeforeRbacKeys $AfterRbacKeys).Count -eq 0
        )

        Write-Host "Membership after: $IsMemberAfter"
        Write-Host "Original group RBAC assignments preserved: $RbacPreserved"

        if ($IsMemberAfter) {

            $Status = "FAILED"
            $FailureReason = "The user remains a member of the specified group."

        }
        elseif (-not $RbacPreserved) {

            $Status = "FAILED"
            $FailureReason = "The original group RBAC assignment set was not preserved."

        }
        else {

            $Status = "VERIFIED"

        }
    }
}
catch {

    # A failed Azure query or incomplete verification must
    # never be represented as successful offboarding.

    if ($Status -ne "FAILED") {
        $Status = "INDETERMINATE"
    }

    $FailureReason = $_.Exception.Message

    Write-Error "Offboarding result: $Status. $FailureReason" -ErrorAction Continue
}

# --------------------------------------------------
# 9. Write the final evidence report
# --------------------------------------------------

$Timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"

$Report = @"
# Verdant Pay IAM Offboarding Evidence

## Target

- User UPN: $UserUpn
- User Object ID: $UserId
- Group: $GroupName
- Group Object ID: $GroupId
- Azure scope: $Scope

## Execution

- Action: $ActionTaken
- Apply switch supplied: $([bool]$Apply)
- Membership before: $IsMemberBefore
- Membership after: $IsMemberAfter

## RBAC Verification

- Original assignment count: $($RbacBefore.Count)
- Final assignment count: $($RbacAfter.Count)
- Original assignments preserved: $RbacPreserved

## Result

**$Status**

$FailureReason

## Scope limitation

This verification covers membership in the specified group and the
specified group's RBAC assignments at the supplied scope. It does
not establish that all other possible access paths have been removed.

## Timestamp

$Timestamp
"@

$Report | Out-File $ResultFile -Encoding utf8

Write-Host ""
Write-Host "========================================"
Write-Host " OFFBOARDING RESULT: $Status"
Write-Host "========================================"

Write-Host "Result report: $ResultFile"

if ($Status -eq "FAILED" -or $Status -eq "INDETERMINATE") {
    throw "Offboarding did not achieve verified success. Status: $Status"
}
