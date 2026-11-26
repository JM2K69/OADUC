<#
    The properties of an object, as the property pages of Active Directory Users and Computers show
    them: read when they are asked for (one base search of the object, every attribute), then
    turned into pages by the kind of the object (New-OADUCPropertyPage): General, Address, Account,
    Profile, Telephones, Organization, Member Of, Members, Managed By, Operating System, Location,
    LAPS, Object, and Security and Attributes in the advanced view. The attributes that hold a LAPS password are
    never read with the others: the LAPS page reads the password when it is asked for. Read only: the window of the properties changes the
    members (Add, Remove of the pages Members and Member Of) through the directory. The
    labels are the English texts, translated by the window; the values that are words (Never,
    Global...) are in the language of the interface.
    The pages are kept free of any Avalonia type, so that they can be tested without a window.
#>

# The attributes read as bytes, then shown as their text: a GUID, a SID, else hexadecimal.
$script:OADUCBinaryAttribute = @(
    'objectGUID', 'objectSid', 'sIDHistory', 'mS-DS-CreatorSID', 'securityIdentifier', 'msExchMailboxGuid', 'msExchMasterAccountSid',
    'mS-DS-ConsistencyGuid', 'msDS-GenerationId', 'thumbnailPhoto', 'jpegPhoto', 'userCertificate', 'cACertificate', 'logonHours',
    'msDS-ManagedPasswordId', 'msDS-AllowedToActOnBehalfOfOtherIdentity', 'dSASignature', 'userSMIMECertificate'
)

# A value of an attribute read as bytes, as text: the GUID of a GUID, the SID of a SID, else the
# bytes in hexadecimal (the first 64).
function ConvertFrom-OADUCBinaryAttribute {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)] [string]$Name,
        [Parameter(Mandatory)] [AllowEmptyCollection()] [byte[]]$Bytes
    )

    if ($Name -match 'guid$' -and $Bytes.Length -eq 16) { return [guid]::new($Bytes).ToString() }
    if ($Name -match 'sid$|^sidhistory$|^securityidentifier$' -and $Bytes.Length -ge 8) {
        try { return [OADUCSecurityDescriptor]::ConvertSidToString($Bytes, 0) } catch { Write-Verbose "Not a SID: $Name" }
    }
    $shown = [Convert]::ToHexString($Bytes, 0, [Math]::Min(64, $Bytes.Length))
    if ($Bytes.Length -gt 64) { $shown += "... ($($Bytes.Length) bytes)" }
    "0x$shown"
}

