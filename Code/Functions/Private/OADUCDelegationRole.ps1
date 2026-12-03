<#
    The roles of the delegation of control: what a helpdesk, a team or a service is given on the
    containers it manages, under a name, defined once for the domain in its configuration
    (Delegation.Roles of SYSVOL\<domain>\OADUC\Configuration.psd1, for every console): tasks of the
    Delegation of Control Wizard (Get-OADUCDelegationTask) and permissions of their own. A role is
    granted to an account on a container as its tasks are (Grant-OADUCDelegation -Role); which roles
    the containers give, and to whom, is read back from their entries: a role whose entries are all
    there is granted, one with some of them is partial (the drift from the role).
#>

# Why the roles of a configuration are wrong: their messages.
function Test-OADUCDelegationRoleData {
    [CmdletBinding()]
    [OutputType([string])]
    param([AllowEmptyCollection()] [AllowNull()] [object[]]$Role = @())

    $names = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    foreach ($each in @($Role | Where-Object { $null -ne $_ })) {
        if ($each -isnot [System.Collections.IDictionary]) { 'Delegation.Roles holds a table for each role (@{ Name = ...; Tasks = @(...) }).'; continue }
        $name = "$($each['Name'])".Trim()
        if (-not $name) { 'A role of Delegation.Roles has no Name.'; continue }
        if (-not $names.Add($name)) { "The role '$name' of Delegation.Roles is there twice." }
        $tasks = @($each['Tasks'] | Where-Object { $_ })
        $permissions = @($each['Permissions'] | Where-Object { $_ })
        if (-not $tasks.Count -and -not $permissions.Count) { "The role '$name' has no task nor permission." }
        foreach ($task in $tasks) {
            $known = @($script:OADUCDelegationTask.Keys | Where-Object { (Get-OADUCDelegationTaskTarget -Task $_) -eq 'Directory' })
            if ($known -notcontains "$task") { "The role '$name' has the task '$task': $($known -join ', ')." }
        }
        foreach ($permission in $permissions) {
            if ($permission -isnot [System.Collections.IDictionary]) { "The role '$name' holds a table for each of its permissions."; continue }
            $rights = @($permission['rights'] | Where-Object { $_ })
            if (-not $rights.Count) { "A permission of the role '$name' gives no right." }
            foreach ($right in $rights) {
                if (-not ($script:OADUCRightAlias.ContainsKey("$right") -or $script:OADUCRight.Contains("$right"))) { "A permission of the role '$name' has the right '$right'." }
            }
            if ($permission['appliesTo'] -and -not $script:OADUCAppliesTo.Contains("$($permission['appliesTo'])")) { "A permission of the role '$name' applies to '$($permission['appliesTo'])': $($script:OADUCAppliesTo.Keys -join ', ')." }
            if ($permission['type'] -and "$($permission['type'])" -notin 'Allow', 'Deny') { "A permission of the role '$name' is of type '$($permission['type'])': Allow or Deny." }
            if ($permission['principal']) { "A permission of the role '$name' names an account: a role is given to the account it is granted to." }
        }
    }
}

# The roles of the configuration of the domain in use (Use-OADUCDomainConfiguration).
function Get-OADUCDelegationRoleList {
    [CmdletBinding()]
    [OutputType([OADUCDelegationRole])]
    param()

    foreach ($each in @((Get-OADUCConfigurationData).Delegation.Roles | Where-Object { $_ -is [System.Collections.IDictionary] })) {
        [OADUCDelegationRole]@{
            Name = "$($each['Name'])".Trim(); Description = "$($each['Description'])"
            Tasks = [string[]]@($each['Tasks'] | Where-Object { $_ } | ForEach-Object { "$_" })
            Permissions = [object[]]@($each['Permissions'] | Where-Object { $_ -is [System.Collections.IDictionary] })
        }
    }
}

