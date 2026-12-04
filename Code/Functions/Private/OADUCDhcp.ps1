<#
    The DHCP servers, whatever their kind: IPv4 addresses and masks, the MAC addresses of the
    clients, the options and their values, the checks of a scope and of a reservation before they
    are written, the pools of Kea and the ranges of ISC dhcpd as the range and exclusions of a scope,
    and the servers in memory (the JSON description of a directory: its dhcp).
#>

# The options the consoles name, by their code: the name the DHCP console of Windows gives them,
# the type of their value (a list for Multiple), and their names in Kea and in ISC dhcpd.
$script:OADUCDhcpOptionDefinition = @(
    @{ Id = 2; Name = 'Time Offset'; Type = 'Int32'; Multiple = $false; Kea = 'time-offset'; Isc = 'time-offset' }
    @{ Id = 3; Name = 'Router'; Type = 'IPv4Address'; Multiple = $true; Kea = 'routers'; Isc = 'routers' }
    @{ Id = 4; Name = 'Time Server'; Type = 'IPv4Address'; Multiple = $true; Kea = 'time-servers'; Isc = 'time-servers' }
    @{ Id = 6; Name = 'DNS Servers'; Type = 'IPv4Address'; Multiple = $true; Kea = 'domain-name-servers'; Isc = 'domain-name-servers' }
    @{ Id = 12; Name = 'Host Name'; Type = 'String'; Multiple = $false; Kea = 'host-name'; Isc = 'host-name' }
    @{ Id = 15; Name = 'DNS Domain Name'; Type = 'String'; Multiple = $false; Kea = 'domain-name'; Isc = 'domain-name' }
    @{ Id = 26; Name = 'MTU Option'; Type = 'UInt16'; Multiple = $false; Kea = 'interface-mtu'; Isc = 'interface-mtu' }
    @{ Id = 28; Name = 'Broadcast Address'; Type = 'IPv4Address'; Multiple = $false; Kea = 'broadcast-address'; Isc = 'broadcast-address' }
    @{ Id = 42; Name = 'NTP Servers'; Type = 'IPv4Address'; Multiple = $true; Kea = 'ntp-servers'; Isc = 'ntp-servers' }
    @{ Id = 44; Name = 'WINS/NBNS Servers'; Type = 'IPv4Address'; Multiple = $true; Kea = 'netbios-name-servers'; Isc = 'netbios-name-servers' }
    @{ Id = 46; Name = 'WINS/NBT Node Type'; Type = 'UInt8'; Multiple = $false; Kea = 'netbios-node-type'; Isc = 'netbios-node-type' }
    @{ Id = 51; Name = 'Lease'; Type = 'UInt32'; Multiple = $false; Kea = 'dhcp-lease-time'; Isc = 'dhcp-lease-time' }
    @{ Id = 66; Name = 'Boot Server Host Name'; Type = 'String'; Multiple = $false; Kea = 'tftp-server-name'; Isc = 'tftp-server-name' }
    @{ Id = 67; Name = 'Bootfile Name'; Type = 'String'; Multiple = $false; Kea = 'boot-file-name'; Isc = 'bootfile-name' }
)

# The definition of an option by its code, or by its name in Kea or in ISC dhcpd; one of its own
# (a String named "Option <code>") for a code no console names.
function Get-OADUCDhcpOptionDefinition {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([int]$Id, [string]$KeaName, [string]$IscName)

    foreach ($each in $script:OADUCDhcpOptionDefinition) {
        if (($Id -and $each.Id -eq $Id) -or ($KeaName -and $each.Kea -eq $KeaName) -or ($IscName -and $each.Isc -eq $IscName)) { return $each }
    }
    if ($Id) { return @{ Id = $Id; Name = "Option $Id"; Type = 'String'; Multiple = $false; Kea = $null; Isc = $null } }
    $null
}

