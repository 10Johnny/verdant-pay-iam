function Invoke-VerdantAzureCli {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string[]]$Arguments
    )

    $output = & az @Arguments 2>&1
    $exitCode = $LASTEXITCODE

    if ($exitCode -ne 0) {
        $message = $output -join [Environment]::NewLine
        throw "Azure CLI command failed (exit code $exitCode): $message"
    }

    return $output
}

function Get-VerdantUserId {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$UserUpn
    )

    $result = Invoke-VerdantAzureCli -Arguments @(
        'ad', 'user', 'show',
        '--id', $UserUpn,
        '--query', 'id',
        '-o', 'tsv'
    )

    $userId = ($result -join '').Trim()

    if ([string]::IsNullOrWhiteSpace($userId)) {
        throw "User not found or Azure CLI returned an empty ID: $UserUpn"
    }

    return $userId
}

function Get-VerdantGroupId {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$GroupName
    )

    $result = Invoke-VerdantAzureCli -Arguments @(
        'ad', 'group', 'show',
        '--group', $GroupName,
        '--query', 'id',
        '-o', 'tsv'
    )

    $groupId = ($result -join '').Trim()

    if ([string]::IsNullOrWhiteSpace($groupId)) {
        throw "Group not found or Azure CLI returned an empty ID: $GroupName"
    }

    return $groupId
}

function Get-VerdantGroupMembers {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$GroupId
    )

    $result = Invoke-VerdantAzureCli -Arguments @(
        'ad', 'group', 'member', 'list',
        '--group', $GroupId,
        '--query', '[].id',
        '-o', 'tsv'
    )

    return @(
        $result |
            ForEach-Object { "$_".Trim() } |
            Where-Object { -not [string]::IsNullOrWhiteSpace($_) }
    )
}

function Get-VerdantGroupRoleAssignments {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$GroupId,

        [Parameter(Mandatory)]
        [string]$Scope
    )

    $result = Invoke-VerdantAzureCli -Arguments @(
        'role', 'assignment', 'list',
        '--scope', $Scope,
        '--assignee-object-id', $GroupId,
        '--all',
        '--include-inherited',
        '-o', 'json'
    )

    $json = $result -join [Environment]::NewLine

    try {
        $assignments = ConvertFrom-Json -InputObject $json -ErrorAction Stop
    }
    catch {
        throw "Azure CLI returned invalid RBAC JSON: $($_.Exception.Message)"
    }

    return @($assignments)
}

function Remove-VerdantGroupMember {
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)]
        [string]$GroupId,

        [Parameter(Mandatory)]
        [string]$UserId,

        [switch]$Apply
    )

    if (-not $Apply) {
        Write-Host "DRY RUN: No group membership was changed."
        return $false
    }

    if ($PSCmdlet.ShouldProcess(
        "$UserId in group $GroupId",
        "Remove group membership"
    )) {
        Invoke-VerdantAzureCli -Arguments @(
            'ad', 'group', 'member', 'remove',
            '--group', $GroupId,
            '--member-id', $UserId
        ) | Out-Null

        return $true
    }

    return $false
}

Export-ModuleMember -Function @(
    'Invoke-VerdantAzureCli',
    'Get-VerdantUserId',
    'Get-VerdantGroupId',
    'Get-VerdantGroupMembers',
    'Get-VerdantGroupRoleAssignments',
    'Remove-VerdantGroupMember'
)
