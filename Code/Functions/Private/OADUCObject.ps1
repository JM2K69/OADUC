<#
    The objects of a container, as the list of Active Directory Users and Computers shows them:
    read when the container is opened (one level, paged), never the whole domain at once, so that
    a domain of many objects opens as fast as a small one. The containers the tree shows
    (organizational units, containers, the builtin domain) are not objects of the list: the tree
    has them (Get-OADUCDirectory).
#>

# What is read of each object: enough for the list and its icons; the properties of an object are
# read when they are shown.
$script:OADUCObjectAttribute = @(
    'name', 'objectClass', 'description', 'objectGUID', 'objectSid', 'whenCreated', 'whenChanged', 'showInAdvancedViewOnly',
    'sAMAccountName', 'userPrincipalName', 'displayName', 'givenName', 'sn', 'mail', 'userAccountControl', 'lockoutTime',
    'lastLogonTimestamp', 'pwdLastSet', 'accountExpires', 'primaryGroupID', 'memberOf', 'groupType', 'managedBy',
    'dNSHostName', 'operatingSystem', 'operatingSystemVersion',
    # The expiration of the LAPS password of a computer (not confidential; none without LAPS)
    'msLAPS-PasswordExpirationTime', 'ms-Mcs-AdmPwdExpirationTime'
)

# The filter of the objects of a container: not the classes the tree shows, not those of the
# advanced view unless -Advanced.
function Get-OADUCObjectFilter {
    [CmdletBinding()]
    [OutputType([string])]
    param([switch]$Advanced)

    $notTree = '(!(objectClass=organizationalUnit))(!(objectClass=container))(!(objectClass=builtinDomain))(!(objectClass=lostAndFound))'
    if ($Advanced) { return "(&$notTree)" }
    "(&$notTree(!(showInAdvancedViewOnly=TRUE)))"
}

# A time of the directory as a FILETIME (lastLogonTimestamp, pwdLastSet, accountExpires,
# lockoutTime), in UTC; $null for 0 and for never (0x7FFFFFFFFFFFFFFF).
function ConvertFrom-OADUCFileTime {
    [CmdletBinding()]
    [OutputType([Nullable[datetime]])]
    param([AllowNull()] [AllowEmptyString()] [string]$Value)

    $ticks = [long]0
    if (-not [long]::TryParse($Value, [ref]$ticks) -or $ticks -le 0 -or $ticks -eq [long]::MaxValue) { return $null }
    try { [datetime]::FromFileTimeUtc($ticks) } catch { $null }
}

