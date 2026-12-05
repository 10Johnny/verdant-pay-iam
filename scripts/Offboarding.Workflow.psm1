
# --------------------------------------------------
# Verdant Pay IAM - Offboarding Workflow Module
# --------------------------------------------------

Import-Module (Join-Path $PSScriptRoot "Offboarding.Core.psm1") -Force -ErrorAction Stop

function Invoke-OffboardingWorkflow {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$UserUpn,

        [Parameter(Mandatory = $true)]
        [string]$GroupName,

        [Parameter(Mandatory = $true)]
        [string]$Scope,

        [switch]$Apply,

        [Parameter(Mandatory = $true)]
        [scriptblock]$AzCliInvoker
    )

    # --------------------------------------------------
    # 1. Initialize workflow state
    # --------------------------------------------------

    $Timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"

    $Status = "INDETERMINATE"
    $FailureReason = ""
    $WarningMessage = ""
    $ActionTaken = "No removal attempted"

    $UserId = ""
    $GroupId = ""

    $MemberIdsBefore = @()
    $MemberIdsAfter = @()

    $IsMemberBefore = $null
    $IsMemberAfter = $null

    $RbacBefore = @()
    $RbacAfter = @()

    # Null means preservation has not been evaluated.
    $RbacPreserved = $null
    $RbacVerified = $false

    $RemovalCommandError = ""

    # --------------------------------------------------
    # 2. Preflight validation
    # --------------------------------------------------

    try {
        # Resolve user.
        $UserId = & $AzCliInvoker -Arguments @(
            "ad", "user", "show",
            "--id", $UserUpn,
            "--query", "id",
            "-o", "tsv"
        )

        if ([string]::IsNullOrWhiteSpace([string]$UserId)) {
            throw "User lookup returned no object ID: $UserUpn"
        }

        $UserId = ([string]$UserId).Trim()

        # Resolve group.
        $GroupId = & $AzCliInvoker -Arguments @(
            "ad", "group", "show",
            "--group", $GroupName,
            "--query", "id",
            "-o", "tsv"
        )

        if ([string]::IsNullOrWhiteSpace([string]$GroupId)) {
            throw "Group lookup returned no object ID: $GroupName"
        }

        $GroupId = ([string]$GroupId).Trim()

        # Capture membership before execution.
        $MembersBeforeOutput = & $AzCliInvoker -Arguments @(
            "ad", "group", "member", "list",
            "--group", $GroupId,
            "--query", "[].id",
            "-o", "tsv"
        )

        $MemberIdsBefore = @(
            ConvertTo-IdArray ([string]$MembersBeforeOutput)
        )

        $IsMemberBefore = $MemberIdsBefore -contains $UserId

        # Capture group RBAC assignments before execution.
        $BeforeRbacJson = & $AzCliInvoker -Arguments @(
            "role", "assignment", "list",
            "--scope", $Scope,
            "--assignee", $GroupId,
            "--query", "[].{RoleId:roleDefinitionId,PrincipalId:principalId,Scope:scope}",
            "-o", "json"
        )

        $RbacBefore = @(
            Get-RbacAssignments ([string]$BeforeRbacJson)
        )

        if ($RbacBefore.Count -eq 0) {
            throw "Preflight failed: no group RBAC assignment was found at the specified scope."
        }
    }
    catch {
        $FailureReason = "Preflight failed: $($_.Exception.Message)"

        return [PSCustomObject]@{
            Status              = "INDETERMINATE"
            Timestamp           = $Timestamp
            UserUpn             = $UserUpn
            UserId              = $UserId
            GroupName           = $GroupName
            GroupId             = $GroupId
            Scope               = $Scope
            ApplySupplied       = [bool]$Apply
            MemberIdsBefore     = @($MemberIdsBefore)
            MemberIdsAfter      = @($MemberIdsAfter)
            IsMemberBefore      = $IsMemberBefore
            IsMemberAfter       = $IsMemberAfter
            RbacBefore          = @($RbacBefore)
            RbacAfter           = @($RbacAfter)
            RbacBeforeCount     = $RbacBefore.Count
            RbacAfterCount      = $RbacAfter.Count
            RbacVerified        = $RbacVerified
            RbacPreserved       = $RbacPreserved
            ActionTaken         = $ActionTaken
            RemovalCommandError = $RemovalCommandError
            WarningMessage      = $WarningMessage
            FailureReason       = $FailureReason
        }
    }

    # --------------------------------------------------
    # 3. Guarded execution and idempotency
    # --------------------------------------------------

    if ($IsMemberBefore -and -not $Apply) {

        $Status = "PREFLIGHT_ONLY"

        $ActionTaken = "Preflight passed. Removal was not performed because -Apply was not supplied."

        return [PSCustomObject]@{
            Status              = $Status
            Timestamp           = $Timestamp
            UserUpn             = $UserUpn
            UserId              = $UserId
            GroupName           = $GroupName
            GroupId             = $GroupId
            Scope               = $Scope
            ApplySupplied       = [bool]$Apply
            MemberIdsBefore     = @($MemberIdsBefore)
            MemberIdsAfter      = @()
            IsMemberBefore      = $IsMemberBefore
            IsMemberAfter       = $null
            RbacBefore          = @($RbacBefore)
            RbacAfter           = @()
            RbacBeforeCount     = $RbacBefore.Count
            RbacAfterCount      = 0
            RbacVerified        = $false
            RbacPreserved       = $null
            ActionTaken         = $ActionTaken
            RemovalCommandError = $RemovalCommandError
            WarningMessage      = $WarningMessage
            FailureReason       = ""
        }
    }

    if (-not $IsMemberBefore) {
        $ActionTaken = "User was already absent; no removal was necessary."
    }
    elseif ($Apply) {

        try {
            & $AzCliInvoker -Arguments @(
                "ad", "group", "member", "remove",
                "--group", $GroupId,
                "--member-id", $UserId
            ) | Out-Null

            $ActionTaken = "Removal command completed successfully."
        }
        catch {
            $RemovalCommandError = $_.Exception.Message

            $WarningMessage = "Removal command reported an error. Independent verification will determine the final state."

            $ActionTaken = "Removal was attempted; command response indicated an error."
        }
    }

    # --------------------------------------------------
    # 4. Independent postcondition verification
    # --------------------------------------------------

    try {
        # Independently retrieve membership after execution.
        $MembersAfterOutput = & $AzCliInvoker -Arguments @(
            "ad", "group", "member", "list",
            "--group", $GroupId,
            "--query", "[].id",
            "-o", "tsv"
        )

        $MemberIdsAfter = @(
            ConvertTo-IdArray ([string]$MembersAfterOutput)
        )

        $IsMemberAfter = $MemberIdsAfter -contains $UserId

        # Independently retrieve group RBAC after execution.
        $AfterRbacJson = & $AzCliInvoker -Arguments @(
            "role", "assignment", "list",
            "--scope", $Scope,
            "--assignee", $GroupId,
            "--query", "[].{RoleId:roleDefinitionId,PrincipalId:principalId,Scope:scope}",
            "-o", "json"
        )

        $RbacAfter = @(
            Get-RbacAssignments ([string]$AfterRbacJson)
        )

        # The RBAC query succeeded, so comparison can be evaluated.
        $RbacVerified = $true

        $BeforeRbacKeys = @(Get-RbacKeys $RbacBefore)
        $AfterRbacKeys = @(Get-RbacKeys $RbacAfter)

        $Differences = @(
            Compare-Object `
                -ReferenceObject $BeforeRbacKeys `
                -DifferenceObject $AfterRbacKeys
        )

        $RbacPreserved = (
            $BeforeRbacKeys.Count -gt 0 -and
            $Differences.Count -eq 0
        )

        # Evaluate final state.
        if ($IsMemberAfter) {

            $Status = "FAILED"

            $FailureReason = "Verification confirms that the user remains a member of the specified group."
        }
        elseif (-not $RbacPreserved) {

            $Status = "FAILED"

            $FailureReason = "Verification confirms that the original group RBAC assignment set was not preserved."
        }
        else {

            $Status = "VERIFIED"

            if ($RemovalCommandError) {
                $WarningMessage = "The removal command reported an error, but independent verification confirmed the required postconditions."
            }
        }
    }
    catch {
        $Status = "INDETERMINATE"

        $FailureReason = "Postcondition verification failed: $($_.Exception.Message)"
    }

    # --------------------------------------------------
    # 5. Return complete structured evidence
    # --------------------------------------------------

    return [PSCustomObject]@{
        Status              = $Status
        Timestamp           = $Timestamp
        UserUpn             = $UserUpn
        UserId              = $UserId
        GroupName           = $GroupName
        GroupId             = $GroupId
        Scope               = $Scope
        ApplySupplied       = [bool]$Apply
        MemberIdsBefore     = @($MemberIdsBefore)
        MemberIdsAfter      = @($MemberIdsAfter)
        IsMemberBefore      = $IsMemberBefore
        IsMemberAfter       = $IsMemberAfter
        RbacBefore          = @($RbacBefore)
        RbacAfter           = @($RbacAfter)
        RbacBeforeCount     = $RbacBefore.Count
        RbacAfterCount      = $RbacAfter.Count
        RbacVerified        = $RbacVerified
        RbacPreserved       = $RbacPreserved
        ActionTaken         = $ActionTaken
        RemovalCommandError = $RemovalCommandError
        WarningMessage      = $WarningMessage
        FailureReason       = $FailureReason
    }
}

Export-ModuleMember -Function @(
    "Invoke-OffboardingWorkflow"
)
