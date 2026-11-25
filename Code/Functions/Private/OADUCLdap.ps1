<#
    LDAP access to the directory with System.DirectoryServices.Protocols: the same code for a
    Windows or a Samba domain controller, from Windows (wldap32) or Linux (OpenLDAP libldap).

    Authentication: Kerberos/Negotiate with the current identity (Windows session, or the ticket
    of kinit on Linux), Negotiate with -Credential on Windows, or a simple bind over LDAPS with
    -Credential. Samba refuses simple binds without TLS ("ldap server require strong auth"), and a
    password never goes over plain LDAP.
#>

# The domain controller to read the domain from: -Server, else the computer itself when it is a
# domain controller, else the domain of the computer (Windows locates a domain controller).
function Resolve-OADUCDomainServer {
    [CmdletBinding()]
    [OutputType([string])]
    param([string]$Server)

    $platform = Get-OADUCPlatform
    if (-not $platform.LdapAvailable) { throw $platform.LdapUnavailableReason }
    if ($Server) { return $Server }
    $Server = if ($platform.IsDomainController) {
        # Kerberos needs the full DNS name (ldap/dc.domain service principal).
        $hostName = [System.Net.Dns]::GetHostEntry([Environment]::MachineName).HostName
        if ($hostName.Contains('.') -or -not $platform.DomainName) { $hostName } else { "$hostName.$($platform.DomainName)" }
    } else {
        $platform.DomainName
    }
    if (-not $Server) { throw 'This computer is not in a domain: give the domain controller with -Server.' }
    Write-Verbose "Domain controller: $Server"
    $Server
}

# The DNS name of the PDC emulator of the domain: the server whose NTDS Settings are the
# fSMORoleOwner of the domain object; $null when it cannot be read.
function Get-OADUCPdcEmulator {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)] $Connection,
        [AllowNull()] $DomainEntry
    )

    $owner = Get-OADUCLdapValue $DomainEntry 'fSMORoleOwner'
    if (-not $owner -or $owner -notmatch '^CN=NTDS Settings,(.+)$') { return $null }
    try {
        $serverEntry = Invoke-OADUCLdapSearch -Connection $Connection -SearchBase $Matches[1] -Scope Base -Attribute 'dNSHostName' -AllowMissing
        if ($serverEntry) { Get-OADUCLdapValue $serverEntry 'dNSHostName' }
    } catch {
        Write-Verbose "The PDC emulator of the domain is not read: $($_.Exception.GetBaseException().Message)"
        $null
    }
}

