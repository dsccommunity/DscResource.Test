<#
    .SYNOPSIS
        Sets or removes an environment variable for the specified target scope.

    .DESCRIPTION
        Wrapper around `[System.Environment]::SetEnvironmentVariable` that sets
        or removes an environment variable for the specified target scope
        (`Process`, `User`, or `Machine`). Wrapping the static .NET call enables
        safe cross-platform unit testing with Pester mocks.

    .PARAMETER Name
        The name of the environment variable to set or remove.

    .PARAMETER Value
        The value of the environment variable to set. If this is set to `$null`
        or an empty string (`''`), the environment variable will be removed.

    .PARAMETER Target
        The environment variable target scope (`Process`, `User`, or `Machine`).

    .EXAMPLE
        Set-SystemEnvironmentVariable -Name 'MyTestVariable' -Value 'MyTestValue' -Target 'Process'

        Sets the process-scoped environment variable `MyTestVariable` to `MyTestValue`.
#>
function Set-SystemEnvironmentVariable
{
    [System.Diagnostics.CodeAnalysis.SuppressMessageAttribute(
        'PSUseShouldProcessForStateChangingFunctions',
        '',
        Justification = 'Internal wrapper around [System.Environment]::SetEnvironmentVariable for unit testing.'
    )]
    [CmdletBinding()]
    param
    (
        [Parameter(Mandatory = $true)]
        [System.String]
        $Name,

        [Parameter(Mandatory = $true)]
        [AllowEmptyString()]
        [System.String]
        $Value,

        [Parameter(Mandatory = $true)]
        [System.EnvironmentVariableTarget]
        $Target
    )

    [System.Environment]::SetEnvironmentVariable($Name, $Value, $Target)
}
