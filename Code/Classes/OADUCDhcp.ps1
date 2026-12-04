<#
    The DHCP servers of a network, as the DHCP console of Windows (dhcpmgmt.msc) shows them: their
    scopes (the IPv4 networks they give addresses in), the addresses of a scope they give and those
    excluded, its reservations, its leases, and the options given to the clients (of the server, of
    a scope, of a reservation). Three servers: the DHCP server of Windows Server (over its own RPC,
    [MS-DHCPM]), Kea (its REST API, the control agent) and ISC dhcpd (OMAPI and its files).

    OADUCDhcpServer holds a server in memory (a sample, the tests); OADUCWindowsDhcpServer,
    OADUCKeaDhcpServer and OADUCIscDhcpServer read the real ones and write their changes there. A
    change goes through AssertWritable: refused for a server read only, and asked first to the
    add-ons of the domain (BeforeChange) before anything is written; then written to the audit log
    of the domain.
#>

# A range of addresses: the addresses a scope gives, or excludes.
class OADUCDhcpRange {
    [string]$StartAddress
    [string]$EndAddress

    OADUCDhcpRange() {}
    OADUCDhcpRange([string]$StartAddress, [string]$EndAddress) {
        $this.StartAddress = $StartAddress
        $this.EndAddress = $EndAddress
    }

    [string] ToString() { return "$($this.StartAddress) - $($this.EndAddress)" }
}

class OADUCDhcpScope {
    # The server, by its name
    [string]$Server
    # The network of the scope: 192.168.250.0
    [string]$ScopeId
    [string]$SubnetMask
    [int]$PrefixLength
    [string]$Name
    [string]$Description
    # Active, Inactive: an inactive scope gives no address (Windows); those of Kea and ISC dhcpd are
    # always active
    [string]$State = 'Active'
    # The addresses it gives: from the first of its ranges to the last
    [string]$StartRange
    [string]$EndRange
    # The addresses between them it does not give: the exclusions of Windows, the gaps between the
    # pools of Kea and between the ranges of ISC dhcpd
    [OADUCDhcpRange[]]$Exclusions = @()
    # How long a client keeps its address: option 51 (Windows), valid-lifetime (Kea),
    # default-lease-time (ISC dhcpd)
    [timespan]$LeaseDuration
    # Kea: the id of its subnet
    [int]$SubnetId
    hidden [OADUCDhcpServer]$DhcpServer

    [string] ToString() { return "[$($this.ScopeId)] $($this.Name)".TrimEnd() }
}

class OADUCDhcpReservation {
    [string]$Server
    [string]$ScopeId
    [string]$IPAddress
    # The MAC address of the client: 00-15-5d-00-fa-10
    [string]$ClientId
    [string]$Name
    [string]$Description
    # The clients it answers (Windows): Dhcp, Bootp, Both
    [string]$Type = 'Dhcp'
    hidden [OADUCDhcpServer]$DhcpServer

    [string] ToString() { return "[$($this.IPAddress)] $($this.Name)".TrimEnd() }
}

class OADUCDhcpLease {
    [string]$Server
    [string]$ScopeId
    [string]$IPAddress
    # The MAC address of the client: 00-15-5d-00-fa-20
    [string]$ClientId
    [string]$HostName
    # Active, Expired, Declined, Reserved (a reservation no client has taken yet)
    [string]$State = 'Active'
    # When it ends; $null: never (a reservation, an infinite lease)
    [Nullable[datetime]]$Expires
    [string]$Description
    hidden [OADUCDhcpServer]$DhcpServer

    [string] ToString() { return "$($this.IPAddress) $($this.ClientId) $($this.HostName)".TrimEnd() }
}

