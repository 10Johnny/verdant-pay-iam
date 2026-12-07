
BeforeAll {
    $ModulePath = Join-Path $PSScriptRoot "../scripts/Offboarding.Core.psm1"
    Import-Module $ModulePath -Force -ErrorAction Stop
}

Describe "Verdant Pay Offboarding Core Module" {

    Context "ConvertTo-IdArray" {

        It "Converts multiple IDs into an array" {
            $result = @(ConvertTo-IdArray "user-001`nuser-002")

            $result.Count | Should -Be 2
            $result[0] | Should -Be "user-001"
            $result[1] | Should -Be "user-002"
        }

        It "Removes empty lines and whitespace" {
            $result = @(ConvertTo-IdArray "user-001`n`n user-002 `n")

            $result.Count | Should -Be 2
            $result[0] | Should -Be "user-001"
            $result[1] | Should -Be "user-002"
        }

        It "Returns an empty array for empty output" {
            $result = @(ConvertTo-IdArray "")

            $result.Count | Should -Be 0
        }
    }

    Context "Get-RbacAssignments" {

        It "Parses valid RBAC JSON" {
            $json = @'
[
    {
        "PrincipalId": "group-001",
        "RoleId": "role-001",
        "Scope": "/subscriptions/test"
    }
]
'@

            $result = @(Get-RbacAssignments $json)

            $result.Count | Should -Be 1
            $result[0].PrincipalId | Should -Be "group-001"
            $result[0].RoleId | Should -Be "role-001"
            $result[0].Scope | Should -Be "/subscriptions/test"
        }

        It "Returns no assignments for an empty JSON array" {
            $result = @(Get-RbacAssignments "[]")

            $result.Count | Should -Be 0
        }

        It "Rejects malformed JSON" {
            {
                Get-RbacAssignments "{invalid-json}"
            } | Should -Throw
        }
    }

    Context "Get-RbacKeys" {

        It "Creates a stable comparison key" {
            $assignments = @(
                [PSCustomObject]@{
                    PrincipalId = "group-001"
                    RoleId = "role-001"
                    Scope = "/subscriptions/test"
                }
            )

            $result = @(Get-RbacKeys $assignments)

            $result.Count | Should -Be 1
            $result[0] | Should -Be "group-001|role-001|/subscriptions/test"
        }

        It "Sorts assignment keys consistently" {
            $assignments = @(
                [PSCustomObject]@{
                    PrincipalId = "group-002"
                    RoleId = "role-002"
                    Scope = "/subscriptions/test"
                },
                [PSCustomObject]@{
                    PrincipalId = "group-001"
                    RoleId = "role-001"
                    Scope = "/subscriptions/test"
                }
            )

            $result = @(Get-RbacKeys $assignments)

            $result.Count | Should -Be 2
            $result[0] | Should -Be "group-001|role-001|/subscriptions/test"
            $result[1] | Should -Be "group-002|role-002|/subscriptions/test"
        }
    }
}

Describe "Invoke-AzCli" {

    BeforeAll {
        $script:MockAzDirectory = Join-Path ([System.IO.Path]::GetTempPath()) "mock-az-$([guid]::NewGuid().ToString('N'))"

        New-Item -ItemType Directory -Path $script:MockAzDirectory -Force | Out-Null

        $script:MockAzScript = Join-Path $script:MockAzDirectory "az"

        
        $MockScriptLines = @(
            '#!/bin/sh'
            'case "$1" in'
            '    success)'
            '        printf "mock-output\n"'
            '        exit 0'
            '        ;;'
            '    warning)'
'        printf ''{"id":"user-001"}\n'''
'        printf "mock-warning\n" >&2'
'        exit 0'
'        ;;'
            '    failure)'
            '        printf "mock-error\n" >&2'
            '        exit 7'
            '        ;;'
            'esac'
        )


        [System.IO.File]::WriteAllLines(
            $script:MockAzScript,
            [string[]]$MockScriptLines
        )

        & chmod +x $script:MockAzScript
    }

    AfterAll {
        Remove-Item -Path $script:MockAzDirectory -Recurse -Force -ErrorAction SilentlyContinue
    }

    It "Returns output when Azure CLI succeeds" {
        $Result = Invoke-AzCli -Arguments @("success") -AzExecutable $script:MockAzScript

        $Result | Should -Be "mock-output"
    }
    It "Keeps standard error out of successful command output" {
    $Result = Invoke-AzCli `
        -Arguments @("warning") `
        -AzExecutable $script:MockAzScript

    $Result | Should -Be '{"id":"user-001"}'
    $Result | Should -Not -Match 'mock-warning'
}

    It "Preserves standard error diagnostics when Azure CLI fails" {
    $ErrorMessage = ""

    try {
        Invoke-AzCli -Arguments @("failure") -AzExecutable $script:MockAzScript
    }
    catch {
        $ErrorMessage = $_.Exception.Message
    }

    $ErrorMessage | Should -Match "Exit code: 7"
    $ErrorMessage | Should -Match "mock-error"
}

    It "Throws an error when the Azure CLI executable does not exist" {
        $MissingExecutable = Join-Path $script:MockAzDirectory "missing-az"

        {
            Invoke-AzCli -Arguments @("success") -AzExecutable $MissingExecutable
        } | Should -Throw "*executable was not found*"
    }
}
