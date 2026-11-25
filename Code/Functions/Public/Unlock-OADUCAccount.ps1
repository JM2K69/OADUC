function Unlock-OADUCAccount {
    <#
    .SYNOPSIS
        Unlocks a user locked out by its failed logons.
    .DESCRIPTION
        As "Unlock account" of the Account page of Active Directory Users and Computers: the
        lockoutTime of the user is set to 0, it can log on again before the end of its lockout
        duration. Written to the domain controller the domain is read from, then to the audit log;
        an add-on may refuse it (BeforeChange).
    .PARAMETER Identity
        The user: distinguished name, account name (DOMAIN\name too), user principal name or name;
        or an object of Get-OADUCObject or Find-OADUCObject, piped.
    .PARAMETER PassThru
        Gives the user changed.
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
        Unlock-OADUCAccount -Identity amartin
    .EXAMPLE
        # Every user locked out of a container
        Get-OADUCObject -Directory $domain -Container "CN=Users,$($domain.Domain.DistinguishedName)" -Type User |
            Where-Object LockoutTime | Unlock-OADUCAccount -Directory $domain
    .OUTPUTS
        OADUCUser
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/unlock-oaducaccount/
    .LINK
        Set-OADUCAccountPassword
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium', DefaultParameterSetName = 'Domain')]
    [OutputType([OADUCUser])]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipelineByPropertyName)]
        [Alias('DistinguishedName')]
        [string]$Identity,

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
            $account = $Directory.FindAccount($Identity)
            if ($PSCmdlet.ShouldProcess($account.DistinguishedName, 'Unlock the account')) {
                $Directory.UnlockAccount($account)
                if ($PassThru) { $account }
            }
        } catch {
            $PSCmdlet.WriteError([System.Management.Automation.ErrorRecord]::new([System.InvalidOperationException]::new($_.Exception.GetBaseException().Message, $_.Exception), 'OADUCUnlockAccount', 'WriteError', $Identity))
        }
    }
}
