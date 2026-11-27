<#
    The DNS zones integrated in Active Directory created, changed and deleted over LDAP, as the DNS
    Manager does: a zone is a dnsZone object of its partition with its properties (dNSProperty:
    its type, its dynamic updates, its aging, [MS-DNSP] 2.3.2.1) and the node @ of its start of
    authority (SOA) and name server (NS); deleted with its nodes. The DNS servers of the domain
    controllers find a new zone, or forget a deleted one, when they read the directory again. In
    memory, the zones of the directory. Each change is asked first to the add-ons, then written to
    the audit log.
#>

# The identifiers of the properties of a zone ([MS-DNSP] 2.3.2.1.1) OADUC writes.
$script:OADUCDnsPropertyId = [ordered]@{ ZoneType = 0x01; AllowUpdate = 0x02; SecureTime = 0x08; NoRefreshInterval = 0x10; AgingEnabledTime = 0x12; RefreshInterval = 0x20; AgingState = 0x40 }

# A property of a zone as a value of dNSProperty: the length of its data, of its name (1, not used),
# its flag (0), its version (1), its identifier, its data, its name (a zero).
function ConvertTo-OADUCDnsPropertyValue {
    [CmdletBinding()]
    [OutputType([byte[]])]
    param([Parameter(Mandatory)] [int]$Id, [Parameter(Mandatory)] [AllowEmptyCollection()] [byte[]]$Data)

    , [byte[]]([BitConverter]::GetBytes([uint32]$Data.Length) + [BitConverter]::GetBytes([uint32]1) + [BitConverter]::GetBytes([uint32]0) +
        [BitConverter]::GetBytes([uint32]1) + [BitConverter]::GetBytes([uint32]$Id) + $Data + [byte[]](0))
}

# The properties of a zone OADUC writes, by identifier: its type (primary), its dynamic updates,
# its aging and its intervals (hours).
function Get-OADUCDnsZonePropertyData {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([Parameter(Mandatory)] [OADUCDnsZone]$Zone, [uint32]$AgingEnabledTime = 0)

    @{
        $script:OADUCDnsPropertyId.ZoneType = [BitConverter]::GetBytes([uint32]1)
        $script:OADUCDnsPropertyId.AllowUpdate = [byte[]]@([byte]@('None', 'NonsecureAndSecure', 'Secure').IndexOf($Zone.DynamicUpdate))
        $script:OADUCDnsPropertyId.SecureTime = [byte[]]::new(8)
        $script:OADUCDnsPropertyId.NoRefreshInterval = [BitConverter]::GetBytes([uint32]$Zone.NoRefreshInterval)
        $script:OADUCDnsPropertyId.AgingEnabledTime = [BitConverter]::GetBytes($AgingEnabledTime)
        $script:OADUCDnsPropertyId.RefreshInterval = [BitConverter]::GetBytes([uint32]$Zone.RefreshInterval)
        $script:OADUCDnsPropertyId.AgingState = [BitConverter]::GetBytes([uint32][bool]$Zone.AgingEnabled)
    }
}

# The name of the reverse zone of a network: 2.0.10.in-addr.arpa for 10.0.2.0/24 (8, 16 or 24 bits);
# the nibbles of an IPv6 prefix (a multiple of 4 bits) in ip6.arpa.
function Get-OADUCDnsReverseZoneName {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [string]$NetworkId)

    $parts = $NetworkId.Trim() -split '/'
    $address = $null
    if (-not [System.Net.IPAddress]::TryParse($parts[0], [ref]$address)) { throw "'$NetworkId' is not a network: 10.0.2.0/24, fd00:10::/64." }
    $v4 = $address.AddressFamily -eq [System.Net.Sockets.AddressFamily]::InterNetwork
    $bits = if ($parts.Count -gt 1) { [int]$parts[1] } elseif ($v4) { 24 } else { 64 }
    if ($v4) {
        if ($bits -notin 8, 16, 24) { throw "The network $NetworkId of a reverse zone has 8, 16 or 24 bits." }
        $octets = @($address.GetAddressBytes()[0..($bits / 8 - 1)])
        [array]::Reverse($octets)
        return (($octets | ForEach-Object { "$_" }) -join '.') + '.in-addr.arpa'
    }
    if ($bits % 4 -or $bits -lt 4 -or $bits -gt 124) { throw "The prefix $NetworkId of a reverse zone has a multiple of 4 bits." }
    $nibbles = foreach ($byte in $address.GetAddressBytes()) { '{0:x}' -f ($byte -shr 4); '{0:x}' -f ($byte -band 0xF) }
    $nibbles = @($nibbles[0..($bits / 4 - 1)])
    [array]::Reverse($nibbles)
    ($nibbles -join '.') + '.ip6.arpa'
}

