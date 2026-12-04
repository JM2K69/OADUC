<#
    The technical log of the console and the log of the system.

    - The technical log: what goes wrong where the console runs (LDAP, SYSVOL, samba-tool,
      smbclient, the commands with their output), to find the cause afterwards. One file per day in
      the data of the user (%LOCALAPPDATA%\OADUC\Logs, ~/.local/share/OADUC/Logs):
      oaduc-<yyyy-MM-dd>.log, an entry per line, its details indented below it. Log.Level of the
      configuration says what it keeps; the files older than Log.RetentionDays are deleted the first
      time the console writes there.
    - The log of the system (Log.SystemLog), for a SIEM: each change of the audit log and each error
      of the technical log, in the Windows event log (Application, source OADUC: an event ID per
      action, Register-OADUCEventSource once per computer) or in syslog/journald (logger, tag oaduc).

    Writing a log never stops the console: a log that cannot be written is left aside.
#>

$script:OADUCLogLevels = @{ Error = 1; Warning = 2; Information = 3; Verbose = 4 }
$script:OADUCLogState = @{ Purged = $false; EventSourceMissing = $false; InSystemLog = $false }

# The event IDs of the system log: one per action of the audit log, 2000 the warnings, 3000 the
# errors of the technical log. Never changed once given: a SIEM filters on them.
$script:OADUCAuditEventId = @{
    # The fine-grained password policies, the configuration and the central audit log, as HGPM
    # numbers them.
    NewPasswordPolicy = 1050; SetPasswordPolicy = 1051; RemovePasswordPolicy = 1052
    SaveConfiguration = 1060; InitializeAuditShare = 1062; PurgeAuditLog = 1064
    # The users and computers, from 1100: numbers HGPM does not use.
    EnableAccount = 1101; DisableAccount = 1102; UnlockAccount = 1103; ResetPassword = 1104
    NewUser = 1111; NewGroup = 1112; NewComputer = 1113; NewContact = 1114; NewOrganizationalUnit = 1115
    RenameObject = 1121; MoveObject = 1122; RemoveObject = 1123; SetDeletionProtection = 1124; SetAttributes = 1125
    AddGroupMember = 1131; RemoveGroupMember = 1132
    # LAPS: a password read, its expiration changed.
    ReadLapsPassword = 1141; SetLapsPasswordExpiration = 1142
    # The permissions of an object: an entry added or removed, its owner, its inheritance.
    AddPermission = 1151; RemovePermission = 1152; SetOwner = 1153; SetInheritance = 1154
    # The DNS: a record added, changed, deleted; a zone created, changed, deleted.
    AddDnsRecord = 1161; SetDnsRecord = 1162; RemoveDnsRecord = 1163; NewDnsZone = 1164; SetDnsZone = 1165; RemoveDnsZone = 1166
    # The DHCP: a scope created, changed, deleted; a reservation added, changed, deleted; a lease
    # deleted; an option set, deleted; a server authorized in the domain, or no longer; an option
    # defined, its definition changed, deleted; a class added, changed, deleted; a policy created,
    # changed, deleted.
    NewDhcpScope = 1171; SetDhcpScope = 1172; RemoveDhcpScope = 1173; AddDhcpReservation = 1174; SetDhcpReservation = 1175; RemoveDhcpReservation = 1176
    RemoveDhcpLease = 1177; SetDhcpOption = 1178; RemoveDhcpOption = 1179; AuthorizeDhcpServer = 1180; UnauthorizeDhcpServer = 1181
    AddDhcpOptionDefinition = 1182; SetDhcpOptionDefinition = 1183; RemoveDhcpOptionDefinition = 1184; AddDhcpClass = 1185; SetDhcpClass = 1186; RemoveDhcpClass = 1187
    NewDhcpPolicy = 1188; SetDhcpPolicy = 1189; RemoveDhcpPolicy = 1190
}

# The folder of the data of the user: OADUC_DATA_PATH (the tests), else %LOCALAPPDATA%\OADUC or
# ~/.local/share/OADUC ($XDG_DATA_HOME/OADUC).
function Get-OADUCDataPath {
    [CmdletBinding()]
    [OutputType([string])]
    param()

    if ($env:OADUC_DATA_PATH) { return $env:OADUC_DATA_PATH }
    $data = if ($IsWindows) { [Environment]::GetFolderPath([Environment+SpecialFolder]::LocalApplicationData) } elseif ($env:XDG_DATA_HOME) { $env:XDG_DATA_HOME } else { Join-Path $HOME '.local' 'share' }
    if (-not $data) { $data = $HOME }
    Join-Path $data 'OADUC'
}

# The folder of the technical log: OADUC_LOG_PATH, else the data of the user.
function Get-OADUCLogPath {
    [CmdletBinding()]
    [OutputType([string])]
    param()

    if ($env:OADUC_LOG_PATH) { return $env:OADUC_LOG_PATH }
    Join-Path (Get-OADUCDataPath) 'Logs'
}

# A folder, created with its parents when it is not there.
function New-OADUCFolder {
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)] [string]$Path)

    $full = $PSCmdlet.GetUnresolvedProviderPathFromPSPath($Path)
    if ([System.IO.Directory]::Exists($full)) { return }
    if ($PSCmdlet.ShouldProcess($full, 'Create the folder')) { $null = [System.IO.Directory]::CreateDirectory($full) }
}

