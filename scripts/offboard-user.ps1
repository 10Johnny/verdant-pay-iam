param(
    [Parameter(Mandatory = $true)]
    [string]$UserUpn,

    [Parameter(Mandatory = $true)]
    [string]$GroupName,

    [Parameter(Mandatory = $true)]
    [string]$Scope,

    [string]$EvidenceName = "offboarding"
)

$ErrorActionPreference = "Stop"

$EvidenceDir = Join-Path $PSScriptRoot "..\evidence"
$EvidenceDir = (Resolve-Path $EvidenceDir).Path

$BeforeGroupFile = Join-Path $EvidenceDir "$EvidenceName-groups-before.txt"
$AfterGroupFile  = Join-Path $EvidenceDir "$EvidenceName-groups-after.txt"
$BeforeRbacFile  = Join-Path $EvidenceDir "$EvidenceName-rbac-before.txt"
$AfterRbacFile   = Join-Path $EvidenceDir "$EvidenceName-rbac-after.txt"
$ResultFile      = Join-Path $EvidenceDir "$EvidenceName-result.md"

Write-Host "========================================"
Write-Host " Verdant Pay IAM - User Offboarding"
Write-Host "========================================"
Write-Host ""

Write-Host "[1/7] Resolving user..." -ForegroundColor Cyan

$UserId = az ad user show `
    --id $UserUpn `
    --query id `
    -o tsv

if (-not $UserId) {
    throw "User not found: $UserUpn"
}

Write-Host "User ID: $UserId" -ForegroundColor Green

Write-Host ""
Write-Host "[2/7] Resolving group..." -ForegroundColor Cyan

$GroupId = az ad group show `
    --group $GroupName `
    --query id `
    -o tsv

if (-not $GroupId) {
    throw "Group not found: $GroupName"
}

Write-Host "Group ID: $GroupId" -ForegroundColor Green

Write-Host ""
Write-Host "[3/7] Capturing BEFORE evidence..." -ForegroundColor Cyan

"=== $GroupName BEFORE ===" |
    Out-File $BeforeGroupFile

az ad group member list `
    --group $GroupId `
    --query "[].{Name:displayName,UPN:userPrincipalName,ID:id}" `
    -o table |
    Out-File $BeforeGroupFile -Append

"`n=== RBAC BEFORE ===" |
    Out-File $BeforeRbacFile

az role assignment list `
    --scope $Scope `
    --assignee $GroupId `
    -o table |
    Out-File $BeforeRbacFile -Append

$MembersBefore = az ad group member list `
    --group $GroupId `
    --query "[].id" `
    -o tsv

$IsMemberBefore = $MembersBefore -contains $UserId

Write-Host "Membership before: $IsMemberBefore" -ForegroundColor Yellow

if ($IsMemberBefore) {

    Write-Host ""
    Write-Host "[4/7] Removing user from group..." -ForegroundColor Cyan

    az ad group member remove `
        --group $GroupId `
        --member-id $UserId

    Write-Host "User removed from $GroupName." -ForegroundColor Green

}
else {

    Write-Host ""
    Write-Host "[4/7] User is already not a member of the group." -ForegroundColor Yellow

}

Write-Host ""
Write-Host "[5/7] Capturing AFTER evidence..." -ForegroundColor Cyan

"=== $GroupName AFTER ===" |
    Out-File $AfterGroupFile

az ad group member list `
    --group $GroupId `
    --query "[].{Name:displayName,UPN:userPrincipalName,ID:id}" `
    -o table |
    Out-File $AfterGroupFile -Append

"`n=== RBAC AFTER ===" |
    Out-File $AfterRbacFile

az role assignment list `
    --scope $Scope `
    --assignee $GroupId `
    -o table |
    Out-File $AfterRbacFile -Append

$MembersAfter = az ad group member list `
    --group $GroupId `
    --query "[].id" `
    -o tsv

$IsMemberAfter = $MembersAfter -contains $UserId

Write-Host ""
Write-Host "[6/7] Verifying offboarding..." -ForegroundColor Cyan

$RbacAfter = az role assignment list `
    --scope $Scope `
    --assignee $GroupId `
    --query "[].{Principal:principalName,Role:roleDefinitionName,Scope:scope}" `
    -o json |
    ConvertFrom-Json

$RbacExists = $null -ne $RbacAfter -and $RbacAfter.Count -gt 0

Write-Host "Membership after: $IsMemberAfter" -ForegroundColor Yellow
Write-Host "Group RBAC exists: $RbacExists" -ForegroundColor Yellow

if ($IsMemberAfter) {
    throw "OFFBOARDING FAILED: User is still a member of $GroupName."
}

if (-not $RbacExists) {
    throw "VERIFICATION FAILED: Group RBAC assignment is missing."
}

Write-Host ""
Write-Host "[7/7] Writing result report..." -ForegroundColor Cyan

$Timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"

@"
# Verdant Pay IAM Offboarding Evidence

## Offboarded User

- UPN: $UserUpn
- Object ID: $UserId
- Previous Group: $GroupName
- Scope: $Scope

## Offboarding Action

The user was removed from the Microsoft Entra security group.

The group-based Azure RBAC assignment was preserved.

## Verification

- User was a group member before: $IsMemberBefore
- User is a group member after: $IsMemberAfter
- Group RBAC assignment remains: $RbacExists

## Result

OFFBOARDING VERIFIED

The user no longer has access through the specified project group while the group's existing RBAC assignment remains intact.

## Timestamp

$Timestamp
"@ | Out-File $ResultFile

Write-Host ""
Write-Host "========================================"
Write-Host " OFFBOARDING VERIFIED"
Write-Host "========================================"
Write-Host ""
Write-Host "Evidence files created:" -ForegroundColor Green
Write-Host "  $BeforeGroupFile"
Write-Host "  $AfterGroupFile"
Write-Host "  $BeforeRbacFile"
Write-Host "  $AfterRbacFile"
Write-Host "  $ResultFile"