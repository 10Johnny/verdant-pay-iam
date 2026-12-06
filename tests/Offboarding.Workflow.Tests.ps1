BeforeAll {
    $modulePath = Join-Path $PSScriptRoot '../scripts/Offboarding.Workflow.psm1'
    Import-Module $modulePath -Force
}

Describe 'Verdant Pay Offboarding Workflow' {

    Context 'RBAC fingerprinting' {

        It 'returns an empty fingerprint for an empty assignment list' {
            $result = @(Get-VerdantRbacFingerprint -Assignments @())

            $result.Count | Should -Be 0
        }

        It 'produces a fingerprint for an RBAC assignment' {
            $assignment = [pscustomobject]@{
                principalId = 'group-123'
                roleDefinitionName = 'Reader'
                scope = '/subscriptions/test/resourceGroups/web'
            }

            $result = @(Get-VerdantRbacFingerprint -Assignments @($assignment))

            $result.Count | Should -Be 1
            $result[0] | Should -Match 'group-123'
        }

        It 'detects a change in an RBAC condition' {
            $before = [pscustomobject]@{
                principalId = 'group-123'
                roleDefinitionName = 'Reader'
                scope = '/subscriptions/test'
                condition = 'condition-A'
            }

            $after = [pscustomobject]@{
                principalId = 'group-123'
                roleDefinitionName = 'Reader'
                scope = '/subscriptions/test'
                condition = 'condition-B'
            }

            $beforeFingerprint = @(Get-VerdantRbacFingerprint -Assignments @($before))
            $afterFingerprint = @(Get-VerdantRbacFingerprint -Assignments @($after))

            $differences = @(Compare-Object $beforeFingerprint $afterFingerprint)

            $differences.Count | Should -BeGreaterThan 0
        }
    }

    Context 'Evidence report generation' {

        It 'creates an evidence report in the evidence directory' {
            $evidenceName = 'pester-workflow-test'
            $report = '# Test Evidence' + [Environment]::NewLine + 'Workflow test.'

            $path = Write-VerdantEvidenceReport `
                -EvidenceName $evidenceName `
                -Report $report

            Test-Path $path | Should -BeTrue
            (Get-Content $path -Raw) | Should -Match 'Test Evidence'

            Remove-Item $path -Force
        }

        It 'rejects an unsafe evidence filename' {
            {
                Write-VerdantEvidenceReport `
                    -EvidenceName '../unsafe' `
                    -Report 'Test'
            } | Should -Throw
        }
    }

    Context 'Workflow input validation' {

        It 'rejects an unsafe evidence name before Azure operations' {
            {
                Invoke-VerdantOffboardingWorkflow `
                    -UserUpn 'test@example.com' `
                    -GroupName 'WebAdmins' `
                    -Scope '/subscriptions/test' `
                    -EvidenceName '../unsafe'
            } | Should -Throw
        }
    }
}
