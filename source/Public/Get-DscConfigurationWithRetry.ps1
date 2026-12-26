<#
    .SYNOPSIS
        Gets the local DSC configuration, retrying an LCM consistency-check race.

    .DESCRIPTION
        Calls Get-DscConfiguration synchronously on the local computer. Retries
        only the known CIM error that indicates a consistency check or pull
        operation is in progress. Other errors are thrown immediately.

        Retries are attempted within a 30-second window with a one-second delay
        between attempts. The window does not interrupt an ongoing DSC operation.

    .EXAMPLE
        Get-DscConfigurationWithRetry -Verbose -ErrorAction Stop

        Gets the local DSC configuration, retrying the known transient LCM error.
#>
function Get-DscConfigurationWithRetry
{
    [CmdletBinding()]
    param ()

    Invoke-DscConfigurationWithRetry -CommandName 'Get-DscConfiguration'
}
