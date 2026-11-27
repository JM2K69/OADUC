function Set-OADUCDelegationRole {
    <#
    .SYNOPSIS
        Changes a role of the delegation of control of the domain: its name, its description, its
        tasks, its permissions.
    .DESCRIPTION
        The role is changed in the configuration of the domain (Delegation.Roles), only what is
        given: -Task and -Permission replace those it has. The containers it was granted on keep
        their entries: Get-OADUCRoleAssignment says where it is now partial, Grant-OADUCDelegation
        -Role gives it again as it is.

        Only the administrators of the domain write its configuration; its other settings are
        kept. -WhatIf says what would be written.
    .PARAMETER Name
        The role, by its name.
    .PARAMETER NewName
        Its new name.
    .PARAMETER Description
        What the role is for.
    .PARAMETER Task
        Its tasks, as Get-OADUCDelegationTask names them.
    .PARAMETER Permission
        Its own permissions, as New-OADUCDelegationRole takes them.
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
        Set-OADUCDelegationRole -Name 'Helpdesk' -Task ResetUserPasswords, UnlockUsers, ReadLapsPasswords, ExpireLapsPasswords
    .OUTPUTS
        OADUCDelegationRole
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/set-oaducdelegationrole/
    .LINK
        Get-OADUCDelegationRole
    #>
    [CmdletBinding(SupportsShouldProcess, DefaultParameterSetName = 'Domain')]
    [OutputType([OADUCDelegationRole])]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipelineByPropertyName)]
        [string]$Name,

        [string]$NewName,

        [string]$Description,

        [ValidateSet('ManageUsers', 'ResetUserPasswords', 'UnlockUsers', 'ReadUsers', 'ManageGroups', 'ModifyGroupMembership', 'ManageComputers', 'ManageGroupPolicyLinks',
            'RsopPlanning', 'RsopLogging', 'ManageInetOrgPersons', 'ResetInetOrgPersonPasswords', 'ReadInetOrgPersons', 'ReadLapsPasswords', 'ExpireLapsPasswords', 'LapsComputerSelf')]
        [string[]]$Task,

        [hashtable[]]$Permission,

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

    begin {
        $Directory = Resolve-OADUCCommandDirectory -Directory $Directory -BoundParameters $PSBoundParameters
        Use-OADUCDomainConfiguration -Directory $Directory
    }
    process {
        try {
            $roles = @(Get-OADUCDelegationRoleList)
            $role = Get-OADUCDelegationRoleByName -Name $Name
            $changed = [OADUCDelegationRole]@{ Name = $role.Name; Description = $role.Description; Tasks = $role.Tasks; Permissions = $role.Permissions }
            if ($PSBoundParameters.ContainsKey('NewName')) {
                $changed.Name = $NewName.Trim()
                if (-not [string]::Equals($changed.Name, $role.Name, [System.StringComparison]::OrdinalIgnoreCase) -and
                    @($roles | Where-Object { [string]::Equals($_.Name, $changed.Name, [System.StringComparison]::OrdinalIgnoreCase) }).Count) { throw "The role '$NewName' is already defined." }
            }
            if ($PSBoundParameters.ContainsKey('Description')) { $changed.Description = $Description }
            if ($PSBoundParameters.ContainsKey('Task')) { $changed.Tasks = [string[]]@($Task) }
            if ($PSBoundParameters.ContainsKey('Permission')) { $changed.Permissions = [object[]]@($Permission) }
            $problems = @(Test-OADUCDelegationRoleData -Role @(ConvertTo-OADUCDelegationRoleData -Role $changed))
            if ($problems.Count) { throw ($problems -join ' ') }
            if ($PSCmdlet.ShouldProcess($Directory.GetConfigurationPath(), "Change the role '$($role.Name)'")) {
                Save-OADUCDelegationRoleList -Directory $Directory -Role @(foreach ($each in $roles) { if ($each.Name -eq $role.Name) { $changed } else { $each } })
                if ($PassThru) { Get-OADUCDelegationRoleByName -Name $changed.Name }
            }
        } catch {
            $PSCmdlet.WriteError([System.Management.Automation.ErrorRecord]::new([System.InvalidOperationException]::new($_.Exception.GetBaseException().Message, $_.Exception), 'OADUCSetDelegationRole', 'WriteError', $Name))
        }
    }
}
