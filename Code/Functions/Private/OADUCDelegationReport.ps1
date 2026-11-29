<#
    What the containers of a domain delegate, read in one pass for the console of the delegation
    (Show-OADUCDelegation): for each container, the roles of the domain it gives and to whom
    (granted, or partial: the drift from the role), and the tasks of the Delegation of Control Wizard
    it gives that are not part of a role granted to the same account there. The security descriptors
    of the containers are read once (Get-OADUCDescriptorMap); a container whose descriptor cannot be
    read is left out. The DNS too, for the whole domain: the tasks of the DNS its zones and the
    containers of its zones (CN=MicrosoftDNS of DomainDnsZones and ForestDnsZones) give.
#>

# The roles and tasks the containers of $Directory give (those below $SearchBase), each one an
# entry: Kind (Role, Task), Name (the role, or the task as Get-OADUCDelegationTask names it), Text,
# Principal, Sid, State (Granted, Partial), Missing, the container and its DN, IsManaged (whether the
# account manages the container, read for an account that is not an administrator of the domain).
function Read-OADUCDelegationReport {
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory)] [OADUCDirectory]$Directory,
        [string]$SearchBase
    )

    $base = if ($SearchBase) { $Directory.FindObject($SearchBase).DistinguishedName } else { $Directory.Domain.DistinguishedName }
    $containers = @($Directory.GetContainers() | Where-Object {
            $_.Kind -ne [OADUCContainerKind]::Builtin -and ([string]::Equals($_.DistinguishedName, $base, [System.StringComparison]::OrdinalIgnoreCase) -or
                $_.DistinguishedName.EndsWith(",$base", [System.StringComparison]::OrdinalIgnoreCase))
        })
    $nameCache = @{}
    $taskTemplate = Get-OADUCDelegationTemplate -Directory $Directory
    if ($containers.Count) { Read-OADUCContainerDelegation -Directory $Directory -Container $containers -NameCache $nameCache -TaskTemplate $taskTemplate }
    if ([string]::Equals($base, $Directory.Domain.DistinguishedName, [System.StringComparison]::OrdinalIgnoreCase)) {
        Read-OADUCDnsDelegation -Directory $Directory -NameCache $nameCache -TaskTemplate $taskTemplate
    }
}

# The roles and tasks of the containers of the domain, as Read-OADUCDelegationReport gives them.
function Read-OADUCContainerDelegation {
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory)] [OADUCDirectory]$Directory, [Parameter(Mandatory)] [object[]]$Container, [hashtable]$NameCache, [System.Collections.IDictionary]$TaskTemplate,
        # Their security descriptors by DN, already read (Get-OADUCDescriptorMap)
        [hashtable]$DescriptorMap
    )

    # The loop below names its container as the parameter: the list kept apart.
    $containers = $Container
    $Directory.ReadManagedState([object[]]$containers)
    $descriptors = if ($DescriptorMap) { $DescriptorMap } else { Get-OADUCDescriptorMap -Directory $Directory -Item $containers }
    $roles = @(Get-OADUCDelegationRoleList)
    $assignments = @(if ($roles.Count) { Find-OADUCRoleAssignment -Directory $Directory -Container $containers -Role $roles -DescriptorMap $descriptors -NameCache $nameCache })
    foreach ($container in $containers) {
        $descriptor = $descriptors[$container.DistinguishedName]
        if (-not $descriptor) { continue }
        $here = @($assignments | Where-Object { [string]::Equals($_.DistinguishedName, $container.DistinguishedName, [System.StringComparison]::OrdinalIgnoreCase) })
        foreach ($assignment in $here) {
            [pscustomobject]@{
                Kind = 'Role'; Name = $assignment.Role; Text = $assignment.Role; Principal = $assignment.Principal; Sid = $assignment.Sid; State = $assignment.State
                Missing = $assignment.Missing; DistinguishedName = $container.DistinguishedName; Container = $container; IsManaged = $container.IsManaged
            }
        }
        foreach ($delegation in @(Find-OADUCDelegation -Directory $Directory -DistinguishedName $container.DistinguishedName -Descriptor $descriptor -TaskTemplate $taskTemplate -NameCache $nameCache)) {
            # A task of a role granted to the account there: the role says it.
            $covered = @($here | Where-Object {
                    $assignment = $_
                    $assignment.Sid -eq $delegation.Sid -and $assignment.State -eq 'Granted' -and @(@($roles | Where-Object Name -EQ $assignment.Role)[0].Tasks) -contains $delegation.Task
                })
            if ($covered.Count) { continue }
            [pscustomobject]@{
                Kind = 'Task'; Name = $delegation.Task; Text = $delegation.Text; Principal = $delegation.Principal; Sid = $delegation.Sid; State = $delegation.State
                Missing = $delegation.Missing; DistinguishedName = $container.DistinguishedName; Container = $container; IsManaged = $container.IsManaged
            }
        }
    }
}

