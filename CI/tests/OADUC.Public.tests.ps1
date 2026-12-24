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
            Should -Be @('Add-OADUCDhcpAuthorizedServer', 'Add-OADUCDhcpClass', 'Add-OADUCDhcpOptionDefinition', 'Add-OADUCDhcpReservation', 'Add-OADUCDnsRecord', 'Add-OADUCFineGrainedPasswordPolicySubject', 'Add-OADUCGroupMember', 'Add-OADUCObjectPermission', 'Disable-OADUCAccount', 'Disable-OADUCObjectInheritance', 'Enable-OADUCAccount', 'Enable-OADUCObjectInheritance', 'Find-OADUCObject', 'Get-OADUCAddOnConfiguration', 'Get-OADUCAuditLog', 'Get-OADUCConfiguration', 'Get-OADUCDefaultPasswordPolicy', 'Get-OADUCDelegation', 'Get-OADUCDelegationRole', 'Get-OADUCDelegationTask', 'Get-OADUCDhcpAuthorizedServer', 'Get-OADUCDhcpClass', 'Get-OADUCDhcpLease', 'Get-OADUCDhcpOption', 'Get-OADUCDhcpOptionDefinition', 'Get-OADUCDhcpPolicy', 'Get-OADUCDhcpReservation', 'Get-OADUCDhcpScope', 'Get-OADUCDhcpServer', 'Get-OADUCDirectory', 'Get-OADUCDirectoryEntry', 'Get-OADUCDnsRecord', 'Get-OADUCDnsZone', 'Get-OADUCFineGrainedPasswordPolicy', 'Get-OADUCInterfaceLanguage', 'Get-OADUCLapsPassword', 'Get-OADUCObject', 'Get-OADUCObjectPermission', 'Get-OADUCObjectProperty', 'Get-OADUCObjectSecurity', 'Get-OADUCReplicationConnection', 'Get-OADUCReplicationServer', 'Get-OADUCReplicationSite', 'Get-OADUCReplicationSiteLink', 'Get-OADUCReplicationSiteLinkBridge', 'Get-OADUCReplicationSubnet', 'Get-OADUCReplicationTransport', 'Get-OADUCResultantPasswordPolicy', 'Get-OADUCRoleAssignment', 'Grant-OADUCDelegation', 'Import-OADUCAuditLog', 'Import-OADUCDirectory', 'Initialize-OADUCAuditShare', 'Invoke-OADUCAuditRetention', 'Move-OADUCObject', 'Move-OADUCReplicationServer', 'New-OADUCComputer', 'New-OADUCContact', 'New-OADUCDelegationRole', 'New-OADUCDhcpPolicy', 'New-OADUCDhcpScope', 'New-OADUCDnsZone', 'New-OADUCFineGrainedPasswordPolicy', 'New-OADUCGroup', 'New-OADUCOrganizationalUnit', 'New-OADUCPassword', 'New-OADUCReplicationConnection', 'New-OADUCReplicationSite', 'New-OADUCReplicationSiteLink', 'New-OADUCReplicationSiteLinkBridge', 'New-OADUCReplicationSubnet', 'New-OADUCUser', 'Register-OADUCAddOn', 'Register-OADUCDhcpServer', 'Register-OADUCEventSource', 'Remove-OADUCDelegationRole', 'Remove-OADUCDhcpAuthorizedServer', 'Remove-OADUCDhcpClass', 'Remove-OADUCDhcpLease', 'Remove-OADUCDhcpOption', 'Remove-OADUCDhcpOptionDefinition', 'Remove-OADUCDhcpPolicy', 'Remove-OADUCDhcpReservation', 'Remove-OADUCDhcpScope', 'Remove-OADUCDnsRecord', 'Remove-OADUCDnsZone', 'Remove-OADUCFineGrainedPasswordPolicy', 'Remove-OADUCFineGrainedPasswordPolicySubject', 'Remove-OADUCGroupMember', 'Remove-OADUCObject', 'Remove-OADUCObjectPermission', 'Remove-OADUCReplicationConnection', 'Remove-OADUCReplicationSite', 'Remove-OADUCReplicationSiteLink', 'Remove-OADUCReplicationSiteLinkBridge', 'Remove-OADUCReplicationSubnet', 'Rename-OADUCObject', 'Revoke-OADUCDelegation', 'Save-OADUCAddOnConfiguration', 'Set-OADUCAccountPassword', 'Set-OADUCDelegationRole', 'Set-OADUCDhcpClass', 'Set-OADUCDhcpOption', 'Set-OADUCDhcpOptionDefinition', 'Set-OADUCDhcpPolicy', 'Set-OADUCDhcpReservation', 'Set-OADUCDhcpScope', 'Set-OADUCDnsRecord', 'Set-OADUCDnsZone', 'Set-OADUCFineGrainedPasswordPolicy', 'Set-OADUCLapsPasswordExpiration', 'Set-OADUCObject', 'Set-OADUCObjectOwner', 'Set-OADUCReplicationConnection', 'Set-OADUCReplicationServer', 'Set-OADUCReplicationSite', 'Set-OADUCReplicationSiteLink', 'Set-OADUCReplicationSiteLinkBridge', 'Set-OADUCReplicationSubnet', 'Set-OADUCReplicationTransport', 'Show-OADUCAuditLog', 'Show-OADUCConfiguration', 'Show-OADUCDelegation', 'Show-OADUCDhcpManager', 'Show-OADUCDirectoryEditor', 'Show-OADUCDnsManager', 'Show-OADUCPasswordSettings', 'Show-OADUCSitesAndServices', 'Show-OADUCUsersAndComputers', 'Start-OADUC', 'Test-OADUCUpdate', 'Unlock-OADUCAccount', 'Unregister-OADUCDhcpServer')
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
            Where-Object { $_ -match '^(New|Set|Remove|Restore|Save|Add|Move|Reset|Enable|Disable|Unlock|Initialize)-' -or $_ -in 'Import-OADUCAuditLog', 'Invoke-OADUCAuditRetention' } |
            # New-OADUCPassword generates a text: it writes nothing.
            Where-Object { $_ -ne 'New-OADUCPassword' } | ForEach-Object { @{ Command = $_ } }
    ) {
        (Get-Command $Command).Parameters.Keys | Should -Contain 'WhatIf'
        (Get-Command $Command).Parameters.Keys | Should -Contain 'Confirm'
    }
}

