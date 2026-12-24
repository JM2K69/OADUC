<#
    Configuration of OADUC: Resources/Configuration.psd1 of the module (every key, with its
    default), then the configuration of the domain, which only holds the keys it changes:
    Configuration.psd1 in SYSVOL\<domain>\OADUC on the domain controller the console reads the
    domain from (OADUCDirectory.ReadConfigurationFile). One configuration for every console of the
    domain, written by its administrators: SYSVOL lets Authenticated Users read it and only the
    administrators write it, so a technician cannot give itself another one. There is no
    configuration of the user, and no local file says where the configuration is: the domain does.

    Both files are read as data (Import-PowerShellDataFile), never run. A configuration of the
    domain that cannot be read, holds a wrong value or needs a newer console (Console.
    MinimumVersion) is reported and left out: the defaults apply. A setting this console does not
    know (a newer console wrote it) is left out with a warning, the others are used, and it is kept
    when the configuration is saved again. The configuration in use is the one of the last
    directory read (Get-OADUCDirectory, or a command given -Directory); without one, the defaults.
#>

# The configuration of the module: every key, with its default.
function Get-OADUCDefaultConfigurationPath {
    [CmdletBinding()]
    [OutputType([string])]
    param()

    Join-Path $PSScriptRoot 'Resources' 'Configuration.psd1'
}

# The configuration of the domain in use: Directory, Path, Exists, Override (the keys it sets,
# checked), Unknown (the keys this console does not know, by key with dots, left out) and
# Problem (why it is not used).
$script:OADUCConfigurationState = @{ Directory = $null; Path = $null; Exists = $false; Override = @{}; Unknown = @{}; Problem = $null }

# The configuration of the domain in use, and the same set in another runspace of the module (the
# worker of a console, OADUCWindowOperation.ps1): the window and its worker use one configuration.
function Get-OADUCConfigurationState {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param()

    $script:OADUCConfigurationState
}
function Set-OADUCConfigurationState {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [hashtable]$State)

    $script:OADUCConfigurationState = $State
}

# Reads the configuration of the domain of $Directory, used from now on; nothing again for the
# same directory unless -Force. Without a directory: the defaults of the module.
# A command that takes the pipeline calls it in its process block: the begin block runs before the
# command upstream, which may be of another domain.
function Use-OADUCDomainConfiguration {
    [CmdletBinding()]
    param(
        [AllowNull()] [OADUCDirectory]$Directory,
        [switch]$Force
    )

    if (-not $Force -and $Directory -and [object]::ReferenceEquals($script:OADUCConfigurationState.Directory, $Directory)) { return }
    $state = @{ Directory = $Directory; Path = $null; Exists = $false; Override = @{}; Unknown = @{}; Problem = $null }
    if ($Directory) {
        $state.Path = $Directory.GetConfigurationPath()
        try {
            $bytes = $Directory.ReadConfigurationFile()
            if ($bytes) {
                $state.Exists = $true
                $defaults = Import-PowerShellDataFile -LiteralPath (Get-OADUCDefaultConfigurationPath)
                $split = Split-OADUCUnknownSetting -Defaults $defaults -Override (ConvertFrom-OADUCConfigurationByte -Bytes $bytes)
                $state.Unknown = $split.Unknown
                if ($split.Unknown.Count) {
                    Write-Warning "The configuration of the domain $($state.Path) has settings this console does not know, left out (a newer version of OADUC wrote them): $(@($split.Unknown.Keys | Sort-Object) -join ', ')."
                }
                $override = $split.Known
                $merged = Merge-OADUCConfiguration -Base $defaults -Override $override
                $problems = @(Test-OADUCConfiguration -Configuration $merged)
                if ($problems.Count) { throw ($problems -join ' ') }
                $minimum = "$($merged.Console.MinimumVersion)".Trim()
                if ($minimum) {
                    $version = (Get-OADUCModuleVersion).Version
                    if ([version]"$($version.Major).$($version.Minor).$($version.Patch)" -lt [version]$minimum) {
                        throw "this console is OADUC $version, the domain needs $minimum at least (Console.MinimumVersion): update it (Update-PSResource OADUC)."
                    }
                }
                $state.Override = $override
            }
        } catch {
            $state.Problem = $_.Exception.Message
            Write-Warning "The configuration of the domain $($state.Path) is not used: $($state.Problem)"
        }
    }
    $script:OADUCConfigurationState = $state
}

