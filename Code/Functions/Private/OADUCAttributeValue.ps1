<#
    The attributes of an object as the Attribute Editor of Active Directory Users and Computers shows
    them: their names as the schema writes them (a domain controller may give them in lower case),
    their values in words (a time, (never), the flags of userAccountControl and groupType), and what
    the schema says of each one to edit it (one value or several, its syntax), read once by
    directory.
#>

# The attributes whose value is a time: FILETIME numbers (0 or the largest one: never), and
# generalized times.
$script:OADUCFileTimeAttribute = @(
    'accountExpires', 'badPasswordTime', 'lastLogon', 'lastLogoff', 'lastLogonTimestamp', 'pwdLastSet', 'lockoutTime', 'msLAPS-PasswordExpirationTime',
    'ms-Mcs-AdmPwdExpirationTime', 'msDS-LastSuccessfulInteractiveLogonTime', 'msDS-LastFailedInteractiveLogonTime', 'msDS-UserPasswordExpiryTimeComputed'
)
# The flags of userAccountControl and of groupType, by their names in the Attribute Editor.
$script:OADUCAccountControlFlag = [ordered]@{
    0x1 = 'SCRIPT'; 0x2 = 'ACCOUNTDISABLE'; 0x8 = 'HOMEDIR_REQUIRED'; 0x10 = 'LOCKOUT'; 0x20 = 'PASSWD_NOTREQD'; 0x40 = 'PASSWD_CANT_CHANGE'
    0x80 = 'ENCRYPTED_TEXT_PWD_ALLOWED'; 0x100 = 'TEMP_DUPLICATE_ACCOUNT'; 0x200 = 'NORMAL_ACCOUNT'; 0x800 = 'INTERDOMAIN_TRUST_ACCOUNT'
    0x1000 = 'WORKSTATION_TRUST_ACCOUNT'; 0x2000 = 'SERVER_TRUST_ACCOUNT'; 0x10000 = 'DONT_EXPIRE_PASSWORD'; 0x20000 = 'MNS_LOGON_ACCOUNT'
    0x40000 = 'SMARTCARD_REQUIRED'; 0x80000 = 'TRUSTED_FOR_DELEGATION'; 0x100000 = 'NOT_DELEGATED'; 0x200000 = 'USE_DES_KEY_ONLY'
    0x400000 = 'DONT_REQ_PREAUTH'; 0x800000 = 'PASSWORD_EXPIRED'; 0x1000000 = 'TRUSTED_TO_AUTH_FOR_DELEGATION'; 0x4000000 = 'PARTIAL_SECRETS_ACCOUNT'
}
$script:OADUCGroupTypeFlag = [ordered]@{ 0x1 = 'BUILTIN_LOCAL_GROUP'; 0x2 = 'ACCOUNT_GROUP'; 0x4 = 'RESOURCE_GROUP'; 0x8 = 'UNIVERSAL_GROUP'; 0x80000000 = 'SECURITY_ENABLED' }

# The attributes of several values, and the syntaxes, of a directory in memory: those of the
# schema of Windows for the attributes the pages and the sample have.
$script:OADUCMemoryMultiValued = @(
    'otherTelephone', 'otherMobile', 'otherHomePhone', 'otherPager', 'otherFacsimileTelephoneNumber', 'otherIpPhone', 'url', 'servicePrincipalName', 'proxyAddresses',
    'member', 'memberOf', 'objectClass', 'postOfficeBox', 'description', 'seeAlso', 'businessCategory', 'departmentNumber', 'carLicense', 'directReports', 'dSCorePropagationData'
)
$script:OADUCMemorySyntax = @{
    userAccountControl = '2.5.5.9'; groupType = '2.5.5.9'; primaryGroupID = '2.5.5.9'; badPwdCount = '2.5.5.9'; logonCount = '2.5.5.9'; sAMAccountType = '2.5.5.9'
    manager = '2.5.5.1'; managedBy = '2.5.5.1'; member = '2.5.5.1'; memberOf = '2.5.5.1'; secretary = '2.5.5.1'; seeAlso = '2.5.5.1'; directReports = '2.5.5.1'
    whenCreated = '2.5.5.11'; whenChanged = '2.5.5.11'
}

# A value of an attribute in words, as the Attribute Editor shows it: a time in local time, (never),
# the flags of userAccountControl and groupType; else as it is.
function Format-OADUCAttributeValue {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [string]$Name, [AllowNull()] [AllowEmptyString()] [string]$Value)

    if ($null -eq $Value -or $Value -eq '') { return '' }
    if ($Name -in $script:OADUCFileTimeAttribute -and $Value -match '^-?\d+$') {
        $number = [long]$Value
        if ($number -le 0 -or $number -ge 0x7FFFFFFFFFFFFFFF) { return $(if ($number -eq 0 -and $Name -in 'lockoutTime', 'pwdLastSet') { '0' } else { Get-OADUCText '(never)' }) }
        try { return [datetime]::FromFileTimeUtc($number).ToLocalTime().ToString('yyyy-MM-dd HH:mm:ss', [cultureinfo]::InvariantCulture) } catch { return $Value }
    }
    if ($Value -match '^\d{14}(\.\d+)?Z$') { $shown = Format-OADUCAttributeTime $Value; if ($shown) { return $shown } }
    $flags = switch ($Name) { 'userAccountControl' { $script:OADUCAccountControlFlag } 'groupType' { $script:OADUCGroupTypeFlag } }
    if ($flags -and $Value -match '^-?\d+$') {
        $number = [long]$Value
        if ($number -lt 0) { $number += 0x100000000 }
        # By the pairs: an ordered table indexed by a number gives its n-th entry, not its key.
        $names = @(foreach ($pair in $flags.GetEnumerator()) { if ($number -band [long]$pair.Key) { $pair.Value } })
        return '0x{0:X} = ( {1} )' -f $number, ($names -join ' | ')
    }
    $Value
}

