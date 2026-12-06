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

    [ValidateNotNullOrEmpty()]
    [string]$EvidenceName = 'offboarding',

    [switch]$Apply
)

$ErrorActionPreference = 'Stop'

try {
    Write-Host '========================================'
    Write-Host ' Verdant Pay IAM - User Offboarding'
    Write-Host '========================================'

    if ($Apply) {
        Write-Host 'Execution mode: APPLY - explicit authorisation supplied.'
    }
    else {
        Write-Host 'Execution mode: DRY RUN - no membership changes will be made.'
    }

    $workflowPath = Join-Path $PSScriptRoot 'Offboarding.Workflow.psm1'

    if (-not (Test-Path -LiteralPath $workflowPath -PathType Leaf)) {
        throw "Workflow module not found: $workflowPath"
    }

    Import-Module $workflowPath -Force -ErrorAction Stop

    $parameters = @{
        UserUpn     = $UserUpn
        GroupName   = $GroupName
        Scope       = $Scope
        EvidenceName = $EvidenceName
        ErrorAction = 'Stop'
    }

    if ($Apply) {
        $parameters.Apply = $true
    }

    $result = Invoke-VerdantOffboardingWorkflow @parameters

    Write-Host ''
    Write-Host '========== OFFBOARDING RESULT =========='
    $result | Format-List

    if ($result.Status -eq 'VERIFICATION FAILED' -or
    $result.Status -eq 'INDETERMINATE') {
    throw "Offboarding did not complete successfully. Status: $($result.Status)"
}

if ($Apply -and -not $result.Verified) {
    throw 'Apply was requested, but independent verification did not succeed.'
}

    Write-Host "Evidence report: $($result.EvidencePath)"
    Write-Host "Final status: $($result.Status)"
}
catch {
    Write-Host "Offboarding execution failed: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