class OADUCDhcpOption {
    [string]$Server
    # Server (every scope), Scope, Reservation
    [string]$Level = 'Server'
    [string]$ScopeId
    [string]$ReservationAddress
    [int]$OptionId
    # Its name, as the DHCP console of Windows gives it: Router, DNS Servers, DNS Domain Name
    [string]$Name
    [string[]]$Value = @()
    # IPv4Address, String, UInt8, UInt16, UInt32, Int32, Binary
    [string]$Type = 'String'
    hidden [OADUCDhcpServer]$DhcpServer

    [string] ToString() { return "$($this.OptionId) $($this.Name): $(@($this.Value) -join ', ')" }
}

# A DHCP server authorized in the domain: an entry of dhcpServers of CN=DhcpRoot, and its object
# (dHCPClass) in CN=NetServices,CN=Services of the configuration of the forest.
class OADUCDhcpAuthorizedServer {
    [string]$DnsName
    [string]$IPAddress
    [string]$DistinguishedName

    [string] ToString() { return "$($this.DnsName) ($($this.IPAddress))" }
}

class OADUCDhcpServer {
    # Its DNS name (Windows, ISC dhcpd), or the address of its REST API (Kea)
    [string]$Name
    # Memory, Windows, Kea, Isc
    [string]$Kind = 'Memory'
    # Its version, read with its scopes
    [string]$Version
    # Where it is read from, shown by the console
    [string]$Source = 'in memory'
    # The changes are refused
    [bool]$IsReadOnly
    # What it cannot change: Scopes (ISC dhcpd: dhcpd.conf), Leases, Options...; empty: all
    [string[]]$ReadOnlyParts = @()
    # The domain its changes are asked to the add-ons of and written to the audit log of; none
    # outside a domain
    hidden [OADUCDirectory]$Directory
    # In memory: its scopes, their reservations, leases and options, from the JSON description
    hidden [System.Collections.Generic.List[hashtable]]$MemoryScopes
    hidden [System.Collections.Generic.List[OADUCDhcpOption]]$MemoryOptions
    # In memory: the kind of server it stands for (Windows, Kea, Isc), from the JSON description
    hidden [string]$MemoryKind

    OADUCDhcpServer() {}
    OADUCDhcpServer([string]$Name) {
        if ([string]::IsNullOrWhiteSpace($Name)) { throw 'The name of the DHCP server is required.' }
        $this.Name = $Name
    }

    # Its scopes, read each time, by their network.
    [OADUCDhcpScope[]] GetScopes() {
        $scopes = [System.Collections.Generic.List[OADUCDhcpScope]]::new()
        foreach ($scope in @($this.LoadScopes())) {
            $scope.Server = $this.Name
            $scope.DhcpServer = $this
            $scopes.Add($scope)
        }
        $scopes.Sort([System.Comparison[OADUCDhcpScope]] { param($a, $b) [OADUCDhcpServer]::CompareAddress($a.ScopeId, $b.ScopeId) })
        return $scopes.ToArray()
    }

    # A scope by its network; $null when the server does not have it.
    [OADUCDhcpScope] FindScope([string]$ScopeId) {
        foreach ($scope in $this.GetScopes()) { if ($scope.ScopeId -eq $ScopeId) { return $scope } }
        return $null
    }

    [OADUCDhcpReservation[]] ReadReservations([OADUCDhcpScope]$Scope) {
        if ($null -eq $Scope) { throw 'The scope is required.' }
        $found = [System.Collections.Generic.List[OADUCDhcpReservation]]::new()
        foreach ($each in @($this.LoadReservations($Scope))) {
            $each.Server = $this.Name
            $each.ScopeId = $Scope.ScopeId
            $each.DhcpServer = $this
            $found.Add($each)
        }
        $found.Sort([System.Comparison[OADUCDhcpReservation]] { param($a, $b) [OADUCDhcpServer]::CompareAddress($a.IPAddress, $b.IPAddress) })
        return $found.ToArray()
    }