# The keys of a configuration file, read as data from its bytes.
function ConvertFrom-OADUCConfigurationByte {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([Parameter(Mandatory)] [byte[]]$Bytes)

    $local = Join-Path ([System.IO.Path]::GetTempPath()) "OADUC-$([guid]::NewGuid()).psd1"
    try {
        [System.IO.File]::WriteAllBytes($local, $Bytes)
        Import-PowerShellDataFile -LiteralPath $local -ErrorAction Stop
    } catch {
        # Not the temporary file in the message.
        throw "it is not PowerShell data: $($_.Exception.Message.Replace($local, 'Configuration.psd1'))"
    } finally {
        # Even under -WhatIf (any command that reads the domain): a copy to read, not a change.
        Remove-Item -LiteralPath $local -Force -ErrorAction SilentlyContinue -WhatIf:$false
    }
}

# The keys of a configuration of the domain this console knows (Known, nested), and the others
# (Unknown, by key with dots): a newer console wrote them. A key whose value is not of the kind of
# its default (a value where a table is expected) is known: Merge-OADUCConfiguration refuses it.
function Split-OADUCUnknownSetting {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([Parameter(Mandatory)] [hashtable]$Defaults, [Parameter(Mandatory)] [hashtable]$Override, [string]$Path = '')

    $known = @{}
    $unknown = @{}
    foreach ($key in $Override.Keys) {
        # The settings of the add-ons: known as they are, each add-on checks its own.
        if (-not $Path -and $key -eq 'AddOns') { $known[$key] = $Override[$key]; continue }
        if (-not $Defaults.ContainsKey($key)) {
            if ($Override[$key] -is [hashtable]) {
                $flat = ConvertTo-OADUCFlatConfiguration -Data $Override[$key] -Prefix "$key."
                foreach ($name in $flat.Keys) { $unknown[$name] = $flat[$name] }
            } else {
                $unknown[$key] = $Override[$key]
            }
        } elseif ($Defaults[$key] -is [hashtable] -and $Override[$key] -is [hashtable]) {
            $inner = Split-OADUCUnknownSetting -Defaults $Defaults[$key] -Override $Override[$key] -Path "$Path$key."
            $known[$key] = $inner.Known
            foreach ($name in $inner.Unknown.Keys) { $unknown["$key.$name"] = $inner.Unknown[$name] }
        } else {
            $known[$key] = $Override[$key]
        }
    }
    @{ Known = $known; Unknown = $unknown }
}

# The values of $Override over those of $Base, key by key, nested tables included.
function Merge-OADUCConfiguration {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        [Parameter(Mandatory)] [hashtable]$Base,
        [Parameter(Mandatory)] [hashtable]$Override,
        [string]$Path = ''
    )

    $result = @{}
    foreach ($key in $Base.Keys) { $result[$key] = $Base[$key] }
    foreach ($key in $Override.Keys) {
        # The settings of the add-ons, as the domain has them: no default to merge them with.
        if (-not $Path -and $key -eq 'AddOns') {
            if ($Override[$key] -isnot [hashtable]) { throw 'AddOns must be a table (@{ ... }).' }
            $result[$key] = $Override[$key]
            continue
        }
        if (-not $Base.ContainsKey($key)) { throw "Unknown setting $Path$key." }
        if ($Base[$key] -is [hashtable]) {
            if ($Override[$key] -isnot [hashtable]) { throw "$Path$key must be a table (@{ ... })." }
            $result[$key] = Merge-OADUCConfiguration -Base $Base[$key] -Override $Override[$key] -Path "$Path$key."
        } else {
            $result[$key] = $Override[$key]
        }
    }
    $result
}

