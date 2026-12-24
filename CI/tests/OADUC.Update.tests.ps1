#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.5.0' }

# Test-OADUCUpdate: the version loaded compared with those of the PowerShell Gallery, as semantic
# versions; the Gallery (Find-PSResource, Get-InstalledPSResource) is mocked.
BeforeDiscovery {
    $ModuleManifest = Join-Path $PSScriptRoot '..' '..' 'OADUC' 'OADUC.psd1'
    Get-Module OADUC | Remove-Module -Force
    Import-Module $ModuleManifest -Force
}

InModuleScope -ModuleName OADUC {
    Describe 'Semantic versions' {
        It 'Puts a prerelease before its release, and sorts the prereleases by their label' {
            $alpha = ConvertTo-OADUCSemanticVersion -Version '0.1.4' -Prerelease 'alpha'
            $alpha.ToString() | Should -Be '0.1.4-alpha'
            $alpha -lt (ConvertTo-OADUCSemanticVersion -Version '0.1.4' -Prerelease 'beta') | Should -BeTrue
            (ConvertTo-OADUCSemanticVersion -Version '0.1.4' -Prerelease 'beta') -lt (ConvertTo-OADUCSemanticVersion -Version '0.1.4') | Should -BeTrue
            (ConvertTo-OADUCSemanticVersion -Version '0.1.3') -lt $alpha | Should -BeTrue
            (ConvertTo-OADUCSemanticVersion -Version '1.2' -Prerelease '').ToString() | Should -Be '1.2.0'
        }

        It 'Compares the versions of the add-ons, four numbers then the prerelease label' {
            ConvertTo-OADUCCoreVersion '0.4' | Should -Be ([version]'0.4.0.0')
            ConvertTo-OADUCCoreVersion '0.4.0' | Should -Be (ConvertTo-OADUCCoreVersion '0.4.0.0') -Because 'what a manifest requires is compared as four numbers'
            Test-OADUCNewerVersion -Version '1.0.0.1' -Than '1.0.0' | Should -BeTrue
            Test-OADUCNewerVersion -Version '1.0' -Prerelease 'beta' -Than '1.0.0' | Should -BeFalse
            Test-OADUCNewerVersion -Version '1.0.0' -Than '1.0' -ThanPrerelease 'rc' | Should -BeTrue
            Test-OADUCNewerVersion -Version '1.0.0' -Prerelease 'beta' -Than '1.0.0' -ThanPrerelease 'alpha' | Should -BeTrue
            Test-OADUCNewerVersion -Version '0.9.9' -Than '1.0.0' -ThanPrerelease 'alpha' | Should -BeFalse
        }

        It 'Reads the version of the module loaded, with its prerelease label' {
            $Manifest = Import-PowerShellDataFile -Path (Join-Path $PSScriptRoot '..' '..' 'OADUC' 'OADUC.psd1')
            $Expected = $Manifest.ModuleVersion + $(if ($Manifest.PrivateData.PSData.Prerelease) { "-$($Manifest.PrivateData.PSData.Prerelease)" })
            (Get-OADUCModuleVersion).Version.ToString() | Should -Be $Expected
        }
    }

    Describe 'Test-OADUCUpdate' {
        BeforeEach {
            # The version loaded, and what the Gallery publishes.
            $script:Installed = '0.1.4-alpha'
            $script:Published = @([pscustomobject]@{ Version = [version]'0.1.4'; Prerelease = 'beta'; PublishedDate = [datetime]'2026-11-02'; ReleaseNotes = 'https://jm2k69.github.io/OADUC/en/changelog/' })
            Mock Get-OADUCModuleVersion { [pscustomobject]@{ Version = [semver]$script:Installed; Path = 'C:\Users\me\Documents\PowerShell\Modules\OADUC\0.1.4' } }
            Mock Find-PSResource { $script:Published | Where-Object { $Prerelease -or -not $_.Prerelease } }
            Mock Get-InstalledPSResource { [pscustomobject]@{ Name = 'OADUC'; InstalledLocation = 'C:\Users\me\Documents\PowerShell\Modules' } }
        }

        It 'Finds a newer prerelease, and gives the command that updates the module' {
            $Result = Test-OADUCUpdate
            $Result.PSObject.TypeNames[0] | Should -Be 'OADUC.Update'
            $Result.InstalledVersion | Should -Be '0.1.4-alpha'
            $Result.LatestVersion | Should -Be '0.1.4-beta'
            $Result.UpdateAvailable | Should -BeTrue
            $Result.UpdateCommand | Should -Be 'Update-PSResource -Name OADUC -Prerelease'
            $Result.Published | Should -Be ([datetime]'2026-11-02')
            Should -Invoke Find-PSResource -Times 1 -Exactly -ParameterFilter { $Name -eq 'OADUC' -and $Repository -eq 'PSGallery' -and $Prerelease }
            Test-OADUCUpdate -Quiet | Should -BeTrue
        }

        It 'Says when the version loaded is the latest, or newer than the Gallery' {
            $script:Installed = '0.1.4-beta'
            $Result = Test-OADUCUpdate
            $Result.UpdateAvailable | Should -BeFalse
            $Result.UpdateCommand | Should -BeNullOrEmpty
            $script:Installed = '0.2.0-alpha'
            Test-OADUCUpdate -Quiet | Should -BeFalse
        }

        It 'Compares a stable version with the stable ones only, unless -Prerelease' {
            $script:Installed = '0.1.3'
            $script:Published += [pscustomobject]@{ Version = [version]'0.1.3'; Prerelease = $null; PublishedDate = [datetime]'2026-10-01'; ReleaseNotes = '' }
            (Test-OADUCUpdate).LatestVersion | Should -Be '0.1.3'
            Test-OADUCUpdate -Quiet | Should -BeFalse
            $Result = Test-OADUCUpdate -Prerelease
            $Result.LatestVersion | Should -Be '0.1.4-beta'
            $Result.UpdateAvailable | Should -BeTrue
        }

        It 'Installs from the Gallery a module that was not installed from it' {
            Mock Get-InstalledPSResource { }
            (Test-OADUCUpdate).UpdateCommand | Should -Be 'Install-PSResource -Name OADUC -Prerelease'
            Mock Get-InstalledPSResource { throw 'no store' }
            (Test-OADUCUpdate -Repository Internal).UpdateCommand | Should -Be 'Install-PSResource -Name OADUC -Prerelease -Repository Internal'
        }

        It 'Says why the Gallery cannot be read' {
            Mock Find-PSResource { throw 'No such host is known.' }
            { Test-OADUCUpdate } | Should -Throw -ExpectedMessage 'The repository PSGallery cannot be read*No such host is known.'
            Mock Find-PSResource { }
            { Test-OADUCUpdate } | Should -Throw -ExpectedMessage 'OADUC is not published in the repository PSGallery.'
        }
    }

    Describe 'At the import of the module' {
        BeforeEach {
            $script:Cache = Join-Path $TestDrive 'UpdateCheck.json'
            Remove-Item -LiteralPath $script:Cache -ErrorAction SilentlyContinue
            $script:Skip = $env:OADUC_SKIP_UPDATE_CHECK
            $env:OADUC_SKIP_UPDATE_CHECK = $null
            $script:Installed = '0.1.5-alpha'
            $script:Gallery = @([semver]'0.1.4-alpha', [semver]'0.1.6-alpha', [semver]'0.1.3')
            Mock Get-OADUCUpdateCheckPath { $script:Cache }
            Mock Get-OADUCModuleVersion { [pscustomobject]@{ Version = [semver]$script:Installed; Path = 'C:\Users\me\Documents\PowerShell\Modules\OADUC\0.1.5' } }
            Mock Get-OADUCGalleryVersion { $script:Gallery }
            Mock Get-InstalledPSResource { [pscustomobject]@{ Name = 'OADUC'; InstalledLocation = 'C:\Users\me\Documents\PowerShell\Modules' } }
            Mock Test-OADUCUpdateCheckSkipped { $false }
            $Moved = Get-OADUCMovedNotice
        }
        AfterEach { $env:OADUC_SKIP_UPDATE_CHECK = $script:Skip }

        It 'Gives the version, and the command that installs a newer one' {
            $Message = @(Write-OADUCImportBanner 6>&1).MessageData -join "`n"
            $Message | Should -BeLike "OADUC 0.1.5-alpha`nOADUC 0.1.6-alpha is available on the PowerShell Gallery: Update-PSResource -Name OADUC -Prerelease, then open a new PowerShell session.*"
        }

        It 'Reads the Gallery once a day, and keeps its answer' {
            $null = Write-OADUCImportBanner 6>&1
            $null = Write-OADUCImportBanner 6>&1
            Should -Invoke Get-OADUCGalleryVersion -Times 1 -Exactly
            $Kept = Get-Content -LiteralPath $script:Cache -Raw | ConvertFrom-Json
            $Kept.Latest | Should -Be '0.1.6-alpha'
            $Kept.LatestStable | Should -Be '0.1.3'
            # A day later, the Gallery is read again.
            $Kept.Checked = [datetime]::UtcNow.AddDays(-2).ToString('o')
            Set-Content -LiteralPath $script:Cache -Value ($Kept | ConvertTo-Json)
            $null = Write-OADUCImportBanner 6>&1
            Should -Invoke Get-OADUCGalleryVersion -Times 2 -Exactly
        }

        It 'Compares a stable version with the stable ones only' {
            $script:Installed = '0.1.3'
            @(Write-OADUCImportBanner 6>&1).MessageData | Should -Be "OADUC 0.1.3`n$Moved"
        }

        It 'Gives the version only when the Gallery cannot be read, or the check is skipped' {
            Mock Get-OADUCGalleryVersion { throw 'No such host is known.' }
            @(Write-OADUCImportBanner 6>&1).MessageData | Should -Be "OADUC 0.1.5-alpha`n$Moved"
            Mock Get-OADUCGalleryVersion { $script:Gallery }
            Mock Test-OADUCUpdateCheckSkipped { $true }
            @(Write-OADUCImportBanner 6>&1).MessageData | Should -Be 'OADUC 0.1.5-alpha'
            Should -Invoke Get-OADUCGalleryVersion -Times 1 -Exactly -Because 'only the read that failed, none once skipped'
        }

        It 'Keeps for an hour that the Gallery cannot be read: no wait at each import without network' {
            Mock Get-OADUCGalleryVersion { throw 'The request was canceled due to the configured HttpClient.Timeout of 3 seconds elapsing.' }
            @(Write-OADUCImportBanner 6>&1).MessageData | Should -Be "OADUC 0.1.5-alpha`n$Moved"
            @(Write-OADUCImportBanner 6>&1).MessageData | Should -Be "OADUC 0.1.5-alpha`n$Moved"
            Should -Invoke Get-OADUCGalleryVersion -Times 1 -Exactly
            (Get-Content -LiteralPath $script:Cache -Raw | ConvertFrom-Json).Failed | Should -BeTrue
            # An hour later, the Gallery is read again.
            $Kept = Get-Content -LiteralPath $script:Cache -Raw | ConvertFrom-Json
            $Kept.Checked = [datetime]::UtcNow.AddHours(-2).ToString('o')
            Set-Content -LiteralPath $script:Cache -Value ($Kept | ConvertTo-Json)
            Mock Get-OADUCGalleryVersion { $script:Gallery }
            @(Write-OADUCImportBanner 6>&1).MessageData -join "`n" | Should -BeLike '*0.1.6-alpha is available*'
        }

        It 'Says that OADUC goes on in HGPM, in a session of a user only' {
            $Message = @(Write-OADUCImportBanner 6>&1).MessageData -join "`n"
            $Message | Should -BeLike '*OADUC is now part of HGPM*Install-PSResource -Name HGPM*https://jm2k69.github.io/PSGPOTools/en/getting-started/from-oaduc/'
            Mock Test-OADUCUpdateCheckSkipped { $true }
            @(Write-OADUCImportBanner 6>&1).MessageData -join "`n" | Should -Not -BeLike '*HGPM*' -Because 'a script or a scheduled task does not read it'
        }

        It 'Never fails the import' {
            Mock Get-OADUCModuleVersion { throw 'unreadable manifest' }
            { Write-OADUCImportBanner 6>$null } | Should -Not -Throw
        }
    }

    Describe 'When the import reads the Gallery' {
        BeforeEach { $script:Skip = $env:OADUC_SKIP_UPDATE_CHECK }
        AfterEach { $env:OADUC_SKIP_UPDATE_CHECK = $script:Skip }

        It 'Skips the check with OADUC_SKIP_UPDATE_CHECK=1, and in a CI' {
            $env:OADUC_SKIP_UPDATE_CHECK = '1'
            Test-OADUCUpdateCheckSkipped | Should -BeTrue
            $env:OADUC_SKIP_UPDATE_CHECK = $null
            $ci = $env:CI
            try { $env:CI = 'true'; Test-OADUCUpdateCheckSkipped | Should -BeTrue } finally { $env:CI = $ci }
        }
    }
}