# An IPv4 address as its number, or $null when it is not one ('10.0.0' is not one).
function ConvertTo-OADUCDhcpAddressNumber {
    [CmdletBinding()]
    [OutputType([uint32])]
    param([AllowEmptyString()] [string]$Address)

    if ("$Address".Trim() -notmatch '^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$') { return $null }
    $parts = @([int]$Matches[1], [int]$Matches[2], [int]$Matches[3], [int]$Matches[4])
    if (@($parts | Where-Object { $_ -gt 255 }).Count) { return $null }
    [uint32](([uint32]$parts[0] -shl 24) -bor ([uint32]$parts[1] -shl 16) -bor ([uint32]$parts[2] -shl 8) -bor [uint32]$parts[3])
}

function ConvertFrom-OADUCDhcpAddressNumber {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [uint32]$Number)

    '{0}.{1}.{2}.{3}' -f (($Number -shr 24) -band 255), (($Number -shr 16) -band 255), (($Number -shr 8) -band 255), ($Number -band 255)
}

# The length of the prefix of a subnet mask (255.255.255.0: 24); -1 when it is not a mask.
function Get-OADUCDhcpPrefixLength {
    [CmdletBinding()]
    [OutputType([int])]
    param([AllowEmptyString()] [string]$SubnetMask)

    $number = ConvertTo-OADUCDhcpAddressNumber -Address $SubnetMask
    if ($null -eq $number) { return -1 }
    $length = 0
    while ($length -lt 32 -and ($number -band ([uint32]1 -shl (31 - $length)))) { $length++ }
    # The bits after the prefix are all zero, or it is not a mask.
    $rest = if ($length -eq 32) { [uint32]0 } else { [uint32]($number -band ([uint32]::MaxValue -shr $length)) }
    if ($rest) { return -1 }
    $length
}

function Get-OADUCDhcpSubnetMask {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [ValidateRange(0, 32)] [int]$PrefixLength)

    $mask = if ($PrefixLength -eq 0) { [uint32]0 } else { [uint32]([uint32]::MaxValue -shl (32 - $PrefixLength)) }
    ConvertFrom-OADUCDhcpAddressNumber -Number $mask
}

# A MAC address as Windows writes it, 00-15-5d-00-fa-10, whatever its form (00:15:5D:00:FA:10,
# 00155d00fa10, 0015.5d00.fa10); $null when it is not one.
function ConvertTo-OADUCDhcpClientId {
    [CmdletBinding()]
    [OutputType([string])]
    param([AllowEmptyString()] [string]$ClientId)

    $hex = ("$ClientId".Trim() -replace '[-:.\s]', '').ToLowerInvariant()
    if ($hex -notmatch '^[0-9a-f]{12}$') { return $null }
    (0..5 | ForEach-Object { $hex.Substring($_ * 2, 2) }) -join '-'
}

# The addresses a scope gives, as ranges: its range without its exclusions (the pools of Kea, the
# ranges of ISC dhcpd).
function ConvertTo-OADUCDhcpPool {
    [CmdletBinding()]
    [OutputType([OADUCDhcpRange[]])]
    param([Parameter(Mandatory)] [OADUCDhcpScope]$Scope)

    $start = [long](ConvertTo-OADUCDhcpAddressNumber -Address $Scope.StartRange)
    $end = [long](ConvertTo-OADUCDhcpAddressNumber -Address $Scope.EndRange)
    $excluded = [System.Collections.Generic.List[long[]]]::new()
    foreach ($each in @($Scope.Exclusions)) {
        $excluded.Add([long[]]@([long](ConvertTo-OADUCDhcpAddressNumber -Address $each.StartAddress), [long](ConvertTo-OADUCDhcpAddressNumber -Address $each.EndAddress)))
    }
    $excluded.Sort([System.Comparison[long[]]] { param($a, $b) $a[0].CompareTo($b[0]) })
    $pools = [System.Collections.Generic.List[OADUCDhcpRange]]::new()
    $next = $start
    foreach ($each in $excluded) {
        if ($each[0] -gt $next) { $pools.Add([OADUCDhcpRange]::new((ConvertFrom-OADUCDhcpAddressNumber -Number ([uint32]$next)), (ConvertFrom-OADUCDhcpAddressNumber -Number ([uint32]([Math]::Min($each[0] - 1, $end)))))) }
        $next = [Math]::Max($next, $each[1] + 1)
    }
    if ($next -le $end) { $pools.Add([OADUCDhcpRange]::new((ConvertFrom-OADUCDhcpAddressNumber -Number ([uint32]$next)), (ConvertFrom-OADUCDhcpAddressNumber -Number ([uint32]$end)))) }
    , [OADUCDhcpRange[]]$pools.ToArray()
}