# Wrong values of a configuration: their messages.
function Test-OADUCConfiguration {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [hashtable]$Configuration)

    if ($Configuration.View.ShowUnmanaged -isnot [bool]) { 'View.ShowUnmanaged must be $true or $false.' }
    if ("$($Configuration.View.HideUnmanagedFor)" -match '[";|=+*?<>]') { 'View.HideUnmanagedFor holds names of groups separated by commas.' }
    $audit = "$($Configuration.Audit.Path)".Trim()
    # A share (\\server\share, //server/share on Linux too) or a folder of the computer.
    if ($audit -and $audit -notmatch '^(\\\\|//)[^\\/]+[\\/][^\\/]+' -and -not [System.IO.Path]::IsPathRooted($audit)) { "Audit.Path must be a full path (a share: \\server\ad-audit), not '$audit'." }
    if ($Configuration.Log.Level -notin 'Error', 'Warning', 'Information', 'Verbose') { "Log.Level must be Error, Warning, Information or Verbose, not '$($Configuration.Log.Level)'." }
    if ($Configuration.Log.SystemLog -isnot [bool]) { 'Log.SystemLog must be $true or $false.' }
    foreach ($name in 'Log.RetentionDays', 'Audit.RetentionMonths') {
        $parts = $name -split '\.'
        $number = 0
        if (-not [int]::TryParse("$($Configuration[$parts[0]][$parts[1]])", [ref]$number) -or $number -lt 0) { "$name must be a number of 0 or more." }
    }
    if ($Configuration.Audit.Enabled -isnot [bool]) { 'Audit.Enabled must be $true or $false.' }
    foreach ($name in 'Tier1', 'Tier2') {
        if ("$($Configuration.Audit.Tiers[$name])" -match '[";|=+*?<>]') { "Audit.Tiers.$name holds names of groups separated by commas." }
        if ("$($Configuration.Audit.TierReaders[$name])" -match '[";|=+*?<>]') { "Audit.TierReaders.$name holds names of groups separated by commas." }
    }
    foreach ($name in 'Readers', 'Purgers') {
        if ("$($Configuration.Audit[$name])" -match '[";|=+*?<>]') { "Audit.$name holds names of groups separated by commas." }
    }
    if ($Configuration.Password.Kind -notin 'Password', 'Passphrase') { "Password.Kind must be Password or Passphrase, not '$($Configuration.Password.Kind)'." }
    foreach ($range in @(@('Length', 8, 256), @('Words', 3, 20))) {
        $number = 0
        if (-not [int]::TryParse("$($Configuration.Password[$range[0]])", [ref]$number) -or $number -lt $range[1] -or $number -gt $range[2]) { "Password.$($range[0]) must be a number from $($range[1]) to $($range[2])." }
    }
    foreach ($name in 'Symbols', 'ExcludeAmbiguous') {
        if ($Configuration.Password[$name] -isnot [bool]) { "Password.$name must be `$true or `$false." }
    }
    foreach ($problem in @(Test-OADUCDelegationRoleData -Role @($Configuration.Delegation.Roles))) { $problem }
    foreach ($problem in @(Test-OADUCDhcpServerData -Server @($Configuration.Dhcp.Servers))) { $problem }
    $minimum = "$($Configuration.Console.MinimumVersion)".Trim()
    if ($minimum -and $minimum -notmatch '^\d+\.\d+(\.\d+)?$') { "Console.MinimumVersion must be a version of OADUC (0.2.0), not '$minimum'." }
    # A table per add-on, by its name; what is in it is the add-on's.
    $addOns = $Configuration.AddOns
    if ($null -ne $addOns -and $addOns -isnot [hashtable]) { 'AddOns must be a table (@{ ... }).' }
    elseif ($addOns) {
        foreach ($name in $addOns.Keys) {
            if ($name -notmatch '^\w+$' -or $addOns[$name] -isnot [hashtable]) { "AddOns.$name must be a table (@{ ... }), named after its add-on without OADUC. (Contoso)." }
        }
    }
}

# The configuration in use: the defaults, with the configuration of the domain over them.
function Get-OADUCConfigurationData {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param()

    Merge-OADUCConfiguration -Base (Import-PowerShellDataFile -LiteralPath (Get-OADUCDefaultConfigurationPath)) -Override $script:OADUCConfigurationState.Override
}

# The console shows what the account does not manage, greyed (View.ShowUnmanaged), or only what it
# manages.
function Test-OADUCUnmanagedShown {
    [CmdletBinding()]
    [OutputType([bool])]
    param()

    [bool](Get-OADUCConfigurationData).View.ShowUnmanaged
}

