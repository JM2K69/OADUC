function Set-OADUCAccountPassword {
    <#
    .SYNOPSIS
        Resets the password of a user, as Reset Password of Active Directory Users and Computers.
    .DESCRIPTION
        Gives a user a new password: the one of -NewPassword, or one generated (-Generate, as
        New-OADUCPassword -Identity: at least as long as the policy of the user asks, its PSO else
        the policy of the domain). With -ChangePasswordAtLogon, the user must change it at its next
        logon; with -Unlock, its account is unlocked too. The domain controller checks the password
        against the policy of the user, and refuses it as a whole.

        Written to the domain controller the domain is read from, over an encrypted connection
        (Kerberos signed and sealed, or -UseSsl), then to the audit log, which says that the
        password was reset, never the password; an add-on may refuse it (BeforeChange).

        With -Generate, the password generated is given in the output (Password), once: give it to
        the user through a channel of your own.
    .PARAMETER Identity
        The user: distinguished name, account name (DOMAIN\name too), user principal name or name;
        or an object of Get-OADUCObject or Find-OADUCObject, piped.
    .PARAMETER NewPassword
        The new password.
    .PARAMETER Generate
        A password generated, as New-OADUCPassword -Identity; -Kind Passphrase for a passphrase.
    .PARAMETER Kind
        With -Generate: Password or Passphrase (Password.Kind of the configuration by default).
    .PARAMETER ChangePasswordAtLogon
        The user must change the password at its next logon.
    .PARAMETER Unlock
        Unlocks the account too.
    .PARAMETER PassThru
        Gives the user changed (with -NewPassword).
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
        Set-OADUCAccountPassword -Identity amartin -NewPassword (Read-Host -AsSecureString 'New password') -ChangePasswordAtLogon
    .EXAMPLE
        # A passphrase generated, the account unlocked: the output says it once
        Set-OADUCAccountPassword -Identity amartin -Generate -Kind Passphrase -ChangePasswordAtLogon -Unlock
    .OUTPUTS
        OADUC.GeneratedPassword
        OADUCUser
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/set-oaducaccountpassword/
    .LINK
        New-OADUCPassword
    .LINK
        Unlock-OADUCAccount
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium', DefaultParameterSetName = 'Password')]
    [OutputType('OADUC.GeneratedPassword', 'OADUCUser')]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipelineByPropertyName)]
        [Alias('DistinguishedName')]
        [string]$Identity,

        [Parameter(Mandatory, ParameterSetName = 'Password')]
        [securestring]$NewPassword,

        [Parameter(Mandatory, ParameterSetName = 'Generate')]
        [switch]$Generate,

        [Parameter(ParameterSetName = 'Generate')]
        [ValidateSet('Password', 'Passphrase')]
        [string]$Kind,

        [switch]$ChangePasswordAtLogon,

        [switch]$Unlock,

        [Parameter(ParameterSetName = 'Password')]
        [switch]$PassThru,

        [OADUCDirectory]$Directory,

        [string]$Server,

        [pscredential]$Credential,

        [switch]$UseSsl
    )

    begin {
        if ($Directory -and ($Server -or $Credential -or $UseSsl)) { throw 'Give the domain (-Directory), or where to read it (-Server, -Credential, -UseSsl), not both.' }
        $Directory = Resolve-OADUCCommandDirectory -Directory $Directory -BoundParameters $PSBoundParameters
        Use-OADUCDomainConfiguration -Directory $Directory
    }
    process {
        try {
            $account = $Directory.FindAccount($Identity)
            if (-not $PSCmdlet.ShouldProcess($account.DistinguishedName, 'Reset the password')) { return }
            $password = $NewPassword
            if ($Generate) {
                $options = @{ Directory = $Directory; Identity = $account.DistinguishedName; AsSecureString = $true }
                if ($Kind) { $options.Kind = $Kind }
                $password = New-OADUCPassword @options
            }
            $Directory.ResetPassword($account, $password, [bool]$ChangePasswordAtLogon, [bool]$Unlock)
            if ($Generate) {
                [pscustomobject]@{
                    PSTypeName = 'OADUC.GeneratedPassword'
                    Name = $account.Name
                    SamAccountName = $account.SamAccountName
                    Password = [System.Net.NetworkCredential]::new('', $password).Password
                    MustChangePassword = [bool]$ChangePasswordAtLogon
                    DistinguishedName = $account.DistinguishedName
                }
            } elseif ($PassThru) {
                $account
            }
        } catch {
            $PSCmdlet.WriteError([System.Management.Automation.ErrorRecord]::new([System.InvalidOperationException]::new($_.Exception.GetBaseException().Message, $_.Exception), 'OADUCSetAccountPassword', 'WriteError', $Identity))
        }
    }
}
