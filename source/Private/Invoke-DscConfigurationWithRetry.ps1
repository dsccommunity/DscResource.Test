<#
    .SYNOPSIS
        Retries a local synchronous DSC read or compliance test on a known LCM error.

    .PARAMETER CommandName
        The native DSC command to invoke.

    .PARAMETER RetryTimeout
        The time window in which another attempt can start. It does not impose
        a timeout on the native command.
#>
function Invoke-DscConfigurationWithRetry
{
    [CmdletBinding()]
    param
    (
        [Parameter(Mandatory = $true)]
        [ValidateSet('Get-DscConfiguration', 'Test-DscConfiguration')]
        [System.String]
        $CommandName,

        [Parameter()]
        [System.TimeSpan]
        $RetryTimeout = [System.TimeSpan]::FromSeconds(30)
    )

    $timer = [System.Diagnostics.Stopwatch]::StartNew()
    $attempt = 0
    $retryDelay = [System.TimeSpan]::FromSeconds(1)
    $busyMessage = 'Cannot invoke the {0} cmdlet. The Consistency Check or Pull cmdlet is in progress' -f $CommandName

    # The native commands report different error IDs for the same LCM refusal.
    $busyErrorId = if ($CommandName -eq 'Get-DscConfiguration')
    {
        'MI RESULT 1,Get-DscConfiguration'
    }
    else
    {
        'MI RESULT 1'
    }

    do
    {
        $attempt++

        try
        {
            # Buffer each attempt so no partial output escapes if the attempt fails.
            $result = @(& $CommandName -ErrorAction Stop)

            if ($attempt -gt 1)
            {
                Write-Verbose -Message ('LCM_RETRY_RECOVERED command={0} attempt={1} elapsedMs={2}' -f $CommandName, $attempt, $timer.ElapsedMilliseconds) -Verbose
            }

            return $result
        }
        catch
        {
            # MI RESULT 1 alone also represents unrelated failures.
            if ($_.Exception -isnot [Microsoft.Management.Infrastructure.CimException] -or
                $_.FullyQualifiedErrorId -ne $busyErrorId -or
                -not $_.Exception.Message.StartsWith($busyMessage, [System.StringComparison]::Ordinal))
            {
                throw
            }

            if (($timer.Elapsed + $retryDelay) -ge $RetryTimeout)
            {
                throw
            }

            Write-Verbose -Message ('LCM_RETRY command={0} attempt={1} elapsedMs={2}: {3}' -f $CommandName, $attempt, $timer.ElapsedMilliseconds, $_.Exception.Message) -Verbose

            Start-Sleep -Seconds 1

            # Do not start a new attempt if the delay used the remaining window.
            if ($timer.Elapsed -ge $RetryTimeout)
            {
                throw
            }
        }
    } while ($true)
}
