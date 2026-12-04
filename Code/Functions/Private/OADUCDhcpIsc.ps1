<#
    ISC dhcpd: its scopes (subnet, their range statements and pools), its options and lease times,
    and its hosts (the reservations) read in dhcpd.conf; its leases and the hosts made over OMAPI in
    dhcpd.leases (the last record of an address or a host wins); its reservations added and deleted,
    and its leases freed, over OMAPI (TCP 7911) with its key (HMAC-MD5). dhcpd.conf is never
    written: its scopes and options change in the file, and dhcpd starts again.

    OMAPI ([ISC] omapip): each side first sends its version (100) and the size of its header (24);
    a message is a header (the id and length of its signature, its opcode, the handle of the
    object, its id, the id it answers), the values of the message then of the object (name: 16-bit
    length; value: 32-bit length; a name of length 0 ends them), then its signature. The key is
    opened first (an object authenticator: its name, its algorithm), the server answers its handle;
    the messages after are signed: HMAC-MD5 with the secret, over the message without the id of its
    key and without its signature.
#>

$script:OADUCOmapiOperation = @{ Open = 1; Refresh = 2; Update = 3; Notify = 4; Status = 5; Delete = 6 }

# The tokens of a file of ISC dhcpd: words, strings (their quotes removed, Quoted), { } ; and ,;
# the comments dropped, the last comment line before a word kept as its Comment.
function Get-OADUCIscToken {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([Parameter(Mandatory)] [AllowEmptyString()] [string]$Text)

    $tokens = [System.Collections.Generic.List[hashtable]]::new()
    $comment = $null
    $i = 0
    while ($i -lt $Text.Length) {
        $c = $Text[$i]
        if ([char]::IsWhiteSpace($c)) { $i++; continue }
        if ($c -eq '#') {
            $end = $Text.IndexOf("`n", $i)
            if ($end -lt 0) { $end = $Text.Length }
            $comment = $Text.Substring($i + 1, $end - $i - 1).Trim()
            $i = $end
            continue
        }
        if ($c -in '{', '}', ';', ',') { $tokens.Add(@{ Value = "$c"; Quoted = $false; Comment = $null }); $comment = $null; $i++; continue }
        if ($c -eq '"') {
            $value = [System.Text.StringBuilder]::new()
            $i++
            while ($i -lt $Text.Length -and $Text[$i] -ne '"') {
                if ($Text[$i] -eq '\' -and $i + 1 -lt $Text.Length) { $i++ }
                [void]$value.Append($Text[$i])
                $i++
            }
            $i++
            $tokens.Add(@{ Value = $value.ToString(); Quoted = $true; Comment = $null })
            $comment = $null
            continue
        }
        $start = $i
        while ($i -lt $Text.Length -and -not [char]::IsWhiteSpace($Text[$i]) -and $Text[$i] -notin '{', '}', ';', ',', '"', '#') { $i++ }
        $tokens.Add(@{ Value = $Text.Substring($start, $i - $start); Quoted = $false; Comment = $comment })
        $comment = $null
    }
    , $tokens
}

# The statements of a file of ISC dhcpd as a tree: each one its words (Words), its comment, and the
# statements of its block (Block) when it has one.
function ConvertFrom-OADUCIscText {
    [CmdletBinding()]
    [OutputType([object[]])]
    param([Parameter(Mandatory)] [AllowEmptyString()] [string]$Text)

    $tokens = Get-OADUCIscToken -Text $Text
    $state = @{ Position = 0 }
    $parse = {
        $statements = [System.Collections.Generic.List[hashtable]]::new()
        $words = [System.Collections.Generic.List[string]]::new()
        $quoted = [System.Collections.Generic.List[bool]]::new()
        $comment = $null
        while ($state.Position -lt $tokens.Count) {
            $token = $tokens[$state.Position]
            $state.Position++
            if (-not $token.Quoted -and $token.Value -eq ';') {
                if ($words.Count) { $statements.Add(@{ Words = [string[]]$words.ToArray(); Quoted = [bool[]]$quoted.ToArray(); Comment = $comment; Block = $null }) }
                $words = [System.Collections.Generic.List[string]]::new()
                $quoted = [System.Collections.Generic.List[bool]]::new()
                $comment = $null
                continue
            }
            if (-not $token.Quoted -and $token.Value -eq '{') {
                $inner = & $parse
                $statements.Add(@{ Words = [string[]]$words.ToArray(); Quoted = [bool[]]$quoted.ToArray(); Comment = $comment; Block = $inner })
                $words = [System.Collections.Generic.List[string]]::new()
                $quoted = [System.Collections.Generic.List[bool]]::new()
                $comment = $null
                continue
            }
            if (-not $token.Quoted -and $token.Value -eq '}') { return , $statements.ToArray() }
            if (-not $words.Count -and $token.Comment) { $comment = $token.Comment }
            $words.Add($token.Value)
            $quoted.Add([bool]$token.Quoted)
        }
        , $statements.ToArray()
    }
    , (& $parse)
}

# A file of ISC dhcpd read (a path of this computer or of a share).
function Read-OADUCIscFile {
    [CmdletBinding()]
    [OutputType([object[]])]
    param([Parameter(Mandatory)] [string]$Path, [Parameter(Mandatory)] [string]$What)

    try { $text = [System.IO.File]::ReadAllText($Path) }
    catch { throw "The $What of ISC dhcpd cannot be read ($Path): $($_.Exception.GetBaseException().Message)" }
    ConvertFrom-OADUCIscText -Text $text
}

# The configuration of ISC dhcpd: its options and lease time, its subnets (with those of its
# shared networks), its hosts; a subnet its ranges, options, lease time and the hosts declared in
# it.
function Get-OADUCIscConfiguration {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([Parameter(Mandatory)] [OADUCIscDhcpServer]$DhcpServer)

    if (-not $DhcpServer.ConfigurationPath) { throw "The scopes of ISC dhcpd $($DhcpServer.Name) are read in its dhcpd.conf: its path is required (-ConfigurationPath)." }
    $statements = Read-OADUCIscFile -Path $DhcpServer.ConfigurationPath -What 'configuration (dhcpd.conf)'
    $configuration = @{
        Options = [System.Collections.Generic.List[object]]::new()
        LeaseTime = 43200
        Subnets = [System.Collections.Generic.List[hashtable]]::new()
        Hosts = [System.Collections.Generic.List[hashtable]]::new()
        # option <name> code <code> = <type>; and the classes of the clients
        Definitions = [System.Collections.Generic.List[object]]::new()
        Classes = [System.Collections.Generic.List[object]]::new()
    }
    $walk = {
        param($List, $Holder, $Subnet)
        foreach ($statement in @($List)) {
            $words = @($statement.Words)
            if (-not $words.Count) { continue }
            switch ($words[0]) {
                'option' {
                    if ($words.Count -ge 3 -and -not $statement.Block) {
                        if ($words[2] -eq 'code') { $configuration.Definitions.Add($statement) }
                        elseif ($words[1] -ne 'space') { $Holder.Options.Add($statement) }
                    }
                }
                'class' { if ($statement.Block -and $words.Count -ge 2) { $configuration.Classes.Add($statement) } }
                'default-lease-time' { if ($words.Count -ge 2) { $Holder.LeaseTime = [int]$words[1] } }
                'range' {
                    if ($Subnet) {
                        $addresses = @($words[1..($words.Count - 1)] | Where-Object { $_ -match '^\d+\.\d+\.\d+\.\d+$' })
                        if ($addresses.Count -eq 1) { $addresses += $addresses[0] }
                        if ($addresses.Count -ge 2) { $Subnet.Ranges.Add([OADUCDhcpRange]::new($addresses[0], $addresses[1])) }
                    }
                }
                'subnet' {
                    if ($statement.Block -and $words.Count -ge 4 -and $words[2] -eq 'netmask') {
                        $entry = @{ ScopeId = $words[1]; SubnetMask = $words[3]; Name = "$($statement.Comment)"; Options = [System.Collections.Generic.List[object]]::new(); LeaseTime = $Holder.LeaseTime; Ranges = [System.Collections.Generic.List[OADUCDhcpRange]]::new() }
                        & $walk $statement.Block $entry $entry
                        $configuration.Subnets.Add($entry)
                    }
                }
                'shared-network' { if ($statement.Block) { & $walk $statement.Block @{ Options = [System.Collections.Generic.List[object]]::new(); LeaseTime = $Holder.LeaseTime } $null } }
                { $_ -in 'pool', 'group' } { if ($statement.Block) { & $walk $statement.Block $Holder $Subnet } }
                'host' {
                    if ($statement.Block -and $words.Count -ge 2) {
                        $configuration.Hosts.Add((ConvertFrom-OADUCIscHost -Name $words[1] -Block $statement.Block))
                    }
                }
            }
        }
    }
    & $walk $statements $configuration $null
    $configuration
}

# A host of dhcpd.conf or of dhcpd.leases: its name, MAC address, fixed address, whether it is
# deleted (dhcpd.leases).
function ConvertFrom-OADUCIscHost {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([Parameter(Mandatory)] [string]$Name, [AllowNull()] [object[]]$Block)

    $entry = @{ Name = $Name; ClientId = ''; IPAddress = ''; Deleted = $false; Dynamic = $false; HostName = '' }
    foreach ($statement in @($Block)) {
        $words = @($statement.Words)
        if (-not $words.Count) { continue }
        switch ($words[0]) {
            'hardware' { if ($words.Count -ge 3) { $entry.ClientId = ConvertTo-OADUCDhcpClientId -ClientId $words[2] } }
            'fixed-address' { if ($words.Count -ge 2) { $entry.IPAddress = $words[1] } }
            'deleted' { $entry.Deleted = $true }
            'dynamic' { $entry.Dynamic = $true }
            'option' { if ($words.Count -ge 3 -and $words[1] -eq 'host-name') { $entry.HostName = $words[2] } }
        }
    }
    $entry
}

# The hosts of ISC dhcpd: those of dhcpd.conf, then those dhcpd.leases makes or deletes (OMAPI).
function Get-OADUCIscHost {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([Parameter(Mandatory)] [OADUCIscDhcpServer]$DhcpServer, [Parameter(Mandatory)] [hashtable]$Configuration)

    $hosts = [ordered]@{}
    foreach ($each in $Configuration.Hosts) { $hosts[$each.Name] = $each }
    if ($DhcpServer.LeasesPath -and (Test-Path -LiteralPath $DhcpServer.LeasesPath)) {
        # Read-OADUCIscFile gives its array as one object: @() around it would hold one item.
        $statements = Read-OADUCIscFile -Path $DhcpServer.LeasesPath -What 'leases (dhcpd.leases)'
        foreach ($statement in $statements) {
            if ($statement.Words[0] -ne 'host' -or $statement.Words.Count -lt 2) { continue }
            $entry = ConvertFrom-OADUCIscHost -Name $statement.Words[1] -Block $statement.Block
            if ($entry.Deleted) { $hosts.Remove($entry.Name) } else { $hosts[$entry.Name] = $entry }
        }
    }
    foreach ($each in $hosts.Values) { $each }
}

# A scope of ISC dhcpd from a subnet of dhcpd.conf.
function Get-OADUCIscDhcpScope {
    [CmdletBinding()]
    [OutputType([OADUCDhcpScope])]
    param([Parameter(Mandatory)] [OADUCIscDhcpServer]$DhcpServer)

    if (-not $DhcpServer.Version) { $DhcpServer.Version = 'ISC dhcpd' }
    $configuration = Get-OADUCIscConfiguration -DhcpServer $DhcpServer
    foreach ($subnet in $configuration.Subnets) {
        $scope = [OADUCDhcpScope]::new()
        $scope.ScopeId = $subnet.ScopeId
        $scope.SubnetMask = $subnet.SubnetMask
        $scope.PrefixLength = Get-OADUCDhcpPrefixLength -SubnetMask $subnet.SubnetMask
        $scope.Name = $subnet.Name
        $range = ConvertFrom-OADUCDhcpPool -Pool ([OADUCDhcpRange[]]$subnet.Ranges.ToArray())
        $scope.StartRange = $range.StartRange
        $scope.EndRange = $range.EndRange
        $scope.Exclusions = $range.Exclusions
        $scope.LeaseDuration = [timespan]::FromSeconds($subnet.LeaseTime)
        $scope
    }
}

# The subnet of dhcpd.conf of a scope.
function Find-OADUCIscSubnet {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([Parameter(Mandatory)] [hashtable]$Configuration, [Parameter(Mandatory)] [OADUCDhcpScope]$Scope)

    foreach ($each in $Configuration.Subnets) { if ($each.ScopeId -eq $Scope.ScopeId) { return $each } }
    throw "ISC dhcpd has no subnet $($Scope.ScopeId) in its dhcpd.conf (any more)."
}

# The address is in the network of the scope.
function Test-OADUCDhcpAddressInScope {
    [CmdletBinding()]
    [OutputType([bool])]
    param([AllowEmptyString()] [string]$Address, [Parameter(Mandatory)] [OADUCDhcpScope]$Scope)

    $number = ConvertTo-OADUCDhcpAddressNumber -Address $Address
    $mask = ConvertTo-OADUCDhcpAddressNumber -Address $Scope.SubnetMask
    $null -ne $number -and ($number -band $mask) -eq (ConvertTo-OADUCDhcpAddressNumber -Address $Scope.ScopeId)
}

# The reservations of a scope: the hosts whose fixed address is in its network.
function Get-OADUCIscDhcpReservation {
    [CmdletBinding()]
    [OutputType([OADUCDhcpReservation])]
    param([Parameter(Mandatory)] [OADUCIscDhcpServer]$DhcpServer, [Parameter(Mandatory)] [OADUCDhcpScope]$Scope)

    $configuration = Get-OADUCIscConfiguration -DhcpServer $DhcpServer
    foreach ($each in @(Get-OADUCIscHost -DhcpServer $DhcpServer -Configuration $configuration)) {
        if (-not (Test-OADUCDhcpAddressInScope -Address $each.IPAddress -Scope $Scope)) { continue }
        $reservation = [OADUCDhcpReservation]::new()
        $reservation.IPAddress = $each.IPAddress
        $reservation.ClientId = $each.ClientId
        $reservation.Name = $each.Name
        $reservation.Description = if ($each.Dynamic) { 'OMAPI' } else { 'dhcpd.conf' }
        $reservation
    }
}

# A time of dhcpd.leases ("3 2026/12/10 14:00:00" in UTC, "epoch 1765375200", never) as a local
# time; $null for never.
function ConvertFrom-OADUCIscTime {
    [CmdletBinding()]
    [OutputType([Nullable[datetime]])]
    param([string[]]$Words)

    if (-not $Words -or $Words[0] -eq 'never') { return $null }
    if ($Words[0] -eq 'epoch' -and $Words.Count -ge 2) { return [DateTimeOffset]::FromUnixTimeSeconds([long]$Words[1]).LocalDateTime }
    if ($Words.Count -ge 3) {
        $parsed = [datetime]::MinValue
        if ([datetime]::TryParseExact("$($Words[1]) $($Words[2])", 'yyyy/MM/dd HH:mm:ss', [cultureinfo]::InvariantCulture, [System.Globalization.DateTimeStyles]::AssumeUniversal, [ref]$parsed)) { return $parsed.ToLocalTime() }
    }
    $null
}

# The leases of a scope in dhcpd.leases (the last record of an address wins), and its
# reservations no client holds (Reserved).
function Get-OADUCIscDhcpLease {
    [CmdletBinding()]
    [OutputType([OADUCDhcpLease])]
    param([Parameter(Mandatory)] [OADUCIscDhcpServer]$DhcpServer, [Parameter(Mandatory)] [OADUCDhcpScope]$Scope)

    $leases = [ordered]@{}
    if ($DhcpServer.LeasesPath) {
        $now = [datetime]::Now
        $statements = Read-OADUCIscFile -Path $DhcpServer.LeasesPath -What 'leases (dhcpd.leases)'
        foreach ($statement in $statements) {
            if ($statement.Words[0] -ne 'lease' -or $statement.Words.Count -lt 2 -or -not (Test-OADUCDhcpAddressInScope -Address $statement.Words[1] -Scope $Scope)) { continue }
            $lease = [OADUCDhcpLease]::new()
            $lease.IPAddress = $statement.Words[1]
            $binding = ''
            foreach ($item in @($statement.Block)) {
                $words = @($item.Words)
                switch ($words[0]) {
                    'ends' { $lease.Expires = ConvertFrom-OADUCIscTime -Words @($words | Select-Object -Skip 1) }
                    'hardware' { if ($words.Count -ge 3) { $lease.ClientId = ConvertTo-OADUCDhcpClientId -ClientId $words[2] } }
                    'client-hostname' { if ($words.Count -ge 2) { $lease.HostName = $words[1] } }
                    'binding' { if ($words.Count -ge 3) { $binding = $words[2] } }
                }
            }
            # Only the addresses given: free and backup ones are not leases.
            if ($binding -in 'free', 'backup') { $leases.Remove($lease.IPAddress); continue }
            $lease.State = switch ($binding) {
                'abandoned' { 'Declined' }
                { $_ -in 'expired', 'released', 'reset' } { 'Expired' }
                default { if ($null -ne $lease.Expires -and $lease.Expires -lt $now) { 'Expired' } else { 'Active' } }
            }
            $leases[$lease.IPAddress] = $lease
        }
    }
    foreach ($each in $leases.Values) { $each }
    foreach ($reservation in @(Get-OADUCIscDhcpReservation -DhcpServer $DhcpServer -Scope $Scope)) {
        if ($leases.Contains($reservation.IPAddress)) { continue }
        $lease = [OADUCDhcpLease]::new()
        $lease.IPAddress = $reservation.IPAddress
        $lease.ClientId = $reservation.ClientId
        $lease.HostName = $reservation.Name
        $lease.State = 'Reserved'
        $lease
    }
}

# The options of dhcpd.conf: of the server, of a subnet; those of a host (a reservation).
function Get-OADUCIscDhcpOption {
    [CmdletBinding()]
    [OutputType([OADUCDhcpOption])]
    param([Parameter(Mandatory)] [OADUCIscDhcpServer]$DhcpServer, [AllowNull()] [OADUCDhcpScope]$Scope, [string]$ReservationAddress)

    $configuration = Get-OADUCIscConfiguration -DhcpServer $DhcpServer
    $statements = if ($ReservationAddress) {
        # The options of a host are in its block: read again for this one.
        $found = @()
        $all = Read-OADUCIscFile -Path $DhcpServer.ConfigurationPath -What 'configuration (dhcpd.conf)'
        foreach ($statement in $all) { $found += @(Find-OADUCIscHostOption -Statement $statement -Address $ReservationAddress) }
        $found
    } elseif ($Scope) { (Find-OADUCIscSubnet -Configuration $configuration -Scope $Scope).Options } else { $configuration.Options }
    $definitions = @(Get-OADUCIscDhcpOptionDefinition -DhcpServer $DhcpServer -Configuration $configuration)
    $read = {
        param($Statement, $PolicyName)
        $words = @($Statement.Words)
        $definition = @($definitions | Where-Object { $_.IscName -eq $words[1] })[0]
        $option = [OADUCDhcpOption]::new()
        $option.OptionId = if ($definition) { $definition.OptionId } else { 0 }
        $option.Name = if ($definition) { $definition.Name } else { $words[1] }
        $option.Type = if ($definition) { $definition.Type } else { 'String' }
        $option.Value = [string[]]@($words | Select-Object -Skip 2 | Where-Object { $_ -ne ',' })
        $option.PolicyName = $PolicyName
        $option
    }
    foreach ($statement in @($statements)) { & $read $statement '' }
    # The options of the classes: those of the policies of the server.
    if (-not $Scope -and -not $ReservationAddress) {
        foreach ($class in @($configuration.Classes)) {
            foreach ($statement in @($class.Block)) {
                if ($statement.Words[0] -eq 'option' -and $statement.Words.Count -ge 3 -and $statement.Words[2] -ne 'code') { & $read $statement $class.Words[1] }
            }
        }
    }
}

# The type of an option of ISC dhcpd as OADUC names it ("array of" a list, { ... } a record of its
# fields).
function ConvertFrom-OADUCIscOptionType {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([Parameter(Mandatory)] [AllowEmptyCollection()] [string[]]$Words)

    $text = (($Words -join ' ') -replace '\s+,', ',').Trim()
    $multiple = $text -match '^array of\s+'
    $text = $text -replace '^array of\s+', ''
    if ($text -match '^\{(.*)\}$') {
        $fields = @($Matches[1].Split(',') | ForEach-Object { (ConvertFrom-OADUCIscOptionType -Words @($_.Trim())).Type })
        return @{ Type = 'Record'; Multiple = $multiple; RecordTypes = [string[]]@(foreach ($each in $fields) { $script:OADUCDhcpOptionType[$each].Kea }) }
    }
    $type = switch -Regex ($text) {
        '^(unsigned\s+)?integer\s+8$' { 'UInt8' }
        '^(unsigned\s+)?integer\s+16$' { 'UInt16' }
        '^(unsigned\s+)?integer\s+32$' { 'UInt32' }
        '^signed\s+integer\s+8$' { 'Int8' }
        '^signed\s+integer\s+16$' { 'Int16' }
        '^signed\s+integer\s+32$' { 'Int32' }
        '^ip-address$' { 'IPv4Address' }
        '^ip6-address$' { 'IPv6Address' }
        '^boolean$' { 'Boolean' }
        '^(domain-name|domain-list)' { 'Fqdn' }
        '^(string|encapsulate\b)' { 'Binary' }
        default { 'String' }
    }
    @{ Type = $type; Multiple = $multiple -or $text -match '^domain-list'; RecordTypes = [string[]]@() }
}

# The definitions of the options of ISC dhcpd: its standard ones, then those of dhcpd.conf (option
# <name> code <code> = <type>;).
function Get-OADUCIscDhcpOptionDefinition {
    [CmdletBinding()]
    [OutputType([OADUCDhcpOptionDefinition])]
    param([Parameter(Mandatory)] [OADUCIscDhcpServer]$DhcpServer, [hashtable]$Configuration)

    if (-not $Configuration) { $Configuration = Get-OADUCIscConfiguration -DhcpServer $DhcpServer }
    $own = @(foreach ($statement in @($Configuration.Definitions)) {
            $words = @($statement.Words)
            # option <name> code <code> = <type...>; a name of a space (agent.x, SUNW.x) is not a DHCPv4 option.
            if ($words.Count -lt 6 -or $words[1] -match '\.' -or $words[3] -notmatch '^\d+$' -or $words[4] -ne '=') { continue }
            $type = ConvertFrom-OADUCIscOptionType -Words @($words | Select-Object -Skip 5)
            [OADUCDhcpOptionDefinition]@{ OptionId = [int]$words[3]; Name = $words[1]; Type = $type.Type; Multiple = $type.Multiple; RecordTypes = $type.RecordTypes; IscName = $words[1]; Description = "$($statement.Comment)" }
        })
    foreach ($each in @(Get-OADUCDhcpStandardOptionDefinition -Kind Isc)) {
        if (@($own | Where-Object OptionId -EQ $each.OptionId).Count) { continue }
        $each
    }
    $own
}

# The classes of dhcpd.conf as policies of the server: their match as their expression, the options
# of their block; read only (dhcpd.conf is changed in the file).
function Get-OADUCIscDhcpPolicy {
    [CmdletBinding()]
    [OutputType([OADUCDhcpPolicy])]
    param([Parameter(Mandatory)] [OADUCIscDhcpServer]$DhcpServer, [AllowNull()] [OADUCDhcpScope]$Scope)

    if ($Scope) { return }
    $configuration = Get-OADUCIscConfiguration -DhcpServer $DhcpServer
    $order = 0
    foreach ($class in @($configuration.Classes)) {
        $order++
        $match = @(foreach ($statement in @($class.Block)) {
                if ($statement.Words[0] -notin 'match', 'spawn') { continue }
                $text = @(for ($i = 0; $i -lt $statement.Words.Count; $i++) { if ($statement.Quoted -and $statement.Quoted[$i]) { '"{0}"' -f $statement.Words[$i] } else { $statement.Words[$i] } }) -join ' '
                "$($text -replace ' ,', ',');"
            })
        [OADUCDhcpPolicy]@{ Name = $class.Words[1]; Description = "$($class.Comment)"; ProcessingOrder = $order; Expression = ($match -join ' ') }
    }
}

# The option statements of the host with this fixed address, wherever it is declared.
function Find-OADUCIscHostOption {
    [CmdletBinding()]
    [OutputType([object[]])]
    param([Parameter(Mandatory)] [hashtable]$Statement, [Parameter(Mandatory)] [string]$Address)

    if (-not $Statement.Block) { return }
    if ($Statement.Words[0] -eq 'host') {
        $entry = ConvertFrom-OADUCIscHost -Name $Statement.Words[1] -Block $Statement.Block
        if ($entry.IPAddress -eq $Address) { foreach ($each in $Statement.Block) { if ($each.Words[0] -eq 'option' -and $each.Words.Count -ge 3) { $each } } }
        return
    }
    foreach ($each in $Statement.Block) { Find-OADUCIscHostOption -Statement $each -Address $Address }
}

# An OMAPI connection to ISC dhcpd: its versions exchanged, its key opened. A hashtable: Client,
# Stream, KeyHandle, Secret, NextId.
function Open-OADUCOmapiConnection {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([Parameter(Mandatory)] [OADUCIscDhcpServer]$DhcpServer)

    if (-not $DhcpServer.OmapiKey) { throw "OMAPI of ISC dhcpd $($DhcpServer.Name) needs its key: its name and secret (-Credential: the name as the user, the secret in Base64 as the password)." }
    $client = [System.Net.Sockets.TcpClient]::new()
    try {
        $task = $client.ConnectAsync($DhcpServer.OmapiHost, $DhcpServer.OmapiPort)
        if (-not $task.Wait(10000)) { throw 'no answer within 10 seconds' }
    } catch {
        $client.Dispose()
        throw "OMAPI of ISC dhcpd $($DhcpServer.OmapiHost):$($DhcpServer.OmapiPort) does not answer: $($_.Exception.GetBaseException().Message)"
    }
    $stream = $client.GetStream()
    $stream.ReadTimeout = 15000
    $connection = @{ Client = $client; Stream = $stream; KeyHandle = 0; Secret = $null; NextId = (Get-Random -Minimum 1 -Maximum 1000000) }
    try {
        $hello = [byte[]]((ConvertTo-OADUCOmapiNumber -Value 100) + (ConvertTo-OADUCOmapiNumber -Value 24))
        $stream.Write($hello, 0, 8)
        $answer = Read-OADUCOmapiBuffer -Connection $connection -Count 8
        if ((ConvertFrom-OADUCOmapiNumber -Bytes $answer) -ne 100) { throw 'it does not speak OMAPI version 100' }
        $secret = $DhcpServer.OmapiKey.GetNetworkCredential().Password
        try { $connection.Secret = [System.Convert]::FromBase64String($secret) } catch { throw 'its secret is not Base64 (the secret of the key in dhcpd.conf)' }
        $reply = Send-OADUCOmapiMessage -Connection $connection -Operation Open -Message ([ordered]@{ type = 'authenticator' }) -Object ([ordered]@{ name = $DhcpServer.OmapiKey.UserName; algorithm = 'hmac-md5.SIG-ALG.REG.INT.' }) -Unsigned
        if ($reply.Operation -ne $script:OADUCOmapiOperation.Update) { throw "its key $($DhcpServer.OmapiKey.UserName) is refused$(if ($reply.Message['message']) { ": $($reply.Message['message'])" })" }
        $connection.KeyHandle = $reply.Handle
    } catch {
        $client.Dispose()
        throw "OMAPI of ISC dhcpd $($DhcpServer.OmapiHost):$($DhcpServer.OmapiPort): $($_.Exception.GetBaseException().Message)"
    }
    $connection
}

# A number in the order of the network (big-endian), on 4 bytes or 2.
function ConvertTo-OADUCOmapiNumber {
    [CmdletBinding()]
    [OutputType([byte[]])]
    param([Parameter(Mandatory)] [long]$Value, [ValidateSet(2, 4)] [int]$Size = 4)

    # A negative number as the protocol writes it (two's complement): 0xC0A8FA00 is an Int32 < 0.
    if ($Value -lt 0) { $Value += [long]1 -shl ($Size * 8) }
    $bytes = [byte[]]::new($Size)
    for ($i = $Size - 1; $i -ge 0; $i--) {
        $bytes[$i] = [byte]($Value % 256)
        $Value = [long][Math]::Floor($Value / 256)
    }
    , $bytes
}

function ConvertFrom-OADUCOmapiNumber {
    [CmdletBinding()]
    [OutputType([long])]
    param([Parameter(Mandatory)] [AllowEmptyCollection()] [byte[]]$Bytes, [int]$Offset = 0, [ValidateSet(2, 4)] [int]$Size = 4)

    if ($Bytes.Length -lt $Offset + $Size) { return [long]0 }
    [long]$value = 0
    for ($i = 0; $i -lt $Size; $i++) { $value = $value * 256 + $Bytes[$Offset + $i] }
    $value
}

function Read-OADUCOmapiBuffer {
    [CmdletBinding()]
    [OutputType([byte[]])]
    param([Parameter(Mandatory)] [hashtable]$Connection, [Parameter(Mandatory)] [int]$Count)

    $buffer = [byte[]]::new($Count)
    $read = 0
    while ($read -lt $Count) {
        $n = $Connection.Stream.Read($buffer, $read, $Count - $read)
        if ($n -le 0) { throw 'the server closed the connection' }
        $read += $n
    }
    , $buffer
}

# The values of a message or of an object: (name, value) pairs then a name of length 0. A value is
# its bytes: a string as UTF-8, an integer on 4 bytes, an address on its 4 bytes, bytes as they are.
function ConvertTo-OADUCOmapiValueList {
    [CmdletBinding()]
    [OutputType([byte[]])]
    param([System.Collections.IDictionary]$Values)

    $out = [System.IO.MemoryStream]::new()
    foreach ($key in @($Values.Keys)) {
        $name = [System.Text.Encoding]::ASCII.GetBytes("$key")
        $value = $Values[$key]
        # Assigned in each branch: an array returned by an if would be unrolled.
        if ($value -is [byte[]]) { $bytes = $value }
        elseif ($value -is [int] -or $value -is [uint32] -or $value -is [long]) { $bytes = ConvertTo-OADUCOmapiNumber -Value ([long]$value) }
        else { $bytes = [System.Text.Encoding]::UTF8.GetBytes("$value") }
        $out.Write((ConvertTo-OADUCOmapiNumber -Value $name.Length -Size 2), 0, 2)
        $out.Write($name, 0, $name.Length)
        $out.Write((ConvertTo-OADUCOmapiNumber -Value $bytes.Length), 0, 4)
        if ($bytes.Length) { $out.Write($bytes, 0, $bytes.Length) }
    }
    $out.Write([byte[]]@(0, 0), 0, 2)
    , $out.ToArray()
}

function Read-OADUCOmapiValueList {
    [CmdletBinding()]
    [OutputType([System.Collections.Specialized.OrderedDictionary])]
    param([Parameter(Mandatory)] [hashtable]$Connection)

    $values = [ordered]@{}
    while ($true) {
        $length = ConvertFrom-OADUCOmapiNumber -Bytes (Read-OADUCOmapiBuffer -Connection $Connection -Count 2) -Size 2
        if (-not $length) { return $values }
        $name = [System.Text.Encoding]::ASCII.GetString((Read-OADUCOmapiBuffer -Connection $Connection -Count ([int]$length)))
        $size = ConvertFrom-OADUCOmapiNumber -Bytes (Read-OADUCOmapiBuffer -Connection $Connection -Count 4)
        if ($size) { $values[$name] = Read-OADUCOmapiBuffer -Connection $Connection -Count ([int]$size) } else { $values[$name] = [byte[]]::new(0) }
    }
}

# A message sent, signed with the key unless -Unsigned, and the answer of the server to it:
# Operation, Handle, Message, Object (values as bytes).
function Send-OADUCOmapiMessage {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        [Parameter(Mandatory)] [hashtable]$Connection,
        [Parameter(Mandatory)] [ValidateSet('Open', 'Refresh', 'Update', 'Delete')] [string]$Operation,
        [System.Collections.IDictionary]$Message = @{},
        [System.Collections.IDictionary]$Object = @{},
        [uint32]$Handle = 0,
        [switch]$Unsigned
    )

    $id = [uint32]$Connection.NextId
    $Connection.NextId++
    $signatureLength = if ($Unsigned) { 0 } else { 16 }
    $body = [System.IO.MemoryStream]::new()
    # The header after the id of the key: the length of the signature, the operation, the handle of
    # the object, the id of the message and the id it answers (none).
    foreach ($number in @($signatureLength, $script:OADUCOmapiOperation[$Operation], $Handle, $id, 0)) { $body.Write((ConvertTo-OADUCOmapiNumber -Value ([long]$number)), 0, 4) }
    $values = ConvertTo-OADUCOmapiValueList -Values $Message
    $body.Write($values, 0, $values.Length)
    $values = ConvertTo-OADUCOmapiValueList -Values $Object
    $body.Write($values, 0, $values.Length)
    $signed = $body.ToArray()
    $keyId = ConvertTo-OADUCOmapiNumber -Value $(if ($Unsigned) { 0 } else { [long]$Connection.KeyHandle })
    $packet = [System.IO.MemoryStream]::new()
    $packet.Write($keyId, 0, 4)
    $packet.Write($signed, 0, $signed.Length)
    if (-not $Unsigned) {
        $hmac = [System.Security.Cryptography.HMACMD5]::new([byte[]]$Connection.Secret)
        try { $signature = $hmac.ComputeHash($signed) } finally { $hmac.Dispose() }
        $packet.Write($signature, 0, $signature.Length)
    }
    $bytes = $packet.ToArray()
    $Connection.Stream.Write($bytes, 0, $bytes.Length)
    # The answer to this message (its rid): a notice of another object may come first.
    while ($true) {
        $header = Read-OADUCOmapiBuffer -Connection $Connection -Count 24
        $answerLength = ConvertFrom-OADUCOmapiNumber -Bytes $header -Offset 4
        $reply = @{ Operation = [int](ConvertFrom-OADUCOmapiNumber -Bytes $header -Offset 8); Handle = [uint32](ConvertFrom-OADUCOmapiNumber -Bytes $header -Offset 12); Rid = [uint32](ConvertFrom-OADUCOmapiNumber -Bytes $header -Offset 20) }
        $reply.Message = Read-OADUCOmapiValueList -Connection $Connection
        $reply.Object = Read-OADUCOmapiValueList -Connection $Connection
        if ($answerLength) { $null = Read-OADUCOmapiBuffer -Connection $Connection -Count ([int]$answerLength) }
        foreach ($key in @($reply.Message.Keys)) { if ($key -eq 'message') { $reply.Message[$key] = [System.Text.Encoding]::UTF8.GetString($reply.Message[$key]) } }
        if ($reply.Rid -eq $id) { return $reply }
    }
}

