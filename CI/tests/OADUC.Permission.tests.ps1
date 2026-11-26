#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.5.0' }

# The permissions of an object (OADUCPermission.ps1, Get-OADUCObjectSecurity,
# Get-OADUCObjectPermission): the entries of its DACL in the words of Active Directory Users and
# Computers, the names of the schema and of the accounts, where an inherited entry comes from; the
# permissions of a directory in memory computed as a domain controller does; over LDAP mocked
# (OADUC.Ldap.tests.ps1 reads those of the lab).
BeforeDiscovery {
    $ModuleManifest = Join-Path $PSScriptRoot '..' '..' 'OADUC' 'OADUC.psd1'
    Get-Module OADUC | Remove-Module -Force
    Import-Module $ModuleManifest -Force
}

InModuleScope -ModuleName OADUC {
    BeforeAll {
        $SamplePath = Join-Path $PSScriptRoot '..' '..' 'OADUC' 'Samples' 'Directory.sample.json'
        $Domain = 'DC=corp,DC=contoso,DC=com'
        $ParisUsers = "OU=Users,OU=Paris,OU=Sites,$Domain"
        $DomainSid = 'S-1-5-21-1004336348-1177238915-682003330'
        $UserClass = [guid]'bf967aba-0de6-11d0-a285-00aa003049e2'
        $ResetPassword = [guid]'00299570-246d-11d0-a768-00aa006e0529'
        $Member = [guid]'bf9679c0-0de6-11d0-a285-00aa003049e2'
        $Names = Get-OADUCBuiltInSchemaGuid
        # An ACE: its type, flags, rights, account, object type and inherited object type.
        function New-TestAce {
            param([byte]$Type, [byte]$Flags, [uint32]$Mask, [string]$Sid = 'S-1-5-11', [guid]$Object = [guid]::Empty, [guid]$Inherited = [guid]::Empty)
            $ace = [OADUCAce]::new($Type, $Flags, $Mask, $Sid, $Object)
            $ace.InheritedObjectType = $Inherited
            $ace
        }
    }
    Describe 'Permissions in words' {
        AfterEach { $null = Set-OADUCLanguage -Language 'en-US' }

        It 'Says the access of an entry as Active Directory Users and Computers: <Expected>' -ForEach @(
            @{ Mask = 0xF01FF; Expected = 'Full control' }
            @{ Mask = 0x10000000; Expected = 'Full control' }
            @{ Mask = 0x20094; Expected = 'Read' }
            @{ Mask = 0x200BC; Expected = 'Read, Write' }
            @{ Mask = 0x10040; Expected = 'Delete subtree, Delete' }
            @{ Mask = 0xC0000; Expected = 'Modify permissions, Modify owner' }
            @{ Mask = 0x0; Expected = 'Special' }
        ) {
            Get-OADUCPermissionAccessText -Ace (New-TestAce 0 0 $Mask) -Names $Names | Should -Be $Expected
        }

        It 'Names what an object entry is for, by its rights: an extended right, a class, a property set, an attribute, a validated write' {
            Get-OADUCPermissionAccessText -Ace (New-TestAce 5 0 0x100 -Object $ResetPassword) -Names $Names | Should -Be 'Reset Password'
            Get-OADUCPermissionAccessText -Ace (New-TestAce 5 0 0x3 -Object $UserClass) -Names $Names | Should -Be 'Create User objects, Delete User objects'
            Get-OADUCPermissionAccessText -Ace (New-TestAce 5 0 0x30 -Object '77b5b886-944a-11d1-aebd-0000f80367c1') -Names $Names | Should -Be 'Read and write Personal Information'
            Get-OADUCPermissionAccessText -Ace (New-TestAce 5 0 0x20 -Object $Member) -Names $Names | Should -Be 'Write member' -Because 'member is an attribute when it is written'
            Get-OADUCPermissionAccessText -Ace (New-TestAce 5 0 0x8 -Object $Member) -Names $Names | Should -Be 'Add/Remove self as member' -Because 'and a validated write'
            Get-OADUCPermissionAccessText -Ace (New-TestAce 5 0 0x100 -Object '11111111-2222-3333-4444-555555555555') -Names $Names | Should -Be '11111111-2222-3333-4444-555555555555' -Because 'the forest does not name it'
            Get-OADUCPermissionAccessText -Ace (New-TestAce 5 0 0x14 -Object $Member) -Names $Names | Should -Be 'List contents, Read member'
        }

        It 'Says what an entry applies to: <Expected>' -ForEach @(
            @{ Flags = 0x00; Class = $false; Expected = 'This object only' }
            @{ Flags = 0x02; Class = $false; Expected = 'This object and all descendant objects' }
            @{ Flags = 0x0A; Class = $false; Expected = 'All descendant objects' }
            @{ Flags = 0x0A; Class = $true; Expected = 'Descendant User objects' }
            @{ Flags = 0x02; Class = $true; Expected = 'This object and descendant User objects' }
            @{ Flags = 0x06; Class = $false; Expected = 'This object and its child objects' }
            @{ Flags = 0x0E; Class = $false; Expected = 'Child objects only' }
            @{ Flags = 0x0E; Class = $true; Expected = 'Child User objects only' }
            @{ Flags = 0x12; Class = $false; Expected = 'This object and all descendant objects' }
        ) {
            $inherited = if ($Class) { $UserClass } else { [guid]::Empty }
            Get-OADUCPermissionScopeText -Ace (New-TestAce 5 $Flags 0x100 -Object $ResetPassword -Inherited $inherited) -Names $Names | Should -Be $Expected
        }

        It 'Speaks French' {
            $null = Set-OADUCLanguage -Language 'fr-FR'
            Get-OADUCPermissionAccessText -Ace (New-TestAce 5 0 0x100 -Object $ResetPassword) -Names $Names | Should -Be "R$([char]0xE9)initialiser le mot de passe"
            Get-OADUCPermissionAccessText -Ace (New-TestAce 5 0 0x1 -Object $UserClass) -Names $Names | Should -Be "Cr$([char]0xE9)er des objets Utilisateur"
            Get-OADUCPermissionScopeText -Ace (New-TestAce 5 0x0A 0x100 -Object $ResetPassword -Inherited $UserClass) -Names $Names | Should -Be 'Objets Utilisateur descendants'
            Get-OADUCPermissionAccessText -Ace (New-TestAce 0 0 0xF01FF) -Names $Names | Should -Be "Contr$([char]0xF4)le total"
        }
    }

    Describe 'Names of the schema and of the accounts' {
        It 'Knows the names Active Directory Users and Computers uses most, a GUID by each kind it is' {
            $Names[$UserClass]['Class'] | Should -Be 'user'
            $Names[$Member]['Attribute'] | Should -Be 'member'
            $Names[$Member]['ValidatedWrite'] | Should -Be 'Add/Remove self as member'
            $Names[$ResetPassword]['ExtendedRight'] | Should -Be 'Reset Password'
            Get-OADUCSchemaGuidText -Names $Names -Guid '4828cc14-1437-45bc-9b07-ad6f015e5f28' -Kind Class | Should -Be 'InetOrgPerson'
        }

        It 'Finds a GUID by its name and its kind, or takes a GUID as it is; says why a name is unknown' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            Find-OADUCSchemaGuid -Directory $Directory -Name 'USER' -Kind Class | Should -Be $UserClass
            Find-OADUCSchemaGuid -Directory $Directory -Name 'reset password' -Kind ExtendedRight | Should -Be $ResetPassword
            Find-OADUCSchemaGuid -Directory $Directory -Name "$Member" -Kind Class | Should -Be $Member
            { Find-OADUCSchemaGuid -Directory $Directory -Name 'Nothing' -Kind ExtendedRight, PropertySet } | Should -Throw "'Nothing' names no extended right nor property set of the forest of corp.contoso.com."
        }

        It 'Names the accounts as an ACL shows them: well-known, of the domain, of its objects; another SID as it is' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Found = $Directory.ResolveSidNames(@('S-1-5-18', 'S-1-5-32-544', 'S-1-1-0', "$DomainSid-512", "$DomainSid-1313", "$DomainSid-526", 'S-1-5-21-1-2-3-500'))
            $Found['S-1-5-18'] | Should -Be 'NT AUTHORITY\SYSTEM'
            $Found['S-1-5-32-544'] | Should -Be 'BUILTIN\Administrators' -Because 'not the account of the builtin domain of the sample'
            $Found['S-1-1-0'] | Should -Be 'Everyone'
            $Found["$DomainSid-512"] | Should -Be 'CORP\Domain Admins'
            $Found["$DomainSid-1313"] | Should -Be 'CORP\GG-Paris-Helpdesk'
            $Found["$DomainSid-526"] | Should -Be 'CORP\Key Admins' -Because 'an account every domain has, by its RID'
            $Found['S-1-5-21-1-2-3-500'] | Should -Be 'S-1-5-21-1-2-3-500' -Because 'another domain'
            Resolve-OADUCPrincipalSid -Directory $Directory -Principal 'CORP\GG-Paris-Helpdesk' | Should -Be "$DomainSid-1313"
            Resolve-OADUCPrincipalSid -Directory $Directory -Principal 'Admins du domaine' | Should -Be "$DomainSid-512"
            Resolve-OADUCPrincipalSid -Directory $Directory -Principal '*S-1-5-11' | Should -Be 'S-1-5-11'
            { Resolve-OADUCPrincipalSid -Directory $Directory -Principal 'Nobody' } | Should -Throw "*No object 'Nobody'*"
        }
    }

    Describe 'Entries described' {
        It 'Turns a described permission into its entry: its account, its rights, what it is for and applies to' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Ace = ConvertTo-OADUCAce -Directory $Directory -Permission @{ principal = 'GG-Paris-Helpdesk'; rights = @('ControlAccess'); objectType = 'Reset Password'; appliesTo = 'Descendants'; inheritedObjectType = 'user' }
            $Ace.Type | Should -Be ([OADUCAce]::AccessAllowedObject)
            $Ace.Flags | Should -Be 0x0A
            $Ace.Mask | Should -Be 0x100
            $Ace.Sid | Should -Be "$DomainSid-1313"
            $Ace.ObjectType | Should -Be $ResetPassword
            $Ace.InheritedObjectType | Should -Be $UserClass
            $Deny = ConvertTo-OADUCAce -Directory $Directory -Permission ([pscustomobject]@{ principal = 'Everyone'; type = 'Deny'; rights = @('Delete', 'DeleteTree') })
            $Deny.Type | Should -Be ([OADUCAce]::AccessDenied)
            $Deny.Flags | Should -Be 0
            $Deny.Mask | Should -Be 0x10040
            (ConvertTo-OADUCAce -Directory $Directory -Permission @{ principal = 'SYSTEM'; rights = 'GenericAll'; appliesTo = 'ThisAndDescendants' }).Mask | Should -Be 0xF01FF
            (ConvertTo-OADUCAce -Directory $Directory -Permission @{ principal = 'SELF'; rights = 'WriteProperty'; objectType = 'member' }).ObjectType | Should -Be $Member
            (ConvertTo-OADUCAce -Directory $Directory -Permission @{ principal = 'SELF'; rights = 'Self'; objectType = 'Add/Remove self as member' }).ObjectType | Should -Be $Member
        }

        It 'Says why a described permission is wrong' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            { ConvertTo-OADUCAce -Directory $Directory -Permission @{ rights = 'GenericAll' } } | Should -Throw 'A permission names no account (principal).'
            { ConvertTo-OADUCAce -Directory $Directory -Permission @{ principal = 'SYSTEM'; type = 'Maybe'; rights = 'GenericAll' } } | Should -Throw '*Allow or Deny*'
            { ConvertTo-OADUCAce -Directory $Directory -Permission @{ principal = 'SYSTEM'; rights = 'Everything' } } | Should -Throw "'Everything' is not a right*"
            { ConvertTo-OADUCAce -Directory $Directory -Permission @{ principal = 'SYSTEM' } } | Should -Throw '*gives no right*'
            { ConvertTo-OADUCAce -Directory $Directory -Permission @{ principal = 'SYSTEM'; rights = 'GenericAll'; appliesTo = 'Everywhere' } } | Should -Throw '*This, ThisAndDescendants, Descendants, Children, ThisAndChildren*'
            { ConvertTo-OADUCAce -Directory $Directory -Permission @{ principal = 'SYSTEM'; rights = 'ControlAccess'; objectType = 'Fly' } } | Should -Throw "'Fly' names no extended right*"
        }
    }

    Describe 'Permissions of a directory in memory' {
        It 'Gives the domain its own entries and its owner' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Security = Get-OADUCObjectSecurity -Directory $Directory -Identity $Domain
            $Security.Owner | Should -Be 'CORP\Domain Admins'
            $Security.OwnerSid | Should -Be "$DomainSid-512"
            $Security.InheritanceEnabled | Should -BeTrue
            @($Security.Permissions | Where-Object IsInherited).Count | Should -Be 0
            @($Security.Permissions | Where-Object Principal -EQ 'NT AUTHORITY\Authenticated Users').Access | Should -Be 'Read'
            @($Security.Permissions | Where-Object Principal -EQ 'NT AUTHORITY\ENTERPRISE DOMAIN CONTROLLERS').Access | Should -Be 'Replicating Directory Changes'
        }

        It 'Passes the entries of the containers on to their descendants, as a domain controller does, and says where they come from' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Alice = (Get-OADUCObjectSecurity -Directory $Directory -Identity "CN=Alice Martin,$ParisUsers").Permissions
            $Reset = @($Alice | Where-Object Access -EQ 'Reset Password')[0]
            $Reset.Principal | Should -Be 'CORP\GG-Paris-Helpdesk'
            $Reset.IsInherited | Should -BeTrue
            $Reset.InheritedFrom | Should -Be $ParisUsers
            $Reset.Ace.Flags -band [OADUCAce]::InheritOnly | Should -Be 0 -Because 'it applies to a user'
            @($Alice | Where-Object { $_.Principal -eq 'CORP\Enterprise Admins' })[0].InheritedFrom | Should -Be $Domain
            @($Alice | Where-Object { $_.Principal -eq 'CORP\Domain Admins' }).Count | Should -Be 0 -Because 'the entry of the domain applies to it only'
            $Group = @($Alice | Where-Object { $_.Access -eq 'Read' -and $_.AppliesTo -eq 'Descendant Group objects' })[0]
            $Group.Ace.Flags -band [OADUCAce]::InheritOnly | Should -Be ([OADUCAce]::InheritOnly) -Because 'it passes through a user to the groups below'
            $Laptops = Get-OADUCObjectPermission -Directory $Directory -Identity "OU=Laptops,OU=Workstations,OU=Paris,OU=Sites,$Domain" -Principal 'GG-Paris-Helpdesk'
            $Laptops.Access | Should -Be 'Create Computer objects, Delete Computer objects'
            $Laptops.InheritedFrom | Should -Be "OU=Workstations,OU=Paris,OU=Sites,$Domain"
        }

        It 'Keeps the entries of the domain out of a unit whose inheritance is disabled' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Tier0 = Get-OADUCObjectSecurity -Directory $Directory -Identity "OU=Tier 0,$Domain"
            $Tier0.InheritanceEnabled | Should -BeFalse
            @($Tier0.Permissions | Where-Object IsInherited).Count | Should -Be 0
            $Admins = (Get-OADUCObjectSecurity -Directory $Directory -Identity "OU=Admin Accounts,OU=Tier 0,$Domain").Permissions
            @($Admins.Principal) | Should -Not -Contain 'BUILTIN\Pre-Windows 2000 Compatible Access'
            @($Admins | Where-Object Principal -EQ 'CORP\Domain Admins')[0].InheritedFrom | Should -Be "OU=Tier 0,$Domain"
        }

        It 'Shows the protection from accidental deletion as Active Directory Users and Computers writes it' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Directory.SetDeletionProtection($Directory.FindObject($ParisUsers), $true)
            $Users = (Get-OADUCObjectSecurity -Directory $Directory -Identity $ParisUsers).Permissions
            $Users[0].Type | Should -Be 'Deny' -Because 'the denied entries first'
            $Users[0].Principal | Should -Be 'Everyone'
            $Users[0].Access | Should -Be 'Delete subtree, Delete'
            $Paris = (Get-OADUCObjectSecurity -Directory $Directory -Identity "OU=Paris,OU=Sites,$Domain").Permissions
            @($Paris | Where-Object Type -EQ 'Deny').Access | Should -Be 'Delete all child objects' -Because 'on the container of the one protected'
        }

        It 'Gives the permissions of the objects piped, those of an account, those set on the object; says why an object is not read' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            @(Get-OADUCObject -Directory $Directory -Container $ParisUsers -Type User | Get-OADUCObjectSecurity -Directory $Directory).Count | Should -BeGreaterThan 1
            @(Get-OADUCObjectPermission -Directory $Directory -Identity "CN=Alice Martin,$ParisUsers" -Explicit).Count | Should -Be 0
            @(Get-OADUCObjectPermission -Directory $Directory -Identity "CN=Alice Martin,$ParisUsers" -Principal 'CORP\GG-Paris-*').Count | Should -Be 3
            @(Get-OADUCObjectPermission -Directory $Directory -Identity "CN=Alice Martin,$ParisUsers" -Principal "$DomainSid-1313").Count | Should -Be 3
            Get-OADUCObjectSecurity -Directory $Directory -Identity 'Nobody' -ErrorVariable Problem -ErrorAction SilentlyContinue
            "$Problem" | Should -BeLike "*No object 'Nobody'*"
        }
    }

    Describe 'Permissions over LDAP' {
        BeforeAll {
            $Ldap = [OADUCLdapDirectory]::new('corp.contoso.com', $Domain, 'dc1.corp.contoso.com', 'Active Directory')
            $Ldap.NetBiosName = 'CORP'
        }

        It 'Reads the names of the schema and of the extended rights; those of Active Directory Users and Computers win' {
            Mock New-OADUCDirectoryConnection { [pscustomobject]@{} | Add-Member -MemberType ScriptMethod -Name Dispose -Value { } -PassThru }
            Mock Invoke-OADUCLdapSearch -ParameterFilter { $SearchBase -eq '' } {
                [pscustomobject]@{ DistinguishedName = ''; Attributes = @{ schemaNamingContext = @('CN=Schema,CN=Configuration,DC=corp,DC=contoso,DC=com'); configurationNamingContext = @('CN=Configuration,DC=corp,DC=contoso,DC=com') } }
            }
            Mock Invoke-OADUCLdapSearch -ParameterFilter { $SearchBase -like 'CN=Schema,*' } {
                [pscustomobject]@{ Attributes = @{ lDAPDisplayName = @('user'); schemaIDGUID = @(, ([guid]'bf967aba-0de6-11d0-a285-00aa003049e2').ToByteArray()); objectClass = @('top', 'classSchema') } }
                [pscustomobject]@{ Attributes = @{ lDAPDisplayName = @('msLAPS-Password'); schemaIDGUID = @(, ([guid]'aaaaaaaa-0000-0000-0000-000000000001').ToByteArray()); objectClass = @('top', 'attributeSchema') } }
            }
            Mock Invoke-OADUCLdapSearch -ParameterFilter { $SearchBase -like 'CN=Extended-Rights,*' } {
                [pscustomobject]@{ Attributes = @{ displayName = @('User Force Change Password'); rightsGuid = @('00299570-246d-11d0-a768-00aa006e0529'); validAccesses = @('256') } }
                [pscustomobject]@{ Attributes = @{ displayName = @('Read LAPS'); rightsGuid = @('aaaaaaaa-0000-0000-0000-000000000002'); validAccesses = @('304') } }
            }
            $Read = $Ldap.GetSchemaGuids()
            $Read[[guid]'aaaaaaaa-0000-0000-0000-000000000001']['Attribute'] | Should -Be 'msLAPS-Password'
            $Read[[guid]'aaaaaaaa-0000-0000-0000-000000000002']['PropertySet'] | Should -Be 'Read LAPS'
            $Read[[guid]'aaaaaaaa-0000-0000-0000-000000000002']['ExtendedRight'] | Should -Be 'Read LAPS' -Because 'validAccesses 304: read, write and control access'
            $Read[$ResetPassword]['ExtendedRight'] | Should -Be 'Reset Password' -Because 'as Active Directory Users and Computers names it, not as Samba AD does'
            $Ldap.GetSchemaGuids() | Should -Be $Read -Because 'read once'
            Should -Invoke Invoke-OADUCLdapSearch -Times 1 -Exactly -ParameterFilter { $SearchBase -like 'CN=Schema,*' -and $BinaryAttribute -contains 'schemaIDGUID' }
        }

        It 'Names the accounts of the domain and the well-known ones' {
            $script:TestDomainSid = $DomainSid
            Mock New-OADUCDirectoryConnection { [pscustomobject]@{} | Add-Member -MemberType ScriptMethod -Name Dispose -Value { } -PassThru }
            Mock Invoke-OADUCLdapSearch -ParameterFilter { $SearchBase -eq $Domain } {
                [pscustomobject]@{ Attributes = @{ objectSid = @(, [OADUCSecurityDescriptor]::ConvertSidToBytes($script:TestDomainSid)) } }
            }
            Mock Resolve-OADUCDomainSid { $result = @{}; foreach ($value in $Sid) { $result[$value] = if ($value -like '*-1104') { 'helpdesk' } else { $value } }; $result }
            $Found = $Ldap.ResolveSidNames(@('S-1-5-18', "$DomainSid-1104", "$DomainSid-527", 'S-1-5-21-9-9-9-1000'))
            $Found['S-1-5-18'] | Should -Be 'NT AUTHORITY\SYSTEM'
            $Found["$DomainSid-1104"] | Should -Be 'CORP\helpdesk'
            $Found["$DomainSid-527"] | Should -Be 'CORP\Enterprise Key Admins' -Because 'a domain without it (Samba AD) still names it'
            $Found['S-1-5-21-9-9-9-1000'] | Should -Be 'S-1-5-21-9-9-9-1000'
            Should -Invoke Resolve-OADUCDomainSid -Times 1 -Exactly -ParameterFilter { $Sid -notcontains 'S-1-5-18' }
        }

        It 'Reads the permissions of an object and where its inherited ones come from, up to the domain' {
            $script:TestDescriptors = @{}
            $Inherited = New-TestAce 5 0x1A 0x100 'S-1-5-11' $ResetPassword $UserClass
            $Own = New-TestAce 5 0x0A 0x100 'S-1-5-11' $ResetPassword $UserClass
            foreach ($Pair in @(@("CN=Zoe,$ParisUsers", $Inherited), @($ParisUsers, $Inherited), @("OU=Paris,OU=Sites,$Domain", $Own))) {
                $Descriptor = [OADUCSecurityDescriptor]::new()
                $Descriptor.Owner = "$DomainSid-512"
                $Descriptor.Dacl = [System.Collections.Generic.List[OADUCAce]]::new()
                $Descriptor.Dacl.Add($Pair[1])
                $script:TestDescriptors[$Pair[0]] = $Descriptor
            }
            Mock Get-OADUCDomainSecurityDescriptor { $script:TestDescriptors[$DistinguishedName] }
            Mock New-OADUCDirectoryConnection { [pscustomobject]@{} | Add-Member -MemberType ScriptMethod -Name Dispose -Value { } -PassThru }
            Mock Resolve-OADUCLdapSidName { $result = @{}; foreach ($value in $Sid) { $result[$value] = "name of $value" }; $result }
            $Ldap.SchemaGuids = Get-OADUCBuiltInSchemaGuid
            $Security = ConvertTo-OADUCObjectSecurity -Directory $Ldap -DistinguishedName "CN=Zoe,$ParisUsers" -Source
            $Security.Owner | Should -Be "name of $DomainSid-512"
            $Security.Permissions[0].Access | Should -Be 'Reset Password'
            $Security.Permissions[0].InheritedFrom | Should -Be "OU=Paris,OU=Sites,$Domain" -Because 'the nearest container that has it as its own'
            Should -Invoke Get-OADUCDomainSecurityDescriptor -Times 3 -Exactly
        }
    }
}