    [OADUCDhcpLease[]] ReadLeases([OADUCDhcpScope]$Scope) {
        if ($null -eq $Scope) { throw 'The scope is required.' }
        $found = [System.Collections.Generic.List[OADUCDhcpLease]]::new()
        foreach ($each in @($this.LoadLeases($Scope))) {
            $each.Server = $this.Name
            $each.ScopeId = $Scope.ScopeId
            $each.DhcpServer = $this
            $found.Add($each)
        }
        $found.Sort([System.Comparison[OADUCDhcpLease]] { param($a, $b) [OADUCDhcpServer]::CompareAddress($a.IPAddress, $b.IPAddress) })
        return $found.ToArray()
    }

    # The options of the server ($Scope $null), of a scope, or of a reservation of a scope.
    [OADUCDhcpOption[]] ReadOptions([OADUCDhcpScope]$Scope, [string]$ReservationAddress) {
        if ($ReservationAddress -and $null -eq $Scope) { throw 'The scope of the reservation is required.' }
        $found = [System.Collections.Generic.List[OADUCDhcpOption]]::new()
        foreach ($each in @($this.LoadOptions($Scope, $ReservationAddress))) {
            $each.Server = $this.Name
            $each.Level = if ($ReservationAddress) { 'Reservation' } elseif ($Scope) { 'Scope' } else { 'Server' }
            $each.ScopeId = if ($Scope) { $Scope.ScopeId }
            $each.ReservationAddress = $ReservationAddress
            $each.DhcpServer = $this
            $found.Add($each)
        }
        $found.Sort([System.Comparison[OADUCDhcpOption]] { param($a, $b) $a.OptionId.CompareTo($b.OptionId) })
        return $found.ToArray()
    }

    # Creates a scope (its network, mask, range, name, description, state, lease duration and
    # exclusions). The scope written.
    [OADUCDhcpScope] NewScope([OADUCDhcpScope]$Scope) {
        if ($null -eq $Scope) { throw 'The scope is required.' }
        $this.AssertWritable('Scopes')
        $this.SaveScope($null, $Scope)
        $this.Audit('NewDhcpScope', $Scope.ScopeId, 'dhcpScope', $Scope.Name, @{ Range = "$($Scope.StartRange) - $($Scope.EndRange)"; SubnetMask = $Scope.SubnetMask })
        return $this.FindScope($Scope.ScopeId)
    }

    # Changes a scope: its name, description, state, range, exclusions and lease duration.
    [OADUCDhcpScope] SetScope([OADUCDhcpScope]$Old, [OADUCDhcpScope]$New) {
        if ($null -eq $Old -or $null -eq $New) { throw 'The scope and its change are required.' }
        $this.AssertWritable('Scopes')
        $this.SaveScope($Old, $New)
        $this.Audit('SetDhcpScope', $Old.ScopeId, 'dhcpScope', $New.Name, [OADUCDhcpServer]::ScopeChange($Old, $New))
        return $this.FindScope($Old.ScopeId)
    }

    # Deletes a scope with its reservations, leases and options.
    [void] RemoveScope([OADUCDhcpScope]$Scope) {
        if ($null -eq $Scope) { throw 'The scope is required.' }
        $this.AssertWritable('Scopes')
        $this.SaveScope($Scope, $null)
        $this.Audit('RemoveDhcpScope', $Scope.ScopeId, 'dhcpScope', $Scope.Name, @{})
    }

    # Adds a reservation ($Old $null), changes one, or deletes one ($New $null).
    [OADUCDhcpReservation] SetReservation([OADUCDhcpScope]$Scope, [OADUCDhcpReservation]$Old, [OADUCDhcpReservation]$New) {
        if ($null -eq $Scope -or ($null -eq $Old -and $null -eq $New)) { throw 'The scope and the reservation are required.' }
        $this.AssertWritable('Reservations')
        $this.SaveReservation($Scope, $Old, $New)
        $shown = if ($New) { $New } else { $Old }
        $action = if ($Old -and $New) { 'SetDhcpReservation' } elseif ($New) { 'AddDhcpReservation' } else { 'RemoveDhcpReservation' }
        $details = [ordered]@{ ScopeId = $Scope.ScopeId; IPAddress = $shown.IPAddress; ClientId = $shown.ClientId }
        if ($Old -and $New) { $details['Old'] = "$($Old.IPAddress) $($Old.ClientId) $($Old.Name)".TrimEnd() }
        $this.Audit($action, $shown.IPAddress, 'dhcpReservation', $shown.Name, $details)
        if (-not $New) { return $null }
        foreach ($each in $this.ReadReservations($Scope)) { if ($each.IPAddress -eq $New.IPAddress) { return $each } }
        return $null
    }

