function Get-OADUCAuditLog {
    <#
    .SYNOPSIS
        What the consoles and the commands changed in the domain: the audit log.
    .DESCRIPTION
        Each change the domain accepted, from the console or a command, is a line of the audit
        log: when, by which account, from which computer, on which domain controller, what and on
        what (an object of the directory, a container, the configuration). The log is in
        Audit.Path of the configuration of the domain (a share the administrators write, the same
        for every console); by default in the folder Audit of the data of the account. Newest
        first. Each entry is checked: Check says whether its line is chained to the previous one
        of its file, in the folder of its tier, in a file of its account.
    .PARAMETER Path
        Folder of the audit log; Audit.Path of the configuration by default.
    .PARAMETER Domain
        Domain whose changes are listed; all of them by default.
    .PARAMETER Name
        Name of an object (* and ? make a pattern): only its changes.
    .PARAMETER Action
        Only these actions (SaveConfiguration, InitializeAuditShare, PurgeAuditLog); * and ? make
        a pattern.
    .PARAMETER Account
        Only the changes of this account (* and ? make a pattern).
    .PARAMETER After
        Only the changes after this date.
    .PARAMETER Before
        Only the changes before this date.
    .EXAMPLE
        Get-OADUCAuditLog -Path \\files\ad-audit -After (Get-Date).AddDays(-7) | Format-Table Time, Account, Action, Target
    .EXAMPLE
        Get-OADUCAuditLog -Action SaveConfiguration
    .OUTPUTS
        OADUC.AuditEntry
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/get-oaducauditlog/
    #>
    [CmdletBinding()]
    [OutputType('OADUC.AuditEntry')]
    param(
        [string]$Path,
        [string]$Domain,
        [string]$Name,
        [string[]]$Action,
        [string]$Account,
        [datetime]$After,
        [datetime]$Before
    )

    if (-not $Path) { $Path = Get-OADUCAuditPath }
    foreach ($entry in @(Read-OADUCAuditEntry -Path $Path -Domain $Domain)) {
        if ($Name -and -not (Test-OADUCNameMatch -Name $entry.ObjectName -Pattern $Name)) { continue }
        if ($Action -and -not @($Action | Where-Object { Test-OADUCNameMatch -Name $entry.Action -Pattern $_ }).Count) { continue }
        if ($Account -and -not (Test-OADUCNameMatch -Name $entry.Account -Pattern $Account)) { continue }
        if ($PSBoundParameters.ContainsKey('After') -and $entry.Time -le $After.ToUniversalTime()) { continue }
        if ($PSBoundParameters.ContainsKey('Before') -and $entry.Time -ge $Before.ToUniversalTime()) { continue }
        $entry
    }
}
