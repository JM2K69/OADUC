function Set-OADUCObjectOwner {
    <#
    .SYNOPSIS
        Gives objects of the directory another owner.
    .DESCRIPTION
        As Owner Change of Advanced Security Settings of Active Directory Users and Computers: the
        owner of the object, the account that may always change its permissions. The domain
        controller decides which owners the account may give: itself or a group it is a member of,
        any account for an administrator of the domain.

        The change is asked first to the add-ons (BeforeChange), then written to the audit log
        (SetOwner), the owner before and after. -WhatIf says what would be changed.
    .PARAMETER Identity
        The objects or containers: their distinguished name, account name or name; the objects of
        Get-OADUCObject and Find-OADUCObject, piped.
    .PARAMETER Owner
        The new owner: its name, account name, DOMAIN\name, a well-known name (Domain Admins,
        BUILTIN\Administrators, in English or in French) or a SID.
    .PARAMETER PassThru
        Gives the permissions of the object once changed (Get-OADUCObjectSecurity).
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
        Set-OADUCObjectOwner -Identity 'OU=Paris,OU=Sites,DC=corp,DC=contoso,DC=com' -Owner 'Domain Admins'
    .OUTPUTS
        OADUCObjectSecurity
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/set-oaducobjectowner/
    .LINK
        Get-OADUCObjectSecurity
    #>
    [CmdletBinding(SupportsShouldProcess, DefaultParameterSetName = 'Domain')]
    [OutputType([OADUCObjectSecurity])]
    param(
        [Parameter(Mandatory, Position = 0, ValueFromPipeline, ValueFromPipelineByPropertyName)]
        [Alias('DistinguishedName')]
        [string]$Identity,

        [Parameter(Mandatory)]
        [string]$Owner,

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
            $sid = Resolve-OADUCPrincipalSid -Directory $Directory -Principal $Owner
            if ($PSCmdlet.ShouldProcess($item.DistinguishedName, "Give it the owner $Owner")) {
                $Directory.SetOwner($item, $sid)
                if ($PassThru) { ConvertTo-OADUCObjectSecurity -Directory $Directory -DistinguishedName $item.DistinguishedName }
            }
        } catch {
            $PSCmdlet.WriteError([System.Management.Automation.ErrorRecord]::new([System.InvalidOperationException]::new($_.Exception.GetBaseException().Message, $_.Exception), 'OADUCSetObjectOwner', 'WriteError', $Identity))
        }
    }
}