    # Deletes a lease: the address is free again (a reservation stays).
    [void] RemoveLease([OADUCDhcpScope]$Scope, [OADUCDhcpLease]$Lease) {
        if ($null -eq $Scope -or $null -eq $Lease) { throw 'The scope and the lease are required.' }
        $this.AssertWritable('Leases')
        $this.DeleteLease($Scope, $Lease)
        $this.Audit('RemoveDhcpLease', $Lease.IPAddress, 'dhcpLease', $Lease.HostName, [ordered]@{ ScopeId = $Scope.ScopeId; ClientId = $Lease.ClientId })
    }

    # Sets the value of an option ($Option.Value), or deletes it ($Option.Value empty, $Remove), at
    # its level (Server, Scope, Reservation).
    [void] SetOption([OADUCDhcpScope]$Scope, [OADUCDhcpOption]$Option, [bool]$Remove) {
        if ($null -eq $Option) { throw 'The option is required.' }
        if ($Option.Level -ne 'Server' -and $null -eq $Scope) { throw 'The scope of the option is required.' }
        $this.AssertWritable('Options')
        $this.SaveOption($Scope, $Option, $Remove)
        $target = switch ($Option.Level) { 'Server' { $this.Name } 'Scope' { $Scope.ScopeId } default { $Option.ReservationAddress } }
        $details = [ordered]@{ Level = $Option.Level; OptionId = $Option.OptionId }
        if (-not $Remove) { $details['Value'] = @($Option.Value) -join ', ' }
        $this.Audit($(if ($Remove) { 'RemoveDhcpOption' } else { 'SetDhcpOption' }), $target, 'dhcpOption', $Option.Name, $details)
    }

    # A change: refused when the server is read only or cannot change this part, then asked to the
    # add-ons of the domain.
    hidden [void] AssertWritable([string]$Part) {
        if ($this.IsReadOnly) { throw "The DHCP server $($this.Name) is read only ($($this.Source)): nothing is changed." }
        if ($Part -and $this.ReadOnlyParts -contains $Part) { throw "The DHCP server $($this.Name) cannot change its $($Part.ToLowerInvariant()) ($($this.Source))." }
        if ($this.Directory -is [OADUCLdapDirectory]) { Invoke-OADUCAddOnBeforeChange -Directory $this.Directory }
    }

    # A change written to the audit log of the domain; outside a domain, to the log of OADUC.
    hidden [void] Audit([string]$Action, [string]$Target, [string]$ObjectClass, [string]$ObjectName, [System.Collections.IDictionary]$Details) {
        $all = [ordered]@{ DhcpServer = $this.Name; DhcpKind = $this.Kind }
        foreach ($key in $Details.Keys) { $all[$key] = $Details[$key] }
        if ($this.Directory) {
            Write-OADUCAuditEntry -Directory $this.Directory -Action $Action -Target $Target -ObjectClass $ObjectClass -ObjectName $ObjectName -Details $all
        } else {
            Write-OADUCLogEntry -Level Information -Source 'DHCP' -Message "$Action of $Target on $($this.Name) ($($this.Kind)), outside a domain: not written to an audit log."
        }
    }