# Every attribute of an object, read from the domain controller of the directory (one base
# search): its values by attribute, the bytes as text; the members of a large group read range by
# range (member;range=0-1499, Active Directory), and the constructed attributes the pages show.
function Read-OADUCObjectAttribute {
    [CmdletBinding()]
    [OutputType([System.Collections.Generic.Dictionary[string, object[]]])]
    param(
        [Parameter(Mandatory)] [OADUCLdapDirectory]$Directory,
        [Parameter(Mandatory)] [string]$DistinguishedName
    )

    $values = [System.Collections.Generic.Dictionary[string, object[]]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $connection = New-OADUCDirectoryConnection -Directory $Directory
    try {
        $entry = @(Invoke-OADUCLdapSearch -Connection $connection -SearchBase $DistinguishedName -Scope Base `
                -Attribute '*', 'canonicalName', 'msDS-User-Account-Control-Computed', 'allowedAttributesEffective' `
                -BinaryAttribute ($script:OADUCBinaryAttribute + $script:OADUCLapsSecretAttribute) -AllowMissing)[0]
        if (-not $entry) { throw "$DistinguishedName is not in the directory." }
        $ranges = [System.Collections.Generic.List[object]]::new()
        foreach ($name in @($entry.Attributes.Keys)) {
            # A LAPS password is read apart, its read in the audit log (the LAPS page of the
            # properties); read as bytes here, an encrypted one is not a text.
            if ($script:OADUCLapsSecretAttribute -contains $name) { continue }
            $read = @($entry.Attributes[$name])
            if ($name -match '^member;range=\d+-(\*|\d+)$') {
                foreach ($value in $read) { $ranges.Add($value) }
                $last = $Matches[1]
                # The next ranges, until the last one (its end is *).
                while ($last -ne '*') {
                    $next = @(Invoke-OADUCLdapSearch -Connection $connection -SearchBase $DistinguishedName -Scope Base -Attribute "member;range=$([int]$last + 1)-*")[0]
                    $key = @($next.Attributes.Keys | Where-Object { $_ -match '^member;range=\d+-(\*|\d+)$' })[0]
                    if (-not $key) { break }
                    $null = $key -match '^member;range=\d+-(\*|\d+)$'
                    $last = $Matches[1]
                    foreach ($value in @($next.Attributes[$key])) { $ranges.Add($value) }
                }
                continue
            }
            if ($script:OADUCBinaryAttribute -contains $name) {
                $values[$name] = [object[]]@(foreach ($bytes in $read) { ConvertFrom-OADUCBinaryAttribute -Name $name -Bytes ([byte[]]$bytes) })
            } else {
                $values[$name] = [object[]]$read
            }
        }
        if ($ranges.Count) { $values['member'] = $ranges.ToArray() }
        # The DN of the entry, when the domain controller does not give it as an attribute.
        if (-not $values.ContainsKey('distinguishedName')) { $values['distinguishedName'] = [object[]]@($entry.DistinguishedName) }
    } catch {
        Write-OADUCLogEntry -Level Error -Source 'LDAP' -Message "The attributes of $DistinguishedName cannot be read from $($Directory.Server)." -ErrorRecord $_
        throw
    } finally {
        $connection.Dispose()
    }
    $values
}

# The DN of the object of a SID in the domain, read from the domain controller; $null when no
# object has it.
function Find-OADUCLdapSid {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)] [OADUCLdapDirectory]$Directory,
        [Parameter(Mandatory)] [string]$Sid
    )

    $connection = New-OADUCDirectoryConnection -Directory $Directory
    try {
        $filter = '(objectSid={0})' -f (ConvertTo-OADUCLdapBinaryFilter -Bytes ([OADUCSecurityDescriptor]::ConvertSidToBytes($Sid)))
        $found = @(Invoke-OADUCLdapSearch -Connection $connection -SearchBase $Directory.Domain.DistinguishedName -Scope Subtree -Filter $filter -Attribute 'distinguishedName' -First 1)
        if ($found.Count) { return $found[0].DistinguishedName }
        $null
    } finally {
        $connection.Dispose()
    }
}

# A time of an attribute as the pages show it, in local time: a generalized time (whenCreated) or
# a FILETIME (pwdLastSet); '' when there is none.
function Format-OADUCAttributeTime {
    [CmdletBinding()]
    [OutputType([string])]
    param([AllowNull()] [AllowEmptyString()] [string]$Value)

    if (-not $Value) { return '' }
    # A generalized time ends with Z; a FILETIME is a number, of 18 digits too.
    $time = if ($Value -match 'Z$') { ConvertFrom-OADUCGeneralizedTime $Value } else { ConvertFrom-OADUCFileTime $Value }
    if (-not $time) { return '' }
    $time.ToLocalTime().ToString('yyyy-MM-dd HH:mm:ss', [cultureinfo]::InvariantCulture)
}

