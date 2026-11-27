function Show-OADUCDnsManager {
    <#
    .SYNOPSIS
        Opens the console of the DNS of a domain, as the DNS Manager of Windows, on Windows and Linux.
    .DESCRIPTION
        The zones of the domain integrated in Active Directory and their records, read over LDAP
        for Windows and Samba AD domains alike: the tree of the domain (its forward and reverse
        lookup zones, the folders of a zone as the DNS Manager shows them: _msdcs, _sites, _tcp...)
        and the list of the node selected (the zones of a group, the folders and records of a zone:
        Name, Type, Data, Timestamp; a double-click on a zone or a folder opens it). The line under
        the name of a zone says its type, to which DNS servers it is replicated, its dynamic updates
        and the aging of its records.

        Refresh (F5) reads the domain again. When the computer is in no domain and no -Server is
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
    .PARAMETER Zone
        A zone to open on, by its name.
    .PARAMETER Language
        Language of the interface: en-US, or a language of Resources/Strings (fr-FR); by default the
        language of the session, English when the module has no translation for it.
    .EXAMPLE
        Show-OADUCDnsManager
    .EXAMPLE
        # Linux, Samba AD: a Kerberos ticket first
        kinit administrator@HARDENBOX.LABO
        Show-OADUCDnsManager -Server dc.hardenbox.labo -Zone hardenbox.labo
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/show-oaducdnsmanager/
    .LINK
        Get-OADUCDnsZone
    .LINK
        Get-OADUCDnsRecord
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

        [string]$Zone,

        [string]$Language = [cultureinfo]::CurrentUICulture.Name
    )

    $Language = Set-OADUCLanguage -Language $Language
    $parameters = @{}
    foreach ($name in 'Server', 'Credential', 'UseSsl') { if ($PSBoundParameters.ContainsKey($name)) { $parameters[$name] = $PSBoundParameters[$name] } }
    $window = @{ Language = $Language; DomainParameters = $parameters }
    if ($Zone) { $window.Zone = $Zone }
    if ($Directory) {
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
    Start-OADUCDnsManagerWindow @window
}
