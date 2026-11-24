<#
    Files of the SYSVOL share of the domain controller an OADUCLdapDirectory was read from: the
    configuration of OADUC for the domain (SYSVOL\<domain>\OADUC\Configuration.psd1). With Samba,
    SYSVOL is not replicated between domain controllers, so the changes go where the directory
    comes from.

    - Windows: the UNC path \\<server>\<share>\..., with the identity of the session, or the
      account of -Credential through an SMB connection to the share.
    - Linux/macOS: smbclient with Kerberos (kinit), as .NET has no SMB client there.

    A file is written aside, then renamed over the former one: a console reading it meanwhile
    reads the former file or the new one, never half of it.
#>

# Windows, a directory read with -Credential: SYSVOL is reached with that account too, as LDAP is
# (Use-OADUCSysvolCredential), the connections opened once.
$script:OADUCSysvolConnections = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)

# Runs smbclient commands on a share; returns its output, $null when the file is missing and
# -AllowMissing is set, and throws on any other error.
function Invoke-OADUCSmbClient {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [string]$Server,
        [Parameter(Mandatory)] [string]$Share,
        [Parameter(Mandatory)] [string]$Command,
        [switch]$AllowMissing,
        # NT_STATUS errors that are not failures (an existing folder for mkdir).
        [string[]]$IgnoreStatus = @(),
        # The exit code of smbclient is not a failure when its only errors are those ignored (a
        # folder it cannot read in a recursive copy).
        [switch]$IgnoreExitCode,
        [int]$TimeoutSeconds = 120
    )

    $smbclient = Get-Command -Name 'smbclient' -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $smbclient) { throw 'Reading SYSVOL needs smbclient on this computer (Debian/Ubuntu: apt install smbclient; RHEL/Fedora: dnf install samba-client).' }
    # Never a password prompt: no standard input, Kerberos only. Not --no-pass: with it,
    # smbclient does not use the Kerberos ticket ("No password for user principal").
    $result = Invoke-OADUCNativeCommand -FilePath $smbclient.Source -TimeoutSeconds $TimeoutSeconds `
        -ArgumentList "//$Server/$Share", '--use-kerberos=required', '-c', $Command
    $output = @($result.Output) + @("$($result.Error)" -split '\r?\n' | Where-Object { $_ })
    $status = @($output | Select-String -Pattern 'NT_STATUS_[A-Z_]+' -AllMatches | ForEach-Object { $_.Matches.Value } | Where-Object { $_ -notin $IgnoreStatus })
    $missing = @($status | Where-Object { $_ -in 'NT_STATUS_OBJECT_NAME_NOT_FOUND', 'NT_STATUS_OBJECT_PATH_NOT_FOUND', 'NT_STATUS_NO_SUCH_FILE' })
    if ($AllowMissing -and $missing.Count) { return $null }
    if ($status.Count -or ($result.ExitCode -ne 0 -and -not $IgnoreExitCode)) {
        throw "smbclient //$Server/$Share failed: $(($output | Where-Object { $_ }) -join ' ')"
    }
    , $output
}

# A file of a SYSVOL share of the domain controller (path with \ from the root of the share):
# its bytes, $null when it does not exist.
function Read-OADUCSysvolItem {
    [CmdletBinding()]
    [OutputType([byte[]])]
    param(
        [Parameter(Mandatory)] [OADUCLdapDirectory]$Directory,
        [Parameter(Mandatory)] [string]$Share,
        [Parameter(Mandatory)] [string]$Path
    )

    if ($IsWindows) {
        Use-OADUCSysvolCredential -Directory $Directory -Share $Share
        $file = "\\$($Directory.Server)\$Share\$Path"
        if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { return $null }
        return , [System.IO.File]::ReadAllBytes($file)
    }
    Assert-OADUCKerberosOnly -Directory $Directory
    $local = [System.IO.Path]::GetTempFileName()
    try {
        $result = Invoke-OADUCSmbClient -Server $Directory.Server -Share $Share -AllowMissing -Command ('get "{0}" "{1}"' -f $Path, $local)
        if ($null -eq $result) { return $null }
        return , [System.IO.File]::ReadAllBytes($local)
    } finally {
        Remove-Item -LiteralPath $local -Force -ErrorAction SilentlyContinue -WhatIf:$false
    }
}

# Writes a file of a SYSVOL share: $Path in the folder $Base (which exists), the folders of
# $Path created when needed.
function Write-OADUCSysvolItem {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [OADUCLdapDirectory]$Directory,
        [Parameter(Mandatory)] [string]$Share,
        [Parameter(Mandatory)] [string]$Base,
        [Parameter(Mandatory)] [string]$Path,
        [Parameter(Mandatory)] [AllowEmptyCollection()] [byte[]]$Bytes
    )

    # Not Split-Path: on Linux it turns the \ of the path into /.
    $separator = $Path.LastIndexOfAny([char[]]'\/')
    $folder = if ($separator -gt 0) { $Path.Substring(0, $separator) } else { '' }
    # Written aside, then renamed over the file (see the header of this file).
    $aside = '{0}.{1}.tmp' -f $Path, [guid]::NewGuid().ToString('N').Substring(0, 8)
    if ($IsWindows) {
        Use-OADUCSysvolCredential -Directory $Directory -Share $Share
        $file = "\\$($Directory.Server)\$Share\$Base\$Path"
        $temporary = "\\$($Directory.Server)\$Share\$Base\$aside"
        $null = New-Item -ItemType Directory -Path (Split-Path -Path $file -Parent) -Force -WhatIf:$false
        try {
            [System.IO.File]::WriteAllBytes($temporary, $Bytes)
            [System.IO.File]::Move($temporary, $file, $true)
        } catch {
            try { [System.IO.File]::Delete($temporary) } catch { Write-Verbose "$temporary not deleted: $($_.Exception.Message)" }
            throw
        }
        return
    }
    Assert-OADUCKerberosOnly -Directory $Directory
    $local = [System.IO.Path]::GetTempFileName()
    try {
        [System.IO.File]::WriteAllBytes($local, $Bytes)
        # smbclient creates one folder at a time: each level of the path.
        $level = ''
        foreach ($part in @($folder -split '[\\/]' | Where-Object { $_ })) {
            $level = if ($level) { "$level\$part" } else { $part }
            $null = Invoke-OADUCSmbClient -Server $Directory.Server -Share $Share -IgnoreStatus 'NT_STATUS_OBJECT_NAME_COLLISION' -Command ('mkdir "{0}\{1}"' -f $Base, $level)
        }
        try {
            # rename -f replaces the file (smbclient 4.x).
            $null = Invoke-OADUCSmbClient -Server $Directory.Server -Share $Share -Command ('put "{3}" "{0}\{2}"; rename "{0}\{2}" "{0}\{1}" -f' -f $Base, $Path, $aside, $local)
        } catch {
            # An smbclient without rename -f: the file written over, as before.
            Write-Verbose "smbclient did not rename $aside over ${Path}: $($_.Exception.Message)"
            $null = Invoke-OADUCSmbClient -Server $Directory.Server -Share $Share -AllowMissing -Command ('del "{0}\{1}"' -f $Base, $aside)
            $null = Invoke-OADUCSmbClient -Server $Directory.Server -Share $Share -Command ('put "{2}" "{0}\{1}"' -f $Base, $Path, $local)
        }
    } finally {
        Remove-Item -LiteralPath $local -Force -ErrorAction SilentlyContinue -WhatIf:$false
    }
}

# Deletes a file of a SYSVOL share; nothing when it is not there.
function Remove-OADUCSysvolItem {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [OADUCLdapDirectory]$Directory,
        [Parameter(Mandatory)] [string]$Share,
        [Parameter(Mandatory)] [string]$Path
    )

    if ($IsWindows) {
        Use-OADUCSysvolCredential -Directory $Directory -Share $Share
        $file = "\\$($Directory.Server)\$Share\$Path"
        if (Test-Path -LiteralPath $file -PathType Leaf) { Remove-Item -LiteralPath $file -Force -ErrorAction Stop }
        return
    }
    Assert-OADUCKerberosOnly -Directory $Directory
    $null = Invoke-OADUCSmbClient -Server $Directory.Server -Share $Share -AllowMissing -Command ('del "{0}"' -f $Path)
}

# Windows, a directory read with -Credential: SYSVOL is reached with that account too, as LDAP is,
# through an SMB connection to the share with it (as net use \\server\SYSVOL /user:...), opened
# once. Without it, SYSVOL would be written with the identity of the session, and the directory
# with another account. Nothing to do without -Credential, nor on Linux (Kerberos only).
function Use-OADUCSysvolCredential {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [OADUCLdapDirectory]$Directory,
        [Parameter(Mandatory)] [string]$Share
    )

    if (-not $IsWindows -or -not $Directory.Credential) { return }
    $root = "\\$($Directory.Server)\$Share"
    $key = "$root|$($Directory.Credential.UserName)"
    if ($script:OADUCSysvolConnections.Contains($key)) { return }
    try {
        $null = New-PSDrive -Name ('OADUC' + [guid]::NewGuid().ToString('N').Substring(0, 8)) -PSProvider FileSystem -Root $root -Credential $Directory.Credential -Scope Global -ErrorAction Stop
    } catch {
        $message = $_.Exception.GetBaseException().Message
        # ERROR_SESSION_CREDENTIAL_CONFLICT: Windows has one account per server and session.
        if ($message -match '1219|multiple connections|plusieurs connexions') {
            throw "$root is already reached with another account in this Windows session: close those connections (net use \\$($Directory.Server)\* /delete), or read the domain without -Credential. $message"
        }
        throw "$root cannot be reached as $($Directory.Credential.UserName): $message"
    }
    [void]$script:OADUCSysvolConnections.Add($key)
    Write-Verbose "$root reached as $($Directory.Credential.UserName)."
}

function Assert-OADUCKerberosOnly {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [OADUCLdapDirectory]$Directory)

    if ($Directory.Credential) {
        throw "SYSVOL is reached with Kerberos: run kinit $($Directory.Credential.UserName), then read the domain without -Credential."
    }
    Assert-OADUCKerberosTicket
}