function Close-OADUCOmapiConnection {
    [CmdletBinding()]
    param([AllowNull()] [hashtable]$Connection)

    if ($Connection -and $Connection.Client) { $Connection.Client.Dispose() }
}

# The answer of the server is an error (a status other than 0): its message thrown.
function Assert-OADUCOmapiAnswer {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [hashtable]$Reply, [Parameter(Mandatory)] [string]$What, [int[]]$Expected = @(3))

    if ($Reply.Operation -in $Expected) { return }
    $text = if ($Reply.Message['message']) { "$($Reply.Message['message'])" } elseif ($Reply.Message['result']) { "result $(ConvertFrom-OADUCOmapiNumber -Bytes $Reply.Message['result'])" } else { "operation $($Reply.Operation)" }
    throw "${What}: ISC dhcpd answers $text."
}

# A reservation added (a host object created over OMAPI), changed (deleted, then created) or
# deleted.
function Set-OADUCIscDhcpReservation {
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)] [OADUCIscDhcpServer]$DhcpServer, [Parameter(Mandatory)] [OADUCDhcpScope]$Scope, [AllowNull()] [OADUCDhcpReservation]$Old, [AllowNull()] [OADUCDhcpReservation]$New)

    if ($New) {
        $problem = Test-OADUCDhcpReservation -Scope $Scope -Reservation $New
        if ($problem) { throw $problem }
        if ($New.Name -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]*$') { throw "The name of a host of ISC dhcpd is a word (letters, digits, . _ -): '$($New.Name)'." }
        if ($New.Type -ne 'Dhcp') { throw 'OADUC adds reservations of DHCP clients to ISC dhcpd.' }
    }
    $shown = if ($New) { $New } else { $Old }
    if (-not $PSCmdlet.ShouldProcess("$($DhcpServer.Name) $($shown.IPAddress)", 'Change the reservation')) { return }
    $connection = Open-OADUCOmapiConnection -DhcpServer $DhcpServer
    try {
        if ($Old) {
            $found = Send-OADUCOmapiMessage -Connection $connection -Operation Open -Message ([ordered]@{ type = 'host' }) -Object ([ordered]@{ name = $Old.Name })
            Assert-OADUCOmapiAnswer -Reply $found -What "The host $($Old.Name)"
            $deleted = Send-OADUCOmapiMessage -Connection $connection -Operation Delete -Handle $found.Handle
            Assert-OADUCOmapiAnswer -Reply $deleted -What "Deleting the host $($Old.Name)" -Expected @(5)
            if ($deleted.Message['result'] -and (ConvertFrom-OADUCOmapiNumber -Bytes $deleted.Message['result'])) { Assert-OADUCOmapiAnswer -Reply $deleted -What "Deleting the host $($Old.Name)" -Expected @() }
        }
        if ($New) {
            $mac = [byte[]]@((ConvertTo-OADUCDhcpClientId -ClientId $New.ClientId).Split('-') | ForEach-Object { [System.Convert]::ToByte($_, 16) })
            $address = [System.Net.IPAddress]::Parse($New.IPAddress).GetAddressBytes()
            $created = Send-OADUCOmapiMessage -Connection $connection -Operation Open -Message ([ordered]@{ type = 'host'; create = [int]1; exclusive = [int]1 }) -Object ([ordered]@{ name = $New.Name; 'hardware-address' = $mac; 'hardware-type' = [int]1; 'ip-address' = $address })
            Assert-OADUCOmapiAnswer -Reply $created -What "Creating the host $($New.Name)"
        }
    } finally {
        Close-OADUCOmapiConnection -Connection $connection
    }
}