# Whether the configuration of the domain shows the account of $Directory only what it manages: an
# account that is not an administrator of the domain, with View.ShowUnmanaged $false, or a member
# of a group of View.HideUnmanagedFor (its groups read with the account, Directory.ManagerSids).
function Test-OADUCUnmanagedHidden {
    [CmdletBinding()]
    [OutputType([bool])]
    param([AllowNull()] [OADUCDirectory]$Directory)

    if (-not $Directory -or $null -eq $Directory.ManagerSids) { return $false }
    $configuration = Get-OADUCConfigurationData
    if (-not $configuration.View.ShowUnmanaged) { return $true }
    $groups = @("$($configuration.View.HideUnmanagedFor)" -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    foreach ($group in $groups) {
        $sid = try { Resolve-OADUCPrincipalSid -Directory $Directory -Principal $group } catch { Write-Verbose "The group $group of View.HideUnmanagedFor is not found: $($_.Exception.Message)"; $null }
        if ($sid -and @($Directory.ManagerSids) -contains $sid) { return $true }
    }
    $false
}

# The values a setting can take, for the settings whose values are a list.
$script:OADUCConfigurationChoices = @{
    'Log.Level' = @('Error', 'Warning', 'Information', 'Verbose')
    'Password.Kind' = @('Password', 'Passphrase')
}

# The settings that hold names of groups, separated by commas: the window of the configuration
# chooses them in the domain.
$script:OADUCConfigurationGroupSetting = @('Audit.Purgers', 'Audit.Readers', 'Audit.TierReaders.Tier1', 'Audit.TierReaders.Tier2', 'Audit.Tiers.Tier1', 'Audit.Tiers.Tier2', 'View.HideUnmanagedFor')

# The settings one by one (Audit.Tiers.Tier1...): their default, their value
# in the configuration of the domain if it sets it, their kind (Bool, Choice, Text) and the
# comment that describes them in the configuration of the module.
function Get-OADUCConfigurationSetting {
    [CmdletBinding()]
    param(
        # The values the domain sets, by key; those of the configuration in use when not given.
        [hashtable]$Override
    )

    $paths = @{ Default = Get-OADUCDefaultConfigurationPath }
    # Comments of the defaults: the comment lines just above each key.
    $comments = @{}
    $stack = [System.Collections.Generic.List[string]]::new()
    $pending = [System.Collections.Generic.List[string]]::new()
    foreach ($line in Get-Content -LiteralPath $paths.Default) {
        $text = $line.Trim()
        if ($text -match '^#\s?(.*)$') { $pending.Add($Matches[1]); continue }
        if ($text -match '^(\w+)\s*=\s*@\{\s*$') { $stack.Add($Matches[1]); $pending.Clear(); continue }
        if ($text -match '^(\w+)\s*=') {
            $comments[(@($stack | Select-Object -Skip 0) + $Matches[1]) -join '.'] = ($pending -join ' ').Trim()
            $pending.Clear()
            continue
        }
        if ($text -eq '}' -and $stack.Count) { $stack.RemoveAt($stack.Count - 1) }
        if (-not $text) { $pending.Clear() }
    }

    if (-not $PSBoundParameters.ContainsKey('Override')) { $Override = ConvertTo-OADUCFlatConfiguration -Data $script:OADUCConfigurationState.Override }
    $defaults = ConvertTo-OADUCFlatConfiguration -Data (Import-PowerShellDataFile -LiteralPath $paths.Default)
    foreach ($key in @($defaults.Keys | Sort-Object)) {
        $default = $defaults[$key]
        [pscustomobject]@{
            PSTypeName = 'OADUC.ConfigurationSetting'
            Key = $key
            Default = $default
            Value = if ($Override.ContainsKey($key)) { $Override[$key] } else { $default }
            IsSet = $Override.ContainsKey($key)
            Kind = if ($default -is [bool]) { 'Bool' } elseif ($script:OADUCConfigurationChoices.ContainsKey($key)) { 'Choice' } else { 'Text' }
            Choices = $script:OADUCConfigurationChoices[$key]
            IsGroupList = $script:OADUCConfigurationGroupSetting -contains $key
            Description = $comments[$key]
        }
    }
}

# A nested configuration as keys with dots (Log.Level), and back.
function ConvertTo-OADUCFlatConfiguration {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([Parameter(Mandatory)] [hashtable]$Data, [string]$Prefix = '')

    $flat = @{}
    foreach ($key in $Data.Keys) {
        if ($Data[$key] -is [hashtable]) {
            $inner = ConvertTo-OADUCFlatConfiguration -Data $Data[$key] -Prefix "$Prefix$key."
            foreach ($name in $inner.Keys) { $flat[$name] = $inner[$name] }
        } else {
            $flat["$Prefix$key"] = $Data[$key]
        }
    }
    $flat
}

function ConvertFrom-OADUCFlatConfiguration {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([Parameter(Mandatory)] [AllowEmptyCollection()] [hashtable]$Flat)

    $data = @{}
    foreach ($key in $Flat.Keys) {
        $parts = $key -split '\.'
        $table = $data
        foreach ($part in $parts | Select-Object -SkipLast 1) {
            if (-not $table.ContainsKey($part)) { $table[$part] = @{} }
            $table = $table[$part]
        }
        $table[$parts[-1]] = $Flat[$key]
    }
    $data
}

# PowerShell data text of a configuration: tables, strings, booleans and numbers only.
function ConvertTo-OADUCDataText {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [AllowEmptyCollection()] [hashtable]$Data, [int]$Depth = 0)

    $indent = '    ' * ($Depth + 1)
    $lines = [System.Collections.Generic.List[string]]::new()
    $lines.Add('@{')
    foreach ($key in @($Data.Keys | Sort-Object)) {
        if ($key -notmatch '^\w+$') { throw "The setting '$key' is not a name." }
        $lines.Add("$indent$key = $(ConvertTo-OADUCDataValueText -Value $Data[$key] -Depth ($Depth + 1))")
    }
    $lines.Add(('    ' * $Depth) + '}')
    $lines -join [Environment]::NewLine
}