# The pages of the properties of an object, from its attributes, as dsa.msc shows them for its
# kind. $PrimaryGroup: the DN of the primary group of an account (Member Of); $Protected: whether it
# is protected from accidental deletion (its DACL, read apart), the option of the page Object when
# it is known; -Advanced adds the page of every attribute.
function New-OADUCPropertyPage {
    [CmdletBinding()]
    [OutputType([OADUCPropertyPage])]
    param(
        [Parameter(Mandatory)] [System.Collections.Generic.Dictionary[string, object[]]]$Attributes,
        [Parameter(Mandatory)] [string]$DomainName,
        [string]$NetBiosName,
        [string]$PrimaryGroup,
        [Nullable[bool]]$Protected,
        [switch]$Advanced
    )

    $text = { param([string]$Name) if ($Attributes.ContainsKey($Name) -and $Attributes[$Name].Count) { "$($Attributes[$Name][0])" } else { '' } }
    # Every value, as one array: a comma, as an array of one value would be unrolled.
    $all = { param([string]$Name) if ($Attributes.ContainsKey($Name)) { , [string[]]@($Attributes[$Name] | ForEach-Object { "$_" }) } else { , [string[]]@() } }
    $number = { param([string]$Name) $parsed = [long]0; if ([long]::TryParse((& $text $Name), [ref]$parsed)) { $parsed } else { [long]0 } }
    $classes = & $all 'objectClass'
    $kind = if ($classes -contains 'computer') { 'Computer' } elseif ($classes -contains 'group') { 'Group' } elseif ($classes -contains 'user') { 'User' }
    elseif ($classes -contains 'contact') { 'Contact' } elseif ($classes -contains 'organizationalUnit') { 'OrganizationalUnit' } else { 'Other' }
    $page = { param([string]$Name) [OADUCPropertyPage]::new($Name) }
    $field = {
        param([OADUCPropertyPage]$Page, [string]$Label, [string]$Value)
        $Page.Fields.Add([OADUCPropertyField]@{ Label = $Label; Value = $Value })
    }
    $flag = {
        param([OADUCPropertyPage]$Page, [string]$Label, [bool]$Checked)
        $Page.Fields.Add([OADUCPropertyField]@{ Label = $Label; IsFlag = $true; Checked = $Checked })
    }
    $list = {
        param([string]$Name, [string[]]$DistinguishedName, [string]$Primary)
        $result = & $page $Name
        $result.IsList = $true
        $items = foreach ($dn in @($DistinguishedName | Where-Object { $_ }) + @($Primary | Where-Object { $_ })) {
            [OADUCPropertyItem]@{ Name = [OADUCDirectory]::GetRdnValue($dn); Folder = Get-OADUCObjectFolder -DistinguishedName $dn -DomainName $DomainName; DistinguishedName = $dn; IsPrimary = $dn -eq $Primary }
        }
        foreach ($item in @($items | Sort-Object -Property Name, Folder)) { $result.Items.Add($item) }
        $result
    }
    $managedBy = {
        $result = & $page 'Managed By'
        $manager = & $text 'managedBy'
        & $field $result 'Name' $(if ($manager) { [OADUCDirectory]::GetRdnValue($manager) } else { '' })
        & $field $result 'Folder' $(if ($manager) { Get-OADUCObjectFolder -DistinguishedName $manager -DomainName $DomainName } else { '' })
        $result
    }
    $address = {
        $result = & $page 'Address'
        foreach ($pair in @(@('Street', 'streetAddress'), @('P.O. Box', 'postOfficeBox'), @('City', 'l'), @('State/province', 'st'), @('Zip/Postal Code', 'postalCode'), @('Country/region', 'co'))) {
            & $field $result $pair[0] (& $text $pair[1])
        }
        $result
    }
    $telephones = {
        $result = & $page 'Telephones'
        foreach ($pair in @(@('Home', 'homePhone'), @('Pager', 'pager'), @('Mobile', 'mobile'), @('Fax', 'facsimileTelephoneNumber'), @('IP phone', 'ipPhone'), @('Notes', 'info'))) {
            & $field $result $pair[0] (& $text $pair[1])
        }
        $result
    }
    $organization = {
        $result = & $page 'Organization'
        foreach ($pair in @(@('Job Title', 'title'), @('Department', 'department'), @('Company', 'company'))) { & $field $result $pair[0] (& $text $pair[1]) }
        $manager = & $text 'manager'
        & $field $result 'Manager' $(if ($manager) { [OADUCDirectory]::GetRdnValue($manager) } else { '' })
        $reports = & $list 'Direct reports' (& $all 'directReports') ''
        foreach ($item in $reports.Items) { $result.Items.Add($item) }
        $result
    }
    $person = {
        $result = & $page 'General'
        foreach ($pair in @(@('First name', 'givenName'), @('Initials', 'initials'), @('Last name', 'sn'), @('Display name', 'displayName'), @('Description', 'description'),
                @('Office', 'physicalDeliveryOfficeName'), @('Telephone number', 'telephoneNumber'), @('E-mail', 'mail'), @('Web page', 'wWWHomePage'))) {
            & $field $result $pair[0] (& $text $pair[1])
        }
        $result
    }
    $object = {
        $result = & $page 'Object'
        $canonical = & $text 'canonicalName'
        $dn = & $text 'distinguishedName'
        if (-not $canonical -and $dn) { $canonical = (Get-OADUCObjectFolder -DistinguishedName $dn -DomainName $DomainName) + '/' + (& $text 'name') }
        & $field $result 'Canonical name of object' $canonical
        & $field $result 'Distinguished name' $dn
        & $field $result 'Object class' $(if ($classes.Count) { $classes[-1] } else { '' })
        & $field $result 'Created' (Format-OADUCAttributeTime (& $text 'whenCreated'))
        & $field $result 'Modified' (Format-OADUCAttributeTime (& $text 'whenChanged'))
        & $field $result 'Update Sequence Numbers (USNs): Original' (& $text 'uSNCreated')
        & $field $result 'Update Sequence Numbers (USNs): Current' (& $text 'uSNChanged')
        & $field $result 'GUID' (& $text 'objectGUID')
        & $field $result 'SID' (& $text 'objectSid')
        if ($null -ne $Protected) { & $flag $result 'Protect object from accidental deletion' ([bool]$Protected) }
        $result
    }

    $control = & $number 'userAccountControl'
    switch ($kind) {
        'User' {
            & $person
            & $address
            $account = & $page 'Account'
            & $field $account 'User logon name' (& $text 'userPrincipalName')
            & $field $account 'User logon name (pre-Windows 2000)' $(if ($NetBiosName) { "$NetBiosName\$(& $text 'sAMAccountName')" } else { & $text 'sAMAccountName' })
            $computed = & $number 'msDS-User-Account-Control-Computed'
            $locked = if ($Attributes.ContainsKey('msDS-User-Account-Control-Computed')) { ($computed -band 0x10) -ne 0 } else { (& $number 'lockoutTime') -gt 0 }
            & $flag $account 'Unlock account. This account is currently locked out' $locked
            & $flag $account 'User must change password at next logon' ($Attributes.ContainsKey('pwdLastSet') -and (& $number 'pwdLastSet') -eq 0)
            & $flag $account 'Password never expires' (($control -band 0x10000) -ne 0)
            & $flag $account 'Store password using reversible encryption' (($control -band 0x80) -ne 0)
            & $flag $account 'Account is disabled' (($control -band 0x2) -ne 0)
            & $flag $account 'Smart card is required for interactive logon' (($control -band 0x40000) -ne 0)
            & $flag $account 'Account is sensitive and cannot be delegated' (($control -band 0x100000) -ne 0)
            & $flag $account 'Do not require Kerberos preauthentication' (($control -band 0x400000) -ne 0)
            $expires = Format-OADUCAttributeTime (& $text 'accountExpires')
            & $field $account 'Account expires' $(if ($expires) { $expires } else { Get-OADUCText 'Never' })
            & $field $account 'Password last set' (Format-OADUCAttributeTime (& $text 'pwdLastSet'))
            & $field $account 'Last logon' (Format-OADUCAttributeTime (& $text 'lastLogonTimestamp'))
            $account
            $profilePage = & $page 'Profile'
            foreach ($pair in @(@('Profile path', 'profilePath'), @('Logon script', 'scriptPath'), @('Home folder', 'homeDirectory'), @('Home drive', 'homeDrive'))) { & $field $profilePage $pair[0] (& $text $pair[1]) }
            $profilePage
            & $telephones
            & $organization
            & $list 'Member Of' (& $all 'memberOf') $PrimaryGroup
        }
        'Contact' {
            & $person
            & $address
            & $telephones
            & $organization
            & $list 'Member Of' (& $all 'memberOf') ''
        }
        'Group' {
            $general = & $page 'General'
            & $field $general 'Group name (pre-Windows 2000)' (& $text 'sAMAccountName')
            & $field $general 'Description' (& $text 'description')
            & $field $general 'E-mail' (& $text 'mail')
            $type = [int](& $number 'groupType')
            $scope = if ($type -band 0x8) { 'Universal' } elseif ($type -band 0x2) { 'Global' } else { 'Domain Local' }
            & $field $general 'Group scope' (Get-OADUCText $scope)
            & $field $general 'Group type' (Get-OADUCText $(if ($type -band 0x80000000) { 'Security' } else { 'Distribution' }))
            & $field $general 'Notes' (& $text 'info')
            $general
            & $list 'Members' (& $all 'member') ''
            & $list 'Member Of' (& $all 'memberOf') ''
            & $managedBy
        }
        'Computer' {
            $general = & $page 'General'
            $account = (& $text 'sAMAccountName') -replace '\$$', ''
            & $field $general 'Computer name (pre-Windows 2000)' $account
            & $field $general 'DNS name' (& $text 'dNSHostName')
            $role = if ($control -band 0x4000000) { 'Read-only domain controller' } elseif ($control -band 0x2000) { 'Domain controller' } else { 'Workstation or server' }
            & $field $general 'Role' (Get-OADUCText $role)
            & $field $general 'Description' (& $text 'description')
            & $flag $general 'Account is disabled' (($control -band 0x2) -ne 0)
            $general
            $system = & $page 'Operating System'
            foreach ($pair in @(@('Name', 'operatingSystem'), @('Version', 'operatingSystemVersion'), @('Service pack', 'operatingSystemServicePack'))) { & $field $system $pair[0] (& $text $pair[1]) }
            $system
            & $list 'Member Of' (& $all 'memberOf') $PrimaryGroup
            $location = & $page 'Location'
            & $field $location 'Location' (& $text 'location')
            $location
            & $managedBy
            # LAPS, when the computer has a password of Windows LAPS (first) or of legacy LAPS: its
            # expiration; the password is read by the window when it is asked for.
            $windowsLaps = $Attributes.ContainsKey('msLAPS-PasswordExpirationTime')
            if ($windowsLaps -or $Attributes.ContainsKey('ms-Mcs-AdmPwdExpirationTime')) {
                $laps = & $page 'LAPS'
                & $field $laps 'Type' (Get-OADUCText $(if ($windowsLaps) { 'Windows LAPS' } else { 'Legacy Microsoft LAPS' }))
                $expires = Format-OADUCAttributeTime (& $text $(if ($windowsLaps) { 'msLAPS-PasswordExpirationTime' } else { 'ms-Mcs-AdmPwdExpirationTime' }))
                & $field $laps 'Current LAPS password expiration' $(if ($expires) { $expires } else { Get-OADUCText 'None' })
                $laps
            }
        }
        'OrganizationalUnit' {
            $general = & $page 'General'
            & $field $general 'Description' (& $text 'description')
            foreach ($pair in @(@('Street', 'street'), @('City', 'l'), @('State/province', 'st'), @('Zip/Postal Code', 'postalCode'), @('Country/region', 'co'))) { & $field $general $pair[0] (& $text $pair[1]) }
            $general
            & $managedBy
        }
        default {
            $general = & $page 'General'
            & $field $general 'Description' (& $text 'description')
            $general
        }
    }
    & $object
    if ($Advanced) {
        # Who may do what on it: read by the window when the page is shown (OADUCPropertiesSecurity.ps1).
        & $page 'Security'
        $editor = & $page 'Attributes'
        foreach ($name in @($Attributes.Keys | Sort-Object)) {
            & $field $editor $name ((& $all $name) -join '; ')
        }
        $editor
    }
}

