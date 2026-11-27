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
    .PARAMETER PassThru
        Gives the role once written.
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
        [Parameter(Mandatory, Position = 0)]
        [string]$Name,

        [string]$Description,

        [ValidateSet('ManageUsers', 'ResetUserPasswords', 'UnlockUsers', 'ReadUsers', 'ManageGroups', 'ModifyGroupMembership', 'ManageComputers', 'ManageGroupPolicyLinks',
            'RsopPlanning', 'RsopLogging', 'ManageInetOrgPersons', 'ResetInetOrgPersonPasswords', 'ReadInetOrgPersons', 'ReadLapsPasswords', 'ExpireLapsPasswords', 'LapsComputerSelf')]
        [string[]]$Task = @(),

        [hashtable[]]$Permission = @(),

        [switch]$PassThru,

        [Parameter(Mandatory, ParameterSetName = 'Directory')]
        [OADUCDirectory]$Directory,

        [Parameter(ParameterSetName = 'Domain')]
        [string]$Server,

        [Parameter(ParameterSetName = 'Domain')]
        [pscredential]$Credential,

        [Parameter(ParameterSetName = 'Domain')]
        [switch]$UseSsl
    )

    $Directory = Resolve-OADUCCommandDirectory -Directory $Directory -BoundParameters $PSBoundParameters
    Use-OADUCDomainConfiguration -Directory $Directory
    $roles = @(Get-OADUCDelegationRoleList)
    if (@($roles | Where-Object { [string]::Equals($_.Name, $Name.Trim(), [System.StringComparison]::OrdinalIgnoreCase) }).Count) { throw "The role '$Name' is already defined: Set-OADUCDelegationRole changes it." }
    $role = [OADUCDelegationRole]@{ Name = $Name.Trim(); Description = $Description; Tasks = [string[]]$Task; Permissions = [object[]]$Permission }
    $problems = @(Test-OADUCDelegationRoleData -Role @(ConvertTo-OADUCDelegationRoleData -Role $role))
    if ($problems.Count) { throw ($problems -join ' ') }
    if ($PSCmdlet.ShouldProcess($Directory.GetConfigurationPath(), "Define the role '$($role.Name)'")) {
        Save-OADUCDelegationRoleList -Directory $Directory -Role (@($roles) + @($role))
        if ($PassThru) { Get-OADUCDelegationRoleByName -Name $role.Name }
    }
}
