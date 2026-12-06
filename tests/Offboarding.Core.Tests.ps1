BeforeAll {
    $modulePath = Join-Path $PSScriptRoot '../scripts/VerdantPay.Offboarding.Core.psm1'
    Import-Module $modulePath -Force
}

Describe 'Verdant Pay Offboarding Core' {

    Context 'User resolution' {

        It 'returns the user ID from Azure CLI output' {
            InModuleScope VerdantPay.Offboarding.Core {
                Mock Invoke-VerdantAzureCli {
                    return 'user-123'
                }

                Get-VerdantUserId -UserUpn 'intern@example.test' |
                    Should -Be 'user-123'
            }
        }

        It 'rejects an empty user ID' {
            InModuleScope VerdantPay.Offboarding.Core {
                Mock Invoke-VerdantAzureCli {
                    return ''
                }

                {
                    Get-VerdantUserId -UserUpn 'missing@example.test'
                } | Should -Throw '*User not found*'
            }
        }

        It 'propagates Azure CLI failures' {
            InModuleScope VerdantPay.Offboarding.Core {
                Mock Invoke-VerdantAzureCli {
                    throw 'Azure CLI command failed (exit code 1): Access denied'
                }

                {
                    Get-VerdantUserId -UserUpn 'intern@example.test'
                } | Should -Throw '*Azure CLI command failed*'
            }
        }
    }

    Context 'Group resolution' {

        It 'returns the group ID' {
            InModuleScope VerdantPay.Offboarding.Core {
                Mock Invoke-VerdantAzureCli {
                    return 'group-456'
                }

                Get-VerdantGroupId -GroupName 'DBAdmins' |
                    Should -Be 'group-456'
            }
        }
    }

    Context 'Group membership retrieval' {

        It 'returns the group member IDs' {
            InModuleScope VerdantPay.Offboarding.Core {
                Mock Invoke-VerdantAzureCli {
                    return @('user-123', 'user-456')
                }

                $members = @(Get-VerdantGroupMembers -GroupId 'group-456')

                $members.Count | Should -Be 2
                $members | Should -Contain 'user-123'
                $members | Should -Contain 'user-456'
            }
        }
    }

    Context 'RBAC retrieval' {

        It 'parses role assignment JSON' {
            InModuleScope VerdantPay.Offboarding.Core {
                Mock Invoke-VerdantAzureCli {
                    return '[{"principalId":"group-456","roleDefinitionName":"Reader","scope":"/subscriptions/test"}]'
                }

                $assignments = @(
                    Get-VerdantGroupRoleAssignments `
                        -GroupId 'group-456' `
                        -Scope '/subscriptions/test'
                )

                $assignments.Count | Should -Be 1
                $assignments[0].roleDefinitionName | Should -Be 'Reader'
            }
        }

        It 'queries RBAC using the group object ID and complete scope flags' {
            InModuleScope VerdantPay.Offboarding.Core {
                $script:capturedAzureArguments = @()

                Mock Invoke-VerdantAzureCli {
                    param($Arguments)
                    $script:capturedAzureArguments = @($Arguments)
                    return '[]'
                }

                Get-VerdantGroupRoleAssignments `
                    -GroupId 'group-456' `
                    -Scope '/subscriptions/test' | Out-Null

                $script:capturedAzureArguments | Should -Contain '--assignee-object-id'
                $script:capturedAzureArguments | Should -Contain 'group-456'
                $script:capturedAzureArguments | Should -Contain '--scope'
                $script:capturedAzureArguments | Should -Contain '/subscriptions/test'
                $script:capturedAzureArguments | Should -Contain '--all'
                $script:capturedAzureArguments | Should -Contain '--include-inherited'

                Remove-Variable capturedAzureArguments -Scope Script -ErrorAction SilentlyContinue
            }
        }
        It 'rejects invalid RBAC JSON' {
            InModuleScope VerdantPay.Offboarding.Core {
                Mock Invoke-VerdantAzureCli {
                    return '{invalid-json'
                }

                {
                    Get-VerdantGroupRoleAssignments `
                        -GroupId 'group-456' `
                        -Scope '/subscriptions/test'
                } | Should -Throw '*invalid RBAC JSON*'
            }
        }
    }

    Context 'Safe execution' {

        It 'does not call Azure CLI without the Apply switch' {
            InModuleScope VerdantPay.Offboarding.Core {
                Mock Invoke-VerdantAzureCli {}

                $result = Remove-VerdantGroupMember `
                    -GroupId 'group-456' `
                    -UserId 'user-123'

                $result | Should -BeFalse

                Should -Invoke Invoke-VerdantAzureCli -Times 0 -Exactly
            }
        }
    }
}