# The properties of an object of a directory: its attributes read, its primary group found by its
# SID (an account), and its pages.
function New-OADUCPropertySheet {
    [CmdletBinding()]
    [OutputType([OADUCPropertySheet])]
    param(
        [Parameter(Mandatory)] [OADUCDirectory]$Directory,
        [Parameter(Mandatory)] [string]$DistinguishedName,
        [switch]$Advanced
    )

    $attributes = $Directory.ReadAttributes($DistinguishedName)
    $primary = $null
    $sid = if ($attributes.ContainsKey('objectSid')) { "$($attributes['objectSid'][0])" }
    $rid = if ($attributes.ContainsKey('primaryGroupID')) { "$($attributes['primaryGroupID'][0])" }
    if ($sid -and $rid -and $sid -match '^(S-1-5-21-\d+-\d+-\d+)-\d+$') {
        try { $primary = $Directory.FindDistinguishedNameBySid("$($Matches[1])-$rid") } catch { Write-Verbose "The primary group $rid of $DistinguishedName is not found: $($_.Exception.GetBaseException().Message)" }
    }
    # Its protection from accidental deletion (its DACL), as the page Object of dsa.msc shows it; not
    # for the domain nor the builtin domain, which are never deleted.
    $protected = $null
    $classes = if ($attributes.ContainsKey('objectClass')) { @($attributes['objectClass']) } else { @() }
    if (-not ($classes -contains 'domainDNS' -or $classes -contains 'builtinDomain')) {
        try { $protected = $Directory.TestDeletionProtection($Directory.FindObject($DistinguishedName)) }
        catch { Write-Verbose "The protection of $DistinguishedName from accidental deletion is not read: $($_.Exception.GetBaseException().Message)" }
    }
    $sheet = [OADUCPropertySheet]::new()
    $sheet.DistinguishedName = $DistinguishedName
    $sheet.Name = if ($attributes.ContainsKey('name')) { "$($attributes['name'][0])" } else { [OADUCDirectory]::GetRdnValue($DistinguishedName) }
    $sheet.ObjectClass = if ($attributes.ContainsKey('objectClass')) { "$(@($attributes['objectClass'])[-1])" } else { '' }
    $sheet.Attributes = $attributes
    $sheet.Pages = [OADUCPropertyPage[]]@(New-OADUCPropertyPage -Attributes $attributes -DomainName $Directory.DomainName -NetBiosName $Directory.NetBiosName -PrimaryGroup $primary -Protected $protected -Advanced:$Advanced)
    $sheet
}
