#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.5.0' }

# LAPS (OADUCLaps.ps1, ReadLapsPassword and SetLapsExpiration of the directory, Get-OADUCLapsPassword,
# Set-OADUCLapsPasswordExpiration): the LAPS of a computer read with it, its password read in
# memory on the sample and over LDAP mocked (Windows LAPS clear or encrypted, legacy LAPS), the
# audit log of the reads and of the expirations, never the password (OADUC.Ldap.tests.ps1 reads
# and changes a computer of the test OU of a real domain controller).
BeforeDiscovery {
    $ModuleManifest = Join-Path $PSScriptRoot '..' '..' 'OADUC' 'OADUC.psd1'
    Get-Module OADUC | Remove-Module -Force
    Import-Module $ModuleManifest -Force
}

InModuleScope -ModuleName OADUC {
    BeforeAll {
        $SamplePath = Join-Path $PSScriptRoot '..' '..' 'OADUC' 'Samples' 'Directory.sample.json'
        $Domain = 'DC=corp,DC=contoso,DC=com'
        $Workstations = "OU=Workstations,OU=Paris,OU=Sites,$Domain"
        # A binary search entry, as Invoke-OADUCLdapBinarySearch returns it.
        function New-BinaryEntry {
            param([string]$DistinguishedName, [hashtable]$Text = @{}, [hashtable]$Binary = @{})
            $values = @{}
            foreach ($name in $Text.Keys) { $values[$name] = @(foreach ($value in @($Text[$name])) { , [System.Text.Encoding]::UTF8.GetBytes([string]$value) }) }
            foreach ($name in $Binary.Keys) { $values[$name] = @(foreach ($value in @($Binary[$name])) { , [byte[]]$value }) }
            [pscustomobject]@{ DistinguishedName = $DistinguishedName; Values = $values }
        }
        # The JSON a Windows LAPS client writes in msLAPS-Password: "t" a hexadecimal FILETIME.
        function New-LapsJson {
            param([string]$Account, [datetime]$Updated, [string]$Password)
            ConvertTo-Json -Compress -InputObject ([ordered]@{ n = $Account; t = $Updated.ToFileTimeUtc().ToString('x'); p = $Password })
        }
        function ConvertTo-PlainText { param([securestring]$Secure) ConvertFrom-SecureString -SecureString $Secure -AsPlainText }
        # A connection that keeps the requests it is sent; a kind in $script:Refuse fails with its code.
        function New-TestConnection {
            [pscustomobject]@{} | Add-Member -MemberType ScriptMethod -Name Dispose -Value { } -PassThru |
                Add-Member -MemberType ScriptMethod -Name SendRequest -Value {
                    param($Request)
                    $Kind = $Request.GetType().Name -replace 'Request$', ''
                    $Changes = @(if ($Kind -eq 'Modify') { foreach ($Change in $Request.Modifications) { '{0} {1} {2}' -f $Change.Operation, $Change.Name, (@($Change.GetValues([string])) -join '|') } })
                    $script:Requests.Add([pscustomobject]@{ Kind = $Kind; DistinguishedName = $Request.DistinguishedName; Changes = $Changes })
                    if ($script:Refuse.ContainsKey($Kind)) {
                        $Problem = [System.Exception]::new('Refused')
                        $Problem | Add-Member -NotePropertyName Response -NotePropertyValue ([pscustomobject]@{ ResultCode = $script:Refuse[$Kind]; ErrorMessage = $script:Refuse[$Kind] })
                        throw $Problem
                    }
                } -PassThru
        }
    }

    Describe 'LAPS of a computer' {
        It 'Reads the kind and the expiration of its LAPS with the computer: Windows LAPS first' {
            $Expires = [datetime]::new(2026, 12, 18, 7, 45, 10, [DateTimeKind]::Utc)
            $Entry = [pscustomobject]@{ DistinguishedName = "CN=PC1,$Workstations"; Attributes = @{
                    objectClass = [string[]]@('top', 'person', 'organizationalPerson', 'user', 'computer'); name = [string[]]@('PC1')
                    'msLAPS-PasswordExpirationTime' = [string[]]@($Expires.ToFileTimeUtc()); 'ms-Mcs-AdmPwdExpirationTime' = [string[]]@('133000000000000000')
                }
            }
            $Computer = ConvertTo-OADUCDirectoryObject -Entry $Entry
            $Computer.LapsKind | Should -Be 'Windows'
            $Computer.LapsExpirationTime | Should -Be $Expires
            $Entry.Attributes.Remove('msLAPS-PasswordExpirationTime')
            (ConvertTo-OADUCDirectoryObject -Entry $Entry).LapsKind | Should -Be 'Legacy'
            $Entry.Attributes.Remove('ms-Mcs-AdmPwdExpirationTime')
            $None = ConvertTo-OADUCDirectoryObject -Entry $Entry
            $None.LapsKind | Should -BeNullOrEmpty
            $None.LapsExpirationTime | Should -BeNullOrEmpty
            $script:OADUCObjectAttribute | Should -Contain 'msLAPS-PasswordExpirationTime' -Because 'the expirations are read with the objects, not the passwords'
            $script:OADUCObjectAttribute | Should -Not -Contain 'msLAPS-Password'
        }

        It 'Reads the JSON of Windows LAPS: the account, the time of the update, the password' {
            $Updated = [datetime]::new(2026, 11, 18, 7, 45, 10, [DateTimeKind]::Utc)
            $Data = ConvertFrom-OADUCLapsPasswordJson -Text (New-LapsJson -Account 'Administrator' -Updated $Updated -Password 'Kq7#"x{y}')
            $Data.Account | Should -Be 'Administrator'
            $Data.Updated | Should -Be $Updated
            $Data.Password | Should -Be 'Kq7#"x{y}'
            { ConvertFrom-OADUCLapsPasswordJson -Text 'not json' } | Should -Throw '*not the JSON object a LAPS client writes*'
        }
    }

    Describe 'LAPS of a directory in memory' {
        BeforeEach { $Directory = Import-OADUCDirectory -Path $SamplePath }

        It 'Reads the LAPS of the schema and the password of each kind of the sample' {
            $Directory.GetLapsSchema() | Should -Be @('Windows', 'Legacy')
            $Clear = $Directory.ReadLapsPassword($Directory.FindObject('PAR-WS-001'))
            $Clear.Source | Should -Be 'WindowsLaps'
            $Clear.Account | Should -Be 'Administrator'
            ConvertTo-PlainText $Clear.Password | Should -Be 'Tq4#wR8!kM2@vZ6x'
            $Clear.PasswordUpdateTime | Should -Be ([datetime]::new(2026, 11, 18, 7, 45, 10, [DateTimeKind]::Utc))
            $Legacy = $Directory.ReadLapsPassword($Directory.FindObject('PAR-WS-002'))
            $Legacy.Source | Should -Be 'LegacyLaps'
            $Legacy.Account | Should -BeNullOrEmpty -Because 'the policy of legacy LAPS names the account'
            $Encrypted = $Directory.ReadLapsPassword($Directory.FindObject('FS01'))
            $Encrypted.IsEncrypted | Should -BeTrue
            $Encrypted.Password | Should -BeNullOrEmpty
            $Encrypted.HistoryCount | Should -Be 3
        }

        It 'Says why a computer has no LAPS password, and that only a computer has one' {
            { $Directory.ReadLapsPassword($Directory.FindObject('DC01')) } | Should -Throw '*No LAPS password of DC01 is read: the computer has none*'
            { $Directory.ReadLapsPassword($Directory.FindObject('amartin')) } | Should -Throw '*Alice Martin is not a computer*'
            $Bare = Import-OADUCDirectory -Path $SamplePath
            $Bare.LapsSchema = [string[]]@()
            { $Bare.ReadLapsPassword($Bare.FindObject('DC01')) } | Should -Throw '*the schema of corp.contoso.com has no LAPS*'
        }

        It 'Sets when a LAPS password expires; not for a computer without LAPS, nor in a directory read only' {
            $Computer = $Directory.FindObject('PAR-WS-001')
            $When = [datetime]::new(2026, 12, 1, 22, 0, 0, [DateTimeKind]::Utc)
            $Directory.SetLapsExpiration($Computer, $When) | Should -Be $When
            $Computer.LapsExpirationTime | Should -Be $When
            { $Directory.SetLapsExpiration($Directory.FindObject('DC01'), $When) } | Should -Throw '*DC01 has no LAPS password*'
            $Directory.IsReadOnly = $true
            { $Directory.SetLapsExpiration($Computer, [datetime]::UtcNow) } | Should -Throw '*read only*'
            $Computer.LapsExpirationTime | Should -Be $When
        }

        It 'Refuses a LAPS of another kind in a JSON description' {
            $Path = Join-Path $TestDrive 'laps.json'
            '{ "domain": "corp.contoso.com", "lapsSchema": [ "Other" ] }' | Set-Content -LiteralPath $Path
            { Import-OADUCDirectory -Path $Path } | Should -Throw '*the LAPS of the schema is of kind Other: Windows or Legacy*'
        }
    }

    Describe 'LAPS over LDAP' {
        BeforeEach {
            $Ldap = [OADUCLdapDirectory]::new('corp.contoso.com', $Domain, 'dc1.corp.contoso.com', 'Samba AD')
            $Ldap.Account = 'CORP\adm-t1'
            $Ldap.LapsSchema = [string[]]@('Windows')
            $script:Requests = [System.Collections.Generic.List[object]]::new()
            $script:Refuse = @{}
            $Computer = [OADUCComputer]@{ Name = 'PC1'; ObjectClass = 'computer'; SamAccountName = 'PC1$'; DistinguishedName = "CN=PC1,$Workstations"; LapsKind = 'Windows' }
            Mock New-OADUCDirectoryConnection { New-TestConnection }
            Mock Write-OADUCAuditEntry { }
            Mock Write-OADUCLogEntry { }
            Mock Invoke-OADUCAddOnBeforeChange { }
        }

        It 'Reads a clear Windows LAPS password, and says the read in the audit log, never the password' {
            $script:Updated = [datetime]::new(2026, 11, 18, 7, 45, 10, [DateTimeKind]::Utc)
            $Updated = $script:Updated
            Mock Invoke-OADUCLdapBinarySearch {
                New-BinaryEntry -DistinguishedName $SearchBase -Text @{ 'msLAPS-Password' = (New-LapsJson -Account 'Administrator' -Updated $script:Updated -Password 'Zr8!pQ3#'); 'msLAPS-PasswordExpirationTime' = '134101011100000000' }
            }
            $Read = $Ldap.ReadLapsPassword($Computer)
            $Read.Source | Should -Be 'WindowsLaps'
            ConvertTo-PlainText $Read.Password | Should -Be 'Zr8!pQ3#'
            $Read.PasswordUpdateTime | Should -Be $Updated
            $Read.ExpirationTime | Should -Not -BeNullOrEmpty
            Should -Invoke Invoke-OADUCLdapBinarySearch -Times 1 -Exactly -ParameterFilter { $Scope -eq 'Base' -and $Attribute -contains 'msLAPS-EncryptedPassword' -and $Attribute -contains 'ms-Mcs-AdmPwd' }
            Should -Invoke Write-OADUCAuditEntry -Times 1 -Exactly -ParameterFilter {
                $Action -eq 'ReadLapsPassword' -and $Target -eq "CN=PC1,$Workstations" -and $Details.Source -eq 'WindowsLaps' -and $Details.Account -eq 'Administrator' -and
                -not (@($Details.Values) -match 'Zr8!pQ3#')
            }
            Should -Invoke Invoke-OADUCAddOnBeforeChange -Times 0 -Exactly -Because 'a read is not a change'
        }

        It 'Reads an encrypted Windows LAPS password without its password, nor an audit entry; a legacy one' {
            Mock Invoke-OADUCLdapBinarySearch {
                New-BinaryEntry -DistinguishedName $SearchBase -Binary @{ 'msLAPS-EncryptedPassword' = @(, [byte[]](1..40)); 'msLAPS-EncryptedPasswordHistory' = [object[]]@([byte[]](1..8), [byte[]](2..9)) }
            }
            $Read = $Ldap.ReadLapsPassword($Computer)
            $Read.Source | Should -Be 'WindowsLapsEncrypted'
            $Read.IsEncrypted | Should -BeTrue
            $Read.EncryptedData.Length | Should -Be 40
            $Read.HistoryCount | Should -Be 2
            $Read.Password | Should -BeNullOrEmpty
            Should -Invoke Write-OADUCAuditEntry -Times 0 -Exactly
            Mock Invoke-OADUCLdapBinarySearch { New-BinaryEntry -DistinguishedName $SearchBase -Text @{ 'ms-Mcs-AdmPwd' = 'Lg5%aB'; 'ms-Mcs-AdmPwdExpirationTime' = '134101011100000000' } }
            $Legacy = $Ldap.ReadLapsPassword($Computer)
            $Legacy.Source | Should -Be 'LegacyLaps'
            ConvertTo-PlainText $Legacy.Password | Should -Be 'Lg5%aB'
            Should -Invoke Write-OADUCAuditEntry -Times 1 -Exactly -ParameterFilter { $Action -eq 'ReadLapsPassword' -and $Details.Source -eq 'LegacyLaps' }
        }

        It 'Says why no password is read: the account may not, or the schema has no LAPS' {
            Mock Invoke-OADUCLdapBinarySearch { New-BinaryEntry -DistinguishedName $SearchBase }
            { $Ldap.ReadLapsPassword($Computer) } | Should -Throw '*No LAPS password of PC1 is read: the computer has none, or the account CORP\adm-t1 may not read it (a confidential attribute).*'
            $Ldap.LapsSchema = [string[]]@()
            { $Ldap.ReadLapsPassword($Computer) } | Should -Throw '*the schema of corp.contoso.com has no LAPS (Windows LAPS: Update-LapsADSchema)*'
            Should -Invoke Write-OADUCAuditEntry -Times 0 -Exactly
        }

        It 'Reads the LAPS the schema has' {
            $Ldap.LapsSchema = $null
            Mock Invoke-OADUCLdapSearch -ParameterFilter { $SearchBase -eq '' } { [pscustomobject]@{ DistinguishedName = ''; Attributes = @{ schemaNamingContext = [string[]]@("CN=Schema,CN=Configuration,$Domain") } } }
            Mock Invoke-OADUCLdapSearch -ParameterFilter { $SearchBase -like 'CN=Schema,*' } {
                [pscustomobject]@{ DistinguishedName = "CN=ms-LAPS-PasswordExpirationTime,$SearchBase"; Attributes = @{ lDAPDisplayName = [string[]]@('msLAPS-PasswordExpirationTime') } }
            }
            $Ldap.GetLapsSchema() | Should -Be @('Windows')
            $Ldap.GetLapsSchema() | Should -Be @('Windows')
            Should -Invoke Invoke-OADUCLdapSearch -Times 1 -Exactly -ParameterFilter { $SearchBase -like 'CN=Schema,*' -and $Filter -like '*ms-Mcs-AdmPwdExpirationTime*' } -Because 'read once'
        }

        It 'Writes the expiration of the LAPS the computer has, and says it in the audit log' {
            $When = [datetime]::new(2026, 12, 1, 22, 0, 0, [DateTimeKind]::Utc)
            $null = $Ldap.SetLapsExpiration($Computer, $When)
            $script:Requests[0].Kind | Should -Be 'Modify'
            $script:Requests[0].Changes | Should -Be @("Replace msLAPS-PasswordExpirationTime $($When.ToFileTimeUtc())")
            Should -Invoke Invoke-OADUCAddOnBeforeChange -Times 1 -Exactly
            Should -Invoke Write-OADUCAuditEntry -Times 1 -Exactly -ParameterFilter { $Action -eq 'SetLapsPasswordExpiration' -and $Details.Kind -eq 'Windows' -and $Details.After -eq $When.ToString('o') }
            $Computer.LapsKind = 'Legacy'
            $null = $Ldap.SetLapsExpiration($Computer, $When)
            $script:Requests[1].Changes | Should -Be @("Replace ms-Mcs-AdmPwdExpirationTime $($When.ToFileTimeUtc())")
            $script:Refuse = @{ Modify = 'InsufficientAccessRights' }
            { $Ldap.SetLapsExpiration($Computer, $When) } | Should -Throw '*The LAPS expiration of PC1 was refused: the account CORP\adm-t1 has not the right to make it*'
            Should -Invoke Write-OADUCAuditEntry -Times 2 -Exactly
        }
    }

    Describe 'Commands' {
        BeforeEach { $Directory = Import-OADUCDirectory -Path $SamplePath }

        It 'Gives the LAPS passwords of the computers named or piped, as secure strings or as texts' {
            $All = @('PAR-WS-001', "CN=PAR-WS-002,$Workstations" | Get-OADUCLapsPassword -Directory $Directory)
            $All.Count | Should -Be 2
            $All[0].PSObject.TypeNames[0] | Should -Be 'OADUC.LapsPassword'
            $All[0].Password | Should -BeOfType ([securestring])
            (Get-OADUCLapsPassword -Directory $Directory -Identity PAR-WS-001 -AsPlainText).Password | Should -Be 'Tq4#wR8!kM2@vZ6x'
            @(Get-OADUCObject -Directory $Directory -Container $Workstations -Type Computer | Get-OADUCLapsPassword -Directory $Directory).Source | Should -Be @('WindowsLaps', 'LegacyLaps')
            $Encrypted = Get-OADUCLapsPassword -Directory $Directory -Identity FS01 -WarningVariable Said -WarningAction SilentlyContinue
            $Encrypted.IsEncrypted | Should -BeTrue
            "$Said" | Should -BeLike '*FS01 is encrypted*'
            Get-OADUCLapsPassword -Directory $Directory -Identity DC01 -ErrorVariable Problem -ErrorAction SilentlyContinue
            "$Problem" | Should -BeLike '*No LAPS password of DC01*'
        }

        It 'Expires LAPS passwords now or when asked, only what -WhatIf does not stop' {
            $Before = (Get-OADUCObject -Directory $Directory -Container $Workstations -Type Computer | Where-Object Name -EQ 'PAR-WS-001').LapsExpirationTime
            Set-OADUCLapsPasswordExpiration -Directory $Directory -Identity PAR-WS-001 -WhatIf
            $Directory.FindObject('PAR-WS-001').LapsExpirationTime | Should -Be $Before
            $Start = [datetime]::UtcNow.AddSeconds(-1)
            $Changed = Set-OADUCLapsPasswordExpiration -Directory $Directory -Identity PAR-WS-001 -PassThru
            $Changed.Name | Should -Be 'PAR-WS-001'
            $Changed.LapsExpirationTime | Should -BeGreaterOrEqual $Start
            $When = [datetime]::new(2027, 1, 5, 21, 0, 0, [DateTimeKind]::Utc)
            'PAR-WS-002' | Set-OADUCLapsPasswordExpiration -Directory $Directory -WhenEffective $When
            $Directory.FindObject('PAR-WS-002').LapsExpirationTime | Should -Be $When
            Set-OADUCLapsPasswordExpiration -Directory $Directory -Identity DC01 -ErrorVariable Problem -ErrorAction SilentlyContinue
            "$Problem" | Should -BeLike '*DC01 has no LAPS password*'
        }
    }
}
