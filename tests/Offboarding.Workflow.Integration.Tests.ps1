BeforeAll {
    $corePath = Join-Path $PSScriptRoot '../scripts/VerdantPay.Offboarding.Core.psm1'
    $workflowPath = Join-Path $PSScriptRoot '../scripts/Offboarding.Workflow.psm1'

    Import-Module $corePath -Force
    Import-Module $workflowPath -Force
}

Describe 'Verdant Pay mocked end-to-end workflow' {

    BeforeEach {
        $global:VerdantPayTestState = @{
            MembershipRemoved = $false
            RemovalCalls = 0
            KeepMembership = $false
            ChangeRbac = $false
            FailUserLookup = $false
            InitiallyAbsent = $false
            FailRemoval = $false
        }

        Mock Invoke-VerdantAzureCli -ModuleName VerdantPay.Offboarding.Core {
            $command = $Arguments -join ' '

            switch -Regex ($command) {
                '^ad user show' {
                    if ($global:VerdantPayTestState.FailUserLookup) {
                        throw 'Simulated user lookup failure.'
                    }
                    return 'user-123'
                }
                '^ad group show' {
                    return 'group-123'
                }
                '^ad group member list' {
                    if (
                        $global:VerdantPayTestState.InitiallyAbsent -or
                        (
                            $global:VerdantPayTestState.MembershipRemoved -and
                            -not $global:VerdantPayTestState.KeepMembership
                        )
                    ) {
                        return @()
                    }
                    return 'user-123'
                }
                '^role assignment list' {
                    if (
                        $global:VerdantPayTestState.ChangeRbac -and
                        $global:VerdantPayTestState.RemovalCalls -gt 0
                    ) {
                        return '[{"principalId":"group-123","roleDefinitionName":"Contributor","scope":"/subscriptions/test"}]'
                    }
                    return '[{"principalId":"group-123","roleDefinitionName":"Reader","scope":"/subscriptions/test"}]'
                }
                '^ad group member remove' {
                    $global:VerdantPayTestState.RemovalCalls++
                    $global:VerdantPayTestState.MembershipRemoved = $true

                    if ($global:VerdantPayTestState.FailRemoval) {
                        throw 'Simulated removal command error.'
                    }

                    return 'Mock removal completed.'
                }
                default {
                    throw "Unexpected Azure CLI command: $command"
                }
            }
        }
    }

    It 'completes a dry-run without attempting membership removal' {
        $result = Invoke-VerdantOffboardingWorkflow `
            -UserUpn 'test@example.com' `
            -GroupName 'WebAdmins' `
            -Scope '/subscriptions/test' `
            -EvidenceName 'pester-dry-run'

        $result.Status | Should -Be 'DRY RUN - NOT APPLIED'
        $result.Applied | Should -BeFalse
        $result.RemovalAttempted | Should -BeFalse
        $result.RemovalCommandSucceeded | Should -BeFalse
        $result.Verified | Should -BeFalse
        $global:VerdantPayTestState.RemovalCalls | Should -Be 0

        Test-Path $result.EvidencePath | Should -BeTrue
        Remove-Item $result.EvidencePath -Force
    }

    It 'verifies successful removal and RBAC preservation' {
        $result = Invoke-VerdantOffboardingWorkflow `
            -UserUpn 'test@example.com' `
            -GroupName 'WebAdmins' `
            -Scope '/subscriptions/test' `
            -EvidenceName 'pester-apply-verified' `
            -Apply

        $result.Status | Should -Be 'VERIFIED'
        $result.Applied | Should -BeTrue
        $result.RemovalAttempted | Should -BeTrue
        $result.RemovalCommandSucceeded | Should -BeTrue
        $result.Verified | Should -BeTrue
        $result.MembershipVerified | Should -BeTrue
        $result.RbacPreserved | Should -BeTrue
        $global:VerdantPayTestState.RemovalCalls | Should -Be 1

        Remove-Item $result.EvidencePath -Force
    }

    It 'does not report success when membership remains' {
        $global:VerdantPayTestState.KeepMembership = $true

        $result = Invoke-VerdantOffboardingWorkflow `
            -UserUpn 'test@example.com' `
            -GroupName 'WebAdmins' `
            -Scope '/subscriptions/test' `
            -EvidenceName 'pester-membership-failure' `
            -Apply

        $result.Status | Should -Be 'VERIFICATION FAILED'
        $result.Applied | Should -BeTrue
        $result.RemovalAttempted | Should -BeTrue
        $result.RemovalCommandSucceeded | Should -BeTrue
        $result.Verified | Should -BeFalse
        $result.MembershipVerified | Should -BeFalse
        $result.RbacPreserved | Should -BeTrue

        Remove-Item $result.EvidencePath -Force
    }

    It 'does not report success when RBAC assignments change' {
        $global:VerdantPayTestState.ChangeRbac = $true

        $result = Invoke-VerdantOffboardingWorkflow `
            -UserUpn 'test@example.com' `
            -GroupName 'WebAdmins' `
            -Scope '/subscriptions/test' `
            -EvidenceName 'pester-rbac-failure' `
            -Apply

        $result.Status | Should -Be 'VERIFICATION FAILED'
        $result.Applied | Should -BeTrue
        $result.RemovalAttempted | Should -BeTrue
        $result.RemovalCommandSucceeded | Should -BeTrue
        $result.Verified | Should -BeFalse
        $result.MembershipVerified | Should -BeTrue
        $result.RbacPreserved | Should -BeFalse

        Remove-Item $result.EvidencePath -Force
    }

    It 'reports an indeterminate result when preflight fails' {
        $global:VerdantPayTestState.FailUserLookup = $true

        $result = Invoke-VerdantOffboardingWorkflow `
            -UserUpn 'test@example.com' `
            -GroupName 'WebAdmins' `
            -Scope '/subscriptions/test' `
            -EvidenceName 'pester-preflight-failure' `
            -Apply

        $result.Status | Should -Be 'INDETERMINATE'
        $result.Applied | Should -BeFalse
        $result.RemovalAttempted | Should -BeFalse
        $result.RemovalCommandSucceeded | Should -BeFalse
        $result.Verified | Should -BeFalse
        $global:VerdantPayTestState.RemovalCalls | Should -Be 0

        Remove-Item $result.EvidencePath -Force
    }

    It 'verifies the outcome when the user is already absent' {
        $global:VerdantPayTestState.InitiallyAbsent = $true

        $result = Invoke-VerdantOffboardingWorkflow `
            -UserUpn 'test@example.com' `
            -GroupName 'WebAdmins' `
            -Scope '/subscriptions/test' `
            -EvidenceName 'pester-already-absent' `
            -Apply

        $result.Status | Should -Be 'VERIFIED'
        $result.Applied | Should -BeFalse
        $result.RemovalAttempted | Should -BeFalse
        $result.RemovalCommandSucceeded | Should -BeFalse
        $result.Verified | Should -BeTrue
        $result.MembershipVerified | Should -BeTrue
        $result.RbacPreserved | Should -BeTrue
        $global:VerdantPayTestState.RemovalCalls | Should -Be 0

        Remove-Item $result.EvidencePath -Force
    }

    It 'verifies the final state when removal reports an error but membership is absent' {
        $global:VerdantPayTestState.FailRemoval = $true

        $result = Invoke-VerdantOffboardingWorkflow `
            -UserUpn 'test@example.com' `
            -GroupName 'WebAdmins' `
            -Scope '/subscriptions/test' `
            -EvidenceName 'pester-removal-error-verified' `
            -Apply

        $result.Status | Should -Be 'VERIFIED'
        $result.Applied | Should -BeFalse
        $result.RemovalAttempted | Should -BeTrue
        $result.RemovalCommandSucceeded | Should -BeFalse
        $result.Verified | Should -BeTrue
        $result.MembershipVerified | Should -BeTrue
        $result.RbacPreserved | Should -BeTrue
        $result.RemovalError | Should -Be 'Simulated removal command error.'
        $result.Warning | Should -Not -BeNullOrEmpty
        $global:VerdantPayTestState.RemovalCalls | Should -Be 1

        Remove-Item $result.EvidencePath -Force
    }
}

AfterAll {
    Remove-Variable VerdantPayTestState -Scope Global -ErrorAction SilentlyContinue
}