# An object from a search entry (Invoke-OADUCLdapSearch, objectGUID and objectSid read as bytes):
# a user, a group, a computer, a contact by its classes, else an object. No network, so that it
# can be tested.
function ConvertTo-OADUCDirectoryObject {
    [CmdletBinding()]
    [OutputType([OADUCObject])]
    param([Parameter(Mandatory)] $Entry)

    $classes = @($Entry.Attributes['objectClass'] | Where-Object { $_ })
    $text = { param([string]$Name) "$(Get-OADUCLdapValue $Entry $Name)" }
    $number = {
        param([string]$Name)
        $parsed = [long]0
        if (-not [long]::TryParse((& $text $Name), [ref]$parsed)) { return 0 }
        # A signed 32-bit value (groupType: -2147483646 for a global security group), written
        # unsigned by some servers.
        if ($parsed -gt [int]::MaxValue) { $parsed -= 4294967296 }
        [int]$parsed
    }
    # The managed service accounts are computers too: their class says which they are.
    $object = if ($classes -contains 'computer') { [OADUCComputer]::new() }
    elseif ($classes -contains 'group') { [OADUCGroup]::new() }
    elseif ($classes -contains 'user') { [OADUCUser]::new() }
    elseif ($classes -contains 'contact') { [OADUCContact]::new() }
    else { [OADUCObject]::new() }

    $object.DistinguishedName = $Entry.DistinguishedName
    $object.Name = & $text 'name'
    if (-not $object.Name) { $object.Name = [OADUCDirectory]::GetRdnValue($Entry.DistinguishedName) }
    # The most specific class is the last one (top, person, organizationalPerson, user).
    $object.ObjectClass = if ($classes.Count) { $classes[-1] } else { '' }
    $object.Description = & $text 'description'
    $object.IsAdvanced = (& $text 'showInAdvancedViewOnly') -eq 'TRUE'
    $object.WhenCreated = ConvertFrom-OADUCGeneralizedTime (& $text 'whenCreated')
    $object.WhenChanged = ConvertFrom-OADUCGeneralizedTime (& $text 'whenChanged')
    # The bytes taken from the entry itself: a function that returns a byte[] unrolls it.
    $guid = $Entry.Attributes['objectGUID']
    if ($guid) { $guid = $guid[0] }
    if ($guid -is [byte[]] -and $guid.Length -eq 16) { $object.ObjectGuid = [guid]::new($guid).ToString() }
    $sid = $Entry.Attributes['objectSid']
    if ($sid) { $sid = $sid[0] }
    if ($sid -is [byte[]] -and $sid.Length -ge 8) { $object.ObjectSid = ConvertFrom-OADUCBinarySid -Bytes $sid }

    $memberOf = [string[]]@($Entry.Attributes['memberOf'] | Where-Object { $_ })
    $control = & $number 'userAccountControl'
    if ($object -is [OADUCUser]) {
        $object.SamAccountName = & $text 'sAMAccountName'
        $object.UserPrincipalName = & $text 'userPrincipalName'
        $object.DisplayName = & $text 'displayName'
        $object.GivenName = & $text 'givenName'
        $object.Surname = & $text 'sn'
        $object.Mail = & $text 'mail'
        $object.UserAccountControl = $control
        $object.IsDisabled = ($control -band 0x2) -ne 0
        $object.PasswordNeverExpires = ($control -band 0x10000) -ne 0
        $object.LockoutTime = ConvertFrom-OADUCFileTime (& $text 'lockoutTime')
        $object.LastLogon = ConvertFrom-OADUCFileTime (& $text 'lastLogonTimestamp')
        $object.PasswordLastSet = ConvertFrom-OADUCFileTime (& $text 'pwdLastSet')
        $object.AccountExpires = ConvertFrom-OADUCFileTime (& $text 'accountExpires')
        $object.PrimaryGroupId = & $number 'primaryGroupID'
        $object.MemberOf = $memberOf
    } elseif ($object -is [OADUCComputer]) {
        $object.SamAccountName = & $text 'sAMAccountName'
        $object.DnsHostName = & $text 'dNSHostName'
        $object.OperatingSystem = & $text 'operatingSystem'
        $object.OperatingSystemVersion = & $text 'operatingSystemVersion'
        $object.UserAccountControl = $control
        $object.IsDisabled = ($control -band 0x2) -ne 0
        $object.IsDomainController = ($control -band 0x2000) -ne 0
        $object.IsReadOnlyDomainController = ($control -band 0x4000000) -ne 0
        $object.LastLogon = ConvertFrom-OADUCFileTime (& $text 'lastLogonTimestamp')
        $object.PrimaryGroupId = & $number 'primaryGroupID'
        $object.MemberOf = $memberOf
        Set-OADUCComputerLapsExpiration -Computer $object -Windows (& $text 'msLAPS-PasswordExpirationTime') -Legacy (& $text 'ms-Mcs-AdmPwdExpirationTime')
    } elseif ($object -is [OADUCGroup]) {
        $object.SamAccountName = & $text 'sAMAccountName'
        $object.SetGroupType((& $number 'groupType'))
        $object.Mail = & $text 'mail'
        $object.ManagedBy = & $text 'managedBy'
        $object.MemberOf = $memberOf
    } elseif ($object -is [OADUCContact]) {
        $object.DisplayName = & $text 'displayName'
        $object.GivenName = & $text 'givenName'
        $object.Surname = & $text 'sn'
        $object.Mail = & $text 'mail'
        $object.MemberOf = $memberOf
    }
    $object
}

