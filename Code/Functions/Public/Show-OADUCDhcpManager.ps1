function Show-OADUCDhcpManager {
    <#
    .SYNOPSIS
        Opens the console of the DHCP servers of a domain, as the DHCP console of Windows, on Windows and Linux.
    .DESCRIPTION
        The DHCP servers of the domain: those of Windows Server authorized in its Active Directory,
        and the servers of Kea and ISC dhcpd of Dhcp.Servers of its configuration (Register-
        OADUCDhcpServer). The tree: the servers, their scopes and server options; a scope its address
        pool, address leases, reservations (each with its options) and scope options. The list:
        what the node selected holds, its columns those of its kind (a double-click on a server, a
        scope, a folder or a reservation opens it).

        A right-click gives what can be done where it is clicked: New Scope, New Exclusion Range,
        New Reservation, Add to Reservation (a lease), Configure Options, Activate and Deactivate (a
        scope of Windows), Credentials (the password of the API of Kea, the key of OMAPI of ISC
        dhcpd, kept for the session), Authorize a DHCP Server and Unauthorize (Windows), Delete and
        Properties. Each change goes through the commands of OADUC: the add-ons of the domain are
        asked first, and the change is written to its audit log.

        Refresh (F5) reads the servers again. When the computer is in no domain and no -Server is
        given, the sample domain of OADUC is shown, as a demonstration.

        Hosted on Avalonia UI under PowerShell 7.4+, as Start-OADUC; the call blocks until the
        window is closed.
    .PARAMETER Server
        Domain controller to read the domain from: its DNS name. By default, the domain of the
        computer.
    .PARAMETER Credential
        Account to read the domain with, instead of the current identity (Kerberos).
    .PARAMETER UseSsl
        LDAPS (port 636): the certificate of the server must be trusted by the system.
    .PARAMETER Directory
        The domain (Get-OADUCDirectory, Import-OADUCDirectory), already read.
    .PARAMETER DhcpServer
        The DHCP servers to show instead of those of the domain (Get-OADUCDhcpServer): a server of
        Kea or ISC dhcpd outside a domain, for instance.
    .PARAMETER Language
        Language of the interface: en-US, or a language of Resources/Strings (fr-FR); by default the
        language of the session, English when the module has no translation for it.
    .EXAMPLE
        Show-OADUCDhcpManager
    .EXAMPLE
        # Linux, a DHCP server of Windows: a Kerberos ticket first
        kinit administrator@CONTOSO.COM
        Show-OADUCDhcpManager -Server dc1.contoso.com
    .EXAMPLE
        Show-OADUCDhcpManager -DhcpServer (Get-OADUCDhcpServer -KeaUri http://kea1:8000/ -KeaCredential (Get-Credential kea-api))
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/show-oaducdhcpmanager/
    .LINK
        Get-OADUCDhcpServer
    .LINK
        Get-OADUCDhcpScope
    .LINK
        Start-OADUC
    #>
    [CmdletBinding(DefaultParameterSetName = 'Domain')]
    param(
        [Parameter(ParameterSetName = 'Domain')]
        [string]$Server,

        [Parameter(ParameterSetName = 'Domain')]
        [pscredential]$Credential,

        [Parameter(ParameterSetName = 'Domain')]
        [switch]$UseSsl,

        [Parameter(Mandatory, ParameterSetName = 'Directory')]
        [OADUCDirectory]$Directory,

        [Parameter(Mandatory, ParameterSetName = 'DhcpServer')]
        [OADUCDhcpServer[]]$DhcpServer,

        [string]$Language = [cultureinfo]::CurrentUICulture.Name
    )

    $Language = Set-OADUCLanguage -Language $Language
    $parameters = @{}
    foreach ($name in 'Server', 'Credential', 'UseSsl') { if ($PSBoundParameters.ContainsKey($name)) { $parameters[$name] = $PSBoundParameters[$name] } }
    $window = @{ Language = $Language; DomainParameters = $parameters }
    if ($DhcpServer) {
        $window.DhcpServer = $DhcpServer
        $window.Directory = @($DhcpServer | ForEach-Object { $_.Directory } | Where-Object { $_ })[0]
    } elseif ($Directory) {
        $window.Directory = $Directory
    } elseif ($Server -or (Get-OADUCPlatform).DomainName) {
        try {
            $window.Directory = Get-OADUCDirectory @parameters -ErrorAction Stop
        } catch {
            $window.DirectoryError = $_.Exception.GetBaseException().Message
        }
    } else {
        # No domain: the sample of OADUC, as a demonstration.
        $sample = Import-OADUCDirectory -Path (Join-Path $PSScriptRoot 'Samples' 'Directory.sample.json')
        $sample.IsDemonstration = $true
        $window.Directory = $sample
    }
    Start-OADUCDhcpManagerWindow @window
}
