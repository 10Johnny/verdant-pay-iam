function Get-VerdantRbacFingerprint {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [AllowEmptyCollection()]
        [object[]]$Assignments
    )

    $fields = @(
        'principalId',
        'principalType',
        'roleDefinitionId',
        'roleDefinitionName',
        'scope',
        'condition',
        'conditionVersion',
        'description',
        'canDelegate',
        'name',
        'id'
    )

    $normalized = foreach ($assignment in $Assignments) {
        $entry = [ordered]@{}

        foreach ($field in $fields) {
            $property = $assignment.PSObject.Properties[$field]

            if ($null -ne $property) {
                $entry[$field] = $property.Value
            }
        }

        ConvertTo-Json -InputObject $entry -Depth 20 -Compress
    }

    return @($normalized | Sort-Object)
}

function Write-VerdantEvidenceReport {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$EvidenceName,

        [Parameter(Mandatory)]
        [string]$Report
    )

    if ($EvidenceName -notmatch '^[a-zA-Z0-9][a-zA-Z0-9._-]{0,79}$') {
        throw 'EvidenceName must contain only letters, numbers, dots, underscores or hyphens.'
    }

    $evidenceDirectory = Join-Path $PSScriptRoot '../evidence'

    New-Item -ItemType Directory -Force -Path $evidenceDirectory |
        Out-Null

    $reportPath = Join-Path $evidenceDirectory "$EvidenceName-result.md"

    Set-Content -Path $reportPath -Value $Report -Encoding utf8

    return $reportPath
}

function Invoke-VerdantOffboardingWorkflow {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$UserUpn,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$GroupName,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Scope,

        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$EvidenceName,

        [switch]$Apply
    )

    # Validate evidence naming before making any Azure calls.
    if ($EvidenceName -notmatch '^[a-zA-Z0-9][a-zA-Z0-9._-]{0,79}$') {
        throw 'EvidenceName must contain only letters, numbers, dots, underscores or hyphens.'
    }

    Import-Module (Join-Path $PSScriptRoot './VerdantPay.Offboarding.Core.psm1')

    $userId = $null
    $groupId = $null
    $membersBefore = @()
    $membersAfter = @()
    $rbacBefore = @()
    $rbacAfter = @()

    $userIsMemberBefore = $null
    $userIsMemberAfter = $null

    $removalAttempted = $false
    $removalCommandSucceeded = $false
    $removalError = $null
    $verificationError = $null
    $rbacPreserved = $null
    $membershipVerified = $null
    $verified = $false

    $status = 'INDETERMINATE'
    $actionTaken = 'No removal attempted'
    $warning = $null

    # ---------------------------------------------------------
    # 1. Preflight: resolve identities and capture initial state
    # ---------------------------------------------------------

    try {
        Write-Host 'Starting Verdant Pay IAM offboarding preflight...'

        $userId = Get-VerdantUserId -UserUpn $UserUpn
        $groupId = Get-VerdantGroupId -GroupName $GroupName

        $membersBefore = @(
            Get-VerdantGroupMembers -GroupId $groupId
        )

        $rbacBefore = @(
            Get-VerdantGroupRoleAssignments `
                -GroupId $groupId `
                -Scope $Scope
        )

        $userIsMemberBefore = $membersBefore -contains $userId

        Write-Host "Resolved user ID: $userId"
        Write-Host "Resolved group ID: $groupId"
        Write-Host "User is currently a group member: $userIsMemberBefore"
        Write-Host "RBAC assignments found: $($rbacBefore.Count)"
    }
    catch {
        $status = 'INDETERMINATE'
        $actionTaken = 'Preflight failed. No removal was attempted.'
        $verificationError = $_.Exception.Message
    }

    # ---------------------------------------------------------
    # 2. Dry-run: never execute the removal command
    # ---------------------------------------------------------

    if ($null -eq $verificationError -and -not $Apply) {
        $status = 'DRY RUN - NOT APPLIED'
        $actionTaken = 'Preflight completed. No membership change was attempted.'

        $report = @"
# Verdant Pay IAM Offboarding Report

- **Status:** $status
- **User UPN:** $UserUpn
- **User ID:** $userId
- **Group:** $GroupName
- **Group ID:** $groupId
- **Scope:** $Scope
- **User was a member:** $userIsMemberBefore
- **RBAC assignments before:** $($rbacBefore.Count)
- **Apply requested:** No
- **Removal attempted:** No
- **Removal command succeeded:** No
- **Membership changed:** No
- **Membership verification:** Not performed
- **RBAC preservation after operation:** Not evaluated
- **Post-operation verification:** Not performed

## Action

$actionTaken

## Limitation

A dry-run does not demonstrate that offboarding has occurred.
"@

        $reportPath = Write-VerdantEvidenceReport `
            -EvidenceName $EvidenceName `
            -Report $report

        return [pscustomobject]@{
            Status = $status
            Applied = $false
            RemovalAttempted = $false
            RemovalCommandSucceeded = $false
            Verified = $false
            UserId = $userId
            GroupId = $groupId
            MembershipVerified = $null
            RbacPreserved = $null
            RbacAssignmentsBefore = $rbacBefore.Count
            EvidencePath = $reportPath
            FailureReason = $null
        }
    }

    # ---------------------------------------------------------
    # 3. Apply: attempt removal only with explicit authorisation
    # ---------------------------------------------------------

    if ($null -eq $verificationError -and $Apply) {
        if ($userIsMemberBefore) {
            $removalAttempted = $true

            try {
                Write-Host 'Applying explicitly authorised membership removal...'

                $removalCommandSucceeded = Remove-VerdantGroupMember `
                    -GroupId $groupId `
                    -UserId $userId `
                    -Apply `
                    -Confirm:$false

                $actionTaken = 'Removal command completed without reporting an error.'
            }
            catch {
                $removalError = $_.Exception.Message
                $actionTaken = 'Removal command reported an error. Independent verification will continue.'
                $warning = 'The removal command failed or reported an error. The final state must be determined independently.'
            }
        }
        else {
            $actionTaken = 'User was already absent. No removal was necessary.'
        }

        # -----------------------------------------------------
        # 4. Independently verify membership and RBAC state
        # -----------------------------------------------------

        try {
            $membersAfter = @(
                Get-VerdantGroupMembers -GroupId $groupId
            )

            $rbacAfter = @(
                Get-VerdantGroupRoleAssignments `
                    -GroupId $groupId `
                    -Scope $Scope
            )

            $userIsMemberAfter = $membersAfter -contains $userId
            $membershipVerified = -not $userIsMemberAfter

            $beforeFingerprint = @(
                Get-VerdantRbacFingerprint -Assignments $rbacBefore
            )

            $afterFingerprint = @(
                Get-VerdantRbacFingerprint -Assignments $rbacAfter
            )

            $differences = @(
                Compare-Object `
                    -ReferenceObject $beforeFingerprint `
                    -DifferenceObject $afterFingerprint
            )

            # Empty RBAC sets are valid if both states are empty.
            $rbacPreserved = ($differences.Count -eq 0)

            $verified = $membershipVerified -and $rbacPreserved

            if ($verified) {
                $status = 'VERIFIED'

                if ($removalError) {
                    $warning = 'The removal command reported an error, but independent verification confirmed both postconditions.'
                }
            }
            else {
                $status = 'VERIFICATION FAILED'

                if (-not $membershipVerified) {
                    $verificationError = 'The user remains a member of the group.'
                }
                elseif (-not $rbacPreserved) {
                    $verificationError = 'The original group RBAC assignment set was not preserved.'
                }
            }
        }
        catch {
            $status = 'INDETERMINATE'
            $verified = $false
            $verificationError = "Post-operation verification could not be completed: $($_.Exception.Message)"
        }
    }

    # ---------------------------------------------------------
    # 5. Record evidence for preflight and applied outcomes
    # ---------------------------------------------------------

    if ($null -ne $verificationError -and -not $Apply) {
        $status = 'INDETERMINATE'
    }

    $report = @"