# The tasks of the DNS its zones (forward and reverse) and the containers of its zones
# (CN=MicrosoftDNS of DomainDnsZones and ForestDnsZones) give, as Read-OADUCDelegationReport gives
# them; what cannot be read left out.
function Read-OADUCDnsDelegation {
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param([Parameter(Mandatory)] [OADUCDirectory]$Directory, [hashtable]$NameCache, [System.Collections.IDictionary]$TaskTemplate)

    $zones = @(try { $Directory.GetDnsZones() | Where-Object Kind -In 'Forward', 'Reverse' } catch { Write-Verbose "The DNS zones are not read: $($_.Exception.Message)" })
    $names = @(foreach ($partition in 'DomainDnsZones', 'ForestDnsZones') { "CN=MicrosoftDNS,DC=$partition,$($Directory.Domain.DistinguishedName)" }) + @($zones | ForEach-Object DistinguishedName)
    foreach ($name in $names) {
        try {
            $item = $Directory.FindObject($name)
            $descriptor = $Directory.ReadSecurityDescriptor($name)
        } catch {
            Write-Verbose "The delegations of $name are not read: $($_.Exception.Message)"
            continue
        }
        # What the account manages there: all of it for an administrator of the domain.
        $managed = if ($Directory.ManagerSids) { Test-OADUCManagedDescriptor -Descriptor $descriptor -Sid $Directory.ManagerSids -Container $true } else { $true }
        foreach ($delegation in @(Find-OADUCDelegation -Directory $Directory -DistinguishedName $name -Descriptor $descriptor -TaskTemplate $TaskTemplate -NameCache $NameCache)) {
            [pscustomobject]@{
                Kind = 'Task'; Name = $delegation.Task; Text = $delegation.Text; Principal = $delegation.Principal; Sid = $delegation.Sid; State = $delegation.State
                Missing = $delegation.Missing; DistinguishedName = $name; Container = $item; IsManaged = $managed
            }
        }
    }
}
# A role in short, in the language of the interface: its tasks and its own permissions.
function Get-OADUCRoleSummary {
    [CmdletBinding()]
    [OutputType([string])]
    param([Parameter(Mandatory)] [OADUCDelegationRole]$Role)

    $tasks = @($Role.Tasks).Count
    $permissions = @($Role.Permissions).Count
    @(
        if ($tasks) { Get-OADUCText $(if ($tasks -eq 1) { '1 task' } else { '{0} tasks' }) $tasks }
        if ($permissions) { Get-OADUCText $(if ($permissions -eq 1) { '1 permission of its own' } else { '{0} permissions of its own' }) $permissions }
    ) -join ', '
}

# An entry of the report as a row of the console: the folder of the container, the account, the
# role or the task, whether all its entries are there.
function ConvertTo-OADUCAccessRow {
    [CmdletBinding()]
    [OutputType([AvaloniaAccessRow])]
    param([Parameter(Mandatory)] [OADUCDirectory]$Directory, [Parameter(Mandatory)] [object]$Entry)

    [AvaloniaAccessRow]@{
        Container = Get-OADUCContainerPath -DistinguishedName $Entry.DistinguishedName -DomainName $Directory.DomainName
        Account = $Entry.Principal
        Granted = $Entry.Text
        Kind = Get-OADUCText $(if ($Entry.Kind -eq 'Role') { 'Role' } elseif ($Entry.Kind -eq 'Other') { 'Permissions' } else { 'Task' })
        State = if ($Entry.State -eq 'Granted') { Get-OADUCText 'Granted' } elseif ($Entry.Missing -eq 1) { Get-OADUCText 'Partial: 1 entry missing' } else { Get-OADUCText 'Partial: {0} entries missing' $Entry.Missing }
        Opacity = if ($Entry.IsManaged) { 1 } else { 0.45 }
        Entry = $Entry
    }
}