# The names of the attributes of an object as the schema writes them, by their name in lower case:
# from the attributes the object may have (allowedAttributes), the names a domain controller gives in
# lower case written again.
function Get-OADUCAttributeNameMap {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([Parameter(Mandatory)] [System.Collections.Generic.Dictionary[string, object[]]]$Attributes)

    $map = [hashtable]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($name in @('allowedAttributes', 'allowedAttributesEffective') + @($script:OADUCFileTimeAttribute) + @($script:OADUCBinaryAttribute) + @('canonicalName', 'msDS-User-Account-Control-Computed', 'dSCorePropagationData', 'distinguishedName')) {
        $map[$name] = $name
    }
    foreach ($key in 'allowedAttributes', 'allowedAttributesEffective') {
        if ($Attributes.ContainsKey($key)) { foreach ($name in $Attributes[$key]) { $map["$name"] = "$name" } }
    }
    $map
}

# What the schema says of an attribute to edit it: Name (as the schema writes it), IsSingleValued,
# Syntax (its OID: 2.5.5.12 a text, 2.5.5.9 a number, 2.5.5.1 a DN...), read once by directory; in
# memory, those of Windows for the attributes it knows, else a text of one value.
function Get-OADUCAttributeSchema {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([Parameter(Mandatory)] [OADUCDirectory]$Directory, [Parameter(Mandatory)] [string]$Name)

    if ($null -eq $Directory.AttributeSchema) { $Directory.AttributeSchema = [hashtable]::new([System.StringComparer]::OrdinalIgnoreCase) }
    if ($Directory.AttributeSchema.ContainsKey($Name)) { return $Directory.AttributeSchema[$Name] }
    $found = $null
    if ($Directory -is [OADUCLdapDirectory]) {
        $connection = New-OADUCDirectoryConnection -Directory $Directory
        try {
            $root = Invoke-OADUCLdapSearch -Connection $connection -SearchBase '' -Scope Base -Attribute 'schemaNamingContext'
            $schema = Get-OADUCLdapValue -Entry $root -Name 'schemaNamingContext'
            $entry = @(Invoke-OADUCLdapSearch -Connection $connection -SearchBase $schema -Scope OneLevel -Filter "(&(objectClass=attributeSchema)(lDAPDisplayName=$(ConvertTo-OADUCLdapFilterValue -Value $Name)))" `
                    -Attribute 'lDAPDisplayName', 'isSingleValued', 'attributeSyntax', 'systemOnly')[0]
            if ($entry) {
                $found = @{
                    Name = "$(Get-OADUCLdapValue -Entry $entry -Name 'lDAPDisplayName')"; IsSingleValued = "$(Get-OADUCLdapValue -Entry $entry -Name 'isSingleValued')" -eq 'TRUE'
                    Syntax = "$(Get-OADUCLdapValue -Entry $entry -Name 'attributeSyntax')"; SystemOnly = "$(Get-OADUCLdapValue -Entry $entry -Name 'systemOnly')" -eq 'TRUE'
                }
            }
        } finally {
            $connection.Dispose()
        }
        if (-not $found) { throw "The schema of the forest of $($Directory.DomainName) has no attribute '$Name'." }
    } else {
        $syntax = if ($script:OADUCMemorySyntax.ContainsKey($Name)) { $script:OADUCMemorySyntax[$Name] } elseif ($Name -in $script:OADUCBinaryAttribute) { '2.5.5.10' } elseif ($Name -in $script:OADUCFileTimeAttribute) { '2.5.5.16' } else { '2.5.5.12' }
        $found = @{ Name = $Name; IsSingleValued = $Name -notin $script:OADUCMemoryMultiValued; Syntax = $syntax; SystemOnly = $false }
    }
    $Directory.AttributeSchema[$Name] = $found
    $found
}

# Why the values typed for an attribute are not right for its syntax; nothing when they are.
function Test-OADUCAttributeValue {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [hashtable]$Schema, [AllowEmptyCollection()] [string[]]$Value = @())

    foreach ($each in $Value) {
        switch ($Schema.Syntax) {
            '2.5.5.8' { if ($each -notin 'TRUE', 'FALSE') { return "The value of $($Schema.Name) is TRUE or FALSE, not '$each'." } }
            { $_ -in '2.5.5.9', '2.5.5.16' } { if ($each -notmatch '^-?\d+$') { return "The value of $($Schema.Name) is a number, not '$each'." } }
            '2.5.5.1' { if ($each -notmatch '^\s*[\w-]+=.+') { return "The value of $($Schema.Name) is a distinguished name (CN=...,DC=...), not '$each'." } }
            '2.5.5.11' { if ($each -notmatch '^\d{14}(\.\d+)?Z$') { return "The value of $($Schema.Name) is a generalized time (20261127103000.0Z), not '$each'." } }
        }
    }
    if ($Schema.IsSingleValued -and @($Value).Count -gt 1) { return "$($Schema.Name) has one value." }
    $null
}

# The attributes in bytes (an octet string, a SID, a security descriptor...): shown, not edited here.
function Test-OADUCBinaryAttributeSyntax {
    [CmdletBinding()]
    [OutputType([bool])]
    param([Parameter(Mandatory)] [hashtable]$Schema)

    $Schema.Syntax -in '2.5.5.10', '2.5.5.17', '2.5.5.15', '2.5.5.7', '2.5.5.14', '2.5.5.2'
}