# The start of authority (SOA) and the name server (NS) of a new zone: the domain controller as its
# primary server, hostmaster.<zone> as its mailbox.
function New-OADUCDnsZoneApex {
    [CmdletBinding()]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Objects in memory, made.')]
    [OutputType([OADUCDnsRecord])]
    param([Parameter(Mandatory)] [OADUCDnsZone]$Zone, [Parameter(Mandatory)] [string]$PrimaryServer)

    $soa = [OADUCDnsRecord]@{
        Zone = $Zone.Name; Name = '@'; HostName = $Zone.Name; Type = 'SOA'; TimeToLive = 3600; Serial = 1; SerialNumber = 1; Refresh = 900; Retry = 600; Expire = 86400
        MinimumTimeToLive = 3600; PrimaryServer = $PrimaryServer.TrimEnd('.'); ResponsiblePerson = "hostmaster.$($Zone.Name)"
    }
    $soa.Data = Format-OADUCDnsRecordData -Record $soa
    $ns = [OADUCDnsRecord]@{ Zone = $Zone.Name; Name = '@'; HostName = $Zone.Name; Type = 'NS'; TimeToLive = 3600; Serial = 1; Target = $PrimaryServer.TrimEnd('.') }
    $ns.Data = Format-OADUCDnsRecordData -Record $ns
    $soa
    $ns
}

# The primary server of a new zone: the domain controller read; in memory, that of the zones there.
function Get-OADUCDnsPrimaryServer {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [OADUCDirectory]$Directory)

    if ($Directory -is [OADUCLdapDirectory]) { return $Directory.Server }
    $found = @($Directory.GetDnsZones() | ForEach-Object { @($Directory.ReadDnsRecords($_) | Where-Object Type -EQ 'SOA')[0].PrimaryServer } | Where-Object { $_ })[0]
    if ($found) { $found } else { "dc.$($Directory.DomainName)" }
}
# The zones the domain needs to work, never deleted without -Force: the one of the domain, and
# _msdcs of the forest.
function Test-OADUCDnsCriticalZone {
    [CmdletBinding()]
    [OutputType([bool])]
    param([Parameter(Mandatory)] [OADUCDirectory]$Directory, [Parameter(Mandatory)] [OADUCDnsZone]$Zone)

    [string]::Equals($Zone.Name, $Directory.DomainName, [System.StringComparison]::OrdinalIgnoreCase) -or $Zone.Name -like '_msdcs.*'
}

# The changes of the properties of a zone OADUC knows: DynamicUpdate, AgingEnabled,
# NoRefreshInterval, RefreshInterval (hours), and those of its SOA: PrimaryServer,
# ResponsiblePerson, Refresh, Retry, Expire, MinimumTimeToLive (seconds).
$script:OADUCDnsZoneSetting = @('DynamicUpdate', 'AgingEnabled', 'NoRefreshInterval', 'RefreshInterval')
$script:OADUCDnsSoaSetting = @('PrimaryServer', 'ResponsiblePerson', 'Refresh', 'Retry', 'Expire', 'MinimumTimeToLive')

