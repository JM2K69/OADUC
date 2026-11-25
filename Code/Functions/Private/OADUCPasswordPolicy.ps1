<#
    The password policies of a domain read over LDAP, the same way on a Windows or a Samba domain
    controller: the msDS-PasswordSettings objects of the Password Settings Container (PSO), the
    password policy of the domain (its domain object), the users and groups they apply to, and the
    PSO that applies to an account. The model and the reading of HGPM (its PSO Manager), read only.

    Durations are stored as negative numbers of 100-nanosecond intervals; -9223372036854775808
    means "never" (a password that does not expire, a lockout until an administrator unlocks
    the account), as the Active Directory Administrative Center writes it.

    Which PSO applies to a user ([MS-ADTS] 3.1.1.4.5.36, msDS-ResultantPSO): the PSOs applied
    directly to the user first; without one, the PSOs applied to its groups, nested ones included.
    Of several, the lowest precedence wins, then the smallest objectGUID. Without any, the password
    policy of the domain applies. Which groups count differs: the global security groups for
    Windows ("account groups" of [MS-DRSR] 4.1.8.1.3), every security group but the built-in
    ones for Samba AD (get_group_sids, ACCOUNT_GROUPS).
#>

$script:OADUCPasswordPolicyAttributes = @(
    'msDS-PasswordSettingsPrecedence', 'msDS-MinimumPasswordLength', 'msDS-PasswordHistoryLength', 'msDS-PasswordComplexityEnabled',
    'msDS-PasswordReversibleEncryptionEnabled', 'msDS-MinimumPasswordAge', 'msDS-MaximumPasswordAge', 'msDS-LockoutThreshold',
    'msDS-LockoutDuration', 'msDS-LockoutObservationWindow', 'description', 'msDS-PSOAppliesTo')

# Everyone, and the rights "Delete" and "Delete subtree" an accidental deletion needs.
$script:OADUCEveryoneSid = 'S-1-1-0'
$script:OADUCDeleteMask = [uint32]0x00010040

# A duration of the directory as a TimeSpan; "never" is TimeSpan.Zero.
function ConvertFrom-OADUCDirectoryInterval {
    [CmdletBinding()]
    [OutputType([TimeSpan])]
    param([AllowNull()] [AllowEmptyString()] [string]$Value)

    $ticks = [long]0
    if (-not [long]::TryParse("$Value", [System.Globalization.NumberStyles]::Integer, [cultureinfo]::InvariantCulture, [ref]$ticks) -or $ticks -eq [long]::MinValue) {
        return [TimeSpan]::Zero
    }
    [TimeSpan]::FromTicks([Math]::Abs($ticks))
}

# Text value of an attribute of a binary search entry ($null when absent); -All: every value.
function Get-OADUCLdapBinaryText {
    [CmdletBinding()]
    param([Parameter(Mandatory)] $Entry, [Parameter(Mandatory)] [string]$Name, [switch]$All)

    $values = @($Entry.Values[$Name] | Where-Object { $null -ne $_ } | ForEach-Object { [System.Text.Encoding]::UTF8.GetString([byte[]]$_) })
    # -All: the values one by one; callers collect them with @(...).
    if ($All) { return $values }
    if ($values.Count) { $values[0] }
}

