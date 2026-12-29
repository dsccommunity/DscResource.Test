[System.Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseDeclaredVarsMoreThanAssignments', '')]
param ()

BeforeDiscovery {
    try
    {
        if (-not (Get-Module -Name 'DscResource.Test'))
        {
            # Assumes dependencies has been resolved, so if this module is not available, run 'noop' task.
            if (-not (Get-Module -Name 'DscResource.Test' -ListAvailable))
            {
                # Redirect all streams to $null, except the error stream (stream 2)
                & "$PSScriptRoot/../../../build.ps1" -Tasks 'noop' 3>&1 4>&1 5>&1 6>&1 > $null
            }

            # If the dependencies has not been resolved, this will throw an error.
            Import-Module -Name 'DscResource.Test' -Force -ErrorAction 'Stop'
        }
    }
    catch [System.IO.FileNotFoundException]
    {
        throw 'DscResource.Test module dependency not found. Please run ".\build.ps1 -ResolveDependency -Tasks build" first.'
    }
}

BeforeAll {
    $script:moduleName = 'DscResource.Test'

    # Make sure there are not other modules imported that will conflict with mocks.
    Get-Module -Name $script:moduleName -All | Remove-Module -Force

    # Re-import the module using force to get any code changes between runs.
    Import-Module -Name $script:moduleName -Force -ErrorAction 'Stop'

    $PSDefaultParameterValues['InModuleScope:ModuleName'] = $script:moduleName
    $PSDefaultParameterValues['Mock:ModuleName'] = $script:moduleName
    $PSDefaultParameterValues['Should:ModuleName'] = $script:moduleName
}

AfterAll {
    $PSDefaultParameterValues.Remove('Mock:ModuleName')
    $PSDefaultParameterValues.Remove('InModuleScope:ModuleName')
    $PSDefaultParameterValues.Remove('Should:ModuleName')

    # Unload the module being tested so that it doesn't impact any other tests.
    Get-Module -Name $script:moduleName -All | Remove-Module -Force
}

Describe 'Set-EnvironmentVariable' -Tag 'Private' {
    BeforeAll {
        Mock -CommandName 'Set-SystemEnvironmentVariable'
    }

    Context 'When setting a ''Machine'' variable' {
        BeforeAll {
            Mock -CommandName 'Set-Item'
        }

        It 'Should set the machine and session environment variable' {
            InModuleScope -ScriptBlock {
                Set-StrictMode -Version 1.0

                $setEnvironmentVariableParams = @{
                    Name    = 'MyTestVariable'
                    Value   = 'MyTestValue'
                    Machine = $true
                }

                { Set-EnvironmentVariable @setEnvironmentVariableParams } | Should -Not -Throw
            }

            Should -Invoke -CommandName 'Set-SystemEnvironmentVariable' -ParameterFilter {
                $Name -eq 'MyTestVariable' `
                    -and $Value -eq 'MyTestValue' `
                    -and $Target -eq [System.EnvironmentVariableTarget]::Machine
            } -Exactly -Times 1 -Scope It

            Should -Invoke -CommandName 'Set-Item' -ParameterFilter {
                $Path -eq 'env:\MyTestVariable' `
                    -and $Value -eq 'MyTestValue'
            } -Exactly -Times 1 -Scope It
        }

        It 'Should overwrite an existing machine and session environment variable' {
            InModuleScope -ScriptBlock {
                Set-StrictMode -Version 1.0

                Set-EnvironmentVariable -Name 'MyTestVariable' -Value 'InitialValue' -Machine
                Set-EnvironmentVariable -Name 'MyTestVariable' -Value 'UpdatedValue' -Machine
            }

            Should -Invoke -CommandName 'Set-SystemEnvironmentVariable' -ParameterFilter {
                $Name -eq 'MyTestVariable' `
                    -and $Value -eq 'InitialValue' `
                    -and $Target -eq [System.EnvironmentVariableTarget]::Machine
            } -Exactly -Times 1 -Scope It

            Should -Invoke -CommandName 'Set-SystemEnvironmentVariable' -ParameterFilter {
                $Name -eq 'MyTestVariable' `
                    -and $Value -eq 'UpdatedValue' `
                    -and $Target -eq [System.EnvironmentVariableTarget]::Machine
            } -Exactly -Times 1 -Scope It

            Should -Invoke -CommandName 'Set-Item' -ParameterFilter {
                $Path -eq 'env:\MyTestVariable' `
                    -and $Value -eq 'InitialValue'
            } -Exactly -Times 1 -Scope It

            Should -Invoke -CommandName 'Set-Item' -ParameterFilter {
                $Path -eq 'env:\MyTestVariable' `
                    -and $Value -eq 'UpdatedValue'
            } -Exactly -Times 1 -Scope It
        }

        It 'Should remove the machine and session environment variable when Value is empty string' {
            InModuleScope -ScriptBlock {
                Set-StrictMode -Version 1.0

                $setEnvironmentVariableParams = @{
                    Name    = 'MyTestVariable'
                    Value   = ''
                    Machine = $true
                }

                { Set-EnvironmentVariable @setEnvironmentVariableParams } | Should -Not -Throw
            }

            Should -Invoke -CommandName 'Set-SystemEnvironmentVariable' -ParameterFilter {
                $Name -eq 'MyTestVariable' `
                    -and $Value -eq '' `
                    -and $Target -eq [System.EnvironmentVariableTarget]::Machine
            } -Exactly -Times 1 -Scope It

            Should -Invoke -CommandName 'Set-Item' -ParameterFilter {
                $Path -eq 'env:\MyTestVariable' `
                    -and $Value -eq ''
            } -Exactly -Times 1 -Scope It
        }

        It 'Should remove the machine and session environment variable when Value is $null' {
            InModuleScope -ScriptBlock {
                Set-StrictMode -Version 1.0

                $setEnvironmentVariableParams = @{
                    Name    = 'MyTestVariable'
                    Value   = $null
                    Machine = $true
                }

                { Set-EnvironmentVariable @setEnvironmentVariableParams } | Should -Not -Throw
            }

            Should -Invoke -CommandName 'Set-SystemEnvironmentVariable' -ParameterFilter {
                $Name -eq 'MyTestVariable' `
                    -and $Value -eq '' `
                    -and $Target -eq [System.EnvironmentVariableTarget]::Machine
            } -Exactly -Times 1 -Scope It

            Should -Invoke -CommandName 'Set-Item' -ParameterFilter {
                $Path -eq 'env:\MyTestVariable' `
                    -and $Value -eq ''
            } -Exactly -Times 1 -Scope It
        }
    }

    Context 'When setting a ''User'' variable' {
        BeforeAll {
            Mock -CommandName 'Set-Item'
        }

        It 'Should set the user and session environment variable when Machine is not specified' {
            InModuleScope -ScriptBlock {
                Set-StrictMode -Version 1.0

                $setEnvironmentVariableParams = @{
                    Name  = 'MyTestVariable'
                    Value = 'MyTestValue'
                }

                { Set-EnvironmentVariable @setEnvironmentVariableParams } | Should -Not -Throw
            }

            Should -Invoke -CommandName 'Set-SystemEnvironmentVariable' -ParameterFilter {
                $Name -eq 'MyTestVariable' `
                    -and $Value -eq 'MyTestValue' `
                    -and $Target -eq [System.EnvironmentVariableTarget]::User
            } -Exactly -Times 1 -Scope It

            Should -Invoke -CommandName 'Set-Item' -ParameterFilter {
                $Path -eq 'env:\MyTestVariable' `
                    -and $Value -eq 'MyTestValue'
            } -Exactly -Times 1 -Scope It
        }

        It 'Should set the user and session environment variable when Machine is $false' {
            InModuleScope -ScriptBlock {
                Set-StrictMode -Version 1.0

                $setEnvironmentVariableParams = @{
                    Name    = 'MyTestVariable'
                    Value   = 'MyTestValue'
                    Machine = $false
                }

                { Set-EnvironmentVariable @setEnvironmentVariableParams } | Should -Not -Throw
            }

            Should -Invoke -CommandName 'Set-SystemEnvironmentVariable' -ParameterFilter {
                $Name -eq 'MyTestVariable' `
                    -and $Value -eq 'MyTestValue' `
                    -and $Target -eq [System.EnvironmentVariableTarget]::User
            } -Exactly -Times 1 -Scope It

            Should -Invoke -CommandName 'Set-Item' -ParameterFilter {
                $Path -eq 'env:\MyTestVariable' `
                    -and $Value -eq 'MyTestValue'
            } -Exactly -Times 1 -Scope It
        }

        It 'Should overwrite an existing user and session environment variable' {
            InModuleScope -ScriptBlock {
                Set-StrictMode -Version 1.0

                Set-EnvironmentVariable -Name 'MyTestVariable' -Value 'InitialValue'
                Set-EnvironmentVariable -Name 'MyTestVariable' -Value 'UpdatedValue'
            }

            Should -Invoke -CommandName 'Set-SystemEnvironmentVariable' -ParameterFilter {
                $Name -eq 'MyTestVariable' `
                    -and $Value -eq 'InitialValue' `
                    -and $Target -eq [System.EnvironmentVariableTarget]::User
            } -Exactly -Times 1 -Scope It

            Should -Invoke -CommandName 'Set-SystemEnvironmentVariable' -ParameterFilter {
                $Name -eq 'MyTestVariable' `
                    -and $Value -eq 'UpdatedValue' `
                    -and $Target -eq [System.EnvironmentVariableTarget]::User
            } -Exactly -Times 1 -Scope It

            Should -Invoke -CommandName 'Set-Item' -ParameterFilter {
                $Path -eq 'env:\MyTestVariable' `
                    -and $Value -eq 'InitialValue'
            } -Exactly -Times 1 -Scope It

            Should -Invoke -CommandName 'Set-Item' -ParameterFilter {
                $Path -eq 'env:\MyTestVariable' `
                    -and $Value -eq 'UpdatedValue'
            } -Exactly -Times 1 -Scope It
        }

        It 'Should remove the user and session environment variable when Value is empty string' {
            InModuleScope -ScriptBlock {
                Set-StrictMode -Version 1.0

                $setEnvironmentVariableParams = @{
                    Name  = 'MyTestVariable'
                    Value = ''
                }

                { Set-EnvironmentVariable @setEnvironmentVariableParams } | Should -Not -Throw
            }

            Should -Invoke -CommandName 'Set-SystemEnvironmentVariable' -ParameterFilter {
                $Name -eq 'MyTestVariable' `
                    -and $Value -eq '' `
                    -and $Target -eq [System.EnvironmentVariableTarget]::User
            } -Exactly -Times 1 -Scope It

            Should -Invoke -CommandName 'Set-Item' -ParameterFilter {
                $Path -eq 'env:\MyTestVariable' `
                    -and $Value -eq ''
            } -Exactly -Times 1 -Scope It
        }

        It 'Should remove the user and session environment variable when Value is $null' {
            InModuleScope -ScriptBlock {
                Set-StrictMode -Version 1.0

                $setEnvironmentVariableParams = @{
                    Name  = 'MyTestVariable'
                    Value = $null
                }

                { Set-EnvironmentVariable @setEnvironmentVariableParams } | Should -Not -Throw
            }

            Should -Invoke -CommandName 'Set-SystemEnvironmentVariable' -ParameterFilter {
                $Name -eq 'MyTestVariable' `
                    -and $Value -eq '' `
                    -and $Target -eq [System.EnvironmentVariableTarget]::User
            } -Exactly -Times 1 -Scope It

            Should -Invoke -CommandName 'Set-Item' -ParameterFilter {
                $Path -eq 'env:\MyTestVariable' `
                    -and $Value -eq ''
            } -Exactly -Times 1 -Scope It
        }
    }

    Context 'When updating the session environment provider' {
        BeforeAll {
            $script:mockSessionVariableName = 'DscResourceTest_{0}' -f ([System.Guid]::NewGuid().ToString('N'))
        }

        AfterEach {
            Remove-Item -Path "env:\$script:mockSessionVariableName" -ErrorAction 'SilentlyContinue'
        }

        AfterAll {
            Remove-Item -Path "env:\$script:mockSessionVariableName" -ErrorAction 'SilentlyContinue'
        }

        It 'Should set, overwrite, and remove the variable in the current session' {
            InModuleScope -Parameters @{
                mockVariableName = $script:mockSessionVariableName
            } -ScriptBlock {
                Set-StrictMode -Version 1.0

                Set-EnvironmentVariable -Name $mockVariableName -Value 'FirstValue'
                [System.Environment]::GetEnvironmentVariable($mockVariableName, 'Process') |
                    Should -Be 'FirstValue'

                Set-EnvironmentVariable -Name $mockVariableName -Value 'SecondValue'
                [System.Environment]::GetEnvironmentVariable($mockVariableName, 'Process') |
                    Should -Be 'SecondValue'

                Set-EnvironmentVariable -Name $mockVariableName -Value ''
                [System.Environment]::GetEnvironmentVariable($mockVariableName, 'Process') |
                    Should -BeNullOrEmpty
            }

            Should -Invoke -CommandName 'Set-SystemEnvironmentVariable' -Exactly -Times 3 -Scope It
        }
    }

    Context 'When invalid parameters are passed or an error occurs' {
        BeforeAll {
            Mock -CommandName 'Set-Item'
        }

        It 'Should throw when Name is empty' {
            InModuleScope -ScriptBlock {
                Set-StrictMode -Version 1.0

                { Set-EnvironmentVariable -Name '' -Value 'MyTestValue' } | Should -Throw
            }

            Should -Invoke -CommandName 'Set-SystemEnvironmentVariable' -Exactly -Times 0 -Scope It
            Should -Invoke -CommandName 'Set-Item' -Exactly -Times 0 -Scope It
        }

        It 'Should throw when Name is $null' {
            InModuleScope -ScriptBlock {
                Set-StrictMode -Version 1.0

                { Set-EnvironmentVariable -Name $null -Value 'MyTestValue' } | Should -Throw
            }

            Should -Invoke -CommandName 'Set-SystemEnvironmentVariable' -Exactly -Times 0 -Scope It
            Should -Invoke -CommandName 'Set-Item' -Exactly -Times 0 -Scope It
        }

        It 'Should propagate a terminating error from Set-SystemEnvironmentVariable' {
            Mock -CommandName 'Set-SystemEnvironmentVariable' -MockWith {
                throw 'Requested registry access is not allowed.'
            }

            InModuleScope -ScriptBlock {
                Set-StrictMode -Version 1.0

                $setEnvironmentVariableParams = @{
                    Name    = 'MyTestVariable'
                    Value   = 'MyTestValue'
                    Machine = $true
                }

                { Set-EnvironmentVariable @setEnvironmentVariableParams } |
                    Should -Throw -ExpectedMessage 'Requested registry access is not allowed.'
            }

            Should -Invoke -CommandName 'Set-SystemEnvironmentVariable' -Exactly -Times 1 -Scope It
            Should -Invoke -CommandName 'Set-Item' -Exactly -Times 0 -Scope It
        }
    }
}
