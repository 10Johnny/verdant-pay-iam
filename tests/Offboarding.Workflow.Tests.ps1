
# --------------------------------------------------
# Verdant Pay IAM - Workflow Tests
# All Azure responses are simulated.
# --------------------------------------------------

Import-Module (Join-Path $PSScriptRoot "../scripts/Offboarding.Workflow.psm1") -Force -ErrorAction Stop

Describe "Verdant Pay Offboarding Workflow" {

    BeforeAll {

        function New-MockAzInvoker {
            param(
                [bool]$MemberBefore = $true,
                [bool]$MemberAfter = $false,
                [bool]$RemoveThrows = $false,
                [bool]$RbacAfterChanged = $false,
                [bool]$FailPostVerification = $false
            )

            $State = @{
                MemberBefore = $MemberBefore
                MemberAfter = $MemberAfter
                RemoveThrows = $RemoveThrows
                RbacAfterChanged = $RbacAfterChanged
                FailPostVerification = $FailPostVerification
                MemberListCalls = 0
                RbacListCalls = 0
                RemoveCalls = 0
            }

            $Invoker = {
                param([string[]]$Arguments)

                if ($Arguments.Count -ge 3) {
                    $FirstThree = $Arguments[0..2] -join " "
                }
                else {
                    $FirstThree = $Arguments -join " "
                }

                if (
                    $FirstThree -eq "ad group member" -and
                    $Arguments.Count -ge 4
                ) {
                    $CommandKey = $Arguments[0..3] -join " "
                }
                else {
                    $CommandKey = $FirstThree
                }

                switch ($CommandKey) {

                    "ad user show" {
                        return "user-001"
                    }

                    "ad group show" {
                        return "group-001"
                    }

                    "ad group member list" {
                        $State.MemberListCalls++

                        if (
                            $State.FailPostVerification -and
                            $State.MemberListCalls -gt 1
                        ) {
                            throw "Simulated membership verification failure."
                        }

                        if ($State.MemberListCalls -eq 1) {
                            if ($State.MemberBefore) {
                                return "user-001`nother-user"
                            }

                            return "other-user"
                        }

                        if ($State.MemberAfter) {
                            return "user-001`nother-user"
                        }

                        return "other-user"
                    }

                    "role assignment list" {
                        $State.RbacListCalls++

                        if (
                            $State.FailPostVerification -and
                            $State.RbacListCalls -gt 1
                        ) {
                            throw "Simulated RBAC verification failure."
                        }

                        if (
                            $State.RbacListCalls -eq 1 -or
                            -not $State.RbacAfterChanged
                        ) {
                            return '[{"PrincipalId":"group-001","RoleId":"role-001","Scope":"/subscriptions/test"}]'
                        }

                        return '[]'
                    }

                    "ad group member remove" {
                        $State.RemoveCalls++

                        if ($State.RemoveThrows) {
                            throw "Simulated Azure removal command failure."
                        }

                        return ""
                    }

                    default {
                        throw "Unexpected simulated Azure command: $($Arguments -join ' ')"
                    }
                }
            }.GetNewClosure()

            return [PSCustomObject]@{
                Invoker = $Invoker
                State = $State
            }
        }
    }

    It "Does not remove membership during preflight-only execution" {
        $Mock = New-MockAzInvoker -MemberBefore $true -MemberAfter $true

        $Result = Invoke-OffboardingWorkflow `
            -UserUpn "test@example.com" `
            -GroupName "WebAdmins" `
            -Scope "/subscriptions/test" `
            -AzCliInvoker $Mock.Invoker

        $Result.Status | Should -Be "PREFLIGHT_ONLY"
        $Mock.State.RemoveCalls | Should -Be 0
    }

    It "Verifies an already-absent user without attempting removal" {
        $Mock = New-MockAzInvoker -MemberBefore $false -MemberAfter $false

        $Result = Invoke-OffboardingWorkflow `
            -UserUpn "test@example.com" `
            -GroupName "WebAdmins" `
            -Scope "/subscriptions/test" `
            -AzCliInvoker $Mock.Invoker

        $Result.Status | Should -Be "VERIFIED"
        $Mock.State.RemoveCalls | Should -Be 0
        $Result.RbacPreserved | Should -BeTrue
    }

    It "Verifies successful removal and preserves group RBAC" {
        $Mock = New-MockAzInvoker -MemberBefore $true -MemberAfter $false

        $Result = Invoke-OffboardingWorkflow `
            -UserUpn "test@example.com" `
            -GroupName "WebAdmins" `
            -Scope "/subscriptions/test" `
            -Apply `
            -AzCliInvoker $Mock.Invoker

        $Result.Status | Should -Be "VERIFIED"
        $Result.IsMemberAfter | Should -BeFalse
        $Result.RbacPreserved | Should -BeTrue
        $Mock.State.RemoveCalls | Should -Be 1
    }

    It "Reconciles a removal command error when verification confirms removal" {
        $Mock = New-MockAzInvoker `
            -MemberBefore $true `
            -MemberAfter $false `
            -RemoveThrows $true

        $Result = Invoke-OffboardingWorkflow `
            -UserUpn "test@example.com" `
            -GroupName "WebAdmins" `
            -Scope "/subscriptions/test" `
            -Apply `
            -AzCliInvoker $Mock.Invoker

        $Result.Status | Should -Be "VERIFIED"
        $Result.WarningMessage | Should -Not -BeNullOrEmpty
        $Result.RemovalCommandError | Should -Not -BeNullOrEmpty
    }

    It "Reports FAILED when the user remains a group member" {
        $Mock = New-MockAzInvoker -MemberBefore $true -MemberAfter $true

        $Result = Invoke-OffboardingWorkflow `
            -UserUpn "test@example.com" `
            -GroupName "WebAdmins" `
            -Scope "/subscriptions/test" `
            -Apply `
            -AzCliInvoker $Mock.Invoker

        $Result.Status | Should -Be "FAILED"
        $Result.IsMemberAfter | Should -BeTrue
    }

    It "Reports FAILED when the original group RBAC assignments change" {
        $Mock = New-MockAzInvoker `
            -MemberBefore $true `
            -MemberAfter $false `
            -RbacAfterChanged $true

        $Result = Invoke-OffboardingWorkflow `
            -UserUpn "test@example.com" `
            -GroupName "WebAdmins" `
            -Scope "/subscriptions/test" `
            -Apply `
            -AzCliInvoker $Mock.Invoker

        $Result.Status | Should -Be "FAILED"
        $Result.RbacPreserved | Should -BeFalse
    }

    It "Reports INDETERMINATE when independent verification fails" {
        $Mock = New-MockAzInvoker `
            -MemberBefore $true `
            -MemberAfter $false `
            -FailPostVerification $true

        $Result = Invoke-OffboardingWorkflow `
            -UserUpn "test@example.com" `
            -GroupName "WebAdmins" `
            -Scope "/subscriptions/test" `
            -Apply `
            -AzCliInvoker $Mock.Invoker

        $Result.Status | Should -Be "INDETERMINATE"
        $Result.FailureReason | Should -Not -BeNullOrEmpty
    }
}
