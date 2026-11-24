function Get-OADUCInterfaceLanguage {
    <#
    .SYNOPSIS
        Gives the language of the interface of the consoles: en-US, or that of a translation of OADUC (fr-FR).
    .DESCRIPTION
        A console shows its texts in the language it was given (-Language), by default the
        language of the session, when OADUC has a translation for it, in English otherwise. An
        add-on gives its texts in that language: the lines of ApprovalNote, the message of the
        error of BeforeChange or BeforeApproval, which the console shows.

        Outside a console, the commands, their messages and their errors stay in English, as those
        of PowerShell: en-US, unless a console of this process set another language.

        -ListAvailable gives the languages OADUC has: en-US, and one per translation.
    .PARAMETER ListAvailable
        Gives the languages OADUC has, instead of the one in use.
    .EXAMPLE
        Get-OADUCInterfaceLanguage
    .EXAMPLE
        # In a hook of an add-on: its text in the language of the console.
        $Texts = @{ 'en-US' = 'The account has no manager.'; 'fr-FR' = 'Le compte n''a pas de responsable.' }
        $Text = $Texts[(Get-OADUCInterfaceLanguage)]
        if (-not $Text) { $Text = $Texts['en-US'] }
    .EXAMPLE
        Get-OADUCInterfaceLanguage -ListAvailable
    .OUTPUTS
        System.String
    .LINK
        https://jm2k69.github.io/OADUC/en/reference/commands/get-oaducinterfacelanguage/
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param([switch]$ListAvailable)

    if ($ListAvailable) { return Get-OADUCLanguage }
    $script:OADUCLanguage
}
