<#
    The delegation of control of a container, as the Delegation of Control Wizard of Active
    Directory Users and Computers: common tasks given to users or groups, each one the entries it
    sets on the container (those of the wizard of Windows, delegwiz.inf), and the tasks of LAPS
    (those Set-LapsADReadPasswordPermission, Set-LapsADResetPasswordPermission and
    Set-LapsADComputerSelfPermission of Windows Server 2025 give, checked on a Windows domain, and
    their equivalents for legacy LAPS), and the tasks of the DNS, delegated on a zone (its records,
    the zone itself) or on the container of the zones of a partition (CN=MicrosoftDNS: the zones made
    there). The names of the classes, attributes and rights are
    found in the schema of the forest; an entry for an attribute of LAPS the schema does not have is
    left out. Which tasks a container delegates, and to whom, is read back from its entries: a task
    whose entries are all there is granted, one with some of them is partial.
#>

# The tasks: their text, the entries they set ({ rights, objectType, appliesTo,
# inheritedObjectType }; principal SELF for the computers themselves; optional: left out when the
# schema has not its attribute), whether they are of LAPS, and where they are delegated (Target:
# Directory, the containers of the domain, by default; DnsZone, a zone; DnsServer, CN=MicrosoftDNS).
# The passwords a reader of LAPS reads (read and control access), the attributes of their
# expiration, the version of the current password (Windows Server 2025), the property set of the
# encrypted passwords a computer writes (ms-LAPS-Encrypted-Password-Attributes, the encrypted
# passwords and those of DSRM, and their history).
$script:OADUCLapsReadNames = @('msLAPS-Password', 'msLAPS-EncryptedPassword', 'msLAPS-EncryptedPasswordHistory', 'ms-Mcs-AdmPwd')
$script:OADUCLapsExpirationNames = @('msLAPS-PasswordExpirationTime', 'ms-Mcs-AdmPwdExpirationTime')
$script:OADUCLapsVersionName = 'msLAPS-CurrentPasswordVersion'
$script:OADUCLapsEncryptedSet = 'ms-LAPS-Encrypted-Password-Attributes'
$script:OADUCLapsEncryptedSetGuid = 'f3531ec6-6330-4f8e-8d39-7a671fbac605'
$script:OADUCDelegationTask = [ordered]@{
    ManageUsers = @{ Text = 'Create, delete, and manage user accounts'; Permissions = @(
            @{ rights = 'CreateChild', 'DeleteChild'; objectType = 'user'; appliesTo = 'ThisAndDescendants' }
            @{ rights = 'GenericAll'; appliesTo = 'Descendants'; inheritedObjectType = 'user' }) }
    ResetUserPasswords = @{ Text = 'Reset user passwords and force password change at next logon'; Permissions = @(
            @{ rights = 'ControlAccess'; objectType = 'Reset Password'; appliesTo = 'Descendants'; inheritedObjectType = 'user' }
            @{ rights = 'ReadProperty', 'WriteProperty'; objectType = 'pwdLastSet'; appliesTo = 'Descendants'; inheritedObjectType = 'user' }) }
    UnlockUsers = @{ Text = 'Unlock user accounts'; Permissions = @(
            @{ rights = 'ReadProperty', 'WriteProperty'; objectType = 'lockoutTime'; appliesTo = 'Descendants'; inheritedObjectType = 'user' }) }
    ReadUsers = @{ Text = 'Read all user information'; Permissions = @(
            @{ rights = 'ReadProperty'; appliesTo = 'Descendants'; inheritedObjectType = 'user' }) }
    ManageGroups = @{ Text = 'Create, delete and manage groups'; Permissions = @(
            @{ rights = 'CreateChild', 'DeleteChild'; objectType = 'group'; appliesTo = 'ThisAndDescendants' }
            @{ rights = 'GenericAll'; appliesTo = 'Descendants'; inheritedObjectType = 'group' }) }
    ModifyGroupMembership = @{ Text = 'Modify the membership of a group'; Permissions = @(
            @{ rights = 'ReadProperty', 'WriteProperty'; objectType = 'member'; appliesTo = 'Descendants'; inheritedObjectType = 'group' }) }
    ManageComputers = @{ Text = 'Create, delete, and manage computer accounts'; Permissions = @(
            @{ rights = 'CreateChild', 'DeleteChild'; objectType = 'computer'; appliesTo = 'ThisAndDescendants' }
            @{ rights = 'GenericAll'; appliesTo = 'Descendants'; inheritedObjectType = 'computer' }) }
    ManageGroupPolicyLinks = @{ Text = 'Manage Group Policy links'; Permissions = @(
            @{ rights = 'ReadProperty', 'WriteProperty'; objectType = 'gPLink'; appliesTo = 'ThisAndDescendants' }
            @{ rights = 'ReadProperty', 'WriteProperty'; objectType = 'gPOptions'; appliesTo = 'ThisAndDescendants' }) }
    RsopPlanning = @{ Text = 'Generate Resultant Set of Policy (Planning)'; Permissions = @(
            @{ rights = 'ControlAccess'; objectType = 'Generate Resultant Set of Policy (Planning)'; appliesTo = 'ThisAndDescendants' }) }
    RsopLogging = @{ Text = 'Generate Resultant Set of Policy (Logging)'; Permissions = @(
            @{ rights = 'ControlAccess'; objectType = 'Generate Resultant Set of Policy (Logging)'; appliesTo = 'ThisAndDescendants' }) }
    ManageInetOrgPersons = @{ Text = 'Create, delete, and manage inetOrgPerson accounts'; Permissions = @(
            @{ rights = 'CreateChild', 'DeleteChild'; objectType = 'inetOrgPerson'; appliesTo = 'ThisAndDescendants' }
            @{ rights = 'GenericAll'; appliesTo = 'Descendants'; inheritedObjectType = 'inetOrgPerson' }) }
    ResetInetOrgPersonPasswords = @{ Text = 'Reset inetOrgPerson passwords and force password change at next logon'; Permissions = @(
            @{ rights = 'ControlAccess'; objectType = 'Reset Password'; appliesTo = 'Descendants'; inheritedObjectType = 'inetOrgPerson' }
            @{ rights = 'ReadProperty', 'WriteProperty'; objectType = 'pwdLastSet'; appliesTo = 'Descendants'; inheritedObjectType = 'inetOrgPerson' }) }
    ReadInetOrgPersons = @{ Text = 'Read all inetOrgPerson information'; Permissions = @(
            @{ rights = 'ReadProperty'; appliesTo = 'Descendants'; inheritedObjectType = 'inetOrgPerson' }) }
    ReadLapsPasswords = @{ Text = 'Read the LAPS passwords of the computers'; Laps = $true; Permissions = @(
            foreach ($name in $script:OADUCLapsReadNames) { @{ rights = 'ReadProperty', 'ControlAccess'; objectType = $name; appliesTo = 'Descendants'; inheritedObjectType = 'computer'; optional = $true } }
            @{ rights = 'ReadProperty'; objectType = $script:OADUCLapsVersionName; appliesTo = 'Descendants'; inheritedObjectType = 'computer'; optional = $true }) }
    ExpireLapsPasswords = @{ Text = 'Expire the LAPS passwords of the computers'; Laps = $true; Permissions = @(
            foreach ($name in $script:OADUCLapsExpirationNames) { @{ rights = 'ReadProperty', 'WriteProperty'; objectType = $name; appliesTo = 'Descendants'; inheritedObjectType = 'computer'; optional = $true } }) }
    LapsComputerSelf = @{ Text = 'Let the computers write their own LAPS password (SELF)'; Laps = $true; Self = $true; Permissions = @(
            foreach ($name in $script:OADUCLapsExpirationNames) { @{ principal = 'NT AUTHORITY\SELF'; rights = 'ReadProperty', 'WriteProperty'; objectType = $name; appliesTo = 'Descendants'; inheritedObjectType = 'computer'; optional = $true } }
            foreach ($name in 'msLAPS-Password', 'ms-Mcs-AdmPwd') { @{ principal = 'NT AUTHORITY\SELF'; rights = 'WriteProperty'; objectType = $name; appliesTo = 'Descendants'; inheritedObjectType = 'computer'; optional = $true } }
            @{ principal = 'NT AUTHORITY\SELF'; rights = 'ReadProperty', 'WriteProperty', 'ControlAccess'; objectType = $script:OADUCLapsEncryptedSet; appliesTo = 'Descendants'; inheritedObjectType = 'computer'; optional = $true }) }
    ManageDnsRecords = @{ Text = 'Create, delete, and manage the records of the DNS zone'; Target = 'DnsZone'; Permissions = @(
            @{ rights = 'CreateChild', 'DeleteChild'; objectType = 'dnsNode'; appliesTo = 'ThisAndDescendants' }
            @{ rights = 'GenericAll'; appliesTo = 'Descendants'; inheritedObjectType = 'dnsNode' }) }
    ManageDnsZone = @{ Text = 'Manage the DNS zone: its properties and its records'; Target = 'DnsZone'; Permissions = @(
            @{ rights = 'GenericRead', 'GenericWrite', 'CreateChild', 'DeleteChild', 'Delete'; appliesTo = 'ThisAndDescendants' }) }
    ManageDnsZones = @{ Text = 'Create, delete, and manage DNS zones'; Target = 'DnsServer'; Permissions = @(
            @{ rights = 'CreateChild', 'DeleteChild'; objectType = 'dnsZone'; appliesTo = 'ThisAndDescendants' }
            @{ rights = 'GenericAll'; appliesTo = 'Descendants'; inheritedObjectType = 'dnsZone' }
            @{ rights = 'GenericAll'; appliesTo = 'Descendants'; inheritedObjectType = 'dnsNode' }) }
}