    # What changed in a scope, for the audit log.
    static [System.Collections.Specialized.OrderedDictionary] ScopeChange([OADUCDhcpScope]$Old, [OADUCDhcpScope]$New) {
        $changed = [ordered]@{}
        foreach ($name in 'Name', 'Description', 'State', 'StartRange', 'EndRange', 'LeaseDuration') {
            if ("$($Old.$name)" -cne "$($New.$name)") { $changed[$name] = "$($New.$name)" }
        }
        $oldExclusions = @($Old.Exclusions | ForEach-Object { "$_" }) -join ', '
        $newExclusions = @($New.Exclusions | ForEach-Object { "$_" }) -join ', '
        if ($oldExclusions -ne $newExclusions) { $changed['Exclusions'] = $newExclusions }
        return $changed
    }

    # Two IPv4 addresses in their order (by number, not by text).
    static [int] CompareAddress([string]$A, [string]$B) {
        return [OADUCDhcpServer]::AddressNumber($A).CompareTo([OADUCDhcpServer]::AddressNumber($B))
    }

    static [uint32] AddressNumber([string]$Address) {
        $parsed = $null
        if (-not [System.Net.IPAddress]::TryParse("$Address", [ref]$parsed) -or $parsed.AddressFamily -ne [System.Net.Sockets.AddressFamily]::InterNetwork) { return 0 }
        $bytes = $parsed.GetAddressBytes()
        return ([uint32]$bytes[0] -shl 24) -bor ([uint32]$bytes[1] -shl 16) -bor ([uint32]$bytes[2] -shl 8) -bor [uint32]$bytes[3]
    }

    # In memory: the scopes, reservations, leases and options of the description.
    hidden [OADUCDhcpScope[]] LoadScopes() { return [OADUCDhcpScope[]]@(Get-OADUCMemoryDhcpScope -DhcpServer $this) }
    hidden [OADUCDhcpReservation[]] LoadReservations([OADUCDhcpScope]$Scope) { return [OADUCDhcpReservation[]]@(Get-OADUCMemoryDhcpItem -DhcpServer $this -Scope $Scope -Kind Reservations) }
    hidden [OADUCDhcpLease[]] LoadLeases([OADUCDhcpScope]$Scope) { return [OADUCDhcpLease[]]@(Get-OADUCMemoryDhcpItem -DhcpServer $this -Scope $Scope -Kind Leases) }
    hidden [OADUCDhcpOption[]] LoadOptions([OADUCDhcpScope]$Scope, [string]$ReservationAddress) { return [OADUCDhcpOption[]]@(Get-OADUCMemoryDhcpOption -DhcpServer $this -Scope $Scope -ReservationAddress $ReservationAddress) }
    hidden [void] SaveScope([OADUCDhcpScope]$Old, [OADUCDhcpScope]$New) { Set-OADUCMemoryDhcpScope -DhcpServer $this -Old $Old -New $New }
    hidden [void] SaveReservation([OADUCDhcpScope]$Scope, [OADUCDhcpReservation]$Old, [OADUCDhcpReservation]$New) { Set-OADUCMemoryDhcpReservation -DhcpServer $this -Scope $Scope -Old $Old -New $New }
    hidden [void] DeleteLease([OADUCDhcpScope]$Scope, [OADUCDhcpLease]$Lease) { Remove-OADUCMemoryDhcpLease -DhcpServer $this -Scope $Scope -Lease $Lease }
    hidden [void] SaveOption([OADUCDhcpScope]$Scope, [OADUCDhcpOption]$Option, [bool]$Remove) { Set-OADUCMemoryDhcpOption -DhcpServer $this -Scope $Scope -Option $Option -Remove $Remove }

    [string] ToString() { return $this.Name }
}

# The DHCP server of Windows Server, over its RPC ([MS-DHCPM]): dhcpsapi.dll on Windows, the RPC
# client of Samba on Linux; the identity of the user (Kerberos).
class OADUCWindowsDhcpServer : OADUCDhcpServer {
    # Linux: the binding of the RPC client of Samba, instead of ncacn_ip_tcp:<Name>[seal]
    hidden [string]$RpcBinding

