function Set-OADUCObject {
    <#
    .SYNOPSIS
        Changes an object or a container: its protection from accidental deletion.
    .DESCRIPTION
        Protects an object or a container from accidental deletion, or no longer, as "Protect object
        from accidental deletion" of its properties in Active Directory Users and Computers: an
        explicit ACE denies Everyone to delete it (and the objects of its container). Written to the
        domain controller the domain is read from, then to the audit log; an add-on may refuse it
        (BeforeChange).
    .PARAMETER Identity
        The object: distinguished name, account name (DOMAIN\name too), user principal name or name;
        or the objects of Get-OADUCObject or Find-OADUCObject, piped.
    .PARAMETER ProtectedFromAccidentalDeletion
        $true: protected from accidental deletion; $false: no longer.
    .PARAMETER PassThru
        Gives the object changed.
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
        Set-OADUCObject -Identity "OU=Staging,$($domain.Domain.DistinguishedName)" -ProtectedFromAccidentalDeletion $false
    .OUTPUTS
        OADUCObject
        OADUCContainer
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/set-oaducobject/
    .LINK
        Remove-OADUCObject
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium', DefaultParameterSetName = 'Domain')]
    [OutputType('OADUCObject', 'OADUCContainer')]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipelineByPropertyName)]
        [Alias('DistinguishedName')]
        [string]$Identity,

        [Parameter(Mandatory)]
        [bool]$ProtectedFromAccidentalDeletion,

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
            $item = $Directory.FindObject($Identity)
            $what = if ($ProtectedFromAccidentalDeletion) { 'Protect from accidental deletion' } else { 'Clear the protection from accidental deletion' }
            if ($PSCmdlet.ShouldProcess($item.DistinguishedName, $what)) {
                $Directory.SetDeletionProtection($item, $ProtectedFromAccidentalDeletion)
                if ($PassThru) { $item }
            }
        } catch {
            $PSCmdlet.WriteError([System.Management.Automation.ErrorRecord]::new([System.InvalidOperationException]::new($_.Exception.GetBaseException().Message, $_.Exception), 'OADUCSetObject', 'WriteError', $Identity))
        }
    }
}
