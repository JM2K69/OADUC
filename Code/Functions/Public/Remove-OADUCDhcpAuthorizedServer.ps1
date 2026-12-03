function Remove-OADUCDhcpAuthorizedServer {
    <#
    .SYNOPSIS
        Takes the authorization of a DHCP server out of a domain, as Remove-DhcpServerInDC and
        "Unauthorize" of the DHCP console of Windows do.
    .DESCRIPTION
        Its address is removed from its object in CN=NetServices,CN=Services of the configuration of
        the forest, the object deleted with its last address; the older list of CN=DhcpRoot loses it
        too. The change is asked to the add-ons of the domain and written to its audit log. The DHCP
        server of Windows stops giving addresses once it reads its authorization again.
    .PARAMETER AuthorizedServer
        The server (Get-OADUCDhcpAuthorizedServer).
    .PARAMETER DnsName
        The DNS name of the server, instead of -AuthorizedServer.
    .PARAMETER IPAddress
        Its IPv4 address, with -DnsName.
    .PARAMETER Directory
        The domain (Get-OADUCDirectory, Import-OADUCDirectory), already read.
    .PARAMETER Server
        Domain controller to read the domain from and write to: its DNS name. By default, the
        domain of the computer.
    .PARAMETER Credential
        Account to read the domain with, instead of the current identity (Kerberos).
    .PARAMETER UseSsl
        LDAPS (port 636): the certificate of the server must be trusted by the system.
    .EXAMPLE
        Get-OADUCDhcpAuthorizedServer dhcp-old* | Remove-OADUCDhcpAuthorizedServer
    .EXAMPLE
        Remove-OADUCDhcpAuthorizedServer -DnsName dhcp1.contoso.com -IPAddress 10.0.0.20 -WhatIf
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/remove-oaducdhcpauthorizedserver/
    .LINK
        Add-OADUCDhcpAuthorizedServer
    #>
    [CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High', DefaultParameterSetName = 'Domain')]
    param(
        [Parameter(Position = 0, ValueFromPipeline)]
        [OADUCDhcpAuthorizedServer]$AuthorizedServer,

        [string]$DnsName,

        [string]$IPAddress,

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
        try { $Directory = Resolve-OADUCCommandDirectory -Directory $Directory -BoundParameters $PSBoundParameters }
        catch { $PSCmdlet.ThrowTerminatingError([System.Management.Automation.ErrorRecord]::new([System.InvalidOperationException]::new($_.Exception.GetBaseException().Message, $_.Exception), 'OADUCRemoveDhcpAuthorizedServer', 'ReadError', $null)) }
    }
    process {
        try {
            $name = if ($AuthorizedServer) { $AuthorizedServer.DnsName } else { $DnsName }
            $address = if ($AuthorizedServer) { $AuthorizedServer.IPAddress } else { $IPAddress }
            if (-not $name -or -not $address) { throw 'The server is required: -AuthorizedServer, or -DnsName and -IPAddress.' }
            if (-not $PSCmdlet.ShouldProcess("$name ($address)", 'Unauthorize the DHCP server')) { return }
            Set-OADUCDhcpAuthorization -Directory $Directory -DnsName $name -IPAddress $address -Remove
        } catch {
            $PSCmdlet.WriteError([System.Management.Automation.ErrorRecord]::new([System.InvalidOperationException]::new($_.Exception.GetBaseException().Message, $_.Exception), 'OADUCRemoveDhcpAuthorizedServer', 'WriteError', $AuthorizedServer))
        }
    }
}
