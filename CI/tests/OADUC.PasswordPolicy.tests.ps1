#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.5.0' }

# The password policies of a domain (OADUCPasswordPolicy.ps1, the model of HGPM, read only): the
# values of the directory, the PSO that applies to an account and why, the policies of a directory
# in memory and read over LDAP (mocked here; OADUC.Ldap.tests.ps1 reads a real domain controller),
# and the commands; on the accounts and the PSOs of the tests of HGPM (OADUC.PasswordPolicy.sample.json).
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
    }
}
