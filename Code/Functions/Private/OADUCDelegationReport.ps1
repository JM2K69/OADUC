<#
    What the containers of a domain delegate, read in one pass for the console of the delegation
    (Show-OADUCDelegation): for each container, the roles of the domain it gives and to whom
    (granted, or partial: the drift from the role), and the tasks of the Delegation of Control Wizard
    it gives that are not part of a role granted to the same account there. The security descriptors
    of the containers are read once (Get-OADUCDescriptorMap); a container whose descriptor cannot be
    read is left out.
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
    if (-not $containers.Count) { return }
    $Directory.ReadManagedState([object[]]$containers)
    $descriptors = Get-OADUCDescriptorMap -Directory $Directory -Item $containers
    $roles = @(Get-OADUCDelegationRoleList)
    # The names of the accounts and the entries of the tasks, read and made once for the report.
    $nameCache = @{}
    $taskTemplate = Get-OADUCDelegationTemplate -Directory $Directory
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
        Kind = Get-OADUCText $(if ($Entry.Kind -eq 'Role') { 'Role' } else { 'Task' })
        State = if ($Entry.State -eq 'Granted') { Get-OADUCText 'Granted' } elseif ($Entry.Missing -eq 1) { Get-OADUCText 'Partial: 1 entry missing' } else { Get-OADUCText 'Partial: {0} entries missing' $Entry.Missing }
        Opacity = if ($Entry.IsManaged) { 1 } else { 0.45 }
        Entry = $Entry
    }
}