# Why the changes of a zone are wrong; nothing when they are right.
function Test-OADUCDnsZoneChange {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [hashtable]$Change)

    foreach ($key in $Change.Keys) { if ($key -notin @($script:OADUCDnsZoneSetting) + @($script:OADUCDnsSoaSetting)) { "'$key' is not a setting of a zone." } }
    if ($Change.ContainsKey('DynamicUpdate') -and $Change.DynamicUpdate -notin 'None', 'NonsecureAndSecure', 'Secure') { "The dynamic updates are None, NonsecureAndSecure or Secure, not $($Change.DynamicUpdate)." }
    foreach ($key in 'NoRefreshInterval', 'RefreshInterval') { if ($Change.ContainsKey($key) -and ([int]$Change[$key] -lt 1 -or [int]$Change[$key] -gt 8760)) { "The $key is from 1 to 8760 hours, not $($Change[$key])." } }
    foreach ($key in 'Refresh', 'Retry', 'Expire', 'MinimumTimeToLive') { if ($Change.ContainsKey($key) -and ([long]$Change[$key] -lt 0 -or [long]$Change[$key] -gt 2147483647)) { "The $key is from 0 to 2147483647 seconds, not $($Change[$key])." } }
    foreach ($key in 'PrimaryServer', 'ResponsiblePerson') { if ($Change.ContainsKey($key) -and -not "$($Change[$key])".Trim().TrimEnd('.')) { "The $key is a full name." } }
}

# A zone of a directory in memory created, changed or deleted.
function Set-OADUCMemoryDnsZone {
    [CmdletBinding()]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Private: the commands that call it support -WhatIf.')]
    [OutputType([OADUCDnsZone])]
    param([Parameter(Mandatory)] [OADUCDirectory]$Directory, [Parameter(Mandatory)] [OADUCDnsZone]$Zone, [Parameter(Mandatory)] [ValidateSet('New', 'Set', 'Remove')] [string]$Change, [hashtable]$Setting = @{}, [string]$PrimaryServer)

    if ($null -eq $Directory.DnsRecordData) { $Directory.DnsRecordData = @{} }
    $zones = [System.Collections.Generic.List[OADUCDnsZone]]::new()
    foreach ($each in @($Directory.GetDnsZones())) { $zones.Add($each) }
    $found = @($zones | Where-Object { [string]::Equals($_.Name, $Zone.Name, [System.StringComparison]::OrdinalIgnoreCase) })[0]
    switch ($Change) {
        'New' {
            if ($found) { throw "The zone $($Zone.Name) is there already ($($found.DistinguishedName))." }
            $partitions = Get-OADUCDnsPartitionName -DomainDistinguishedName $Directory.Domain.DistinguishedName -ForestDistinguishedName $Directory.Domain.DistinguishedName
            $Zone.DistinguishedName = "DC=$([OADUCDirectory]::EscapeRdnValue($Zone.Name)),CN=MicrosoftDNS,$($partitions[$Zone.Partition])"
            $Zone.WhenCreated = [datetime]::UtcNow
            $zones.Add($Zone)
            $records = [System.Collections.Generic.List[OADUCDnsRecord]]::new()
            foreach ($record in @(New-OADUCDnsZoneApex -Zone $Zone -PrimaryServer $PrimaryServer)) { $record.NodeDistinguishedName = "DC=@,$($Zone.DistinguishedName)"; $records.Add($record) }
            $Directory.DnsRecordData[$Zone.Name] = $records
            $result = $Zone
        }
        'Set' {
            if (-not $found) { throw "The zone $($Zone.Name) is no longer in $($Directory.DomainName)." }
            foreach ($key in $script:OADUCDnsZoneSetting) { if ($Setting.ContainsKey($key)) { $found.$key = $Setting[$key] } }
            $soaChange = @($Setting.Keys | Where-Object { $_ -in $script:OADUCDnsSoaSetting })
            $soa = @(Read-OADUCMemoryDnsRecord -Directory $Directory -Zone $found | Where-Object Type -EQ 'SOA')[0]
            if ($soa) {
                foreach ($key in $soaChange) { $soa.$key = $(if ($key -in 'PrimaryServer', 'ResponsiblePerson') { "$($Setting[$key])".Trim().TrimEnd('.') } else { [int]$Setting[$key] }) }
                $soa.SerialNumber = [uint32]($soa.SerialNumber + 1)
                $soa.Data = Format-OADUCDnsRecordData -Record $soa
            }
            $result = $found
        }
        'Remove' {
            if (-not $found) { throw "The zone $($Zone.Name) is no longer in $($Directory.DomainName)." }
            $null = $zones.Remove($found)
            $null = $Directory.DnsRecordData.Remove($found.Name)
            $result = $null
        }
    }
    # The objects of its permissions made for the zone deleted, or of a zone of the same name before, forgotten.
    if ($Change -ne 'Set' -and $Directory.DnsSecurityItems) {
        $suffix = $Zone.DistinguishedName.ToLowerInvariant()
        foreach ($key in @($Directory.DnsSecurityItems.Keys)) { if ($key -eq $suffix -or $key.EndsWith(",$suffix")) { $Directory.DnsSecurityItems.Remove($key) } }
    }
    $Directory.DnsZones = [OADUCDnsZone[]]@($zones | Sort-Object @{ Expression = { @('Forward', 'Reverse', 'RootHints', 'TrustAnchors').IndexOf($_.Kind) } }, Name)
    $result
}

