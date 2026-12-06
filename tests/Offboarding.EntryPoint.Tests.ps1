BeforeAll {
    $scriptPath = Join-Path $PSScriptRoot '../scripts/offboard-user.ps1'
}

Describe 'Verdant Pay Offboarding Entry Point' {

    BeforeEach {
        Mock Import-Module {}

        Mock Invoke-VerdantOffboardingWorkflow {
            [pscustomobject]@{
                Status       = if ($Apply) { 'VERIFIED' } else { 'DRY RUN - NOT APPLIED' }
                Verified     = [bool]$Apply
                EvidencePath = 'mock-evidence.md'
            }
        }
    }

    It 'invokes the workflow in dry-run mode by default' {
        & $scriptPath `
            -UserUpn 'test@example.com' `
            -GroupName 'WebAdmins' `
            -Scope '/subscriptions/test' `
            -EvidenceName 'entry-dry-run'

        Should -Invoke -CommandName Invoke-VerdantOffboardingWorkflow `
            -Times 1 -Exactly `
            -ParameterFilter {
                $UserUpn -eq 'test@example.com' -and
                $GroupName -eq 'WebAdmins' -and
                $Scope -eq '/subscriptions/test' -and
                $EvidenceName -eq 'entry-dry-run' -and
                -not $Apply
            }
    }

    It 'passes Apply only when explicitly requested' {
        & $scriptPath `
            -UserUpn 'test@example.com' `
            -GroupName 'WebAdmins' `
            -Scope '/subscriptions/test' `
            -EvidenceName 'entry-apply' `
            -Apply

        Should -Invoke -CommandName Invoke-VerdantOffboardingWorkflow `
            -Times 1 -Exactly `
            -ParameterFilter {
                $UserUpn -eq 'test@example.com' -and
                $EvidenceName -eq 'entry-apply' -and
                $Apply
            }
    }
}