    OADUCWindowsDhcpServer([string]$Name) : base($Name) {
        $this.Kind = 'Windows'
        $this.Source = "DHCP server of Windows $Name (RPC)"
    }

    hidden [OADUCDhcpScope[]] LoadScopes() { return [OADUCDhcpScope[]]@(Get-OADUCWindowsDhcpScope -DhcpServer $this) }
    hidden [OADUCDhcpReservation[]] LoadReservations([OADUCDhcpScope]$Scope) { return [OADUCDhcpReservation[]]@(Get-OADUCWindowsDhcpReservation -DhcpServer $this -Scope $Scope) }
    hidden [OADUCDhcpLease[]] LoadLeases([OADUCDhcpScope]$Scope) { return [OADUCDhcpLease[]]@(Get-OADUCWindowsDhcpLease -DhcpServer $this -Scope $Scope) }
    hidden [OADUCDhcpOption[]] LoadOptions([OADUCDhcpScope]$Scope, [string]$ReservationAddress) { return [OADUCDhcpOption[]]@(Get-OADUCWindowsDhcpOption -DhcpServer $this -Scope $Scope -ReservationAddress $ReservationAddress) }
    hidden [void] SaveScope([OADUCDhcpScope]$Old, [OADUCDhcpScope]$New) { Set-OADUCWindowsDhcpScope -DhcpServer $this -Old $Old -New $New }
    hidden [void] SaveReservation([OADUCDhcpScope]$Scope, [OADUCDhcpReservation]$Old, [OADUCDhcpReservation]$New) { Set-OADUCWindowsDhcpReservation -DhcpServer $this -Scope $Scope -Old $Old -New $New }
    hidden [void] DeleteLease([OADUCDhcpScope]$Scope, [OADUCDhcpLease]$Lease) { Remove-OADUCWindowsDhcpLease -DhcpServer $this -Scope $Scope -Lease $Lease }
    hidden [void] SaveOption([OADUCDhcpScope]$Scope, [OADUCDhcpOption]$Option, [bool]$Remove) { Set-OADUCWindowsDhcpOption -DhcpServer $this -Scope $Scope -Option $Option -Remove $Remove }
}

# Kea, over the REST API of its control agent (or of the server itself, Kea 3): its configuration
# read (config-get), changed and written back (config-test, config-set, config-write), its leases
# with the hook lease_cmds.
class OADUCKeaDhcpServer : OADUCDhcpServer {
    # The address of the API: http://10.0.0.51:8000/
    [string]$Uri
    # The user and password of the API (basic authentication); none when it has none
    hidden [pscredential]$Credential
    # The configuration read last and its hash: a change made meanwhile by another is refused
    hidden [object]$Configuration
    hidden [string]$ConfigurationHash

    OADUCKeaDhcpServer([string]$Uri, [pscredential]$Credential) : base($Uri) {
        $this.Kind = 'Kea'
        $this.Uri = $Uri
        $this.Credential = $Credential
        $this.Source = "Kea $Uri (REST API)"
    }