# The range and the exclusions of a scope from its pools (Kea) or ranges (ISC dhcpd): from the
# first address of the pools to the last, the gaps between them excluded.
function ConvertFrom-OADUCDhcpPool {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([AllowEmptyCollection()] [OADUCDhcpRange[]]$Pool)

    $sorted = [System.Collections.Generic.List[long[]]]::new()
    foreach ($each in @($Pool)) {
        $start = ConvertTo-OADUCDhcpAddressNumber -Address $each.StartAddress
        $end = ConvertTo-OADUCDhcpAddressNumber -Address $each.EndAddress
        if ($null -ne $start -and $null -ne $end) { $sorted.Add([long[]]@([long]$start, [long]$end)) }
    }
    if (-not $sorted.Count) { return @{ StartRange = ''; EndRange = ''; Exclusions = [OADUCDhcpRange[]]@() } }
    $sorted.Sort([System.Comparison[long[]]] { param($a, $b) $a[0].CompareTo($b[0]) })
    $exclusions = [System.Collections.Generic.List[OADUCDhcpRange]]::new()
    $last = $sorted[0][1]
    for ($i = 1; $i -lt $sorted.Count; $i++) {
        if ($sorted[$i][0] -gt $last + 1) { $exclusions.Add([OADUCDhcpRange]::new((ConvertFrom-OADUCDhcpAddressNumber -Number ([uint32]($last + 1))), (ConvertFrom-OADUCDhcpAddressNumber -Number ([uint32]($sorted[$i][0] - 1))))) }
        $last = [Math]::Max($last, $sorted[$i][1])
    }
    @{
        StartRange = ConvertFrom-OADUCDhcpAddressNumber -Number ([uint32]$sorted[0][0])
        EndRange = ConvertFrom-OADUCDhcpAddressNumber -Number ([uint32]$last)
        Exclusions = [OADUCDhcpRange[]]$exclusions.ToArray()
    }
}

# What is wrong with a scope before it is written: its network and mask, its range in the network
# (neither its address nor its broadcast), its exclusions in its range, its lease duration; $null
# when nothing is.
function Test-OADUCDhcpScope {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [OADUCDhcpScope]$Scope)

    $prefix = Get-OADUCDhcpPrefixLength -SubnetMask $Scope.SubnetMask
    if ($prefix -lt 8 -or $prefix -gt 30) { return "The subnet mask $($Scope.SubnetMask) is not one of a scope (/8 to /30)." }
    $network = ConvertTo-OADUCDhcpAddressNumber -Address $Scope.ScopeId
    if ($null -eq $network) { return "$($Scope.ScopeId) is not an IPv4 address." }
    $mask = ConvertTo-OADUCDhcpAddressNumber -Address $Scope.SubnetMask
    if (($network -band $mask) -ne $network) { return "$($Scope.ScopeId) is not the address of a network of mask $($Scope.SubnetMask): $(ConvertFrom-OADUCDhcpAddressNumber -Number ([uint32]($network -band $mask)))." }
    $broadcast = [uint32]($network -bor (-bnot $mask -band [uint32]::MaxValue))
    $start = ConvertTo-OADUCDhcpAddressNumber -Address $Scope.StartRange
    $end = ConvertTo-OADUCDhcpAddressNumber -Address $Scope.EndRange
    if ($null -eq $start -or $null -eq $end) { return 'The start and end addresses of the range are required.' }
    if ($start -gt $end) { return "The range starts after it ends: $($Scope.StartRange) - $($Scope.EndRange)." }
    if ($start -le $network -or $end -ge $broadcast) { return "The range $($Scope.StartRange) - $($Scope.EndRange) is not within the network $($Scope.ScopeId)/$prefix (without its address and its broadcast)." }
    foreach ($each in @($Scope.Exclusions)) {
        $from = ConvertTo-OADUCDhcpAddressNumber -Address $each.StartAddress
        $to = ConvertTo-OADUCDhcpAddressNumber -Address $each.EndAddress
        if ($null -eq $from -or $null -eq $to -or $from -gt $to) { return "The exclusion $each is not a range of addresses." }
        if ($from -lt $start -or $to -gt $end) { return "The exclusion $each is not within the range $($Scope.StartRange) - $($Scope.EndRange)." }
    }
    if ($Scope.LeaseDuration -le [timespan]::Zero) { return 'The lease duration is required.' }
    if ($Scope.State -notin 'Active', 'Inactive') { return "The state of a scope is Active or Inactive, not $($Scope.State)." }
    $null
}

