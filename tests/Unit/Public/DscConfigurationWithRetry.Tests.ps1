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

Describe 'DSC configuration retry commands' -Tag 'Public' {
    BeforeAll {
        $script:module = Get-Module -Name $script:moduleName

        # Stub the native commands inside the module on every platform.
        InModuleScope -ScriptBlock {
            function script:Invoke-DscRetryTestStub
            {
                param
                (
                    [System.String]
                    $CommandName,

                    [System.Management.Automation.ActionPreference]
                    $NativeErrorAction
                )

                $script:retryTestCalls.Add($CommandName)
                $script:retryTestErrorActions.Add($NativeErrorAction)

                if ($script:retryTestErrors.Count -gt 0)
                {
                    $errorRecord = $script:retryTestErrors.Dequeue()

                    if ($script:retryTestPartialOutput)
                    {
                        'partial output from failed attempt'
                    }

                    throw $errorRecord
                }

                return $script:retryTestResult
            }

            function script:Get-DscConfiguration
            {
                [CmdletBinding()]
                param ()

                Invoke-DscRetryTestStub -CommandName 'Get-DscConfiguration' -NativeErrorAction $PSBoundParameters.ErrorAction
            }

            function script:Test-DscConfiguration
            {
                [CmdletBinding()]
                param ()

                Invoke-DscRetryTestStub -CommandName 'Test-DscConfiguration' -NativeErrorAction $PSBoundParameters.ErrorAction
            }
        }

        function Get-RetryTestErrorRecord
        {
            param
            (
                [System.String]
                $Message,

                [System.String]
                $ErrorId,

                [System.Management.Automation.SwitchParameter]
                $NonCim
            )

            $exception = if ($NonCim)
            {
                [System.InvalidOperationException]::new($Message)
            }
            else
            {
                [Microsoft.Management.Infrastructure.CimException]::new($Message)
            }

            return [System.Management.Automation.ErrorRecord]::new(
                $exception, $ErrorId, [System.Management.Automation.ErrorCategory]::NotSpecified, $null
            )
        }

        function Push-RetryTestError
        {
            param
            (
                [System.Management.Automation.ErrorRecord]
                $ErrorRecord
            )

            & $script:module {
                param ($Record)

                $script:retryTestErrors.Enqueue($Record)
            } $ErrorRecord
        }
    }

    BeforeEach {
        InModuleScope -ScriptBlock {
            $script:retryTestCalls = [System.Collections.Generic.List[System.String]]::new()
            $script:retryTestErrorActions = [System.Collections.Generic.List[System.Management.Automation.ActionPreference]]::new()
            $script:retryTestErrors = [System.Collections.Generic.Queue[System.Management.Automation.ErrorRecord]]::new()
            $script:retryTestResult = @('first successful item', 'second successful item')
            $script:retryTestPartialOutput = $false
        }

        Mock -CommandName Start-Sleep
    }

    It 'Should export both public commands but not the private helper' {
        $exportedCommands = (Get-Module -Name $script:moduleName).ExportedCommands.Keys

        $exportedCommands | Should -Contain 'Get-DscConfigurationWithRetry'
        $exportedCommands | Should -Contain 'Test-DscConfigurationWithRetry'
        $exportedCommands | Should -Not -Contain 'Invoke-DscConfigurationWithRetry'
    }

    Context 'For <CommandName>' -ForEach @(
        @{
            CommandName = 'Get-DscConfiguration'
            ErrorId     = 'MI RESULT 1,Get-DscConfiguration'
            OtherId     = 'MI RESULT 1'
        }
        @{
            CommandName = 'Test-DscConfiguration'
            ErrorId     = 'MI RESULT 1'
            OtherId     = 'MI RESULT 1,Get-DscConfiguration'
        }
    ) {
        BeforeAll {
            $publicCommand = '{0}WithRetry' -f $CommandName
            $busyMessage = 'Cannot invoke the {0} cmdlet. The Consistency Check or Pull cmdlet is in progress and must return before {0} can be invoked.' -f $CommandName
        }

        It 'Should return the native output without retrying when successful' {
            $result = @(& $publicCommand -ErrorAction Stop)

            $result.Count | Should -Be 2
            $result[0] | Should -Be 'first successful item'
            $result[1] | Should -Be 'second successful item'
            (& $script:module { $script:retryTestCalls.Count }) | Should -Be 1
            (& $script:module { $script:retryTestCalls[0] }) | Should -Be $CommandName
            (& $script:module { $script:retryTestErrorActions[0] }) | Should -Be 'Stop'
            Should -Invoke -CommandName Start-Sleep -Exactly -Times 0 -Scope It
        }

        It 'Should retry a matching CIM refusal without returning partial output' {
            Push-RetryTestError -ErrorRecord (Get-RetryTestErrorRecord -Message $busyMessage -ErrorId $ErrorId)
            InModuleScope -ScriptBlock { $script:retryTestPartialOutput = $true }

            $records = @(& $publicCommand -ErrorAction Stop 4>&1)
            $verboseRecords = @($records | Where-Object { $_ -is [System.Management.Automation.VerboseRecord] })
            $result = @($records | Where-Object { $_ -isnot [System.Management.Automation.VerboseRecord] })

            $result.Count | Should -Be 2
            $result[0] | Should -Be 'first successful item'
            $result[1] | Should -Be 'second successful item'
            $verboseRecords.Count | Should -Be 2
            $verboseRecords[0].Message | Should -Match ('^LCM_RETRY command={0} attempt=1 ' -f $CommandName)
            $verboseRecords[1].Message | Should -Match ('^LCM_RETRY_RECOVERED command={0} attempt=2 ' -f $CommandName)
            (& $script:module { $script:retryTestCalls.Count }) | Should -Be 2
            (& $script:module { $script:retryTestErrorActions | Where-Object { $_ -ne 'Stop' } }) | Should -BeNullOrEmpty
            Should -Invoke -CommandName Start-Sleep -Exactly -Times 1 -Scope It -ParameterFilter { $Seconds -eq 1 }
        }

        It 'Should throw a CIM error with the same ID but an unrelated message immediately' {
            Push-RetryTestError -ErrorRecord (Get-RetryTestErrorRecord -Message 'An unrelated CIM error' -ErrorId $ErrorId)

            { & $publicCommand -ErrorAction Stop } | Should -Throw -ExpectedMessage 'An unrelated CIM error' -ErrorId $ErrorId

            (& $script:module { $script:retryTestCalls.Count }) | Should -Be 1
            Should -Invoke -CommandName Start-Sleep -Exactly -Times 0 -Scope It
        }

        It 'Should throw a CIM error with a different ID immediately' {
            Push-RetryTestError -ErrorRecord (Get-RetryTestErrorRecord -Message $busyMessage -ErrorId $OtherId)

            { & $publicCommand -ErrorAction Stop } | Should -Throw -ErrorId $OtherId

            (& $script:module { $script:retryTestCalls.Count }) | Should -Be 1
            Should -Invoke -CommandName Start-Sleep -Exactly -Times 0 -Scope It
        }

        It 'Should throw a non-CIM exception with the matching message and ID immediately' {
            Push-RetryTestError -ErrorRecord (Get-RetryTestErrorRecord -Message $busyMessage -ErrorId $ErrorId -NonCim)

            { & $publicCommand -ErrorAction Stop } | Should -Throw -ExceptionType ([System.InvalidOperationException])

            (& $script:module { $script:retryTestCalls.Count }) | Should -Be 1
            Should -Invoke -CommandName Start-Sleep -Exactly -Times 0 -Scope It
        }

        It 'Should preserve the refusal when the retry window is exhausted' {
            Push-RetryTestError -ErrorRecord (Get-RetryTestErrorRecord -Message $busyMessage -ErrorId $ErrorId)

            $caughtError = $null

            try
            {
                & $script:module {
                    param ($Name)

                    Invoke-DscConfigurationWithRetry -CommandName $Name -RetryTimeout ([System.TimeSpan]::Zero)
                } $CommandName
            }
            catch
            {
                $caughtError = $_
            }

            $caughtError.FullyQualifiedErrorId | Should -Be $ErrorId
            $caughtError.Exception | Should -BeOfType 'Microsoft.Management.Infrastructure.CimException'
            $caughtError.Exception.Message | Should -Be $busyMessage
            (& $script:module { $script:retryTestCalls.Count }) | Should -Be 1
            Should -Invoke -CommandName Start-Sleep -Exactly -Times 0 -Scope It
        }
    }

    Context 'When the retry delay exhausts the window' {
        It 'Should throw the last refusal without starting another native call' {
            $message = 'Cannot invoke the Get-DscConfiguration cmdlet. The Consistency Check or Pull cmdlet is in progress.'
            Push-RetryTestError -ErrorRecord (Get-RetryTestErrorRecord -Message $message -ErrorId 'MI RESULT 1,Get-DscConfiguration')

            Mock -CommandName Start-Sleep -MockWith {
                # Simulate the runner resuming later than the requested delay.
                [System.Threading.Thread]::Sleep(10200)
            }

            {
                & $script:module {
                    Invoke-DscConfigurationWithRetry -CommandName 'Get-DscConfiguration' -RetryTimeout ([System.TimeSpan]::FromSeconds(10))
                }
            } | Should -Throw -ExpectedMessage $message -ErrorId 'MI RESULT 1,Get-DscConfiguration'

            (& $script:module { $script:retryTestCalls.Count }) | Should -Be 1
            Should -Invoke -CommandName Start-Sleep -Exactly -Times 1 -Scope It
        }
    }

    Context 'When the configuration is not compliant' {
        It 'Should preserve a false Boolean result without retrying' {
            InModuleScope -ScriptBlock { $script:retryTestResult = $false }

            $result = Test-DscConfigurationWithRetry -ErrorAction Stop

            $result | Should -BeOfType 'System.Boolean'
            $result | Should -BeFalse
            (& $script:module { $script:retryTestCalls.Count }) | Should -Be 1
            Should -Invoke -CommandName Start-Sleep -Exactly -Times 0 -Scope It
        }

        It 'Should preserve a false string result after retrying' {
            InModuleScope -ScriptBlock { $script:retryTestResult = 'False' }

            $message = 'Cannot invoke the Test-DscConfiguration cmdlet. The Consistency Check or Pull cmdlet is in progress and must return before Test-DscConfiguration can be invoked.'
            Push-RetryTestError -ErrorRecord (Get-RetryTestErrorRecord -Message $message -ErrorId 'MI RESULT 1')

            $result = Test-DscConfigurationWithRetry -ErrorAction Stop

            $result | Should -BeOfType 'System.String'
            $result | Should -BeExactly 'False'
            (& $script:module { $script:retryTestCalls.Count }) | Should -Be 2
            Should -Invoke -CommandName Start-Sleep -Exactly -Times 1 -Scope It
        }
    }
}
