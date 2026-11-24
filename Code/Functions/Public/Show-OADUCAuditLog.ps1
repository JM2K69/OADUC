function Show-OADUCAuditLog {
    <#
    .SYNOPSIS
        Cross-platform (Windows/Linux/macOS) graphical audit log: what the consoles and the commands
        changed in the domain.
    .DESCRIPTION
        The audit log of OADUC (Get-OADUCAuditLog) in a window: each change the domain accepted, from
        a console or a command, newest first, with when, which account, from which computer, on
        which domain controller, what and on what (a user, a group, a computer, an organizational
        unit, the configuration).

        - Filters: the period (the last 24 hours, 7 days, 30 days, everything), the domain, the
          action, a search in every text of a change (account, object, computer, details).
        - The details of the selected change: everything the log keeps of it, and what the check
          of its line found (verified, altered, another tier, another owner).
        - The changes shown exported to a CSV file.

        The log is read from Audit.Path of the configuration of the domain (a share the
        administrators write, the same for every console): the domain is read once the window is
        shown (-Server, else the domain of the computer); without a domain, or when its
        configuration sets no folder, the folder Audit of the data of the account. -Path reads
        another folder. The log is on by default: Audit.Enabled = $false in the configuration of
        the domain stops it.

        Hosted on Avalonia UI under PowerShell 7.4+, as Start-OADUC; the call blocks until the
        window is closed.
    .PARAMETER Path
        Folder of the audit log, instead of Audit.Path of the configuration of the domain.
    .PARAMETER Directory
        The domain (Get-OADUCDirectory), already read: its configuration gives the folder of the log.
    .PARAMETER Server
        Domain controller to read the configuration of the domain from: its DNS name. By default, the
        domain of the computer.
    .PARAMETER Credential
        Account to read the domain with, instead of the current identity (Kerberos).
    .PARAMETER UseSsl
        LDAPS (port 636): the certificate of the server must be trusted by the system.
    .PARAMETER Language
        Language of the interface: en-US, or a language of Resources/Strings (fr-FR); by default the
        language of the session, English when the module has no translation for it.
    .EXAMPLE
        Show-OADUCAuditLog
    .EXAMPLE
        Show-OADUCAuditLog -Path \\files\oaduc-audit
    .EXAMPLE
        # Linux, Samba AD: Kerberos ticket first
        kinit administrator@HARDENBOX.LABO
        Show-OADUCAuditLog -Server dc.hardenbox.labo
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/show-oaducauditlog/
    .LINK
        Get-OADUCAuditLog
    #>
    [CmdletBinding(DefaultParameterSetName = 'Domain')]
    param(
        [string]$Path,

        [Parameter(Mandatory, ParameterSetName = 'Directory')]
        [OADUCDirectory]$Directory,

        [Parameter(ParameterSetName = 'Domain')]
        [string]$Server,

        [Parameter(ParameterSetName = 'Domain')]
        [pscredential]$Credential,

        [Parameter(ParameterSetName = 'Domain')]
        [switch]$UseSsl,

        [string]$Language = [cultureinfo]::CurrentUICulture.Name
    )

    $Language = Set-OADUCLanguage -Language $Language
    $parameters = @{}
    foreach ($name in 'Server', 'Credential', 'UseSsl') {
        if ($PSBoundParameters.ContainsKey($name)) { $parameters[$name] = $PSBoundParameters[$name] }
    }
    $window = @{ DomainParameters = $parameters; Language = $Language }
    if ($Directory) { $window.Directory = $Directory }
    if ($Path) { $window.Path = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Path) }
    Start-OADUCAuditLogWindow @window
}