# What is wrong with a reservation of a scope: its address in the network of the scope, its MAC
# address; $null when nothing is.
function Test-OADUCDhcpReservation {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [OADUCDhcpScope]$Scope, [Parameter(Mandatory)] [OADUCDhcpReservation]$Reservation)

    $address = ConvertTo-OADUCDhcpAddressNumber -Address $Reservation.IPAddress
    if ($null -eq $address) { return "$($Reservation.IPAddress) is not an IPv4 address." }
    $mask = ConvertTo-OADUCDhcpAddressNumber -Address $Scope.SubnetMask
    $network = ConvertTo-OADUCDhcpAddressNumber -Address $Scope.ScopeId
    $broadcast = [uint32]($network -bor (-bnot $mask -band [uint32]::MaxValue))
    if (($address -band $mask) -ne $network -or $address -eq $network -or $address -eq $broadcast) { return "$($Reservation.IPAddress) is not an address of the scope $($Scope.ScopeId)." }
    if (-not (ConvertTo-OADUCDhcpClientId -ClientId $Reservation.ClientId)) { return "$($Reservation.ClientId) is not a MAC address." }
    if ($Reservation.Type -notin 'Dhcp', 'Bootp', 'Both') { return "The type of a reservation is Dhcp, Bootp or Both, not $($Reservation.Type)." }
    $null
}

# The values of an option checked and written as its type wants them (addresses, numbers); throws
# what is wrong.
function ConvertTo-OADUCDhcpOptionValue {
    [CmdletBinding()]
    [OutputType([string[]])]
    param([Parameter(Mandatory)] [hashtable]$Definition, [AllowEmptyCollection()] [string[]]$Value)

    $values = @($Value | ForEach-Object { "$_".Trim() } | Where-Object { $_ })
    if (-not $values.Count) { throw "The option $($Definition.Id) ($($Definition.Name)) needs a value." }
    if (-not $Definition.Multiple -and $values.Count -gt 1) { throw "The option $($Definition.Id) ($($Definition.Name)) takes one value." }
    $checked = foreach ($each in $values) {
        switch ($Definition.Type) {
            'IPv4Address' { if ($null -eq (ConvertTo-OADUCDhcpAddressNumber -Address $each)) { throw "$each is not an IPv4 address (option $($Definition.Id), $($Definition.Name))." }; $each }
            'UInt8' { $n = 0; if (-not [byte]::TryParse($each, [ref]$n)) { throw "$each is not a number from 0 to 255 (option $($Definition.Id), $($Definition.Name))." }; "$n" }
            'UInt16' { $n = 0; if (-not [uint16]::TryParse($each, [ref]$n)) { throw "$each is not a number from 0 to 65535 (option $($Definition.Id), $($Definition.Name))." }; "$n" }
            'UInt32' { $n = 0; if (-not [uint32]::TryParse($each, [ref]$n)) { throw "$each is not a positive number (option $($Definition.Id), $($Definition.Name))." }; "$n" }
            'Int32' { $n = 0; if (-not [int]::TryParse($each, [ref]$n)) { throw "$each is not a number (option $($Definition.Id), $($Definition.Name))." }; "$n" }
            default { $each }
        }
    }
    , [string[]]@($checked)
}