# The password policy of the domain from its domain object (string attributes).
function ConvertTo-OADUCDomainPasswordPolicy {
    [CmdletBinding()]
    [OutputType([OADUCPasswordPolicy])]
    param([Parameter(Mandatory)] $Entry)

    $policy = [OADUCPasswordPolicy]::new()
    $policy.Name = 'Default domain password policy'
    $policy.DistinguishedName = $Entry.DistinguishedName
    $policy.IsDefault = $true
    $policy.CanEdit = $false
    $properties = [int](Get-OADUCLdapValue $Entry 'pwdProperties')
    $policy.MinPasswordLength = [int](Get-OADUCLdapValue $Entry 'minPwdLength')
    $policy.PasswordHistoryCount = [int](Get-OADUCLdapValue $Entry 'pwdHistoryLength')
    $policy.ComplexityEnabled = ($properties -band 1) -ne 0
    $policy.ReversibleEncryptionEnabled = ($properties -band 16) -ne 0
    $policy.MinPasswordAge = ConvertFrom-OADUCDirectoryInterval (Get-OADUCLdapValue $Entry 'minPwdAge')
    $policy.MaxPasswordAge = ConvertFrom-OADUCDirectoryInterval (Get-OADUCLdapValue $Entry 'maxPwdAge')
    $policy.LockoutThreshold = [int](Get-OADUCLdapValue $Entry 'lockoutThreshold')
    $policy.LockoutDuration = ConvertFrom-OADUCDirectoryInterval (Get-OADUCLdapValue $Entry 'lockoutDuration')
    $policy.LockoutObservationWindow = ConvertFrom-OADUCDirectoryInterval (Get-OADUCLdapValue $Entry 'lockOutObservationWindow')
    $policy
}

# A PSO from a binary search entry (Invoke-OADUCLdapBinarySearch): its settings, its subjects,
# whether the account may change it, and its protection from accidental deletion.
function ConvertTo-OADUCPasswordPolicy {
    [CmdletBinding()]
    [OutputType([OADUCPasswordPolicy])]
    param(
        [Parameter(Mandatory)] $Entry,
        # The entry holds allowedAttributesEffective: an attribute missing means no right.
        [switch]$EffectiveRights
    )

    $text = { param($Name) Get-OADUCLdapBinaryText -Entry $Entry -Name $Name }
    $policy = [OADUCPasswordPolicy]::new()
    $policy.DistinguishedName = $Entry.DistinguishedName
    $policy.Name = & $text 'name'
    if (-not $policy.Name) { $policy.Name = & $text 'cn' }
    $guid = @($Entry.Values['objectGUID'])
    if ($guid.Count -and $guid[0]) { $policy.Id = [guid]::new([byte[]]$guid[0]) }
    $policy.Precedence = [int](& $text 'msDS-PasswordSettingsPrecedence')
    $policy.MinPasswordLength = [int](& $text 'msDS-MinimumPasswordLength')
    $policy.PasswordHistoryCount = [int](& $text 'msDS-PasswordHistoryLength')
    $policy.ComplexityEnabled = (& $text 'msDS-PasswordComplexityEnabled') -eq 'TRUE'
    $policy.ReversibleEncryptionEnabled = (& $text 'msDS-PasswordReversibleEncryptionEnabled') -eq 'TRUE'
    $policy.MinPasswordAge = ConvertFrom-OADUCDirectoryInterval (& $text 'msDS-MinimumPasswordAge')
    $policy.MaxPasswordAge = ConvertFrom-OADUCDirectoryInterval (& $text 'msDS-MaximumPasswordAge')
    $policy.LockoutThreshold = [int](& $text 'msDS-LockoutThreshold')
    $policy.LockoutDuration = ConvertFrom-OADUCDirectoryInterval (& $text 'msDS-LockoutDuration')
    $policy.LockoutObservationWindow = ConvertFrom-OADUCDirectoryInterval (& $text 'msDS-LockoutObservationWindow')
    $policy.Description = & $text 'description'
    $policy.AppliesTo.AddRange([string[]]@(Get-OADUCLdapBinaryText -Entry $Entry -Name 'msDS-PSOAppliesTo' -All))
    $policy.Modified = ConvertFrom-OADUCGeneralizedTime (& $text 'whenChanged')
    if ($EffectiveRights) {
        $policy.CanEdit = @(Get-OADUCLdapBinaryText -Entry $Entry -Name 'allowedAttributesEffective' -All) -contains 'msDS-PasswordSettingsPrecedence'
    }
    $descriptor = @($Entry.Values['nTSecurityDescriptor'])
    if ($descriptor.Count -and $descriptor[0]) {
        $policy.ProtectedFromAccidentalDeletion = Test-OADUCDeletionProtection -Descriptor ([OADUCSecurityDescriptor]::Parse([byte[]]$descriptor[0]))
    }
    $policy
}