# The domain controllers of the domain of a directory, by DNS name, the PDC emulator first.
function Get-OADUCDomainController {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [OADUCLdapDirectory]$Directory)

    $connection = New-OADUCLdapConnection -Server $Directory.Server -Credential $Directory.Credential -UseSsl:$Directory.UseSsl -Port $Directory.Port
    try {
        # SERVER_TRUST_ACCOUNT (8192) in userAccountControl: a domain controller.
        $entries = @(Invoke-OADUCLdapSearch -Connection $connection -SearchBase $Directory.Domain.DistinguishedName -Scope Subtree `
                -Filter '(&(objectCategory=computer)(userAccountControl:1.2.840.113556.1.4.803:=8192))' -Attribute 'dNSHostName')
    } finally {
        $connection.Dispose()
    }
    $names = @($entries | ForEach-Object { Get-OADUCLdapValue $_ 'dNSHostName' } | Where-Object { $_ } | Sort-Object -Unique)
    @($names | Where-Object { [string]::Equals($_, $Directory.PdcEmulator, [System.StringComparison]::OrdinalIgnoreCase) }) +
        @($names | Where-Object { -not [string]::Equals($_, $Directory.PdcEmulator, [System.StringComparison]::OrdinalIgnoreCase) })
}

# Opens and binds an LDAP connection.
function New-OADUCLdapConnection {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Server,

        [pscredential]$Credential,

        # LDAPS (port 636): the server certificate must be trusted by the system.
        [switch]$UseSsl,

        [int]$Port,

        [int]$TimeoutSeconds = 30
    )

    Add-Type -AssemblyName System.DirectoryServices.Protocols
    if (-not $Port) { $Port = if ($UseSsl) { 636 } else { 389 } }

    if ($Credential -and -not $UseSsl -and -not $IsWindows) {
        throw "A password is only sent over LDAPS outside Windows: add -UseSsl, or authenticate with Kerberos (kinit $($Credential.UserName)) and omit -Credential."
    }

    $identifier = [System.DirectoryServices.Protocols.LdapDirectoryIdentifier]::new($Server, $Port, $false, $false)
    $connection = [System.DirectoryServices.Protocols.LdapConnection]::new($identifier)
    $connection.Timeout = [TimeSpan]::FromSeconds($TimeoutSeconds)
    $options = $connection.SessionOptions
    $options.ProtocolVersion = 3
    # Referrals to other partitions (DomainDnsZones...) would bind again elsewhere: not followed.
    $options.ReferralChasing = [System.DirectoryServices.Protocols.ReferralChasingOptions]::None

    if ($UseSsl) {
        $options.SecureSocketLayer = $true
    }
    if ($UseSsl -and $Credential) {
        $connection.AuthType = [System.DirectoryServices.Protocols.AuthType]::Basic
    } else {
        $connection.AuthType = [System.DirectoryServices.Protocols.AuthType]::Negotiate
        if (-not $UseSsl -and $IsWindows) {
            # Signed and sealed session, as hardened AD and Samba require. On Linux, the SASL
            # layer of libldap protects the Kerberos session by itself.
            $options.Signing = $true
            $options.Sealing = $true
        }
    }
    if ($Credential) { $connection.Credential = $Credential.GetNetworkCredential() }

    try {
        $connection.Bind()
    } catch {
        $connection.Dispose()
        $message = Get-OADUCLdapErrorMessage -Exception $_.Exception -Server $Server -Port $Port -UseSsl:$UseSsl -WithCredential:([bool]$Credential)
        Write-OADUCLogEntry -Level Error -Source 'LDAP' -Message $message -ErrorRecord $_
        throw $message
    }
    $connection
}

# Error message of a failed bind, with what to do about it.
function Get-OADUCLdapErrorMessage {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)]
        [Exception]$Exception,

        [string]$Server,
        [int]$Port,
        [switch]$UseSsl,
        [switch]$WithCredential
    )

    $base = $Exception.GetBaseException()
    $code = if ($base.PSObject.Properties['ErrorCode']) { [int]$base.ErrorCode } else { 0 }
    $message = "LDAP connection to ${Server}:$Port failed: $($base.Message)"
    $hint = switch ($code) {
        49 { 'The user name or the password is wrong.' }
        81 { "The server cannot be reached: check the name ($Server), the DNS and that port $Port is open." }
        8 { 'The server requires a stronger authentication: use Kerberos (without -Credential) or -UseSsl.' }
        default { $null }
    }
    if (-not $hint -and -not $IsWindows -and -not $WithCredential) {
        $hint = 'Kerberos needs a ticket (kinit user@REALM, see klist) and the SASL GSSAPI module (Debian/Ubuntu: apt install libsasl2-modules-gssapi-mit; RHEL/Fedora: dnf install cyrus-sasl-gssapi). Use the domain controller name, not an IP address.'
    }
    if (-not $hint -and $UseSsl) {
        $hint = 'With -UseSsl, the certificate of the server must be trusted by the system (Linux: TLS_CACERT in /etc/ldap/ldap.conf).'
    }
    if ($hint) { "$message $hint" } else { $message }
}

# Searches the directory, page by page. Each entry: DistinguishedName and Attributes, a
# case-insensitive hashtable of string arrays (Samba returns the attribute names in lower case).
function Invoke-OADUCLdapSearch {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        $Connection,

        [Parameter(Mandatory)]
        [AllowEmptyString()]
        [string]$SearchBase,

        [ValidateSet('Base', 'OneLevel', 'Subtree')]
        [string]$Scope = 'Subtree',

        [string]$Filter = '(objectClass=*)',

        [Parameter(Mandatory)]
        [string[]]$Attribute,

        [int]$PageSize = 500,

        # Nothing, instead of an error, when the search base is not in the directory.
        [switch]$AllowMissing,

        # Attributes read as bytes (objectGUID, objectSid): each value a byte[].
        [string[]]$BinaryAttribute = @(),

        # The first entries only (0: all): the next pages are not asked for.
        [int]$First = 0
    )

    $request = [System.DirectoryServices.Protocols.SearchRequest]::new()
    $request.DistinguishedName = $SearchBase
    $request.Filter = $Filter
    $request.Scope = [System.DirectoryServices.Protocols.SearchScope]$Scope
    foreach ($name in $Attribute) { [void]$request.Attributes.Add($name) }
    $page = $null
    if ($Scope -ne 'Base') {
        $page = [System.DirectoryServices.Protocols.PageResultRequestControl]::new($PageSize)
        [void]$request.Controls.Add($page)
    }

    $count = 0
    do {
        try {
            $response = $Connection.SendRequest($request)
        } catch {
            $base = $_.Exception.GetBaseException()
            if ($AllowMissing -and $base.PSObject.Properties['Response'] -and "$($base.Response.ResultCode)" -eq 'NoSuchObject') { return }
            throw
        }
        foreach ($entry in $response.Entries) {
            $attributes = @{}
            foreach ($name in $entry.Attributes.AttributeNames) {
                # Assigned in each branch: an if that returns an array of one value unrolls it.
                if ($BinaryAttribute -contains $name) { $attributes[$name] = [object[]]$entry.Attributes[$name].GetValues([byte[]]) }
                else { $attributes[$name] = [string[]]$entry.Attributes[$name].GetValues([string]) }
            }
            [pscustomobject]@{ DistinguishedName = $entry.DistinguishedName; Attributes = $attributes }
            $count++
            if ($First -gt 0 -and $count -ge $First) { return }
        }
        $cookie = $null
        if ($page) {
            $pageResponse = $response.Controls | Where-Object { $_ -is [System.DirectoryServices.Protocols.PageResultResponseControl] } | Select-Object -First 1
            if ($pageResponse -and $pageResponse.Cookie.Length) {
                $cookie = $pageResponse.Cookie
                $page.Cookie = $cookie
            }
        }
    } while ($cookie)
}

# First value of an attribute of a search entry ($null when absent).
function Get-OADUCLdapValue {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        $Entry,

        [Parameter(Mandatory)]
        [string]$Name
    )

    $values = $Entry.Attributes[$Name]
    if ($values) { $values[0] }
}

# Account the connection is bound with ("Who am I?", RFC 4532): DOMAIN\user, or the DN the server
# gives; $null when the server does not answer it.
function Get-OADUCLdapAccount {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] $Connection)

    try {
        $response = $Connection.SendRequest([System.DirectoryServices.Protocols.ExtendedRequest]::new('1.3.6.1.4.1.4203.1.11.3'))
    } catch {
        Write-Verbose "Who am I? not answered: $($_.Exception.GetBaseException().Message)"
        return $null
    }
    ConvertFrom-OADUCLdapAuthzId -Value $(if ($response.ResponseValue) { [System.Text.Encoding]::UTF8.GetString($response.ResponseValue) })
}

# Account of an authorization identity: u:DOMAIN\user, dn:<DN> or empty (anonymous).
function ConvertFrom-OADUCLdapAuthzId {
    [CmdletBinding()]
    [OutputType([string])]
    param([AllowNull()] [AllowEmptyString()] [string]$Value)

    if ([string]::IsNullOrEmpty($Value)) { return 'Anonymous' }
    if ($Value -match '^(?:u|dn):(.+)$') { return $Matches[1] }
    $Value
}

# Date of a GeneralizedTime value of the directory (20261015093012.0Z), in UTC; $null when absent.
function ConvertFrom-OADUCGeneralizedTime {
    [CmdletBinding()]
    param([AllowNull()] [AllowEmptyString()] [string]$Value)

    if (-not $Value) { return $null }
    $match = [regex]::Match($Value, '^(\d{14})(?:[.,]\d+)?Z$')
    if (-not $match.Success) { return $null }
    [datetime]::ParseExact($match.Groups[1].Value, 'yyyyMMddHHmmss', [cultureinfo]::InvariantCulture,
        [System.Globalization.DateTimeStyles]::AdjustToUniversal -bor [System.Globalization.DateTimeStyles]::AssumeUniversal)
}

# The kind of a container by its classes (objectClass): an OU, the builtin domain, else a container.
function Get-OADUCContainerKind {
    [CmdletBinding()]
    [OutputType([OADUCContainerKind])]
    param([AllowEmptyCollection()] [string[]]$ObjectClass = @())

    if ($ObjectClass -contains 'organizationalUnit') { return [OADUCContainerKind]::OrganizationalUnit }
    # LostAndFound: the objects whose container was deleted while they were created.
    if ($ObjectClass -contains 'lostAndFound') { return [OADUCContainerKind]::Container }
    if ($ObjectClass -contains 'builtinDomain') { return [OADUCContainerKind]::Builtin }
    [OADUCContainerKind]::Container
}

# Builds the directory from the search entries; no network, so that it can be tested.
function ConvertTo-OADUCLdapDirectory {
    [CmdletBinding()]
    [OutputType([OADUCLdapDirectory])]
    param(
        [Parameter(Mandatory)]
        [string]$Server,

        # vendorName of the rootDSE of the server (Samba sets it)
        [string]$VendorName,

        # The domain object
        [Parameter(Mandatory)]
        $DomainEntry,

        # The organizational units, containers and builtin domain of the domain (name,
        # objectClass, description, showInAdvancedViewOnly, allowedChildClassesEffective)
        [AllowEmptyCollection()]
        [object[]]$ContainerEntry = @(),

        # The entries hold allowedChildClassesEffective: the rights of the account. Without it,
        # every right is assumed.
        [switch]$EffectiveRights
    )

    $domainDN = $DomainEntry.DistinguishedName
    $domainName = (@([regex]::Matches($domainDN, '(?i)(?:^|,)DC=([^,]+)') | ForEach-Object { $_.Groups[1].Value }) -join '.').ToLowerInvariant()
    $directory = [OADUCLdapDirectory]::new($domainName, $domainDN, $Server, [OADUCLdapDirectory]::GetServerType($VendorName))
    $directory.Domain.CreatableClasses = if ($EffectiveRights) { [string[]]@($DomainEntry.Attributes['allowedChildClassesEffective'] | Where-Object { $_ }) } else { [string[]]@('*') }
    $directory.Domain.Description = Get-OADUCLdapValue $DomainEntry 'description'

    Add-OADUCContainerEntry -Directory $directory -Entry $ContainerEntry -EffectiveRights:$EffectiveRights
    $directory
}

# Adds the containers of search entries to a directory, each below its parent (parents first, by
# number of RDNs), those already there left; then sorts the containers by name. A container below
# one the directory does not have is left out (below CN=System when the advanced view is not read).
# A container is advanced when it is kept for the advanced view, or below one that is.
function Add-OADUCContainerEntry {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [OADUCDirectory]$Directory,
        [AllowEmptyCollection()] [object[]]$Entry = @(),
        [switch]$EffectiveRights
    )

    $byDn = @{}
    foreach ($known in $Directory.GetContainers()) { $byDn[$known.DistinguishedName] = $known }
    $depth = { @([regex]::Matches($_.DistinguishedName, '(?<!\\),')).Count }
    foreach ($item in @($Entry | Sort-Object $depth, { $_.DistinguishedName })) {
        if ($byDn.ContainsKey($item.DistinguishedName)) { continue }
        $parent = $byDn["$([OADUCDirectory]::GetParentDistinguishedName($item.DistinguishedName))"]
        if (-not $parent) {
            Write-Verbose "Container left out, its parent is not read: $($item.DistinguishedName)"
            continue
        }
        $name = Get-OADUCLdapValue $item 'name'
        if (-not $name) { $name = [OADUCDirectory]::GetRdnValue($item.DistinguishedName) }
        $container = $Directory.AddContainer($parent, $name, $item.DistinguishedName, (Get-OADUCContainerKind -ObjectClass @($item.Attributes['objectClass'])))
        $container.Description = Get-OADUCLdapValue $item 'description'
        $container.IsAdvanced = $parent.IsAdvanced -or "$(Get-OADUCLdapValue $item 'showInAdvancedViewOnly')" -eq 'TRUE'
        $container.CreatableClasses = if ($EffectiveRights) { [string[]]@($item.Attributes['allowedChildClassesEffective'] | Where-Object { $_ }) } else { [string[]]@('*') }
        $byDn[$container.DistinguishedName] = $container
    }
    # By name below each parent, as Active Directory Users and Computers shows them.
    $Directory.SortContainers()
}

# The containers of the advanced view of Active Directory Users and Computers (CN=System and what is
# in it, LostAndFound, Program Data...), read the first time the view is asked for and added to the
# directory, flagged advanced.
function Read-OADUCAdvancedContainer {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [OADUCLdapDirectory]$Directory)

    $connection = New-OADUCDirectoryConnection -Directory $Directory
    try {
        $entries = @(Invoke-OADUCLdapSearch -Connection $connection -SearchBase $Directory.Domain.DistinguishedName -Scope Subtree `
                -Filter '(|(objectClass=organizationalUnit)(objectClass=builtinDomain)(objectClass=container)(objectClass=lostAndFound))' `
                -Attribute 'name', 'objectClass', 'description', 'showInAdvancedViewOnly', 'allowedChildClassesEffective')
    } catch {
        Write-OADUCLogEntry -Level Error -Source 'LDAP' -Message "The containers of the advanced view cannot be read from $($Directory.Server)." -ErrorRecord $_
        throw
    } finally {
        $connection.Dispose()
    }
    Add-OADUCContainerEntry -Directory $Directory -Entry $entries -EffectiveRights
}

# A value in an LDAP filter (RFC 4515).
function ConvertTo-OADUCLdapFilterValue {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [AllowEmptyString()] [string]$Value)

    $text = [System.Text.StringBuilder]::new()
    foreach ($char in $Value.ToCharArray()) {
        switch ($char) {
            '\' { [void]$text.Append('\5c') }
            '*' { [void]$text.Append('\2a') }
            '(' { [void]$text.Append('\28') }
            ')' { [void]$text.Append('\29') }
            ([char]0) { [void]$text.Append('\00') }
            default { [void]$text.Append($char) }
        }
    }
    $text.ToString()
}

# LDAP filter value of a binary attribute: each byte escaped (\xx).
function ConvertTo-OADUCLdapBinaryFilter {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [byte[]]$Bytes)

    -join ($Bytes | ForEach-Object { '\{0:x2}' -f $_ })
}

# SID of the directory value objectSid.
function ConvertFrom-OADUCBinarySid {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [byte[]]$Bytes)

    [OADUCSecurityDescriptor]::ConvertSidToString($Bytes, 0)
}

# Entries of a search with their binary attributes: DistinguishedName, and Values by attribute
# (byte arrays).
function Invoke-OADUCLdapBinarySearch {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] $Connection,
        [Parameter(Mandatory)] [string]$SearchBase,
        [ValidateSet('Base', 'OneLevel', 'Subtree')] [string]$Scope = 'Subtree',
        [string]$Filter = '(objectClass=*)',
        [Parameter(Mandatory)] [string[]]$Attribute,
        # The security descriptor parts of nTSecurityDescriptor
        [System.DirectoryServices.Protocols.SecurityMasks]$SecurityMasks = 'None'
    )

    $request = [System.DirectoryServices.Protocols.SearchRequest]::new($SearchBase, $Filter, $Scope, $Attribute)
    if ($SecurityMasks -ne 'None') { [void]$request.Controls.Add([System.DirectoryServices.Protocols.SecurityDescriptorFlagControl]::new($SecurityMasks)) }
    $page = $null
    if ($Scope -ne 'Base') { $page = [System.DirectoryServices.Protocols.PageResultRequestControl]::new(500); [void]$request.Controls.Add($page) }
    do {
        $response = $Connection.SendRequest($request)
        foreach ($entry in $response.Entries) {
            $values = @{}
            foreach ($name in $entry.Attributes.AttributeNames) { $values[$name] = @($entry.Attributes[$name].GetValues([byte[]])) }
            [pscustomobject]@{ DistinguishedName = $entry.DistinguishedName; Values = $values }
        }
        $cookie = $null
        if ($page) {
            $cookie = ($response.Controls | Where-Object { $_ -is [System.DirectoryServices.Protocols.PageResultResponseControl] } | Select-Object -First 1).Cookie
            $page.Cookie = $cookie
        }
    } while ($cookie -and $cookie.Length)
}

# Names of SIDs: the well-known ones, the others read in the domain (sAMAccountName), by groups
# of 50 in one search each; a SID found nowhere keeps its string form.
function Resolve-OADUCDomainSid {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        [Parameter(Mandatory)] $Connection,
        [Parameter(Mandatory)] [string]$DomainDistinguishedName,
        [AllowEmptyCollection()] [string[]]$Sid = @()
    )

    $names = @{}
    $unknown = [System.Collections.Generic.List[string]]::new()
    foreach ($value in @($Sid | Select-Object -Unique)) {
        if ([OADUCSecurityDescriptor]::WellKnownNames.ContainsKey($value)) { $names[$value] = [OADUCSecurityDescriptor]::WellKnownNames[$value] }
        else { $unknown.Add($value) }
    }
    for ($start = 0; $start -lt $unknown.Count; $start += 50) {
        $chunk = $unknown.GetRange($start, [Math]::Min(50, $unknown.Count - $start))
        $filter = '(|{0})' -f (-join ($chunk | ForEach-Object { "(objectSid=$(ConvertTo-OADUCLdapBinaryFilter -Bytes ([OADUCSecurityDescriptor]::ConvertSidToBytes($_))))" }))
        $request = [System.DirectoryServices.Protocols.SearchRequest]::new($DomainDistinguishedName, $filter, 'Subtree', 'objectSid', 'sAMAccountName')
        foreach ($entry in $Connection.SendRequest($request).Entries) {
            if (-not $entry.Attributes['objectSid'] -or -not $entry.Attributes['sAMAccountName']) { continue }
            $found = ConvertFrom-OADUCBinarySid -Bytes ([byte[]]$entry.Attributes['objectSid'].GetValues([byte[]])[0])
            $names[$found] = "$($entry.Attributes['sAMAccountName'].GetValues([string])[0])"
        }
    }
    foreach ($value in $unknown) { if (-not $names.ContainsKey($value)) { $names[$value] = $value } }
    $names
}

# The accounts of the domain named in the configuration (sAMAccountName, DOMAIN\name, a SID or
# *SID): Name and Sid. A well-known account the domain names in another language is found by its
# SID (Domain Admins on a French domain controller, where it is Admins du domaine). An unknown name
# is an error: it would give the wrong rights.
function Find-OADUCDomainAccount {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] $Connection,
        [Parameter(Mandatory)] [string]$DomainDistinguishedName,
        [Parameter(Mandatory)] [AllowEmptyCollection()] [string[]]$Name
    )

    $domainSid = $null
    foreach ($item in $Name) {
        $value = $item.Trim().TrimStart('*')
        if ($value -match '^S-1-\d+(-\d+)+$') { [pscustomobject]@{ Name = $value; Sid = $value }; continue }
        $account = ($value -split '\\')[-1]
        $entry = @(Invoke-OADUCLdapBinarySearch -Connection $Connection -SearchBase $DomainDistinguishedName `
                -Filter "(sAMAccountName=$(ConvertTo-OADUCLdapFilterValue $account))" -Attribute 'objectSid') | Select-Object -First 1
        if ($entry -and $entry.Values['objectSid']) {
            [pscustomobject]@{ Name = $account; Sid = ConvertFrom-OADUCBinarySid -Bytes ([byte[]]$entry.Values['objectSid'][0]) }
            continue
        }
        $known = [OADUCWellKnownSid]::FindByName($value, $true)
        if ($known -and $known.IsDomainAccount() -and -not $domainSid) {
            $domain = @(Invoke-OADUCLdapBinarySearch -Connection $Connection -SearchBase $DomainDistinguishedName -Scope Base -Attribute 'objectSid') | Select-Object -First 1
            if ($domain -and $domain.Values['objectSid']) { $domainSid = ConvertFrom-OADUCBinarySid -Bytes ([byte[]]$domain.Values['objectSid'][0]) }
        }
        $sid = if ($known) { $known.GetSid($domainSid) }
        if (-not $sid) { throw "No account named '$item' in the domain." }
        [pscustomobject]@{ Name = $known.Name; Sid = $sid }
    }
}

