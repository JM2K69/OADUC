function Start-OADUC {
    <#
    .SYNOPSIS
        Opens the launcher of OADUC: a tile for each graphical console of the module.
    .DESCRIPTION
        A window with a tile for each console of OADUC: the users and computers
        (Show-OADUCUsersAndComputers), the fine-grained password policies
        (Show-OADUCPasswordSettings), the delegation and its roles (Show-OADUCDelegation), the DNS
        (Show-OADUCDnsManager), the DHCP (Show-OADUCDhcpManager), the audit log (Show-OADUCAuditLog)
        and the configuration of the domain (Show-OADUCConfiguration); LAPS is in the properties of
        a computer.
        A click on a tile opens the console with its default parameters, in the language of the
        launcher, chosen in its list of languages and kept for the next time. Each console runs in
        a PowerShell process of its own (the same pwsh and OADUC, without the profile): several
        consoles can be open at once, one that fails does not close the others, and they stay open
        once the launcher is closed; the tile of an open console is disabled until its window is
        closed. The theme (Dark mode / Light mode) is kept in the settings of the user, and the open
        consoles follow it. To give a console parameters (-Server, -Credential, -Path...), run its
        command instead. About gives the version of OADUC installed and the folder it runs from,
        and links to its documentation and its source code.

        Hosted on Avalonia UI under PowerShell 7.4+; the runtime is downloaded from nuget.org at
        the first start. The call blocks until the launcher is closed.
    .PARAMETER Language
        Language of the interface: en-US, or a language of Resources/Strings (fr-FR); by default the
        one last chosen in the launcher, else the language of the session, English when the module
        has no translation for it.
    .EXAMPLE
        Start-OADUC
    .EXAMPLE
        Start-OADUC -Language fr-FR
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/start-oaduc/
    .LINK
        Show-OADUCUsersAndComputers
    .LINK
        Show-OADUCAuditLog
    #>
    [CmdletBinding()]
    param(
        [string]$Language
    )

    if (-not $PSBoundParameters.ContainsKey('Language')) {
        $Language = (Get-OADUCUserSetting).Language
        if (-not $Language) { $Language = [cultureinfo]::CurrentUICulture.Name }
    }
    $Language = Set-OADUCLanguage -Language $Language
    Start-OADUCLauncherWindow -Tools (Get-OADUCLauncherTool) -Language $Language
}
