<#
    .SYNOPSIS
        Tests the local DSC configuration, retrying an LCM consistency-check race.

    .DESCRIPTION
        Calls Test-DscConfiguration synchronously on the local computer. Retries
        only the known CIM error that indicates a consistency check or pull
        operation is in progress. Other errors are thrown immediately. A false
        compliance result is returned unchanged and is not retried.

        Retries are attempted within a 30-second window with a one-second delay
        between attempts. The window does not interrupt an ongoing DSC operation.

    .EXAMPLE
        Test-DscConfigurationWithRetry -Verbose -ErrorAction Stop

        Tests the local DSC configuration, retrying the known transient LCM error.
#>
function Test-DscConfigurationWithRetry
{
    [CmdletBinding()]
    param ()

    Invoke-DscConfigurationWithRetry -CommandName 'Test-DscConfiguration'
}
