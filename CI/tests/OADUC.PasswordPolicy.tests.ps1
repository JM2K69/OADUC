#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.5.0' }

# The password policies of a domain (OADUCPasswordPolicy.ps1, the model of HGPM): the values of the
# directory, the PSO that applies to an account and why, the checks of the settings of a PSO, the
# policies of a directory in memory and over LDAP, read and changed (mocked here; OADUC.Ldap.tests.ps1
# reads and changes a real domain controller), and the commands; on the accounts and the PSOs of the
# tests of HGPM (OADUC.PasswordPolicy.sample.json).
BeforeDiscovery {
    $ModuleManifest = Join-Path $PSScriptRoot '..' '..' 'OADUC' 'OADUC.psd1'
    Get-Module OADUC | Remove-Module -Force
    Import-Module $ModuleManifest -Force
}

InModuleScope -ModuleName OADUC {
    BeforeAll {
        $SamplePath = Join-Path $PSScriptRoot 'OADUC.PasswordPolicy.sample.json'
        $DirectorySample = Join-Path $PSScriptRoot '..' '..' 'OADUC' 'Samples' 'Directory.sample.json'
        # A binary search entry, as Invoke-OADUCLdapBinarySearch returns it.
        function New-BinaryEntry {
            param([string]$DistinguishedName, [hashtable]$Text, [hashtable]$Binary = @{})
            $values = @{}
            foreach ($name in $Text.Keys) { $values[$name] = @(foreach ($value in @($Text[$name])) { , [System.Text.Encoding]::UTF8.GetBytes([string]$value) }) }
            foreach ($name in $Binary.Keys) { $values[$name] = @(, [byte[]]$Binary[$name]) }
            [pscustomobject]@{ DistinguishedName = $DistinguishedName; Values = $values }
        }
        function New-TestStore {
            New-OADUCMemoryPasswordPolicyStore -Directory (Import-OADUCDirectory -Path $SamplePath)
        }
        # A connection to a domain controller that keeps the requests it is sent: their kind, the
        # values added, the changes ("Add name value"), the new name; one of a kind in $script:Refuse
        # fails with its result code.
        function New-TestConnection {
            [pscustomobject]@{} | Add-Member -MemberType ScriptMethod -Name Dispose -Value { } -PassThru |
                Add-Member -MemberType ScriptMethod -Name SendRequest -Value {
                    param($Request)
                    $Kind = $Request.GetType().Name -replace 'Request$', ''
                    $Values = [ordered]@{}
                    if ($Kind -eq 'Add') { foreach ($Attribute in $Request.Attributes) { $Values[$Attribute.Name] = @($Attribute.GetValues([string])) } }
                    $Changes = @(if ($Kind -eq 'Modify') { foreach ($Change in $Request.Modifications) { '{0} {1} {2}' -f $Change.Operation, $Change.Name, (@($Change.GetValues([string])) -join '|') } })
                    $script:Requests.Add([pscustomobject]@{ Kind = $Kind; DistinguishedName = $Request.DistinguishedName; Values = $Values; Changes = $Changes; NewName = $(if ($Kind -eq 'ModifyDN') { $Request.NewName }) })
                    if ($script:Refuse.ContainsKey($Kind)) {
                        $Problem = [System.Exception]::new('Refused')
                        $Problem | Add-Member -NotePropertyName Response -NotePropertyValue ([pscustomobject]@{ ResultCode = $script:Refuse[$Kind]; ErrorMessage = $script:Refuse[$Kind] })
                        throw $Problem
                    }
                } -PassThru
        }
    }

    Describe 'Values of the directory' {
        It 'Reads the durations, "never" included' {
            ConvertFrom-OADUCDirectoryInterval '-864000000000' | Should -Be ([TimeSpan]::FromDays(1))
            ConvertFrom-OADUCDirectoryInterval '-9223372036854775808' | Should -Be ([TimeSpan]::Zero)
            ConvertFrom-OADUCDirectoryInterval '0' | Should -Be ([TimeSpan]::Zero)
            ConvertFrom-OADUCDirectoryInterval '' | Should -Be ([TimeSpan]::Zero)
        }

        It 'Reads a PSO of the directory: its settings, rights, subjects and protection' {
            $Descriptor = [OADUCSecurityDescriptor]::new()
            $Descriptor.Owner = 'S-1-5-32-544'
            $Descriptor.Group = 'S-1-5-32-544'
            $Descriptor.Control = [OADUCSecurityDescriptor]::DaclPresent -bor [OADUCSecurityDescriptor]::SelfRelative
            $Descriptor.Dacl = [System.Collections.Generic.List[OADUCAce]]::new()
            $Descriptor.AddAce([OADUCAce]::new([OADUCAce]::AccessAllowed, 0, 0xF01FF, 'S-1-5-32-544', [guid]::Empty))
            $Descriptor.AddAce([OADUCAce]::new([OADUCAce]::AccessDenied, 0, 0x10040, 'S-1-1-0', [guid]::Empty))
            $Id = [guid]'0a6f3c51-7d2e-4b8a-9c41-1f0e2d3c4b99'
            $Entry = New-BinaryEntry -DistinguishedName 'CN=PSO - T1,CN=Password Settings Container,CN=System,DC=contoso,DC=com' -Text @{
                name = 'PSO - T1'; 'msDS-PasswordSettingsPrecedence' = '20'; 'msDS-MinimumPasswordLength' = '16'; 'msDS-PasswordHistoryLength' = '24'
                'msDS-PasswordComplexityEnabled' = 'TRUE'; 'msDS-PasswordReversibleEncryptionEnabled' = 'FALSE'; 'msDS-MinimumPasswordAge' = '-864000000000'
                'msDS-MaximumPasswordAge' = '-9223372036854775808'; 'msDS-LockoutThreshold' = '10'; 'msDS-LockoutDuration' = '-9223372036854775808'
                'msDS-LockoutObservationWindow' = '-18000000000'; description = 'Servers'
                'msDS-PSOAppliesTo' = @('CN=A,DC=contoso,DC=com', 'CN=B,DC=contoso,DC=com')
                allowedAttributesEffective = @('description', 'msDS-PasswordSettingsPrecedence'); whenChanged = '20261020101500.0Z'
            } -Binary @{ objectGUID = $Id.ToByteArray(); nTSecurityDescriptor = $Descriptor.ToBytes() }
            $Policy = ConvertTo-OADUCPasswordPolicy -Entry $Entry -EffectiveRights
            $Policy.Name | Should -Be 'PSO - T1'
            $Policy.Id | Should -Be $Id
            $Policy.Precedence | Should -Be 20
            $Policy.MinPasswordLength | Should -Be 16
            $Policy.MaxPasswordAge | Should -Be ([TimeSpan]::Zero) -Because 'the passwords never expire'
            $Policy.LockoutDuration | Should -Be ([TimeSpan]::Zero) -Because 'locked out until an administrator unlocks the account'
            $Policy.LockoutObservationWindow | Should -Be ([TimeSpan]::FromMinutes(30))
            $Policy.AppliesTo | Should -Be @('CN=A,DC=contoso,DC=com', 'CN=B,DC=contoso,DC=com')
            $Policy.CanEdit | Should -BeTrue
            $Policy.ProtectedFromAccidentalDeletion | Should -BeTrue
            $Policy.Modified | Should -Be ([datetime]::new(2026, 10, 20, 10, 15, 0, [System.DateTimeKind]::Utc))

            $Entry.Values['allowedAttributesEffective'] = @(, [System.Text.Encoding]::UTF8.GetBytes('description'))
            $Entry.Values.Remove('nTSecurityDescriptor')
            $Read = ConvertTo-OADUCPasswordPolicy -Entry $Entry -EffectiveRights
            $Read.CanEdit | Should -BeFalse
            $Read.ProtectedFromAccidentalDeletion | Should -BeFalse
        }

        It 'Reads the password policy of the domain from its domain object' {
            $Entry = [pscustomobject]@{ DistinguishedName = 'DC=contoso,DC=com'; Attributes = @{
                    minPwdLength = @('14'); pwdHistoryLength = @('24'); pwdProperties = @('17'); minPwdAge = @('-864000000000'); maxPwdAge = @('-311040000000000')
                    lockoutThreshold = @('0'); lockoutDuration = @('-18000000000'); lockOutObservationWindow = @('-18000000000') } }
            $Policy = ConvertTo-OADUCDomainPasswordPolicy -Entry $Entry
            $Policy.IsDefault | Should -BeTrue
            $Policy.MinPasswordLength | Should -Be 14
            $Policy.ComplexityEnabled | Should -BeTrue
            $Policy.ReversibleEncryptionEnabled | Should -BeTrue
            $Policy.MaxPasswordAge | Should -Be ([TimeSpan]::FromDays(360))
        }
    }

    Describe 'The PSO that applies' {
        BeforeEach { $Store = New-TestStore }

        It 'Applies the PSO of the group of a user' {
            $Result = Resolve-OADUCPasswordPolicy -Store $Store -Account $Store.ResolveAccount('amartin')
            $Result.AppliedPolicy | Should -Be 'PSO - Tier 0 Admins'
            $Result.Source | Should -Be 'Computed' -Because 'no domain controller to ask in memory'
            $Result.Settings.MinPasswordLength | Should -Be 20
            $Result.Candidates.Name | Should -Be @('PSO - Tier 0 Admins', 'Default domain password policy')
            $Result.Candidates.Status | Should -Be @('Applied', 'LowerPriority')
        }

        It 'Takes the lowest precedence, through nested groups too' {
            $Result = Resolve-OADUCPasswordPolicy -Store $Store -Account $Store.ResolveAccount('bdurand')
            $Result.AppliedPolicy | Should -Be 'PSO - Tier 1 Admins'
            $It50 = $Result.Candidates | Where-Object Name -EQ 'PSO - IT Staff'
            $It50.AppliesThrough | Should -Be @('Tier 1 Admins > IT Staff')
            $It50.Status | Should -Be 'LowerPriority'
        }

        It 'Ignores a domain local group, whatever its precedence (Windows)' {
            $Result = Resolve-OADUCPasswordPolicy -Store $Store -Account $Store.ResolveAccount('jdupont')
            $Result.AppliedPolicy | Should -Be 'Default domain password policy'
            $Vpn = $Result.Candidates | Where-Object Name -EQ 'PSO - VPN Users'
            $Vpn.Status | Should -Be 'GroupIgnored'
            $Vpn.IgnoredGroups | Should -Be @('VPN Users')
            $Vpn.Reason | Should -BeLike '*only global security groups do*'
        }

        It 'Lets a domain local group pass its PSO on with Samba AD' {
            $Store.GroupRule = 'Security'
            $Result = Resolve-OADUCPasswordPolicy -Store $Store -Account $Store.ResolveAccount('jdupont')
            $Result.AppliedPolicy | Should -Be 'PSO - VPN Users'
            (Resolve-OADUCPasswordPolicy -Store $Store -Account $Store.ResolveAccount('bdurand')).AppliedPolicy | Should -Be 'PSO - VPN Users' -Because 'precedence 5 wins once its group counts'
        }

        It 'Prefers a PSO applied directly to the user to those of its groups' {
            $Result = Resolve-OADUCPasswordPolicy -Store $Store -Account $Store.ResolveAccount('svc-backup')
            $Result.AppliedPolicy | Should -Be 'PSO - Backup account'
            ($Result.Candidates | Where-Object Name -EQ 'PSO - Service Accounts').Status | Should -Be 'DirectWins'
            ($Result.Candidates | Where-Object Name -EQ 'PSO - Backup account').AppliesThrough | Should -Be @('Direct')
        }

        It 'Breaks a tie of precedence with the smallest GUID' {
            $T1 = $Store.FindPolicy('PSO - Tier 1 Admins')
            $It = $Store.FindPolicy('PSO - IT Staff')
            $It.Precedence = $T1.Precedence
            $Store.SortPolicies()
            (Resolve-OADUCPasswordPolicy -Store $Store -Account $Store.ResolveAccount('bdurand')).AppliedPolicy | Should -Be 'PSO - Tier 1 Admins' -Because '...4b02 is smaller than ...4b05'
            $It.Id = [guid]'00000000-0000-0000-0000-000000000001'
            (Resolve-OADUCPasswordPolicy -Store $Store -Account $Store.ResolveAccount('bdurand')).AppliedPolicy | Should -Be 'PSO - IT Staff'
        }

        It 'Gives a group the PSO its members get through it' {
            $Result = Resolve-OADUCPasswordPolicy -Store $Store -Account $Store.ResolveAccount('T1-Admins')
            $Result.Kind | Should -Be 'Group'
            $Result.AppliedPolicy | Should -Be 'PSO - Tier 1 Admins'
            ($Result.Candidates | Where-Object Name -EQ 'PSO - IT Staff').Status | Should -Be 'LowerPriority' -Because 'for its members, both reach them through groups'
            (Resolve-OADUCPasswordPolicy -Store $Store -Account $Store.ResolveAccount('VPN-Users')).AppliedPolicy | Should -Be 'Default domain password policy'
        }

        It 'Keeps the answer of the domain controller, and says when it differs' {
            $Account = $Store.ResolveAccount('amartin')
            $Other = $Store.FindPolicy('PSO - IT Staff')
            $Store | Add-Member -MemberType ScriptMethod -Name GetServerResultant -Value { param($Account) 'CN=PSO - IT Staff,CN=Password Settings Container,CN=System,DC=corp,DC=contoso,DC=com' } -Force
            $Result = Resolve-OADUCPasswordPolicy -Store $Store -Account $Account
            $Result.Source | Should -Be 'DomainController'
            $Result.AppliedPolicy | Should -Be $Other.Name
            $Result.ComputedPolicy | Should -Be 'PSO - Tier 0 Admins'
            $Result.Differs | Should -BeTrue
        }

        It 'Finds a user or a group by name, account name or distinguished name' {
            $Store.ResolveAccount('CORP\amartin').Name | Should -Be 'Alice Martin'
            $Store.ResolveAccount('Alice Martin').SamAccountName | Should -Be 'amartin'
            $Store.ResolveAccount($Store.ResolveAccount('IT-Staff').DistinguishedName).Name | Should -Be 'IT Staff'
            { $Store.ResolveAccount('nobody') } | Should -Throw -ExpectedMessage "*No user or group named 'nobody'*"
            @($Store.FindAccounts('Tier')).Count | Should -Be 3
        }
    }

    Describe 'Policies of a directory' {
        It 'Reads them in memory from the users and groups of the directory and the policies of its description' {
            $Store = New-TestStore
            $Store.Policies.Count | Should -Be 7
            $Store.Policies[0].Name | Should -Be 'PSO - VPN Users' -Because 'by order of priority'
            $Store.Policies[0].DistinguishedName | Should -Be 'CN=PSO - VPN Users,CN=Password Settings Container,CN=System,DC=corp,DC=contoso,DC=com'
            $Store.DomainPolicy.MaxPasswordAge | Should -Be ([TimeSpan]::FromDays(42))
            $Store.ResolveAccount('amartin').PrimaryGroup | Should -Be 'CN=Domain Users,CN=Users,DC=corp,DC=contoso,DC=com' -Because 'its primary group by its SID'
            $Store.ResolveAccount('VPN-Users').GroupScope | Should -Be 'DomainLocal'
            $Store.FindPolicy('PSO - Service Accounts').MaxPasswordAge | Should -Be ([TimeSpan]::Zero)
        }

        It 'Reads them once for a directory, the sample of the module with its PSO' {
            $Directory = Import-OADUCDirectory -Path $DirectorySample
            $Store = Get-OADUCPasswordPolicyStore -Directory $Directory
            [object]::ReferenceEquals((Get-OADUCPasswordPolicyStore -Directory $Directory), $Store) | Should -BeTrue
            [object]::ReferenceEquals((Get-OADUCPasswordPolicyStore -Directory $Directory -Force), $Store) | Should -BeFalse
            $Store.DomainPolicy.MinPasswordLength | Should -Be 10
            (Resolve-OADUCPasswordPolicy -Store $Store -Account $Store.ResolveAccount('adm-t0-amartin')).AppliedPolicy | Should -Be 'PSO - Tier 0 Admins'
            (Resolve-OADUCPasswordPolicy -Store $Store -Account $Store.ResolveAccount('amartin')).AppliedPolicy | Should -Be 'Default domain password policy'
            $Bare = Get-OADUCPasswordPolicyStore -Directory ([OADUCDirectory]::new('corp.contoso.com'))
            $Bare.Policies.Count | Should -Be 0
            $Bare.DomainPolicy.MinPasswordLength | Should -Be 7 -Because 'a new domain'
        }

        It 'Reads the users and groups of a directory in memory again: an account made, a member added since' {
            $Directory = Import-OADUCDirectory -Path $DirectorySample
            $Store = Get-OADUCPasswordPolicyStore -Directory $Directory
            $Group = $Directory.FindObject('GG-Tier0-Admins')
            $null = $Directory.AddGroupMember($Group, @($Directory.FindObject('bdurand')))
            (Resolve-OADUCPasswordPolicy -Store $Store -Account $Store.ResolveAccount('bdurand')).AppliedPolicy | Should -Be 'Default domain password policy' -Because 'not read again yet'
            $Store.Refresh()
            (Resolve-OADUCPasswordPolicy -Store $Store -Account $Store.ResolveAccount('bdurand')).AppliedPolicy | Should -Be 'PSO - Tier 0 Admins'
            $Store.Policies.Count | Should -Be 1 -Because 'the policies stay those of the store'
            (Get-OADUCAccountPasswordPolicy -Directory $Directory -Account $Directory.FindObject('bdurand')).Name | Should -Be 'PSO - Tier 0 Admins'
            $New = $Directory.NewObject($Group.GetParentDistinguishedName(), [OADUCUser]@{ Name = 'Zoe Martin'; ObjectClass = 'user'; SamAccountName = 'zmartin' }, $null, $false)
            $null = $Directory.AddGroupMember($Group, @($New))
            (Get-OADUCAccountPasswordPolicy -Directory $Directory -Account $New).MinPasswordLength | Should -Be 20 -Because 'a new account of the group, read again for the generator'
        }

        It 'Says which account of a PSO of the description is unknown' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Directory.PasswordPolicyData.Policies[0].appliesTo = @('ghost')
            { New-OADUCMemoryPasswordPolicyStore -Directory $Directory } | Should -Throw "*applies to an unknown account: ghost*"
        }

        It 'Reads them from the domain controller: the policy of the domain object, the PSOs of the container, the rule of Samba AD' {
            $Ldap = [OADUCLdapDirectory]::new('corp.contoso.com', 'DC=corp,DC=contoso,DC=com', 'dc1.corp.contoso.com', 'Samba AD')
            Mock New-OADUCDirectoryConnection { [pscustomobject]@{} | Add-Member -MemberType ScriptMethod -Name Dispose -Value { } -PassThru }
            Mock Invoke-OADUCLdapSearch -ParameterFilter { $SearchBase -eq 'DC=corp,DC=contoso,DC=com' } {
                [pscustomobject]@{ DistinguishedName = $SearchBase; Attributes = @{ minPwdLength = [string[]]@('12'); pwdProperties = [string[]]@('1'); maxPwdAge = [string[]]@('-9223372036854775808') } }
            }
            Mock Invoke-OADUCLdapSearch -ParameterFilter { $SearchBase -like 'CN=Password Settings Container,*' } { [pscustomobject]@{ DistinguishedName = $SearchBase; Attributes = @{ cn = [string[]]@('Password Settings Container') } } }
            Mock Invoke-OADUCLdapBinarySearch {
                New-BinaryEntry -DistinguishedName "CN=PSO - B,$SearchBase" -Text @{ name = 'PSO - B'; 'msDS-PasswordSettingsPrecedence' = '20'; 'msDS-MinimumPasswordLength' = '18' } -Binary @{ objectGUID = [guid]::NewGuid().ToByteArray() }
                New-BinaryEntry -DistinguishedName "CN=PSO - A,$SearchBase" -Text @{ name = 'PSO - A'; 'msDS-PasswordSettingsPrecedence' = '10'; 'msDS-MinimumPasswordLength' = '24' } -Binary @{ objectGUID = [guid]::NewGuid().ToByteArray() }
            }
            $Store = Get-OADUCPasswordPolicyStore -Directory $Ldap
            $Store | Should -BeOfType ([OADUCLdapPasswordPolicyStore])
            $Store.GroupRule | Should -Be 'Security'
            $Store.DomainPolicy.MinPasswordLength | Should -Be 12
            $Store.DomainPolicy.MaxPasswordAge | Should -Be ([TimeSpan]::Zero)
            @($Store.Policies.Name) | Should -Be @('PSO - A', 'PSO - B')
            Should -Invoke Invoke-OADUCLdapBinarySearch -Times 1 -Exactly -ParameterFilter {
                $Scope -eq 'OneLevel' -and $Filter -eq '(objectClass=msDS-PasswordSettings)' -and $Attribute -contains 'msDS-PSOAppliesTo' -and $SecurityMasks -eq 'Dacl'
            }
        }

        It 'Reads no PSO from a domain without a Password Settings Container' {
            $Ldap = [OADUCLdapDirectory]::new('corp.contoso.com', 'DC=corp,DC=contoso,DC=com', 'dc1.corp.contoso.com', 'Active Directory')
            Mock New-OADUCDirectoryConnection { [pscustomobject]@{} | Add-Member -MemberType ScriptMethod -Name Dispose -Value { } -PassThru }
            Mock Invoke-OADUCLdapSearch -ParameterFilter { $SearchBase -eq 'DC=corp,DC=contoso,DC=com' } { [pscustomobject]@{ DistinguishedName = $SearchBase; Attributes = @{ minPwdLength = [string[]]@('7') } } }
            Mock Invoke-OADUCLdapSearch -ParameterFilter { $SearchBase -like 'CN=Password Settings Container,*' } { }
            Mock Invoke-OADUCLdapBinarySearch { }
            $Store = Get-OADUCPasswordPolicyStore -Directory $Ldap
            $Store.Policies.Count | Should -Be 0
            $Store.GroupRule | Should -Be 'GlobalSecurity'
            Should -Invoke Invoke-OADUCLdapBinarySearch -Times 0 -Exactly
        }

        It 'Says in the technical log why the policies cannot be read' {
            $Ldap = [OADUCLdapDirectory]::new('corp.contoso.com', 'DC=corp,DC=contoso,DC=com', 'dc1.corp.contoso.com', 'Active Directory')
            Mock New-OADUCDirectoryConnection { [pscustomobject]@{} | Add-Member -MemberType ScriptMethod -Name Dispose -Value { } -PassThru }
            Mock Invoke-OADUCLdapSearch { throw 'The server is not operational.' }
            Mock Write-OADUCLogEntry { }
            { Get-OADUCPasswordPolicyStore -Directory $Ldap } | Should -Throw '*not operational*'
            Should -Invoke Write-OADUCLogEntry -Times 1 -Exactly -ParameterFilter { $Level -eq 'Error' -and $Message -eq 'The password policies of corp.contoso.com cannot be read from dc1.corp.contoso.com.' }
        }
    }

    Describe 'Checks of the settings' {
        BeforeEach {
            $Policy = [OADUCPasswordPolicy]::NewDefault()
            $Policy.Name = 'PSO'
            $Policy.Precedence = 1
        }

        It 'Accepts the settings of a new PSO of the Administrative Center' {
            @(Test-OADUCPasswordPolicy -Policy $Policy) | Should -BeNullOrEmpty
        }

        It 'Refuses <Case>' -ForEach @(
            @{ Case = 'a PSO without name'; Change = { $Policy.Name = ' ' }; Message = 'The name is required.' }
            @{ Case = 'a name of 65 characters'; Change = { $Policy.Name = 'x' * 65 }; Message = 'The name has 64 characters at most.' }
            @{ Case = 'a precedence of 0'; Change = { $Policy.Precedence = 0 }; Message = 'The precedence is a number of 1 or more.' }
            @{ Case = 'a length of 256'; Change = { $Policy.MinPasswordLength = 256 }; Message = 'The minimum password length is between 0 and 255 characters.' }
            @{ Case = 'a history of 1025'; Change = { $Policy.PasswordHistoryCount = 1025 }; Message = 'The password history is between 0 and 1024 passwords.' }
            @{ Case = 'a threshold of 65536'; Change = { $Policy.LockoutThreshold = 65536 }; Message = 'The number of failed logon attempts is between 0 and 65535.' }
            @{ Case = 'a minimum age as long as the maximum'; Change = { $Policy.MinPasswordAge = $Policy.MaxPasswordAge }; Message = 'The minimum password age is shorter than the maximum password age.' }
            @{ Case = 'a reset after more than the lockout'; Change = { $Policy.LockoutThreshold = 5; $Policy.LockoutObservationWindow = [TimeSpan]::FromMinutes(60) }; Message = 'The failed logon attempts count is reset after a time no longer than the lockout duration.' }
            @{ Case = 'a lockout without reset'; Change = { $Policy.LockoutThreshold = 5; $Policy.LockoutObservationWindow = [TimeSpan]::Zero }; Message = 'With a lockout, the failed logon attempts count is reset after one minute or more.' }
            @{ Case = 'a negative duration'; Change = { $Policy.MinPasswordAge = [TimeSpan]::FromDays(-1) }; Message = 'A duration cannot be negative.' }
        ) {
            & $Change
            @(Test-OADUCPasswordPolicy -Policy $Policy) | Should -Contain $Message
        }

        It 'Accepts a password that never expires, and a lockout until an administrator unlocks the account' {
            $Policy.MaxPasswordAge = [TimeSpan]::Zero
            $Policy.MinPasswordAge = [TimeSpan]::FromDays(5)
            $Policy.LockoutThreshold = 5
            $Policy.LockoutDuration = [TimeSpan]::Zero
            $Policy.LockoutObservationWindow = [TimeSpan]::FromDays(1)
            @(Test-OADUCPasswordPolicy -Policy $Policy) | Should -BeNullOrEmpty
        }

        It 'Says it in the language of the interface' {
            $Policy.Name = ''
            try {
                $null = Set-OADUCLanguage -Language 'fr-FR'
                @(Test-OADUCPasswordPolicy -Policy $Policy -Localized) | Should -Be @('Le nom est obligatoire.')
            } finally { $null = Set-OADUCLanguage -Language 'en-US' }
        }

        It 'Copies a PSO, its subjects apart, with the values read from the domain' {
            $Policy.AppliesTo.Add('CN=A,DC=corp')
            $Policy.DirectoryValues = @{ 'msDS-MinimumPasswordLength' = '7' }
            $Copy = $Policy.Clone()
            $Copy.AppliesTo.Add('CN=B,DC=corp')
            $Policy.AppliesTo.Count | Should -Be 1
            $Copy.Name | Should -Be 'PSO'
            $Copy.MaxPasswordAge | Should -Be ([TimeSpan]::FromDays(42))
            $Copy.DirectoryValues['msDS-MinimumPasswordLength'] | Should -Be '7'
        }
    }

    Describe 'Changes of the policies in memory' {
        BeforeEach {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Store = Get-OADUCPasswordPolicyStore -Directory $Directory
        }

        It 'Creates a PSO in the container, once checked, with a name of its own' {
            $Policy = [OADUCPasswordPolicy]::NewDefault()
            $Policy.Name = 'PSO, new'
            $Policy.Precedence = 1
            $New = $Store.NewPolicy($Policy)
            $New.DistinguishedName | Should -Be 'CN=PSO\, new,CN=Password Settings Container,CN=System,DC=corp,DC=contoso,DC=com'
            $New.Id | Should -Not -Be ([guid]::Empty)
            $Store.Policies[0].Name | Should -Be 'PSO, new' -Because 'the list is by order of priority'
            { $Store.NewPolicy($Policy) } | Should -Throw -ExpectedMessage '*already exists*'
            $Policy.Name = 'Other'; $Policy.Precedence = 0
            { $Store.NewPolicy($Policy) } | Should -Throw -ExpectedMessage '*precedence*'
            $Store.CanCreate = $false
            $Policy.Precedence = 3
            { $Store.NewPolicy($Policy) } | Should -Throw -ExpectedMessage '*cannot create*'
        }

        It 'Changes, renames and applies a PSO, and keeps one protected from deletion' {
            $Policy = $Store.FindPolicy('PSO - Tier 0 Admins')
            $Changed = $Policy.Clone()
            $Changed.Name = 'PSO - T0'
            $Changed.MinPasswordLength = 24
            $null = $Store.SetPolicy($Policy, $Changed)
            $Policy.Name | Should -Be 'PSO - T0'
            $Policy.MinPasswordLength | Should -Be 24
            $Policy.DistinguishedName | Should -BeLike 'CN=PSO - T0,CN=Password Settings Container,*'
            $Store.AddSubject($Policy, $Store.ResolveAccount('jdupont'))
            $Policy.AppliesTo.Count | Should -Be 2
            $Store.RemoveSubject($Policy, $Store.ResolveAccount('T0-Admins').DistinguishedName)
            $Policy.AppliesTo | Should -Be @($Store.ResolveAccount('jdupont').DistinguishedName)
            { $Store.RemovePolicy($Policy) } | Should -Throw -ExpectedMessage '*protected from accidental deletion*'
            $Unprotected = $Policy.Clone(); $Unprotected.ProtectedFromAccidentalDeletion = $false
            $null = $Store.SetPolicy($Policy, $Unprotected)
            $Store.RemovePolicy($Policy)
            $Store.FindPolicy('PSO - T0') | Should -BeNullOrEmpty
        }

        It 'Changes nothing in a directory read only' {
            $Directory.IsReadOnly = $true
            $Policy = $Store.FindPolicy('PSO - Tier 2 Admins')
            $Changed = $Policy.Clone()
            $Changed.MinPasswordLength = 18
            { $Store.SetPolicy($Policy, $Changed) } | Should -Throw '*read only*'
            $Policy.MinPasswordLength | Should -Be 14
            $New = [OADUCPasswordPolicy]::NewDefault(); $New.Name = 'X'; $New.Precedence = 1
            { $Store.NewPolicy($New) } | Should -Throw '*read only*'
            $Store.FindPolicy('X') | Should -BeNullOrEmpty
            { $Store.RemovePolicy($Policy) } | Should -Throw '*read only*'
        }

        It 'Gives a user the PSO applied to it at once: the generator follows it' {
            $New = [OADUCPasswordPolicy]::NewDefault()
            $New.Name = 'PSO - Helpdesk'
            $New.Precedence = 1
            $New.MinPasswordLength = 22
            $New.AppliesTo.Add($Store.ResolveAccount('jdupont').DistinguishedName)
            $null = $Store.NewPolicy($New)
            (Resolve-OADUCPasswordPolicy -Store $Store -Account $Store.ResolveAccount('jdupont')).AppliedPolicy | Should -Be 'PSO - Helpdesk'
            (New-OADUCPassword -Directory $Directory -Identity 'jdupont').Length | Should -BeGreaterOrEqual 22
        }

        It 'Keeps in the audit log what a change changed' {
            $Policy = $Store.FindPolicy('PSO - Tier 2 Admins')
            $Changed = $Policy.Clone()
            $Changed.MinPasswordLength = 15
            $Changed.AppliesTo.Add('CN=X,DC=corp')
            $Details = Get-OADUCPasswordPolicyAuditDetail -Policy $Changed -Before $Policy
            $Details.Keys | Should -Be @('Name', 'MinPasswordLength', 'AddedSubjects')
            $Details.MinPasswordLength.Before | Should -Be 14
            $Details.MinPasswordLength.After | Should -Be 15
            $All = Get-OADUCPasswordPolicyAuditDetail -Policy $Policy
            $All.MaxPasswordAge | Should -Be $Policy.MaxPasswordAge.ToString()
            $All.AppliesTo | Should -Be @($Policy.AppliesTo)
        }
    }

    Describe 'Changes of the policies over LDAP' {
        BeforeEach {
            $Ldap = [OADUCLdapDirectory]::new('corp.contoso.com', 'DC=corp,DC=contoso,DC=com', 'dc1.corp.contoso.com', 'Samba AD')
            $script:Requests = [System.Collections.Generic.List[object]]::new()
            $script:Refuse = @{}
            $script:Guid = [guid]::NewGuid()
            Mock New-OADUCDirectoryConnection { New-TestConnection }
            Mock Set-OADUCDomainDeletionProtection { }
            Mock Invoke-OADUCLdapBinarySearch -ParameterFilter { $Scope -eq 'Base' } { New-BinaryEntry -DistinguishedName $SearchBase -Text @{} -Binary @{ objectGUID = $script:Guid.ToByteArray() } }
            Mock Write-OADUCAuditEntry { }
            Mock Write-OADUCLogEntry { }
            Mock Invoke-OADUCAddOnBeforeChange { }
            $Store = [OADUCLdapPasswordPolicyStore]::new($Ldap)
            $Store.CanCreate = $true
            $script:T1 = 'CN=T1-Admins,CN=Users,DC=corp,DC=contoso,DC=com'
            # A PSO as the domain controller gives it: its values as the domain has them.
            $script:Read = New-BinaryEntry -DistinguishedName "CN=PSO - T1,$($Store.GetContainer())" -Text @{
                name = 'PSO - T1'; 'msDS-PasswordSettingsPrecedence' = '20'; 'msDS-MinimumPasswordLength' = '16'; 'msDS-PasswordHistoryLength' = '24'
                'msDS-PasswordComplexityEnabled' = 'TRUE'; 'msDS-PasswordReversibleEncryptionEnabled' = 'FALSE'; 'msDS-MinimumPasswordAge' = '-864000000000'
                'msDS-MaximumPasswordAge' = '-155520000000000'; 'msDS-LockoutThreshold' = '10'; 'msDS-LockoutDuration' = '-18000000000'
                'msDS-LockoutObservationWindow' = '-18000000000'; 'msDS-PSOAppliesTo' = @($script:T1); allowedAttributesEffective = @('msDS-PasswordSettingsPrecedence', 'description')
            } -Binary @{ objectGUID = [guid]::NewGuid().ToByteArray() }
            $Policy = ConvertTo-OADUCPasswordPolicy -Entry $script:Read -EffectiveRights
            $Store.Policies.Add($Policy)
        }

        It 'Reads whether the account may create PSOs, and the values of each one as the domain has them' {
            Mock Invoke-OADUCLdapSearch -ParameterFilter { $SearchBase -eq 'DC=corp,DC=contoso,DC=com' } { [pscustomobject]@{ DistinguishedName = $SearchBase; Attributes = @{ minPwdLength = [string[]]@('7') } } }
            Mock Invoke-OADUCLdapSearch -ParameterFilter { $SearchBase -like 'CN=Password Settings Container,*' } {
                [pscustomobject]@{ DistinguishedName = $SearchBase; Attributes = @{ cn = [string[]]@('Password Settings Container'); allowedChildClassesEffective = [string[]]@('msDS-PasswordSettings') } }
            }
            Mock Invoke-OADUCLdapBinarySearch -ParameterFilter { $Scope -eq 'OneLevel' } { $script:Read }
            $Store.CanCreate = $false
            $Store.Refresh()
            $Store.CanCreate | Should -BeTrue
            $Store.Policies[0].CanEdit | Should -BeTrue
            $Store.Policies[0].MaxPasswordAge | Should -Be ([TimeSpan]::FromDays(180))
            $Store.Policies[0].DirectoryValues['msDS-MinimumPasswordLength'] | Should -Be '16'
            $Store.Policies[0].DirectoryValues['msDS-PSOAppliesTo'] | Should -Be @($script:T1)
        }

        It 'Creates a PSO: its attributes, its protection, the GUID the domain gave, the add-ons and the audit log' {
            $New = [OADUCPasswordPolicy]::NewDefault()
            $New.Name = 'PSO - New'
            $New.Precedence = 7
            $New.ProtectedFromAccidentalDeletion = $true
            $New.MaxPasswordAge = [TimeSpan]::Zero
            $New.AppliesTo.Add($script:T1)
            $Made = $Store.NewPolicy($New)
            $script:Requests[0].Kind | Should -Be 'Add'
            $script:Requests[0].DistinguishedName | Should -Be "CN=PSO - New,$($Store.GetContainer())"
            $script:Requests[0].Values['msDS-PasswordSettingsPrecedence'] | Should -Be '7'
            $script:Requests[0].Values['msDS-MaximumPasswordAge'] | Should -Be '-9223372036854775808' -Because 'never, as the Administrative Center writes it'
            $script:Requests[0].Values['msDS-MinimumPasswordAge'] | Should -Be '-864000000000'
            $script:Requests[0].Values['msDS-PSOAppliesTo'] | Should -Be @($script:T1)
            $script:Requests[0].Values.Contains('description') | Should -BeFalse -Because 'no empty value is written'
            $Made.Id | Should -Be $script:Guid
            $Made.DirectoryValues['msDS-PasswordSettingsPrecedence'] | Should -Be '7'
            Should -Invoke Set-OADUCDomainDeletionProtection -Times 1 -Exactly -ParameterFilter { $Protected -and $DistinguishedName -eq $Made.DistinguishedName }
            Should -Invoke Invoke-OADUCAddOnBeforeChange -Times 1 -Exactly
            Should -Invoke Write-OADUCAuditEntry -Times 1 -Exactly -ParameterFilter {
                $Action -eq 'NewPasswordPolicy' -and $ObjectClass -eq 'msDS-PasswordSettings' -and $ObjectName -eq 'PSO - New' -and $Details.Precedence -eq 7 -and $Details.AppliesTo -contains $script:T1
            }
        }

        It 'Changes only the values changed, from those the domain has: the subjects added and removed, the protection, a rename' {
            $Bob = 'CN=bdurand,CN=Users,DC=corp,DC=contoso,DC=com'
            $Changed = $Policy.Clone()
            $Changed.MinPasswordLength = 18
            $Changed.AppliesTo.Clear()
            $Changed.AppliesTo.Add($Bob)
            $Changed.Name = 'PSO - Tier 1'
            $Changed.ProtectedFromAccidentalDeletion = $true
            $null = $Store.SetPolicy($Policy, $Changed)
            $script:Requests[0].Kind | Should -Be 'Modify'
            $script:Requests[0].Changes | Should -Be @('Delete msDS-MinimumPasswordLength 16', 'Add msDS-MinimumPasswordLength 18', "Delete msDS-PSOAppliesTo $($script:T1)", "Add msDS-PSOAppliesTo $Bob")
            $script:Requests[1].Kind | Should -Be 'ModifyDN'
            $script:Requests[1].NewName | Should -Be 'CN=PSO - Tier 1'
            $Policy.DistinguishedName | Should -Be "CN=PSO - Tier 1,$($Store.GetContainer())"
            $Policy.DirectoryValues['msDS-MinimumPasswordLength'] | Should -Be '18' -Because 'the next change starts from the values written'
            Should -Invoke Set-OADUCDomainDeletionProtection -Times 1 -Exactly -ParameterFilter { $Protected -and $DistinguishedName -eq "CN=PSO - T1,$($Store.GetContainer())" }
            Should -Invoke Write-OADUCAuditEntry -Times 1 -Exactly -ParameterFilter {
                $Action -eq 'SetPasswordPolicy' -and $Target -eq "CN=PSO - Tier 1,$($Store.GetContainer())" -and $Details.MinPasswordLength.After -eq 18 -and
                $Details.AddedSubjects -contains $Bob -and $Details.RemovedSubjects -contains $script:T1 -and -not $Details.Contains('Precedence')
            }
        }

        It 'Sends nothing when nothing changed: a PSO opened and saved as it was' {
            $null = $Store.SetPolicy($Policy, $Policy.Clone())
            $script:Requests.Count | Should -Be 0
        }

        It 'Says when the domain changed meanwhile, and why a deletion is refused' {
            $script:Refuse = @{ Modify = 'NoSuchAttribute' }
            $Changed = $Policy.Clone()
            $Changed.MinPasswordLength = 18
            { $Store.SetPolicy($Policy, $Changed) } | Should -Throw '*it changed in the domain meanwhile. Read the domain again, then try again.*'
            $Policy.MinPasswordLength | Should -Be 16 -Because 'nothing changed'
            Should -Invoke Write-OADUCAuditEntry -Times 0 -Exactly
            $script:Refuse = @{ Delete = 'InsufficientAccessRights' }
            { $Store.RemovePolicy($Policy) } | Should -Throw "*The account cannot delete the password settings object 'PSO - T1'*Is it protected from accidental deletion?*"
            $Store.Policies | Should -Contain $Policy
            Should -Invoke Write-OADUCLogEntry -Times 2 -Exactly -ParameterFilter { $Level -eq 'Error' -and $Source -eq 'LDAP' }
        }

        It 'Deletes a PSO, and says it in the audit log' {
            $Store.RemovePolicy($Policy)
            $script:Requests[0].Kind | Should -Be 'Delete'
            $script:Requests[0].DistinguishedName | Should -Be "CN=PSO - T1,$($Store.GetContainer())"
            $Store.Policies.Count | Should -Be 0
            Should -Invoke Write-OADUCAuditEntry -Times 1 -Exactly -ParameterFilter { $Action -eq 'RemovePasswordPolicy' -and $ObjectName -eq 'PSO - T1' -and $Details.AppliesTo -contains $script:T1 }
        }

        It 'Asks the add-ons before any change' {
            Mock Invoke-OADUCAddOnBeforeChange { throw 'Contoso: a ticket is required.' }
            $Changed = $Policy.Clone()
            $Changed.MinPasswordLength = 18
            { $Store.SetPolicy($Policy, $Changed) } | Should -Throw '*ticket is required*'
            { $Store.RemovePolicy($Policy) } | Should -Throw '*ticket is required*'
            $script:Requests.Count | Should -Be 0
        }
    }

    Describe 'Commands' {
        BeforeEach { $Directory = Import-OADUCDirectory -Path $SamplePath }

        It 'Lists the PSOs by order of priority, and the password policy of the domain' {
            $All = @(Get-OADUCFineGrainedPasswordPolicy -Directory $Directory)
            $All.Count | Should -Be 7
            $All[0].Name | Should -Be 'PSO - VPN Users'
            $All[0].PSObject.TypeNames[0] | Should -Be 'OADUC.FineGrainedPasswordPolicy'
            @(Get-OADUCFineGrainedPasswordPolicy -Directory $Directory -Name 'PSO - Tier*').Count | Should -Be 3
            $Default = Get-OADUCDefaultPasswordPolicy -Directory $Directory
            $Default.MinPasswordLength | Should -Be 7
            $Default.PSObject.TypeNames[0] | Should -Be 'OADUC.DefaultPasswordPolicy'
            $Default.PSObject.Properties.Name | Should -Not -Contain 'Precedence'
        }

        It 'Tells which PSO applies to a user, and why the others do not' {
            $Result = Get-OADUCResultantPasswordPolicy -Directory $Directory -Identity bdurand
            $Result.PSObject.TypeNames[0] | Should -Be 'OADUC.ResultantPasswordPolicy'
            $Result.AppliedPolicy | Should -Be 'PSO - Tier 1 Admins'
            $Result.Settings.MinPasswordLength | Should -Be 16
            $Result.Candidates.Status | Should -Be @('GroupIgnored', 'Applied', 'LowerPriority', 'LowerPriority')
            $Result.Candidates[0].PSObject.Properties.Name | Should -Not -Contain 'Policy'
            @('amartin', 'cpetit' | Get-OADUCResultantPasswordPolicy -Directory $Directory).AppliedPolicy | Should -Be @('PSO - Tier 0 Admins', 'PSO - Tier 2 Admins')
            Get-OADUCResultantPasswordPolicy -Directory $Directory -Identity nobody -ErrorVariable Problem -ErrorAction SilentlyContinue
            "$Problem" | Should -BeLike '*No user or group*'
        }

        It 'Reads the domain of -Server' {
            Mock Get-OADUCDirectory { Import-OADUCDirectory -Path $SamplePath }
            (Get-OADUCDefaultPasswordPolicy -Server 'dc1.corp.contoso.com').MinPasswordLength | Should -Be 7
            @(Get-OADUCFineGrainedPasswordPolicy -Server 'dc1.corp.contoso.com').Count | Should -Be 7
            (Get-OADUCResultantPasswordPolicy -Server 'dc1.corp.contoso.com' -Identity 'svc-sql').AppliedPolicy | Should -Be 'PSO - Service Accounts'
            Should -Invoke Get-OADUCDirectory -Times 3 -Exactly -ParameterFilter { $Server -eq 'dc1.corp.contoso.com' }
        }

        It 'Creates a PSO with the settings of the Administrative Center, and applies it' {
            $New = New-OADUCFineGrainedPasswordPolicy -Directory $Directory -Name 'PSO - Helpdesk' -Precedence 25 -MinPasswordLength 12 -MaxPasswordAge 90.00:00:00 -AppliesTo 'jdupont', 'IT-Staff' -Confirm:$false
            $New.PSObject.TypeNames[0] | Should -Be 'OADUC.FineGrainedPasswordPolicy'
            $New.PasswordHistoryCount | Should -Be 24
            $New.ComplexityEnabled | Should -BeTrue
            $New.ProtectedFromAccidentalDeletion | Should -BeTrue
            $New.MaxPasswordAge | Should -Be ([TimeSpan]::FromDays(90))
            $New.AppliesTo.Count | Should -Be 2
            (Get-OADUCResultantPasswordPolicy -Directory $Directory -Identity jdupont).AppliedPolicy | Should -Be 'PSO - Helpdesk'
            { New-OADUCFineGrainedPasswordPolicy -Directory $Directory -Name 'PSO - Helpdesk' -Precedence 3 } | Should -Throw '*already exists*'
            { New-OADUCFineGrainedPasswordPolicy -Directory $Directory -Name 'PSO - X' -Precedence 3 -AppliesTo 'nobody' } | Should -Throw '*No user or group*'
        }

        It 'Changes only what -WhatIf does not stop' {
            $null = Set-OADUCFineGrainedPasswordPolicy -Directory $Directory -Name 'PSO - Tier 2 Admins' -MinPasswordLength 18 -WhatIf
            (Get-OADUCFineGrainedPasswordPolicy -Directory $Directory -Name 'PSO - Tier 2 Admins').MinPasswordLength | Should -Be 14
            $null = New-OADUCFineGrainedPasswordPolicy -Directory $Directory -Name 'X' -Precedence 1 -WhatIf
            Get-OADUCFineGrainedPasswordPolicy -Directory $Directory -Name 'X' | Should -BeNullOrEmpty
            Remove-OADUCFineGrainedPasswordPolicy -Directory $Directory -Name 'PSO - IT Staff' -WhatIf
            $null = Add-OADUCFineGrainedPasswordPolicySubject -Directory $Directory -Name 'PSO - IT Staff' -Subject 'jdupont' -WhatIf
            (Get-OADUCFineGrainedPasswordPolicy -Directory $Directory -Name 'PSO - IT Staff').AppliesTo.Count | Should -Be 1
        }

        It 'Changes, renames, applies and deletes PSOs' {
            $Set = Set-OADUCFineGrainedPasswordPolicy -Directory $Directory -Name 'PSO - Tier 2 Admins' -NewName 'PSO - T2' -LockoutDuration 0 -ProtectedFromAccidentalDeletion $false -Confirm:$false
            $Set.Name | Should -Be 'PSO - T2'
            $Set.LockoutDuration | Should -Be ([TimeSpan]::Zero)
            $Set.LockoutThreshold | Should -Be 10 -Because 'what is not given does not change'
            (Add-OADUCFineGrainedPasswordPolicySubject -Directory $Directory -Name 'PSO - T2' -Subject 'jdupont' -Confirm:$false).AppliesTo.Count | Should -Be 2
            (Add-OADUCFineGrainedPasswordPolicySubject -Directory $Directory -Name 'PSO - T2' -Subject 'jdupont' -Confirm:$false).AppliesTo.Count | Should -Be 2 -Because 'it applies to it already'
            (Remove-OADUCFineGrainedPasswordPolicySubject -Directory $Directory -Name 'PSO - T2' -Subject 'T2-Admins' -Confirm:$false).AppliesTo.Count | Should -Be 1
            (Remove-OADUCFineGrainedPasswordPolicySubject -Directory $Directory -Name 'PSO - T2' -Subject 'CN=Gone,CN=Users,DC=corp,DC=contoso,DC=com' -Confirm:$false).AppliesTo.Count | Should -Be 1
            Remove-OADUCFineGrainedPasswordPolicy -Directory $Directory -Name 'PSO - T2' -Confirm:$false
            Get-OADUCFineGrainedPasswordPolicy -Directory $Directory -Name 'PSO - T2' | Should -BeNullOrEmpty
            Remove-OADUCFineGrainedPasswordPolicy -Directory $Directory -Name 'PSO - Tier 0 Admins' -Confirm:$false -ErrorVariable Problem -ErrorAction SilentlyContinue
            "$Problem" | Should -BeLike "*The password settings object 'PSO - Tier 0 Admins' is not deleted*protected from accidental deletion*"
            Set-OADUCFineGrainedPasswordPolicy -Directory $Directory -Name 'PSO - Nothing' -MinPasswordLength 1 -Confirm:$false -ErrorVariable Missing -ErrorAction SilentlyContinue
            "$Missing" | Should -BeLike "*No password settings object named 'PSO - Nothing'*"
            { Set-OADUCFineGrainedPasswordPolicy -Directory $Directory -Name 'PSO - Tier*' -NewName 'Y' -Confirm:$false } | Should -Throw '*renames one password settings object*'
            Set-OADUCFineGrainedPasswordPolicy -Directory $Directory -Name 'PSO - IT Staff' -Precedence 5 -MinPasswordAge 120.00:00:00 -Confirm:$false -ErrorVariable Refused -ErrorAction SilentlyContinue
            "$Refused" | Should -BeLike '*The minimum password age is shorter than the maximum password age.*'
        }
    }
}