# A lease freed over OMAPI: its state set to free (1), as when the client releases it.
function Remove-OADUCIscDhcpLease {
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)] [OADUCIscDhcpServer]$DhcpServer, [Parameter(Mandatory)] [OADUCDhcpScope]$Scope, [Parameter(Mandatory)] [OADUCDhcpLease]$Lease)

    if ($Lease.State -eq 'Reserved') { throw "$($Lease.IPAddress) is a reservation no client holds: delete the reservation." }
    if (-not $PSCmdlet.ShouldProcess("$($DhcpServer.Name) $($Lease.IPAddress)", 'Free the lease')) { return }
    $connection = Open-OADUCOmapiConnection -DhcpServer $DhcpServer
    try {
        $found = Send-OADUCOmapiMessage -Connection $connection -Operation Open -Message ([ordered]@{ type = 'lease' }) -Object ([ordered]@{ 'ip-address' = [System.Net.IPAddress]::Parse($Lease.IPAddress).GetAddressBytes() })
        Assert-OADUCOmapiAnswer -Reply $found -What "The lease $($Lease.IPAddress)"
        $updated = Send-OADUCOmapiMessage -Connection $connection -Operation Update -Handle $found.Handle -Object ([ordered]@{ state = [int]1 })
        Assert-OADUCOmapiAnswer -Reply $updated -What "Freeing the lease $($Lease.IPAddress)"
    } finally {
        Close-OADUCOmapiConnection -Connection $connection
    }
}
