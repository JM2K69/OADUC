function Remove-OADUCFineGrainedPasswordPolicy {
    <#
    .SYNOPSIS
        Deletes fine-grained password policies (PSO) of the domain.
    .DESCRIPTION
        The users the PSO applied to get the next PSO that concerns them, or the password policy of
        the domain. As in the Active Directory Administrative Center, a PSO protected from
        accidental deletion is kept: clear its protection first (Set-OADUCFineGrainedPasswordPolicy
        -ProtectedFromAccidentalDeletion $false). Asks to confirm.

        The deletion is made on the domain controller the domain is read from, then written to the
        audit log (RemovePasswordPolicy); an add-on may refuse it.
    .PARAMETER Name
        Names of the PSOs (* and ? make a pattern).
    .PARAMETER Directory
        The domain (Get-OADUCDirectory, Import-OADUCDirectory), already read.
    .PARAMETER Server
        Domain controller to read the domain from and write to: its DNS name. By default, the domain
        of the computer.
    .PARAMETER Credential
        Account to read the domain with, instead of the current identity (Kerberos).
    .PARAMETER UseSsl
        LDAPS (port 636): the certificate of the server must be trusted by the system.
    .EXAMPLE
        Remove-OADUCFineGrainedPasswordPolicy -Name 'PSO - Old'
    .EXAMPLE
        Set-OADUCFineGrainedPasswordPolicy -Name 'PSO - Old' -ProtectedFromAccidentalDeletion $false
        Remove-OADUCFineGrainedPasswordPolicy -Name 'PSO - Old' -Confirm:$false
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/remove-oaducfinegrainedpasswordpolicy/
    .LINK
        Set-OADUCFineGrainedPasswordPolicy
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High', DefaultParameterSetName = 'Domain')]
    param(
        [Parameter(Mandatory, Position = 0)]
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
    $store = Get-OADUCPasswordPolicyStore -Directory $Directory
    foreach ($policy in @(Find-OADUCPasswordPolicy -Store $store -Name $Name)) {
        if (-not $PSCmdlet.ShouldProcess("password settings object '$($policy.Name)' of $($store.DomainName)", 'Delete it')) { continue }
        try {
            $store.RemovePolicy($policy)
        } catch {
            $PSCmdlet.WriteError([System.Management.Automation.ErrorRecord]::new([System.InvalidOperationException]::new("The password settings object '$($policy.Name)' is not deleted: $($_.Exception.GetBaseException().Message)", $_.Exception), 'OADUCRemoveFineGrainedPasswordPolicy', 'WriteError', $policy.Name))
        }
    }
}