# A value of a configuration as PowerShell data: a table, a boolean, a number, a list of them
# (@('a', 'b'): the settings of the add-ons can hold some), else a text.
function ConvertTo-OADUCDataValueText {
    [CmdletBinding()]
    [OutputType([string])]
    param([AllowNull()] [object]$Value, [int]$Depth = 0)

    if ($Value -is [hashtable]) { return (ConvertTo-OADUCDataText -Data $Value -Depth $Depth) }
    if ($Value -is [bool]) { return $(if ($Value) { '$true' } else { '$false' }) }
    if ($Value -is [int] -or $Value -is [long]) { return "$Value" }
    if ($Value -is [System.Collections.IList]) {
        return '@(' + (@(foreach ($item in $Value) { ConvertTo-OADUCDataValueText -Value $item -Depth $Depth }) -join ', ') + ')'
    }
    "'" + ("$Value" -replace "'", "''") + "'"
}

# Writes the configuration of the domain of $Directory: the values it sets (by key), checked first
# with the defaults; nothing is written when one is wrong. No value: an empty configuration, every
# setting with its default. Only the administrators of the domain can write it (SYSVOL). The
# configuration is then read again.
function Save-OADUCDomainConfiguration {
    [CmdletBinding(SupportsShouldProcess)]
    param(
        [Parameter(Mandatory)] [OADUCDirectory]$Directory,
        [Parameter(Mandatory)] [AllowEmptyCollection()] [hashtable]$Values,
        # The settings of the add-ons (AddOns, a table per add-on); those of the domain are kept
        # when it is not given (the window of the configuration does not show them).
        [hashtable]$AddOns
    )

    $defaults = Import-PowerShellDataFile -LiteralPath (Get-OADUCDefaultConfigurationPath)
    $flatDefaults = ConvertTo-OADUCFlatConfiguration -Data $defaults
    foreach ($key in $Values.Keys) {
        if (-not $flatDefaults.ContainsKey($key)) { throw "Unknown setting $key." }
        if ($flatDefaults[$key] -is [bool] -and $Values[$key] -isnot [bool]) { throw "$key must be True or False." }
    }
    $state = $script:OADUCConfigurationState
    $same = [object]::ReferenceEquals($state.Directory, $Directory)
    if (-not $PSBoundParameters.ContainsKey('AddOns')) { $AddOns = if ($same -and $state.Override.AddOns -is [hashtable]) { $state.Override.AddOns } else { @{} } }
    $override = ConvertFrom-OADUCFlatConfiguration -Flat $Values
    if ($AddOns.Count) { $override['AddOns'] = $AddOns }
    $problems = @(Test-OADUCConfiguration -Configuration (Merge-OADUCConfiguration -Base $defaults -Override $override))
    if ($problems.Count) { throw ($problems -join ' ') }
    # The settings of a newer console this one does not know: kept as they are, not checked.
    if ($state.Unknown.Count -and $same) {
        $all = @{}
        foreach ($key in $Values.Keys) { $all[$key] = $Values[$key] }
        foreach ($key in $state.Unknown.Keys) { $all[$key] = $state.Unknown[$key] }
        $override = ConvertFrom-OADUCFlatConfiguration -Flat $all
        if ($AddOns.Count) { $override['AddOns'] = $AddOns }
    }
    $path = $Directory.GetConfigurationPath()
    if (-not $PSCmdlet.ShouldProcess($path, 'Save the configuration of the domain')) { return }
    $by = if ($Directory.Account) { $Directory.Account } else { [Environment]::UserName }
    $text = "# Configuration of OADUC for the domain $($Directory.DomainName), for every console of the domain:`r`n" +
        "# the settings changed from the defaults of the module (Get-OADUCConfiguration shows them all).`r`n" +
        "# Written by $by with the console; read as data.`r`n" +
        (ConvertTo-OADUCDataText -Data $override) + "`r`n"
    $bytes = [System.Text.UTF8Encoding]::new($false).GetBytes($text)
    # Read back before it replaces the file.
    $null = ConvertFrom-OADUCConfigurationByte -Bytes $bytes
    try {
        $Directory.WriteConfigurationFile($bytes)
    } catch {
        $message = $_.Exception.GetBaseException().Message
        if ($message -match 'ACCESS_DENIED|denied') { throw "The account $($Directory.Account) cannot write the configuration of the domain $($path): only the administrators of the domain can ($message)." }
        throw "The configuration of the domain $path is not saved: $message"
    }
    Use-OADUCDomainConfiguration -Directory $Directory -Force
}