# A role of the configuration by its name; an error naming those there are.
function Get-OADUCDelegationRoleByName {
    [CmdletBinding()]
    [OutputType([OADUCDelegationRole])]
    param([Parameter(Mandatory)] [string]$Name)

    $roles = @(Get-OADUCDelegationRoleList)
    $found = @($roles | Where-Object { [string]::Equals($_.Name, $Name.Trim(), [System.StringComparison]::OrdinalIgnoreCase) })
    if ($found.Count) { return $found[0] }
    throw "No role '$Name' in the configuration of the domain$(if ($roles.Count) { ": $(@($roles.Name) -join ', ')" } else { ' (Delegation.Roles is empty)' })."
}

# The predefined roles OADUC offers (New-OADUCDelegationRole -Predefined, Add the predefined roles
# of the console Delegation and Roles): their name and description in English, written in the
# language of the interface when they are added; once added, roles as the others.
$script:OADUCDelegationRolePreset = @(
    @{ Name = 'Helpdesk'; Description = 'Resets the passwords of the users and unlocks them, reads their information'; Tasks = @('ResetUserPasswords', 'UnlockUsers', 'ReadUsers') }
    @{ Name = 'Account managers'; Description = 'Creates, deletes and manages the user accounts and their passwords'; Tasks = @('ManageUsers', 'ResetUserPasswords', 'UnlockUsers') }
    @{ Name = 'Group managers'; Description = 'Creates, deletes and manages the groups and their members'; Tasks = @('ManageGroups', 'ModifyGroupMembership') }
    @{ Name = 'Group members'; Description = 'Changes the members of the groups'; Tasks = @('ModifyGroupMembership') }
    @{ Name = 'Workstation technicians'; Description = 'Creates and manages the computers, reads and expires their LAPS passwords'; Tasks = @('ManageComputers', 'ReadLapsPasswords', 'ExpireLapsPasswords') }
    @{ Name = 'LAPS readers'; Description = 'Reads the LAPS passwords of the computers'; Tasks = @('ReadLapsPasswords') }
    @{ Name = 'Readers'; Description = 'Reads all the information of the users and inetOrgPerson accounts'; Tasks = @('ReadUsers', 'ReadInetOrgPersons') }
    @{ Name = 'Group Policy links'; Description = 'Links the GPOs to the containers, plans and logs the Resultant Set of Policy'; Tasks = @('ManageGroupPolicyLinks', 'RsopPlanning', 'RsopLogging') }
    @{ Name = 'Phone book'; Description = 'Changes the phone numbers and the office of the users'; Permissions = @(
            foreach ($attribute in 'telephoneNumber', 'mobile', 'physicalDeliveryOfficeName') { @{ rights = @('ReadProperty', 'WriteProperty'); objectType = $attribute; appliesTo = 'Descendants'; inheritedObjectType = 'user' } }
        )
    }
)

# The predefined roles in the language of the interface, those that give something in the domain
# (a role of LAPS only is left out when its schema has no LAPS).
function Get-OADUCDelegationRolePreset {
    [CmdletBinding()]
    [OutputType([OADUCDelegationRole])]
    param([Parameter(Mandatory)] [OADUCDirectory]$Directory)

    foreach ($preset in $script:OADUCDelegationRolePreset) {
        $role = [OADUCDelegationRole]@{
            Name = Get-OADUCText $preset.Name; Description = Get-OADUCText $preset.Description; Tasks = [string[]]@($preset.Tasks | Where-Object { $_ })
            Permissions = [object[]]@(foreach ($permission in @($preset.Permissions | Where-Object { $_ })) { $permission.Clone() })
        }
        try { $null = Get-OADUCDelegationRoleAce -Directory $Directory -Role $role -Sid $script:OADUCTemplateSid } catch { Write-Verbose "The predefined role $($role.Name) gives nothing in $($Directory.DomainName)."; continue }
        $role
    }
}

# The predefined roles the domain has not yet, by their name (Use-OADUCDomainConfiguration first).
function Get-OADUCMissingDelegationRolePreset {
    [CmdletBinding()]
    [OutputType([OADUCDelegationRole])]
    param([Parameter(Mandatory)] [OADUCDirectory]$Directory)

    $names = [System.Collections.Generic.HashSet[string]]::new([string[]]@(Get-OADUCDelegationRoleList | ForEach-Object Name), [System.StringComparer]::OrdinalIgnoreCase)
    Get-OADUCDelegationRolePreset -Directory $Directory | Where-Object { -not $names.Contains($_.Name) }
}

