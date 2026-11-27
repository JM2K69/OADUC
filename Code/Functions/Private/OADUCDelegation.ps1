<#
    The delegation of control of a container, as the Delegation of Control Wizard of Active
    Directory Users and Computers: common tasks given to users or groups, each one the entries it
    sets on the container (those of the wizard of Windows, delegwiz.inf), and the tasks of LAPS
    (those Set-LapsADReadPasswordPermission, Set-LapsADResetPasswordPermission and
    Set-LapsADComputerSelfPermission give). The names of the classes, attributes and rights are
    found in the schema of the forest; an entry for an attribute of LAPS the schema does not have is
    left out. Which tasks a container delegates, and to whom, is read back from its entries: a task
    whose entries are all there is granted, one with some of them is partial.
#>

# The tasks: their text, the entries they set ({ rights, objectType, appliesTo,
# inheritedObjectType }; principal SELF for the computers themselves; optional: left out when the
# schema has not its attribute), and whether they are of LAPS.
$script:OADUCLapsSecretNames = @('msLAPS-Password', 'msLAPS-EncryptedPassword', 'msLAPS-EncryptedPasswordHistory', 'msLAPS-EncryptedDSRMPassword', 'msLAPS-EncryptedDSRMPasswordHistory', 'ms-Mcs-AdmPwd')
$script:OADUCLapsExpirationNames = @('msLAPS-PasswordExpirationTime', 'ms-Mcs-AdmPwdExpirationTime')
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
            foreach ($name in $script:OADUCLapsSecretNames) { @{ rights = 'ReadProperty', 'ControlAccess'; objectType = $name; appliesTo = 'Descendants'; inheritedObjectType = 'computer'; optional = $true } }
            foreach ($name in $script:OADUCLapsExpirationNames) { @{ rights = 'ReadProperty'; objectType = $name; appliesTo = 'Descendants'; inheritedObjectType = 'computer'; optional = $true } }) }
    ExpireLapsPasswords = @{ Text = 'Expire the LAPS passwords of the computers'; Laps = $true; Permissions = @(
            foreach ($name in $script:OADUCLapsExpirationNames) { @{ rights = 'ReadProperty', 'WriteProperty'; objectType = $name; appliesTo = 'Descendants'; inheritedObjectType = 'computer'; optional = $true } }) }
    LapsComputerSelf = @{ Text = 'Let the computers write their own LAPS password (SELF)'; Laps = $true; Self = $true; Permissions = @(
            foreach ($name in @($script:OADUCLapsSecretNames) + @($script:OADUCLapsExpirationNames)) { @{ principal = 'NT AUTHORITY\SELF'; rights = 'WriteProperty'; objectType = $name; appliesTo = 'Descendants'; inheritedObjectType = 'computer'; optional = $true } }) }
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
    foreach ($name in @($script:OADUCLapsSecretNames) + @($script:OADUCLapsExpirationNames)) {
        $kind = if ($name -like 'ms-Mcs-*') { 'Legacy' } else { 'Windows' }
        if ($laps -notcontains $kind) { continue }
        $guid = [guid]::new([System.Security.Cryptography.MD5]::HashData([System.Text.Encoding]::UTF8.GetBytes("oaduc memory attribute $name")))
        $entries.Add("$guid|Attribute|$name")
    }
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
        [OADUCDelegationTask]@{ Name = $name; Text = Get-OADUCText $task.Text; IsLaps = [bool]$task.Laps; ForSelf = [bool]$task.Self }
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

# The tasks a container delegates, read from its own entries: for each account they are set for,
# each task whose entries are all there (Granted) or some of them (Partial).
function Find-OADUCDelegation {
    [CmdletBinding()]
    [OutputType([OADUCDelegation])]
    param(
        [Parameter(Mandatory)] [OADUCDirectory]$Directory,
        [Parameter(Mandatory)] [string]$DistinguishedName,
        # Its security descriptor, already read (Get-OADUCDescriptorMap)
        [object]$Descriptor
    )

    $descriptor = if ($Descriptor) { $Descriptor } else { $Directory.ReadSecurityDescriptor($DistinguishedName) }
    $own = @($descriptor.Dacl | Where-Object { $_.IsKnown() -and -not ($_.Flags -band [OADUCAce]::Inherited) })
    $sids = @($own | Where-Object { -not $_.IsDeny() } | ForEach-Object Sid | Select-Object -Unique)
    $names = $Directory.ResolveSidNames([string[]]$sids)
    foreach ($sid in $sids) {
        foreach ($task in $script:OADUCDelegationTask.Keys) {
            $definition = $script:OADUCDelegationTask[$task]
            # A task of the computers themselves is for SELF only.
            if ([bool]$definition.Self -ne ($sid -eq 'S-1-5-10')) { continue }
            $needed = try { @(Get-OADUCDelegationAce -Directory $Directory -Task $task -Sid $sid) } catch { @() }
            if (-not $needed.Count) { continue }
            $present = @($needed | Where-Object { $wanted = $_; @($own | Where-Object { Test-OADUCSameAce -Left $_ -Right $wanted }).Count })
            if (-not $present.Count) { continue }
            [OADUCDelegation]@{
                DistinguishedName = $DistinguishedName; Principal = $(if ($names[$sid]) { $names[$sid] } else { $sid }); Sid = $sid; Task = $task
                Text = Get-OADUCText $definition.Text; State = $(if ($present.Count -eq $needed.Count) { 'Granted' } else { 'Partial' }); Missing = $needed.Count - $present.Count
            }
        }
    }
}

# The container the control of is delegated: an organizational unit, a container or the domain, as
# the Delegation of Control Wizard of Active Directory Users and Computers offers it (not the
# builtin domain, not an object).
function Resolve-OADUCDelegationContainer {
    [CmdletBinding()]
    [OutputType([OADUCContainer])]
    param([Parameter(Mandatory)] [OADUCDirectory]$Directory, [Parameter(Mandatory)] [string]$Identity)

    $item = $Directory.FindObject($Identity)
    if ($item -isnot [OADUCContainer] -or $item.Kind -eq [OADUCContainerKind]::Builtin) {
        throw "The control of $($item.Name) cannot be delegated: only that of an organizational unit, a container or the domain."
    }
    $item
}