# The configuration of the domain created at the first start of the console, empty (every setting
# with its default), when the account is an administrator of the domain: from then on it is the
# file every console of the domain reads, and the window of the configuration changes. Returns whether it was
# created; a domain whose configuration cannot be read is left as it is.
function Initialize-OADUCDomainConfiguration {
    [CmdletBinding()]
    [OutputType([bool])]
    param([Parameter(Mandatory)] [OADUCDirectory]$Directory)

    Use-OADUCDomainConfiguration -Directory $Directory
    $state = $script:OADUCConfigurationState
    if ($state.Exists -or $state.Problem -or $Directory.IsReadOnly -or -not $Directory.IsDomainAdministrator) { return $false }
    try {
        Save-OADUCDomainConfiguration -Directory $Directory -Values @{} -Confirm:$false
    } catch {
        Write-Warning "The configuration of the domain $($state.Path) is not created: $($_.Exception.Message)"
        return $false
    }
    Write-Verbose "Configuration of the domain created: $($state.Path)"
    $true
}

# The account of $Connection is an administrator of the domain: Domain Admins or Enterprise Admins
# (by the SID of the group, whatever its name in the language of the domain controller), or
# Administrators, in its groups (tokenGroups). $false when they cannot be read.
function Test-OADUCDomainAdministrator {
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)] $Connection,
        [Parameter(Mandatory)] [string]$DomainDistinguishedName,
        [string]$Account
    )

    if (-not $Account -or $Account -eq 'Anonymous') { return $false }
    try {
        $sids = Get-OADUCAccountGroupSid -Connection $Connection -DomainDistinguishedName $DomainDistinguishedName -Account $Account
    } catch {
        Write-Verbose "The groups of $Account cannot be read: $($_.Exception.Message)"
        return $false
    }
    [bool]@($sids | Where-Object { $_ -match '^S-1-5-21-\d+-\d+-\d+-(512|519)$' -or $_ -eq 'S-1-5-32-544' }).Count
}