# A server, a scope, a reservation, a lease or an option copied: what a server in memory gives is
# its copy, changed only through the server.
function Copy-OADUCDhcpItem {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [object]$Item)

    $copy = $Item.GetType()::new()
    foreach ($property in $Item.GetType().GetProperties()) {
        if (-not $property.CanWrite) { continue }
        $value = $property.GetValue($Item)
        if ($value -is [OADUCDhcpRange[]]) { $value = [OADUCDhcpRange[]]@($value | ForEach-Object { [OADUCDhcpRange]::new($_.StartAddress, $_.EndAddress) }) }
        elseif ($value -is [string[]]) { $value = [string[]]@($value) }
        $property.SetValue($copy, $value)
    }
    $copy
}

# The DHCP servers of the JSON description of a directory in memory (its dhcp: { servers }).
function Import-OADUCMemoryDhcpData {
    [CmdletBinding()]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'A directory in memory, made.')]
    param([Parameter(Mandatory)] [OADUCDirectory]$Directory, [AllowNull()] [object]$Data)

    $servers = [System.Collections.Generic.List[OADUCDhcpServer]]::new()
    foreach ($item in @(if ($Data) { $Data['servers'] })) {
        if (-not $item) { continue }
        $name = "$($item['name'])".Trim()
        if (-not $name) { throw 'A DHCP server of the description has no name.' }
        $server = [OADUCDhcpServer]::new($name)
        $server.Directory = $Directory
        $server.Version = "$($item['version'])"
        if ($item['kind']) {
            $server.Source = "in memory ($($item['kind']))"
            $server.MemoryKind = "$($item['kind'])"
        }
        $server.MemoryScopes = [System.Collections.Generic.List[hashtable]]::new()
        $server.MemoryOptions = [System.Collections.Generic.List[OADUCDhcpOption]]::new()
        foreach ($option in @(ConvertFrom-OADUCMemoryDhcpOption -Data $item['options'])) { $server.MemoryOptions.Add($option) }
        foreach ($entry in @($item['scopes'])) {
            if (-not $entry) { continue }
            $scope = [OADUCDhcpScope]::new()
            $scope.ScopeId = "$($entry['scopeId'])"
            $scope.SubnetMask = if ($entry['subnetMask']) { "$($entry['subnetMask'])" } else { '255.255.255.0' }
            $scope.PrefixLength = Get-OADUCDhcpPrefixLength -SubnetMask $scope.SubnetMask
            $scope.Name = "$($entry['name'])"
            $scope.Description = "$($entry['description'])"
            $scope.State = if ($entry['state']) { "$($entry['state'])" } else { 'Active' }
            $scope.StartRange = "$($entry['startRange'])"
            $scope.EndRange = "$($entry['endRange'])"
            $scope.Exclusions = [OADUCDhcpRange[]]@(foreach ($each in @($entry['exclusions'])) { if ($each) { [OADUCDhcpRange]::new("$($each[0])", "$($each[1])") } })
            $scope.LeaseDuration = if ($entry['leaseDuration']) { [timespan]::Parse("$($entry['leaseDuration'])", [cultureinfo]::InvariantCulture) } else { [timespan]::FromDays(8) }
            $problem = Test-OADUCDhcpScope -Scope $scope
            if ($problem) { throw "The DHCP scope $($scope.ScopeId) of ${name}: $problem" }
            $held = @{
                Scope = $scope
                Reservations = [System.Collections.Generic.List[OADUCDhcpReservation]]::new()
                Leases = [System.Collections.Generic.List[OADUCDhcpLease]]::new()
                Options = [System.Collections.Generic.List[OADUCDhcpOption]]::new()
                ReservationOptions = @{}
            }
            foreach ($option in @(ConvertFrom-OADUCMemoryDhcpOption -Data $entry['options'])) { $held.Options.Add($option) }
            foreach ($each in @($entry['reservations'])) {
                if (-not $each) { continue }
                $reservation = [OADUCDhcpReservation]::new()
                $reservation.IPAddress = "$($each['ipAddress'])"
                $reservation.ClientId = ConvertTo-OADUCDhcpClientId -ClientId "$($each['clientId'])"
                $reservation.Name = "$($each['name'])"
                $reservation.Description = "$($each['description'])"
                if ($each['type']) { $reservation.Type = "$($each['type'])" }
                $problem = Test-OADUCDhcpReservation -Scope $scope -Reservation $reservation
                if ($problem) { throw "A reservation of the DHCP scope $($scope.ScopeId) of ${name}: $problem" }
                $held.Reservations.Add($reservation)
                $list = [System.Collections.Generic.List[OADUCDhcpOption]]::new()
                foreach ($option in @(ConvertFrom-OADUCMemoryDhcpOption -Data $each['options'])) { $list.Add($option) }
                $held.ReservationOptions[$reservation.IPAddress] = $list
            }
            foreach ($each in @($entry['leases'])) {
                if (-not $each) { continue }
                $lease = [OADUCDhcpLease]::new()
                $lease.IPAddress = "$($each['ipAddress'])"
                $lease.ClientId = ConvertTo-OADUCDhcpClientId -ClientId "$($each['clientId'])"
                $lease.HostName = "$($each['hostName'])"
                $lease.Description = "$($each['description'])"
                if ($each['state']) { $lease.State = "$($each['state'])" }
                # In days from now: the sample stays current.
                if ($null -ne $each['expiresInDays']) { $lease.Expires = [datetime]::Now.Date.AddDays([double]$each['expiresInDays']).AddHours(9) }
                $held.Leases.Add($lease)
            }
            $server.MemoryScopes.Add($held)
        }
        $servers.Add($server)
    }
    $Directory.DhcpServers = [OADUCDhcpServer[]]$servers.ToArray()
    $Directory.DhcpAuthorized = [System.Collections.Generic.List[OADUCDhcpAuthorizedServer]]::new()
    foreach ($item in @(if ($Data) { $Data['authorized'] })) {
        if (-not $item) { continue }
        $dnsName = "$($item['dnsName'])".Trim().ToLowerInvariant()
        if (-not $dnsName -or $null -eq (ConvertTo-OADUCDhcpAddressNumber -Address "$($item['ipAddress'])")) { throw 'An authorized DHCP server of the description needs its dnsName and ipAddress.' }
        $Directory.DhcpAuthorized.Add([OADUCDhcpAuthorizedServer]@{ DnsName = $dnsName; IPAddress = "$($item['ipAddress'])"; DistinguishedName = "CN=$dnsName,CN=NetServices,CN=Services,CN=Configuration,$($Directory.Domain.DistinguishedName)" })
    }
}

