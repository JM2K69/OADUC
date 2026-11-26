function Get-OADUCObjectSecurity {
    <#
    .SYNOPSIS
        The permissions of objects of the directory: their owner and the entries of their DACL, in
        words.
    .DESCRIPTION
        As the Security tab of Active Directory Users and Computers (Advanced Security Settings):
        the owner of the object, whether it inherits the permissions of its container, and each
        access control entry of its DACL: the account (CORP\Helpdesk, NT AUTHORITY\SYSTEM...),
        Allow or Deny, the access in words (Full control, Read, Reset Password, Create User
        objects, Read and write Personal Information...), what it applies to (This object only,
        Descendant User objects...), and for an inherited entry the container it comes from.

        The names of the classes, attributes, property sets, extended rights and validated writes
        are read once from the schema and the extended rights of the forest; the accounts from the
        domain. Windows and Samba AD domains, read over LDAP from Windows and Linux.
    .PARAMETER Identity
        The objects or containers: their distinguished name, account name or name; the objects of
        Get-OADUCObject and Find-OADUCObject, piped.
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
        (Get-OADUCObjectSecurity -Identity 'OU=Paris,OU=Sites,DC=corp,DC=contoso,DC=com').Permissions |
            Format-Table Type, Principal, Access, AppliesTo, InheritedFrom
    .EXAMPLE
        Get-OADUCObjectSecurity -Server dc.hardenbox.labo -Identity amartin | Select-Object Owner, InheritanceEnabled
    .OUTPUTS
        OADUCObjectSecurity
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/get-oaducobjectsecurity/
    .LINK
        Get-OADUCObjectPermission
    #>
    [CmdletBinding(DefaultParameterSetName = 'Domain')]
    [OutputType([OADUCObjectSecurity])]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline, ValueFromPipelineByPropertyName)]
        [Alias('DistinguishedName')]
        [string]$Identity,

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
            $security = ConvertTo-OADUCObjectSecurity -Directory $Directory -DistinguishedName $item.DistinguishedName -Source
            $security.Name = $item.Name
            $security
        } catch {
            $PSCmdlet.WriteError([System.Management.Automation.ErrorRecord]::new([System.InvalidOperationException]::new($_.Exception.GetBaseException().Message, $_.Exception), 'OADUCGetObjectSecurity', 'ReadError', $Identity))
        }
    }
}
