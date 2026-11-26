function Grant-OADUCDelegation {
    <#
    .SYNOPSIS
        Delegates the control of containers to users or groups, for common tasks.
    .DESCRIPTION
        As the Delegation of Control Wizard of Active Directory Users and Computers: for each task
        (Get-OADUCDelegationTask), the entries it needs are set on the container for each account,
        as the wizard of Windows sets them (Reset user passwords: Reset Password and pwdLastSet on
        the descendant users...); those the container has already are left. The tasks of LAPS set
        the entries of the attributes of LAPS the schema of the forest has; Let the computers write
        their own LAPS password is for SELF, without -Principal.

        Each entry is asked first to the add-ons, then written to the audit log (AddPermission).
        -WhatIf says what would be delegated.
    .PARAMETER Identity
        The containers: an organizational unit, a container or the domain, by its distinguished
        name or name; the objects of Get-OADUCObject, piped.
    .PARAMETER Principal
        The users or groups: their name, account name, DOMAIN\name, a well-known name or a SID.
    .PARAMETER Task
        The tasks, as Get-OADUCDelegationTask names them.
    .PARAMETER PassThru
        Gives the delegations of the container to these accounts once done (Get-OADUCDelegation).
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
        Grant-OADUCDelegation -Identity 'OU=Users,OU=Lyon,OU=Sites,DC=corp,DC=contoso,DC=com' -Principal 'GG-Lyon-Helpdesk' -Task ResetUserPasswords, UnlockUsers
    .EXAMPLE
        Grant-OADUCDelegation -Identity 'OU=Workstations,OU=Lyon,OU=Sites,DC=corp,DC=contoso,DC=com' -Principal 'GG-Lyon-Helpdesk' -Task ReadLapsPasswords -WhatIf
    .OUTPUTS
        OADUCDelegation
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/grant-oaducdelegation/
    .LINK
        Revoke-OADUCDelegation
    .LINK
        Get-OADUCDelegationTask
    #>
    [CmdletBinding(SupportsShouldProcess, DefaultParameterSetName = 'Domain')]
    [OutputType([OADUCDelegation])]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline, ValueFromPipelineByPropertyName)]
        [Alias('DistinguishedName')]
        [string]$Identity,

        [string[]]$Principal,

        [Parameter(Mandatory)]
        [ValidateSet('ManageUsers', 'ResetUserPasswords', 'UnlockUsers', 'ReadUsers', 'ManageGroups', 'ModifyGroupMembership', 'ManageComputers', 'ManageGroupPolicyLinks',
            'RsopPlanning', 'RsopLogging', 'ManageInetOrgPersons', 'ResetInetOrgPersonPasswords', 'ReadInetOrgPersons', 'ReadLapsPasswords', 'ExpireLapsPasswords', 'LapsComputerSelf')]
        [string[]]$Task,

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
            $item = Resolve-OADUCDelegationContainer -Directory $Directory -Identity $Identity
            $sids = [System.Collections.Generic.List[string]]::new()
            foreach ($name in $Task) {
                $definition = $script:OADUCDelegationTask[$name]
                $accounts = if ($definition.Self) { @('NT AUTHORITY\SELF') } elseif ($Principal) { $Principal } else { throw "The task $name is delegated to accounts: give -Principal." }
                foreach ($account in $accounts) {
                    $sid = Resolve-OADUCPrincipalSid -Directory $Directory -Principal $account
                    $aces = Get-OADUCDelegationAce -Directory $Directory -Task $name -Sid $sid
                    if ($PSCmdlet.ShouldProcess($item.DistinguishedName, "Delegate '$(Get-OADUCText $definition.Text)' to $account")) {
                        $null = $Directory.AddPermission($item, @($aces))
                        $sids.Add($sid)
                    }
                }
            }
            if ($PassThru -and $sids.Count) { @(Find-OADUCDelegation -Directory $Directory -DistinguishedName $item.DistinguishedName | Where-Object { $sids -contains $_.Sid -and $Task -contains $_.Task }) }
        } catch {
            $PSCmdlet.WriteError([System.Management.Automation.ErrorRecord]::new([System.InvalidOperationException]::new($_.Exception.GetBaseException().Message, $_.Exception), 'OADUCGrantDelegation', 'WriteError', $Identity))
        }
    }
}
