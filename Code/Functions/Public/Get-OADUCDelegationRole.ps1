function Get-OADUCDelegationRole {
    <#
    .SYNOPSIS
        The roles of the delegation of control of the domain: tasks and permissions under a name.
    .DESCRIPTION
        The roles the configuration of the domain defines (Delegation.Roles of
        SYSVOL\<domain>\OADUC\Configuration.psd1, the same for every console of the domain): for
        each one its name, its description, its tasks (those of Get-OADUCDelegationTask) and its
        own permissions. Grant-OADUCDelegation -Role gives one to users or groups on containers;
        Get-OADUCRoleAssignment says who holds which role where.
    .PARAMETER Name
        Only these roles, by their name (wildcards).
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
        Get-OADUCDelegationRole | Format-Table Name, Tasks, Description
    .OUTPUTS
        OADUCDelegationRole
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/get-oaducdelegationrole/
    .LINK
        New-OADUCDelegationRole
    #>
    [CmdletBinding(DefaultParameterSetName = 'Domain')]
    [OutputType([OADUCDelegationRole])]
    param(
        [Parameter(Position = 0)]
        [string[]]$Name,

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
    foreach ($role in Get-OADUCDelegationRoleList) {
        if ($Name -and -not @($Name | Where-Object { $role.Name -like $_ }).Count) { continue }
        $role
    }
}