    hidden [OADUCDhcpScope[]] LoadScopes() { return [OADUCDhcpScope[]]@(Get-OADUCKeaDhcpScope -DhcpServer $this) }
    hidden [OADUCDhcpReservation[]] LoadReservations([OADUCDhcpScope]$Scope) { return [OADUCDhcpReservation[]]@(Get-OADUCKeaDhcpReservation -DhcpServer $this -Scope $Scope) }
    hidden [OADUCDhcpLease[]] LoadLeases([OADUCDhcpScope]$Scope) { return [OADUCDhcpLease[]]@(Get-OADUCKeaDhcpLease -DhcpServer $this -Scope $Scope) }
    hidden [OADUCDhcpOption[]] LoadOptions([OADUCDhcpScope]$Scope, [string]$ReservationAddress) { return [OADUCDhcpOption[]]@(Get-OADUCKeaDhcpOption -DhcpServer $this -Scope $Scope -ReservationAddress $ReservationAddress) }
    hidden [void] SaveScope([OADUCDhcpScope]$Old, [OADUCDhcpScope]$New) { Set-OADUCKeaDhcpScope -DhcpServer $this -Old $Old -New $New }
    hidden [void] SaveReservation([OADUCDhcpScope]$Scope, [OADUCDhcpReservation]$Old, [OADUCDhcpReservation]$New) { Set-OADUCKeaDhcpReservation -DhcpServer $this -Scope $Scope -Old $Old -New $New }
    hidden [void] DeleteLease([OADUCDhcpScope]$Scope, [OADUCDhcpLease]$Lease) { Remove-OADUCKeaDhcpLease -DhcpServer $this -Scope $Scope -Lease $Lease }
    hidden [void] SaveOption([OADUCDhcpScope]$Scope, [OADUCDhcpOption]$Option, [bool]$Remove) { Set-OADUCKeaDhcpOption -DhcpServer $this -Scope $Scope -Option $Option -Remove $Remove }
}

# ISC dhcpd: its scopes and options read in dhcpd.conf, its leases in dhcpd.leases, its
# reservations (host objects) and leases changed over OMAPI with its key.
class OADUCIscDhcpServer : OADUCDhcpServer {
    # OMAPI: the host and port of the server (7911 by default)
    [string]$OmapiHost
    [int]$OmapiPort = 7911
    # The files read: dhcpd.conf and dhcpd.leases (a path of this computer or of a share)
    [string]$ConfigurationPath
    [string]$LeasesPath
    # The key of OMAPI: its name (UserName) and its secret in Base64 (Password)
    hidden [pscredential]$OmapiKey

    OADUCIscDhcpServer([string]$OmapiHost, [int]$OmapiPort, [pscredential]$OmapiKey, [string]$ConfigurationPath, [string]$LeasesPath) : base($OmapiHost) {
        $this.Kind = 'Isc'
        $this.OmapiHost = $OmapiHost
        if ($OmapiPort) { $this.OmapiPort = $OmapiPort }
        $this.OmapiKey = $OmapiKey
        $this.ConfigurationPath = $ConfigurationPath
        $this.LeasesPath = $LeasesPath
        $this.Source = "ISC dhcpd $OmapiHost (OMAPI, dhcpd.conf)"
        # dhcpd.conf is read, never written: its scopes and options change in the file.
        $this.ReadOnlyParts = [string[]]@('Scopes', 'Options')
    }

    hidden [OADUCDhcpScope[]] LoadScopes() { return [OADUCDhcpScope[]]@(Get-OADUCIscDhcpScope -DhcpServer $this) }
    hidden [OADUCDhcpReservation[]] LoadReservations([OADUCDhcpScope]$Scope) { return [OADUCDhcpReservation[]]@(Get-OADUCIscDhcpReservation -DhcpServer $this -Scope $Scope) }
    hidden [OADUCDhcpLease[]] LoadLeases([OADUCDhcpScope]$Scope) { return [OADUCDhcpLease[]]@(Get-OADUCIscDhcpLease -DhcpServer $this -Scope $Scope) }
    hidden [OADUCDhcpOption[]] LoadOptions([OADUCDhcpScope]$Scope, [string]$ReservationAddress) { return [OADUCDhcpOption[]]@(Get-OADUCIscDhcpOption -DhcpServer $this -Scope $Scope -ReservationAddress $ReservationAddress) }
    hidden [void] SaveReservation([OADUCDhcpScope]$Scope, [OADUCDhcpReservation]$Old, [OADUCDhcpReservation]$New) { Set-OADUCIscDhcpReservation -DhcpServer $this -Scope $Scope -Old $Old -New $New }
    hidden [void] DeleteLease([OADUCDhcpScope]$Scope, [OADUCDhcpLease]$Lease) { Remove-OADUCIscDhcpLease -DhcpServer $this -Scope $Scope -Lease $Lease }
}