# SIDs of an account and of its groups, nested ones included (tokenGroups), by its name
# (DOMAIN\user), its distinguished name or its SID.
function Get-OADUCAccountGroupSid {
    [CmdletBinding()]
    [OutputType([string[]])]
    param(
        [Parameter(Mandatory)] $Connection,
        [Parameter(Mandatory)] [string]$DomainDistinguishedName,
        [string]$Account,
        [string]$Sid
    )

    $entry = if (-not $Sid -and $Account -match '^[A-Za-z]+=.+,(?i:DC)=') {
        # A distinguished name: a "Who am I?" answer in the dn: form.
        @(Invoke-OADUCLdapBinarySearch -Connection $Connection -SearchBase $Account -Scope Base -Attribute 'objectSid') | Select-Object -First 1
    } else {
        $filter = if ($Sid) { "(objectSid=$(ConvertTo-OADUCLdapBinaryFilter -Bytes ([OADUCSecurityDescriptor]::ConvertSidToBytes($Sid))))" }
            else { "(sAMAccountName=$(ConvertTo-OADUCLdapFilterValue (($Account -split '\\')[-1])))" }
        @(Invoke-OADUCLdapBinarySearch -Connection $Connection -SearchBase $DomainDistinguishedName -Filter $filter -Attribute 'objectSid') | Select-Object -First 1
    }
    if (-not $entry) { return [string[]]@() }
    $sids = [System.Collections.Generic.List[string]]::new()
    $sids.Add((ConvertFrom-OADUCBinarySid -Bytes ([byte[]]$entry.Values['objectSid'][0])))
    $token = @(Invoke-OADUCLdapBinarySearch -Connection $Connection -SearchBase $entry.DistinguishedName -Scope Base -Attribute 'tokenGroups') | Select-Object -First 1
    foreach ($value in @($token.Values['tokenGroups'])) { if ($value) { $sids.Add((ConvertFrom-OADUCBinarySid -Bytes ([byte[]]$value))) } }
    , [string[]]$sids
}

