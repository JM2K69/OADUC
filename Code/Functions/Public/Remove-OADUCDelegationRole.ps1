function Remove-OADUCDelegationRole {
    <#
    .SYNOPSIS
        Deletes a role of the delegation of control of the domain.
    .DESCRIPTION
        The role is removed from the configuration of the domain (Delegation.Roles). The containers
        it was granted on keep their entries: take them back first with Revoke-OADUCDelegation
        -Role, where Get-OADUCRoleAssignment finds it.

        Only the administrators of the domain write its configuration; its other settings are
        kept. -WhatIf says what would be written.
    .PARAMETER Name
        The role, by its name.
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
        Remove-OADUCDelegationRole -Name 'Phone book' -WhatIf
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/remove-oaducdelegationrole/
    .LINK
        Get-OADUCDelegationRole
    #>
    [CmdletBinding(SupportsShouldProcess, DefaultParameterSetName = 'Domain')]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipelineByPropertyName)]
        [string]$Name,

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
            $role = Get-OADUCDelegationRoleByName -Name $Name
            if ($PSCmdlet.ShouldProcess($Directory.GetConfigurationPath(), "Delete the role '$($role.Name)'")) {
                Save-OADUCDelegationRoleList -Directory $Directory -Role @(Get-OADUCDelegationRoleList | Where-Object { $_.Name -ne $role.Name })
            }
        } catch {
            $PSCmdlet.WriteError([System.Management.Automation.ErrorRecord]::new([System.InvalidOperationException]::new($_.Exception.GetBaseException().Message, $_.Exception), 'OADUCRemoveDelegationRole', 'WriteError', $Name))
        }
    }
}
