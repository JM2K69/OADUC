#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.5.0' }

# The DNS of a domain (OADUCDns.ps1, Get-OADUCDnsZone, Get-OADUCDnsRecord): the records and the
# properties of the zones as the domain controllers write them ([MS-DNSP] 2.3.2), decoded from
# values read on a Samba AD and a Windows Server domain controller; the zones and records of a
# directory in memory (the sample); over LDAP mocked (OADUC.Ldap.tests.ps1 reads those of the lab).
BeforeDiscovery {
    $ModuleManifest = Join-Path $PSScriptRoot '..' '..' 'OADUC' 'OADUC.psd1'
    Get-Module OADUC | Remove-Module -Force
    Import-Module $ModuleManifest -Force
}

InModuleScope -ModuleName OADUC {
    BeforeAll {
        $SamplePath = Join-Path $PSScriptRoot '..' '..' 'OADUC' 'Samples' 'Directory.sample.json'
        # Values of dnsRecord read on the labs (base64): Samba AD 4.22 (hardenbox.labo) and Windows
        # Server 2025 (powershell.labo).
        $Value = @{
            SambaA     = 'BAABAAXwAAABAAAAAAADhAAAAAAAAAAACgAAMw=='
            SambaSrv   = 'GwAhAAXwAAABAAAAAAADhAAAAAAAAAAAAAAAZABYEwMCZGMJaGFyZGVuYm94BGxhYm8A'
            SambaSoa   = 'RgAGAAXwAAABAAAAAAAOEAAAAAAAAAAAAAAAAQAAA4QAAAJYAAFRgAAADhATAwJkYwloYXJkZW5ib3gEbGFibwAbAwpob3N0bWFzdGVyCWhhcmRlbmJveARsYWJvAA=='
            SambaNs    = 'FQACAAWCAAABAAAAAAADhAAAAAAAAAAAEwMCZGMJaGFyZGVuYm94BGxhYm8A'
            SambaCname = 'FQAFAAXwAAABAAAAAAADhAAAAAAAAAAAEwMCZGMJaGFyZGVuYm94BGxhYm8A'
            WindowsA   = 'BAABAAXwAAAEAAAAAAACWAAAAACm8jgArBMAAQ=='
            WindowsSoa = 'SgAGAAXwAAAEAAAAAAAOEAAAAAAAAAAAAAAAAwAAA4QAAAJYAAFRgAAADhAWAwRhZGRzCnBvd2Vyc2hlbGwEbGFibwAcAwpob3N0bWFzdGVyCnBvd2Vyc2hlbGwEbGFibwA='
            WindowsPtr = 'FwAMAAXwAAAEAAAAAAAEsAAAAADV8jgAFQMDQ0xJCnBvd2Vyc2hlbGwEbGFibwA='
            WindowsSrv = 'HgAhAAXwAAAFAAAAAAACWAAAAACm8jgAAAAAZAGFFgMEYWRkcwpwb3dlcnNoZWxsBGxhYm8A'
        }
        function Get-TestRecord {
            param([string]$Name, [string]$Zone = 'hardenbox.labo', [string]$Node = 'dc')
            ConvertFrom-OADUCDnsRecordValue -Bytes ([Convert]::FromBase64String($Value[$Name])) -Zone $Zone -Name $Node
        }
        # A record of the header of [MS-DNSP] 2.3.2.2 and its data.
        function New-TestRecordValue {
            param([int]$Type, [byte[]]$Data, [uint32]$Ttl = 3600, [uint32]$Hours = 0)
            , [byte[]]([BitConverter]::GetBytes([uint16]$Data.Length) + [BitConverter]::GetBytes([uint16]$Type) + [byte[]](5, 0xF0, 0, 0) +
                [BitConverter]::GetBytes([uint32]7) + [byte[]]((($Ttl -shr 24) -band 0xFF), (($Ttl -shr 16) -band 0xFF), (($Ttl -shr 8) -band 0xFF), ($Ttl -band 0xFF)) +
                [byte[]](0, 0, 0, 0) + [BitConverter]::GetBytes($Hours) + $Data)
        }
    }

    Describe 'Records as the domain controllers write them' {
        It 'Decodes a host (A) of Samba AD: its address, its TTL in network order, static' {
            $Record = Get-TestRecord 'SambaA'
            $Record.Type | Should -Be 'A'
            $Record.Address | Should -Be '10.0.0.51'
            $Record.Data | Should -Be '10.0.0.51'
            $Record.TimeToLive | Should -Be 900
            $Record.Serial | Should -Be 1
            $Record.TimeStamp | Should -BeNullOrEmpty -Because 'a static record has no time stamp'
            $Record.HostName | Should -Be 'dc.hardenbox.labo'
        }

        It 'Decodes a host (A) of Windows refreshed by its computer: when, in hours since 1601' {
            $Record = Get-TestRecord 'WindowsA' -Zone 'powershell.labo' -Node '@'
            $Record.Address | Should -Be '172.19.0.1'
            $Record.TimeToLive | Should -Be 600
            $Record.TimeStamp | Should -Be ([datetime]::new(2026, 10, 5, 14, 0, 0, [DateTimeKind]::Utc))
            $Record.HostName | Should -Be 'powershell.labo' -Because '@ is the zone itself'
        }

        It 'Decodes a service (SRV): its priority, weight and port in network order, its host' {
            $Record = Get-TestRecord 'SambaSrv' -Node '_kerberos._tcp'
            $Record.Type | Should -Be 'SRV'
            @($Record.Priority, $Record.Weight, $Record.Port) | Should -Be @(0, 100, 88)
            $Record.Target | Should -Be 'dc.hardenbox.labo'
            $Record.Data | Should -Be '[0][100][88] dc.hardenbox.labo.'
            (Get-TestRecord 'WindowsSrv' -Zone 'powershell.labo' -Node '_ldap._tcp').Data | Should -Be '[0][100][389] adds.powershell.labo.'
        }

        It 'Decodes the start of authority (SOA): its serial, its intervals, its server and its mailbox' {
            $Record = Get-TestRecord 'SambaSoa' -Node '@'
            $Record.Type | Should -Be 'SOA'
            $Record.SerialNumber | Should -Be 1
            @($Record.Refresh, $Record.Retry, $Record.Expire, $Record.MinimumTimeToLive) | Should -Be @(900, 600, 86400, 3600)
            $Record.PrimaryServer | Should -Be 'dc.hardenbox.labo'
            $Record.ResponsiblePerson | Should -Be 'hostmaster.hardenbox.labo'
            $Record.Data | Should -Be '[1], dc.hardenbox.labo., hostmaster.hardenbox.labo.'
            (Get-TestRecord 'WindowsSoa' -Zone 'powershell.labo' -Node '@').Data | Should -Be '[3], adds.powershell.labo., hostmaster.powershell.labo.'
        }

        It 'Decodes a name server (NS), an alias (CNAME) and a pointer (PTR)' {
            (Get-TestRecord 'SambaNs' -Node '_msdcs').Data | Should -Be 'dc.hardenbox.labo.'
            $Alias = Get-TestRecord 'SambaCname' -Zone '_msdcs.hardenbox.labo' -Node '2d8a364e-610f-4ffe-81ac-02517d0a48af'
            $Alias.Type | Should -Be 'CNAME'
            $Alias.Target | Should -Be 'dc.hardenbox.labo'
            $Pointer = Get-TestRecord 'WindowsPtr' -Zone '0.19.172.in-addr.arpa' -Node '2'
            $Pointer.Type | Should -Be 'PTR'
            $Pointer.Data | Should -Be 'CLI.powershell.labo.'
            $Pointer.HostName | Should -Be '2.0.19.172.in-addr.arpa'
            $Pointer.TimeToLive | Should -Be 1200
        }

        It 'Decodes a mail exchanger (MX), a text (TXT) of several strings, an IPv6 host (AAAA), and another type as bytes' {
            $Name = [byte[]](17, 2, 4) + [System.Text.Encoding]::ASCII.GetBytes('mail') + [byte[]](7) + [System.Text.Encoding]::ASCII.GetBytes('contoso') + [byte[]](0)
            $Mx = ConvertFrom-OADUCDnsRecordValue -Bytes (New-TestRecordValue -Type 15 -Data ([byte[]](0, 10) + $Name)) -Zone 'contoso.com' -Name '@'
            $Mx.Preference | Should -Be 10
            $Mx.Data | Should -Be '[10] mail.contoso.'
            $Text = ConvertFrom-OADUCDnsRecordValue -Bytes (New-TestRecordValue -Type 16 -Data ([byte[]](3) + [System.Text.Encoding]::ASCII.GetBytes('v=1') + [byte[]](2) + [System.Text.Encoding]::ASCII.GetBytes('ok'))) -Zone 'contoso.com' -Name '@'
            $Text.Text | Should -Be @('v=1', 'ok')
            $Text.Data | Should -Be 'v=1 ok'
            $Six = ConvertFrom-OADUCDnsRecordValue -Bytes (New-TestRecordValue -Type 28 -Data ([System.Net.IPAddress]::Parse('fd00:10::10').GetAddressBytes())) -Zone 'contoso.com' -Name 'dc01'
            $Six.Address | Should -Be 'fd00:10::10'
            $Other = ConvertFrom-OADUCDnsRecordValue -Bytes (New-TestRecordValue -Type 99 -Data ([byte[]](1, 2, 0xAB))) -Zone 'contoso.com' -Name 'x'
            $Other.Type | Should -Be 'TYPE99'
            $Other.Data | Should -Be '01 02 AB'
        }

        It 'Leaves out the record of a deleted node, and says why a record cannot be read' {
            ConvertFrom-OADUCDnsRecordValue -Bytes (New-TestRecordValue -Type 0 -Data ([byte[]]::new(8))) -Zone 'contoso.com' -Name 'old' | Should -BeNullOrEmpty
            { ConvertFrom-OADUCDnsRecordValue -Bytes ([byte[]](1, 2, 3)) -Zone 'contoso.com' -Name 'x' } | Should -Throw '*cut short*'
            { ConvertFrom-OADUCDnsRecordValue -Bytes ([byte[]](New-TestRecordValue -Type 1 -Data ([byte[]](10, 0, 0, 1)))[0..25]) -Zone 'contoso.com' -Name 'x' } | Should -Throw '*cut short*'
        }
    }

    Describe 'Properties of the zones' {
        It 'Reads the type, the dynamic updates and the aging of a zone of <Lab>, the length of the name of a property ignored' -ForEach @(
            @{ Lab = 'Samba AD'; Properties = @('BAAAAAAAAAAAAAAAAQAAAAEAAAABAAAAAAAAAA==', 'AQAAAAAAAAAAAAAAAQAAAAIAAAACAAAAAA==', 'BAAAAAAAAAAAAAAAAQAAABAAAACoAAAAAAAAAA==', 'BAAAAAAAAAAAAAAAAQAAACAAAACoAAAAAAAAAA==', 'BAAAAAAAAAAAAAAAAQAAAEAAAAAAAAAAAAAAAA==') }
            @{ Lab = 'Windows'; Properties = @('BAAAAJ0BAAAAAAAAAQAAACAAAACoAAAAAAAAAA==', 'AQAAAKCsRxYAAAAAAQAAAAIAAAACAAAAAA==', 'BAAAAAAAAAAAAAAAAQAAAAEAAAABAAAAfwAAAA==', 'BAAAAAAAAAAAAAAAAQAAABAAAACoAAAAAAAAAA==', 'BAAAAAAAAAAAAAAAAQAAAEAAAAAAAAAAAAAAAA==') }
        ) {
            $Zone = [OADUCDnsZone]@{ Name = 'contoso.com' }
            Set-OADUCDnsZoneProperty -Zone $Zone -Property (ConvertFrom-OADUCDnsProperty -Value @($Properties | ForEach-Object { , [Convert]::FromBase64String($_) }))
            $Zone.ZoneType | Should -Be 'Primary'
            $Zone.DynamicUpdate | Should -Be 'Secure'
            $Zone.AgingEnabled | Should -BeFalse
            $Zone.NoRefreshInterval | Should -Be 168
            $Zone.RefreshInterval | Should -Be 168
        }

        It 'Reads the aging enabled, and the servers that may scavenge the zone' {
            $Property = @{
                0x40 = [BitConverter]::GetBytes([uint32]1); 0x10 = [BitConverter]::GetBytes([uint32]72); 0x20 = [BitConverter]::GetBytes([uint32]96)
                0x11 = [byte[]]([BitConverter]::GetBytes([uint32]2) + [byte[]](10, 0, 0, 10) + [byte[]](10, 0, 0, 11))
                0x02 = [byte[]](1)
            }
            $Zone = [OADUCDnsZone]@{ Name = 'contoso.com' }
            Set-OADUCDnsZoneProperty -Zone $Zone -Property $Property
            $Zone.AgingEnabled | Should -BeTrue
            @($Zone.NoRefreshInterval, $Zone.RefreshInterval) | Should -Be @(72, 96)
            $Zone.ScavengingServers | Should -Be @('10.0.0.10', '10.0.0.11')
            $Zone.DynamicUpdate | Should -Be 'NonsecureAndSecure'
        }

        It 'Tells a zone by its name: <Name> is <Kind>' -ForEach @(
            @{ Name = 'corp.contoso.com'; Kind = 'Forward' }, @{ Name = '0.10.in-addr.arpa'; Kind = 'Reverse' }, @{ Name = '8.b.d.0.1.0.0.2.ip6.arpa'; Kind = 'Reverse' }
            @{ Name = 'RootDNSServers'; Kind = 'RootHints' }, @{ Name = '..TrustAnchors'; Kind = 'TrustAnchors' }
        ) {
            Get-OADUCDnsZoneKind -Name $Name | Should -Be $Kind
        }
    }

    Describe 'DNS of a directory in memory' {
        It 'Gives the zones of the sample: the forward ones then the reverse ones, by name, where they are' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Zones = @(Get-OADUCDnsZone -Directory $Directory)
            @($Zones.Name) | Should -Be @('_msdcs.corp.contoso.com', 'corp.contoso.com', '0.10.in-addr.arpa')
            @($Zones.Kind) | Should -Be @('Forward', 'Forward', 'Reverse')
            @($Zones.Partition) | Should -Be @('Forest', 'Domain', 'Domain')
            $Zones[1].DistinguishedName | Should -Be 'DC=corp.contoso.com,CN=MicrosoftDNS,DC=DomainDnsZones,DC=corp,DC=contoso,DC=com'
            $Zones[1].AgingEnabled | Should -BeTrue
            $Zones[1].DynamicUpdate | Should -Be 'Secure'
            @(Get-OADUCDnsZone -Directory $Directory -Name '*.arpa').Name | Should -Be '0.10.in-addr.arpa'
            @(Get-OADUCDnsZone -Directory $Directory -All).Count | Should -Be 3 -Because 'the sample has no root hints'
        }

        It 'Gives the records of a zone: the zone itself first, its SOA then its NS, then by name; filtered by type and name' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Records = @(Get-OADUCDnsRecord -Directory $Directory -Zone 'corp.contoso.com')
            @($Records[0..2] | ForEach-Object { "$($_.Name) $($_.Type)" }) | Should -Be @('@ SOA', '@ NS', '@ NS')
            $Records[0].Data | Should -Be '[214], dc01.corp.contoso.com., hostmaster.corp.contoso.com.'
            @(Get-OADUCDnsRecord -Directory $Directory -Zone 'corp.contoso.com' -Type A -Name 'par-ws-*' | ForEach-Object { "$($_.HostName) $($_.Data) $($_.TimeStamp.ToString('yyyy-MM-dd'))" }) | Should -Be @(
                'par-ws-001.corp.contoso.com 10.0.1.101 2026-11-25', 'par-ws-002.corp.contoso.com 10.0.1.102 2026-10-28')
            (Get-OADUCDnsRecord -Directory $Directory -Zone 'corp.contoso.com' -Name 'intranet').Data | Should -Be 'fs01.corp.contoso.com.'
            (Get-OADUCDnsRecord -Directory $Directory -Zone 'corp.contoso.com' -Name 'dc01' -Type AAAA).Address | Should -Be 'fd00:10::10'
            (Get-OADUCDnsRecord -Directory $Directory -Zone 'corp.contoso.com' -Name 'fs01').TimeStamp | Should -BeNullOrEmpty -Because 'a static record'
            @(Get-OADUCDnsZone -Directory $Directory -Name '_msdcs.*' | Get-OADUCDnsRecord -Directory $Directory -Type SRV -Name '_ldap._tcp.dc').Data | Should -Be @('[0][100][389] dc01.corp.contoso.com.', '[0][100][389] dc02.corp.contoso.com.')
            (Get-OADUCDnsRecord -Directory $Directory -Zone '0.10.in-addr.arpa' -Name '20.0.0.10.in-addr.arpa').Data | Should -Be 'fs01.corp.contoso.com.' -Because 'a record by its full name'
        }

        It 'Says which zones there are when one is not found, and why a description is wrong' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            Get-OADUCDnsRecord -Directory $Directory -Zone 'nowhere.com' -ErrorVariable Missing -ErrorAction SilentlyContinue
            $Missing[0].Exception.Message | Should -Be "No DNS zone 'nowhere.com' in corp.contoso.com: _msdcs.corp.contoso.com, corp.contoso.com, 0.10.in-addr.arpa."
            $Path = Join-Path $TestDrive 'bad.json'
            Set-Content -LiteralPath $Path -Value '{ "domain": "contoso.com", "dns": { "zones": [ { "name": "contoso.com", "records": [ { "name": "www", "type": "A", "data": "fd00::1" } ] } ] } }'
            { Import-OADUCDirectory -Path $Path } | Should -Throw "*The DNS record www of contoso.com has the address 'fd00::1', not one of A.*"
            Set-Content -LiteralPath $Path -Value '{ "domain": "contoso.com", "dns": { "zones": [ { "name": "contoso.com", "records": [ { "name": "www", "type": "WKS" } ] } ] } }'
            { Import-OADUCDirectory -Path $Path } | Should -Throw "*of type 'WKS'*"
            Set-Content -LiteralPath $Path -Value '{ "domain": "contoso.com", "dns": { "zones": [ { "name": "contoso.com", "partition": "Site" } ] } }'
            { Import-OADUCDirectory -Path $Path } | Should -Throw '*partition Site: Domain, Forest or Legacy*'
            @((Import-OADUCDirectory -Path (Join-Path $PSScriptRoot 'OADUC.PasswordPolicy.sample.json')).GetDnsZones()).Count | Should -Be 0 -Because 'a description without DNS has no zone'
        }
    }

    Describe 'The folders of a zone, as the DNS Manager shows them' {
        It 'Shows a node of several labels in folders from the right, a node another one is below as a folder of its own' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Layout = Get-OADUCDnsFolderLayout -Record @($Directory.ReadDnsRecords(@($Directory.GetDnsZones() | Where-Object Name -EQ '_msdcs.corp.contoso.com')[0]))
            $Layout.Folders | Should -Be @('dc', '_tcp.dc', 'gc', '_tcp.gc', 'pdc', '_tcp.pdc') -Because 'each folder after its parent'
            $Gc = @($Layout.Placed | Where-Object { $_.Record.Name -eq 'gc' })[0]
            @($Gc.Folder, $Gc.Name) | Should -Be @('gc', '') -Because 'gc has nodes below it: its own record in its folder, as (same as parent folder)'
            $Ldap = @($Layout.Placed | Where-Object { $_.Record.Name -eq '_ldap._tcp.dc' })[0]
            @($Ldap.Folder, $Ldap.Name) | Should -Be @('_tcp.dc', '_ldap')
            $Apex = @($Layout.Placed | Where-Object { $_.Record.Name -eq '@' })[0]
            @($Apex.Folder, $Apex.Name) | Should -Be @('', '')
            Get-OADUCDnsParentFolder -Folder '_tcp.dc' | Should -Be 'dc'
            Get-OADUCDnsParentFolder -Folder 'dc' | Should -Be ''
        }
    }

    Describe 'DNS over LDAP' {
        BeforeAll {
            $Domain = 'DC=hardenbox,DC=labo'
            $Ldap = [OADUCLdapDirectory]::new('hardenbox.labo', $Domain, 'dc.hardenbox.labo', 'Samba')
        }

        It 'Reads the zones of the three partitions, those of the domain, of the forest and of Windows 2000; a partition missing left out' {
            Mock New-OADUCDirectoryConnection { [pscustomobject]@{} | Add-Member -MemberType ScriptMethod -Name Dispose -Value { } -PassThru }
            Mock Invoke-OADUCLdapSearch -ParameterFilter { $SearchBase -eq '' } { [pscustomobject]@{ DistinguishedName = ''; Attributes = @{ rootDomainNamingContext = @('DC=hardenbox,DC=labo') } } }
            Mock Invoke-OADUCLdapSearch -ParameterFilter { $SearchBase -eq 'DC=DomainDnsZones,DC=hardenbox,DC=labo' } {
                [pscustomobject]@{ DistinguishedName = 'DC=hardenbox.labo,CN=MicrosoftDNS,DC=DomainDnsZones,DC=hardenbox,DC=labo'; Attributes = @{ name = @('hardenbox.labo'); whenCreated = @('20261019080000.0Z'); dNSProperty = @(, [Convert]::FromBase64String('AQAAAAAAAAAAAAAAAQAAAAIAAAACAAAAAA==')) } }
                [pscustomobject]@{ DistinguishedName = 'DC=RootDNSServers,CN=MicrosoftDNS,DC=DomainDnsZones,DC=hardenbox,DC=labo'; Attributes = @{ name = @('RootDNSServers') } }
            }
            Mock Invoke-OADUCLdapSearch -ParameterFilter { $SearchBase -eq 'DC=ForestDnsZones,DC=hardenbox,DC=labo' } {
                [pscustomobject]@{ DistinguishedName = 'DC=_msdcs.hardenbox.labo,CN=MicrosoftDNS,DC=ForestDnsZones,DC=hardenbox,DC=labo'; Attributes = @{ name = @('_msdcs.hardenbox.labo') } }
            }
            Mock Invoke-OADUCLdapSearch -ParameterFilter { $SearchBase -eq 'CN=MicrosoftDNS,CN=System,DC=hardenbox,DC=labo' } { }
            $Zones = @($Ldap.GetDnsZones())
            @($Zones | ForEach-Object { "$($_.Name) $($_.Kind) $($_.Partition)" }) | Should -Be @('_msdcs.hardenbox.labo Forward Forest', 'hardenbox.labo Forward Domain', 'RootDNSServers RootHints Domain')
            $Zones[1].DynamicUpdate | Should -Be 'Secure'
            $Zones[1].WhenCreated | Should -Be ([datetime]::new(2026, 10, 19, 8, 0, 0, [DateTimeKind]::Utc))
            @($Ldap.GetDnsZones()).Count | Should -Be 3 -Because 'read once'
            Should -Invoke Invoke-OADUCLdapSearch -Times 1 -Exactly -ParameterFilter { $SearchBase -eq 'DC=DomainDnsZones,DC=hardenbox,DC=labo' -and $BinaryAttribute -contains 'dNSProperty' -and $AllowMissing }
        }

        It 'Reads the records of the nodes of a zone, a deleted node left out' {
            Mock New-OADUCDirectoryConnection { [pscustomobject]@{} | Add-Member -MemberType ScriptMethod -Name Dispose -Value { } -PassThru }
            $script:TestValue = $Value
            Mock Invoke-OADUCLdapSearch -ParameterFilter { $SearchBase -like 'DC=hardenbox.labo,*' } {
                [pscustomobject]@{ DistinguishedName = 'DC=dc,DC=hardenbox.labo,CN=MicrosoftDNS,DC=DomainDnsZones,DC=hardenbox,DC=labo'; Attributes = @{ name = @('dc'); dnsRecord = @(, [Convert]::FromBase64String($script:TestValue.SambaA)) } }
                [pscustomobject]@{ DistinguishedName = 'DC=@,DC=hardenbox.labo,CN=MicrosoftDNS,DC=DomainDnsZones,DC=hardenbox,DC=labo'; Attributes = @{ name = @('@'); dnsRecord = @([Convert]::FromBase64String($script:TestValue.SambaSoa), [Convert]::FromBase64String($script:TestValue.SambaNs)) } }
                [pscustomobject]@{ DistinguishedName = 'DC=gone,DC=hardenbox.labo,CN=MicrosoftDNS,DC=DomainDnsZones,DC=hardenbox,DC=labo'; Attributes = @{ name = @('gone'); dNSTombstoned = @('TRUE'); dnsRecord = @(, [Convert]::FromBase64String($script:TestValue.SambaA)) } }
            }
            $Zone = [OADUCDnsZone]@{ Name = 'hardenbox.labo'; DistinguishedName = 'DC=hardenbox.labo,CN=MicrosoftDNS,DC=DomainDnsZones,DC=hardenbox,DC=labo'; Kind = 'Forward'; Partition = 'Domain' }
            $Records = @($Ldap.ReadDnsRecords($Zone))
            @($Records | ForEach-Object { "$($_.Name) $($_.Type) $($_.Data)" }) | Should -Be @('@ SOA [1], dc.hardenbox.labo., hostmaster.hardenbox.labo.', '@ NS dc.hardenbox.labo.', 'dc A 10.0.0.51')
            $Records[2].NodeDistinguishedName | Should -Be 'DC=dc,DC=hardenbox.labo,CN=MicrosoftDNS,DC=DomainDnsZones,DC=hardenbox,DC=labo'
            Should -Invoke Invoke-OADUCLdapSearch -Times 1 -Exactly -ParameterFilter { $Scope -eq 'OneLevel' -and $BinaryAttribute -contains 'dnsRecord' }
        }
    }
}
