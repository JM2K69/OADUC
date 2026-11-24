#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.5.0' }

# The module as it is published: its manifest, the commands it exports, those that write support
# -WhatIf and -Confirm, and the help of each command.
BeforeAll {
    $ModuleManifest = Join-Path $PSScriptRoot '..' '..' 'OADUC' 'OADUC.psd1'
    Get-Module OADUC | Remove-Module -Force
    Import-Module $ModuleManifest -Force
}

Describe 'Module manifest' {
    It 'Targets PowerShell 7.4+ Core' {
        $Manifest = Test-ModuleManifest -Path $ModuleManifest
        $Manifest.PowerShellVersion | Should -Be ([version]'7.4')
        $Manifest.CompatiblePSEditions | Should -Be @('Core')
    }

    It 'Exports only the public functions' {
        (Get-Module OADUC).ExportedCommands.Keys | Sort-Object |
            Should -Be @('Get-OADUCAddOnConfiguration', 'Get-OADUCAuditLog', 'Get-OADUCConfiguration', 'Get-OADUCDirectory', 'Get-OADUCInterfaceLanguage', 'Import-OADUCAuditLog', 'Import-OADUCDirectory', 'Initialize-OADUCAuditShare', 'Invoke-OADUCAuditRetention', 'Register-OADUCAddOn', 'Register-OADUCEventSource', 'Save-OADUCAddOnConfiguration', 'Show-OADUCAuditLog', 'Start-OADUC', 'Test-OADUCUpdate')
        (Get-Module OADUC).ExportedVariables.Count | Should -Be 0
    }

    It 'Defines each function once: the build would keep the last one of a name' {
        $Code = Join-Path $PSScriptRoot '..' '..' 'Code'
        $Names = @(Get-ChildItem -LiteralPath $Code -Recurse -Filter '*.ps1' | ForEach-Object { [regex]::Matches((Get-Content -LiteralPath $_.FullName -Raw), '(?m)^function ([\w-]+)') | ForEach-Object { $_.Groups[1].Value } })
        $Names.Count | Should -BeGreaterThan 50
        @($Names | Group-Object | Where-Object Count -GT 1 | ForEach-Object { $_.Name }) | Should -BeNullOrEmpty
    }

    It 'Points to its repository, its license and its changes' {
        $Data = (Import-PowerShellDataFile -Path $ModuleManifest).PrivateData.PSData
        $Data.ProjectUri | Should -Be 'https://github.com/JM2K69/OADUC'
        $Data.LicenseUri | Should -Be 'https://github.com/JM2K69/OADUC/blob/main/LICENSE'
        $Data.ReleaseNotes | Should -Be 'https://github.com/JM2K69/OADUC/blob/main/CHANGELOG.md'
        $Data.Tags | Should -Contain 'PSEdition_Core'
    }

    It 'Credits HGPM, which it is derived from, in its NOTICE' {
        $Root = Split-Path -Path (Split-Path -Path $ModuleManifest -Parent) -Parent
        $Notice = Get-Content -Raw -LiteralPath (Join-Path $Root 'NOTICE')
        $Notice | Should -BeLike '*OADUC is derived from HGPM (PSGPOTools), under the Apache License, Version 2.0*'
        Test-Path -LiteralPath (Join-Path $Root 'LICENSE') | Should -BeTrue
    }

    It 'Has a section of CHANGELOG.md for its version, or for what is not released yet' {
        $Data = Import-PowerShellDataFile -Path $ModuleManifest
        $Prerelease = "$($Data.PrivateData.PSData.Prerelease)".Trim()
        $Heading = '## {0}{1}' -f $Data.ModuleVersion, $(if ($Prerelease) { " - $Prerelease" })
        $Changelog = Join-Path (Split-Path -Path (Split-Path -Path $ModuleManifest -Parent) -Parent) 'CHANGELOG.md'
        $Lines = @(Get-Content -LiteralPath $Changelog)
        ($Lines -contains $Heading -or $Lines -contains '## Unreleased') | Should -BeTrue -Because 'the release publishes the notes of its version'
    }
}

Describe 'Commands that write' {
    It '<Command> supports -WhatIf and -Confirm' -ForEach @(
        (Import-PowerShellDataFile -Path (Join-Path $PSScriptRoot '..' '..' 'OADUC' 'OADUC.psd1')).FunctionsToExport |
            Where-Object { $_ -match '^(New|Set|Remove|Restore|Save|Add|Move|Reset|Enable|Disable|Unlock|Initialize)-' -or $_ -in 'Import-OADUCAuditLog', 'Invoke-OADUCAuditRetention' } | ForEach-Object { @{ Command = $_ } }
    ) {
        (Get-Command $Command).Parameters.Keys | Should -Contain 'WhatIf'
        (Get-Command $Command).Parameters.Keys | Should -Contain 'Confirm'
    }
}

Describe 'Help of the commands' {
    It '<Command> has a synopsis, an example and the help of each of its parameters' -ForEach @(
        # At discovery: the module is imported after it.
        (Import-PowerShellDataFile -Path (Join-Path $PSScriptRoot '..' '..' 'OADUC' 'OADUC.psd1')).FunctionsToExport | ForEach-Object { @{ Command = $_ } }
    ) {
        $Help = Get-Help -Name $Command -Full
        "$($Help.Synopsis)".Trim() | Should -Not -BeLike "$Command*" -Because 'a command without help shows its syntax as synopsis'
        @($Help.Examples.Example).Count | Should -BeGreaterThan 0
        $Common = [System.Management.Automation.Cmdlet]::CommonParameters + [System.Management.Automation.Cmdlet]::OptionalCommonParameters
        foreach ($Parameter in (Get-Command $Command).Parameters.Keys | Where-Object { $_ -notin $Common }) {
            $Text = @($Help.Parameters.Parameter | Where-Object Name -EQ $Parameter)[0].Description.Text
            "$Text".Trim() | Should -Not -BeNullOrEmpty -Because "-$Parameter of $Command is described"
        }
    }
}
