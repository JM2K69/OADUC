#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.5.0' }

# The properties of an object (OADUCProperty.ps1, Get-OADUCObjectProperty): its attributes read
# when they are asked for, turned into the pages Active Directory Users and Computers shows for its
# kind; the pages built without a domain controller, the sample read in memory, the reading over
# LDAP mocked (OADUC.Ldap.tests.ps1 reads a real one).
BeforeDiscovery {
    $ModuleManifest = Join-Path $PSScriptRoot '..' '..' 'OADUC' 'OADUC.psd1'
    Get-Module OADUC | Remove-Module -Force
    Import-Module $ModuleManifest -Force
}

InModuleScope -ModuleName OADUC {
    BeforeAll {
        $SamplePath = Join-Path $PSScriptRoot '..' '..' 'OADUC' 'Samples' 'Directory.sample.json'
        # The attributes of an object as a domain controller gives them: the values of each name.
        function New-TestAttribute {
            param([hashtable]$Values)
            $attributes = [System.Collections.Generic.Dictionary[string, object[]]]::new([System.StringComparer]::OrdinalIgnoreCase)
            foreach ($name in $Values.Keys) { $attributes[$name] = [object[]]@($Values[$name]) }
            $attributes
        }
        # A field of a page of the pages given.
        function Get-TestField {
            param([object[]]$Pages, [string]$Page, [string]$Label)
            @(@($Pages | Where-Object Name -EQ $Page)[0].Fields | Where-Object Label -EQ $Label)[0]
        }
        function Get-TestPage {
            param([object[]]$Pages, [string]$Page)
            @($Pages | Where-Object Name -EQ $Page)[0]
        }
        # A search entry as Invoke-OADUCLdapSearch gives it.
        function New-TestEntry {
            param([string]$Dn, [hashtable]$Attributes)
            [pscustomobject]@{ DistinguishedName = $Dn; Attributes = $Attributes }
        }
        $Domain = 'DC=corp,DC=contoso,DC=com'
        $Time = { param([string]$Text) ([datetime]::ParseExact($Text, 'yyyy-MM-dd HH:mm:ss', [cultureinfo]::InvariantCulture, 'AssumeUniversal,AdjustToUniversal')).ToLocalTime().ToString('yyyy-MM-dd HH:mm:ss', [cultureinfo]::InvariantCulture) }
    }
    Describe 'Pages of the properties' {
        AfterEach { $null = Set-OADUCLanguage -Language 'en-US' }

        It 'Shows a user as Active Directory Users and Computers: its pages, its account, its organization, its groups' {
            $Attributes = New-TestAttribute @{
                objectClass = @('top', 'person', 'organizationalPerson', 'user'); name = 'Zoe Martin'; distinguishedName = "CN=Zoe Martin,OU=Users,OU=Paris,$Domain"
                givenName = 'Zoe'; sn = 'Martin'; displayName = 'Zoe Martin'; mail = 'zoe.martin@contoso.com'; telephoneNumber = '+33 1 23 45 67 89'
                l = 'Paris'; co = 'France'; sAMAccountName = 'zmartin'; userPrincipalName = 'zmartin@corp.contoso.com'
                # Normal account, disabled, password never expires, not delegated
                userAccountControl = "$(0x200 -bor 0x2 -bor 0x10000 -bor 0x100000)"; 'msDS-User-Account-Control-Computed' = '16'; pwdLastSet = '0'
                accountExpires = '9223372036854775807'; whenCreated = '20250102030405.0Z'; whenChanged = '20250203040506.0Z'; uSNCreated = '12345'; uSNChanged = '23456'
                profilePath = '\\fs\profiles\zmartin'; homeDrive = 'H:'; mobile = '+33 6 00 00 00 00'; title = 'Accountant'; department = 'Finance'
                manager = "CN=Alice Martin,OU=Users,OU=Paris,$Domain"; directReports = @("CN=Paul Durand,OU=Users,OU=Lyon,$Domain")
                memberOf = @("CN=Paris - All,OU=Groups,OU=Paris,$Domain", "CN=GL-Paris-Share-RW,OU=Groups,OU=Paris,$Domain")
                canonicalName = 'corp.contoso.com/Paris/Users/Zoe Martin'
            }
            $Pages = @(New-OADUCPropertyPage -Attributes $Attributes -DomainName 'corp.contoso.com' -NetBiosName 'CORP' -PrimaryGroup "CN=Domain Users,CN=Users,$Domain")
            @($Pages.Name) | Should -Be @('General', 'Address', 'Account', 'Profile', 'Telephones', 'Organization', 'Member Of', 'Object')
            (Get-TestField $Pages 'General' 'Display name').Value | Should -Be 'Zoe Martin'
            (Get-TestField $Pages 'General' 'Telephone number').Value | Should -Be '+33 1 23 45 67 89'
            (Get-TestField $Pages 'Address' 'Country/region').Value | Should -Be 'France'
            (Get-TestField $Pages 'Account' 'User logon name').Value | Should -Be 'zmartin@corp.contoso.com'
            (Get-TestField $Pages 'Account' 'User logon name (pre-Windows 2000)').Value | Should -Be 'CORP\zmartin'
            $Flags = @((Get-TestPage $Pages 'Account').Fields | Where-Object IsFlag)
            $Flags.Count | Should -Be 8
            @($Flags | Where-Object Checked).Label | Should -Be @(
                'Unlock account. This account is currently locked out', 'User must change password at next logon', 'Password never expires',
                'Account is disabled', 'Account is sensitive and cannot be delegated')
            (Get-TestField $Pages 'Account' 'Account expires').Value | Should -Be 'Never'
            (Get-TestField $Pages 'Account' 'Password last set').Value | Should -Be '' -Because 'to be changed at the next logon'
            (Get-TestField $Pages 'Profile' 'Profile path').Value | Should -Be '\\fs\profiles\zmartin'
            (Get-TestField $Pages 'Telephones' 'Mobile').Value | Should -Be '+33 6 00 00 00 00'
            (Get-TestField $Pages 'Organization' 'Manager').Value | Should -Be 'Alice Martin'
            @((Get-TestPage $Pages 'Organization').Items.Name) | Should -Be @('Paul Durand') -Because 'the direct reports'
            $MemberOf = Get-TestPage $Pages 'Member Of'
            $MemberOf.IsList | Should -BeTrue
            @($MemberOf.Items.Name) | Should -Be @('Domain Users', 'GL-Paris-Share-RW', 'Paris - All') -Because 'by name, the primary group with the others'
            @($MemberOf.Items | Where-Object IsPrimary).Name | Should -Be @('Domain Users')
            $MemberOf.Items[1].Folder | Should -Be 'corp.contoso.com/Paris/Groups'
            (Get-TestField $Pages 'Object' 'Canonical name of object').Value | Should -Be 'corp.contoso.com/Paris/Users/Zoe Martin'
            (Get-TestField $Pages 'Object' 'Object class').Value | Should -Be 'user'
            (Get-TestField $Pages 'Object' 'Created').Value | Should -Be (& $Time '2025-01-02 03:04:05') -Because 'in local time'
            (Get-TestField $Pages 'Object' 'Update Sequence Numbers (USNs): Current').Value | Should -Be '23456'
        }

        It 'Says the words of a value in the language of the interface' {
            $null = Set-OADUCLanguage -Language 'fr-FR'
            $Pages = @(New-OADUCPropertyPage -Attributes (New-TestAttribute @{ objectClass = @('top', 'user'); accountExpires = '0' }) -DomainName 'corp.contoso.com')
            (Get-TestField $Pages 'Account' 'Account expires').Value | Should -Be 'Jamais'
            $Group = @(New-OADUCPropertyPage -Attributes (New-TestAttribute @{ objectClass = @('top', 'group'); groupType = '-2147483646' }) -DomainName 'corp.contoso.com')
            (Get-TestField $Group 'General' 'Group type').Value | Should -Be "S$([char]0xE9)curit$([char]0xE9)"
            (Get-TestPage $Group 'General').Name | Should -Be 'General' -Because 'the window translates the names of the pages and the labels'
        }

        It 'Reads the lock of an account from lockoutTime when the domain controller does not compute it' {
            $Locked = @(New-OADUCPropertyPage -Attributes (New-TestAttribute @{ objectClass = @('top', 'user'); lockoutTime = '133000000000000000' }) -DomainName 'corp.contoso.com')
            (Get-TestField $Locked 'Account' 'Unlock account. This account is currently locked out').Checked | Should -BeTrue
            $Computed = @(New-OADUCPropertyPage -Attributes (New-TestAttribute @{ objectClass = @('top', 'user'); lockoutTime = '133000000000000000'; 'msDS-User-Account-Control-Computed' = '0' }) -DomainName 'corp.contoso.com')
            (Get-TestField $Computed 'Account' 'Unlock account. This account is currently locked out').Checked | Should -BeFalse -Because 'the lockout has ended'
            (Get-TestField $Computed 'Account' 'User must change password at next logon').Checked | Should -BeFalse -Because 'pwdLastSet is not read'
        }

        It 'Shows a group <Case>: its scope, its type, its members' -ForEach @(
            @{ Case = 'global security'; GroupType = '-2147483646'; Scope = 'Global'; Type = 'Security' }
            @{ Case = 'domain local security'; GroupType = '-2147483644'; Scope = 'Domain Local'; Type = 'Security' }
            @{ Case = 'universal distribution'; GroupType = '8'; Scope = 'Universal'; Type = 'Distribution' }
        ) {
            $Attributes = New-TestAttribute @{
                objectClass = @('top', 'group'); name = 'Admins'; sAMAccountName = 'Admins'; groupType = $GroupType; info = 'A note'
                member = @("CN=Zoe Martin,OU=Users,OU=Paris,$Domain", "CN=Alice Martin,OU=Users,OU=Paris,$Domain"); managedBy = "CN=Alice Martin,OU=Users,OU=Paris,$Domain"
            }
            $Pages = @(New-OADUCPropertyPage -Attributes $Attributes -DomainName 'corp.contoso.com')
            @($Pages.Name) | Should -Be @('General', 'Members', 'Member Of', 'Managed By', 'Object')
            (Get-TestField $Pages 'General' 'Group scope').Value | Should -Be $Scope
            (Get-TestField $Pages 'General' 'Group type').Value | Should -Be $Type
            (Get-TestField $Pages 'General' 'Notes').Value | Should -Be 'A note'
            @((Get-TestPage $Pages 'Members').Items.Name) | Should -Be @('Alice Martin', 'Zoe Martin')
            (Get-TestPage $Pages 'Member Of').IsList | Should -BeTrue
            (Get-TestPage $Pages 'Member Of').Items.Count | Should -Be 0 -Because 'a member of no group'
            (Get-TestField $Pages 'Managed By' 'Name').Value | Should -Be 'Alice Martin'
            (Get-TestField $Pages 'Managed By' 'Folder').Value | Should -Be 'corp.contoso.com/Paris/Users'
        }

        It 'Shows a computer as <Role>: its name, its system, its groups' -ForEach @(
            @{ Role = 'Workstation or server'; Control = 0x1000 }
            @{ Role = 'Domain controller'; Control = 0x82000 }
            @{ Role = 'Read-only domain controller'; Control = 0x4001000 }
        ) {
            $Attributes = New-TestAttribute @{
                objectClass = @('top', 'person', 'organizationalPerson', 'user', 'computer'); name = 'PAR-WS-001'; sAMAccountName = 'PAR-WS-001$'
                dNSHostName = 'par-ws-001.corp.contoso.com'; userAccountControl = "$Control"; operatingSystem = 'Windows 11 Enterprise'
                operatingSystemVersion = '10.0 (26100)'; location = 'Paris, floor 2'
            }
            $Pages = @(New-OADUCPropertyPage -Attributes $Attributes -DomainName 'corp.contoso.com' -PrimaryGroup "CN=Domain Computers,CN=Users,$Domain")
            @($Pages.Name) | Should -Be @('General', 'Operating System', 'Member Of', 'Location', 'Managed By', 'Object')
            (Get-TestField $Pages 'General' 'Computer name (pre-Windows 2000)').Value | Should -Be 'PAR-WS-001'
            (Get-TestField $Pages 'General' 'Role').Value | Should -Be $Role
            (Get-TestField $Pages 'General' 'Account is disabled').Checked | Should -BeFalse
            (Get-TestField $Pages 'Operating System' 'Name').Value | Should -Be 'Windows 11 Enterprise'
            (Get-TestField $Pages 'Operating System' 'Version').Value | Should -Be '10.0 (26100)'
            @((Get-TestPage $Pages 'Member Of').Items | Where-Object IsPrimary).Name | Should -Be @('Domain Computers')
            (Get-TestField $Pages 'Location' 'Location').Value | Should -Be 'Paris, floor 2'
            (Get-TestField $Pages 'Managed By' 'Name').Value | Should -Be ''
        }

        It 'Shows the LAPS of a computer: Windows LAPS first, else legacy LAPS, when its password expires' {
            $Expires = [datetime]::new(2026, 12, 18, 7, 45, 10, [DateTimeKind]::Utc)
            $Computer = @{ objectClass = @('top', 'person', 'organizationalPerson', 'user', 'computer'); name = 'PAR-WS-001'; userAccountControl = '4096' }
            $Pages = @(New-OADUCPropertyPage -Attributes (New-TestAttribute ($Computer + @{ 'msLAPS-PasswordExpirationTime' = "$($Expires.ToFileTimeUtc())"; 'ms-Mcs-AdmPwdExpirationTime' = '0' })) -DomainName 'corp.contoso.com')
            @($Pages.Name) | Should -Be @('General', 'Operating System', 'Member Of', 'Location', 'Managed By', 'LAPS', 'Object')
            (Get-TestField $Pages 'LAPS' 'Type').Value | Should -Be 'Windows LAPS'
            (Get-TestField $Pages 'LAPS' 'Current LAPS password expiration').Value | Should -Be (& $Time '2026-12-18 07:45:10')
            @((Get-TestPage $Pages 'LAPS').Fields.Label) | Should -Not -Contain 'LAPS password' -Because 'the password is read when it is asked for, by the window'
            $Legacy = @(New-OADUCPropertyPage -Attributes (New-TestAttribute ($Computer + @{ 'ms-Mcs-AdmPwdExpirationTime' = '0' })) -DomainName 'corp.contoso.com')
            (Get-TestField $Legacy 'LAPS' 'Type').Value | Should -Be 'Legacy Microsoft LAPS'
            (Get-TestField $Legacy 'LAPS' 'Current LAPS password expiration').Value | Should -Be 'None'
            @(New-OADUCPropertyPage -Attributes (New-TestAttribute $Computer) -DomainName 'corp.contoso.com').Name | Should -Not -Contain 'LAPS'
            $Group = New-TestAttribute @{ objectClass = @('top', 'group'); 'msLAPS-PasswordExpirationTime' = '0' }
            @(New-OADUCPropertyPage -Attributes $Group -DomainName 'corp.contoso.com').Name | Should -Not -Contain 'LAPS' -Because 'only a computer has LAPS'
        }

        It 'Shows on the page Object whether it is protected from accidental deletion, when it is known' {
            $Unit = New-TestAttribute @{ objectClass = @('top', 'organizationalUnit'); name = 'Staging' }
            (Get-TestField @(New-OADUCPropertyPage -Attributes $Unit -DomainName 'corp.contoso.com' -Protected $true) 'Object' 'Protect object from accidental deletion').Checked | Should -BeTrue
            $Field = Get-TestField @(New-OADUCPropertyPage -Attributes $Unit -DomainName 'corp.contoso.com' -Protected $false) 'Object' 'Protect object from accidental deletion'
            $Field.IsFlag | Should -BeTrue
            $Field.Checked | Should -BeFalse
            Get-TestField @(New-OADUCPropertyPage -Attributes $Unit -DomainName 'corp.contoso.com') 'Object' 'Protect object from accidental deletion' | Should -BeNullOrEmpty -Because 'not read'
        }

        It 'Shows a contact, an organizational unit and another object as their kind' {
            $Contact = @(New-OADUCPropertyPage -Attributes (New-TestAttribute @{ objectClass = @('top', 'person', 'organizationalPerson', 'contact'); givenName = 'Paul' }) -DomainName 'corp.contoso.com')
            @($Contact.Name) | Should -Be @('General', 'Address', 'Telephones', 'Organization', 'Member Of', 'Object')
            (Get-TestField $Contact 'General' 'First name').Value | Should -Be 'Paul'
            $Unit = @(New-OADUCPropertyPage -Attributes (New-TestAttribute @{ objectClass = @('top', 'organizationalUnit'); description = 'Paris'; l = 'Paris' }) -DomainName 'corp.contoso.com')
            @($Unit.Name) | Should -Be @('General', 'Managed By', 'Object')
            (Get-TestField $Unit 'General' 'City').Value | Should -Be 'Paris'
            $Other = @(New-OADUCPropertyPage -Attributes (New-TestAttribute @{ objectClass = @('top', 'printQueue'); description = 'Floor 2' }) -DomainName 'corp.contoso.com')
            @($Other.Name) | Should -Be @('General', 'Object')
            (Get-TestField $Other 'Object' 'Object class').Value | Should -Be 'printQueue'
        }

        It 'Names the canonical name of an object from its DN when the domain controller does not give it' {
            $Pages = @(New-OADUCPropertyPage -Attributes (New-TestAttribute @{ objectClass = @('top', 'user'); name = 'Zoe Martin'; distinguishedName = "CN=Zoe Martin,OU=Users,OU=Paris,$Domain" }) -DomainName 'corp.contoso.com')
            (Get-TestField $Pages 'Object' 'Canonical name of object').Value | Should -Be 'corp.contoso.com/Paris/Users/Zoe Martin'
            (Get-TestField $Pages 'Account' 'User logon name (pre-Windows 2000)').Value | Should -Be '' -Because 'neither the account nor the NetBIOS name is known'
        }

        It 'Adds the page of every attribute in the advanced view: by name, the values joined' {
            $Attributes = New-TestAttribute @{ objectClass = @('top', 'group'); name = 'Admins'; member = @('CN=B', 'CN=A'); groupType = '-2147483646' }
            @(New-OADUCPropertyPage -Attributes $Attributes -DomainName 'corp.contoso.com').Name | Should -Not -Contain 'Attributes'
            $Pages = @(New-OADUCPropertyPage -Attributes $Attributes -DomainName 'corp.contoso.com' -Advanced)
            $Pages[-1].Name | Should -Be 'Attributes'
            @($Pages[-1].Fields.Label) | Should -Be @('groupType', 'member', 'name', 'objectClass')
            (Get-TestField $Pages 'Attributes' 'member').Value | Should -Be 'CN=B; CN=A' -Because 'as the domain controller gives them'
            (Get-TestField $Pages 'Attributes' 'objectClass').ToString() | Should -Be 'objectClass: top; group'
        }

        It 'Shows a time as the pages do, in local time, and no time for 0 or never' {
            Format-OADUCAttributeTime '' | Should -Be ''
            Format-OADUCAttributeTime '0' | Should -Be ''
            Format-OADUCAttributeTime '9223372036854775807' | Should -Be ''
            Format-OADUCAttributeTime 'not a time' | Should -Be ''
            Format-OADUCAttributeTime '20250102030405.0Z' | Should -Be (& $Time '2025-01-02 03:04:05')
            $FileTime = [datetime]::new(2025, 6, 7, 8, 9, 10, [DateTimeKind]::Utc).ToFileTimeUtc()
            Format-OADUCAttributeTime "$FileTime" | Should -Be (& $Time '2025-06-07 08:09:10')
        }

        It 'Shows the bytes of an attribute as a GUID, a SID, else in hexadecimal' {
            $Guid = [guid]'2c050a15-57ca-0e52-fadb-ffed87395f86'
            ConvertFrom-OADUCBinaryAttribute -Name 'objectGUID' -Bytes $Guid.ToByteArray() | Should -Be '2c050a15-57ca-0e52-fadb-ffed87395f86'
            $Sid = 'S-1-5-21-1004336348-1177238915-682003330-512'
            ConvertFrom-OADUCBinaryAttribute -Name 'objectSid' -Bytes ([OADUCSecurityDescriptor]::ConvertSidToBytes($Sid)) | Should -Be $Sid
            ConvertFrom-OADUCBinaryAttribute -Name 'objectGUID' -Bytes ([byte[]](1, 2, 3)) | Should -Be '0x010203' -Because 'not 16 bytes'
            ConvertFrom-OADUCBinaryAttribute -Name 'logonHours' -Bytes ([byte[]]@(255) * 3) | Should -Be '0xFFFFFF'
            ConvertFrom-OADUCBinaryAttribute -Name 'thumbnailPhoto' -Bytes ([byte[]]::new(100)) | Should -Be ('0x' + ('00' * 64) + '... (100 bytes)')
            ConvertFrom-OADUCBinaryAttribute -Name 'thumbnailPhoto' -Bytes ([byte[]]@()) | Should -Be '0x'
        }
    }

    Describe 'Properties of an object of a directory' {
        BeforeAll {
            $Users = "OU=Users,OU=Paris,OU=Sites,$Domain"
        }

        It 'Reads the properties of an object of the sample: its pages, its primary group, the members of a group' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Sheet = Get-OADUCObjectProperty -Directory $Directory -DistinguishedName "CN=Alice Martin,$Users"
            $Sheet | Should -BeOfType ([OADUCPropertySheet])
            $Sheet.Name | Should -Be 'Alice Martin'
            "$Sheet" | Should -Be 'Alice Martin'
            $Sheet.ObjectClass | Should -Be 'user'
            $Sheet.Attributes['SAMACCOUNTNAME'] | Should -Be @('amartin') -Because 'the attributes by their name, whatever its case'
            (Get-TestField $Sheet.Pages 'Account' 'User logon name (pre-Windows 2000)').Value | Should -Be 'CORP\amartin'
            $MemberOf = $Sheet.GetPage('Member Of')
            @($MemberOf.Items.Name) | Should -Be @('Domain Users', 'GL-Paris-Share-RW')
            @($MemberOf.Items | Where-Object IsPrimary).Name | Should -Be @('Domain Users') -Because 'the RID of its primaryGroupID in the domain of its SID'
            $Sheet.GetPage('Attributes') | Should -BeNullOrEmpty
            $Group = Get-OADUCObjectProperty -Directory $Directory -DistinguishedName "CN=GL-Paris-Share-RW,OU=Groups,OU=Paris,OU=Sites,$Domain" -Advanced
            @($Group.GetPage('Members').Items.Name) | Should -Contain 'Alice Martin' -Because 'the objects whose memberOf has it'
            $Group.Pages[-1].Name | Should -Be 'Attributes'
            (Get-OADUCObjectProperty -Directory $Directory -DistinguishedName "OU=Paris,OU=Sites,$Domain").ObjectClass | Should -Be 'organizationalUnit'
        }

        It 'Reads whether an object of the sample is protected from accidental deletion, not for the domain' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Staging = "OU=Staging,$Domain"
            (Get-TestField (Get-OADUCObjectProperty -Directory $Directory -DistinguishedName $Staging).Pages 'Object' 'Protect object from accidental deletion').Checked | Should -BeFalse
            $Directory.SetDeletionProtection($Directory.FindObject($Staging), $true)
            (Get-TestField (Get-OADUCObjectProperty -Directory $Directory -DistinguishedName $Staging).Pages 'Object' 'Protect object from accidental deletion').Checked | Should -BeTrue
            (Get-TestField (Get-OADUCObjectProperty -Directory $Directory -DistinguishedName "CN=Alice Martin,$Users").Pages 'Object' 'Protect object from accidental deletion').IsFlag | Should -BeTrue -Because 'an object too'
            Get-TestField (Get-OADUCObjectProperty -Directory $Directory -DistinguishedName $Domain).Pages 'Object' 'Protect object from accidental deletion' | Should -BeNullOrEmpty -Because 'the domain is never deleted'
        }

        It 'Reads the properties of the objects piped' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Sheets = @(Get-OADUCObject -Directory $Directory -Container $Users | Get-OADUCObjectProperty -Directory $Directory)
            $Sheets.Count | Should -BeGreaterThan 1
            @($Sheets.Name) | Should -Contain 'Alice Martin'
        }

        It 'Reads the LAPS of a computer of the sample with its properties, never its password' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            $Sheet = Get-OADUCObjectProperty -Directory $Directory -DistinguishedName $Directory.FindObject('PAR-WS-001').DistinguishedName
            (Get-TestField $Sheet.Pages 'LAPS' 'Type').Value | Should -Be 'Windows LAPS'
            (Get-TestField $Sheet.Pages 'LAPS' 'Current LAPS password expiration').Value | Should -Be (& $Time '2026-12-18 07:45:10')
            $Legacy = Get-OADUCObjectProperty -Directory $Directory -DistinguishedName $Directory.FindObject('PAR-WS-002').DistinguishedName -Advanced
            (Get-TestField $Legacy.Pages 'LAPS' 'Type').Value | Should -Be 'Legacy Microsoft LAPS'
            @($Legacy.Attributes.Keys) | Should -Contain 'ms-Mcs-AdmPwdExpirationTime'
            "$(@($Legacy.GetPage('Attributes').Fields.Value))" | Should -Not -BeLike '*Hn7$pB3%cX9&*'
            (Get-OADUCObjectProperty -Directory $Directory -DistinguishedName $Directory.FindObject('NEW-WS-1234').DistinguishedName).GetPage('LAPS') | Should -BeNullOrEmpty
        }

        It 'Says why the properties of an object cannot be read' {
            $Directory = Import-OADUCDirectory -Path $SamplePath
            { Get-OADUCObjectProperty -Directory $Directory -DistinguishedName "CN=Nobody,$Domain" } | Should -Throw '*not in the directory*'
            { $Directory.ReadAttributes('') } | Should -Throw '*object is required*'
            $Directory.FindDistinguishedNameBySid('') | Should -BeNullOrEmpty
        }

        It 'Reads every attribute over LDAP: one base search, the bytes as text, the members range by range, the primary group by its SID' {
            $Ldap = [OADUCLdapDirectory]::new('corp.contoso.com', $Domain, 'dc1.corp.contoso.com', 'Active Directory')
            $Ldap.NetBiosName = 'CORP'
            $script:TestGuid = [guid]::NewGuid()
            $script:TestSid = 'S-1-5-21-1004336348-1177238915-682003330-1104'
            Mock New-OADUCDirectoryConnection { [pscustomobject]@{} | Add-Member -MemberType ScriptMethod -Name Dispose -Value { } -PassThru }
            Mock Invoke-OADUCLdapSearch -ParameterFilter { $Attribute -contains '*' } {
                New-TestEntry $SearchBase @{
                    objectClass = [object[]]@('top', 'person', 'organizationalPerson', 'user'); name = [object[]]@('Zoe Martin'); sAMAccountName = [object[]]@('zmartin')
                    objectGUID = [object[]]@(, $script:TestGuid.ToByteArray()); objectSid = [object[]]@(, [OADUCSecurityDescriptor]::ConvertSidToBytes($script:TestSid))
                    primaryGroupID = [object[]]@('513'); 'member;range=0-1' = [object[]]@('CN=A,DC=corp,DC=contoso,DC=com', 'CN=B,DC=corp,DC=contoso,DC=com')
                }
            }
            Mock Invoke-OADUCLdapSearch -ParameterFilter { "$Attribute" -eq 'member;range=2-*' } {
                New-TestEntry $SearchBase @{ 'member;range=2-*' = [object[]]@('CN=C,DC=corp,DC=contoso,DC=com') }
            }
            Mock Invoke-OADUCLdapSearch -ParameterFilter { $Filter -like '(objectSid=*' } {
                New-TestEntry 'CN=Domain Users,CN=Users,DC=corp,DC=contoso,DC=com' @{ distinguishedName = [object[]]@('CN=Domain Users,CN=Users,DC=corp,DC=contoso,DC=com') }
            }
            $Sheet = Get-OADUCObjectProperty -Directory $Ldap -DistinguishedName "CN=Zoe Martin,$Users"
            $Sheet.Attributes['objectGUID'] | Should -Be @($script:TestGuid.ToString())
            $Sheet.Attributes['objectSid'] | Should -Be @($script:TestSid)
            $Sheet.Attributes['member'] | Should -Be @('CN=A,DC=corp,DC=contoso,DC=com', 'CN=B,DC=corp,DC=contoso,DC=com', 'CN=C,DC=corp,DC=contoso,DC=com')
            $Sheet.Attributes.ContainsKey('member;range=0-1') | Should -BeFalse
            @($Sheet.GetPage('Member Of').Items | Where-Object IsPrimary).Name | Should -Be @('Domain Users')
            (Get-TestField $Sheet.Pages 'Object' 'SID').Value | Should -Be $script:TestSid
            Should -Invoke Invoke-OADUCLdapSearch -Times 1 -Exactly -ParameterFilter {
                $SearchBase -eq "CN=Zoe Martin,$Users" -and $Scope -eq 'Base' -and $BinaryAttribute -contains 'objectSid' -and $Attribute -contains 'canonicalName' -and $Attribute -contains 'msDS-User-Account-Control-Computed'
            }
            Should -Invoke Invoke-OADUCLdapSearch -Times 1 -Exactly -ParameterFilter { "$Attribute" -eq 'member;range=2-*' }
            Should -Invoke Invoke-OADUCLdapSearch -Times 1 -Exactly -ParameterFilter {
                $Filter -like '(objectSid=*' -and $Scope -eq 'Subtree' -and $SearchBase -eq 'DC=corp,DC=contoso,DC=com' -and $First -eq 1
            }
        }

        It 'Never gives a LAPS password with the attributes of a computer, even to an account that may read it' {
            $Ldap = [OADUCLdapDirectory]::new('corp.contoso.com', $Domain, 'dc1.corp.contoso.com', 'Active Directory')
            $script:TestExpires = [datetime]::new(2026, 12, 18, 7, 45, 10, [DateTimeKind]::Utc).ToFileTimeUtc()
            Mock New-OADUCDirectoryConnection { [pscustomobject]@{} | Add-Member -MemberType ScriptMethod -Name Dispose -Value { } -PassThru }
            Mock Invoke-OADUCLdapSearch -ParameterFilter { $Attribute -contains '*' } {
                New-TestEntry $SearchBase @{
                    objectClass = [object[]]@('top', 'person', 'organizationalPerson', 'user', 'computer'); name = [object[]]@('PAR-WS-001')
                    'msLAPS-PasswordExpirationTime' = [object[]]@("$script:TestExpires"); 'msLAPS-Password' = [object[]]@('{"n":"Administrator","t":"1dd0000","p":"Kq7#x"}')
                    'msLAPS-EncryptedPassword' = [object[]]@(, [byte[]](1..40)); 'msLAPS-EncryptedPasswordHistory' = [object[]]@(, [byte[]](1..40))
                    'ms-Mcs-AdmPwd' = [object[]]@('Hn7$pB3%cX9&'); 'ms-mcs-admpwdexpirationtime' = [object[]]@('0')
                }
            }
            $Sheet = Get-OADUCObjectProperty -Directory $Ldap -DistinguishedName "CN=PAR-WS-001,OU=Workstations,$Domain" -Advanced
            foreach ($Name in $script:OADUCLapsSecretAttribute) { $Sheet.Attributes.ContainsKey($Name) | Should -BeFalse -Because "$Name holds a password" }
            "$(@($Sheet.GetPage('Attributes').Fields.Value))" | Should -Not -BeLike '*Kq7#x*'
            (Get-TestField $Sheet.Pages 'LAPS' 'Type').Value | Should -Be 'Windows LAPS'
            (Get-TestField $Sheet.Pages 'LAPS' 'Current LAPS password expiration').Value | Should -Be (& $Time '2026-12-18 07:45:10')
            Should -Invoke Invoke-OADUCLdapSearch -Times 1 -Exactly -ParameterFilter { $BinaryAttribute -contains 'msLAPS-EncryptedPassword' -and $BinaryAttribute -contains 'msLAPS-EncryptedDSRMPasswordHistory' } -Because 'an encrypted password is not a text'
        }

        It 'Says in the technical log why the attributes of an object cannot be read' {
            $Ldap = [OADUCLdapDirectory]::new('corp.contoso.com', $Domain, 'dc1.corp.contoso.com', 'Samba AD')
            Mock New-OADUCDirectoryConnection { [pscustomobject]@{} | Add-Member -MemberType ScriptMethod -Name Dispose -Value { } -PassThru }
            Mock Invoke-OADUCLdapSearch { throw 'The server is not operational.' }
            Mock Write-OADUCLogEntry { }
            { Get-OADUCObjectProperty -Directory $Ldap -DistinguishedName "CN=Zoe Martin,$Users" } | Should -Throw '*not operational*'
            Should -Invoke Write-OADUCLogEntry -Times 1 -Exactly -ParameterFilter { $Level -eq 'Error' -and $Message -eq "The attributes of CN=Zoe Martin,$Users cannot be read from dc1.corp.contoso.com." }
            Mock Invoke-OADUCLdapSearch { }
            { Get-OADUCObjectProperty -Directory $Ldap -DistinguishedName "CN=Nobody,$Domain" } | Should -Throw '*not in the directory*'
        }
    }
}