# A role as the configuration keeps it: a table of PowerShell data.
function ConvertTo-OADUCDelegationRoleData {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([Parameter(Mandatory)] [OADUCDelegationRole]$Role)

    $data = @{ Name = $Role.Name; Tasks = [object[]]@($Role.Tasks) }
    if ($Role.Description) { $data.Description = $Role.Description }
    $permissions = @(foreach ($permission in @($Role.Permissions)) {
            $kept = @{}
            foreach ($key in $permission.Keys) { if ($null -ne $permission[$key] -and "$($permission[$key])" -ne '') { $kept["$key"] = $permission[$key] } }
            $kept
        })
    if ($permissions.Count) { $data.Permissions = [object[]]$permissions }
    $data
}

# The roles of the domain written to its configuration, its other settings kept; checked first.
function Save-OADUCDelegationRoleList {
    [CmdletBinding()]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '', Justification = 'Private: the commands that call it support -WhatIf.')]
    param(
        [Parameter(Mandatory)] [OADUCDirectory]$Directory,
        [Parameter(Mandatory)] [AllowEmptyCollection()] [OADUCDelegationRole[]]$Role
    )

    Use-OADUCDomainConfiguration -Directory $Directory
    $state = $script:OADUCConfigurationState
    if ($state.Problem) { throw "The configuration of the domain cannot be read, its roles are not saved: $($state.Problem)" }
    $override = @{}
    foreach ($key in $state.Override.Keys) { if ($key -ne 'AddOns') { $override[$key] = $state.Override[$key] } }
    $values = ConvertTo-OADUCFlatConfiguration -Data $override
    $values['Delegation.Roles'] = [object[]]@(foreach ($each in $Role) { ConvertTo-OADUCDelegationRoleData -Role $each })
    Save-OADUCDomainConfiguration -Directory $Directory -Values $values -Confirm:$false
}

# The entries a role sets for an account (its SID): those of its tasks (a task of LAPS left out
# when the schema has no LAPS) and its own permissions; an error when it gives nothing.
function Get-OADUCDelegationRoleAce {
    [CmdletBinding()]
    [OutputType([OADUCAce])]
    param(
        [Parameter(Mandatory)] [OADUCDirectory]$Directory,
        [Parameter(Mandatory)] [OADUCDelegationRole]$Role,
        [Parameter(Mandatory)] [string]$Sid
    )

    $aces = [System.Collections.Generic.List[OADUCAce]]::new()
    foreach ($task in $Role.Tasks) {
        try {
            foreach ($ace in @(Get-OADUCDelegationAce -Directory $Directory -Task $task -Sid $Sid)) { $aces.Add($ace) }
        } catch {
            if (-not $script:OADUCDelegationTask[$task].Laps) { throw }
            Write-Verbose "The role $($Role.Name) gives no task of LAPS: $($_.Exception.GetBaseException().Message)"
        }
    }
    foreach ($permission in @($Role.Permissions)) {
        $described = @{}
        foreach ($key in $permission.Keys) { $described["$key"] = $permission[$key] }
        $described.principal = $Sid
        $aces.Add((ConvertTo-OADUCAce -Directory $Directory -Permission $described))
    }
    if (-not $aces.Count) { throw "The role '$($Role.Name)' gives nothing in $($Directory.DomainName)." }
    $aces.ToArray()
}