# Opens an LDAP connection like the one the directory was read with.
function New-OADUCDirectoryConnection {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [OADUCLdapDirectory]$Directory
    )

    # Linux: a ticket that expired fails the change halfway, with an error that does not say it.
    if (-not $Directory.Credential) { Assert-OADUCKerberosTicket }
    New-OADUCLdapConnection -Server $Directory.Server -Credential $Directory.Credential -UseSsl:$Directory.UseSsl -Port $Directory.Port
}

# Linux and macOS: the Kerberos ticket of the session is still valid (klist -s, MIT and Heimdal),
# checked at most once a minute. An expired ticket fails SYSVOL and LDAP with errors that do not
# say it ("Local error", NT_STATUS_...), half of a change written.
$script:OADUCKerberosChecked = [datetime]::MinValue
function Assert-OADUCKerberosTicket {
    [CmdletBinding()]
    param()

    if ($IsWindows -or ([datetime]::UtcNow - $script:OADUCKerberosChecked).TotalSeconds -lt 60) { return }
    $klist = Get-Command -Name 'klist' -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $klist) { return }
    $result = Invoke-OADUCNativeCommand -FilePath $klist.Source -ArgumentList '-s' -TimeoutSeconds 10
    if ($result.ExitCode -ne 0) {
        $cache = if ($env:KRB5CCNAME) { " ($env:KRB5CCNAME)" } else { '' }
        throw "The Kerberos ticket of this session$cache has expired, or there is none: run kinit with your account, then do it again. Nothing was changed."
    }
    $script:OADUCKerberosChecked = [datetime]::UtcNow
}