# The options of a description: { "<code>": value or [ values ] }.
function ConvertFrom-OADUCMemoryDhcpOption {
    [CmdletBinding()]
    [OutputType([OADUCDhcpOption])]
    param([AllowNull()] [object]$Data)

    if (-not $Data) { return }
    foreach ($key in @($Data.Keys | Sort-Object { [int]$_ })) {
        $definition = Get-OADUCDhcpOptionDefinition -Id ([int]$key)
        $option = [OADUCDhcpOption]::new()
        $option.OptionId = $definition.Id
        $option.Name = $definition.Name
        $option.Type = $definition.Type
        $option.Value = ConvertTo-OADUCDhcpOptionValue -Definition $definition -Value @($Data[$key] | ForEach-Object { "$_" })
        $option
    }
}

# The scope held in memory by a server, by its network; throws when it has none.
function Get-OADUCMemoryDhcpScopeEntry {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([Parameter(Mandatory)] [OADUCDhcpServer]$DhcpServer, [Parameter(Mandatory)] [string]$ScopeId)

    foreach ($held in @($DhcpServer.MemoryScopes)) { if ($held.Scope.ScopeId -eq $ScopeId) { return $held } }
    throw "The DHCP server $($DhcpServer.Name) has no scope $ScopeId."
}

function Get-OADUCMemoryDhcpScope {
    [CmdletBinding()]
    [OutputType([OADUCDhcpScope])]
    param([Parameter(Mandatory)] [OADUCDhcpServer]$DhcpServer)

    foreach ($held in @($DhcpServer.MemoryScopes)) { Copy-OADUCDhcpItem -Item $held.Scope }
}