# Adds an entry to the technical log when Log.Level keeps it, and an error or a warning to the log
# of the system. $Detail: what explains it (the command, its output, the server...), one line each.
function Write-OADUCLogEntry {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [ValidateSet('Error', 'Warning', 'Information', 'Verbose')] [string]$Level,
        # What wrote it: LDAP, SYSVOL, smbclient, samba-tool, a console...
        [Parameter(Mandatory)] [string]$Source,
        [Parameter(Mandatory)] [AllowEmptyString()] [string]$Message,
        [System.Collections.IDictionary]$Detail,
        [System.Management.Automation.ErrorRecord]$ErrorRecord
    )

    try {
        $setting = (Get-OADUCConfigurationData).Log
        $kept = $script:OADUCLogLevels["$($setting.Level)"]
        if (-not $kept) { $kept = $script:OADUCLogLevels.Warning }
        $now = [datetime]::UtcNow
        if ($script:OADUCLogLevels[$Level] -le $kept) {
            $lines = [System.Collections.Generic.List[string]]::new()
            $lines.Add(('{0} {1,-11} {2,-12} {3}' -f $now.ToString('yyyy-MM-ddTHH:mm:ss.fffZ', [cultureinfo]::InvariantCulture), $Level.ToUpperInvariant(), $Source, $Message))
            if ($Detail) { foreach ($name in $Detail.Keys) { foreach ($text in @("$($Detail[$name])" -split '\r?\n' | Where-Object { $_ })) { $lines.Add("    ${name}: $text") } } }
            if ($ErrorRecord) {
                $lines.Add("    Exception: $($ErrorRecord.Exception.GetType().FullName): $($ErrorRecord.Exception.GetBaseException().Message)")
                foreach ($text in @("$($ErrorRecord.ScriptStackTrace)" -split '\r?\n' | Where-Object { $_ })) { $lines.Add("    at $text") }
            }
            $folder = Get-OADUCLogPath
            $null = New-Item -ItemType Directory -Path $folder -Force -ErrorAction Stop -WhatIf:$false
            if (-not $script:OADUCLogState.Purged) {
                $script:OADUCLogState.Purged = $true
                $days = 30
                if ([int]::TryParse("$($setting.RetentionDays)", [ref]$days) -and $days -gt 0) {
                    Get-ChildItem -LiteralPath $folder -File -Filter 'oaduc-*.log' -ErrorAction SilentlyContinue |
                        Where-Object { $_.LastWriteTimeUtc -lt $now.AddDays(-$days) } | Remove-Item -Force -ErrorAction SilentlyContinue
                }
            }
            $file = Join-Path $folder ('oaduc-{0}.log' -f $now.ToString('yyyy-MM-dd', [cultureinfo]::InvariantCulture))
            $bytes = [System.Text.Encoding]::UTF8.GetBytes((($lines -join "`n") + "`n"))
            $stream = [System.IO.FileStream]::new($file, [System.IO.FileMode]::Append, [System.IO.FileAccess]::Write, [System.IO.FileShare]::ReadWrite)
            try { $stream.Write($bytes, 0, $bytes.Length) } finally { $stream.Dispose() }
        }
    } catch {
        Write-Verbose "The technical log is not written: $($_.Exception.Message)"
    }
    if ($Level -in 'Error', 'Warning') {
        $id = if ($Level -eq 'Error') { 3000 } else { 2000 }
        $text = "OADUC $($Level.ToLowerInvariant()) ($Source): $Message"
        if ($ErrorRecord) { $text += " - $($ErrorRecord.Exception.GetBaseException().Message)" }
        Write-OADUCSystemLog -Level $Level -EventId $id -Message $text
    }
}

# Sends an event to the log of the system when Log.SystemLog is on: the Windows event log (source
# OADUC, Application), else syslog/journald (logger -t oaduc).
function Write-OADUCSystemLog {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [ValidateSet('Error', 'Warning', 'Information')] [string]$Level,
        [Parameter(Mandatory)] [int]$EventId,
        [Parameter(Mandatory)] [string]$Message
    )

    # The tests (CI/Invoke-Tests.ps1) write nothing there.
    if ($script:OADUCLogState.InSystemLog -or $env:OADUC_SKIP_SYSTEM_LOG) { return }
    try {
        if ((Get-OADUCConfigurationData).Log.SystemLog -eq $false) { return }
    } catch { return }
    $script:OADUCLogState.InSystemLog = $true
    try {
        if ($IsWindows) {
            if ($script:OADUCLogState.EventSourceMissing) { return }
            try {
                $type = [System.Diagnostics.EventLogEntryType]$Level
                # 32766 characters at most in an event.
                [System.Diagnostics.EventLog]::WriteEntry('OADUC', $Message.Substring(0, [Math]::Min($Message.Length, 31000)), $type, $EventId)
            } catch {
                # Not registered: only an administrator creates the source.
                $script:OADUCLogState.EventSourceMissing = $true
                Write-OADUCLogEntry -Level Information -Source 'Event log' -Message 'The event source OADUC is not registered on this computer: nothing goes to the event log until an administrator runs Register-OADUCEventSource.' -Detail @{ Error = $_.Exception.GetBaseException().Message }
            }
            return
        }
        $logger = Get-Command -Name 'logger' -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if (-not $logger) { return }
        $priority = switch ($Level) { 'Error' { 'user.err' } 'Warning' { 'user.warning' } default { 'user.notice' } }
        $null = Invoke-OADUCNativeCommand -FilePath $logger.Source -TimeoutSeconds 10 -ArgumentList '-t', 'oaduc', '-p', $priority, '--', "[$EventId] $Message"
    } catch {
        Write-Verbose "The log of the system is not written: $($_.Exception.Message)"
    } finally {
        $script:OADUCLogState.InSystemLog = $false
    }
}
