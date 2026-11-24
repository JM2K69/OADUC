function Register-OADUCAddOn {
    <#
    .SYNOPSIS
        Registers an add-on of OADUC: called by the add-on itself when it is imported, with the contract of the add-on points it was built for and its hooks.
    .DESCRIPTION
        An add-on of OADUC is a module named OADUC.<name>, tagged OADUCAddOn in its manifest
        (PrivateData.PSData.Tags), that requires OADUC (RequiredModules). OADUC loads the add-ons
        installed the first time a console or the status bar needs them, in each process; the
        add-on then calls this command from its module, once.

        How the manifest requires OADUC says how both are updated. A minimum version
        (ModuleVersion): the add-on follows the PowerShell Gallery, and the update of OADUC updates
        it too. One version only (RequiredVersion): the package of the add-on brings that OADUC,
        and OADUC no longer offers the updates of the Gallery. An add-on that does not take the
        OADUC loaded is refused before it is imported, so that PowerShell never loads a second
        OADUC for it.

        -Contract is the version of the add-on points the add-on was built for. An add-on built
        for another contract than the one of this version of OADUC is refused: the command throws,
        its import fails, the technical log says why, and the consoles open without it.

        The hooks of the contract 1, each called in a try: an error, or nothing returned, leaves
        what OADUC does as it is.
        - WindowLogo, param($Kind): the path of the image of the windows, Icon (their icon, in
          the title bar and the task bar) or Header (the image of their header, shown in 44 x 44).
        - BeforeChange, param($Directory): called before each change of the directory (the
          objects, the configuration). Its error refuses the change, its message said to the
          account: nothing is written.
        - AuditEntry, param($Entry): the line of the audit log before it is written; what the
          add-on knows of the change goes in $Entry.Details.
        The settings of an add-on for the domain are in AddOns.<name> of the configuration of the
        domain (Get-OADUCAddOnConfiguration, Save-OADUCAddOnConfiguration), kept as they are by
        OADUC. A hook added to the contract keeps it: an add-on built before it works as it did.
    .PARAMETER Name
        The name of the module of the add-on (OADUC.Contoso).
    .PARAMETER Version
        Its version; by default, the one of its manifest (the module being imported has none yet).
    .PARAMETER Contract
        The version of the add-on points it was built for.
    .PARAMETER Edition
        The name the consoles show after that of OADUC (Contoso): OADUC 0.1.0 + Contoso 1.0.0.
        The name of the module by default.
    .PARAMETER WindowLogo
        The hook that gives the image of the windows: param($Kind), Icon or Header; a path.
    .PARAMETER BeforeChange
        The hook called before each change of the directory: param($Directory); an error refuses it.
    .PARAMETER AuditEntry
        The hook that completes a line of the audit log: param($Entry), in $Entry.Details.
    .EXAMPLE
        # In the module of the add-on (OADUC.Contoso.psm1):
        Register-OADUCAddOn -Name 'OADUC.Contoso' -Contract 1 -Edition 'Contoso' -WindowLogo { param($Kind) Join-Path $PSScriptRoot "$Kind.png" }
    .EXAMPLE
        # A ticket needed before each change, written in the audit log.
        Register-OADUCAddOn -Name 'OADUC.Contoso' -Contract 1 -BeforeChange {
            param($Directory)
            if (-not $env:CONTOSO_TICKET) { throw 'Type the ticket of the change first.' }
        } -AuditEntry {
            param($Entry)
            $Entry.Details['Ticket'] = $env:CONTOSO_TICKET
        }
    .OUTPUTS
        OADUC.AddOn
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/register-oaducaddon/
    .LINK
        https://jm2k69.github.io/OADUC/en/technical/add-ons/
    #>
    [CmdletBinding()]
    [OutputType('OADUC.AddOn')]
    param(
        [Parameter(Mandatory)] [ValidatePattern('^OADUC\.\w+$')] [string]$Name,
        [version]$Version,
        [Parameter(Mandatory)] [int]$Contract,
        [string]$Edition,
        [scriptblock]$WindowLogo,
        [scriptblock]$BeforeChange,
        [scriptblock]$AuditEntry
    )

    $core = (Get-OADUCModuleVersion).Version
    # The add-on calls it from its own module: where it is installed, and its manifest.
    $path = if ($PSCmdlet.SessionState.Module) { $PSCmdlet.SessionState.Module.ModuleBase }
    if (-not $Version -and $path) {
        $manifest = Join-Path $path "$Name.psd1"
        if (Test-Path -LiteralPath $manifest -PathType Leaf) { $Version = (Import-PowerShellDataFile -LiteralPath $manifest).ModuleVersion }
    }
    if ($Contract -ne $script:OADUCAddOnContract) {
        $reason = "$Name $Version is built for the contract $Contract of the add-on points, OADUC $core gives the contract $($script:OADUCAddOnContract): install the package of $(if ($Edition) { $Edition } else { $Name }) made for OADUC $core, or the OADUC it was made with."
        Add-OADUCAddOnItem -Name $Name -Version $Version -Edition $Edition -Contract $Contract -State Refused -Reason $reason -Path $path
        throw $reason
    }
    $item = @{
        Name = $Name; Version = $Version; Edition = $Edition; Contract = $Contract; State = 'Loaded'; Path = $path
        WindowLogo = $WindowLogo; BeforeChange = $BeforeChange; AuditEntry = $AuditEntry
    }
    Add-OADUCAddOnItem @item
    Write-OADUCLogEntry -Level Verbose -Source 'Add-ons' -Message "The add-on $Name $Version is loaded (contract $Contract)."
    @($script:OADUCAddOn.Items | Where-Object Name -EQ $Name)[0]
}