# The reservations or leases of a scope in memory; a reservation no client holds is a lease
# Reserved, as Windows shows it.
function Get-OADUCMemoryDhcpItem {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [OADUCDhcpServer]$DhcpServer, [Parameter(Mandatory)] [OADUCDhcpScope]$Scope, [Parameter(Mandatory)] [ValidateSet('Reservations', 'Leases')] [string]$Kind)

    $held = Get-OADUCMemoryDhcpScopeEntry -DhcpServer $DhcpServer -ScopeId $Scope.ScopeId
    foreach ($each in $held[$Kind]) { Copy-OADUCDhcpItem -Item $each }
    if ($Kind -eq 'Leases') {
        foreach ($reservation in $held.Reservations) {
            if (@($held.Leases | Where-Object IPAddress -EQ $reservation.IPAddress).Count) { continue }
            $lease = [OADUCDhcpLease]::new()
            $lease.IPAddress = $reservation.IPAddress
            $lease.ClientId = $reservation.ClientId
            $lease.HostName = $reservation.Name
            $lease.Description = $reservation.Description
            $lease.State = 'Reserved'
            $lease
        }
    }
}

function Get-OADUCMemoryDhcpOption {
    [CmdletBinding()]
    [OutputType([OADUCDhcpOption])]
    param([Parameter(Mandatory)] [OADUCDhcpServer]$DhcpServer, [AllowNull()] [OADUCDhcpScope]$Scope, [string]$ReservationAddress)

    $list = if (-not $Scope) { $DhcpServer.MemoryOptions } else {
        $held = Get-OADUCMemoryDhcpScopeEntry -DhcpServer $DhcpServer -ScopeId $Scope.ScopeId
        if ($ReservationAddress) { $held.ReservationOptions[$ReservationAddress] } else { $held.Options }
    }
    foreach ($each in @($list)) { if ($each) { Copy-OADUCDhcpItem -Item $each } }
}

function Set-OADUCMemoryDhcpScope {
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)] [OADUCDhcpServer]$DhcpServer, [AllowNull()] [OADUCDhcpScope]$Old, [AllowNull()] [OADUCDhcpScope]$New)

    if (-not $PSCmdlet.ShouldProcess($DhcpServer.Name, 'Change a scope')) { return }
    if ($New) {
        $problem = Test-OADUCDhcpScope -Scope $New
        if ($problem) { throw $problem }
    }
    if (-not $Old) {
        foreach ($held in $DhcpServer.MemoryScopes) {
            if ($held.Scope.ScopeId -eq $New.ScopeId) { throw "The DHCP server $($DhcpServer.Name) has the scope $($New.ScopeId) already." }
        }
        $DhcpServer.MemoryScopes.Add(@{
                Scope = Copy-OADUCDhcpItem -Item $New
                Reservations = [System.Collections.Generic.List[OADUCDhcpReservation]]::new()
                Leases = [System.Collections.Generic.List[OADUCDhcpLease]]::new()
                Options = [System.Collections.Generic.List[OADUCDhcpOption]]::new()
                ReservationOptions = @{}
            })
        return
    }
    $held = Get-OADUCMemoryDhcpScopeEntry -DhcpServer $DhcpServer -ScopeId $Old.ScopeId
    if (-not $New) { [void]$DhcpServer.MemoryScopes.Remove($held); return }
    if ($New.ScopeId -ne $Old.ScopeId -or $New.SubnetMask -ne $Old.SubnetMask) { throw 'The network and the mask of a scope do not change: create another scope.' }
    $held.Scope = Copy-OADUCDhcpItem -Item $New
}

