function Remove-OADUCObject {
    <#
    .SYNOPSIS
        Deletes an object or a container, as Delete of Active Directory Users and Computers.
    .DESCRIPTION
        Deletes an object (a user, a group, a computer, a contact) or a container. One protected
        from accidental deletion is refused (Set-OADUCObject -ProtectedFromAccidentalDeletion
        $false first), and a container that holds objects unless -Recursive: then with all of them
        (the tree delete of the domain controller, which refuses it when one of them is protected).
        The domain controller refuses the objects of the system. Written to the domain controller
        the domain is read from, then to the audit log; an add-on may refuse it (BeforeChange).

        It asks to confirm: -Confirm:$false not to.
    .PARAMETER Identity
        The object: distinguished name, account name (DOMAIN\name too), user principal name or name;
        or the objects of Get-OADUCObject or Find-OADUCObject, piped.
    .PARAMETER Recursive
        A container is deleted with all of the objects it contains.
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
        Remove-OADUCObject -Identity "CN=Paul Lambert (supplier),OU=Users,OU=Paris,OU=Sites,$($domain.Domain.DistinguishedName)"
    .EXAMPLE
        # An organizational unit and what it holds, its protection cleared first
        $unit = "OU=Staging,$($domain.Domain.DistinguishedName)"
        Set-OADUCObject -Directory $domain -Identity $unit -ProtectedFromAccidentalDeletion $false
        Remove-OADUCObject -Directory $domain -Identity $unit -Recursive -Confirm:$false
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/remove-oaducobject/
    .LINK
        Set-OADUCObject
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High', DefaultParameterSetName = 'Domain')]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipelineByPropertyName)]
        [Alias('DistinguishedName')]
        [string]$Identity,

        [switch]$Recursive,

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
            if ($PSCmdlet.ShouldProcess($item.DistinguishedName, $(if ($Recursive) { 'Delete with all of the objects it contains' } else { 'Delete' }))) {
                $Directory.RemoveObject($item, [bool]$Recursive)
            }
        } catch {
            $PSCmdlet.WriteError([System.Management.Automation.ErrorRecord]::new([System.InvalidOperationException]::new($_.Exception.GetBaseException().Message, $_.Exception), 'OADUCRemoveObject', 'WriteError', $Identity))
        }
    }
}