# Where a task is delegated: a zone of the DNS (DnsZone), the container of the zones of a partition
# (DnsServer, CN=MicrosoftDNS), else a container of the domain (Directory).
function Get-OADUCDelegationTarget {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [string]$DistinguishedName)

    if ($DistinguishedName -match '^DC=[^,]+,CN=MicrosoftDNS,(DC=(DomainDnsZones|ForestDnsZones)|CN=System),DC=') { return 'DnsZone' }
    if ($DistinguishedName -match '^CN=MicrosoftDNS,(DC=(DomainDnsZones|ForestDnsZones)|CN=System),DC=') { return 'DnsServer' }
    'Directory'
}

# The target of a task: Directory unless it says otherwise.
function Get-OADUCDelegationTaskTarget {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [string]$Task)

    $target = $script:OADUCDelegationTask[$Task].Target
    if ($target) { $target } else { 'Directory' }
}

# Why a task is not delegated on an item: a task of the DNS on a container of the domain, or the
# other way round.
function Assert-OADUCDelegationTaskTarget {
    [CmdletBinding()]
    param([Parameter(Mandatory)] [string]$Task, [Parameter(Mandatory)] [object]$Item)

    $wanted = Get-OADUCDelegationTaskTarget -Task $Task
    if ($wanted -eq (Get-OADUCDelegationTarget -DistinguishedName $Item.DistinguishedName)) { return }
    $where = switch ($wanted) {
        'DnsZone' { 'a DNS zone' }
        'DnsServer' { 'the container of the DNS zones of a partition (CN=MicrosoftDNS)' }
        default { 'an organizational unit, a container or the domain' }
    }
    throw "The task '$(Get-OADUCText $script:OADUCDelegationTask[$Task].Text)' is delegated on $where, not on $($Item.Name)."
}

