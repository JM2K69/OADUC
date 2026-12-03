function New-OADUCDelegationRole {
    <#
    .SYNOPSIS
        Defines a role of the delegation of control of the domain: tasks and permissions under a
        name.
    .DESCRIPTION
        A role (a helpdesk, a team, a service) is written to the configuration of the domain
        (Delegation.Roles of SYSVOL\<domain>\OADUC\Configuration.psd1), for every console of the
        domain: its tasks (those of Get-OADUCDelegationTask) and its own permissions, as
        Add-OADUCObjectPermission takes them (without the account: the role gives them to the
        account it is granted to). Grant-OADUCDelegation -Role gives it on containers.

        -Predefined adds the predefined roles of OADUC the domain has not yet, named in the language
        of the interface: Helpdesk, Account managers, Group managers, Group members, Workstation
        technicians, LAPS readers (left out when the schema has no LAPS), Readers, Group Policy
        links, Phone book. Once added, they are roles as the others: Set-OADUCDelegationRole and
        Remove-OADUCDelegationRole change and delete them.

        Only the administrators of the domain write its configuration; its other settings are
        kept. A name already used is refused. -WhatIf says what would be written.
    .PARAMETER Name
        The name of the role: Helpdesk Paris, Tier 1 servers...
    .PARAMETER Description
        What the role is for.
    .PARAMETER Task
        Its tasks, as Get-OADUCDelegationTask names them.
    .PARAMETER Permission
        Its own permissions: tables @{ rights = 'ReadProperty', 'WriteProperty'; objectType =
        'telephoneNumber'; appliesTo = 'Descendants'; inheritedObjectType = 'user' } (type:
        Allow, the default, or Deny).
    .PARAMETER Predefined
        Adds the predefined roles the domain has not yet, instead of a role of its own.
    .PARAMETER PassThru
        Gives the role once written; with -Predefined, the roles added.
    .PARAMETER Directory
        The domain (Get-OADUCDirectory, Import-OADUCDirectory), already read.
    .PARAMETER Server
        Domain controller to read the domain from: its DNS name. By default, the domain of the
        computer.
    .PARAMETER Credential
        Account to read the domain with, instead of the current identity (Kerberos).
    .PARAMETER UseSsl
        LDAPS (port 636): the certificate of the server must be trusted by the system.
    .EXAMPLE
        New-OADUCDelegationRole -Name 'Helpdesk' -Description 'The passwords of the users, the LAPS passwords' -Task ResetUserPasswords, UnlockUsers, ReadLapsPasswords
    .EXAMPLE
        New-OADUCDelegationRole -Predefined -PassThru | Format-Table Name, Tasks
    .EXAMPLE
        New-OADUCDelegationRole -Name 'Phone book' -Permission @{ rights = 'ReadProperty', 'WriteProperty'; objectType = 'telephoneNumber'; appliesTo = 'Descendants'; inheritedObjectType = 'user' }
    .OUTPUTS
        OADUCDelegationRole
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/new-oaducdelegationrole/
    .LINK
        Get-OADUCDelegationRole
    .LINK
        Grant-OADUCDelegation
    #>
    [CmdletBinding(SupportsShouldProcess, DefaultParameterSetName = 'Domain')]
    [OutputType([OADUCDelegationRole])]
    param(
        [Parameter(Mandatory, Position = 0, ParameterSetName = 'Domain')]
        [Parameter(Mandatory, Position = 0, ParameterSetName = 'Directory')]
        [string]$Name,

        [Parameter(ParameterSetName = 'Domain')]
        [Parameter(ParameterSetName = 'Directory')]
        [string]$Description,

        [Parameter(ParameterSetName = 'Domain')]
        [Parameter(ParameterSetName = 'Directory')]
        [ValidateSet('ManageUsers', 'ResetUserPasswords', 'UnlockUsers', 'ReadUsers', 'ManageGroups', 'ModifyGroupMembership', 'ManageComputers', 'ManageGroupPolicyLinks',
            'RsopPlanning', 'RsopLogging', 'ManageInetOrgPersons', 'ResetInetOrgPersonPasswords', 'ReadInetOrgPersons', 'ReadLapsPasswords', 'ExpireLapsPasswords', 'LapsComputerSelf')]
        [string[]]$Task = @(),

        [Parameter(ParameterSetName = 'Domain')]
        [Parameter(ParameterSetName = 'Directory')]
        [hashtable[]]$Permission = @(),

        [Parameter(Mandatory, ParameterSetName = 'PredefinedDomain')]
        [Parameter(Mandatory, ParameterSetName = 'PredefinedDirectory')]
        [switch]$Predefined,

        [switch]$PassThru,

        [Parameter(Mandatory, ParameterSetName = 'Directory')]
        [Parameter(Mandatory, ParameterSetName = 'PredefinedDirectory')]
        [OADUCDirectory]$Directory,

        [Parameter(ParameterSetName = 'Domain')]
        [Parameter(ParameterSetName = 'PredefinedDomain')]
        [string]$Server,

        [Parameter(ParameterSetName = 'Domain')]
        [Parameter(ParameterSetName = 'PredefinedDomain')]
        [pscredential]$Credential,

        [Parameter(ParameterSetName = 'Domain')]
        [Parameter(ParameterSetName = 'PredefinedDomain')]
        [switch]$UseSsl
    )

    $Directory = Resolve-OADUCCommandDirectory -Directory $Directory -BoundParameters $PSBoundParameters
    Use-OADUCDomainConfiguration -Directory $Directory
    $roles = @(Get-OADUCDelegationRoleList)
    if ($Predefined) {
        $added = @(Get-OADUCMissingDelegationRolePreset -Directory $Directory)
        if (-not $added.Count) { Write-Verbose "The domain $($Directory.DomainName) has the predefined roles already."; return }
        if ($PSCmdlet.ShouldProcess($Directory.GetConfigurationPath(), "Add the predefined roles $(@($added.Name) -join ', ')")) {
            Save-OADUCDelegationRoleList -Directory $Directory -Role (@($roles) + @($added))
            if ($PassThru) { foreach ($each in $added) { Get-OADUCDelegationRoleByName -Name $each.Name } }
        }
        return
    }
    if (@($roles | Where-Object { [string]::Equals($_.Name, $Name.Trim(), [System.StringComparison]::OrdinalIgnoreCase) }).Count) { throw "The role '$Name' is already defined: Set-OADUCDelegationRole changes it." }
    $role = [OADUCDelegationRole]@{ Name = $Name.Trim(); Description = $Description; Tasks = [string[]]$Task; Permissions = [object[]]$Permission }
    $problems = @(Test-OADUCDelegationRoleData -Role @(ConvertTo-OADUCDelegationRoleData -Role $role))
    if ($problems.Count) { throw ($problems -join ' ') }
    if ($PSCmdlet.ShouldProcess($Directory.GetConfigurationPath(), "Define the role '$($role.Name)'")) {
        Save-OADUCDelegationRoleList -Directory $Directory -Role (@($roles) + @($role))
        if ($PassThru) { Get-OADUCDelegationRoleByName -Name $role.Name }
    }
}
