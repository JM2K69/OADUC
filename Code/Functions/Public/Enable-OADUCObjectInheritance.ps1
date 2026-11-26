function Enable-OADUCObjectInheritance {
    <#
    .SYNOPSIS
        Lets objects of the directory inherit the permissions of their container again.
    .DESCRIPTION
        As Enable inheritance of Advanced Security Settings of Active Directory Users and
        Computers: the entries the containers above pass on apply to the object again, beside those
        set on it (the entries kept when the inheritance was disabled stay its own). An object that
        inherits already is left as it is.

        The change is asked first to the add-ons (BeforeChange), then written to the audit log
        (SetInheritance). -WhatIf says what would be changed.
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
        Enable-OADUCObjectInheritance -Identity 'OU=Tier 1,DC=corp,DC=contoso,DC=com'
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/enable-oaducobjectinheritance/
    .LINK
        Disable-OADUCObjectInheritance
    .LINK
        Get-OADUCObjectSecurity
    #>
    [CmdletBinding(SupportsShouldProcess, DefaultParameterSetName = 'Domain')]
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
            if ($PSCmdlet.ShouldProcess($item.DistinguishedName, 'Enable the inheritance of the permissions')) { $Directory.SetInheritance($item, $true, $false) }
        } catch {
            $PSCmdlet.WriteError([System.Management.Automation.ErrorRecord]::new([System.InvalidOperationException]::new($_.Exception.GetBaseException().Message, $_.Exception), 'OADUCEnableObjectInheritance', 'WriteError', $Identity))
        }
    }
}
