function Get-OADUCLapsPassword {
    <#
    .SYNOPSIS
        The LAPS password of computers: the password of their local administrator, as LAPS keeps it.
    .DESCRIPTION
        As the LAPS tab of Active Directory Users and Computers and Get-LapsADPassword: the password
        Windows LAPS keeps in the computer object (msLAPS-Password: its account, the time it was
        set, the password; msLAPS-EncryptedPassword when it is encrypted), else the one of legacy
        Microsoft LAPS (ms-Mcs-AdmPwd), and when it expires. Windows and Samba AD domains, read over
        LDAP from Windows and Linux.

        The passwords are confidential attributes: only the accounts given the right read them (by
        default, the administrators of the domain). A computer without a password the account may
        read is an error that says why. The password is a SecureString, its text with -AsPlainText.
        Each read that gives a password goes to the audit log (ReadLapsPassword), never the password.

        An encrypted password (msLAPS-EncryptedPassword, DPAPI-NG) is given without its password:
        OADUC does not decrypt it yet.
    .PARAMETER Identity
        The computers: their distinguished name, account name (PC01$) or name; the objects of
        Get-OADUCObject and Find-OADUCObject, piped.
    .PARAMETER AsPlainText
        The password as a text, not a SecureString.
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
        Get-OADUCLapsPassword -Identity PAR-WS-001 -AsPlainText
    .EXAMPLE
        # Linux, Samba AD: a Kerberos ticket first
        kinit administrator@HARDENBOX.LABO
        Get-OADUCObject -Server dc.hardenbox.labo -Container 'OU=Workstations,DC=hardenbox,DC=labo' -Type Computer |
            Where-Object LapsKind | Get-OADUCLapsPassword -Server dc.hardenbox.labo | Format-Table ComputerName, Account, ExpirationTime, Source
    .OUTPUTS
        OADUC.LapsPassword
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/get-oaduclapspassword/
    .LINK
        Set-OADUCLapsPasswordExpiration
    #>
    [CmdletBinding(DefaultParameterSetName = 'Domain')]
    [OutputType('OADUC.LapsPassword')]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline, ValueFromPipelineByPropertyName)]
        [Alias('DistinguishedName')]
        [string]$Identity,

        [switch]$AsPlainText,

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
            $laps = $Directory.ReadLapsPassword($Directory.FindObject($Identity))
            if ($laps.IsEncrypted -and -not $laps.Password) { Write-Warning "The LAPS password of $($laps.ComputerName) is encrypted (msLAPS-EncryptedPassword): OADUC does not decrypt it yet." }
            ConvertTo-OADUCLapsPasswordOutput -Laps $laps -AsPlainText:$AsPlainText
        } catch {
            $PSCmdlet.WriteError([System.Management.Automation.ErrorRecord]::new([System.InvalidOperationException]::new($_.Exception.GetBaseException().Message, $_.Exception), 'OADUCGetLapsPassword', 'ReadError', $Identity))
        }
    }
}