# The objects of a container, read from the domain controller of the directory: one level, paged.
function Read-OADUCContainerObject {
    [CmdletBinding()]
    [OutputType([OADUCObject])]
    param(
        [Parameter(Mandatory)] [OADUCLdapDirectory]$Directory,
        [Parameter(Mandatory)] [string]$Container,
        [switch]$Advanced
    )

    $connection = New-OADUCDirectoryConnection -Directory $Directory
    try {
        $entries = @(Invoke-OADUCLdapSearch -Connection $connection -SearchBase $Container -Scope OneLevel -Filter (Get-OADUCObjectFilter -Advanced:$Advanced) `
                -Attribute $script:OADUCObjectAttribute -BinaryAttribute 'objectGUID', 'objectSid')
    } catch {
        Write-OADUCLogEntry -Level Error -Source 'LDAP' -Message "The objects of $Container cannot be read from $($Directory.Server)." -ErrorRecord $_
        throw
    } finally {
        $connection.Dispose()
    }
    foreach ($entry in $entries) { ConvertTo-OADUCDirectoryObject -Entry $entry }
}

# The kind of an object, as the commands filter them: User, Group, Computer, Contact, Other.
function Get-OADUCObjectKind {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [OADUCObject]$Object)

    if ($Object -is [OADUCUser]) { return 'User' }
    if ($Object -is [OADUCGroup]) { return 'Group' }
    if ($Object -is [OADUCComputer]) { return 'Computer' }
    if ($Object -is [OADUCContact]) { return 'Contact' }
    'Other'
}

# The filter of a search, as Find of Active Directory Users and Computers: the objects of the
# types asked (all: users, groups, computers, contacts), their name like the text by ambiguous
# name resolution (anr: the name, the display name, the given name and the surname, the account),
# not those of the advanced view unless -Advanced. No text: every object of the types.
function Get-OADUCSearchFilter {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [AllowEmptyString()] [string]$Text,
        [ValidateSet('User', 'Group', 'Computer', 'Contact')] [string[]]$Type = @(),
        [switch]$Advanced
    )

    $classes = [ordered]@{ User = '(&(objectClass=user)(!(objectClass=computer)))'; Group = '(objectClass=group)'; Computer = '(objectClass=computer)'; Contact = '(objectClass=contact)' }
    # Assigned in each branch: an if that returns an array of one value unrolls it.
    if ($Type.Count) { $types = [string[]]@($Type | Select-Object -Unique) } else { $types = [string[]]@($classes.Keys) }
    $kind = if ($types.Count -eq 1) { $classes[$types[0]] } else { '(|' + (($types | ForEach-Object { $classes[$_] }) -join '') + ')' }
    $parts = @($kind)
    if ("$Text".Trim()) { $parts += "(anr=$(ConvertTo-OADUCLdapFilterValue "$Text".Trim()))" }
    if (-not $Advanced) { $parts += '(!(showInAdvancedViewOnly=TRUE))' }
    "(&$($parts -join ''))"
}

# Whether an object of a directory in memory matches the text of a search, as the ambiguous name
# resolution of a domain controller does: its name, display name, given name, surname or account
# begins with the text; "given surname" (or "surname given") matches both at once.
function Test-OADUCObjectMatch {
    [CmdletBinding()]
    [OutputType([bool])]
    param(
        [Parameter(Mandatory)] [OADUCObject]$Object,
        [AllowEmptyString()] [string]$Text
    )

    $text = "$Text".Trim()
    if (-not $text) { return $true }
    $starts = { param([string]$Value, [string]$Prefix) $Value -and $Value.StartsWith($Prefix, [System.StringComparison]::CurrentCultureIgnoreCase) }
    $values = @($Object.Name)
    foreach ($name in 'DisplayName', 'GivenName', 'Surname', 'SamAccountName') { if ($Object.PSObject.Properties[$name]) { $values += $Object.$name } }
    foreach ($value in $values) { if (& $starts $value $text) { return $true } }
    $words = @($text -split '\s+', 2)
    if ($words.Count -eq 2 -and $Object.PSObject.Properties['GivenName']) {
        if ((& $starts $Object.GivenName $words[0]) -and (& $starts $Object.Surname $words[1])) { return $true }
        if ((& $starts $Object.Surname $words[0]) -and (& $starts $Object.GivenName $words[1])) { return $true }
    }
    $false
}

# The objects found in a container and below, read from the domain controller of the directory:
# one search of the subtree, paged, the first ones only.
function Find-OADUCLdapObject {
    [CmdletBinding()]
    [OutputType([OADUCObject])]
    param(
        [Parameter(Mandatory)] [OADUCLdapDirectory]$Directory,
        [Parameter(Mandatory)] [string]$SearchBase,
        [AllowEmptyString()] [string]$Text,
        [string[]]$Type = @(),
        [switch]$Advanced,
        [int]$First = 0
    )

    $connection = New-OADUCDirectoryConnection -Directory $Directory
    try {
        $entries = @(Invoke-OADUCLdapSearch -Connection $connection -SearchBase $SearchBase -Scope Subtree -Filter (Get-OADUCSearchFilter -Text $Text -Type $Type -Advanced:$Advanced) `
                -Attribute $script:OADUCObjectAttribute -BinaryAttribute 'objectGUID', 'objectSid' -First $First)
    } catch {
        Write-OADUCLogEntry -Level Error -Source 'LDAP' -Message "The objects like '$Text' cannot be searched in $SearchBase on $($Directory.Server)." -ErrorRecord $_
        throw
    } finally {
        $connection.Dispose()
    }
    foreach ($entry in $entries) { ConvertTo-OADUCDirectoryObject -Entry $entry }
}

# The folder of an object as the list of the search shows it: its domain, then its containers from
# the top (corp.contoso.com/Sites/Paris/Users).
function Get-OADUCObjectFolder {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)] [string]$DistinguishedName,
        [Parameter(Mandatory)] [string]$DomainName
    )

    $parent = [OADUCDirectory]::GetParentDistinguishedName($DistinguishedName)
    $names = [System.Collections.Generic.List[string]]::new()
    while ($parent -and $parent -notmatch '^DC=') {
        $names.Insert(0, [OADUCDirectory]::GetRdnValue($parent))
        $parent = [OADUCDirectory]::GetParentDistinguishedName($parent)
    }
    (@($DomainName) + $names) -join '/'
}

# The objects shown as a table by default: their name, class and description (Format-List *
# gives everything).
foreach ($typeName in 'OADUCObject', 'OADUCUser', 'OADUCGroup', 'OADUCComputer', 'OADUCContact') {
    Update-TypeData -TypeName $typeName -DefaultDisplayPropertySet 'Name', 'ObjectClass', 'Description' -Force
}