Describe 'Pipeline of the commands' {
    It 'Chooses the configuration of its domain where it works, not only before the command upstream' {
        $Early = foreach ($Command in Get-Command -Module OADUC -CommandType Function) {
            $Body = $Command.ScriptBlock.Ast.Body
            $Calls = { param($Block) $Block -and $Block.Extent.Text -match 'Use-OADUCDomainConfiguration' }
            if ((& $Calls $Body.BeginBlock) -and -not (& $Calls $Body.ProcessBlock) -and -not (& $Calls $Body.EndBlock)) { $Command.Name }
        }
        $Early | Should -BeNullOrEmpty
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

    It '<Command> opens its page of the documentation site with Get-Help -Online' -ForEach @(
        (Import-PowerShellDataFile -Path (Join-Path $PSScriptRoot '..' '..' 'OADUC' 'OADUC.psd1')).FunctionsToExport | ForEach-Object { @{ Command = $_ } }
    ) {
        # Get-Help -Online opens the first link of the help.
        @((Get-Help -Name $Command -Full).relatedLinks.navigationLink)[0].uri | Should -Be "https://jm2k69.github.io/OADUC/en/reference/commands/$($Command.ToLowerInvariant())/"
    }

    It 'Has the page of each command on the documentation site, as its help is, in its menu and its table' {
        $Generated = Join-Path $TestDrive 'pages'
        $Script = Join-Path $PSScriptRoot '..' 'Update-CommandReference.ps1'
        # In another session: the script imports the module again.
        $null = pwsh -NoProfile -NonInteractive -File $Script -OutputPath $Generated
        $LASTEXITCODE | Should -Be 0
        $Commands = @((Get-Module OADUC).ExportedFunctions.Keys)
        foreach ($Language in 'en', 'fr') {
            $Pages = Join-Path $PSScriptRoot '..' '..' 'docs' $Language 'reference' 'commands'
            @(Get-ChildItem -LiteralPath $Pages -Filter '*.md').Count | Should -Be $Commands.Count
            $Menu = Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot '..' '..' $(if ($Language -eq 'en') { 'zensical.toml' } else { 'zensical.fr.toml' }))
            $Table = Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot '..' '..' 'docs' $Language 'reference' 'commands.md')
            foreach ($Command in $Commands) {
                $Page = "$($Command.ToLowerInvariant()).md"
                ((Get-Content -Raw -LiteralPath (Join-Path $Pages $Page)) -replace "`r") | Should -Be ((Get-Content -Raw -LiteralPath (Join-Path $Generated $Language $Page)) -replace "`r") -Because "the page of $Command is its help: run CI/Update-CommandReference.ps1 after a change of the help"
                $Menu | Should -BeLike "*""reference/commands/$Page""*"
                $Table.Contains("[``$Command``](commands/$Page)") | Should -BeTrue -Because "the table links $Command to its page"
            }
        }
    }
}