# The names of a directory in memory: those it knows, and those of the attributes of the LAPS its
# description gives (Windows, Legacy), with GUIDs of their own: a domain controller gives the GUIDs
# of its schema.
function Get-OADUCMemorySchemaGuid {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([Parameter(Mandatory)] [OADUCDirectory]$Directory)

    $entries = [System.Collections.Generic.List[object]]::new()
    foreach ($line in $script:OADUCSchemaGuidTable) { $entries.Add($line) }
    $laps = @($Directory.GetLapsSchema())
    $names = @($script:OADUCLapsSecretAttribute) + @($script:OADUCLapsExpirationNames) + @($script:OADUCLapsVersionName) | Select-Object -Unique
    foreach ($name in $names) {
        $kind = if ($name -like 'ms-Mcs-*') { 'Legacy' } else { 'Windows' }
        if ($laps -notcontains $kind) { continue }
        $guid = [guid]::new([System.Security.Cryptography.MD5]::HashData([System.Text.Encoding]::UTF8.GetBytes("oaduc memory attribute $name")))
        $entries.Add("$guid|Attribute|$name")
    }
    # The property set of the encrypted passwords: its GUID is the same in every forest.
    if ($laps -contains 'Windows') { $entries.Add("$($script:OADUCLapsEncryptedSetGuid)|PropertySet|$($script:OADUCLapsEncryptedSet)") }
    New-OADUCSchemaGuidName -Entry $entries.ToArray()
}

