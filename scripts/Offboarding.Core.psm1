
# --------------------------------------------------
# Verdant Pay IAM - Offboarding Core Module
# --------------------------------------------------

# 1. Azure CLI execution wrapper
function Invoke-AzCli {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string[]]$Arguments,

        [string]$AzExecutable
    )

    if (-not [string]::IsNullOrWhiteSpace($AzExecutable)) {
        if (-not (Test-Path -LiteralPath $AzExecutable -PathType Leaf)) {
            throw "Azure CLI executable was not found: $AzExecutable"
        }

        $ExecutablePath = $AzExecutable
    }
    else {
        $AzCommand = Get-Command az -CommandType Application -ErrorAction SilentlyContinue |
            Select-Object -First 1

        if (-not $AzCommand) {
            throw "Azure CLI is not installed or cannot be found in PATH."
        }

        $ExecutablePath = $AzCommand.Source
    }

    $StandardErrorPath = [System.IO.Path]::GetTempFileName()

    try {
        $Output = @(& $ExecutablePath @Arguments 2> $StandardErrorPath)
        $ExitCode = $LASTEXITCODE

    $StandardError = Get-Content -LiteralPath $StandardErrorPath -Raw -ErrorAction SilentlyContinue

        $OutputText = ($Output | ForEach-Object {
            $_.ToString()
        }) -join [Environment]::NewLine

        if ($ExitCode -ne 0) {
            $Details = @()

            if (-not [string]::IsNullOrWhiteSpace($OutputText)) {
                $Details += $OutputText.Trim()
            }

            if (-not [string]::IsNullOrWhiteSpace($StandardError)) {
                $Details += $StandardError.Trim()
            }

            $DiagnosticText = $Details -join [Environment]::NewLine

            if ([string]::IsNullOrWhiteSpace($DiagnosticText)) {
                $DiagnosticText = "Azure CLI returned no diagnostic output."
            }

            throw @"
Azure CLI command failed.
Command: az $($Arguments -join ' ')
Exit code: $ExitCode
Output:
$DiagnosticText
"@
        }

        if (-not [string]::IsNullOrWhiteSpace($StandardError)) {
            Write-Verbose "Azure CLI standard error: $($StandardError.Trim())"
        }

        return $OutputText
    }
    finally {
        Remove-Item -LiteralPath $StandardErrorPath -Force -ErrorAction SilentlyContinue
    }
}

# 2. Convert Azure CLI TSV output into an ID array
function ConvertTo-IdArray {
    param(
        [AllowNull()]
        [string]$Output
    )

    if ([string]::IsNullOrWhiteSpace($Output)) {
        return @()
    }

    return @(
        $Output -split '\r?\n' |
        ForEach-Object { $_.Trim() } |
        Where-Object { $_ -ne "" }
    )
}

# 3. Parse Azure RBAC JSON
function Get-RbacAssignments {
    param(
        [Parameter(Mandatory = $true)]
        [string]$Json
    )

    $Parsed = ConvertFrom-Json -InputObject $Json -ErrorAction Stop

    return @($Parsed)
}

# 4. Create stable keys for RBAC comparison
function Get-RbacKeys {
    param(
        [object[]]$Assignments
    )

    return @(
        $Assignments | ForEach-Object {
            "$($_.PrincipalId)|$($_.RoleId)|$($_.Scope)"
        } | Sort-Object
    )
}

Export-ModuleMember -Function @(
    'Invoke-AzCli',
    'ConvertTo-IdArray',
    'Get-RbacAssignments',
    'Get-RbacKeys'
)
