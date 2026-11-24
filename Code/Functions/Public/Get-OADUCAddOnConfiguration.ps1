function Get-OADUCAddOnConfiguration {
    <#
    .SYNOPSIS
        Gives the settings of an add-on for the domain: AddOns.<name> of the configuration of the domain.
    .DESCRIPTION
        An add-on of OADUC keeps its settings for the domain in the configuration of the domain, in
        AddOns.<Name>: every console of the domain reads them, only an administrator of the domain
        writes them (Save-OADUCAddOnConfiguration). OADUC keeps them as they are: the add-on checks
        its own.

        Without -Directory, the configuration in use: the one of the last domain read (the console,
        Get-OADUCDirectory, or a command given -Directory). With -Directory, the configuration of
        its domain.

        The result is a copy of the settings, a hashtable: empty when the domain has none.
    .PARAMETER Name
        The name of the add-on in the configuration: letters and digits (Contoso for OADUC.Contoso).
    .PARAMETER Directory
        Directory of the domain (Get-OADUCDirectory), whose configuration is read.
    .EXAMPLE
        Get-OADUCAddOnConfiguration -Name Contoso
    .EXAMPLE
        # In a hook of the add-on, given the directory of the domain:
        $Settings = Get-OADUCAddOnConfiguration -Name Contoso -Directory $Directory
        if ($Settings.Required) { throw 'Type the ticket of the change first.' }
    .OUTPUTS
        System.Collections.Hashtable
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/get-oaducaddonconfiguration/
    #>
    [CmdletBinding()]
    [OutputType([hashtable])]
    param(
        [Parameter(Mandatory)] [ValidatePattern('^\w+$')] [string]$Name,

        [OADUCDirectory]$Directory
    )

    if ($Directory) { Use-OADUCDomainConfiguration -Directory $Directory }
    $addOns = (Get-OADUCConfigurationData).AddOns
    # A copy, its tables and lists too: a change of the caller is not a change of the
    # configuration in use.
    if ($addOns -is [hashtable] -and $addOns[$Name] -is [hashtable]) { return (Copy-OADUCAddOnSetting -Value $addOns[$Name]) }
    @{}
}