# The tasks of the delegation, as Get-OADUCDelegationTask gives them: their name, their text in the
# language of the interface, whether they are of LAPS.
function Get-OADUCDelegationTaskList {
    [CmdletBinding()]
    [OutputType([OADUCDelegationTask])]
    param()

    foreach ($name in $script:OADUCDelegationTask.Keys) {
        $task = $script:OADUCDelegationTask[$name]
        [OADUCDelegationTask]@{ Name = $name; Text = Get-OADUCText $task.Text; IsLaps = [bool]$task.Laps; ForSelf = [bool]$task.Self; Target = Get-OADUCDelegationTaskTarget -Task $name }
    }
}

# The entries a task sets for an account (its SID; SELF for a task of the computers themselves): an
# entry for an attribute the schema does not have left out; an error when none is left (a task of
# LAPS for a schema without LAPS).
function Get-OADUCDelegationAce {
    [CmdletBinding()]
    [OutputType([OADUCAce])]
    param(
        [Parameter(Mandatory)] [OADUCDirectory]$Directory,
        [Parameter(Mandatory)] [string]$Task,
        [AllowEmptyString()] [string]$Sid
    )

    $definition = $script:OADUCDelegationTask[$Task]
    if (-not $definition) { throw "'$Task' is not a task of the delegation: $($script:OADUCDelegationTask.Keys -join ', ')." }
    $aces = foreach ($permission in $definition.Permissions) {
        $described = @{} + $permission
        if (-not $described.principal) { $described.principal = $Sid }
        try { ConvertTo-OADUCAce -Directory $Directory -Permission $described }
        catch { if (-not $permission.optional) { throw } ; Write-Verbose "Left out of the task ${Task}: $($_.Exception.GetBaseException().Message)" }
    }
    if (-not @($aces).Count) {
        if ($definition.Laps) { throw "The schema of the forest of $($Directory.DomainName) has no LAPS: the task '$(Get-OADUCText $definition.Text)' gives nothing." }
        throw "The task '$(Get-OADUCText $definition.Text)' gives nothing in $($Directory.DomainName)."
    }
    @($aces)
}

# The SID the entries of a task or a role are made for once (the NULL SID), then given to each
# account: making them is the costly part (the names of the schema), the same for every account.
$script:OADUCTemplateSid = 'S-1-0-0'

# The entries of each task (Get-OADUCDelegationAce) made once for the directory, for the NULL SID;
# a task the forest cannot give (LAPS without its schema) has none.
function Get-OADUCDelegationTemplate {
    [CmdletBinding()]
    [OutputType([System.Collections.Specialized.OrderedDictionary])]
    param([Parameter(Mandatory)] [OADUCDirectory]$Directory)

    $templates = [ordered]@{}
    foreach ($task in $script:OADUCDelegationTask.Keys) {
        $templates[$task] = [OADUCAce[]]@(try { Get-OADUCDelegationAce -Directory $Directory -Task $task -Sid $script:OADUCTemplateSid } catch { Write-Verbose "The task $task gives nothing: $($_.Exception.Message)" })
    }
    $templates
}

# Entries made for the NULL SID, for an account: the others (SELF) as they are.
function Copy-OADUCAceForSid {
    [CmdletBinding()]
    [OutputType([OADUCAce])]
    param([Parameter(Mandatory)] [AllowEmptyCollection()] [OADUCAce[]]$Ace, [Parameter(Mandatory)] [string]$Sid)

    foreach ($each in $Ace) {
        if ($each.Sid -ne $script:OADUCTemplateSid) { $each; continue }
        $copy = [OADUCAce]::new($each.Type, $each.Flags, $each.Mask, $Sid, $each.ObjectType)
        $copy.InheritedObjectType = $each.InheritedObjectType
        $copy
    }
}

# The names of SIDs, those not known yet read once and kept in $Cache (a report of many
# containers); without it, read.
function Resolve-OADUCSidNameCache {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([Parameter(Mandatory)] [OADUCDirectory]$Directory, [Parameter(Mandatory)] [AllowEmptyCollection()] [string[]]$Sid, [hashtable]$Cache)

    if ($null -eq $Cache) { return $Directory.ResolveSidNames($Sid) }
    $missing = [string[]]@($Sid | Where-Object { $_ -and -not $Cache.ContainsKey($_) } | Select-Object -Unique)
    if ($missing.Count) {
        $found = $Directory.ResolveSidNames($missing)
        foreach ($each in $missing) { $Cache[$each] = $found[$each] }
    }
    $Cache
}

