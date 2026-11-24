function Register-OADUCEventSource {
    <#
    .SYNOPSIS
        Registers the event source OADUC in the Windows event log of this computer, once.
    .DESCRIPTION
        The consoles send each change of the audit log and each error of their technical log to the
        log of the system (Log.SystemLog of the configuration), for a SIEM: on Windows, the
        Application event log, source OADUC, an event ID per action. Only an administrator creates an
        event source: run Register-OADUCEventSource once per computer, in PowerShell run as an
        administrator (a deployment script, a GPO startup script). Until then, the consoles of the
        computer write nothing to the event log, and say so in their technical log.

        On Linux there is nothing to register: the consoles send their events to syslog/journald
        with logger (tag oaduc), as any account may.
    .EXAMPLE
        Register-OADUCEventSource
    .EXAMPLE
        # The events of OADUC, newest first
        Get-WinEvent -FilterHashtable @{ LogName = 'Application'; ProviderName = 'OADUC' } -MaxEvents 20
    .OUTPUTS
        OADUC.EventSource
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/register-psgpoeventsource/
    .LINK
        Invoke-OADUCAuditRetention
    #>
    [CmdletBinding(SupportsShouldProcess)]
    [OutputType('OADUC.EventSource')]
    param()

    if (-not $IsWindows) { throw 'The event log is the one of Windows: on Linux the consoles send their events to syslog/journald (logger -t oaduc), nothing to register.' }
    $exists = $false
    try { $exists = [System.Diagnostics.EventLog]::SourceExists('OADUC') } catch { Write-Verbose "The event sources cannot be read: $($_.Exception.Message)" }
    if (-not $exists) {
        if (-not $PSCmdlet.ShouldProcess('Application', 'Register the event source OADUC')) { return }
        try {
            [System.Diagnostics.EventLog]::CreateEventSource('OADUC', 'Application')
        } catch {
            throw "The event source OADUC is not registered: $($_.Exception.GetBaseException().Message) Run PowerShell as an administrator."
        }
    }
    [pscustomobject]@{ PSTypeName = 'OADUC.EventSource'; Source = 'OADUC'; Log = 'Application'; Created = -not $exists }
}