# Verdant Pay IAM Offboarding Report

- **Status:** $status
- **User UPN:** $UserUpn
- **User ID:** $userId
- **Group:** $GroupName
- **Group ID:** $groupId
- **Scope:** $Scope
- **Apply requested:** $([bool]$Apply)
- **Removal attempted:** $removalAttempted
- **Removal command succeeded:** $removalCommandSucceeded
- **User was a member before:** $userIsMemberBefore
- **User is a member after:** $userIsMemberAfter
- **Membership verification:** $membershipVerified
- **RBAC assignments before:** $($rbacBefore.Count)
- **RBAC assignments after:** $($rbacAfter.Count)
- **RBAC preservation:** $rbacPreserved
- **Overall verification:** $verified

## Action

$actionTaken

## Removal command error

$removalError

## Verification or preflight error

$verificationError

## Warning

$warning

## Evidence limitation

This report records the Azure CLI responses observed during execution.
It does not independently establish effective access through other groups,
direct role assignments, inherited roles or other identity paths.
"@

    $reportPath = Write-VerdantEvidenceReport `
        -EvidenceName $EvidenceName `
        -Report $report

    [pscustomobject]@{
        Status = $status
        Applied = $removalCommandSucceeded
        RemovalAttempted = $removalAttempted
        RemovalCommandSucceeded = $removalCommandSucceeded
        Verified = $verified
        MembershipVerified = $membershipVerified
        RbacPreserved = $rbacPreserved
        UserId = $userId
        GroupId = $groupId
        RbacAssignmentsBefore = $rbacBefore.Count
        RbacAssignmentsAfter = $rbacAfter.Count
        EvidencePath = $reportPath
        RemovalError = $removalError
        FailureReason = $verificationError
        Warning = $warning
    }
}

Export-ModuleMember -Function @(
    'Get-VerdantRbacFingerprint',
    'Write-VerdantEvidenceReport',
    'Invoke-VerdantOffboardingWorkflow'
)