# The tasks a container delegates, read from its own entries: for each account they are set for,
# each task whose entries are all there (Granted) or some of them (Partial).
function Find-OADUCDelegation {
    [CmdletBinding()]
    [OutputType([OADUCDelegation])]
    param(
        [Parameter(Mandatory)] [OADUCDirectory]$Directory,
        [Parameter(Mandatory)] [string]$DistinguishedName,
        # Its security descriptor, already read (Get-OADUCDescriptorMap)
        [object]$Descriptor,
        # The entries of the tasks, made once (Get-OADUCDelegationTemplate)
        [System.Collections.IDictionary]$TaskTemplate,
        # The names of the SIDs already read
        [hashtable]$NameCache
    )

    $descriptor = if ($Descriptor) { $Descriptor } else { $Directory.ReadSecurityDescriptor($DistinguishedName) }
    $templates = if ($TaskTemplate) { $TaskTemplate } else { Get-OADUCDelegationTemplate -Directory $Directory }
    $own = @($descriptor.Dacl | Where-Object { $_.IsKnown() -and -not ($_.Flags -band [OADUCAce]::Inherited) })
    # The tasks delegated where it is: those of the DNS on a zone or CN=MicrosoftDNS, the others on the domain.
    $target = Get-OADUCDelegationTarget -DistinguishedName $DistinguishedName
    $sids = @($own | Where-Object { -not $_.IsDeny() } | ForEach-Object Sid | Select-Object -Unique)
    $found = @(foreach ($sid in $sids) {
            $mine = @($own | Where-Object Sid -EQ $sid)
            foreach ($task in $templates.Keys) {
                # A task of the computers themselves is for SELF only.
                if ([bool]$script:OADUCDelegationTask[$task].Self -ne ($sid -eq 'S-1-5-10')) { continue }
                if ((Get-OADUCDelegationTaskTarget -Task $task) -ne $target) { continue }
                $needed = @(Copy-OADUCAceForSid -Ace $templates[$task] -Sid $sid)
                if (-not $needed.Count) { continue }
                $present = @($needed | Where-Object { $wanted = $_; @($mine | Where-Object { Test-OADUCSameAce -Left $_ -Right $wanted }).Count })
                if ($present.Count) { @{ Sid = $sid; Task = $task; Present = $present.Count; Needed = $needed.Count } }
            }
        })
    if (-not $found.Count) { return }
    $names = Resolve-OADUCSidNameCache -Directory $Directory -Sid ([string[]]@($found | ForEach-Object { $_.Sid })) -Cache $NameCache
    foreach ($each in $found) {
        [OADUCDelegation]@{
            DistinguishedName = $DistinguishedName; Principal = $(if ($names[$each.Sid]) { $names[$each.Sid] } else { $each.Sid }); Sid = $each.Sid; Task = $each.Task
            Text = Get-OADUCText $script:OADUCDelegationTask[$each.Task].Text; State = $(if ($each.Present -eq $each.Needed) { 'Granted' } else { 'Partial' }); Missing = $each.Needed - $each.Present
        }
    }
}

# The container the control of is delegated: an organizational unit, a container or the domain, as
# the Delegation of Control Wizard of Active Directory Users and Computers offers it (not the
# builtin domain, not an object); or a zone of the DNS, or CN=MicrosoftDNS of a partition.
function Resolve-OADUCDelegationContainer {
    [CmdletBinding()]
    [OutputType([object])]
    param([Parameter(Mandatory)] [OADUCDirectory]$Directory, [Parameter(Mandatory)] [string]$Identity)

    $item = $Directory.FindObject($Identity)
    if ((Get-OADUCDelegationTarget -DistinguishedName $item.DistinguishedName) -ne 'Directory') { return $item }
    if ($item -isnot [OADUCContainer] -or $item.Kind -eq [OADUCContainerKind]::Builtin) {
        throw "The control of $($item.Name) cannot be delegated: only that of an organizational unit, a container or the domain."
    }
    $item
}