function Set-OADUCMemoryDhcpReservation {
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)] [OADUCDhcpServer]$DhcpServer, [Parameter(Mandatory)] [OADUCDhcpScope]$Scope, [AllowNull()] [OADUCDhcpReservation]$Old, [AllowNull()] [OADUCDhcpReservation]$New)

    if (-not $PSCmdlet.ShouldProcess($Scope.ScopeId, 'Change a reservation')) { return }
    $held = Get-OADUCMemoryDhcpScopeEntry -DhcpServer $DhcpServer -ScopeId $Scope.ScopeId
    if ($New) {
        $problem = Test-OADUCDhcpReservation -Scope $held.Scope -Reservation $New
        if ($problem) { throw $problem }
        foreach ($each in $held.Reservations) {
            if ($Old -and $each.IPAddress -eq $Old.IPAddress) { continue }
            if ($each.IPAddress -eq $New.IPAddress) { throw "The address $($New.IPAddress) is reserved already ($($each.Name))." }
            if ($each.ClientId -eq (ConvertTo-OADUCDhcpClientId -ClientId $New.ClientId)) { throw "The client $($New.ClientId) has a reservation already ($($each.IPAddress))." }
        }
    }
    $index = -1
    if ($Old) {
        for ($i = 0; $i -lt $held.Reservations.Count; $i++) { if ($held.Reservations[$i].IPAddress -eq $Old.IPAddress) { $index = $i } }
        if ($index -lt 0) { throw "The scope $($Scope.ScopeId) has no reservation $($Old.IPAddress)." }
    }
    $options = [System.Collections.Generic.List[OADUCDhcpOption]]::new()
    if ($Old -and $held.ReservationOptions[$Old.IPAddress]) { $options = $held.ReservationOptions[$Old.IPAddress] }
    if ($Old) { $held.Reservations.RemoveAt($index); $held.ReservationOptions.Remove($Old.IPAddress) }
    if ($New) {
        $copy = Copy-OADUCDhcpItem -Item $New
        $copy.ClientId = ConvertTo-OADUCDhcpClientId -ClientId $New.ClientId
        $held.Reservations.Add($copy)
        $held.ReservationOptions[$copy.IPAddress] = $options
    }
}

function Remove-OADUCMemoryDhcpLease {
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)] [OADUCDhcpServer]$DhcpServer, [Parameter(Mandatory)] [OADUCDhcpScope]$Scope, [Parameter(Mandatory)] [OADUCDhcpLease]$Lease)

    if (-not $PSCmdlet.ShouldProcess($Lease.IPAddress, 'Delete the lease')) { return }
    $held = Get-OADUCMemoryDhcpScopeEntry -DhcpServer $DhcpServer -ScopeId $Scope.ScopeId
    $found = @($held.Leases | Where-Object IPAddress -EQ $Lease.IPAddress)
    if (-not $found.Count) { throw "The scope $($Scope.ScopeId) has no lease $($Lease.IPAddress)." }
    foreach ($each in $found) { [void]$held.Leases.Remove($each) }
}

function Set-OADUCMemoryDhcpOption {
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)] [OADUCDhcpServer]$DhcpServer, [AllowNull()] [OADUCDhcpScope]$Scope, [Parameter(Mandatory)] [OADUCDhcpOption]$Option, [bool]$Remove)

    if (-not $PSCmdlet.ShouldProcess($Option.Name, 'Change an option')) { return }
    # Assigned in each branch: a list returned by an if would be unrolled.
    if ($Option.Level -eq 'Server') { $list = $DhcpServer.MemoryOptions } else {
        $held = Get-OADUCMemoryDhcpScopeEntry -DhcpServer $DhcpServer -ScopeId $Scope.ScopeId
        if ($Option.Level -eq 'Reservation') {
            if (-not $held.ReservationOptions.ContainsKey($Option.ReservationAddress)) { throw "The scope $($Scope.ScopeId) has no reservation $($Option.ReservationAddress)." }
            $list = $held.ReservationOptions[$Option.ReservationAddress]
        } else { $list = $held.Options }
    }
    $found = @($list | Where-Object OptionId -EQ $Option.OptionId)
    if ($Remove -and -not $found.Count) { throw "The option $($Option.OptionId) is not set there." }
    foreach ($each in $found) { [void]$list.Remove($each) }
    if (-not $Remove) { $list.Add((Copy-OADUCDhcpItem -Item $Option)) }
}
