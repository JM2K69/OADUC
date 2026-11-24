#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.5.0' }

# The add-ons of OADUC (OADUCAddOn.ps1, Register-OADUCAddOn): modules OADUC.<name> tagged
# OADUCAddOn, found and loaded once in a process, refused for another contract, left out when they
# fail; their hooks (the image of the windows, the HTML reports), each called in a try, and their
# version beside that of OADUC. The add-ons of the tests are modules written in TestDrive, first in
# PSModulePath.
BeforeDiscovery {
    $ModuleManifest = Join-Path $PSScriptRoot '..' '..' 'OADUC' 'OADUC.psd1'
    Get-Module OADUC | Remove-Module -Force
    Import-Module $ModuleManifest -Force
}

InModuleScope -ModuleName OADUC {
    BeforeAll {
        $script:Core = "$((Get-OADUCModuleVersion).Version)"
        $script:Logo = Join-Path (Get-Module OADUC).ModuleBase 'Resources' 'oaduc.png'
        $script:SamplePath = Join-Path $PSScriptRoot '..' '..' 'OADUC' 'Samples' 'Directory.sample.json'
        # An add-on: a module OADUC.<Name> in $Root, its manifest tagged OADUCAddOn (or not), its code.
        # It requires the OADUC loaded, and it only (its package brings it), or as -Requires says.
        function New-TestAddOn {
            param([string]$Root, [string]$Name, [string]$Version, [string]$Code, [switch]$Untagged, [string]$Requires)
            $folder = Join-Path $Root $Name $Version
            $null = New-Item -ItemType Directory -Path $folder -Force
            $tags = if ($Untagged) { "'Other'" } else { "'OADUCAddOn'" }
            if (-not $Requires) { $Requires = "@{ ModuleName = 'OADUC'; RequiredVersion = '$((Import-PowerShellDataFile (Join-Path (Get-Module OADUC).ModuleBase 'OADUC.psd1')).ModuleVersion)' }" }
            Set-Content -LiteralPath (Join-Path $folder "$Name.psd1") -Value @"
@{
    RootModule = '$Name.psm1'
    ModuleVersion = '$Version'
    GUID = '$([guid]::NewGuid())'
    RequiredModules = @($Requires)
    FunctionsToExport = '*'
    PrivateData = @{ PSData = @{ Tags = @($tags) } }
}
"@
            Set-Content -LiteralPath (Join-Path $folder "$Name.psm1") -Value $Code
            $folder
        }

        $script:Modules = Join-Path $TestDrive 'Modules'
        # Its version from its manifest: the module being imported has none yet.
        $script:AddOnFolder = New-TestAddOn -Root $script:Modules -Name 'OADUC.TestHooks' -Version '1.2.3.4' -Code @'
function Get-TestHooksValue { 'hooks' }
Register-OADUCAddOn -Name 'OADUC.TestHooks' -Contract 1 -Edition 'Test Edition' -WindowLogo {
    param($Kind)
    Join-Path $PSScriptRoot "$Kind.png"
}
'@
        $null = New-TestAddOn -Root $script:Modules -Name 'OADUC.TestOld' -Version '0.1.0' -Code @'
function Get-TestOldValue { 'old' }
Register-OADUCAddOn -Name 'OADUC.TestOld' -Contract 99 -Edition 'Old'
'@
        $null = New-TestAddOn -Root $script:Modules -Name 'OADUC.TestBroken' -Version '1.0.0' -Code @'
function Get-TestBrokenValue { 'broken' }
throw 'The broken add-on of the tests.'
'@
        $null = New-TestAddOn -Root $script:Modules -Name 'OADUC.TestSilent' -Version '1.0.0' -Code 'function Get-TestSilentValue { ''silent'' }'
        $null = New-TestAddOn -Root $script:Modules -Name 'OADUC.TestUntagged' -Version '1.0.0' -Untagged -Code 'function Get-TestUntaggedValue { ''untagged'' }'

        $script:PathBefore = $env:PSModulePath
        $script:NoAddOnBefore = $env:OADUC_NO_ADDON
        # The add-ons of this process, as at the import of the module.
        function Reset-TestAddOn {
            Get-Module 'OADUC.Test*' | Remove-Module -Force
            $script:OADUCAddOn = @{ Searched = $false; Found = @(); Loaded = $false; Items = [System.Collections.Generic.List[object]]::new(); Logo = @{} }
        }
    }
    AfterAll {
        $env:PSModulePath = $script:PathBefore
        $env:OADUC_NO_ADDON = $script:NoAddOnBefore
        Reset-TestAddOn
    }

    Describe 'Add-ons found and loaded' {
        BeforeEach {
            Reset-TestAddOn
            $env:PSModulePath = $script:Modules + [System.IO.Path]::PathSeparator + $script:PathBefore
            $env:OADUC_NO_ADDON = $null
        }

        It 'Finds the modules OADUC.* tagged OADUCAddOn, the newest of each, and none with OADUC_NO_ADDON=1' {
            @(Find-OADUCAddOn | ForEach-Object { $_.Name } | Sort-Object) | Should -Be @('OADUC.TestBroken', 'OADUC.TestHooks', 'OADUC.TestOld', 'OADUC.TestSilent')
            Reset-TestAddOn
            $env:OADUC_NO_ADDON = '1'
            @(Find-OADUCAddOn) | Should -BeNullOrEmpty
            @(Get-OADUCAddOnState) | Should -BeNullOrEmpty
        }

        It 'Loads an add-on once, its version from its manifest; refuses another contract, says why one fails' {
            $AddOns = @(Get-OADUCAddOnState)
            $Hooks = $AddOns | Where-Object Name -EQ 'OADUC.TestHooks'
            $Hooks.State | Should -Be 'Loaded'
            $Hooks.Edition | Should -Be 'Test Edition'
            $Hooks.Version | Should -Be ([version]'1.2.3.4') -Because 'read in its manifest, as the module being imported has no version yet'
            $Hooks.Contract | Should -Be 1
            $Hooks.Path | Should -Be $script:AddOnFolder
            Get-TestHooksValue | Should -Be 'hooks' -Because 'the add-on is imported in the session'
            $Old = $AddOns | Where-Object Name -EQ 'OADUC.TestOld'
            $Old.State | Should -Be 'Refused'
            $Old.Version | Should -Be ([version]'0.1.0')
            $Old.Reason | Should -BeLike "*built for the contract 99*OADUC $script:Core gives the contract 1*"
            ($AddOns | Where-Object Name -EQ 'OADUC.TestBroken').State | Should -Be 'Failed'
            ($AddOns | Where-Object Name -EQ 'OADUC.TestBroken').Reason | Should -BeLike '*broken add-on of the tests*'
            ($AddOns | Where-Object Name -EQ 'OADUC.TestSilent').Reason | Should -BeLike '*did not register itself*'
            @($AddOns | Where-Object Name -EQ 'OADUC.TestUntagged') | Should -BeNullOrEmpty
            # Once: the second call imports nothing.
            Mock Import-Module { }
            $null = Get-OADUCAddOnState
            Should -Invoke Import-Module -Times 0 -Exactly
            @(Get-OADUCLoadedAddOn).Name | Should -Be @('OADUC.TestHooks')
        }

        It 'Shows the version of OADUC with those of the add-ons loaded, never the Gallery' {
            Get-OADUCEditionVersion | Should -Be "$script:Core + Test Edition 1.2.3.4"
            Mock Get-OADUCLatestGalleryVersion { [semver]'99.0.0' }
            # The status bar comes with the interface of OADUC (lot 0, phase d).
            if (-not (Get-Command -Name Get-OADUCVersionStatusItem -ErrorAction SilentlyContinue)) { Set-ItResult -Skipped -Because 'the status bar comes with the interface of OADUC' }
            $Item = Get-OADUCVersionStatusItem
            $Item.Text | Should -Be "OADUC $script:Core + Test Edition 1.2.3.4"
            $Item.ToolTip | Should -BeLike '*updated with the package of Test Edition*'
            Should -Invoke Get-OADUCLatestGalleryVersion -Times 0 -Exactly
        }

        It 'Says the add-ons installed at the import, without the Gallery when their package brings OADUC' {
            Mock Get-OADUCLatestGalleryVersion { [semver]'99.0.0' }
            Mock Test-OADUCUpdateCheckSkipped { $false }
            $Banner = Write-OADUCImportBanner 6>&1 | Out-String
            # Installed, before they are loaded: each one found.
            $Banner | Should -BeLike "*OADUC $script:Core + TestBroken 1.0.0 + TestHooks 1.2.3.4 + TestOld 0.1.0 + TestSilent 1.0.0*"
            $Banner | Should -Not -BeLike '*available on the PowerShell Gallery*'
            Should -Invoke Get-OADUCLatestGalleryVersion -Times 0 -Exactly
        }

        It 'Gives no update of the Gallery when the package of an add-on brings OADUC' {
            Mock Find-PSResource { [pscustomobject]@{ Version = [version]'99.0.0'; Prerelease = $null; PublishedDate = [datetime]'2026-11-14'; ReleaseNotes = '' } }
            $Result = Test-OADUCUpdate
            $Result.LatestVersion | Should -Be '99.0.0'
            $Result.UpdateAvailable | Should -BeFalse -Because 'OADUC is updated with the package of the add-on'
            $Result.UpdateCommand | Should -BeNullOrEmpty
            $Result.Package | Should -BeLike '*OADUC.TestHooks*'
            $Result.AddOns | Should -BeNullOrEmpty -Because 'no add-on follows the Gallery'
            Test-OADUCUpdate -Quiet | Should -BeFalse
        }

        It 'Refuses Register-OADUCAddOn for another contract, or another name than OADUC.<name>' {
            { Register-OADUCAddOn -Name 'OADUC.Direct' -Version '1.0' -Contract 2 } | Should -Throw '*built for the contract 2 of the add-on points*'
            ($script:OADUCAddOn.Items | Where-Object Name -EQ 'OADUC.Direct').State | Should -Be 'Refused'
            { Register-OADUCAddOn -Name 'Other.Module' -Version '1.0' -Contract 1 } | Should -Throw
        }
    }

    # How an add-on requires OADUC says how both are updated: a minimum version follows the Gallery,
    # with OADUC; an add-on that does not take the OADUC loaded is never imported.
    Describe 'Add-ons and the updates of OADUC' {
        BeforeAll {
            $script:GalleryModules = Join-Path $TestDrive 'GalleryModules'
            $null = New-TestAddOn -Root $script:GalleryModules -Name 'OADUC.TestFollows' -Version '1.0.0' -Requires "@{ ModuleName = 'OADUC'; ModuleVersion = '0.1.0' }" -Code @'
function Get-TestFollowsValue { 'follows' }
Register-OADUCAddOn -Name 'OADUC.TestFollows' -Contract 1 -Edition 'Follows'
'@
            $null = New-TestAddOn -Root $script:GalleryModules -Name 'OADUC.TestPinned' -Version '0.0.1.1' -Requires "@{ ModuleName = 'OADUC'; RequiredVersion = '0.0.1' }" -Code 'function Get-TestPinnedValue { ''pinned'' }'
            $null = New-TestAddOn -Root $script:GalleryModules -Name 'OADUC.TestAhead' -Version '1.0.0' -Requires "@{ ModuleName = 'OADUC'; ModuleVersion = '99.0.0' }" -Code 'function Get-TestAheadValue { ''ahead'' }'
            $null = New-TestAddOn -Root $script:GalleryModules -Name 'OADUC.TestBehind' -Version '1.0.0' -Requires "@{ ModuleName = 'OADUC'; ModuleVersion = '0.0.1'; MaximumVersion = '0.0.*' }" -Code 'function Get-TestBehindValue { ''behind'' }'
            $script:CoreBase = (Get-Module OADUC).ModuleBase
            $script:CoreLabel = (Get-OADUCModuleVersion).Version.PreReleaseLabel
        }
        BeforeEach {
            Reset-TestAddOn
            $env:PSModulePath = $script:GalleryModules + [System.IO.Path]::PathSeparator + $script:PathBefore
            $env:OADUC_NO_ADDON = $null
            # OADUC and the add-on that follows the Gallery, both installed from it.
            Mock Get-InstalledPSResource {
                [pscustomobject]@{ Name = 'OADUC'; InstalledLocation = (Split-Path -Path $script:CoreBase -Parent) }
                [pscustomobject]@{ Name = 'OADUC.TestFollows'; InstalledLocation = $script:GalleryModules }
            }
            Mock Test-OADUCUpdateCheckSkipped { $false }
        }

        It 'Refuses before its import an add-on that does not take the OADUC loaded: PowerShell would load another OADUC for it' {
            $AddOns = @(Get-OADUCAddOnState)
            ($AddOns | Where-Object Name -EQ 'OADUC.TestFollows').State | Should -Be 'Loaded'
            $Pinned = $AddOns | Where-Object Name -EQ 'OADUC.TestPinned'
            $Pinned.State | Should -Be 'Refused'
            $Pinned.Reason | Should -BeLike "OADUC.TestPinned 0.0.1.1 is made for OADUC 0.0.1 only (RequiredVersion), OADUC $script:Core is loaded: install the package of OADUC.TestPinned made for OADUC $script:Core.*"
            $Ahead = $AddOns | Where-Object Name -EQ 'OADUC.TestAhead'
            $Ahead.State | Should -Be 'Refused'
            $Ahead.Reason | Should -BeLike "*needs OADUC 99.0.0 or later (ModuleVersion), OADUC $script:Core is loaded: update OADUC."
            $Behind = $AddOns | Where-Object Name -EQ 'OADUC.TestBehind'
            $Behind.State | Should -Be 'Refused'
            $Behind.Reason | Should -BeLike '*takes OADUC 0.0.`* at most (MaximumVersion)*update OADUC.TestBehind.'
            @(Get-Module -Name 'OADUC.TestPinned', 'OADUC.TestAhead', 'OADUC.TestBehind') | Should -BeNullOrEmpty -Because 'they are never imported'
            @(Get-Module -Name 'OADUC').Count | Should -Be 1 -Because 'no second OADUC is loaded'
        }

        It 'Offers the update of the Gallery with an add-on that follows it, and updates the add-on with OADUC' {
            Mock Get-OADUCLatestGalleryVersion { [semver]'99.0.0' }
            $Banner = Write-OADUCImportBanner 6>&1 | Out-String
            $Banner | Should -BeLike '*+ TestFollows 1.0.0*'
            $Banner | Should -BeLike '*OADUC 99.0.0 is available on the PowerShell Gallery: Update-PSResource -Name OADUC, OADUC.TestFollows, then open a new PowerShell session.*'

            # The status bar comes with the interface of OADUC (lot 0, phase d).
            if (-not (Get-Command -Name Get-OADUCVersionStatusItem -ErrorAction SilentlyContinue)) { Set-ItResult -Skipped -Because 'the status bar comes with the interface of OADUC' }
            $Item = Get-OADUCVersionStatusItem
            $Item.Text | Should -Be ('OADUC {0}: 99.0.0 available' -f $script:Core)
            $Item.ToolTip | Should -BeLike '*Update-PSResource -Name OADUC, OADUC.TestFollows,*'
            $Item.BadgeBrush | Should -Be '#CA5010'
            Mock Get-OADUCLatestGalleryVersion { (Get-OADUCModuleVersion).Version }
            $Item = Get-OADUCVersionStatusItem
            $Item.Text | Should -Be "OADUC $script:Core + Follows 1.0.0" -Because 'the version shows the add-ons loaded'
            $Item.BadgeBrush | Should -Be '#107C10'
        }

        It 'Tells the updates of the add-ons that follow the Gallery, and the command that updates them with OADUC' {
            Mock Find-PSResource {
                $core = (Get-OADUCModuleVersion).Version
                switch ($Name) {
                    'OADUC' { [pscustomobject]@{ Version = [version]"$($core.Major).$($core.Minor).$($core.Patch)"; Prerelease = $core.PreReleaseLabel; PublishedDate = [datetime]'2026-11-14'; ReleaseNotes = '' } }
                    'OADUC.TestFollows' { [pscustomobject]@{ Version = [version]'1.0.0'; Prerelease = $null }; [pscustomobject]@{ Version = [version]'1.1.0'; Prerelease = $null } }
                    default { throw "No match was found for package '$Name'." }
                }
            }
            $Result = Test-OADUCUpdate
            @($Result.AddOns.Name | Sort-Object) | Should -Be 'OADUC.TestAhead', 'OADUC.TestBehind', 'OADUC.TestFollows' -Because 'the add-on pinned to another OADUC does not follow the Gallery'
            $Follows = $Result.AddOns | Where-Object Name -EQ 'OADUC.TestFollows'
            $Follows.InstalledVersion | Should -Be '1.0.0'
            $Follows.LatestVersion | Should -Be '1.1.0'
            $Follows.UpdateAvailable | Should -BeTrue
            ($Result.AddOns | Where-Object Name -EQ 'OADUC.TestAhead').LatestVersion | Should -BeNullOrEmpty -Because 'it is not published'
            ($Result.AddOns | Where-Object Name -EQ 'OADUC.TestAhead').UpdateAvailable | Should -BeFalse
            $Result.LatestVersion | Should -Be $Result.InstalledVersion
            $Result.UpdateAvailable | Should -BeTrue -Because 'OADUC is the latest, its add-on is not'
            $Result.UpdateCommand | Should -Be ('Update-PSResource -Name OADUC, OADUC.TestFollows' + $(if ($script:CoreLabel) { ' -Prerelease' }))
            $Result.Package | Should -BeNullOrEmpty
            Test-OADUCUpdate -Quiet | Should -BeTrue
        }
    }

    Describe 'Hooks' {
        BeforeEach {
            Reset-TestAddOn
            $env:PSModulePath = $script:Modules + [System.IO.Path]::PathSeparator + $script:PathBefore
            $env:OADUC_NO_ADDON = $null
        }

        It 'Lets an add-on refuse a change before it is made, and complete the line of the audit log' {
            $Before = $env:OADUC_TEST_TICKET
            try {
                $env:OADUC_TEST_TICKET = $null
                Add-OADUCAddOnItem -Name 'OADUC.Gate' -Version '1.0' -Contract 1 -State Loaded -BeforeChange {
                    param($Directory)
                    if (-not $env:OADUC_TEST_TICKET) { throw "Type the ticket of the change of $($Directory.DomainName) first." }
                } -AuditEntry {
                    param($Entry)
                    $Entry.Details['Ticket'] = $env:OADUC_TEST_TICKET
                }
                Add-OADUCAddOnItem -Name 'OADUC.Broken' -Version '1.0' -Contract 1 -State Loaded -AuditEntry { throw 'no audit here' }
                $script:OADUCAddOn.Loaded = $true
                # A directory in memory (a sample, a file read) is not the domain: no add-on asked.
                $Directory = Import-OADUCDirectory -Path $script:SamplePath
                $Directory.IsReadOnly = $false
                $Directory.WriteConfigurationFile([byte[]](64, 123, 125))
                [System.Text.Encoding]::ASCII.GetString($Directory.ReadConfigurationFile()) | Should -Be '@{}'
                # The domain: each change asks the add-ons first.
                $Domain = [OADUCLdapDirectory]::new('corp.contoso.com', 'DC=corp,DC=contoso,DC=com', 'dc1.corp.contoso.com', 'Samba AD')
                { $Domain.AssertWritable() } | Should -Throw '*Type the ticket of the change of corp.contoso.com first.*'
                $env:OADUC_TEST_TICKET = 'CHG0001'
                { $Domain.AssertWritable() } | Should -Not -Throw
                $Details = @{ From = 'alice' }
                Write-OADUCAuditEntry -Directory $Directory -Action 'SetUser' -Target 'CN=alice.martin,OU=Users,DC=corp,DC=contoso,DC=com' -ObjectClass 'user' -ObjectName 'alice.martin' -Details $Details
                $Line = @(Get-OADUCAuditLog -Path (Get-OADUCAuditPath) -Action 'SetUser' | Where-Object ObjectName -EQ 'alice.martin')[0]
                $Line.Details.Ticket | Should -Be 'CHG0001' -Because 'the add-on completes the line, the one that fails leaves it'
                $Line.Details.From | Should -Be 'alice'
                $Details.ContainsKey('Ticket') | Should -BeFalse -Because 'the table of the caller is not changed'
            } finally { $env:OADUC_TEST_TICKET = $Before }
        }

        It 'Gives an add-on the language of the interface, and the languages OADUC has' {
            $Before = $script:OADUCLanguage
            try {
                $null = Set-OADUCLanguage -Language 'en-US'
                Get-OADUCInterfaceLanguage | Should -Be 'en-US'
                $null = Set-OADUCLanguage -Language 'fr-CA'
                Get-OADUCInterfaceLanguage | Should -Be 'fr-FR' -Because 'the translation of the same language'
                @(Get-OADUCInterfaceLanguage -ListAvailable) | Should -Contain 'en-US'
                @(Get-OADUCInterfaceLanguage -ListAvailable) | Should -Contain 'fr-FR'
            } finally { $null = Set-OADUCLanguage -Language $(if ($Before) { $Before } else { 'en-US' }) }
        }
    }
}