# A zone over LDAP created (the dnsZone object and its node @), changed (its dNSProperty, its SOA)
# or deleted (with its nodes); then the audit log. The zones of the directory read again.
function Set-OADUCLdapDnsZone {
    [CmdletBinding()]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Private: the commands that call it support -WhatIf.')]
    [OutputType([OADUCDnsZone])]
    param([Parameter(Mandatory)] [OADUCLdapDirectory]$Directory, [Parameter(Mandatory)] [OADUCDnsZone]$Zone, [Parameter(Mandatory)] [ValidateSet('New', 'Set', 'Remove')] [string]$Change, [hashtable]$Setting = @{}, [string]$PrimaryServer)

    $connection = New-OADUCDirectoryConnection -Directory $Directory
    $what = "The zone $($Zone.Name)"
    try {
        switch ($Change) {
            'New' {
                $root = Invoke-OADUCLdapSearch -Connection $connection -SearchBase '' -Scope Base -Attribute 'rootDomainNamingContext'
                $forest = Get-OADUCLdapValue -Entry $root -Name 'rootDomainNamingContext'
                if (-not $forest) { $forest = $Directory.Domain.DistinguishedName }
                $partitions = Get-OADUCDnsPartitionName -DomainDistinguishedName $Directory.Domain.DistinguishedName -ForestDistinguishedName $forest
                foreach ($partition in $partitions.Values) {
                    if (Invoke-OADUCLdapSearch -Connection $connection -SearchBase "DC=$([OADUCDirectory]::EscapeRdnValue($Zone.Name)),CN=MicrosoftDNS,$partition" -Scope Base -Attribute 'name' -AllowMissing) {
                        throw "The zone $($Zone.Name) is there already (in $partition)."
                    }
                }
                $Zone.DistinguishedName = "DC=$([OADUCDirectory]::EscapeRdnValue($Zone.Name)),CN=MicrosoftDNS,$($partitions[$Zone.Partition])"
                $properties = Get-OADUCDnsZonePropertyData -Zone $Zone
                $values = [object[]]@(foreach ($id in ($properties.Keys | Sort-Object)) { , [byte[]](ConvertTo-OADUCDnsPropertyValue -Id $id -Data $properties[$id]) })
                # A DirectoryAttribute is a collection: added one by one, never through an array of the pipeline.
                $request = [System.DirectoryServices.Protocols.AddRequest]::new($Zone.DistinguishedName, 'dnsZone')
                [void]$request.Attributes.Add([System.DirectoryServices.Protocols.DirectoryAttribute]::new('dNSProperty', [object[]]$values))
                [void]$connection.SendRequest($request)
                $apex = @(foreach ($record in @(New-OADUCDnsZoneApex -Zone $Zone -PrimaryServer $PrimaryServer)) { , [byte[]](ConvertTo-OADUCDnsRecordValue -Record $record) })
                $request = [System.DirectoryServices.Protocols.AddRequest]::new("DC=@,$($Zone.DistinguishedName)", 'dnsNode')
                [void]$request.Attributes.Add([System.DirectoryServices.Protocols.DirectoryAttribute]::new('dnsRecord', [object[]]$apex))
                [void]$connection.SendRequest($request)
                $Zone.WhenCreated = [datetime]::UtcNow
            }
            'Set' {
                $zoneSettings = @($Setting.Keys | Where-Object { $_ -in $script:OADUCDnsZoneSetting })
                if ($zoneSettings.Count) {
                    $entry = Invoke-OADUCLdapSearch -Connection $connection -SearchBase $Zone.DistinguishedName -Scope Base -Attribute 'dNSProperty' -BinaryAttribute 'dNSProperty'
                    $current = ConvertFrom-OADUCDnsProperty -Value @($entry.Attributes['dNSProperty'])
                    $changed = [OADUCDnsZone]@{ Name = $Zone.Name; DynamicUpdate = $Zone.DynamicUpdate; AgingEnabled = $Zone.AgingEnabled; NoRefreshInterval = $Zone.NoRefreshInterval; RefreshInterval = $Zone.RefreshInterval }
                    foreach ($key in $zoneSettings) { $changed.$key = $Setting[$key] }
                    $enabled = if ($Setting.ContainsKey('AgingEnabled') -and $Setting.AgingEnabled -and -not $Zone.AgingEnabled) {
                        [uint32][Math]::Floor(([datetime]::UtcNow - [datetime]::new(1601, 1, 1, 0, 0, 0, [DateTimeKind]::Utc)).TotalHours)
                    } elseif ($current.ContainsKey(0x12) -and $current[0x12].Length -ge 4) { [BitConverter]::ToUInt32($current[0x12], 0) } else { [uint32]0 }
                    $written = Get-OADUCDnsZonePropertyData -Zone $changed -AgingEnabledTime $enabled
                    # The properties OADUC does not write kept as they are.
                    foreach ($id in $current.Keys) { if (-not $written.ContainsKey($id)) { $written[$id] = $current[$id] } }
                    $request = [System.DirectoryServices.Protocols.ModifyRequest]::new($Zone.DistinguishedName)
                    $modification = [System.DirectoryServices.Protocols.DirectoryAttributeModification]@{ Name = 'dNSProperty'; Operation = 'Replace' }
                    foreach ($id in ($written.Keys | Sort-Object)) { [void]$modification.Add([byte[]](ConvertTo-OADUCDnsPropertyValue -Id $id -Data $written[$id])) }
                    [void]$request.Modifications.Add($modification)
                    [void]$connection.SendRequest($request)
                    foreach ($key in $zoneSettings) { $Zone.$key = $Setting[$key] }
                }
                $soaSettings = @{}
                foreach ($key in @($Setting.Keys | Where-Object { $_ -in $script:OADUCDnsSoaSetting })) { $soaSettings[$key] = $Setting[$key] }
                $null = Step-OADUCLdapDnsSerial -Connection $connection -Zone $Zone -Setting $soaSettings
            }
            'Remove' {
                $request = [System.DirectoryServices.Protocols.DeleteRequest]::new($Zone.DistinguishedName)
                [void]$request.Controls.Add([System.DirectoryServices.Protocols.TreeDeleteControl]::new())
                [void]$connection.SendRequest($request)
            }
        }
    } catch {
        Write-OADUCLogEntry -Level Error -Source 'LDAP' -Message "$what cannot be $(@{ New = 'created'; Set = 'changed'; Remove = 'deleted' }[$Change]) on $($Directory.Server)." -ErrorRecord $_
        $base = $_.Exception.GetBaseException()
        if ($base.PSObject.Properties['Response'] -and $base.Response) { throw (Get-OADUCLdapChangeErrorMessage -ErrorRecord $_ -Change $what -Directory $Directory) }
        throw
    } finally {
        $connection.Dispose()
    }
    $details = [ordered]@{ Zone = $Zone.Name; Partition = $Zone.Partition }
    if ($Change -eq 'New') { $details.DynamicUpdate = $Zone.DynamicUpdate; $details.PrimaryServer = $PrimaryServer }
    foreach ($key in $Setting.Keys) { $details[$key] = $Setting[$key] }
    Write-OADUCAuditEntry -Directory $Directory -Action "$($Change)DnsZone" -Target $Zone.DistinguishedName -ObjectClass 'dnsZone' -ObjectName $Zone.Name -Details $details
    $Directory.DnsZones = $null
    if ($Change -ne 'Remove') { $Zone }
}
