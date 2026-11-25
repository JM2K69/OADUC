#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.5.0' }

# The objects New makes (OADUCNewObject.ps1, NewObject and NewOrganizationalUnit of the directory,
# New-OADUCUser, -Group, -Computer, -Contact, -OrganizationalUnit): in memory on the sample, as a
# domain controller would; over LDAP mocked, the requests, the deletion of a user whose password
# is refused, the protection from accidental deletion and the audit log (OADUC.Ldap.tests.ps1
# makes them in the test OU of a real domain controller).
BeforeDiscovery {
    $ModuleManifest = Join-Path $PSScriptRoot '..' '..' 'OADUC' 'OADUC.psd1'
    Get-Module OADUC | Remove-Module -Force
    Import-Module $ModuleManifest -Force
}

InModuleScope -ModuleName OADUC {
    BeforeAll {
        $SamplePath = Join-Path $PSScriptRoot '..' '..' 'OADUC' 'Samples' 'Directory.sample.json'
        $Paris = 'OU=Users,OU=Paris,OU=Sites,DC=corp,DC=contoso,DC=com'
        function ConvertTo-TestSecureString {
            param([string]$Text)
            $Secure = [securestring]::new()
            foreach ($Character in $Text.ToCharArray()) { $Secure.AppendChar($Character) }
            $Secure
        }
        # A connection that keeps what is sent to it in $script:Requests (the kind, the DN, the
        # values by attribute, the password as its text), and refuses the requests of the kinds in
        # $script:Refuse with the result code given.
        function New-TestConnection {
            [pscustomobject]@{} | Add-Member -MemberType ScriptMethod -Name Dispose -Value { } -PassThru |
                Add-Member -MemberType ScriptMethod -Name SendRequest -Value {
                    param($Request)
                    $Kind = $Request.GetType().Name -replace 'Request$', ''
                    $Values = [ordered]@{}
                    if ($Kind -eq 'Add') { foreach ($Attribute in $Request.Attributes) { $Values[$Attribute.Name] = "$($Attribute[0])" } }
                    if ($Kind -eq 'Modify') {
                        foreach ($Modification in $Request.Modifications) {
                            $Values[$Modification.Name] = if ($Modification.Name -eq 'unicodePwd') { [System.Text.Encoding]::Unicode.GetString([byte[]]$Modification[0]) } else { "$($Modification[0])" }
                        }
                    }
                    $script:Requests.Add([pscustomobject]@{ Kind = $Kind; DistinguishedName = $Request.DistinguishedName; Class = $(if ($Kind -eq 'Add') { $Request.Attributes | Where-Object Name -EQ 'objectClass' | ForEach-Object { "$($_[0])" } }); Values = $Values })
                    if ($script:Refuse.ContainsKey($Kind)) {
                        $Problem = [System.Exception]::new('Refused')
                        $Problem | Add-Member -NotePropertyName Response -NotePropertyValue ([pscustomobject]@{ ResultCode = $script:Refuse[$Kind]; ErrorMessage = "0000052D: $($script:Refuse[$Kind])" })
                        throw $Problem
                    }
                } -PassThru
        }
    }

    Describe 'Objects made in memory' {
        BeforeEach { $Directory = Import-OADUCDirectory -Path $SamplePath }

        It 'Makes a user with its password: enabled, a SID after the last one of the domain, found as its account' {
            $User = [OADUCUser]@{ Name = 'Zoe Martin'; ObjectClass = 'user'; SamAccountName = 'zmartin'; UserPrincipalName = 'zmartin@corp.contoso.com'; GivenName = 'Zoe'; Surname = 'Martin' }
            $Made = $Directory.NewObject($Paris, $User, (ConvertTo-TestSecureString 'Kp7#Wq2@xyzQ'), $true)
            $Made.DistinguishedName | Should -Be "CN=Zoe Martin,$Paris"
            $Made.IsDisabled | Should -BeFalse
            $Made.UserAccountControl | Should -Be 0x200
            $Made.PasswordLastSet | Should -BeNullOrEmpty -Because 'to change at the next logon'
            $Made.ObjectSid | Should -Be 'S-1-5-21-1004336348-1177238915-682003330-1402'
            $Made.ObjectGuid | Should -Not -BeNullOrEmpty
            $Directory.FindAccount('zmartin') | Should -Be $Made
            @($Directory.GetObjects($Paris, $false).Name) | Should -Contain 'Zoe Martin'
            (Get-OADUCPasswordPolicyStore -Directory $Directory).ResolveAccount('zmartin').PrimaryGroup | Should -BeLike 'CN=Domain Users,*' -Because 'the policies read the directory again'
        }

        It 'Makes a user without a password disabled, one that never expires, and none with a password the policy refuses' {
            $Made = $Directory.NewObject($Paris, [OADUCUser]@{ Name = 'No Password'; ObjectClass = 'user'; SamAccountName = 'nopass' }, $null, $false)
            $Made.IsDisabled | Should -BeTrue
            $Made.UserAccountControl | Should -Be 0x202
            $Never = $Directory.NewObject($Paris, [OADUCUser]@{ Name = 'Service'; ObjectClass = 'user'; SamAccountName = 'svc-x'; PasswordNeverExpires = $true }, (ConvertTo-TestSecureString 'Kp7#Wq2@xyzQ'), $false)
            $Never.UserAccountControl | Should -Be 0x10200
            { $Directory.NewObject($Paris, [OADUCUser]@{ Name = 'Short'; ObjectClass = 'user'; SamAccountName = 'short' }, (ConvertTo-TestSecureString 'Kp7#'), $false) } |
                Should -Throw '*asks 10 characters at least*'
            { $Directory.FindAccount('short') } | Should -Throw '*No user or computer*' -Because 'nothing is left'
        }

        It 'Makes a group of its scope and type, a computer, a contact' {
            $Group = [OADUCGroup]@{ Name = 'GL-Paris-Print'; ObjectClass = 'group'; SamAccountName = 'GL-Paris-Print' }
            $Group.SetGroupType([int](0x4 -bor 0x80000000))
            $Made = $Directory.NewObject('OU=Groups,OU=Paris,OU=Sites,DC=corp,DC=contoso,DC=com', $Group, $null, $false)
            $Made.Scope | Should -Be ([OADUCGroupScope]::DomainLocal)
            $Made.IsSecurity | Should -BeTrue
            $Computer = $Directory.NewObject('OU=Workstations,OU=Paris,OU=Sites,DC=corp,DC=contoso,DC=com', [OADUCComputer]@{ Name = 'PAR-WS-003'; ObjectClass = 'computer'; SamAccountName = 'PAR-WS-003$' }, $null, $false)
            $Computer.UserAccountControl | Should -Be 0x1020
            $Computer.PrimaryGroupId | Should -Be 515
            $Contact = $Directory.NewObject($Paris, [OADUCContact]@{ Name = 'Ann Lee'; ObjectClass = 'contact'; Mail = 'ann.lee@fabrikam.com' }, $null, $false)
            $Contact.ObjectSid | Should -BeNullOrEmpty -Because 'a contact has no SID'
        }

        It 'Refuses <Case>' -ForEach @(
            @{ Case = 'an object without a name'; Object = { [OADUCUser]@{ Name = ' '; ObjectClass = 'user'; SamAccountName = 'x' } }; Message = '*name is required*' }
            @{ Case = 'a user without an account name'; Object = { [OADUCUser]@{ Name = 'X'; ObjectClass = 'user' } }; Message = '*account name (pre-Windows 2000) is required*' }
            @{ Case = 'an account name too long'; Object = { [OADUCUser]@{ Name = 'X'; ObjectClass = 'user'; SamAccountName = 'abcdefghijklmnopqrstu' } }; Message = '*has more than 20 characters*' }
            @{ Case = 'an account name with a character it cannot hold'; Object = { [OADUCGroup]@{ Name = 'X'; ObjectClass = 'group'; SamAccountName = 'a:b' } }; Message = '*holds a character it cannot*' }
            @{ Case = 'a computer whose account name does not end with $'; Object = { [OADUCComputer]@{ Name = 'X'; ObjectClass = 'computer'; SamAccountName = 'X' } }; Message = '*of a computer ends with $*' }
            @{ Case = 'a user logon name that is not name@suffix'; Object = { [OADUCUser]@{ Name = 'X'; ObjectClass = 'user'; SamAccountName = 'x'; UserPrincipalName = 'x' } }; Message = "*user logon name 'x' is not name@suffix*" }
            @{ Case = 'an object of another class'; Object = { [OADUCObject]@{ Name = 'X'; ObjectClass = 'printQueue' } }; Message = "*class 'printQueue' is not made here*" }
            @{ Case = 'an object of the name of another'; Object = { [OADUCUser]@{ Name = 'Alice Martin'; ObjectClass = 'user'; SamAccountName = 'amartin9' } }; Message = "*An object named 'Alice Martin' already exists in $Paris*" }
            @{ Case = 'the account name of another'; Object = { [OADUCUser]@{ Name = 'Other'; ObjectClass = 'user'; SamAccountName = 'AMARTIN' } }; Message = "*account name 'AMARTIN' is already the one of CN=Alice Martin,*" }
        ) {
            { $Directory.NewObject($Paris, (& $Object), $null, $false) } | Should -Throw $Message
        }

        It 'Refuses a container the directory does not have, and a directory read only' {
            { $Directory.NewObject('OU=Nowhere,DC=corp,DC=contoso,DC=com', [OADUCContact]@{ Name = 'X'; ObjectClass = 'contact' }, $null, $false) } | Should -Throw '*container OU=Nowhere,DC=corp,DC=contoso,DC=com is not in the directory*'
            $Directory.IsReadOnly = $true
            { $Directory.NewObject($Paris, [OADUCContact]@{ Name = 'X'; ObjectClass = 'contact' }, $null, $false) } | Should -Throw '*read only*'
        }

        It 'Makes an organizational unit in the tree, by name, and none of the name of another' {
            $Unit = $Directory.NewOrganizationalUnit('OU=Sites,DC=corp,DC=contoso,DC=com', 'Bordeaux', 'The site of Bordeaux', $true)
            $Unit.DistinguishedName | Should -Be 'OU=Bordeaux,OU=Sites,DC=corp,DC=contoso,DC=com'
            $Unit.Kind | Should -Be ([OADUCContainerKind]::OrganizationalUnit)
            $Unit.Description | Should -Be 'The site of Bordeaux'
            @($Directory.FindContainer('OU=Sites,DC=corp,DC=contoso,DC=com').Children.Name) | Should -Be @('Bordeaux', 'Lyon', 'Paris')
            { $Directory.NewOrganizationalUnit('OU=Sites,DC=corp,DC=contoso,DC=com', 'lyon', '', $true) } | Should -Throw "*An object named 'lyon' already exists*"
            { $Directory.NewOrganizationalUnit('OU=Nowhere,DC=corp,DC=contoso,DC=com', 'X', '', $true) } | Should -Throw '*is not in the tree*'
            { $Directory.NewOrganizationalUnit('DC=corp,DC=contoso,DC=com', ' ', '', $true) } | Should -Throw '*name is required*'
        }
    }

    Describe 'Objects made over LDAP' {
        BeforeEach {
            $Ldap = [OADUCLdapDirectory]::new('corp.contoso.com', 'DC=corp,DC=contoso,DC=com', 'dc1.corp.contoso.com', 'Samba AD')
            $script:Requests = [System.Collections.Generic.List[object]]::new()
            $script:Refuse = @{}
            Mock New-OADUCDirectoryConnection { New-TestConnection }
            Mock Invoke-OADUCLdapSearch { [pscustomobject]@{ DistinguishedName = $SearchBase; Attributes = @{ objectClass = [string[]]@('top', 'user'); name = [string[]]@('Zoe Martin'); sAMAccountName = [string[]]@('zmartin') } } }
            Mock Write-OADUCAuditEntry { }
            Mock Write-OADUCLogEntry { }
        }

        It 'Adds a user disabled, then gives it its password and enables it, and says it in the audit log without the password' {
            $User = [OADUCUser]@{ Name = 'Zoe Martin'; ObjectClass = 'user'; SamAccountName = 'zmartin'; UserPrincipalName = 'zmartin@corp.contoso.com'; GivenName = 'Zoe'; Surname = 'Martin'; DisplayName = 'Zoe Martin' }
            $Made = $Ldap.NewObject($Paris, $User, (ConvertTo-TestSecureString 'Kp7#Wq2@xyzQ'), $true)
            $Made.SamAccountName | Should -Be 'zmartin' -Because 'the user as the domain controller has it'
            @($script:Requests.Kind) | Should -Be @('Add', 'Modify')
            $script:Requests[0].DistinguishedName | Should -Be "CN=Zoe Martin,$Paris"
            $script:Requests[0].Class | Should -Be 'user'
            $script:Requests[0].Values.sAMAccountName | Should -Be 'zmartin'
            $script:Requests[0].Values.givenName | Should -Be 'Zoe'
            $script:Requests[0].Values.userAccountControl | Should -Be '514' -Because 'disabled until it has its password'
            $script:Requests[1].Values.unicodePwd | Should -BeExactly '"Kp7#Wq2@xyzQ"'
            $script:Requests[1].Values.pwdLastSet | Should -Be '0'
            $script:Requests[1].Values.userAccountControl | Should -Be '512'
            Should -Invoke Write-OADUCAuditEntry -Times 1 -Exactly -ParameterFilter {
                $Action -eq 'NewUser' -and $Target -eq "CN=Zoe Martin,$Paris" -and $Details.sAMAccountName -eq 'zmartin' -and $Details.Enabled -and $Details.MustChangePassword -and (ConvertTo-Json $Details -Compress) -notmatch 'Kp7'
            }
        }

        It 'Deletes the user again when its password is refused, and says why' {
            $script:Refuse = @{ Modify = 'ConstraintViolation' }
            { $Ldap.NewObject($Paris, [OADUCUser]@{ Name = 'Zoe Martin'; ObjectClass = 'user'; SamAccountName = 'zmartin' }, (ConvertTo-TestSecureString 'Kp7#'), $false) } |
                Should -Throw '*The password of Zoe Martin was refused: a value does not meet the rules of the domain*'
            @($script:Requests.Kind) | Should -Be @('Add', 'Modify', 'Delete')
            $script:Requests[2].DistinguishedName | Should -Be "CN=Zoe Martin,$Paris"
            Should -Invoke Write-OADUCAuditEntry -Times 0 -Exactly
        }

        It 'Says when an object of the name is there, or the container is not' {
            $script:Refuse = @{ Add = 'EntryAlreadyExists' }
            { $Ldap.NewObject($Paris, [OADUCContact]@{ Name = 'Ann Lee'; ObjectClass = 'contact' }, $null, $false) } | Should -Throw "*An object named 'Ann Lee' already exists in $Paris*"
            $script:Refuse = @{ Add = 'NoSuchObject' }
            { $Ldap.NewObject($Paris, [OADUCContact]@{ Name = 'Ann Lee'; ObjectClass = 'contact' }, $null, $false) } | Should -Throw "*The container $Paris is not in the directory*"
        }

        It 'Adds a group with its groupType, a computer as dsa.msc makes it, a contact' {
            $Group = [OADUCGroup]@{ Name = 'GL-Paris-Print'; ObjectClass = 'group'; SamAccountName = 'GL-Paris-Print' }
            $Group.SetGroupType([int](0x4 -bor 0x80000000))
            $null = $Ldap.NewObject($Paris, $Group, $null, $false)
            $script:Requests[0].Values.groupType | Should -Be '-2147483644'
            $null = $Ldap.NewObject($Paris, [OADUCComputer]@{ Name = 'PAR-WS-003'; ObjectClass = 'computer'; SamAccountName = 'PAR-WS-003$' }, $null, $false)
            $script:Requests[1].Class | Should -Be 'computer'
            $script:Requests[1].Values.userAccountControl | Should -Be '4128'
            $null = $Ldap.NewObject($Paris, [OADUCContact]@{ Name = 'Ann Lee'; ObjectClass = 'contact'; Mail = 'ann.lee@fabrikam.com' }, $null, $false)
            $script:Requests[2].Values.mail | Should -Be 'ann.lee@fabrikam.com'
            $script:Requests.Count | Should -Be 3 -Because 'one request each'
            Should -Invoke Write-OADUCAuditEntry -Times 1 -Exactly -ParameterFilter { $Action -eq 'NewComputer' -and $ObjectClass -eq 'computer' }
        }

        It 'Adds an organizational unit protected from accidental deletion' {
            Mock Set-OADUCDomainDeletionProtection { }
            $Unit = $Ldap.NewOrganizationalUnit('DC=corp,DC=contoso,DC=com', 'Lyon', 'The site of Lyon', $true)
            $Unit.DistinguishedName | Should -Be 'OU=Lyon,DC=corp,DC=contoso,DC=com'
            $script:Requests[0].Class | Should -Be 'organizationalUnit'
            $script:Requests[0].Values.description | Should -Be 'The site of Lyon'
            Should -Invoke Set-OADUCDomainDeletionProtection -Times 1 -Exactly -ParameterFilter { $DistinguishedName -eq 'OU=Lyon,DC=corp,DC=contoso,DC=com' -and $Protected }
            Should -Invoke Write-OADUCAuditEntry -Times 1 -Exactly -ParameterFilter { $Action -eq 'NewOrganizationalUnit' -and $Details.ProtectedFromAccidentalDeletion }
            $Ldap.Domain.Children.Name | Should -Contain 'Lyon'
        }

        It 'Asks the add-ons before making anything' {
            Mock Invoke-OADUCAddOnBeforeChange { throw 'Contoso: a ticket is required.' }
            { $Ldap.NewObject($Paris, [OADUCContact]@{ Name = 'Ann Lee'; ObjectClass = 'contact' }, $null, $false) } | Should -Throw '*a ticket is required*'
            { $Ldap.NewOrganizationalUnit('DC=corp,DC=contoso,DC=com', 'Lyon', '', $true) } | Should -Throw '*a ticket is required*'
            $script:Requests.Count | Should -Be 0
        }
    }

    Describe 'Protection from accidental deletion' {
        It 'Denies Everyone to delete the object, and to delete the objects of its container; once' {
            $Descriptor = {
                $New = [OADUCSecurityDescriptor]::new()
                $New.Owner = 'S-1-5-32-544'; $New.Group = 'S-1-5-32-544'
                $New.Control = [OADUCSecurityDescriptor]::DaclPresent -bor [OADUCSecurityDescriptor]::SelfRelative
                $New.Dacl = [System.Collections.Generic.List[OADUCAce]]::new()
                $New.AddAce([OADUCAce]::new([OADUCAce]::AccessAllowed, 0, 0xF01FF, 'S-1-5-32-544', [guid]::Empty))
                $New
            }
            $script:Descriptors = @{ 'OU=Lyon,DC=corp,DC=contoso,DC=com' = (& $Descriptor); 'DC=corp,DC=contoso,DC=com' = (& $Descriptor) }
            $script:Written = [System.Collections.Generic.List[object]]::new()
            Mock Get-OADUCDomainSecurityDescriptor { $script:Descriptors[$DistinguishedName] }
            Mock Set-OADUCDomainDacl { $script:Written.Add([pscustomobject]@{ Dn = $DistinguishedName; Descriptor = $Descriptor }); $script:Descriptors[$DistinguishedName] = $Descriptor }
            Set-OADUCDomainDeletionProtection -Connection ([pscustomobject]@{}) -DistinguishedName 'OU=Lyon,DC=corp,DC=contoso,DC=com' -Protected $true
            @($script:Written.Dn) | Should -Be @('OU=Lyon,DC=corp,DC=contoso,DC=com', 'DC=corp,DC=contoso,DC=com')
            Test-OADUCDeletionProtection -Descriptor $script:Written[0].Descriptor | Should -BeTrue
            @($script:Written[1].Descriptor.Dacl | Where-Object { $_.Type -eq [OADUCAce]::AccessDenied -and $_.Sid -eq 'S-1-1-0' -and $_.Mask -eq 2 }).Count | Should -Be 1 -Because 'Delete all child objects on its container'
            Set-OADUCDomainDeletionProtection -Connection ([pscustomobject]@{}) -DistinguishedName 'OU=Lyon,DC=corp,DC=contoso,DC=com' -Protected $true
            $script:Written.Count | Should -Be 2 -Because 'already protected'
            Set-OADUCDomainDeletionProtection -Connection ([pscustomobject]@{}) -DistinguishedName 'OU=Lyon,DC=corp,DC=contoso,DC=com' -Protected $false
            Test-OADUCDeletionProtection -Descriptor $script:Written[2].Descriptor | Should -BeFalse
        }
    }

    Describe 'Commands' {
        BeforeEach { $Directory = Import-OADUCDirectory -Path $SamplePath }

        It 'Makes a user: its account names made from its names, a password generated given once, enabled' {
            $Made = New-OADUCUser -Directory $Directory -Path $Paris -Name 'Zoe Martin' -GivenName Zoe -Surname Martin -AccountPassword (ConvertTo-TestSecureString 'Kp7#Wq2@xyzQ')
            $Made.SamAccountName | Should -Be 'ZoeMartin'
            $Made.UserPrincipalName | Should -Be 'ZoeMartin@corp.contoso.com'
            $Made.DisplayName | Should -Be 'Zoe Martin'
            $Made.IsDisabled | Should -BeFalse
            (New-OADUCUser -Directory $Directory -Path $Paris -Name 'Yann Le Goff' -UserPrincipalName 'ylegoff@corp.contoso.com').SamAccountName | Should -Be 'ylegoff'
            $Generated = New-OADUCUser -Directory $Directory -Path 'OU=Admin Accounts,OU=Tier 0,DC=corp,DC=contoso,DC=com' -Name 'Bob Durand (T0)' -SamAccountName 'adm-t0-bdurand' -GeneratePassword -ChangePasswordAtLogon
            $Generated.PSObject.TypeNames[0] | Should -Be 'OADUC.GeneratedPassword'
            $Generated.Password.Length | Should -BeGreaterOrEqual 16
            $Generated.MustChangePassword | Should -BeTrue
            $Directory.FindAccount('adm-t0-bdurand').IsDisabled | Should -BeFalse
            $Directory.FindAccount('adm-t0-bdurand').PasswordLastSet | Should -BeNullOrEmpty
            (New-OADUCUser -Directory $Directory -Path $Paris -Name 'Off' -SamAccountName 'off' -GeneratePassword -Disabled).SamAccountName | Should -Be 'off'
            $Directory.FindAccount('off').IsDisabled | Should -BeTrue
            New-OADUCUser -Directory $Directory -Path $Paris -Name 'Nobody' -WhatIf
            { $Directory.FindAccount('Nobody') } | Should -Throw '*No user or computer*'
            New-OADUCUser -Directory $Directory -Path $Paris -Name 'Zoe Martin' -ErrorVariable Twice -ErrorAction SilentlyContinue
            "$Twice" | Should -BeLike "*An object named 'Zoe Martin' already exists*"
            { New-OADUCUser -Directory $Directory -Server 'dc1' -Path $Paris -Name 'X' } | Should -Throw '*not both*'
        }

        It 'Makes a group, a computer, a contact and an organizational unit' {
            $Group = New-OADUCGroup -Directory $Directory -Path 'OU=Groups,OU=Paris,OU=Sites,DC=corp,DC=contoso,DC=com' -Name 'Paris Print' -GroupScope Universal -GroupCategory Distribution
            $Group.SamAccountName | Should -Be 'Paris Print'
            $Group.Scope | Should -Be ([OADUCGroupScope]::Universal)
            $Group.IsSecurity | Should -BeFalse
            (New-OADUCComputer -Directory $Directory -Path 'OU=Workstations,OU=Paris,OU=Sites,DC=corp,DC=contoso,DC=com' -Name 'par-ws-0003-longname').SamAccountName | Should -Be 'PAR-WS-0003-LON$' -Because 'the name in capitals, 15 characters, and $'
            (New-OADUCComputer -Directory $Directory -Path 'CN=Computers,DC=corp,DC=contoso,DC=com' -Name 'lab01' -SamAccountName 'LAB01$').SamAccountName | Should -Be 'LAB01$'
            $Contact = New-OADUCContact -Directory $Directory -Path $Paris -Name 'Ann Lee' -GivenName Ann -Surname Lee -EmailAddress 'ann.lee@fabrikam.com'
            $Contact | Should -BeOfType ([OADUCContact])
            $Contact.DisplayName | Should -Be 'Ann Lee'
            $Unit = New-OADUCOrganizationalUnit -Directory $Directory -Path 'OU=Sites,DC=corp,DC=contoso,DC=com' -Name 'Nantes' -Description 'The site of Nantes'
            $Unit | Should -BeOfType ([OADUCContainer])
            $Directory.FindContainer('OU=Nantes,OU=Sites,DC=corp,DC=contoso,DC=com') | Should -Not -BeNullOrEmpty
            New-OADUCOrganizationalUnit -Directory $Directory -Path 'OU=Sites,DC=corp,DC=contoso,DC=com' -Name 'Rennes' -WhatIf
            $Directory.FindContainer('OU=Rennes,OU=Sites,DC=corp,DC=contoso,DC=com') | Should -BeNullOrEmpty
        }
    }
}
