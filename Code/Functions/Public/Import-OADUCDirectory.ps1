function Import-OADUCDirectory {
    <#
    .SYNOPSIS
        Reads a domain, its organizational units, containers and objects from a JSON description.
    .DESCRIPTION
        The directory is described in a JSON file instead of being read from Active Directory: for
        the tests, a demonstration of the consoles, a domain not reachable. Its changes stay in
        memory.

        JSON format:
            domain               DNS name of the domain (required)
            netBiosName          NetBIOS name of the domain (CORP)
            domainSid            SID of the domain: the SIDs of the objects given by their rid
            description          description of the domain
            containers           containers below the domain: [ { name (required), kind
                                 (Container, the default, or Builtin), description, advanced,
                                 objects } ]
            organizationalUnits  [ { name (required), description, organizationalUnits, objects } ]
            objects              the objects of a container: [ { class (required: user, group,
                                 computer or contact), name (required), description, rid or sid,
                                 advanced, and by class:
                                 user: samAccountName, userPrincipalName, displayName, givenName,
                                 surname, mail, disabled, locked, passwordNeverExpires, memberOf;
                                 group: samAccountName, scope (Global, DomainLocal, Universal),
                                 security (true by default), builtin, mail, managedBy, memberOf;
                                 computer: samAccountName, dnsHostName, operatingSystem,
                                 operatingSystemVersion, disabled, domainController, memberOf,
                                 laps: { kind (Windows, the default, or Legacy), account,
                                 password, updated, expiration (ISO 8601 times), encrypted,
                                 history (the passwords kept before: [ { password, updated } ]) };
                                 contact: displayName, givenName, surname, mail, memberOf } ]
            passwordPolicy       the password policy of the domain: { minPasswordLength,
                                 passwordHistoryCount, complexityEnabled,
                                 reversibleEncryptionEnabled, minPasswordAgeDays,
                                 maxPasswordAgeDays, lockoutThreshold, lockoutDurationMinutes,
                                 lockoutObservationWindowMinutes }; those of a new domain by default
            passwordPolicies     the fine-grained password policies (PSO): [ { name (required),
                                 precedence (required), id, the settings of passwordPolicy,
                                 description, protectedFromAccidentalDeletion, appliesTo (account
                                 names or distinguished names of users and groups) } ]
            lapsSchema           the LAPS the schema has: [ Windows, Legacy ]; none by default
            dns                  the DNS zones integrated in Active Directory: { zones: [ { name,
                                 partition (Domain, the default, Forest or Legacy), dynamicUpdate
                                 (None, NonsecureAndSecure, Secure: the default), aging { enabled,
                                 noRefreshHours, refreshHours }, records: [ { name (@ for the
                                 zone), type (A, AAAA, CNAME, MX, NS, PTR, SRV, TXT, SOA...), data
                                 (the address or the host), ttl, timestamp (ISO 8601: a dynamic
                                 record; static without), preference (MX), priority, weight, port
                                 (SRV), text (TXT), and for the SOA serial, primaryServer,
                                 responsiblePerson, refresh, retry, expire, minimumTtl } ] } ] }
            owner, permissions, inheritanceDisabled
                                 the permissions of the domain (at the top), of a container, an
                                 organizational unit or an object (in its entry): its owner (an
                                 account; Domain Admins by default), whether it does not inherit
                                 those of its container, and its own entries: [ { principal (an
                                 account name, DOMAIN\name, a well-known name or a SID), type
                                 (Allow, the default, or Deny), rights (GenericAll, GenericRead,
                                 GenericWrite, CreateChild, DeleteChild, ListChildren, Self,
                                 ReadProperty, WriteProperty, DeleteTree, ListObject,
                                 ControlAccess, Delete, ReadControl, WriteDacl, WriteOwner),
                                 objectType (a class, attribute, property set, extended right or
                                 validated write: its name or GUID), appliesTo (This, the
                                 default, ThisAndDescendants, Descendants, Children,
                                 ThisAndChildren), inheritedObjectType (the class of the
                                 descendants it applies to) } ]; the entries of the containers
                                 above are inherited as a domain controller does

        A sample is shipped with the module: Samples/Directory.sample.json.
    .PARAMETER Path
        Path of the JSON file.
    .EXAMPLE
        Import-OADUCDirectory -Path (Join-Path (Split-Path (Get-Module OADUC).Path) 'Samples' 'Directory.sample.json')
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/import-oaducdirectory/
    #>
    [CmdletBinding()]
    [OutputType([OADUCDirectory])]
    Param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    $data = Get-Content -LiteralPath $Path -Raw -ErrorAction Stop | ConvertFrom-Json -AsHashtable -ErrorAction Stop
    if (-not $data.domain) { throw "'$Path': the 'domain' property is required." }
    $directory = [OADUCDirectory]::new($data.domain)
    $directory.Source = "JSON file $((Resolve-Path -LiteralPath $Path).Path), changes in memory"
    $directory.NetBiosName = "$($data.netBiosName)"
    $directory.Domain.Description = "$($data.description)"
    $directory.Domain.MemorySecurity = ConvertFrom-OADUCMemorySecurityEntry -Entry $data

    # An object of a container, as Get-OADUCDirectory reads one: its GUID from its DN (the same at
    # each import), its SID from the SID of the domain and its rid.
    $addObjects = {
        param($Parent, $Entries)
        foreach ($entry in @($Entries)) {
            if (-not $entry) { continue }
            if (-not $entry.name) { throw "'$Path': an object of $($Parent.DistinguishedName) has no name." }
            $class = "$($entry.class)"
            $object = switch ($class) {
                'user' { [OADUCUser]::new() }
                'group' { [OADUCGroup]::new() }
                'computer' { [OADUCComputer]::new() }
                'contact' { [OADUCContact]::new() }
                default { throw "'$Path': the object '$($entry.name)' is of class '$class': user, group, computer or contact." }
            }
            $object.Name = $entry.name
            $object.ObjectClass = $class
            $object.DistinguishedName = 'CN={0},{1}' -f [OADUCDirectory]::EscapeRdnValue($entry.name), $Parent.DistinguishedName
            $object.Description = "$($entry.description)"
            $object.IsAdvanced = [bool]$entry.advanced
            $object.ObjectGuid = [guid]::new([System.Security.Cryptography.MD5]::HashData([System.Text.Encoding]::UTF8.GetBytes($object.DistinguishedName.ToLowerInvariant()))).ToString()
            if ($entry.sid) { $object.ObjectSid = "$($entry.sid)" } elseif ($entry.rid -and $data.domainSid) { $object.ObjectSid = "$($data.domainSid)-$($entry.rid)" }
            # The keys of the file are those of the properties, in camel case (displayName): the
            # table of ConvertFrom-Json -AsHashtable tells the case apart.
            if ($object -is [OADUCContact]) {
                foreach ($name in 'DisplayName', 'GivenName', 'Surname', 'Mail') { $object.$name = "$($entry[$name.Substring(0, 1).ToLowerInvariant() + $name.Substring(1)])" }
            } else {
                $object.SamAccountName = if ($entry.samAccountName) { "$($entry.samAccountName)" } else { $entry.name }
            }
            $object.MemberOf = [string[]]@($entry.memberOf | Where-Object { $_ })
            $object.MemorySecurity = ConvertFrom-OADUCMemorySecurityEntry -Entry $entry
            if ($object -is [OADUCUser]) {
                foreach ($name in 'UserPrincipalName', 'DisplayName', 'GivenName', 'Surname', 'Mail') { $object.$name = "$($entry[$name.Substring(0, 1).ToLowerInvariant() + $name.Substring(1)])" }
                # NORMAL_ACCOUNT, ACCOUNTDISABLE, DONT_EXPIRE_PASSWORD
                $object.UserAccountControl = 0x200 -bor $(if ($entry.disabled) { 0x2 } else { 0 }) -bor $(if ($entry.passwordNeverExpires) { 0x10000 } else { 0 })
                $object.IsDisabled = [bool]$entry.disabled
                $object.PasswordNeverExpires = [bool]$entry.passwordNeverExpires
                if ($entry.locked) { $object.LockoutTime = [datetime]::UtcNow.AddMinutes(-5) }
                $object.PrimaryGroupId = 513
            } elseif ($object -is [OADUCComputer]) {
                foreach ($name in 'DnsHostName', 'OperatingSystem', 'OperatingSystemVersion') { $object.$name = "$($entry[$name.Substring(0, 1).ToLowerInvariant() + $name.Substring(1)])" }
                # WORKSTATION_TRUST_ACCOUNT, or SERVER_TRUST_ACCOUNT and TRUSTED_FOR_DELEGATION for a domain controller
                $object.UserAccountControl = $(if ($entry.domainController) { 0x82000 } else { 0x1000 }) -bor $(if ($entry.disabled) { 0x2 } else { 0 })
                $object.IsDisabled = [bool]$entry.disabled
                $object.IsDomainController = [bool]$entry.domainController
                $object.PrimaryGroupId = if ($entry.domainController) { 516 } else { 515 }
                # Its LAPS password, kept in memory as a domain controller keeps it.
                if ($entry.laps) {
                    $laps = $entry.laps
                    $kind = if ($laps.kind) { "$($laps.kind)" } else { 'Windows' }
                    if ($kind -notin 'Windows', 'Legacy') { throw "'$Path': the LAPS of the computer '$($entry.name)' is of kind ${kind}: Windows or Legacy." }
                    $object.LapsKind = $kind
                    $object.LapsExpirationTime = if ($laps.expiration) { ([datetime]$laps.expiration).ToUniversalTime() }
                    $object.LapsData = @{
                        Account = "$($laps.account)"; Password = "$($laps.password)"; Encrypted = [bool]$laps.encrypted
                        History = @(foreach ($old in @($laps.history | Where-Object { $_ })) { @{ Password = "$($old.password)"; Updated = $(if ($old.updated) { ([datetime]$old.updated).ToUniversalTime() }) } })
                        Updated = if ($laps.updated) { ([datetime]$laps.updated).ToUniversalTime() }
                    }
                }
            } elseif ($object -is [OADUCGroup]) {
                $scope = if ($entry.scope) { "$($entry.scope)" } else { 'Global' }
                $type = switch ($scope) {
                    'Global' { 0x2 }
                    'DomainLocal' { 0x4 }
                    'Universal' { 0x8 }
                    default { throw "'$Path': the group '$($entry.name)' has the scope '$scope': Global, DomainLocal or Universal." }
                }
                if ($entry.security -ne $false) { $type = $type -bor 0x80000000 }
                if ($entry.builtin) { $type = $type -bor 0x1 }
                $object.SetGroupType([int]$type)
                $object.Mail = "$($entry.mail)"
                $object.ManagedBy = "$($entry.managedBy)"
            }
            $null = $directory.AddObject($object)
        }
    }

    foreach ($entry in @($data.containers)) {
        if (-not $entry) { continue }
        if (-not $entry.name) { throw "'$Path': a container has no name." }
        $kind = if ($entry.kind) { [OADUCContainerKind]$entry.kind } else { [OADUCContainerKind]::Container }
        if ($kind -notin [OADUCContainerKind]::Container, [OADUCContainerKind]::Builtin) { throw "'$Path': the container '$($entry.name)' is of kind ${kind}: Container or Builtin." }
        $container = $directory.AddContainer($directory.Domain, $entry.name, ('CN={0},{1}' -f [OADUCDirectory]::EscapeRdnValue($entry.name), $directory.Domain.DistinguishedName), $kind)
        $container.Description = "$($entry.description)"
        $container.IsAdvanced = [bool]$entry.advanced
        $container.MemorySecurity = ConvertFrom-OADUCMemorySecurityEntry -Entry $entry
        & $addObjects $container $entry.objects
    }
    # The OUs and the OUs below them.
    $add = {
        param($Parent, $Entries)
        foreach ($entry in @($Entries)) {
            if (-not $entry) { continue }
            if (-not $entry.name) { throw "'$Path': an organizational unit below $($Parent.DistinguishedName) has no name." }
            $unit = $directory.AddOrganizationalUnit($Parent, $entry.name)
            $unit.Description = "$($entry.description)"
            $unit.MemorySecurity = ConvertFrom-OADUCMemorySecurityEntry -Entry $entry
            & $addObjects $unit $entry.objects
            & $add $unit $entry.organizationalUnits
        }
    }
    & $add $directory.Domain $data.organizationalUnits
    $directory.SortContainers()
    # The password policy of the domain and its PSOs, read when they are asked for
    # (Get-OADUCPasswordPolicyStore): once the accounts they apply to are there.
    if ($data.passwordPolicy -or $data.passwordPolicies) {
        $directory.PasswordPolicyData = @{ Domain = $data.passwordPolicy; Policies = @($data.passwordPolicies) }
    }
    try { Import-OADUCMemoryDnsData -Directory $directory -Data $data.dns } catch { throw "'$Path': $($_.Exception.Message)" }
    try { Import-OADUCMemoryDhcpData -Directory $directory -Data $data.dhcp } catch { throw "'$Path': $($_.Exception.Message)" }
    $directory.LapsSchema = [string[]]@($data.lapsSchema | Where-Object { $_ } | ForEach-Object { "$_" })
    foreach ($kind in $directory.LapsSchema) { if ($kind -notin 'Windows', 'Legacy') { throw "'$Path': the LAPS of the schema is of kind ${kind}: Windows or Legacy." } }
    $directory
}