# The security descriptors of objects and containers, by DN: in memory as the directory computes
# them; over LDAP those of the items of a container in one search, the others one by one. An item
# whose descriptor cannot be read is left out.
function Get-OADUCDescriptorMap {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([Parameter(Mandatory)] [OADUCDirectory]$Directory, [Parameter(Mandatory)] [AllowEmptyCollection()] [object[]]$Item)

    $map = [hashtable]::new([System.StringComparer]::OrdinalIgnoreCase)
    if ($Directory -isnot [OADUCLdapDirectory]) {
        foreach ($each in $Item) { try { $map[$each.DistinguishedName] = $Directory.ReadSecurityDescriptor($each.DistinguishedName) } catch { Write-Verbose "No permissions for $($each.DistinguishedName)." } }
        return $map
    }
    $connection = New-OADUCDirectoryConnection -Directory $Directory
    try {
        foreach ($group in @($Item | Group-Object { [OADUCDirectory]::GetParentDistinguishedName($_.DistinguishedName) })) {
            $children = if ($group.Count -gt 1 -and $group.Name) { try { Read-OADUCLdapChildDescriptor -Connection $connection -SearchBase $group.Name } catch { @{} } } else { @{} }
            foreach ($each in $group.Group) {
                $descriptor = $children[$each.DistinguishedName]
                if (-not $descriptor) { $descriptor = try { Get-OADUCDomainSecurityDescriptor -Connection $connection -DistinguishedName $each.DistinguishedName } catch { $null } }
                if ($descriptor) { $map[$each.DistinguishedName] = $descriptor }
            }
        }
    } finally {
        $connection.Dispose()
    }
    $map
}

# The roles containers give, read from their own entries: for each account they are set for, each
# role whose entries are all there (Granted) or some of them (Partial).
function Find-OADUCRoleAssignment {
    [CmdletBinding()]
    [OutputType([OADUCRoleAssignment])]
    param(
        [Parameter(Mandatory)] [OADUCDirectory]$Directory,
        [Parameter(Mandatory)] [AllowEmptyCollection()] [object[]]$Container,
        [Parameter(Mandatory)] [AllowEmptyCollection()] [OADUCDelegationRole[]]$Role,
        # Their security descriptors by DN, already read (Get-OADUCDescriptorMap)
        [hashtable]$DescriptorMap,
        # The names of the SIDs already read
        [hashtable]$NameCache
    )

    if (-not $Role.Count -or -not $Container.Count) { return }
    $descriptors = if ($DescriptorMap) { $DescriptorMap } else { Get-OADUCDescriptorMap -Directory $Directory -Item $Container }
    # The entries of each role made once (for the NULL SID), then given to each account.
    $templates = [ordered]@{}
    foreach ($definition in $Role) {
        $templates[$definition.Name] = [OADUCAce[]]@(try { Get-OADUCDelegationRoleAce -Directory $Directory -Role $definition -Sid $script:OADUCTemplateSid } catch { Write-Verbose "The role $($definition.Name) gives nothing: $($_.Exception.Message)" })
    }
    foreach ($each in $Container) {
        $descriptor = $descriptors[$each.DistinguishedName]
        if (-not $descriptor) { continue }
        $own = @($descriptor.Dacl | Where-Object { $_ -and $_.IsKnown() -and -not ($_.Flags -band [OADUCAce]::Inherited) })
        $sids = @($own | Where-Object { -not $_.IsDeny() -and $_.Sid -ne 'S-1-5-10' } | ForEach-Object Sid | Select-Object -Unique)
        $found = @(foreach ($sid in $sids) {
                $mine = @($own | Where-Object Sid -EQ $sid)
                foreach ($definition in $Role) {
                    $needed = @(Copy-OADUCAceForSid -Ace $templates[$definition.Name] -Sid $sid)
                    if (-not $needed.Count) { continue }
                    $present = @($needed | Where-Object { $wanted = $_; @(@($mine) + @($own | Where-Object Sid -EQ 'S-1-5-10') | Where-Object { Test-OADUCSameAce -Left $_ -Right $wanted }).Count })
                    if ($present.Count) { @{ Sid = $sid; Role = $definition.Name; Present = $present.Count; Needed = $needed.Count; Entries = $present } }
                }
            })
        $found = @(Select-OADUCWidestRoleAssignment -Found $found)
        if (-not $found.Count) { continue }
        $names = Resolve-OADUCSidNameCache -Directory $Directory -Sid ([string[]]@($found | ForEach-Object { $_.Sid })) -Cache $NameCache
        foreach ($assignment in $found) {
            [OADUCRoleAssignment]@{
                Role = $assignment.Role; Principal = $(if ($names[$assignment.Sid]) { $names[$assignment.Sid] } else { $assignment.Sid }); Sid = $assignment.Sid; DistinguishedName = $each.DistinguishedName
                State = $(if ($assignment.Present -eq $assignment.Needed) { 'Granted' } else { 'Partial' }); Missing = $assignment.Needed - $assignment.Present
                Entries = [OADUCAce[]]@($assignment.Entries)
            }
        }
    }
}