# The object is protected from accidental deletion: an explicit ACE denies Everyone to delete it.
function Test-OADUCDeletionProtection {
    [CmdletBinding()]
    [OutputType([bool])]
    param([Parameter(Mandatory)] [OADUCSecurityDescriptor]$Descriptor)

    foreach ($ace in @($Descriptor.Dacl)) {
        if ($ace.IsKnown() -and $ace.Type -eq [OADUCAce]::AccessDenied -and -not ($ace.Flags -band [OADUCAce]::Inherited) -and
            $ace.Sid -eq $script:OADUCEveryoneSid -and ($ace.Mask -band $script:OADUCDeleteMask) -eq $script:OADUCDeleteMask) { return $true }
    }
    $false
}

# Reads the PSOs and the password policy of the domain into the store.
function Read-OADUCDomainPasswordPolicy {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [OADUCLdapPasswordPolicyStore]$Store)

    $connection = New-OADUCDirectoryConnection -Directory $Store.Directory
    try {
        $domain = Invoke-OADUCLdapSearch -Connection $connection -SearchBase $Store.DomainDistinguishedName -Scope Base `
            -Attribute 'minPwdLength', 'pwdHistoryLength', 'pwdProperties', 'minPwdAge', 'maxPwdAge', 'lockoutThreshold', 'lockoutDuration', 'lockOutObservationWindow'
        if (-not $domain) { throw "The domain object $($Store.DomainDistinguishedName) cannot be read: the account has no access to the directory (anonymous bind?)." }
        $container = Invoke-OADUCLdapSearch -Connection $connection -SearchBase $Store.GetContainer() -Scope Base -Attribute 'cn' -AllowMissing
        # No Password Settings Container (a functional level below Windows Server 2008): no PSO.
        $entries = if ($container) {
            @(Invoke-OADUCLdapBinarySearch -Connection $connection -SearchBase $Store.GetContainer() -Scope OneLevel -Filter '(objectClass=msDS-PasswordSettings)' `
                    -Attribute (@('name', 'cn', 'objectGUID', 'whenChanged', 'allowedAttributesEffective', 'nTSecurityDescriptor') + $script:OADUCPasswordPolicyAttributes) -SecurityMasks Dacl)
        }
    } catch {
        Write-OADUCLogEntry -Level Error -Source 'LDAP' -Message "The password policies of $($Store.DomainName) cannot be read from $($Store.Server)." -ErrorRecord $_
        throw
    } finally {
        $connection.Dispose()
    }
    $Store.DomainPolicy = ConvertTo-OADUCDomainPasswordPolicy -Entry $domain
    $Store.Policies.Clear()
    foreach ($entry in @($entries)) { if ($entry) { $Store.Policies.Add((ConvertTo-OADUCPasswordPolicy -Entry $entry -EffectiveRights)) } }
    $Store.SortPolicies()
}

# A user or a group from a binary search entry.
function ConvertTo-OADUCPasswordAccount {
    [CmdletBinding()]
    [OutputType([OADUCPasswordAccount])]
    param([Parameter(Mandatory)] $Entry)

    $account = [OADUCPasswordAccount]::new()
    $account.DistinguishedName = $Entry.DistinguishedName
    $account.Name = Get-OADUCLdapBinaryText -Entry $Entry -Name 'name'
    if (-not $account.Name) { $account.Name = Get-OADUCLdapBinaryText -Entry $Entry -Name 'cn' }
    $account.SamAccountName = Get-OADUCLdapBinaryText -Entry $Entry -Name 'sAMAccountName'
    $classes = @(Get-OADUCLdapBinaryText -Entry $Entry -Name 'objectClass' -All)
    $account.Kind = if ($classes -contains 'group') { 'Group' } else { 'User' }
    if ($account.Kind -eq 'Group') { $account.SetGroupType([int](Get-OADUCLdapBinaryText -Entry $Entry -Name 'groupType')) }
    $sid = @($Entry.Values['objectSid'])
    if ($sid.Count -and $sid[0]) { $account.Sid = ConvertFrom-OADUCBinarySid -Bytes ([byte[]]$sid[0]) }
    $account.MemberOf = [string[]]@(Get-OADUCLdapBinaryText -Entry $Entry -Name 'memberOf' -All)
    $account
}

