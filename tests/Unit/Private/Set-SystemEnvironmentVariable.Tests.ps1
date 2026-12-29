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

Describe 'Set-SystemEnvironmentVariable' -Tag 'Private' {
    BeforeAll {
        $script:mockVariableName = 'DscResourceTest_{0}' -f ([System.Guid]::NewGuid().ToString('N'))
    }

    AfterEach {
        Remove-Item -Path "env:\$script:mockVariableName" -ErrorAction 'SilentlyContinue'
    }

    AfterAll {
        Remove-Item -Path "env:\$script:mockVariableName" -ErrorAction 'SilentlyContinue'
    }

    Context 'When setting a Process environment variable' {
        It 'Should create a new Process environment variable' {
            InModuleScope -Parameters @{
                mockVariableName = $script:mockVariableName
            } -ScriptBlock {
                Set-StrictMode -Version 1.0

                $setSystemEnvironmentVariableParams = @{
                    Name   = $mockVariableName
                    Value  = 'InitialValue'
                    Target = 'Process'
                }

                { Set-SystemEnvironmentVariable @setSystemEnvironmentVariableParams } | Should -Not -Throw

                [System.Environment]::GetEnvironmentVariable($mockVariableName, 'Process') |
                    Should -Be 'InitialValue'
            }
        }

        It 'Should overwrite an existing Process environment variable' {
            InModuleScope -Parameters @{
                mockVariableName = $script:mockVariableName
            } -ScriptBlock {
                Set-StrictMode -Version 1.0

                Set-SystemEnvironmentVariable -Name $mockVariableName -Value 'InitialValue' -Target 'Process'
                Set-SystemEnvironmentVariable -Name $mockVariableName -Value 'UpdatedValue' -Target 'Process'

                [System.Environment]::GetEnvironmentVariable($mockVariableName, 'Process') |
                    Should -Be 'UpdatedValue'
            }
        }
    }

    Context 'When removing a Process environment variable' {
        It 'Should remove the Process environment variable when Value is empty string' {
            InModuleScope -Parameters @{
                mockVariableName = $script:mockVariableName
            } -ScriptBlock {
                Set-StrictMode -Version 1.0

                Set-SystemEnvironmentVariable -Name $mockVariableName -Value 'InitialValue' -Target 'Process'
                Set-SystemEnvironmentVariable -Name $mockVariableName -Value '' -Target 'Process'

                [System.Environment]::GetEnvironmentVariable($mockVariableName, 'Process') |
                    Should -BeNullOrEmpty
            }
        }

        It 'Should remove the Process environment variable when Value is $null' {
            InModuleScope -Parameters @{
                mockVariableName = $script:mockVariableName
            } -ScriptBlock {
                Set-StrictMode -Version 1.0

                Set-SystemEnvironmentVariable -Name $mockVariableName -Value 'InitialValue' -Target 'Process'
                Set-SystemEnvironmentVariable -Name $mockVariableName -Value $null -Target 'Process'

                [System.Environment]::GetEnvironmentVariable($mockVariableName, 'Process') |
                    Should -BeNullOrEmpty
            }
        }
    }

    Context 'When invalid parameters are passed' {
        It 'Should throw when Target is invalid' {
            InModuleScope -Parameters @{
                mockVariableName = $script:mockVariableName
            } -ScriptBlock {
                Set-StrictMode -Version 1.0

                {
                    Set-SystemEnvironmentVariable -Name $mockVariableName -Value 'Value' -Target 'InvalidTarget'
                } | Should -Throw
            }
        }

        It 'Should throw when Name is empty' {
            InModuleScope -ScriptBlock {
                Set-StrictMode -Version 1.0

                {
                    Set-SystemEnvironmentVariable -Name '' -Value 'Value' -Target 'Process'
                } | Should -Throw
            }
        }
    }
}