# The roles found on a container (Find-OADUCRoleAssignment) without those another role found for
# the same account there explains better, its entries found being all among those of the other:
# - a role within a wider role granted (the helpdesk within the account managers) is that role,
#   not a role of its own nor its drift;
# - of partial roles, the one with more entries there, or as many but fewer missing (two tasks of
#   the helpdesk delegated by the wizard: the helpdesk, not the account managers too).
# Two roles granted with the same entries, or partial alike, are both kept.
function Select-OADUCWidestRoleAssignment {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([Parameter(Mandatory)] [AllowEmptyCollection()] [object[]]$Found)

    foreach ($assignment in $Found) {
        $granted = $assignment.Present -eq $assignment.Needed
        $explained = $false
        foreach ($other in $Found) {
            if ([object]::ReferenceEquals($other, $assignment) -or $other.Sid -ne $assignment.Sid) { continue }
            $better = if ($other.Present -eq $other.Needed) { -not $granted -or $other.Needed -gt $assignment.Needed }
            else { -not $granted -and ($other.Present -gt $assignment.Present -or ($other.Present -eq $assignment.Present -and $other.Needed -lt $assignment.Needed)) }
            if (-not $better) { continue }
            $outside = @(foreach ($entry in $assignment.Entries) { if (-not @($other.Entries | Where-Object { Test-OADUCSameAce -Left $_ -Right $entry }).Count) { $entry } })
            if (-not $outside.Count) { $explained = $true; break }
        }
        if (-not $explained) { $assignment }
    }
}

# A permission of a role from an entry the window of an entry made: its rights by name, what it is
# for (the name of the forest), what it applies to; for any account.
function ConvertFrom-OADUCAce {
    [CmdletBinding()]
    [OutputType([hashtable])]
    param([Parameter(Mandatory)] [OADUCDirectory]$Directory, [Parameter(Mandatory)] [OADUCAce]$Ace)

    $names = $Directory.GetSchemaGuids()
    [long]$mask = $Ace.Mask
    $rights = if (($mask -band 0xF01FF) -eq 0xF01FF) { @('GenericAll') } else { @($script:OADUCRight.Keys | Where-Object { $mask -band $script:OADUCRight[$_] }) }
    $permission = @{ rights = [object[]]$rights; appliesTo = @($script:OADUCAppliesTo.Keys | Where-Object { $script:OADUCAppliesTo[$_] -eq ($Ace.Flags -band 0x0E) })[0] }
    if (-not $permission.appliesTo) { $permission.appliesTo = 'This' }
    if ($Ace.IsDeny()) { $permission.type = 'Deny' }
    if ($Ace.ObjectType -ne [guid]::Empty) {
        $known = $names[$Ace.ObjectType]
        $kind = if ($mask -band 0x3) { 'Class' } elseif ($mask -band 0x100) { 'ExtendedRight' } elseif ($mask -band 0x8) { 'ValidatedWrite' } elseif ($known -and $known.Attribute) { 'Attribute' } else { 'PropertySet' }
        $permission.objectType = if ($known -and $known.ContainsKey($kind)) { $known[$kind] } elseif ($known -and $known.PropertySet) { $known.PropertySet } else { $Ace.ObjectType.ToString() }
    }
    if ($Ace.InheritedObjectType -ne [guid]::Empty) {
        $known = $names[$Ace.InheritedObjectType]
        $permission.inheritedObjectType = if ($known -and $known.Class) { $known.Class } else { $Ace.InheritedObjectType.ToString() }
    }
    $permission
}