# The users and groups whose name, account name or display name starts with $Text, by name (200 at
# most); computers are left out: a PSO applies to users.
function Find-OADUCDomainPasswordAccount {
    [CmdletBinding()]
    [OutputType([OADUCPasswordAccount])]
    param(
        [Parameter(Mandatory)] $Connection,
        [Parameter(Mandatory)] [string]$DomainDistinguishedName,
        [AllowEmptyString()] [string]$Text
    )

    $value = ConvertTo-OADUCLdapFilterValue -Value "$Text".Trim()
    $filter = '(&(|(&(objectClass=user)(!(objectClass=computer)))(objectClass=group))(|(cn={0}*)(sAMAccountName={0}*)(displayName={0}*)))' -f $value
    @(Invoke-OADUCLdapBinarySearch -Connection $Connection -SearchBase $DomainDistinguishedName -Filter $filter `
            -Attribute 'name', 'cn', 'sAMAccountName', 'objectClass', 'objectSid', 'groupType' | Select-Object -First 200 |
            ForEach-Object { ConvertTo-OADUCPasswordAccount -Entry $_ }) | Sort-Object Name
}

# A user or a group with its groups (memberOf, and the primary group of a user); $null when the
# domain has none.
function Get-OADUCDomainPasswordAccount {
    [CmdletBinding()]
    [OutputType([OADUCPasswordAccount])]
    param(
        [Parameter(Mandatory)] $Connection,
        [Parameter(Mandatory)] [string]$DistinguishedName
    )

    $request = [System.DirectoryServices.Protocols.SearchRequest]::new($DistinguishedName, '(|(objectClass=user)(objectClass=group))', 'Base',
        'name', 'cn', 'sAMAccountName', 'objectClass', 'objectSid', 'groupType', 'memberOf', 'primaryGroupID')
    try {
        $response = $Connection.SendRequest($request)
    } catch {
        $base = $_.Exception.GetBaseException()
        if ($base.PSObject.Properties['Response'] -and "$($base.Response.ResultCode)" -eq 'NoSuchObject') { return $null }
        throw
    }
    if (-not $response.Entries.Count) { return $null }
    $source = $response.Entries[0]
    $values = @{}
    foreach ($name in $source.Attributes.AttributeNames) { $values[$name] = @($source.Attributes[$name].GetValues([byte[]])) }
    $account = ConvertTo-OADUCPasswordAccount -Entry ([pscustomobject]@{ DistinguishedName = $source.DistinguishedName; Values = $values })
    $rid = Get-OADUCLdapBinaryText -Entry ([pscustomobject]@{ Values = $values }) -Name 'primaryGroupID'
    if ($rid -and $account.Sid -match '^(S-1-5-21-\d+-\d+-\d+)-\d+$') {
        $domainSid = $Matches[1]
        $domainDN = (@($DistinguishedName -split '(?<!\\),' | Where-Object { $_ -match '^(?i)DC=' })) -join ','
        $sidFilter = ConvertTo-OADUCLdapBinaryFilter -Bytes ([OADUCSecurityDescriptor]::ConvertSidToBytes("$domainSid-$rid"))
        $primary = @(Invoke-OADUCLdapBinarySearch -Connection $Connection -SearchBase $domainDN -Filter "(objectSid=$sidFilter)" -Attribute 'cn') | Select-Object -First 1
        if ($primary) { $account.PrimaryGroup = $primary.DistinguishedName }
    }
    $account
}

# The PSO the domain controller applies to a user (msDS-ResultantPSO): its distinguished name, or
# '' when none applies (or the account may not read it).
function Get-OADUCDomainResultantPasswordPolicy {
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)] $Connection,
        [Parameter(Mandatory)] [string]$DistinguishedName
    )

    $entry = Invoke-OADUCLdapSearch -Connection $Connection -SearchBase $DistinguishedName -Scope Base -Attribute 'msDS-ResultantPSO' -AllowMissing
    if (-not $entry) { return '' }
    "$(Get-OADUCLdapValue $entry 'msDS-ResultantPSO')"
}

# Which PSOs concern a user or a group, and which one applies: one row per PSO (applied directly,
# or through which groups), by order of priority, and the password policy of the domain last.
# For a group: the PSOs its members get through it. The domain controller has the last word for a
# user (msDS-ResultantPSO), when it answers.
function Resolve-OADUCPasswordPolicy {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [OADUCPasswordPolicyStore]$Store,
        [Parameter(Mandatory)] [OADUCPasswordAccount]$Account
    )

    # The account with its groups (one found by a search has none).
    $read = $Store.GetAccount($Account.DistinguishedName)
    if ($read) { $Account = $read }

    # The groups of the account, nested ones included: by distinguished name, the group, the
    # chain of groups that leads to it, and whether that chain passes a PSO on (global security
    # groups all along).
    $groups = [ordered]@{}
    $queue = [System.Collections.Generic.Queue[object]]::new()
    $start = @($Account.MemberOf) + @(if ($Account.PrimaryGroup) { $Account.PrimaryGroup })
    $passes = $Account.Kind -eq 'User' -or $Store.PassesPasswordPolicy($Account)
    foreach ($dn in $start) { $queue.Enqueue(@{ Dn = $dn; Path = @(); Passes = $passes }) }
    while ($queue.Count) {
        $item = $queue.Dequeue()
        if ($groups.Contains($item.Dn.ToLowerInvariant())) { continue }
        $group = $Store.GetAccount($item.Dn)
        if (-not $group -or $group.Kind -ne 'Group') { continue }
        $path = @($item.Path) + $group.Name
        $groupPasses = $item.Passes -and $Store.PassesPasswordPolicy($group)
        $groups[$item.Dn.ToLowerInvariant()] = [pscustomobject]@{ Group = $group; Path = $path; Passes = $groupPasses }
        foreach ($parent in @($group.MemberOf)) { $queue.Enqueue(@{ Dn = $parent; Path = $path; Passes = $groupPasses }) }
    }

    $rows = foreach ($policy in $Store.Policies) {
        $direct = $policy.AppliesDirectlyTo($Account.DistinguishedName)
        $through = @($groups.Values | Where-Object { $policy.AppliesDirectlyTo($_.Group.DistinguishedName) })
        if (-not $direct -and -not $through.Count) { continue }
        # For a group, a PSO applied to it reaches its members as one applied to any of their groups.
        $directCounts = $direct -and $Account.Kind -eq 'User'
        $groupCounts = $direct -and $Account.Kind -eq 'Group' -and $Store.PassesPasswordPolicy($Account)
        [pscustomobject]@{
            Policy = $policy
            Direct = $direct
            # Through a global security group (a group of groups of them) only
            ThroughGroups = [string[]]@($through | Where-Object Passes | ForEach-Object { $_.Path -join ' > ' })
            IgnoredGroups = [string[]]@($through | Where-Object { -not $_.Passes } | ForEach-Object { $_.Path -join ' > ' })
            # The group itself, applied directly, when it passes no PSO on
            IgnoredSelf = $direct -and $Account.Kind -eq 'Group' -and -not $groupCounts
            Counts = $directCounts -or $groupCounts -or @($through | Where-Object Passes).Count
            DirectCounts = $directCounts
        }
    }
    $rows = @($rows)
    $directRows = @($rows | Where-Object DirectCounts)
    $candidates = if ($directRows.Count) { $directRows } else { @($rows | Where-Object Counts) }
    $computed = $null
    foreach ($row in $candidates) { if (-not $computed -or [OADUCPasswordPolicy]::Compare($row.Policy, $computed) -lt 0) { $computed = $row.Policy } }

    # The domain controller's answer, for a user.
    $server = $Store.GetServerResultant($Account)
    $applied = $computed
    $source = 'Computed'
    if ($null -ne $server) {
        $source = 'DomainController'
        $applied = if ($server) { $Store.Policies | Where-Object { [string]::Equals($_.DistinguishedName, $server, [System.StringComparison]::OrdinalIgnoreCase) } | Select-Object -First 1 }
        if ($server -and -not $applied) {
            # A PSO the account may not read: its name only.
            $applied = [OADUCPasswordPolicy]::new()
            $applied.Name = (($server -split '(?<!\\),')[0] -replace '^(?i)CN=', '') -replace '\\(.)', '$1'
            $applied.DistinguishedName = $server
            $applied.CanEdit = $false
        }
    }

    $order = 0
    $candidateRows = foreach ($row in @($rows | Sort-Object { $_.Policy.Precedence }, { $_.Policy.Id })) {
        $order++
        $isApplied = $applied -and [object]::ReferenceEquals($row.Policy, $applied)
        $status = if ($isApplied) { 'Applied' }
            elseif (-not $row.Counts) { 'GroupIgnored' }
            elseif ($directRows.Count -and -not $row.DirectCounts) { 'DirectWins' }
            else { 'LowerPriority' }
        $through = @(if ($row.Direct) { 'Direct' }) + @($row.ThroughGroups) + @($row.IgnoredGroups)
        [pscustomobject]@{
            PSTypeName = 'OADUC.PasswordPolicyCandidate'
            Order = $order
            Name = $row.Policy.Name
            Precedence = $row.Policy.Precedence
            AppliesThrough = [string[]]$through
            Status = $status
            # The groups it is applied to that pass no PSO on (the group itself included)
            IgnoredGroups = [string[]]@(@(if ($row.IgnoredSelf) { $Account.Name }) + @($row.IgnoredGroups))
            Reason = switch ($status) {
                'Applied' { 'Applies.' }
                'GroupIgnored' { "Not applied: $(@(@(if ($row.IgnoredSelf) { $Account.Name }) + @($row.IgnoredGroups)) -join ', ') passes no PSO on ($(if ($Store.GroupRule -eq 'Security') { 'Samba AD: only the security groups that are not built-in do' } else { 'only global security groups do' }))." }
                'DirectWins' { 'Not applied: a PSO applies directly to the account.' }
                default { "Not applied: $($applied.Name) comes first (lower precedence, or the same and a smaller GUID)." }
            }
            Policy = $row.Policy
        }
    }
    $domainRow = [pscustomobject]@{
        PSTypeName = 'OADUC.PasswordPolicyCandidate'
        Order = $order + 1
        Name = $Store.DomainPolicy.Name
        Precedence = $null
        AppliesThrough = [string[]]@('Domain')
        Status = if ($applied) { 'LowerPriority' } else { 'Applied' }
        IgnoredGroups = [string[]]@()
        Reason = if ($applied) { "Not applied: $($applied.Name) applies." } else { 'Applies: no PSO applies to the account.' }
        Policy = $Store.DomainPolicy
    }

    [pscustomobject]@{
        PSTypeName = 'OADUC.ResultantPasswordPolicy'
        Identity = $Account.Name
        SamAccountName = $Account.SamAccountName
        DistinguishedName = $Account.DistinguishedName
        Kind = $Account.Kind
        AppliedPolicy = if ($applied) { $applied.Name } else { $Store.DomainPolicy.Name }
        Source = $source
        # The domain controller does not apply the PSO this computation finds
        Differs = $source -eq 'DomainController' -and -not [object]::ReferenceEquals($applied, $computed) -and
            -not ($applied -and $computed -and $applied.DistinguishedName -eq $computed.DistinguishedName)
        ComputedPolicy = if ($computed) { $computed.Name } else { $Store.DomainPolicy.Name }
        # The settings that apply; $null for a PSO the account may not read
        Settings = if (-not $applied) { $Store.DomainPolicy } elseif ($Store.Policies.Contains($applied)) { $applied } else { $null }
        Candidates = @(@($candidateRows) + $domainRow)
        Groups = @($groups.Values | ForEach-Object { [pscustomobject]@{ Name = $_.Group.Name; Path = $_.Path -join ' > '; Scope = $_.Group.GroupScope; Security = $_.Group.IsSecurityGroup; PassesPolicy = $_.Passes } })
    }
}

# The password policies of the domain of a directory, read once (-Force: again): from its domain
# controller, or in memory from its users and groups and the policies of its JSON description.
function Get-OADUCPasswordPolicyStore {
    [CmdletBinding()]
    [OutputType([OADUCPasswordPolicyStore])]
    param(
        [Parameter(Mandatory)] [OADUCDirectory]$Directory,
        [switch]$Force
    )

    if (-not $Force -and $Directory.PasswordPolicyStore) { return $Directory.PasswordPolicyStore }
    $store = if ($Directory -is [OADUCLdapDirectory]) {
        $read = [OADUCLdapPasswordPolicyStore]::new($Directory)
        $read.Refresh()
        $read
    } else {
        New-OADUCMemoryPasswordPolicyStore -Directory $Directory
    }
    $Directory.PasswordPolicyStore = $store
    $store
}

# The settings of a policy of a JSON description (minPasswordLength, maxPasswordAgeDays...).
function Set-OADUCMemoryPasswordPolicySetting {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [OADUCPasswordPolicy]$Policy,
        [Parameter(Mandatory)] [System.Collections.IDictionary]$Values
    )

    $number = { param($Name, $Default) if ($Values.Contains($Name)) { $Values[$Name] } else { $Default } }
    $Policy.MinPasswordLength = [int](& $number 'minPasswordLength' $Policy.MinPasswordLength)
    $Policy.PasswordHistoryCount = [int](& $number 'passwordHistoryCount' $Policy.PasswordHistoryCount)
    $Policy.ComplexityEnabled = [bool](& $number 'complexityEnabled' $Policy.ComplexityEnabled)
    $Policy.ReversibleEncryptionEnabled = [bool](& $number 'reversibleEncryptionEnabled' $Policy.ReversibleEncryptionEnabled)
    $Policy.MinPasswordAge = [TimeSpan]::FromDays([double](& $number 'minPasswordAgeDays' $Policy.MinPasswordAge.TotalDays))
    $Policy.MaxPasswordAge = [TimeSpan]::FromDays([double](& $number 'maxPasswordAgeDays' $Policy.MaxPasswordAge.TotalDays))
    $Policy.LockoutThreshold = [int](& $number 'lockoutThreshold' $Policy.LockoutThreshold)
    $Policy.LockoutDuration = [TimeSpan]::FromMinutes([double](& $number 'lockoutDurationMinutes' $Policy.LockoutDuration.TotalMinutes))
    $Policy.LockoutObservationWindow = [TimeSpan]::FromMinutes([double](& $number 'lockoutObservationWindowMinutes' $Policy.LockoutObservationWindow.TotalMinutes))
}

# The password policies of a directory in memory: its users and groups (the primary group of a user
# by its SID), the password policy and the PSOs of its JSON description (Import-OADUCDirectory:
# passwordPolicy, passwordPolicies, each applied to accounts by their account name or DN).
function New-OADUCMemoryPasswordPolicyStore {
    [CmdletBinding()]
    [OutputType([OADUCPasswordPolicyStore])]
    param([Parameter(Mandatory)] [OADUCDirectory]$Directory)

    $store = [OADUCPasswordPolicyStore]::new($Directory.DomainName)
    $store.DomainDistinguishedName = $Directory.Domain.DistinguishedName
    $store.DomainPolicy.DistinguishedName = $Directory.Domain.DistinguishedName
    $store.Source = $Directory.Source
    $store.Account = $Directory.Account
    $bySam = @{}
    foreach ($list in @(if ($Directory.MemoryObjects) { $Directory.MemoryObjects.Values })) {
        foreach ($object in $list) {
            if ($object -isnot [OADUCUser] -and $object -isnot [OADUCGroup]) { continue }
            $account = [OADUCPasswordAccount]::new()
            $account.Name = $object.Name
            $account.SamAccountName = $object.SamAccountName
            $account.DistinguishedName = $object.DistinguishedName
            $account.Sid = $object.ObjectSid
            $account.MemberOf = [string[]]@($object.MemberOf)
            if ($object -is [OADUCGroup]) {
                $account.Kind = 'Group'
                $account.SetGroupType($object.GroupType)
            } else {
                $account.Kind = 'User'
                if ($object.PrimaryGroupId -and $object.ObjectSid -match '^(S-1-5-21-\d+-\d+-\d+)-\d+$') {
                    $account.PrimaryGroup = $Directory.FindDistinguishedNameBySid("$($Matches[1])-$($object.PrimaryGroupId)")
                }
            }
            $store.Accounts[$account.DistinguishedName] = $account
            if ($account.SamAccountName) { $bySam[$account.SamAccountName] = $account.DistinguishedName }
        }
    }
    $data = $Directory.PasswordPolicyData
    if (-not $data) { return $store }
    if ($data.Domain) { Set-OADUCMemoryPasswordPolicySetting -Policy $store.DomainPolicy -Values $data.Domain }
    foreach ($item in @($data.Policies | Where-Object { $_ })) {
        $policy = [OADUCPasswordPolicy]::NewDefault()
        $policy.Name = "$($item.name)"
        $policy.Id = if ($item.id) { [guid]"$($item.id)" } else { [guid]::new([System.Security.Cryptography.MD5]::HashData([System.Text.Encoding]::UTF8.GetBytes($policy.Name))) }
        $policy.Precedence = [int]$item.precedence
        Set-OADUCMemoryPasswordPolicySetting -Policy $policy -Values $item
        $policy.Description = "$($item.description)"
        $policy.ProtectedFromAccidentalDeletion = [bool]$item.protectedFromAccidentalDeletion
        $policy.DistinguishedName = 'CN={0},{1}' -f [OADUCDirectory]::EscapeRdnValue($policy.Name), $store.GetContainer()
        foreach ($subject in @($item.appliesTo | Where-Object { $_ })) {
            if ("$subject" -match '=') { $policy.AppliesTo.Add("$subject"); continue }
            if (-not $bySam.ContainsKey("$subject")) { throw "The password policy '$($policy.Name)' of $($Directory.DomainName) applies to an unknown account: $subject." }
            $policy.AppliesTo.Add($bySam["$subject"])
        }
        $store.Policies.Add($policy)
    }
    $store.SortPolicies()
    $store
}

# What the commands return of a PSO, or of the password policy of the domain.
function ConvertTo-OADUCPasswordPolicyOutput {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [OADUCPasswordPolicy]$Policy,
        [Parameter(Mandatory)] [OADUCPasswordPolicyStore]$Store
    )

    $output = [ordered]@{
        PSTypeName = if ($Policy.IsDefault) { 'OADUC.DefaultPasswordPolicy' } else { 'OADUC.FineGrainedPasswordPolicy' }
        Name = $Policy.Name
    }
    if (-not $Policy.IsDefault) { $output.Precedence = $Policy.Precedence }
    $output.MinPasswordLength = $Policy.MinPasswordLength
    $output.PasswordHistoryCount = $Policy.PasswordHistoryCount
    $output.ComplexityEnabled = $Policy.ComplexityEnabled
    $output.ReversibleEncryptionEnabled = $Policy.ReversibleEncryptionEnabled
    $output.MinPasswordAge = $Policy.MinPasswordAge
    # Zero: never
    $output.MaxPasswordAge = $Policy.MaxPasswordAge
    $output.LockoutThreshold = $Policy.LockoutThreshold
    # Zero: until an administrator unlocks the account
    $output.LockoutDuration = $Policy.LockoutDuration
    $output.LockoutObservationWindow = $Policy.LockoutObservationWindow
    if (-not $Policy.IsDefault) {
        $output.Description = $Policy.Description
        $output.ProtectedFromAccidentalDeletion = $Policy.ProtectedFromAccidentalDeletion
        $output.AppliesTo = [string[]]@($Policy.AppliesTo)
        $output.Id = $Policy.Id
    }
    $output.DistinguishedName = $Policy.DistinguishedName
    $output.Domain = $Store.DomainName
    [pscustomobject]$output
}
