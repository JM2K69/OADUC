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
            $Directory = Import-OADUCDirectory -Path $SamplePath
            Find-OADUCSchemaGuid -Directory $Directory -Name "R$([char]0xE9)initialiser le mot de passe" -Kind ExtendedRight | Should -Be $ResetPassword -Because 'an extended right by its name in the language of the interface too'
            Find-OADUCSchemaGuid -Directory $Directory -Name 'Reset Password' -Kind ExtendedRight | Should -Be $ResetPassword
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

    Describe 'Changes of the permissions' {
        BeforeAll {
            $Lyon = "OU=Users,OU=Lyon,OU=Sites,$Domain"
            $LyonSite = "OU=Lyon,OU=Sites,$Domain"
            $LyonWorkstations = "OU=Workstations,OU=Lyon,OU=Sites,$Domain"
            $Own = { param($Directory, [string]$Dn) @((Get-OADUCObjectSecurity -Directory $Directory -Identity $Dn).Permissions | Where-Object { -not $_.IsInherited }) }
        }

        It 'Adds an entry set on the object, the denied ones first, once; its descendants inherit it' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Added = Add-OADUCObjectPermission -Directory $Directory -Identity $LyonSite -Principal 'GG-Paris-Helpdesk' -Rights ControlAccess -ObjectType 'Reset Password' -AppliesTo Descendants -InheritedObjectType user -PassThru
            $Added.Access | Should -Be 'Reset Password'
            $Added.AppliesTo | Should -Be 'Descendant User objects'
            $Added.DistinguishedName | Should -Be $LyonSite
            Add-OADUCObjectPermission -Directory $Directory -Identity $LyonSite -Principal 'GG-Paris-Helpdesk' -Rights ControlAccess -ObjectType 'Reset Password' -AppliesTo Descendants -InheritedObjectType user
            Add-OADUCObjectPermission -Directory $Directory -Identity $LyonSite -Principal 'Everyone' -Type Deny -Rights WriteProperty -ObjectType description
            $Entries = & $Own $Directory $LyonSite
            $Entries.Count | Should -Be 2 -Because 'an entry it already has is left'
            $Entries[0].Type | Should -Be 'Deny' -Because 'the denied entries first'
            $Inherited = @((Get-OADUCObjectSecurity -Directory $Directory -Identity $Lyon).Permissions | Where-Object Access -EQ 'Reset Password')
            $Inherited.Count | Should -Be 1
            $Inherited[0].InheritedFrom | Should -Be $LyonSite
            $Inherited[0].Ace.Flags -band [OADUCAce]::InheritOnly | Should -Be ([OADUCAce]::InheritOnly) -Because 'it passes through a unit to the users below'
        }

        It 'Removes the entries piped, or those of an account that match; never an inherited one' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Users = $ParisUsers
            Get-OADUCObjectPermission -Directory $Directory -Identity $Users -Principal 'GG-Paris-Helpdesk' -Explicit | Where-Object Access -EQ 'Reset Password' | Remove-OADUCObjectPermission -Directory $Directory
            @(& $Own $Directory $Users).Access | Should -Be @('Read and write pwdLastSet', 'Read and write lockoutTime')
            Remove-OADUCObjectPermission -Directory $Directory -Identity $Users -Principal 'GG-Paris-Helpdesk' -ObjectType lockoutTime
            @(& $Own $Directory $Users).Access | Should -Be @('Read and write pwdLastSet')
            Remove-OADUCObjectPermission -Directory $Directory -Identity $Users -Principal 'GG-Paris-Helpdesk' -Type Deny 3>$null
            @(& $Own $Directory $Users).Count | Should -Be 1 -Because 'none of its entries is denied'
            Remove-OADUCObjectPermission -Directory $Directory -Identity $Users -Principal 'GG-Paris-Helpdesk' -WarningVariable Nothing -WarningAction SilentlyContinue -Rights GenericAll
            "$Nothing" | Should -BeLike '*has no permission of GG-Paris-Helpdesk set on it that matches*'
            Remove-OADUCObjectPermission -Directory $Directory -Identity $Users -Principal 'GG-Paris-Helpdesk'
            @(& $Own $Directory $Users).Count | Should -Be 0
            $Inherited = @(Get-OADUCObjectPermission -Directory $Directory -Identity "CN=Alice Martin,$Users" -Principal 'Enterprise Admins')[0]
            $Inherited | Remove-OADUCObjectPermission -Directory $Directory -ErrorVariable Refused -ErrorAction SilentlyContinue
            "$Refused" | Should -BeLike "*is inherited from $($Domain): remove it there, or disable the inheritance."
        }

        It 'Keeps the protection from accidental deletion as an entry of Everyone: added, it protects; removed, no longer' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            Add-OADUCObjectPermission -Directory $Directory -Identity $Lyon -Principal 'Everyone' -Type Deny -Rights Delete, DeleteTree
            $Directory.TestDeletionProtection($Directory.FindObject($Lyon)) | Should -BeTrue
            Remove-OADUCObjectPermission -Directory $Directory -Identity $Lyon -Principal 'Everyone'
            $Directory.TestDeletionProtection($Directory.FindObject($Lyon)) | Should -BeFalse
        }

        It 'Gives an object another owner' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            (Set-OADUCObjectOwner -Directory $Directory -Identity $Lyon -Owner 'CORP\GG-Paris-Helpdesk' -PassThru).Owner | Should -Be 'CORP\GG-Paris-Helpdesk'
            (Get-OADUCObjectSecurity -Directory $Directory -Identity $Lyon).OwnerSid | Should -Be "$DomainSid-1313"
            Set-OADUCObjectOwner -Directory $Directory -Identity $Lyon -Owner 'Nobody' -ErrorVariable Problem -ErrorAction SilentlyContinue
            "$Problem" | Should -BeLike "*No object 'Nobody'*"
        }

        It 'Disables the inheritance, the inherited entries kept as its own or removed, and enables it again' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Inherited = @((Get-OADUCObjectSecurity -Directory $Directory -Identity $LyonWorkstations).Permissions | Where-Object IsInherited).Count
            $Inherited | Should -BeGreaterThan 0
            Disable-OADUCObjectInheritance -Directory $Directory -Identity $LyonWorkstations -KeepInherited
            $Kept = Get-OADUCObjectSecurity -Directory $Directory -Identity $LyonWorkstations
            $Kept.InheritanceEnabled | Should -BeFalse
            @($Kept.Permissions | Where-Object IsInherited).Count | Should -Be 0
            @($Kept.Permissions).Count | Should -Be $Inherited -Because 'they became its own'
            $Below = (Get-OADUCObjectSecurity -Directory $Directory -Identity "OU=Laptops,$LyonWorkstations").Permissions
            @($Below | Where-Object { $_.Principal -eq 'CORP\Enterprise Admins' })[0].InheritedFrom | Should -Be $LyonWorkstations -Because 'its descendants inherit them from it now'
            Enable-OADUCObjectInheritance -Directory $Directory -Identity $LyonWorkstations
            $Again = Get-OADUCObjectSecurity -Directory $Directory -Identity $LyonWorkstations
            $Again.InheritanceEnabled | Should -BeTrue
            @($Again.Permissions | Where-Object IsInherited).Count | Should -Be $Inherited
            @($Again.Permissions | Where-Object { -not $_.IsInherited }).Count | Should -Be $Inherited -Because 'the entries kept stay its own'

            $Removed = Import-OADUCDirectory -Path $SamplePath
            Disable-OADUCObjectInheritance -Directory $Removed -Identity $Lyon
            @((Get-OADUCObjectSecurity -Directory $Removed -Identity $Lyon).Permissions).Count | Should -Be 0 -Because 'its inherited entries removed, it had none of its own'
            { $Removed.SetInheritance($Removed.Domain, $false, $false) } | Should -Throw 'The domain inherits no permissions.'
        }

        It 'Changes nothing with -WhatIf, nor in a directory read only' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            Add-OADUCObjectPermission -Directory $Directory -Identity $Lyon -Principal 'SYSTEM' -Rights GenericAll -WhatIf
            Set-OADUCObjectOwner -Directory $Directory -Identity $Lyon -Owner 'SYSTEM' -WhatIf
            Disable-OADUCObjectInheritance -Directory $Directory -Identity $Lyon -WhatIf
            $Security = Get-OADUCObjectSecurity -Directory $Directory -Identity $Lyon
            @($Security.Permissions | Where-Object { -not $_.IsInherited }).Count | Should -Be 0
            $Security.Owner | Should -Be 'CORP\Domain Admins'
            $Security.InheritanceEnabled | Should -BeTrue
            $Directory.IsReadOnly = $true
            Add-OADUCObjectPermission -Directory $Directory -Identity $Lyon -Principal 'SYSTEM' -Rights GenericAll -ErrorVariable Refused -ErrorAction SilentlyContinue
            "$Refused" | Should -BeLike '*is read only*'
        }

        It 'Writes the DACL of the domain controller without its inherited entries, then each change to the audit log' {
            $Ldap = [OADUCLdapDirectory]::new('corp.contoso.com', $Domain, 'dc1.corp.contoso.com', 'Active Directory')
            $Ldap.NetBiosName = 'CORP'
            $Ldap.SchemaGuids = Get-OADUCBuiltInSchemaGuid
            $script:TestWritten = [System.Collections.Generic.List[object]]::new()
            $script:TestAudit = [System.Collections.Generic.List[object]]::new()
            $script:TestRequests = [System.Collections.Generic.List[object]]::new()
            Mock Invoke-OADUCAddOnBeforeChange { }
            Mock New-OADUCDirectoryConnection {
                [pscustomobject]@{} | Add-Member -MemberType ScriptMethod -Name Dispose -Value { } -PassThru |
                    Add-Member -MemberType ScriptMethod -Name SendRequest -Value { param($Request) $script:TestRequests.Add($Request) } -PassThru
            }
            Mock Get-OADUCDomainSecurityDescriptor {
                $Descriptor = [OADUCSecurityDescriptor]::new()
                $Descriptor.Owner = 'S-1-5-21-1004336348-1177238915-682003330-512'
                $Descriptor.Control = 0x0004
                $Descriptor.Dacl = [System.Collections.Generic.List[OADUCAce]]::new()
                $Descriptor.Dacl.Add([OADUCAce]::new(0, 0x02, 0xF01FF, 'S-1-5-18', [guid]::Empty))
                $Descriptor.Dacl.Add([OADUCAce]::new(0, 0x12, 0x20094, 'S-1-5-11', [guid]::Empty))
                $Descriptor
            }
            Mock Set-OADUCDomainDacl { $script:TestWritten.Add($Descriptor) }
            Mock Write-OADUCAuditEntry { $script:TestAudit.Add(@{ Action = $Action; Target = $Target; Details = $Details }) }
            Mock Resolve-OADUCLdapSidName { $result = @{}; foreach ($value in $Sid) { $result[$value] = "name of $value" }; $result }
            $Item = [OADUCContainer]@{ Name = 'Users'; DistinguishedName = $ParisUsers; Kind = 'OrganizationalUnit' }
            $Deny = [OADUCAce]::new(1, 0, 0x10040, 'S-1-1-0', [guid]::Empty)
            $Ldap.AddPermission($Item, @($Deny)) | Should -Be 1
            $Written = $script:TestWritten[0]
            @($Written.Dacl | Where-Object { $_.Flags -band 0x10 }).Count | Should -Be 0 -Because 'the domain controller computes the inherited ones again'
            $Written.Dacl[0].Sid | Should -Be 'S-1-1-0' -Because 'the denied entries first'
            $script:TestAudit[0].Action | Should -Be 'AddPermission'
            $script:TestAudit[0].Details.Entry | Should -Be '(D;;0x00010040;;;S-1-1-0)'
            $script:TestAudit[0].Details.Principal | Should -Be 'name of S-1-1-0'
            $Ldap.AddPermission($Item, @([OADUCAce]::new(0, 0x02, 0xF01FF, 'S-1-5-18', [guid]::Empty))) | Should -Be 0 -Because 'it has it already'
            $Ldap.RemovePermission($Item, @([OADUCAce]::new(0, 0x02, 0xF01FF, 'S-1-5-18', [guid]::Empty))) | Should -Be 1
            @($script:TestWritten[1].Dacl).Count | Should -Be 0
            $script:TestAudit[1].Action | Should -Be 'RemovePermission'

            $Ldap.SetInheritance($Item, $false, $true)
            $Protected = $script:TestWritten[2]
            $Protected.Control -band [OADUCSecurityDescriptor]::DaclProtected | Should -Be ([OADUCSecurityDescriptor]::DaclProtected)
            @($Protected.Dacl.Sid) | Should -Be @('S-1-5-18', 'S-1-5-11') -Because 'the inherited entry kept as its own'
            $Protected.Dacl[1].Flags | Should -Be 0x02
            $script:TestAudit[2].Action | Should -Be 'SetInheritance'
            $script:TestAudit[2].Details.KeepInherited | Should -BeTrue
            $Ldap.SetInheritance($Item, $true, $false)
            $script:TestWritten.Count | Should -Be 3 -Because 'it inherits already'

            $Ldap.SetOwner($Item, 'S-1-5-21-1004336348-1177238915-682003330-1313')
            $Request = $script:TestRequests[-1]
            $Request | Should -BeOfType ([System.DirectoryServices.Protocols.ModifyRequest])
            @($Request.Controls | Where-Object { $_ -is [System.DirectoryServices.Protocols.SecurityDescriptorFlagControl] })[0].SecurityMasks | Should -Be ([System.DirectoryServices.Protocols.SecurityMasks]::Owner)
            $script:TestAudit[-1].Action | Should -Be 'SetOwner'
            $script:TestAudit[-1].Details.AfterSid | Should -Be 'S-1-5-21-1004336348-1177238915-682003330-1313'
            Should -Invoke Invoke-OADUCAddOnBeforeChange -Times 6 -Exactly -Because 'each change asked to the add-ons first, before the domain controller says it has nothing to do'
        }
    }

    Describe 'Delegation of control' {
        BeforeAll {
            $LyonUsers = "OU=Users,OU=Lyon,OU=Sites,$Domain"
            $LyonWorkstations = "OU=Workstations,OU=Lyon,OU=Sites,$Domain"
        }

        It 'Lists the tasks of the Delegation of Control Wizard, and those of LAPS' {
            $Tasks = @(Get-OADUCDelegationTask)
            @($Tasks.Name) | Should -Contain 'ResetUserPasswords'
            @($Tasks.Name) | Should -Contain 'ModifyGroupMembership'
            ($Tasks | Where-Object Name -EQ 'ResetUserPasswords').Text | Should -Be 'Reset user passwords and force password change at next logon'
            @($Tasks | Where-Object IsLaps).Name | Should -Be @('ReadLapsPasswords', 'ExpireLapsPasswords', 'LapsComputerSelf')
            @($Tasks | Where-Object ForSelf).Name | Should -Be @('LapsComputerSelf')
            @($Tasks | Where-Object Target -NE 'Directory' | ForEach-Object { "$($_.Name) $($_.Target)" }) | Should -Be @('ManageDnsRecords DnsZone', 'ManageDnsZone DnsZone', 'ManageDnsZones DnsServer') -Because 'the tasks of the DNS'
            @(Get-OADUCDelegationTask -Target DnsZone).Name | Should -Be @('ManageDnsRecords', 'ManageDnsZone')
        }

        It 'Finds the tasks a container delegates, granted or partial' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Found = @(Get-OADUCDelegation -Directory $Directory -Identity $ParisUsers)
            @($Found.Task) | Should -Be @('ResetUserPasswords', 'UnlockUsers')
            @($Found.State | Select-Object -Unique) | Should -Be @('Granted')
            $Found[0].Principal | Should -Be 'CORP\GG-Paris-Helpdesk'
            $Partial = @(Get-OADUCDelegation -Directory $Directory -Identity "OU=Workstations,OU=Paris,OU=Sites,$Domain")
            $Partial.Task | Should -Be 'ManageComputers'
            $Partial.State | Should -Be 'Partial'
            $Partial.Missing | Should -Be 1 -Because 'the full control of the computers below is not there'
            @(Get-OADUCDelegation -Directory $Directory -Identity $ParisUsers -Principal 'Nobody').Count | Should -Be 0
        }

        It 'Sets the entries of the wizard of Windows for each task, and takes them back' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Granted = @(Grant-OADUCDelegation -Directory $Directory -Identity $LyonUsers -Principal 'GG-Paris-Helpdesk' -Task ResetUserPasswords, ModifyGroupMembership -PassThru)
            @($Granted.Task) | Should -Be @('ResetUserPasswords', 'ModifyGroupMembership')
            $Entries = @(Get-OADUCObjectPermission -Directory $Directory -Identity $LyonUsers -Explicit)
            @($Entries.Access) | Should -Be @('Reset Password', 'Read and write pwdLastSet', 'Read and write member')
            @($Entries.AppliesTo) | Should -Be @('Descendant User objects', 'Descendant User objects', 'Descendant Group objects')
            Grant-OADUCDelegation -Directory $Directory -Identity $LyonUsers -Principal 'GG-Paris-Helpdesk' -Task ResetUserPasswords
            @(Get-OADUCObjectPermission -Directory $Directory -Identity $LyonUsers -Explicit).Count | Should -Be 3 -Because 'the entries it has already are left'
            Revoke-OADUCDelegation -Directory $Directory -Identity $LyonUsers -Principal 'GG-Paris-Helpdesk' -Task ResetUserPasswords
            @(Get-OADUCDelegation -Directory $Directory -Identity $LyonUsers).Task | Should -Be @('ModifyGroupMembership')
            Grant-OADUCDelegation -Directory $Directory -Identity $LyonUsers -Principal 'GG-Paris-Helpdesk' -Task ManageUsers -WhatIf
            @(Get-OADUCDelegation -Directory $Directory -Identity $LyonUsers).Task | Should -Not -Contain 'ManageUsers'
        }

        It 'Delegates the tasks of LAPS for the attributes of the schema, the one of the computers themselves to SELF' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            Grant-OADUCDelegation -Directory $Directory -Identity $LyonWorkstations -Principal 'GG-Paris-Helpdesk' -Task ReadLapsPasswords, ExpireLapsPasswords
            Grant-OADUCDelegation -Directory $Directory -Identity $LyonWorkstations -Task LapsComputerSelf
            $Found = @(Get-OADUCDelegation -Directory $Directory -Identity $LyonWorkstations)
            @($Found | ForEach-Object { "$($_.Principal) $($_.Task) $($_.State)" }) | Should -Be @('CORP\GG-Paris-Helpdesk ReadLapsPasswords Granted', 'CORP\GG-Paris-Helpdesk ExpireLapsPasswords Granted', 'NT AUTHORITY\SELF LapsComputerSelf Granted')
            $Read = @(Get-OADUCObjectPermission -Directory $Directory -Identity $LyonWorkstations -Principal 'GG-Paris-Helpdesk' -Explicit)
            @($Read.Access) | Should -Contain 'Read msLAPS-Password, Control access to msLAPS-Password' -Because 'a confidential attribute is read with the control access to it'
            @($Read.ObjectType) | Should -Contain 'msLAPS-Password'
            @($Read.ObjectType) | Should -Contain 'ms-Mcs-AdmPwd'
            $Directory.LapsSchema = [string[]]@()
            $Directory.SchemaGuids = $null
            Grant-OADUCDelegation -Directory $Directory -Identity $LyonUsers -Principal 'GG-Paris-Helpdesk' -Task ReadLapsPasswords -ErrorVariable Refused -ErrorAction SilentlyContinue
            "$Refused" | Should -BeLike '*has no LAPS*'
            Revoke-OADUCDelegation -Directory $Directory -Identity $LyonUsers -Principal 'GG-Paris-Helpdesk' -Task ReadLapsPasswords, UnlockUsers -ErrorVariable Nothing -ErrorAction SilentlyContinue
            $Nothing.Count | Should -Be 0 -Because 'a forest without LAPS has nothing of LAPS to take back'
        }

        It 'Sets for the tasks of LAPS the entries the cmdlets of Windows Server 2025 set, and their equivalents for legacy LAPS' {
            # As Set-LapsADReadPasswordPermission, Set-LapsADResetPasswordPermission and
            # Set-LapsADComputerSelfPermission set them on a Windows domain (the lab, 2026-11-27).
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Names = $Directory.GetSchemaGuids()
            $Entries = {
                param([string]$Task)
                @(Get-OADUCDelegationAce -Directory $Directory -Task $Task -Sid "$DomainSid-1313" | ForEach-Object {
                        '{0} 0x{1:X} {2}' -f $(if ($_.Sid -eq 'S-1-5-10') { 'SELF' } else { 'group' }), $_.Mask, (Get-OADUCSchemaGuidText -Names $Names -Guid $_.ObjectType -Kind Attribute, PropertySet)
                    })
            }
            & $Entries 'ReadLapsPasswords' | Should -Be @('group 0x110 msLAPS-Password', 'group 0x110 msLAPS-EncryptedPassword', 'group 0x110 msLAPS-EncryptedPasswordHistory', 'group 0x110 ms-Mcs-AdmPwd', 'group 0x10 msLAPS-CurrentPasswordVersion')
            & $Entries 'ExpireLapsPasswords' | Should -Be @('group 0x30 msLAPS-PasswordExpirationTime', 'group 0x30 ms-Mcs-AdmPwdExpirationTime')
            & $Entries 'LapsComputerSelf' | Should -Be @('SELF 0x30 msLAPS-PasswordExpirationTime', 'SELF 0x30 ms-Mcs-AdmPwdExpirationTime', 'SELF 0x20 msLAPS-Password', 'SELF 0x20 ms-Mcs-AdmPwd', 'SELF 0x130 ms-LAPS-Encrypted-Password-Attributes') -Because 'a computer writes its encrypted passwords through their property set'
            @(Get-OADUCDelegationAce -Directory $Directory -Task LapsComputerSelf -Sid '')[-1].ObjectType | Should -Be ([guid]'f3531ec6-6330-4f8e-8d39-7a671fbac605') -Because 'the property set has the same GUID in every forest'
        }

        It 'Says why the control is not delegated' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            Grant-OADUCDelegation -Directory $Directory -Identity $LyonUsers -Task ReadUsers -ErrorVariable NoAccount -ErrorAction SilentlyContinue
            "$NoAccount" | Should -BeLike '*give -Principal*'
            Grant-OADUCDelegation -Directory $Directory -Identity "CN=Alice Martin,$ParisUsers" -Principal 'GG-Paris-Helpdesk' -Task ReadUsers -ErrorVariable NotContainer -ErrorAction SilentlyContinue
            "$NotContainer" | Should -BeLike '*only that of an organizational unit, a container or the domain*'
            Grant-OADUCDelegation -Directory $Directory -Identity "CN=Builtin,$Domain" -Principal 'GG-Paris-Helpdesk' -Task ReadUsers -ErrorVariable Builtin -ErrorAction SilentlyContinue
            "$Builtin" | Should -BeLike '*cannot be delegated*'
        }
    }

    Describe 'Roles of the delegation' {
        BeforeAll {
            $LyonUsers = "OU=Users,OU=Lyon,OU=Sites,$Domain"
            $PhoneBook = @{ rights = 'ReadProperty', 'WriteProperty'; objectType = 'mail'; appliesTo = 'Descendants'; inheritedObjectType = 'user' }
        }

        It 'Keeps the roles in the configuration of the domain: defined, changed, renamed, deleted' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            @(Get-OADUCDelegationRole -Directory $Directory).Count | Should -Be 0
            $Role = New-OADUCDelegationRole -Directory $Directory -Name 'Helpdesk' -Description 'Passwords' -Task ResetUserPasswords, UnlockUsers -PassThru
            $Role.Name | Should -Be 'Helpdesk'
            $Role.Tasks | Should -Be @('ResetUserPasswords', 'UnlockUsers')
            New-OADUCDelegationRole -Directory $Directory -Name 'Phone book' -Permission $PhoneBook
            @(Get-OADUCDelegationRole -Directory $Directory).Name | Should -Be @('Helpdesk', 'Phone book')
            @(Get-OADUCDelegationRole -Directory $Directory -Name 'Phone*').Name | Should -Be @('Phone book')
            $Saved = ConvertFrom-OADUCConfigurationByte -Bytes $Directory.ReadConfigurationFile()
            @($Saved.Delegation.Roles).Count | Should -Be 2 -Because 'written to the configuration of the domain'
            $Saved.Delegation.Roles[1].Permissions[0].objectType | Should -Be 'mail'

            Set-OADUCDelegationRole -Directory $Directory -Name 'helpdesk' -NewName 'Service desk' -Task ReadUsers
            $Changed = Get-OADUCDelegationRole -Directory $Directory -Name 'Service desk'
            $Changed.Tasks | Should -Be @('ReadUsers')
            $Changed.Description | Should -Be 'Passwords' -Because 'what is not given stays'
            Remove-OADUCDelegationRole -Directory $Directory -Name 'Phone book' -WhatIf
            @(Get-OADUCDelegationRole -Directory $Directory).Count | Should -Be 2
            Remove-OADUCDelegationRole -Directory $Directory -Name 'Phone book'
            @(Get-OADUCDelegationRole -Directory $Directory).Name | Should -Be @('Service desk')
        }

        It 'Changes the roles of its own domain when they come from another one' {
            $Source = Import-OADUCDirectory -Path $SamplePath
            $Target = Import-OADUCDirectory -Path $SamplePath
            foreach ($Name in 'Helpdesk', 'Readers', 'Only in the source') { New-OADUCDelegationRole -Directory $Source -Name $Name -Task UnlockUsers }
            foreach ($Name in 'Helpdesk', 'Readers', 'Only in the target') { New-OADUCDelegationRole -Directory $Target -Name $Name -Task ReadUsers }

            Get-OADUCDelegationRole -Directory $Source -Name 'Readers' | Set-OADUCDelegationRole -Directory $Target -Description 'Changed'
            @(Get-OADUCDelegationRole -Directory $Target).Name | Should -Be @('Helpdesk', 'Readers', 'Only in the target')
            (Get-OADUCDelegationRole -Directory $Target -Name 'Readers').Tasks | Should -Be @('ReadUsers') -Because 'the role changed is the one of the target'

            Get-OADUCDelegationRole -Directory $Source -Name 'Helpdesk', 'Readers' | Remove-OADUCDelegationRole -Directory $Target
            @(Get-OADUCDelegationRole -Directory $Target).Name | Should -Be @('Only in the target')
            @(Get-OADUCDelegationRole -Directory $Source).Name | Should -Be @('Helpdesk', 'Readers', 'Only in the source')
        }

        It 'Says why a role is refused' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            New-OADUCDelegationRole -Directory $Directory -Name 'Helpdesk' -Task UnlockUsers
            { New-OADUCDelegationRole -Directory $Directory -Name 'HELPDESK' -Task ReadUsers } | Should -Throw '*already defined*'
            { New-OADUCDelegationRole -Directory $Directory -Name 'Empty' } | Should -Throw '*no task nor permission*'
            { New-OADUCDelegationRole -Directory $Directory -Name 'Named' -Permission @{ principal = 'GG-Paris-Helpdesk'; rights = 'ReadProperty' } } | Should -Throw '*names an account*'
            { New-OADUCDelegationRole -Directory $Directory -Name 'Flying' -Permission @{ rights = 'Fly' } } | Should -Throw "*the right 'Fly'*"
            { New-OADUCDelegationRole -Directory $Directory -Name 'Where' -Permission @{ rights = 'ReadProperty'; appliesTo = 'Everywhere' } } | Should -Throw "*applies to 'Everywhere'*"
            New-OADUCDelegationRole -Directory $Directory -Name 'Readers' -Task ReadUsers
            Set-OADUCDelegationRole -Directory $Directory -Name 'Readers' -NewName 'helpdesk' -ErrorVariable Taken -ErrorAction SilentlyContinue
            "$Taken" | Should -BeLike '*already defined*'
            Set-OADUCDelegationRole -Directory $Directory -Name 'Nobody' -Task ReadUsers -ErrorVariable Unknown -ErrorAction SilentlyContinue
            $Unknown[0].Exception.Message | Should -Be "No role 'Nobody' in the configuration of the domain: Helpdesk, Readers."
            @(Test-OADUCDelegationRoleData -Role @('text', @{ Tasks = 'ReadUsers' }, @{ Name = 'A'; Tasks = 'ReadUsers' }, @{ Name = 'a'; Tasks = 'Dance' })) | Should -Be @(
                'Delegation.Roles holds a table for each role (@{ Name = ...; Tasks = @(...) }).'
                'A role of Delegation.Roles has no Name.'
                "The role 'a' of Delegation.Roles is there twice."
                "The role 'a' has the task 'Dance': $(@($script:OADUCDelegationTask.Keys | Where-Object { $_ -notlike 'ManageDns*' }) -join ', ')." # a role has no task of the DNS
            )
            $Configuration = Import-PowerShellDataFile -LiteralPath (Get-OADUCDefaultConfigurationPath)
            $Configuration.Delegation.Roles = @(@{ Name = 'Empty' })
            @(Test-OADUCConfiguration -Configuration $Configuration) | Should -Contain "The role 'Empty' has no task nor permission."
        }

        It 'Grants a role to an account on a container, finds it granted or partial, and takes it back' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            New-OADUCDelegationRole -Directory $Directory -Name 'Helpdesk' -Task ResetUserPasswords, UnlockUsers
            New-OADUCDelegationRole -Directory $Directory -Name 'Phone book' -Permission $PhoneBook
            $Granted = @(Grant-OADUCDelegation -Directory $Directory -Identity $LyonUsers -Principal 'GG-Paris-Helpdesk' -Role 'Helpdesk', 'phone book' -PassThru)
            @($Granted | Where-Object { $_ -is [OADUCRoleAssignment] } | ForEach-Object { "$($_.Role) $($_.State)" }) | Should -Be @('Helpdesk Granted', 'Phone book Granted')
            @(Get-OADUCObjectPermission -Directory $Directory -Identity $LyonUsers -Explicit).Access | Should -Contain 'Read and write mail'

            # The sample delegates the tasks of Helpdesk on the users of Paris: the role is found there too.
            $All = @(Get-OADUCRoleAssignment -Directory $Directory)
            @($All | ForEach-Object { "$($_.Role) $($_.State) $($_.DistinguishedName)" }) | Should -Be @(
                "Helpdesk Granted $LyonUsers"
                "Phone book Granted $LyonUsers"
                "Helpdesk Granted OU=Users,OU=Paris,OU=Sites,$Domain"
            )
            $All[0].Principal | Should -Be 'CORP\GG-Paris-Helpdesk'
            @(Get-OADUCRoleAssignment -Directory $Directory -Role 'Phone*').Count | Should -Be 1
            @(Get-OADUCRoleAssignment -Directory $Directory -SearchBase "OU=Lyon,OU=Sites,$Domain").Count | Should -Be 2
            @(Get-OADUCRoleAssignment -Directory $Directory -Principal 'Nobody').Count | Should -Be 0

            # The role changed: where it was granted, its new entries are missing (the drift).
            Set-OADUCDelegationRole -Directory $Directory -Name 'Helpdesk' -Task ResetUserPasswords, UnlockUsers, ReadUsers
            $Drift = @(Get-OADUCRoleAssignment -Directory $Directory -Role 'Helpdesk')
            @($Drift.State | Select-Object -Unique) | Should -Be @('Partial')
            @($Drift.Missing | Select-Object -Unique) | Should -Be @(1)
            Grant-OADUCDelegation -Directory $Directory -Identity $LyonUsers -Principal 'GG-Paris-Helpdesk' -Role 'Helpdesk'
            (Get-OADUCRoleAssignment -Directory $Directory -Role 'Helpdesk' -SearchBase $LyonUsers).State | Should -Be 'Granted' -Because 'granted again, the missing entries are added'

            Revoke-OADUCDelegation -Directory $Directory -Identity $LyonUsers -Principal 'GG-Paris-Helpdesk' -Role 'Phone book'
            @(Get-OADUCRoleAssignment -Directory $Directory -Role 'Phone book').Count | Should -Be 0
            @(Get-OADUCObjectPermission -Directory $Directory -Identity $LyonUsers -Explicit).Access | Should -Not -Contain 'Read and write mail'
        }

        It 'Says why a role is not granted' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            New-OADUCDelegationRole -Directory $Directory -Name 'Helpdesk' -Task UnlockUsers
            Grant-OADUCDelegation -Directory $Directory -Identity $LyonUsers -Role 'Helpdesk' -ErrorVariable NoAccount -ErrorAction SilentlyContinue
            "$NoAccount" | Should -BeLike '*give -Principal*'
            Grant-OADUCDelegation -Directory $Directory -Identity $LyonUsers -Principal 'GG-Paris-Helpdesk' -ErrorVariable Nothing -ErrorAction SilentlyContinue
            $Nothing[0].Exception.Message | Should -Be 'Give the tasks (-Task) or the roles (-Role) to delegate.'
            Grant-OADUCDelegation -Directory $Directory -Identity $LyonUsers -Principal 'GG-Paris-Helpdesk' -Role 'Nobody' -ErrorVariable Unknown -ErrorAction SilentlyContinue
            "$Unknown" | Should -BeLike "No role 'Nobody'*"
            Grant-OADUCDelegation -Directory $Directory -Identity $LyonUsers -Principal 'GG-Paris-Helpdesk' -Role 'Helpdesk' -WhatIf
            @(Get-OADUCRoleAssignment -Directory $Directory -SearchBase $LyonUsers).Count | Should -Be 0
        }

        It 'Turns an entry of the window of an entry into a permission of a role, for any account' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Ace = ConvertTo-OADUCAce -Directory $Directory -Permission @{ principal = 'S-1-1-0'; type = 'Deny'; rights = 'ReadProperty', 'WriteProperty'; objectType = 'mail'; appliesTo = 'Descendants'; inheritedObjectType = 'user' }
            $Permission = ConvertFrom-OADUCAce -Directory $Directory -Ace $Ace
            $Permission.type | Should -Be 'Deny'
            @($Permission.rights) | Should -Be @('ReadProperty', 'WriteProperty')
            $Permission.objectType | Should -Be 'mail'
            $Permission.appliesTo | Should -Be 'Descendants'
            $Permission.inheritedObjectType | Should -Be 'user'
            $Permission.Contains('principal') | Should -BeFalse
            (ConvertFrom-OADUCAce -Directory $Directory -Ace (ConvertTo-OADUCAce -Directory $Directory -Permission @{ principal = 'S-1-1-0'; rights = 'GenericAll' })).rights | Should -Be 'GenericAll'
            (ConvertFrom-OADUCAce -Directory $Directory -Ace (ConvertTo-OADUCAce -Directory $Directory -Permission @{ principal = 'S-1-1-0'; rights = 'ControlAccess'; objectType = 'Reset Password'; appliesTo = 'Descendants'; inheritedObjectType = 'user' })).objectType | Should -Be 'Reset Password'
        }

        It 'Adds the predefined roles the domain has not yet, in the language of the interface' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            New-OADUCDelegationRole -Directory $Directory -Name 'Helpdesk' -Task UnlockUsers
            New-OADUCDelegationRole -Directory $Directory -Predefined -WhatIf
            @(Get-OADUCDelegationRole -Directory $Directory).Count | Should -Be 1
            $Added = @(New-OADUCDelegationRole -Directory $Directory -Predefined -PassThru)
            @($Added.Name) | Should -Be @('Account managers', 'Group managers', 'Group members', 'Workstation technicians', 'LAPS readers', 'Readers', 'Group Policy links', 'Phone book',
                'User accounts', 'Groups', 'Computers', 'Contact managers', 'Domain join', 'BitLocker recovery', 'LAPS expiration') -Because 'Helpdesk is there already'
            (Get-OADUCDelegationRole -Directory $Directory -Name 'Computers').Tasks | Should -Be @('ManageComputers')
            @((Get-OADUCDelegationRole -Directory $Directory -Name 'Domain join').Permissions.objectType) | Should -Be @('Reset Password')
            (Get-OADUCDelegationRole -Directory $Directory -Name 'BitLocker recovery').Permissions.inheritedObjectType | Should -Be 'msFVE-RecoveryInformation'
            (Get-OADUCDelegationRole -Directory $Directory -Name 'Helpdesk').Tasks | Should -Be @('UnlockUsers') -Because 'a role of the domain is kept as it is'
            (Get-OADUCDelegationRole -Directory $Directory -Name 'Workstation technicians').Description | Should -Be 'Creates and manages the computers, reads and expires their LAPS passwords'
            @((Get-OADUCDelegationRole -Directory $Directory -Name 'Phone book').Permissions.objectType) | Should -Be @('telephoneNumber', 'mobile', 'physicalDeliveryOfficeName')
            @(New-OADUCDelegationRole -Directory $Directory -Predefined -PassThru).Count | Should -Be 0 -Because 'the domain has them all'
            # Each one gives its entries in the sample: its tasks and the attributes of its permissions are known.
            foreach ($Role in @(Get-OADUCDelegationRoleList)) { @(Get-OADUCDelegationRoleAce -Directory $Directory -Role $Role -Sid "$DomainSid-1500").Count | Should -BeGreaterThan 0 -Because $Role.Name }
            try {
                $null = Set-OADUCLanguage -Language 'fr-FR'
                $French = Import-OADUCDirectory -Path $SamplePath
                $Names = @(New-OADUCDelegationRole -Directory $French -Predefined -PassThru).Name
                $Names[0] | Should -Be 'Support'
                $Names | Should -Contain 'Techniciens postes'
                $Names | Should -Contain 'Jonction au domaine'
                (Get-OADUCDelegationRole -Directory $French -Name "R$([char]0xE9)cup$([char]0xE9)ration BitLocker").Description | Should -Be "Lit et g$([char]0xE8)re les informations de r$([char]0xE9)cup$([char]0xE9)ration BitLocker des ordinateurs"
                (Get-OADUCDelegationRole -Directory $French -Name 'Annuaire').Description | Should -Be "Modifie les num$([char]0xE9)ros de t$([char]0xE9)l$([char]0xE9)phone et le bureau des utilisateurs"
            } finally {
                $null = Set-OADUCLanguage -Language 'en-US'
            }
        }

        It 'Finds the roles of a tiered administration granted where a script of the model wrote their entries with ActiveDirectoryAccessRule' -Skip:(-not $IsWindows) {
            # The entries the domain local groups of a tiered administration (AGDLP) are given, made as
            # its script makes them (System.DirectoryServices, Windows only), one group a function:
            # each role finds all its entries there; Domain join leaves out the control access the
            # script also writes for two validated writes and a property set (they give nothing,
            # Write all properties gives what they name).
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Class = @{ user = $UserClass; group = [guid]'bf967a9c-0de6-11d0-a285-00aa003049e2'; computer = [guid]'bf967a86-0de6-11d0-a285-00aa003049e2'; contact = [guid]'5cb41ed0-0e4c-11d0-a286-00aa003049e2' }
            $Recovery = [guid]'ea715d30-8f53-40d0-bd1e-6109186d782c'
            $Lines = @(
                foreach ($Each in @(@{ Role = 'User accounts'; Class = 'user' }, @{ Role = 'Groups'; Class = 'group' }, @{ Role = 'Computers'; Class = 'computer' }, @{ Role = 'Contact managers'; Class = 'contact' })) {
                    @{ Role = $Each.Role; Rights = 'CreateChild, DeleteChild'; Inheritance = 'All'; Object = $Class[$Each.Class]; Inherited = [guid]::Empty }
                    @{ Role = $Each.Role; Rights = 'GenericAll'; Inheritance = 'Descendents'; Object = [guid]::Empty; Inherited = $Class[$Each.Class] }
                }
                @{ Role = 'BitLocker recovery'; Rights = 'GenericAll'; Inheritance = 'All'; Object = [guid]::Empty; Inherited = $Recovery }
                @{ Role = 'Domain join'; Rights = 'ReadProperty, WriteProperty, GenericExecute'; Inheritance = 'All'; Object = [guid]::Empty; Inherited = [guid]::Empty }
                @{ Role = 'Domain join'; Rights = 'ExtendedRight'; Inheritance = 'Descendents'; Object = $ResetPassword; Inherited = $Class.computer }
                foreach ($Ineffective in '72e39547-7b18-11d1-adef-00c04fd8d5cd', 'f3a64788-5306-11d1-a9c5-0000f80367c1', '4c164200-20c0-11d0-a768-00aa006e0529') {
                    @{ Role = 'Domain join'; Rights = 'ExtendedRight'; Inheritance = 'Descendents'; Object = [guid]$Ineffective; Inherited = $Class.computer }
                }
            )
            $Roles = @(Get-OADUCDelegationRolePreset -Directory $Directory | Where-Object { $_.Name -in $Lines.Role })
            @($Roles.Name) | Should -Be @('User accounts', 'Groups', 'Computers', 'Contact managers', 'Domain join', 'BitLocker recovery')
            $Rid = 1600
            foreach ($Role in $Roles) {
                $Rid++
                $Sid = "$DomainSid-$Rid"
                $Security = [System.DirectoryServices.ActiveDirectorySecurity]::new()
                foreach ($Line in @($Lines | Where-Object Role -EQ $Role.Name)) {
                    $Security.AddAccessRule([System.DirectoryServices.ActiveDirectoryAccessRule]::new([System.Security.Principal.SecurityIdentifier]::new($Sid),
                            [System.DirectoryServices.ActiveDirectoryRights]$Line.Rights, 'Allow', $Line.Object, [System.DirectoryServices.ActiveDirectorySecurityInheritance]$Line.Inheritance, $Line.Inherited))
                }
                $Written = @([OADUCSecurityDescriptor]::Parse($Security.GetSecurityDescriptorBinaryForm()).Dacl)
                $Needed = @(Get-OADUCDelegationRoleAce -Directory $Directory -Role $Role -Sid $Sid)
                $Missing = @($Needed | Where-Object { $Wanted = $_; -not @($Written | Where-Object { Test-OADUCSameAce -Left $_ -Right $Wanted }).Count })
                $Missing.Count | Should -Be 0 -Because "$($Role.Name) is granted where the script wrote its entries"
            }
        }

        It 'Finds the role that explains the entries best: a role within a wider one granted is that one; of partial roles, the closest' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            New-OADUCDelegationRole -Directory $Directory -Predefined
            Grant-OADUCDelegation -Directory $Directory -Identity $LyonUsers -Principal 'GG-Paris-Helpdesk' -Role 'Account managers'
            # The sample delegates two tasks of the helpdesk on the users of Paris (the wizard), and the
            # management of the computers on its workstations, an entry removed.
            @(Get-OADUCRoleAssignment -Directory $Directory | ForEach-Object { "$($_.Role) $($_.State) $($_.Missing) $($_.DistinguishedName)" }) | Should -Be @(
                "Account managers Granted 0 $LyonUsers"
                "Helpdesk Partial 1 $ParisUsers"
                "Computers Partial 1 OU=Workstations,OU=Paris,OU=Sites,$Domain"
            ) -Because 'the helpdesk is within the account managers in Lyon; in Paris it is closer than the account managers, Computers closer than the workstation technicians'
            @(Get-OADUCRoleAssignment -Directory $Directory -Role 'Helpdesk').DistinguishedName | Should -Be $ParisUsers
            Use-OADUCDomainConfiguration -Directory $Directory
            $Report = @(Read-OADUCDelegationReport -Directory $Directory | Where-Object { $_.DistinguishedName -in $LyonUsers, $ParisUsers })
            @($Report | ForEach-Object { "$($_.Kind) $($_.Name) $($_.State)" }) | Should -Be @('Role Account managers Granted', 'Role Helpdesk Partial', 'Task ResetUserPasswords Granted', 'Task UnlockUsers Granted') -Because 'the tasks of a role granted are said by the role, those of a role partial too'

            # Two roles granted with the same entries are both there.
            New-OADUCDelegationRole -Directory $Directory -Name 'Service desk' -Task ManageUsers, ResetUserPasswords, UnlockUsers
            @(Get-OADUCRoleAssignment -Directory $Directory -SearchBase $LyonUsers).Role | Should -Be @('Account managers', 'Service desk')
        }
    }

    Describe 'Where the delegations are' {
        BeforeAll {
            $Lyon = "OU=Lyon,OU=Sites,$Domain"
            $LyonUsers = "OU=Users,$Lyon"
            $ParisWorkstations = "OU=Workstations,OU=Paris,OU=Sites,$Domain"
            $Helpdesk = "$DomainSid-1313"
        }

        It 'Marks the containers that delegate: the tasks and roles granted or partial, to whom in words' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            # Its roles, not those of the directory of another test.
            Use-OADUCDomainConfiguration -Directory $Directory
            $Markers = Get-OADUCDelegationMarker -Directory $Directory
            @($Markers.Keys | Sort-Object) | Should -Be @($ParisUsers, $ParisWorkstations) -Because 'the sample delegates on the users and the workstations of Paris'
            $Markers[$ParisUsers].State | Should -Be 'Granted'
            $Markers[$ParisUsers].Text | Should -Be (@('Delegated to:', 'CORP\GG-Paris-Helpdesk: Reset user passwords and force password change at next logon; Unlock user accounts') -join [System.Environment]::NewLine)
            $Markers[$ParisWorkstations].State | Should -Be 'Partial'
            $Markers[$ParisWorkstations].Text | Should -BeLike '*Create, delete, and manage computer accounts (partial: 1 missing)'
            # A role: said as the role where its tasks are all granted.
            New-OADUCDelegationRole -Directory $Directory -Name 'Helpdesk' -Task ResetUserPasswords, UnlockUsers
            Grant-OADUCDelegation -Directory $Directory -Identity $LyonUsers -Principal 'GG-Paris-Helpdesk' -Role 'Helpdesk'
            $Markers = Get-OADUCDelegationMarker -Directory $Directory
            @($Markers.Keys | Sort-Object) | Should -Be @($LyonUsers, $ParisUsers, $ParisWorkstations)
            @($Markers[$LyonUsers].Entries.Kind) | Should -Be @('Role')
            $Markers[$ParisUsers].Text | Should -BeLike '*CORP\GG-Paris-Helpdesk: Helpdesk (role)'
            $Markers[$LyonUsers].Text | Should -BeLike '*CORP\GG-Paris-Helpdesk: Helpdesk (role)'
            @((Get-OADUCDelegationMarker -Directory $Directory -Container @($Directory.FindContainer($ParisUsers))).Keys) | Should -Be @($ParisUsers) -Because 'only the containers given'
        }

        It 'Says the tasks granted in full where a role is partial only by them, the console of the delegation its drift' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            # Its roles, not those of the directory of another test.
            Use-OADUCDomainConfiguration -Directory $Directory
            New-OADUCDelegationRole -Directory $Directory -Predefined
            $Markers = Get-OADUCDelegationMarker -Directory $Directory
            $Markers[$ParisUsers].State | Should -Be 'Granted' -Because 'the wizard delegated two tasks of the helpdesk there, in full'
            @($Markers[$ParisUsers].Entries | ForEach-Object { "$($_.Kind) $($_.Name) $($_.State)" }) | Should -Be @('Task ResetUserPasswords Granted', 'Task UnlockUsers Granted')
            $Markers[$ParisWorkstations].State | Should -Be 'Partial' -Because 'a task an entry of which was removed'
            @(Read-OADUCDelegationReport -Directory $Directory | Where-Object DistinguishedName -EQ $ParisUsers | ForEach-Object { "$($_.Kind) $($_.Name) $($_.State)" }) | Should -Contain 'Role Helpdesk Partial'
            # A tier 1 delegated Manage Group Policy links by the wizard, the role Group Policy links defined.
            Grant-OADUCDelegation -Directory $Directory -Identity $LyonUsers -Principal 'GG-Paris-Helpdesk' -Task ManageGroupPolicyLinks
            $Markers = Get-OADUCDelegationMarker -Directory $Directory
            $Markers[$LyonUsers].State | Should -Be 'Granted'
            @($Markers[$LyonUsers].Entries | ForEach-Object { "$($_.Kind) $($_.Name)" }) | Should -Be @('Task ManageGroupPolicyLinks')
        }

        It 'Marks the other permissions of an account of the domain, not those of a group of the domain nor of a well-known account' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            # Its roles, not those of the directory of another test.
            Use-OADUCDomainConfiguration -Directory $Directory
            $Unit = $Directory.FindContainer($Lyon)
            $Description = @{ rights = 'ReadProperty', 'WriteProperty'; objectType = 'description'; appliesTo = 'Descendants'; inheritedObjectType = 'user' }
            foreach ($sid in "$DomainSid-512", 'S-1-5-11', 'S-1-5-32-548') {
                $Directory.AddPermission($Unit, @(ConvertTo-OADUCAce -Directory $Directory -Permission ($Description + @{ principal = $sid })))
            }
            (Get-OADUCDelegationMarker -Directory $Directory).ContainsKey($Lyon) | Should -BeFalse -Because 'Domain Admins, Authenticated Users and Account Operators are given containers by default'
            $Directory.AddPermission($Unit, @(ConvertTo-OADUCAce -Directory $Directory -Permission ($Description + @{ principal = $Helpdesk })))
            $Marker = (Get-OADUCDelegationMarker -Directory $Directory)[$Lyon]
            $Marker.State | Should -Be 'Granted'
            @($Marker.Entries | ForEach-Object { "$($_.Kind) $($_.Principal) $($_.Text)" }) | Should -Be @('Other CORP\GG-Paris-Helpdesk Other permissions')
            $Marker.Text | Should -BeLike '*CORP\GG-Paris-Helpdesk: Other permissions'
            (ConvertTo-OADUCAccessRow -Directory $Directory -Entry $Marker.Entries[0]).Kind | Should -Be 'Permissions'
            # Taken back: its own entries out of the container.
            $null = $Directory.RemovePermission($Unit, @(Get-OADUCDelegationEntryAce -Directory $Directory -Entry $Marker.Entries[0]))
            (Get-OADUCDelegationMarker -Directory $Directory).ContainsKey($Lyon) | Should -BeFalse
            Test-OADUCDelegatedAccountSid -Sid "$DomainSid-1000" | Should -BeTrue
            Test-OADUCDelegatedAccountSid -Sid "$DomainSid-999" | Should -BeFalse
            Test-OADUCDelegatedAccountSid -Sid 'S-1-5-10' | Should -BeFalse
        }

        It 'Shows a shield on the containers that delegate in the tree and the list, and only them and the path to them with -DelegatedOnly' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            # Its roles, not those of the directory of another test.
            Use-OADUCDomainConfiguration -Directory $Directory
            $Markers = Get-OADUCDelegationMarker -Directory $Directory
            $Path = Get-OADUCDelegationPath -Marker $Markers -DomainDistinguishedName $Domain
            @($Path | Sort-Object) | Should -Be @($Domain, "OU=Paris,OU=Sites,$Domain", "OU=Sites,$Domain", $ParisUsers, $ParisWorkstations)
            (Get-OADUCDelegationPath -Marker $null -DomainDistinguishedName $Domain).Count | Should -Be 0
            $Show = { param($Node) $Node.Header; foreach ($child in $Node.Children) { & $Show $child } }
            $Tree = New-OADUCDirectoryTree -Directory $Directory -Delegation $Markers -DelegatedOnly
            @(& $Show $Tree) | Should -Be @('corp.contoso.com', 'Sites', 'Paris', 'Users', 'Workstations')
            $Users = Find-OADUCTreeNode -Root $Tree -DistinguishedName $ParisUsers
            $Users.HasDelegation | Should -BeTrue
            $Users.DelegationBrush | Should -Be '#107C10'
            $Users.ToolTip | Should -BeLike "$ParisUsers*Delegated to:*GG-Paris-Helpdesk*"
            (Find-OADUCTreeNode -Root $Tree -DistinguishedName $ParisWorkstations).DelegationBrush | Should -Be '#CA5010'
            (Find-OADUCTreeNode -Root $Tree -DistinguishedName "OU=Paris,OU=Sites,$Domain").HasDelegation | Should -BeFalse -Because 'on the path only'
            $All = New-OADUCDirectoryTree -Directory $Directory -Delegation $Markers
            @(& $Show $All).Count | Should -BeGreaterThan 5 -Because 'every container without -DelegatedOnly'
            (Find-OADUCTreeNode -Root $All -DistinguishedName $ParisUsers).HasDelegation | Should -BeTrue
            (Find-OADUCTreeNode -Root (New-OADUCDirectoryTree -Directory $Directory) -DistinguishedName $ParisUsers).HasDelegation | Should -BeFalse -Because 'no markers given'
            $Rows = @(New-OADUCObjectRow -Container @($Directory.FindContainer("OU=Paris,OU=Sites,$Domain").Children) -Delegation $Markers)
            @($Rows | Where-Object HasDelegation | ForEach-Object Name) | Should -Be @('Users', 'Workstations')
            @($Rows | Where-Object Name -EQ 'Users')[0].ToolTip | Should -BeLike 'Delegated to:*'
            @($Rows | Where-Object { -not $_.HasDelegation })[0].ToolTip | Should -BeNullOrEmpty
        }
    }

    Describe 'What the account manages' {
        BeforeAll {
            $Helpdesk = "$DomainSid-1313"
            $Paris = "OU=Paris,OU=Sites,$Domain"
        }

        It 'Reads it from the entries for the account: on the object for an object, on it or below it for a container' {
            $Descriptor = [OADUCSecurityDescriptor]::new()
            $Descriptor.Dacl = [System.Collections.Generic.List[OADUCAce]]::new()
            $Descriptor.Dacl.Add((New-TestAce 5 0x12 0x100 $Helpdesk $ResetPassword $UserClass))
            Test-OADUCManagedDescriptor -Descriptor $Descriptor -Sid @($Helpdesk) -Class $UserClass | Should -BeTrue -Because 'Reset Password applies to a user'
            Test-OADUCManagedDescriptor -Descriptor $Descriptor -Sid @($Helpdesk) -Class ([guid]'bf967a9c-0de6-11d0-a285-00aa003049e2') | Should -BeFalse -Because 'not to a group'
            Test-OADUCManagedDescriptor -Descriptor $Descriptor -Sid @('S-1-5-21-1-2-3-4') -Class $UserClass | Should -BeFalse -Because 'another account'
            $Container = [OADUCSecurityDescriptor]::new()
            $Container.Dacl = [System.Collections.Generic.List[OADUCAce]]::new()
            $Container.Dacl.Add((New-TestAce 5 0x0A 0x100 $Helpdesk $ResetPassword $UserClass))
            Test-OADUCManagedDescriptor -Descriptor $Container -Sid @($Helpdesk) -Container $true | Should -BeTrue -Because 'the users below it'
            Test-OADUCManagedDescriptor -Descriptor $Container -Sid @($Helpdesk) -Class $UserClass | Should -BeFalse -Because 'an entry for the objects below only'
            $Reading = [OADUCSecurityDescriptor]::new()
            $Reading.Dacl = [System.Collections.Generic.List[OADUCAce]]::new()
            $Reading.Dacl.Add((New-TestAce 0 0 0x20094 $Helpdesk))
            $Reading.Dacl.Add((New-TestAce 5 0 0x100 $Helpdesk 'ab721a53-1e2f-11d0-9819-00aa0040529b'))
            $Reading.Dacl.Add((New-TestAce 1 0 0xF01FF $Helpdesk))
            Test-OADUCManagedDescriptor -Descriptor $Reading -Sid @($Helpdesk) | Should -BeFalse -Because 'reading, changing its own password, a denied entry change nothing'
            $Self = [OADUCSecurityDescriptor]::new()
            $Self.Dacl = [System.Collections.Generic.List[OADUCAce]]::new()
            $Self.Dacl.Add((New-TestAce 5 0 0x30 'S-1-5-10' '77b5b886-944a-11d1-aebd-0000f80367c1'))
            Test-OADUCManagedDescriptor -Descriptor $Self -Sid @("$DomainSid-1105") -Self | Should -BeTrue -Because 'SELF is the account on its own object'
            Test-OADUCManagedDescriptor -Descriptor $Self -Sid @("$DomainSid-1105") | Should -BeFalse -Because 'not on another one'
            $Links = [OADUCSecurityDescriptor]::new()
            $Links.Dacl = [System.Collections.Generic.List[OADUCAce]]::new()
            $Links.Dacl.Add((New-TestAce 5 0x12 0x30 $Helpdesk 'f30e3bbe-9ff0-11d1-b603-0000f80367c1'))
            Test-OADUCManagedDescriptor -Descriptor $Links -Sid @($Helpdesk) -Container $true | Should -BeTrue -Because 'a unit has its links'
            Test-OADUCManagedDescriptor -Descriptor $Links -Sid @($Helpdesk) -Class $UserClass | Should -BeFalse -Because 'an object has none: Manage Group Policy links changes no object'
        }

        It 'Keeps the SIDs of the account a domain is read with, one by one' {
            $Ldap = [OADUCLdapDirectory]::new('corp.contoso.com', $Domain, 'dc1.corp.contoso.com', 'Active Directory')
            Mock Get-OADUCAccountGroupSid { , [string[]]@("$script:TestDomainSid-1105", "$script:TestDomainSid-1313", 'S-1-5-32-545') }
            $script:TestDomainSid = $DomainSid
            Set-OADUCDirectoryManager -Directory $Ldap -Connection ([pscustomobject]@{}) -DomainDistinguishedName $Domain -Account 'CORP\tiers1'
            @($Ldap.ManagerSids) | Should -Be @("$DomainSid-1105", "$DomainSid-1313", 'S-1-5-32-545') -Because 'not one text of them'
            $Ldap.AccountSid | Should -Be "$DomainSid-1105"
            Mock Get-OADUCAccountGroupSid { throw 'no access' }
            $Other = [OADUCLdapDirectory]::new('corp.contoso.com', $Domain, 'dc1.corp.contoso.com', 'Active Directory')
            Set-OADUCDirectoryManager -Directory $Other -Connection ([pscustomobject]@{}) -DomainDistinguishedName $Domain -Account 'CORP\tiers1'
            $Other.ManagerSids | Should -BeNullOrEmpty -Because 'nothing greyed when the groups cannot be read'
        }

        It 'Gives an account of a directory in memory its SIDs: its own, its groups and theirs, its primary group' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $null = $Directory.AddGroupMember($Directory.FindObject('GG-Paris-Helpdesk'), @($Directory.FindObject('bdurand')))
            $Sids = Get-OADUCMemoryManagerSid -Directory $Directory -Principal 'bdurand'
            $Sids[0] | Should -Be $Directory.FindObject('bdurand').ObjectSid
            $Sids | Should -Contain $Helpdesk
            $Sids | Should -Contain "$DomainSid-513" -Because 'Domain Users, its primary group'
        }

        It 'Says what a delegated account manages in the sample: its users and workstations, the containers that hold them' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Directory.ManagerSids = Get-OADUCMemoryManagerSid -Directory $Directory -Principal 'GG-Paris-Helpdesk'
            $Directory.ReadManagedState(@($Directory.GetContainers()))
            $Directory.FindObject($ParisUsers).IsManaged | Should -BeTrue -Because 'the users below it are delegated'
            $Directory.FindObject("OU=Workstations,$Paris").IsManaged | Should -BeTrue
            $Directory.FindObject("OU=Laptops,OU=Workstations,$Paris").IsManaged | Should -BeTrue -Because 'it inherits the delegation'
            $Directory.FindObject("OU=Groups,$Paris").IsManaged | Should -BeFalse
            $Directory.FindObject("OU=Tier 0,$Domain").IsManaged | Should -BeFalse
            $Directory.Domain.IsManaged | Should -BeFalse
            Test-OADUCManagedBelow -Container $Directory.Domain | Should -BeTrue -Because 'the path to what it manages'
            $Objects = @($Directory.GetObjects($ParisUsers, $false)) + @($Directory.GetObjects("OU=Groups,$Paris", $false)) + @($Directory.GetObjects("OU=Workstations,$Paris", $false))
            $Directory.ReadManagedState($Objects)
            ($Objects | Where-Object Name -EQ 'Alice Martin').IsManaged | Should -BeTrue -Because 'its password is delegated'
            ($Objects | Where-Object Name -EQ 'GL-Paris-Share-RW').IsManaged | Should -BeFalse
            ($Objects | Where-Object Name -EQ 'PAR-WS-001').IsManaged | Should -BeFalse -Because 'creating computers is not managing those there'
            $Rows = @(New-OADUCObjectRow -Container @($Directory.FindObject($Paris).Children) -Object @($Directory.GetObjects("OU=Groups,$Paris", $false)))
            @($Rows | Where-Object Name -EQ 'Groups').Opacity | Should -BeLessThan 1
            @($Rows | Where-Object Name -EQ 'Users').Opacity | Should -Be 1
            $Hidden = @(New-OADUCObjectRow -Container @($Directory.FindObject($Paris).Children) -Object @($Directory.GetObjects("OU=Groups,$Paris", $false)) -HideUnmanaged)
            @($Hidden.Name) | Should -Be @('Users', 'Workstations')
            $Tree = New-OADUCDirectoryTree -Directory $Directory -HideUnmanaged
            @($Tree.Children.Header) | Should -Be @('Sites') -Because 'only the path to what it manages'
            $Tree.Opacity | Should -BeLessThan 1
            @($Tree.Children[0].Children.Header) | Should -Be @('Paris')
            @($Tree.Children[0].Children[0].Children.Header) | Should -Be @('Users', 'Workstations')
        }

        It 'Manages everything for an administrator of the domain, and in memory unless shown as an account' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Directory.ReadManagedState(@($Directory.GetContainers()))
            @($Directory.GetContainers() | Where-Object { -not $_.IsManaged }).Count | Should -Be 0
            @($Directory.FindObject("OU=Tier 0,$Domain").Allowed) | Should -Be @('Delegate', 'Delete', 'Rename')
        }

        It 'Reads the rights of an account as the domain controller: the first entry that names a right decides it' {
            $Descriptor = [OADUCSecurityDescriptor]::new()
            $Descriptor.Dacl = [System.Collections.Generic.List[OADUCAce]]::new()
            $Name = Get-OADUCNameAttributeGuid -Directory (Import-OADUCDirectory -Path $SamplePath)
            $Name | Should -Not -Be ([guid]::Empty)
            $Computer = [guid]'bf967a86-0de6-11d0-a285-00aa003049e2'
            $Descriptor.Dacl.Add((New-TestAce -Type 1 -Flags 0 -Mask 0x10000 -Sid "$DomainSid-1313"))
            $Descriptor.Dacl.Add((New-TestAce -Type 0 -Flags 0x0A -Mask 0x40000 -Sid "$DomainSid-1313"))
            $Descriptor.Dacl.Add((New-TestAce -Type 5 -Flags 0 -Mask 0x20 -Sid "$DomainSid-1313" -Object $Name))
            $Descriptor.Dacl.Add((New-TestAce -Type 0 -Flags 0 -Mask 0x40000 -Sid "$DomainSid-1313" -Inherited $Computer))
            $Descriptor.Dacl.Add((New-TestAce -Type 0 -Flags 0 -Mask 0x80000 -Sid 'S-1-5-10'))
            Get-OADUCEffectiveMask -Descriptor $Descriptor -Sid "$DomainSid-1313" | Should -Be 0 -Because 'Delete denied, Modify permissions only below it or for the computers'
            Get-OADUCEffectiveMask -Descriptor $Descriptor -Sid "$DomainSid-1313" -ObjectType $Name | Should -Be 0x20
            Get-OADUCEffectiveMask -Descriptor $Descriptor -Sid "$DomainSid-1313" -Class $Computer | Should -Be 0x40000
            Get-OADUCEffectiveMask -Descriptor $Descriptor -Sid "$DomainSid-1313" -Self | Should -Be 0x80000 -Because 'SELF for the account itself'
            Get-OADUCEffectiveMask -Descriptor $Descriptor -Sid "$DomainSid-1100" | Should -Be 0
            $Descriptor.Dacl.Add((New-TestAce -Type 0 -Flags 0 -Mask 0x10000000 -Sid "$DomainSid-1313"))
            Get-OADUCEffectiveMask -Descriptor $Descriptor -Sid "$DomainSid-1100", "$DomainSid-1313" | Should -Be (0xF01FF -band -bnot 0x10000) -Because 'Full control but Delete, denied first'
        }

        It 'Offers an account only what its rights give: delegate, delete and move, rename' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Directory.ManagerSids = Get-OADUCMemoryManagerSid -Directory $Directory -Principal 'GG-Paris-Helpdesk'
            $Directory.ReadManagedState(@($Directory.GetContainers()))
            $Users = @($Directory.GetObjects($ParisUsers, $false))
            $Directory.ReadManagedState($Users)
            @($Directory.FindObject($ParisUsers).Allowed).Count | Should -Be 0 -Because 'the helpdesk resets the passwords there: no permissions, no delete, no name'
            @(($Users | Where-Object Name -EQ 'Alice Martin').Allowed).Count | Should -Be 0
            @($Directory.FindObject("OU=Tier 0,$Domain").Allowed).Count | Should -Be 0 -Because 'not managed'
            Test-OADUCDelegationAllowed -Item $Directory.FindObject($ParisUsers) | Should -BeFalse

            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Unit = $Directory.FindContainer($ParisUsers)
            $null = $Directory.AddPermission($Unit, [OADUCAce[]]@(
                    ConvertTo-OADUCAce -Directory $Directory -Permission @{ principal = 'GG-Paris-Helpdesk'; rights = 'WriteDacl' }
                    ConvertTo-OADUCAce -Directory $Directory -Permission @{ principal = 'GG-Paris-Helpdesk'; rights = 'DeleteChild'; objectType = 'user' }
                    ConvertTo-OADUCAce -Directory $Directory -Permission @{ principal = 'GG-Paris-Helpdesk'; rights = 'WriteProperty'; objectType = 'name'; appliesTo = 'Descendants'; inheritedObjectType = 'user' }
                ))
            $Directory.ManagerSids = Get-OADUCMemoryManagerSid -Directory $Directory -Principal 'GG-Paris-Helpdesk'
            $Directory.ReadManagedState(@($Directory.GetContainers()))
            $Users = @($Directory.GetObjects($ParisUsers, $false))
            $Directory.ReadManagedState($Users)
            @($Unit.Allowed) | Should -Be @('Delegate')
            Test-OADUCDelegationAllowed -Item $Unit | Should -BeTrue
            @(($Users | Where-Object Name -EQ 'Alice Martin').Allowed) | Should -Be @('Delete', 'Rename') -Because 'its container lets the users be deleted, their name written'
            Test-OADUCDelegationAllowed -Item $Directory.FindObject("OU=Workstations,OU=Paris,OU=Sites,$Domain") | Should -BeFalse
        }
    }
}

